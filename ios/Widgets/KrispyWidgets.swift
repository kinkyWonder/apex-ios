import AppIntents
import SwiftUI
import WidgetKit

private struct WingEntry: TimelineEntry {
    var date: Date
    var settings: WingSettings
    var data: WingSnapshot
    var configured: Bool
}

private enum WingWidgetKind: String {
    case rank = "Wingman.Rank"
    case history = "Wingman.History"
    case map = "Wingman.Map"
    func title(_ l: WingLanguage) -> String {
        switch self {
        case .rank: l.t("Ранг и цель", "Rank and goal")
        case .history: l.t("График RP", "RP chart")
        case .map: l.t("Ротация карт", "Map rotation")
        }
    }
    func description(_ l: WingLanguage) -> String {
        switch self {
        case .rank: l.t("Твой ранг, RP и прогресс до цели.", "Your rank, RP and progress towards the next tier.")
        case .history: l.t("Изменения RP за сегодня.", "Today's changes in RP.")
        case .map: l.t("Карта и время до её смены.", "Current map and time until rotation.")
        }
    }
    var families: [WidgetFamily] { [.systemSmall, .systemLarge] }
}

private struct WingProvider<Intent: KrispyWidgetPresentationIntent>: AppIntentTimelineProvider {
    let kind: WingWidgetKind

    func placeholder(in context: Context) -> WingEntry {
        .init(date: .now, settings: WingStore.settings(), data: .example(), configured: true)
    }

    private func resolvedPreferences(for configuration: Intent) -> WingSettings {
        WingStore.settings().withWidgetPresentation(
            theme: configuration.appearance.themeOverride,
            mapMode: configuration.modeOverride
        )
    }

    func snapshot(for configuration: Intent, in context: Context) async -> WingEntry {
        let prefs = resolvedPreferences(for: configuration)
        return .init(date: .now, settings: prefs,
                     data: context.isPreview ? .example() : WingStore.snapshot(for: prefs),
                     configured: context.isPreview || (prefs.hasUID && WingStore.token() != nil))
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<WingEntry> {
        let prefs = resolvedPreferences(for: configuration)
        let configured = prefs.hasUID && WingStore.token() != nil
        let data = configured
            ? await WingRefresher.shared.refresh(prefs, period: prefs.widgetInterval)
            : WingStore.snapshot(for: prefs)
        let now = Date()
        var changes: [Date] = [now]
        if kind == .map {
            let slots = data.maps[prefs.mapMode] ?? []
            changes += slots.flatMap { [$0.start, $0.end] }.filter { $0 > now && $0.timeIntervalSince(now) <= 86_400 }
        } else if let midnight = Calendar.autoupdatingCurrent.nextDate(after: now, matching: .init(hour: 0, minute: 0),
                                                                     matchingPolicy: .nextTime) {
            changes.append(midnight)
        }
        if kind == .rank, let end = data.rank?.end(prefs), end > now { changes.append(end) }
        let entries = Array(Set(changes).sorted().prefix(12)).map {
            WingEntry(date: $0, settings: prefs, data: data, configured: configured)
        }
        let check = max(data.retryAt ?? now, now.addingTimeInterval(prefs.widgetInterval))
        return Timeline(entries: entries, policy: configured ? .after(check) : .never)
    }
}
private struct WingWidgetBody: View {
    let entry: WingEntry
    let kind: WingWidgetKind
    var body: some View {
        let l = entry.settings.language
        Group {
            if entry.configured {
                switch kind {
                case .rank:
                    WingRankCard(data: entry.data, settings: entry.settings, at: entry.date)
                case .history:
                    WingHistoryCard(data: entry.data, settings: entry.settings, at: entry.date)
                case .map:
                    WingMapCard(slot: entry.data.current(entry.settings.mapMode, at: entry.date),
                                nextSlot: entry.data.upcoming(entry.settings.mapMode, at: entry.date).first,
                                mode: entry.settings.mapMode, settings: entry.settings, at: entry.date, widget: true)
                }
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    Image(systemName: "chevron.up").foregroundStyle(Color.cyan)
                    Text("KRISPY").font(.system(.headline, design: .monospaced, weight: .black))
                    Text(l.t("Открой приложение и подключи профиль.", "Open Krispy and connect your profile."))
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(3).minimumScaleFactor(0.62)
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(14)
            }
        }
        .containerBackground(for: .widget) { WingMaterial(theme: entry.settings.theme) }
    }
}

@MainActor
private func configuration<Intent: KrispyWidgetPresentationIntent>(_ kind: WingWidgetKind, intent: Intent.Type) -> some WidgetConfiguration {
    let l = WingStore.settings().language
    return AppIntentConfiguration(kind: kind.rawValue, intent: intent, provider: WingProvider<Intent>(kind: kind)) {
        WingWidgetBody(entry: $0, kind: kind)
    }
    .configurationDisplayName(kind.title(l))
    .description(kind.description(l))
    .supportedFamilies(kind.families)
    .contentMarginsDisabled()
    .containerBackgroundRemovable(true)
}

private struct WingRankWidget: Widget {
    var body: some WidgetConfiguration { configuration(.rank, intent: KrispyCardIntent.self) }
}
private struct WingHistoryWidget: Widget {
    var body: some WidgetConfiguration { configuration(.history, intent: KrispyCardIntent.self) }
}
private struct WingMapWidget: Widget {
    var body: some WidgetConfiguration { configuration(.map, intent: KrispyMapIntent.self) }
}

@main
struct KrispyWidgets: WidgetBundle {
    var body: some Widget {
        WingRankWidget()
        WingHistoryWidget()
        WingMapWidget()
    }
}

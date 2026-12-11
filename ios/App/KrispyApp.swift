import SwiftUI
import WidgetKit

@main
struct KrispyApp: App {
    var body: some Scene {
        WindowGroup {
            WingDashboard()
                .preferredColorScheme(.dark)
        }
    }
}

@MainActor
final class WingController: ObservableObject {
    @Published private(set) var settings = WingStore.settings()
    @Published private(set) var snapshot: WingSnapshot
    @Published private(set) var configured: Bool
    @Published private(set) var busy = false
    @Published var preview = false
    var l: WingLanguage { settings.language }

    init() {
        let saved = WingStore.settings()
        snapshot = WingStore.snapshot(for: saved)
        configured = saved.hasUID && WingStore.token() != nil
    }
    func save(_ preferences: WingSettings, key: String) throws {
        let token = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let oldToken = WingStore.token()
        if !token.isEmpty {
            guard token.utf8.count <= 256, token.utf8.allSatisfy({ (33...126).contains($0) }) else {
                throw WingInputError.token
            }
        }
        let editingProfile = !preferences.uid.isEmpty || !token.isEmpty
        if editingProfile {
            guard preferences.hasUID else { throw WingInputError.uid }
            guard !token.isEmpty || oldToken != nil else { throw WingInputError.token }
        }
        guard WingStore.sharedAvailable else { throw WingFailure.storage }
        if !token.isEmpty { try WingStore.setToken(token) }
        try WingStore.save(preferences)
        settings = preferences
        snapshot = WingStore.snapshot(for: settings)
        configured = settings.hasUID && WingStore.token() != nil
        if !token.isEmpty, token != oldToken {
            snapshot.attemptAt = nil
            snapshot.retryAt = nil
            try WingStore.save(snapshot)
        }
        if configured { preview = false }
        WidgetCenter.shared.reloadAllTimelines()
    }
    func setMap(_ mode: WingMode) {
        var changed = settings
        changed.mapMode = mode
        do {
            try WingStore.save(changed)
            settings = changed
            WidgetCenter.shared.reloadTimelines(ofKind: "Wingman.Map")
        } catch { }
    }
    func disconnect() throws {
        try WingStore.deleteToken()
        var clean = settings
        clean.uid = ""
        clean.splitOverride = nil
        try WingStore.save(clean)
        try WingStore.save(WingSnapshot())
        settings = clean
        snapshot = WingSnapshot()
        configured = false
        WidgetCenter.shared.reloadAllTimelines()
    }
    func refresh(force: Bool = false) async {
        guard configured, !busy else { return }
        busy = true
        defer { busy = false }
        let initial = settings
        let previous = snapshot
        let updated = await WingRefresher.shared.refresh(initial, period: initial.appInterval, force: force)
        guard initial.account == settings.account else { return }
        snapshot = updated
        if updated != previous { WidgetCenter.shared.reloadAllTimelines() }
    }
    func previewArt() async {
        let now = Date()
        let example = WingSnapshot.example(now: now)
        await WingArtwork.cache(rank: example.rank, maps: example.maps, now: now)
        // Observe an image-only update without persisting sample data.
        if preview { objectWillChange.send() }
    }
}

enum WingInputError: Error { case uid, token }

private struct WingDashboard: View {
    @StateObject private var controller = WingController()
    @State private var showSettings = false
    @Environment(\.scenePhase) private var scene

    private var l: WingLanguage { controller.l }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    hero
                    if !controller.configured { welcome }
                    if controller.configured || controller.preview {
                        if controller.preview { previewTag }
                        if let error = controller.snapshot.rankError, !controller.preview {
                            notice(error.title(l), icon: "exclamationmark.triangle")
                        }
                        if let error = controller.snapshot.mapError, !controller.preview {
                            notice(error.title(l), icon: "map")
                        }
                        cards
                    }
                    widgetGuide
                    source
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 25)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .background { WingWall(theme: controller.settings.theme).ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await controller.refresh(force: true) }
        }
        .sheet(isPresented: $showSettings) { WingSettingsView(controller: controller) }
        .task(id: "\(String(describing: scene))-\(controller.settings.account)-\(controller.settings.interval)-\(controller.configured)") {
            guard scene == .active, controller.configured else { return }
            while !Task.isCancelled {
                await controller.refresh()
                do { try await Task.sleep(for: .seconds(controller.settings.appInterval)) }
                catch { break }
            }
        }
        .task(id: controller.preview) {
            if controller.preview { await controller.previewArt() }
        }
        .onAppear {
            if !controller.configured && !controller.preview { showSettings = false }
        }
    }

    private var hero: some View {
        HStack(alignment: .center, spacing: 13) {
            Image(systemName: "chevron.up")
                .font(.system(size: 22, weight: .black))
                .foregroundStyle(Color.cyan)
                .frame(width: 45, height: 45)
                .background(.cyan.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
                .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(.cyan.opacity(0.32)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("KRISPY")
                    .font(.system(size: 26, weight: .black)).fontWidth(.condensed).tracking(2.4)
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.65)
                Text(l.t("ТРЕКЕР APEX LEGENDS", "APEX LEGENDS TRACKER"))
                    .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.7)
                    .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.59)
            }
            Spacer(minLength: 4)
            if controller.busy { ProgressView().tint(.cyan).controlSize(.small) }
            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(l.t("Настройки", "Settings"))
        }
        .padding(.bottom, 8)
    }
    private var welcome: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l.t("Твой ранг. Твои карты.", "Your rank. Your rotation."))
                .font(.title2.bold())
            Text(l.t("Подключи профиль Apex, чтобы увидеть RP, цель и ротацию карт. Ключ хранится только на этом устройстве.",
                     "Connect your Apex profile to see RP, your rank goal and the map rotation. The key stays on this device."))
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !WingStore.sharedAvailable {
                Text(WingFailure.storage.title(l)).font(.footnote).foregroundStyle(.orange)
            }
            Button { showSettings = true } label: {
                Label(l.t("Подключить профиль", "Connect profile"), systemImage: "link")
                    .fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 40)
            }.buttonStyle(.borderedProminent).tint(.cyan)
            Button(controller.preview ? l.t("Скрыть демо", "Hide demo") : l.t("Посмотреть демо", "Show demo")) {
                controller.preview.toggle()
            }.buttonStyle(.bordered).tint(.white).frame(maxWidth: .infinity)
        }.padding(17).wingCard(controller.settings.theme)
    }
    private var previewTag: some View {
        Label(l.t("ДЕМО · ПРИМЕР ДАННЫХ", "DEMO · SAMPLE DATA"), systemImage: "eye")
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(.cyan)
            .padding(.horizontal, 9).padding(.vertical, 6)
            .background(.cyan.opacity(0.09), in: Capsule())
    }
    private func notice(_ message: String, icon: String) -> some View {
        Label(message, systemImage: icon)
            .font(.footnote).foregroundStyle(.orange)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
    }

    private var cards: some View {
        let prefs = controller.settings
        let sample = controller.preview
        let data = sample ? WingSnapshot.example() : controller.snapshot
        return TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let mode = sample ? WingMode.ranked : prefs.mapMode
            let map = data.current(mode, at: now)
            VStack(alignment: .leading, spacing: 12) {
                WingRankCard(data: data, settings: prefs, at: now, expanded: true)
                    .aspectRatio(2.08, contentMode: .fit)
                    .wingCard(prefs.theme)
                HStack(spacing: 10) {
                    WingHistoryCard(data: data, settings: prefs, at: now)
                        .aspectRatio(1, contentMode: .fit).wingCard(prefs.theme)
                    WingMapCard(slot: map, nextSlot: data.upcoming(mode, at: now).first, mode: mode, settings: prefs, at: now)
                        .aspectRatio(1, contentMode: .fit).wingCard(prefs.theme)
                }
                if !sample {
                    Picker(l.t("Ротация карт", "Map rotation"), selection: .init(get: { prefs.mapMode }, set: controller.setMap)) {
                        ForEach(WingMode.allCases) { mode in Text(mode.title(l)).tag(mode) }
                    }.pickerStyle(.segmented)
                    rotation(data.upcoming(mode, at: now), current: map, language: l)
                    if let at = data.attemptAt {
                        Text(l.t("Проверено: ", "Checked: ") + at.formatted(.dateTime.hour().minute().locale(l.locale)))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    @ViewBuilder private func rotation(_ slots: [WingSlot], current: WingSlot?, language: WingLanguage) -> some View {
        if !slots.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(language.t("Дальше в ротации", "Next in rotation"))
                    .font(.headline)
                ForEach(Array(slots.prefix(4)), id: \.start) { slot in
                    HStack {
                        Text(slot.title(language)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        Text(slot.start.formatted(.dateTime.weekday(.abbreviated).hour().minute().locale(language.locale)))
                            .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.72)
                    }.font(.subheadline)
                }
                let pool = mapPool(([current].compactMap { $0 }) + slots, language: language)
                Text(language.t("Карты в расписании: ", "Scheduled maps: ") + pool.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(14).wingCard(controller.settings.theme, radius: 19)
        }
    }
    private func mapPool(_ slots: [WingSlot], language: WingLanguage) -> [String] {
        var seen = Set<String>()
        return slots.compactMap { seen.insert($0.key).inserted ? $0.title(language) : nil }
    }
    private var widgetGuide: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(l.t("Виджеты на экране «Домой»", "Widgets on the Home Screen"),
                  systemImage: "square.grid.2x2").font(.headline)
            Text(l.t("Удержи пустое место → «Изменить» → «Добавить виджет» → Krispy. Доступны ранг, график RP и карта.",
                     "Touch and hold an empty area → Edit → Add Widget → Krispy. Choose Rank, RP, or Map."))
                .font(.footnote).foregroundStyle(.secondary)
            Text(l.t("Удержи отдельную плитку → «Изменить виджет», чтобы выбрать оформление. У карты там же можно выбрать режим.",
                     "Touch and hold a tile → Edit Widget to select its own theme. The map widget can also select its own mode."))
                .font(.caption).foregroundStyle(.secondary)
            Text(l.t("В режиме «Прозрачные» стекло рисует iOS. Частоту фоновых обновлений тоже определяет iOS.",
                     "In Clear mode, iOS draws the glass. iOS also determines the timing of background updates."))
                .font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
         .padding(14).wingCard(controller.settings.theme, radius: 19)
    }
    private var source: some View {
        VStack(alignment: .leading, spacing: 6) {
            Link("Data provided by Apex Legends Status", destination: WingAPI.source)
                .font(.caption2).foregroundStyle(.cyan)
            Text(l.t("Неофициальный трекер, не связан с EA или Respawn.",
                     "Unofficial tracker, not affiliated with EA or Respawn."))
                .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

private struct WingSettingsView: View {
    @ObservedObject var controller: WingController
    @State private var draft: WingSettings
    @State private var key = ""
    @State private var overrideEnabled: Bool
    @State private var overrideDate: Date
    @State private var confirmDisconnect = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    var l: WingLanguage { draft.language }
    init(controller: WingController) {
        self.controller = controller
        _draft = State(initialValue: controller.settings)
        _overrideEnabled = State(initialValue: controller.settings.splitOverride != nil)
        _overrideDate = State(initialValue: controller.settings.splitOverride ?? Date().addingTimeInterval(86400))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Apex UID", text: $draft.uid)
                        .keyboardType(.numberPad).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Picker(l.t("Платформа", "Platform"), selection: $draft.platform) {
                        ForEach(WingPlatform.allCases) { p in Text(p.title).tag(p) }
                    }
                    SecureField(controller.configured ? l.t("Заменить сохранённый ключ", "Replace saved key") : l.t("API-ключ ALS", "ALS API key"), text: $key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Link(l.t("Где взять API-ключ", "Get an API key"), destination: URL(string: "https://apexlegendsapi.com/")!)
                } header: { Text(l.t("Профиль", "Profile")) } footer: {
                    Text(l.t("UID — цифры из адреса профиля ALS, а не ник. Ключ хранится в Связке ключей.",
                             "Use the digits from the ALS profile URL, not a username. The key is stored in Keychain."))
                }
                Section {
                    Picker(l.t("Язык", "Language"), selection: $draft.language) {
                        Text("Русский").tag(WingLanguage.ru)
                        Text("English").tag(WingLanguage.en)
                    }
                    Picker(l.t("Тема по умолчанию", "Default theme"), selection: $draft.theme) {
                        ForEach(WingTheme.allCases) { theme in Text(theme.title(l)).tag(theme) }
                    }
                    Picker(l.t("Режим карты по умолчанию", "Default map mode"), selection: $draft.mapMode) {
                        ForEach(WingMode.allCases) { mode in Text(mode.title(l)).tag(mode) }
                    }
                    Picker(l.t("Интервал обновления", "Refresh interval"), selection: $draft.interval) {
                        ForEach(WingSettings.intervals, id: \.self) { pace in Text(l.t("\(pace) мин.", "\(pace) min")).tag(pace) }
                    }
                } header: { Text(l.t("Приложение и виджеты", "App and widgets")) } footer: {
                    Text(l.t("Интервал точный только при открытом приложении. Для виджетов запрашиваем не чаще 15 минут; iOS может обновлять реже.",
                             "The interval applies while the app is open. Widget refreshes are requested no more often than every 15 minutes; iOS may refresh later."))
                }
                Section {
                    Toggle(l.t("Указать дату вручную", "Set an end date manually"), isOn: $overrideEnabled)
                    if overrideEnabled {
                        DatePicker(l.t("Конец сплита", "Split end"), selection: $overrideDate,
                                   displayedComponents: [.date, .hourAndMinute]).environment(\.locale, l.locale)
                        if overrideDate <= .now {
                            Text(l.t("Эта дата уже прошла.", "This date has already passed.")).foregroundStyle(.orange)
                        }
                    }
                } header: { Text(l.t("Рейтинговый сплит", "Ranked split")) } footer: {
                    Text(l.t("По умолчанию берём точный конец текущего сплита из ALS, не делим сезон пополам.",
                             "By default, the active split end comes from ALS. The season is never divided in half."))
                }
                if controller.configured {
                    Button(l.t("Отключить профиль", "Disconnect profile"), role: .destructive) {
                        confirmDisconnect = true
                    }
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(l.t("Настройки", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(l.t("Отмена", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(l.t("Сохранить", "Save"), action: save) }
            }
            .confirmationDialog(l.t("Удалить сохранённый ключ и историю RP?", "Delete the saved key and RP history?"),
                                isPresented: $confirmDisconnect, titleVisibility: .visible) {
                Button(l.t("Отключить профиль", "Disconnect profile"), role: .destructive) {
                    do { try controller.disconnect(); dismiss() }
                    catch { self.error = WingFailure.storage.title(l) }
                }
            }
        }
    }
    private func save() {
        draft.uid = draft.uid.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.splitOverride = overrideEnabled ? overrideDate : nil
        do {
            try controller.save(draft, key: key)
            key = ""
            dismiss()
            Task { await controller.refresh(force: true) }
        } catch WingInputError.uid {
            error = l.t("UID должен состоять только из цифр.", "UID must contain digits only.")
        } catch WingInputError.token {
            error = l.t("Вставь API-ключ ALS без пробелов.", "Enter an ALS API key without spaces.")
        } catch {
            self.error = WingFailure.storage.title(l)
        }
    }
}

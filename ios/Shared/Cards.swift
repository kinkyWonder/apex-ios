import SwiftUI
import WidgetKit
import UIKit

private let white = Color(red: 0.96, green: 0.98, blue: 1)
private let muted = Color(red: 0.67, green: 0.74, blue: 0.81)
private let blue = Color(red: 0.53, green: 0.84, blue: 1)
private let green = Color(red: 0.31, green: 0.88, blue: 0.58)
private let red = Color(red: 1.0, green: 0.34, blue: 0.31)
private let purple = Color(red: 0.87, green: 0.48, blue: 1)

struct WingWall: View {
    var theme: WingTheme
    var body: some View {
        ZStack {
            if theme == .minimal {
                Color.black
            } else {
                LinearGradient(colors: theme == .glass ? [
                    Color(red: 0.08, green: 0.15, blue: 0.22), Color(red: 0.045, green: 0.067, blue: 0.1)
                ] : [
                    Color(red: 0.025, green: 0.08, blue: 0.28), Color(red: 0.09, green: 0.12, blue: 0.28)
                ], startPoint: .topTrailing, endPoint: .bottomLeading)
            }
            if theme != .minimal {
            GeometryReader { proxy in
                let w = proxy.size.width, h = proxy.size.height
                Ellipse()
                    .fill(.indigo.opacity(theme == .glass ? 0.31 : 0.65))
                    .blur(radius: 66)
                    .frame(width: w, height: h * 0.55)
                    .position(x: w * 0.94, y: h * 0.19)
                Ellipse()
                    .fill((theme == .glass ? Color.red : Color.teal).opacity(0.31))
                    .blur(radius: 65)
                    .frame(width: w * 0.75, height: h * 0.42)
                    .position(x: 0, y: h * 0.82)
                Path { p in
                    p.move(to: CGPoint(x: -w * 0.24, y: h * 0.24))
                    p.addLine(to: CGPoint(x: w * 0.43, y: h * 0.60))
                    p.addLine(to: CGPoint(x: -w * 0.24, y: h * 0.94))
                }.stroke((theme == .glass ? Color.red : Color.cyan).opacity(0.14), lineWidth: 18)
            }.accessibilityHidden(true)
            }
        }
    }
}

struct WingMaterial: View {
    let theme: WingTheme
    var body: some View {
        if theme == .minimal {
            Color.black
        } else if theme == .classic {
            LinearGradient(colors: [Color(white: 0.17), Color(white: 0.08)], startPoint: .top, endPoint: .bottom)
        } else {
            ZStack {
                LinearGradient(colors: [Color(red: 0.08, green: 0.15, blue: 0.20).opacity(0.93),
                                        Color(red: 0.09, green: 0.09, blue: 0.16).opacity(0.81)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [.cyan.opacity(0.09), .clear], center: .topLeading, startRadius: 2, endRadius: 150)
            }
        }
    }
}

private struct NotchedFrame: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        let radius = min(w, h) * 0.16
        let notch = min(w, h) * 0.025
        var p = Path()
        p.move(to: .init(x: radius, y: 0))
        p.addLine(to: .init(x: w * 0.36, y: 0))
        p.addLine(to: .init(x: w * 0.36 + notch, y: notch))
        p.addLine(to: .init(x: w * 0.64 - notch, y: notch))
        p.addLine(to: .init(x: w * 0.64, y: 0))
        p.addLine(to: .init(x: w - radius, y: 0))
        p.addQuadCurve(to: .init(x: w, y: radius), control: .init(x: w, y: 0))
        p.addLine(to: .init(x: w, y: h * 0.36))
        p.addLine(to: .init(x: w - notch, y: h * 0.36 + notch))
        p.addLine(to: .init(x: w - notch, y: h * 0.64 - notch))
        p.addLine(to: .init(x: w, y: h * 0.64))
        p.addLine(to: .init(x: w, y: h - radius))
        p.addQuadCurve(to: .init(x: w - radius, y: h), control: .init(x: w, y: h))
        p.addLine(to: .init(x: w * 0.64, y: h))
        p.addLine(to: .init(x: w * 0.64 - notch, y: h - notch))
        p.addLine(to: .init(x: w * 0.36 + notch, y: h - notch))
        p.addLine(to: .init(x: w * 0.36, y: h))
        p.addLine(to: .init(x: radius, y: h))
        p.addQuadCurve(to: .init(x: 0, y: h - radius), control: .init(x: 0, y: h))
        p.addLine(to: .init(x: 0, y: h * 0.64))
        p.addLine(to: .init(x: notch, y: h * 0.64 - notch))
        p.addLine(to: .init(x: notch, y: h * 0.36 + notch))
        p.addLine(to: .init(x: 0, y: h * 0.36))
        p.addLine(to: .init(x: 0, y: radius))
        p.addQuadCurve(to: .init(x: radius, y: 0), control: .zero)
        p.closeSubpath()
        return p
    }
}

struct WingBorder: View {
    let theme: WingTheme
    var radius: CGFloat = 26
    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(.white.opacity(theme == .glass ? 0.18 : 0.10), lineWidth: 1)
            .overlay {
                if theme == .glass {
                    NotchedFrame()
                        .stroke(Color.cyan.opacity(0.18), lineWidth: 0.8)
                        .padding(4)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    func wingCard(_ theme: WingTheme, radius: CGFloat = 26) -> some View {
        background { WingMaterial(theme: theme).clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous)) }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if theme != .minimal { WingBorder(theme: theme, radius: radius) }
            }
    }
}

private struct WingLabel: View {
    let title: String
    var icon: String? = nil
    var size: CGFloat
    var body: some View {
        HStack(spacing: size * 0.55) {
            if let icon { Image(systemName: icon).accessibilityHidden(true) }
            Text(title.uppercased()).lineLimit(1).minimumScaleFactor(0.60)
        }
        .font(.system(size: size, weight: .semibold, design: .monospaced))
        .tracking(size * 0.09)
        .foregroundStyle(muted)
    }
}

private struct WingRail: View {
    var value: Double
    var colors: [Color]
    var height: CGFloat
    var theme: WingTheme
    var body: some View {
        GeometryReader { p in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(theme == .glass ? 0.10 : 0.14))
                Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(0, p.size.width * min(1, max(0, value))))
                    .shadow(color: theme == .glass ? (colors.last ?? .clear).opacity(0.62) : .clear, radius: 5)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

private struct WingImage: View {
    let name: String
    var scale: ContentMode = .fit
    var body: some View {
        if let file = WingArtwork.path(name), let image = UIImage(contentsOfFile: file.path) {
            Image(uiImage: image).resizable().widgetAccentedRenderingMode(.desaturated).aspectRatio(contentMode: scale)
        }
    }
}

private struct WingBadge: View {
    let tier: String
    var division: Int? = nil
    let size: CGFloat
    let tint: Color
    var body: some View {
        let file = WingArtwork.rankFile(tier, division: division)
        ZStack {
            if WingArtwork.path(file).map({ FileManager.default.fileExists(atPath: $0.path) }) == true {
                WingImage(name: file)
            } else {
                Image(systemName: "shield")
                    .font(.system(size: size * 0.42, weight: .light))
                    .foregroundStyle(tint.opacity(0.55))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct WingRankCard: View {
    let data: WingSnapshot
    let settings: WingSettings
    let at: Date
    var expanded = false
    var l: WingLanguage { settings.language }
    var body: some View {
        GeometryReader { box in
            let tall = box.size.height > box.size.width * 1.25
            let unit = tall ? min(box.size.width / 1.25, box.size.height / 2.35)
                            : min(box.size.width / 2.12, box.size.height)
            Group {
                if tall { verticalContent(unit) } else { content(unit) }
            }
            .padding(unit * 0.10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .contain)
    }
    private func verticalContent(_ u: CGFloat) -> some View {
        let rank = data.rank
        let history = data.today(at)
        return VStack(alignment: .leading, spacing: u * 0.10) {
            VStack(alignment: .leading, spacing: u * 0.035) {
                WingLabel(title: l.t("Текущий ранг", "Current rank"), icon: "shield.lefthalf.filled", size: u * 0.075)
                HStack(spacing: u * 0.05) {
                    WingBadge(tier: rank?.tier ?? "", division: rank?.division, size: u * 0.24, tint: settings.theme == .glass ? blue : white)
                    rankText(rank?.name ?? "—", size: u * 0.15, color: settings.theme == .glass ? blue : white, glow: settings.theme == .glass)
                    Spacer(minLength: 0)
                    Text(rank.map { l.number($0.rp) + " RP" } ?? "— RP")
                        .font(.system(size: u * 0.15, weight: .heavy, design: .rounded))
                        .monospacedDigit().foregroundStyle(white).lineLimit(1).minimumScaleFactor(0.6)
                }
                if let delta = history.delta {
                    Text(l.t("Сегодня ", "Today ") + l.signed(delta) + " RP")
                        .font(.system(size: u * 0.085, weight: .semibold))
                        .foregroundStyle(settings.theme == .minimal ? white : (delta < 0 ? red : green))
                }
            }
            Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1)
            VStack(alignment: .leading, spacing: u * 0.035) {
                WingLabel(title: l.t("Цель ранга", "Rank goal"), icon: "scope", size: u * 0.075)
                HStack(spacing: u * 0.05) {
                    WingBadge(tier: rank?.goal ?? "", size: u * 0.21, tint: settings.theme == .minimal ? white : purple)
                    rankText(rank?.goal ?? "—", size: u * 0.15, color: settings.theme == .minimal ? white : purple, glow: settings.theme == .glass)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(rank?.remaining.map { l.number($0) } ?? "—")
                        .font(.system(size: u * 0.16, weight: .heavy, design: .rounded)).foregroundStyle(white)
                    Text(l.t("RP до цели", "RP to goal")).font(.system(size: u * 0.08)).foregroundStyle(muted)
                }
                if let rank, let progress = rank.progress {
                    WingRail(value: progress, colors: settings.theme == .minimal ? [white, muted] : [purple, Color(red: 0.95, green: 0.37, blue: 0.86)],
                             height: max(3, u * 0.025), theme: settings.theme)
                }
            }
            Spacer(minLength: 0)
            splitText(rank).foregroundStyle(muted).font(.system(size: u * 0.07, weight: .medium))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func content(_ u: CGFloat) -> some View {
        let rank = data.rank
        let score = rank.map { l.number($0.rp) + " RP" } ?? "— RP"
        let history = data.today(at)
        let theme = settings.theme
        let rankTint = theme == .glass ? blue : white
        let goalTint = theme == .minimal ? white : purple
        let gainTint = theme == .minimal ? white : green
        let lossTint = theme == .minimal ? muted : red
        return HStack(alignment: .top, spacing: u * 0.09) {
            VStack(alignment: .leading, spacing: u * 0.044) {
                WingLabel(title: l.t("Текущий ранг", "Current rank"), icon: "shield.lefthalf.filled", size: u * 0.073)
                HStack(spacing: u * 0.045) {
                    WingBadge(tier: rank?.tier ?? "", division: rank?.division, size: u * 0.29, tint: rankTint)
                    rankText(rank?.name ?? "—", size: u * 0.157, color: rankTint, glow: theme == .glass)
                }.frame(height: u * 0.29)
                Text(score)
                    .font(.system(size: u * 0.192, weight: .heavy, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.55).foregroundStyle(white)
                    .monospacedDigit()
                Spacer(minLength: u * 0.03)
                if let delta = history.delta {
                    WingLabel(title: l.t("Сегодня", "Today"), size: u * 0.057)
                    Label(l.signed(delta) + " RP", systemImage: delta < 0 ? "arrow.down.right" : "arrow.up.right")
                        .foregroundStyle(delta < 0 ? lossTint : gainTint)
                        .font(.system(size: u * 0.108, weight: .heavy, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.6)
                } else {
                    Text(l.t("Нет истории RP", "No RP history"))
                        .font(.system(size: u * 0.071)).foregroundStyle(muted)
                        .lineLimit(1).minimumScaleFactor(0.56)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            if theme == .glass { Rectangle().fill(.white.opacity(0.15)).frame(width: 0.7).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: u * 0.044) {
                WingLabel(title: l.t("Цель ранга", "Rank goal"), icon: "scope", size: u * 0.073)
                HStack(spacing: u * 0.04) {
                    WingBadge(tier: rank?.goal ?? "", size: u * 0.25, tint: goalTint)
                    rankText(rank?.goal ?? "—", size: u * 0.165, color: goalTint, glow: theme == .glass)
                }.frame(height: u * 0.29)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(rank?.remaining.map { l.number($0) } ?? "—")
                        .font(.system(size: u * 0.185, weight: .heavy, design: .rounded)).foregroundStyle(white)
                    Text(l.t("RP до цели", "RP to goal"))
                        .font(.system(size: u * 0.077)).foregroundStyle(muted)
                }.lineLimit(1).minimumScaleFactor(0.55).monospacedDigit()
                Spacer(minLength: u * 0.03)
                if let rank, let progress = rank.progress {
                    Text(l.number(rank.rp) + " / " + l.number(rank.target ?? 0) + " RP")
                        .font(.system(size: u * 0.067, design: .monospaced)).foregroundStyle(muted)
                        .lineLimit(1).minimumScaleFactor(0.62)
                    WingRail(value: progress, colors: theme == .minimal ? [white, muted] : [Color.purple, Color(red: 0.95, green: 0.37, blue: 0.86)],
                             height: u * 0.027, theme: theme)
                }
                splitText(rank)
                    .foregroundStyle(muted).font(.system(size: u * 0.07, weight: .medium))
                    .lineLimit(1).minimumScaleFactor(0.56)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
    private func rankText(_ value: String, size: CGFloat, color: Color, glow: Bool) -> some View {
        Text(value.uppercased())
            .font(.system(size: size, weight: .black)).fontWidth(.condensed)
            .foregroundStyle(color)
            .shadow(color: glow ? color.opacity(0.34) : .clear, radius: 5)
            .lineLimit(1).minimumScaleFactor(0.49)
    }
    private func splitText(_ rank: WingRank?) -> Text {
        guard let end = rank?.end(settings, at: at), end > at else {
            return Text(l.t("Дата сплита неизвестна", "Split date unavailable"))
        }
        let days = max(1, Int(ceil(end.timeIntervalSince(at) / 86400)))
        if expanded {
            let time = end.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(l.locale))
            return Text(l.t("До ", "Ends ") + time)
        }
        return Text(l.t("До конца: \(days) дн.", "Ends in \(days)d"))
    }
}

struct WingHistoryCard: View {
    let data: WingSnapshot
    let settings: WingSettings
    let at: Date
    var body: some View {
        GeometryReader { p in
            let tall = p.size.height > p.size.width * 1.25
            let u = min(p.size.width, p.size.height)
            let l = settings.language
            let summary = data.today(at)
            let trend = settings.theme == .minimal ? white : ((summary.delta ?? 0) >= 0 ? green : red)
            VStack(alignment: .leading, spacing: u * 0.046) {
                HStack {
                    WingLabel(title: l.t("Сегодня", "Today"), size: u * 0.08)
                    Spacer(minLength: 1)
                    if settings.theme == .glass {
                        Circle().fill(trend).frame(width: u * 0.045, height: u * 0.045)
                            .shadow(color: trend.opacity(0.67), radius: 5).accessibilityHidden(true)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: u * 0.03) {
                    Text(summary.delta.map { l.signed($0) } ?? "—")
                        .font(.system(size: u * 0.285, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                    Text("RP").font(.system(size: u * 0.112, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(trend).lineLimit(1).minimumScaleFactor(0.54)
                .shadow(color: settings.theme == .glass ? trend.opacity(0.30) : .clear, radius: 6)
                Text(summary.best.map { l.t("Лучший ", "Best ") + l.signed($0) }
                     ?? l.t("Нет прироста", "No gains yet"))
                    .font(.system(size: u * 0.083)).foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.64)
                Spacer(minLength: 0)
                WingChart(points: summary.points, theme: settings.theme)
                    .frame(height: u * (tall ? 0.78 : 0.26))
                    .accessibilityLabel(l.t("График RP", "RP chart"))
            }
            .padding(u * 0.105)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct WingChart: View {
    let points: [Int]
    let theme: WingTheme
    var body: some View {
        Canvas { ctx, size in
            let gradient = Gradient(colors: theme == .minimal ? [white, white] : (theme == .glass ? [blue, green, .orange, red] : [red, red]))
            let inset: CGFloat = 4
            let width = max(1, size.width - 2*inset)
            let h = max(1, size.height - 2*inset)
            if theme == .glass {
                var grid = Path()
                for i in 0...6 {
                    let x = inset + width * CGFloat(i) / 6
                    grid.move(to: CGPoint(x: x, y: inset))
                    grid.addLine(to: CGPoint(x: x, y: h+inset))
                }
                grid.move(to: CGPoint(x: inset, y: h+inset))
                grid.addLine(to: CGPoint(x: width+inset, y: h+inset))
                ctx.stroke(grid, with: .color(muted.opacity(0.16)), lineWidth: 0.65)
            }
            guard let minRP = points.min(), let maxRP = points.max() else { return }
            let display = points.count <= 30 ? points : (0..<30).map { points[$0 * (points.count - 1) / 29] }
            let spread = max(1, maxRP - minRP)
            let coords = display.enumerated().map { index, rp in
                CGPoint(x: inset + width * CGFloat(index) / CGFloat(max(1, display.count-1)),
                        y: inset + h * (display.count == 1 || minRP == maxRP ? 0.58 : 1 - CGFloat(rp - minRP) / CGFloat(spread)))
            }
            guard let first = coords.first, let last = coords.last else { return }
            var line = Path()
            line.move(to: first); line.addLines(coords)
            if coords.count > 1 {
                var area = line
                area.addLine(to: .init(x: last.x, y: size.height))
                area.addLine(to: .init(x: first.x, y: size.height)); area.closeSubpath()
                ctx.fill(area, with: .linearGradient(.init(colors: [(theme == .minimal ? white : red).opacity(0.20), .clear]),
                                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                ctx.stroke(line, with: .linearGradient(gradient, startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)),
                           style: .init(lineWidth: 2.25, lineCap: .round, lineJoin: .round))
            }
            let dot = CGRect(x: last.x-3.1, y: last.y-3.1, width: 6.2, height: 6.2)
            ctx.fill(Path(ellipseIn: dot), with: .color(theme == .minimal ? white : red))
        }
    }
}

struct WingMapCard: View {
    let slot: WingSlot?
    var nextSlot: WingSlot? = nil
    let mode: WingMode
    let settings: WingSettings
    let at: Date
    var widget = false
    @Environment(\.widgetRenderingMode) private var rendering
    var body: some View {
        GeometryReader { box in
            let u = min(box.size.width, box.size.height)
            let l = settings.language
            ZStack {
                if let slot, !widget || rendering == .fullColor {
                    WingImage(name: WingArtwork.mapFile(slot), scale: .fill)
                        .frame(width: box.size.width, height: box.size.height)
                        .clipped()
                        .overlay {
                            LinearGradient(colors: [.black.opacity(0.13), .black.opacity(0.18), .black.opacity(0.91)],
                                           startPoint: .top, endPoint: .bottom)
                        }.accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: u * 0.045) {
                    HStack(spacing: u * 0.04) {
                        tag(mode.title(l), u: u, live: false)
                        Spacer(minLength: 0)
                        if slot != nil { tag(l.t("В ротации", "Live now"), u: u, live: true) }
                    }
                    Spacer(minLength: u * 0.035)
                    Text(slot?.title(l).uppercased() ?? l.t("Нет карты", "No map").uppercased())
                        .font(.system(size: u * 0.175, weight: .black)).fontWidth(.condensed)
                        .lineLimit(2).minimumScaleFactor(0.57)
                        .foregroundStyle(white)
                        .shadow(color: .black.opacity(0.78), radius: 3, y: 1)
                    if let slot {
                        Text(timerInterval: slot.start...slot.end, pauseTime: nil, countsDown: true, showsHours: true)
                            .font(.system(size: u * 0.135, weight: .semibold, design: .monospaced))
                            .monospacedDigit().foregroundStyle(white).lineLimit(1).minimumScaleFactor(0.65)
                        WingRail(value: slot.progress(at), colors: settings.theme == .minimal ? [white, muted] : [red.opacity(0.86), red], height: max(2, u * 0.03), theme: settings.theme)
                        if let nextSlot {
                            HStack(spacing: u * 0.035) {
                                Text(l.t("ДАЛЕЕ", "NEXT"))
                                    .font(.system(size: u * 0.065, weight: .bold, design: .monospaced))
                                    .foregroundStyle(muted)
                                Text(nextSlot.title(l))
                                    .font(.system(size: u * 0.085, weight: .semibold))
                                    .foregroundStyle(white)
                                    .lineLimit(1).minimumScaleFactor(0.65)
                                Spacer(minLength: 0)
                                Text(nextSlot.start.formatted(.dateTime.hour().minute().locale(l.locale)))
                                    .font(.system(size: u * 0.07, weight: .medium, design: .monospaced))
                                    .foregroundStyle(muted).monospacedDigit()
                            }
                            .padding(.top, u * 0.012)
                        }
                    } else {
                        Text(l.t("Ждём данные ALS", "Waiting for ALS"))
                            .font(.system(size: u * 0.083)).foregroundStyle(muted)
                            .lineLimit(1).minimumScaleFactor(0.62)
                    }
                }
                .padding(u * 0.105)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .contain)
    }
    private func tag(_ title: String, u: CGFloat, live: Bool) -> some View {
        HStack(spacing: u * 0.027) {
            if live { Circle().fill(settings.theme == .minimal ? white : red).frame(width: u * 0.035, height: u * 0.035) }
            Text(title.uppercased()).lineLimit(1).minimumScaleFactor(0.61)
        }
        .font(.system(size: u * 0.064, weight: .bold, design: .monospaced))
        .tracking(u * 0.003)
        .foregroundStyle(white)
        .padding(.horizontal, u * 0.07).padding(.vertical, u * 0.039)
        .background(live ? (settings.theme == .minimal ? Color.white.opacity(0.12) : Color(red: 0.29, green: 0.09, blue: 0.09).opacity(0.8)) : .black.opacity(0.61), in: Capsule())
        .overlay(Capsule().strokeBorder(live ? (settings.theme == .minimal ? white.opacity(0.42) : red.opacity(0.82)) : .white.opacity(0.38), lineWidth: 0.75))
    }
}

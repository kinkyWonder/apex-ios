import Foundation

enum WingLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case ru, en
    var id: String { rawValue }
    var locale: Locale { Locale(identifier: self == .ru ? "ru_RU" : "en_US") }
    func t(_ ru: String, _ en: String) -> String { self == .ru ? ru : en }
    func number(_ number: Int) -> String {
        number.formatted(.number.locale(locale))
    }
    func signed(_ number: Int) -> String {
        (number >= 0 ? "+" : "−") + self.number(abs(number))
    }
}

enum WingTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case glass, classic, minimal
    var id: String { rawValue }
    func title(_ l: WingLanguage) -> String {
        switch self {
        case .glass: l.t("Стекло", "Glass")
        case .classic: l.t("Классика", "Classic")
        case .minimal: l.t("Минимализм", "Minimal")
        }
    }
}

enum WingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case ranked, pubs, wildcard
    var id: String { rawValue }
    func title(_ l: WingLanguage) -> String {
        switch self {
        case .ranked: l.t("Рейтинг", "Ranked")
        case .pubs: l.t("Пабы", "Pubs")
        case .wildcard: l.t("Джокер", "Joker")
        }
    }
}

enum WingPlatform: String, Codable, CaseIterable, Identifiable, Sendable {
    case pc = "PC", playStation = "PS4", xbox = "X1", switchConsole = "SWITCH"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pc: "PC"
        case .playStation: "PlayStation"
        case .xbox: "Xbox"
        case .switchConsole: "Nintendo Switch"
        }
    }
}

struct WingSettings: Codable, Equatable, Sendable {
    var uid = ""
    var platform: WingPlatform = .pc
    var language: WingLanguage = .ru
    var theme: WingTheme = .glass
    var mapMode: WingMode = .ranked
    var interval = 15
    var splitOverride: Date?
    static let intervals = [5, 15, 30, 60, 120]
    var account: String { platform.rawValue + ":" + uid }
    var hasUID: Bool { !uid.isEmpty && uid.count <= 32 && uid.utf8.allSatisfy { (48...57).contains($0) } }
    var appInterval: TimeInterval { Double(Self.intervals.contains(interval) ? interval : 15) * 60 }
    var widgetInterval: TimeInterval { max(15 * 60, appInterval) }
    func withWidgetPresentation(theme: WingTheme?, mapMode: WingMode?) -> Self {
        var result = self
        result.theme = theme ?? self.theme
        result.mapMode = mapMode ?? self.mapMode
        return result
    }
}

struct WingRank: Codable, Equatable, Sendable {
    var player: String?
    var tier: String
    var division: Int?
    var rp: Int
    var season: Int?
    var split: Int?
    var goal: String?
    var target: Int?
    var splitEnd: Date?
    var icon: String?

    var name: String {
        let numerals = [1: "I", 2: "II", 3: "III", 4: "IV"]
        return division.flatMap { numerals[$0] }.map { tier + " " + $0 } ?? tier
    }
    var remaining: Int? { target.map { max(0, $0 - rp) } }
    var progress: Double? { target.flatMap { $0 > 0 ? min(1, max(0, Double(rp) / Double($0))) : nil } }
    func end(_ settings: WingSettings, at: Date = .now) -> Date? {
        if let override = settings.splitOverride, override > at { return override }
        return splitEnd
    }
}

struct WingSlot: Codable, Equatable, Sendable {
    var map: String
    var start: Date
    var end: Date
    var asset: String? = nil
    func progress(_ at: Date) -> Double {
        min(1, max(0, at.timeIntervalSince(start) / end.timeIntervalSince(start)))
    }
    static func key(_ name: String) -> String {
        let value = name.lowercased().replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "'", with: "")
        let ascii = value.unicodeScalars.map { scalar in
            ((97...122).contains(scalar.value) || (48...57).contains(scalar.value)) ? String(scalar) : "-"
        }.joined()
        return ascii.split(separator: "-").joined(separator: "-")
    }
    var key: String { Self.key(map) }
    func title(_ l: WingLanguage) -> String {
        guard l == .ru else { return map }
        return ["worlds-edge": "Край света", "olympus": "Олимп", "kings-canyon": "Каньон Кингс",
                "storm-point": "Место бури", "broken-moon": "Расколотая луна",
                "e-district": "Квартал Электро"][key] ?? map
    }
}

struct WingPoint: Codable, Equatable, Sendable {
    var at: Date
    var rp: Int
    var season: Int?
    var split: Int?
}
struct WingHistory: Sendable {
    var points: [Int]
    var delta: Int? { points.first.flatMap { first in points.last.map { $0 - first } } }
    var changes: Int { zip(points, points.dropFirst()).filter { $0.0 != $0.1 }.count }
    var best: Int? { zip(points, points.dropFirst()).map { $0.1 - $0.0 }.filter { $0 > 0 }.max() }
}

struct WingSnapshot: Codable, Equatable, Sendable {
    var account = ""
    var rank: WingRank?
    var rankAt: Date?
    var maps: [WingMode: [WingSlot]] = [:]
    var mapsAt: Date?
    var attemptAt: Date?
    var retryAt: Date?
    var history: [WingPoint] = []
    var rankError: WingFailure?
    var mapError: WingFailure?

    func shouldRefreshWidget(maps: Bool, at now: Date, period: TimeInterval) -> Bool {
        guard retryAt.map({ $0 <= now }) ?? true,
              attemptAt.map({ now.timeIntervalSince($0) >= 2.2 }) ?? true else { return false }
        // The first render never waits on the internet. Krispy primes the cache.
        guard let last = (maps ? mapsAt : rankAt) else { return false }
        return now.timeIntervalSince(last) >= period
    }

    func current(_ mode: WingMode, at: Date) -> WingSlot? {
        maps[mode]?.last { $0.start <= at && at < $0.end }
    }
    func upcoming(_ mode: WingMode, at: Date) -> [WingSlot] {
        maps[mode]?.filter { $0.start > at } ?? []
    }
    mutating func record(_ rank: WingRank, at: Date) {
        let point = WingPoint(at: at, rp: rank.rp, season: rank.season, split: rank.split)
        let previous = history.last
        if let previous, previous.at > at { return }
        if previous?.rp != point.rp || previous?.season != point.season || previous?.split != point.split {
            history.append(point)
        }
        let cutoff = at.addingTimeInterval(-30 * 86400)
        if let firstRecent = history.firstIndex(where: { $0.at >= cutoff }), firstRecent > 1 {
            history.removeFirst(firstRecent - 1)
        }
        if history.count > 1500 { history.removeFirst(history.count - 1500) }
    }
    func today(_ at: Date) -> WingHistory {
        let start = Calendar.autoupdatingCurrent.startOfDay(for: at)
        let seen = history.filter { $0.at <= at }
        guard !seen.isEmpty else { return .init(points: []) }
        let last = seen[seen.count - 1]
        let sameSplit = seen.reversed().prefix { point in
            let sameSeason = last.season == nil || point.season == nil || last.season == point.season
            let sameSplit = last.split == nil || point.split == nil || last.split == point.split
            return sameSeason && sameSplit
        }.reversed()
        let today = sameSplit.filter { $0.at >= start }
        let baseline = sameSplit.last { $0.at < start }
        return WingHistory(points: (baseline.map { [$0.rp] } ?? []) + today.map(\.rp))
    }
    static func example(now: Date = .now) -> WingSnapshot {
        let rank = WingRank(player: "Krispy", tier: "Diamond", division: 3, rp: 13460, season: nil, split: nil,
                            goal: "Master", target: 16000, splitEnd: now.addingTimeInterval(22 * 86400), icon: nil)
        let values = [13101, 13124, 13320, 13271, 13354, 13316, 13460]
        let start = max(Calendar.current.startOfDay(for: now), now.addingTimeInterval(-7200))
        return .init(rank: rank, rankAt: now,
                     maps: [.ranked: [.init(map: "World's Edge", start: now.addingTimeInterval(-1200), end: now.addingTimeInterval(2400))]],
                     mapsAt: now, history: values.enumerated().map { index, rp in
                        WingPoint(at: start.addingTimeInterval(now.timeIntervalSince(start) * Double(index) / 6),
                                  rp: rp, season: nil, split: nil)
                     })
    }
}

enum WingFailure: String, Error, Codable, Sendable {
    case unauthorized, playerNotFound, rateLimited, unsupported, network, invalidResponse, noConfiguration, storage
    func title(_ l: WingLanguage) -> String {
        switch self {
        case .unauthorized: l.t("ALS отклонил API-ключ.", "ALS rejected the API key.")
        case .playerNotFound: l.t("Игрок не найден. Проверь UID и платформу.", "Player not found. Check the UID and platform.")
        case .rateLimited: l.t("Лимит запросов ALS. Попробуй позже.", "ALS rate limit reached. Try again later.")
        case .unsupported: l.t("Данные сейчас недоступны.", "Data is currently unavailable.")
        case .network: l.t("Не удалось подключиться к ALS.", "Couldn’t connect to ALS.")
        case .invalidResponse: l.t("ALS вернул неожиданные данные.", "ALS returned unexpected data.")
        case .noConfiguration: l.t("Укажи UID и ключ в Krispy.", "Set your UID and API key in Krispy.")
        case .storage: l.t("Нет доступа к общим настройкам. Проверь подпись приложения.", "Shared storage unavailable. Check app signing.")
        }
    }
}

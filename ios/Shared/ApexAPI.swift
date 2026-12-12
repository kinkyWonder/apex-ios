import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class NoCredentialRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct WingAPI {
    static let source = URL(string: "https://apexlegendsstatus.com/")!
    private static func makeSession(timeout: TimeInterval) -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = min(10, timeout)
        config.timeoutIntervalForResource = timeout
        config.urlCache = nil
        config.httpShouldSetCookies = false
        return URLSession(configuration: config, delegate: NoCredentialRedirect(), delegateQueue: nil)
    }
    private static let session = makeSession(timeout: 14)
    private static let widgetSession = makeSession(timeout: 2.5)

    struct ResponseFailure: Error {
        let kind: WingFailure
        var retry: TimeInterval? = nil
    }
    let key: String
    var widget = false

    private func request(_ path: String, parameters: [String: String] = [:]) async throws -> [String: Any] {
        var url = URLComponents()
        url.scheme = "https"
        url.host = "api.apexlegendsstatus.com"
        url.path = path
        if !parameters.isEmpty {
            url.queryItems = parameters.sorted { $0.key < $1.key }.map { .init(name: $0.key, value: $0.value) }
        }
        guard let endpoint = url.url else { throw ResponseFailure(kind: .invalidResponse) }
        var request = URLRequest(url: endpoint)
        request.setValue(key, forHTTPHeaderField: "Authorization")
        // ALS uses Apache content negotiation; an application/json-only header can return HTTP 406.
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("KrispyIOS/1.0", forHTTPHeaderField: "User-Agent")
        let data: Data, reply: URLResponse
        do {
            (data, reply) = try await (widget ? Self.widgetSession : Self.session).data(for: request)
        } catch { throw ResponseFailure(kind: .network) }
        guard let http = reply as? HTTPURLResponse else { throw ResponseFailure(kind: .invalidResponse) }
        switch http.statusCode {
        case 200...299: break
        case 401, 403: throw ResponseFailure(kind: .unauthorized)
        case 404 where path == "/bridge": throw ResponseFailure(kind: .playerNotFound)
        case 429:
            let seconds = http.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init) ?? 60
            throw ResponseFailure(kind: .rateLimited, retry: seconds.isFinite ? min(86_400, max(60, seconds)) : 60)
        case 400, 404, 406: throw ResponseFailure(kind: .unsupported)
        default: throw ResponseFailure(kind: .network)
        }
        guard data.count <= 4_194_304, let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw ResponseFailure(kind: .invalidResponse)
        }
        if let message = WingDecode.string(body["Error"] ?? body["error"])?.lowercased() {
            if message.contains("not found") { throw ResponseFailure(kind: .playerNotFound) }
            if message.contains("key") || message.contains("auth") { throw ResponseFailure(kind: .unauthorized) }
            throw ResponseFailure(kind: .unsupported)
        }
        return body
    }

    func rank(_ settings: WingSettings) async throws -> WingRank {
        let raw = try await request("/bridge", parameters: ["uid": settings.uid, "platform": settings.platform.rawValue, "version": "5"])
        guard let rank = WingDecode.rank(raw, at: .now) else { throw ResponseFailure(kind: .invalidResponse) }
        return rank
    }
    func maps() async throws -> [WingMode: [WingSlot]] {
        let raw = try await request("/maprotation", parameters: ["version": "2"])
        let maps = WingDecode.maps(raw, at: .now)
        guard !maps.isEmpty else { throw ResponseFailure(kind: .unsupported) }
        return maps
    }
    func predator(_ platform: WingPlatform) async throws -> Int? {
        let raw = try await request("/predator")
        return WingDecode.predator(raw, platform: platform)
    }
}

enum WingDecode {
    static func dict(_ x: Any?) -> [String: Any] { x as? [String: Any] ?? [:] }
    static func string(_ x: Any?) -> String? {
        guard let s = x as? String else { return nil }
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
    static func integer(_ x: Any?) -> Int? {
        if let n = x as? Int, n >= 0 { return n }
        if let s = string(x), let n = Int(s), n >= 0 { return n }
        return nil
    }
    static func date(_ x: Any?) -> Date? {
        if var time = integer(x) {
            if time > 9_999_999_999 { time /= 1000 }
            guard (1_500_000_000...4_200_000_000).contains(time) else { return nil }
            return Date(timeIntervalSince1970: TimeInterval(time))
        }
        if let text = string(x) {
            let formatter = ISO8601DateFormatter()
            if let d = formatter.date(from: text) { return d }
            formatter.formatOptions.insert(.withFractionalSeconds)
            return formatter.date(from: text)
        }
        return nil
    }

    static func rank(_ raw: [String: Any], at now: Date) -> WingRank? {
        let global = dict(raw["global"])
        let fields = dict(global["rank"])
        guard let rp = integer(fields["rankScore"]), rp < 100_000_000,
              let name = string(fields["rankName"]), name.count <= 28 else { return nil }
        let tiers = ["rookie": "Rookie", "bronze": "Bronze", "silver": "Silver", "gold": "Gold",
                     "platinum": "Platinum", "diamond": "Diamond", "master": "Master",
                     "masters": "Master", "apex predator": "Apex Predator", "predator": "Apex Predator",
                     "unranked": "Unranked", "not ranked": "Unranked"]
        let tier = tiers[name.lowercased()] ?? name
        let division = ["Rookie", "Bronze", "Silver", "Gold", "Platinum", "Diamond"].contains(tier)
            ? integer(fields["rankDiv"]).flatMap { (1...4).contains($0) ? $0 : nil } : nil
        let rankedSeason = string(fields["rankedSeason"] ?? fields["rankSeason"]) ?? ""
        let seasonFields = rankedSeason.lowercased().split { !$0.isNumber }.compactMap { Int($0) }
        let season = integer(fields["season"]) ?? seasonFields.first
        let split = integer(fields["rankedSplit"] ?? fields["rankSplit"]) ?? seasonFields.dropFirst().first
        let meta = dict(fields["rankedSeasonMeta"])
        var end: Date?
        if let start = date(meta["start"]), let stop = date(meta["end"]), start <= now, now < stop {
            end = stop
        }
        let target = goal(tier, division: division, rp: rp, season: season)
        return WingRank(player: string(global["name"]), tier: tier, division: division, rp: rp, season: season,
                        split: split, goal: target?.0, target: target?.1, splitEnd: end,
                        icon: string(fields["rankImg"] ?? fields["rankImage"]))
    }

    static func goal(_ tier: String, division: Int?, rp: Int, season: Int?) -> (String, Int?)? {
        if tier == "Master" { return ("Apex Predator", nil) }
        // Season 31 division widths. Refuse to invent future season targets.
        guard season == 31, let division else { return nil }
        let widths: [(String, [Int])] = [
            ("Rookie", [250, 250, 250, 250]), ("Bronze", [500, 500, 500, 500]),
            ("Silver", [500, 500, 750, 750]), ("Gold", [750, 750, 750, 750]),
            ("Platinum", [750, 750, 1000, 1000]), ("Diamond", [1000, 1000, 1000, 1000])
        ]
        guard let i = widths.firstIndex(where: { $0.0 == tier }) else { return nil }
        let lowerTier = widths.prefix(i).flatMap { $0.1 }.reduce(0, +)
        let position = 4 - division
        let lowerDiv = lowerTier + widths[i].1.prefix(position).reduce(0, +)
        let upperDiv = lowerDiv + widths[i].1[position]
        guard lowerDiv <= rp, rp < upperDiv else { return nil }
        return (i+1 < widths.count ? widths[i+1].0 : "Master", lowerTier + widths[i].1.reduce(0, +))
    }

    static func predator(_ raw: [String: Any], platform: WingPlatform) -> Int? {
        let root = raw["RP"].map { dict($0) } ?? raw
        let row = dict(root[platform.rawValue])
        guard let rp = integer(row["val"] ?? row["rp"] ?? root[platform.rawValue]), rp >= 16_000, rp < 100_000_000 else { return nil }
        return rp
    }

    static func maps(_ raw: [String: Any], at now: Date) -> [WingMode: [WingSlot]] {
        let source = raw["data"].map { dict($0) } ?? raw
        let br = dict(source["battle_royale"] ?? source["br"])
        let ltm = dict(source["ltm"])
        let ltmCurrent = dict(ltm["current"])
        let labels = [ltm, ltmCurrent].flatMap { row in
            ["map", "name", "mode", "eventName", "event_name"].compactMap { string(row[$0]) }
        }.joined(separator: " ").lowercased()
        let knownWildcard = labels.contains("wildcard") || labels.contains("wild card") || labels.contains("freestyle")
        let rows: [WingMode: [String: Any]] = [
            .ranked: dict(source["ranked"] ?? br["ranked"]),
            .pubs: dict(source["pubs"] ?? br["pubs"] ?? source["battle_royale"] ?? source["br"]),
            .wildcard: dict(source["wildcard"] ?? source["wild_card"] ?? source["freestyle"] ?? (knownWildcard ? ltm : [:]))
        ]
        var out: [WingMode: [WingSlot]] = [:]
        for (mode, rawRow) in rows {
            let row = rawRow["data"].map { dict($0) } ?? rawRow
            var slots = [dict(row["current"]), dict(row["next"])]
            for key in ["schedule", "upcoming", "rotation"] {
                slots.append(contentsOf: (row[key] as? [[String: Any]] ?? []).prefix(128))
            }
            var seen = Set<String>()
            let decoded = slots.compactMap { slot -> WingSlot? in
                guard var name = string(slot["map"] ?? slot["name"] ?? slot["mapName"]), name.count <= 96,
                      let start = date(slot["start"] ?? slot["startTimestamp"] ?? slot["startDate"]),
                      let end = date(slot["end"] ?? slot["endTimestamp"] ?? slot["endDate"]),
                      start < end, end > now else { return nil }
                if mode == .wildcard {
                    name = name.replacingOccurrences(of: #"\s+[–-]\s+(?:Wildcard|Freestyle)$"#,
                                                     with: "", options: [.regularExpression, .caseInsensitive])
                }
                guard !["unknown", "none", "n/a", "no map"].contains(name.lowercased()) else { return nil }
                let identity = "\(name)|\(start.timeIntervalSince1970)|\(end.timeIntervalSince1970)"
                guard seen.insert(identity).inserted else { return nil }
                return .init(map: name, start: start, end: end, asset: string(slot["asset"] ?? slot["image"]))
            }.sorted { $0.start < $1.start }
            if !decoded.isEmpty { out[mode] = decoded }
        }
        return out
    }
}

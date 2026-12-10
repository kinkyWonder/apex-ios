import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Public ALS schedule supplements /maprotation v2, which can include only
/// the current slot and the next one. This request never includes the API key.
enum WingPublicRotation {
    private static let paths: [WingMode: String] = [
        .ranked: "battle_royale/ranked",
        .pubs: "battle_royale/pubs",
        .wildcard: "wildcard/pubs"
    ]
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        config.httpShouldSetCookies = false
        return URLSession(configuration: config)
    }()

    static func augment(_ api: [WingMode: [WingSlot]], at now: Date) async -> [WingMode: [WingSlot]] {
        let missing = WingMode.allCases.filter { mode in
            let slots = api[mode] ?? []
            return slots.count <= 2 || !slots.contains { $0.start <= now && now < $0.end }
        }
        guard !missing.isEmpty else { return api }
        return await withTaskGroup(of: (WingMode, [WingSlot]).self, returning: [WingMode: [WingSlot]].self) { tasks in
            for mode in missing {
                tasks.addTask { (mode, await fetch(mode, at: now)) }
            }
            var result = api
            for await (mode, published) in tasks {
                guard let webCurrent = published.last(where: { $0.start <= now && now < $0.end }) else { continue }
                if let listed = api[mode]?.last(where: { $0.start <= now && now < $0.end }),
                   (listed.key != webCurrent.key || abs(listed.end.timeIntervalSince(webCurrent.end)) > 60) { continue }
                for slot in published {
                    if !(result[mode] ?? []).contains(where: { abs($0.start.timeIntervalSince(slot.start)) < 60 }) {
                        result[mode, default: []].append(slot)
                    }
                }
                result[mode]?.sort { $0.start < $1.start }
            }
            return result
        }
    }

    private static func fetch(_ mode: WingMode, at now: Date) async -> [WingSlot] {
        guard let path = paths[mode],
              let url = URL(string: "https://apexlegendsstatus.com/current-map/" + path) else { return [] }
        var request = URLRequest(url: url)
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        request.setValue("WingmanIOS/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url?.host == "apexlegendsstatus.com", data.count <= 1_000_000,
              let html = String(data: data, encoding: .utf8) else { return [] }
        return parse(html, at: now)
    }

    static func parse(_ html: String, at now: Date) -> [WingSlot] {
        guard let heading = try? NSRegularExpression(pattern: #"<h[34]\b[^>]*>\s*([^<>]{1,120})\s*</h[34]>"#, options: .caseInsensitive),
              let timestamp = try? NSRegularExpression(pattern: #"<span\b[^>]*\bdata-tz\s*=\s*["']([0-9]{10})["']"#, options: .caseInsensitive)
        else { return [] }
        let source = html as NSString
        let hits = heading.matches(in: html, range: NSRange(location: 0, length: source.length))
        var slots: [WingSlot] = []
        for (index, label) in hits.prefix(150).enumerated() {
            let from = NSMaxRange(label.range)
            let to = index + 1 < hits.count ? hits[index + 1].range.location : source.length
            let times = timestamp.matches(in: html, range: NSRange(location: from, length: min(2500, to - from)))
            guard times.count >= 2,
                  let a = Double(source.substring(with: times[0].range(at: 1))),
                  let b = Double(source.substring(with: times[1].range(at: 1))),
                  a < b, b - a <= 8 * 86400, b > now.timeIntervalSince1970 else { continue }
            let name = source.substring(with: label.range(at: 1))
                .replacingOccurrences(of: "&apos;", with: "'").replacingOccurrences(of: "&#039;", with: "'")
                .replacingOccurrences(of: "&#39;", with: "'").replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: #"\s+[–-]\s+(?:Wildcard|Freestyle)$"#, with: "", options: [.regularExpression, .caseInsensitive])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            slots.append(.init(map: name, start: Date(timeIntervalSince1970: a), end: Date(timeIntervalSince1970: b)))
        }
        return slots.sorted { $0.start < $1.start }
    }
}

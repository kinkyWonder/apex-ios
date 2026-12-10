import Foundation
import Security
import ImageIO

enum WingStore {
    private static let service = "com.kinkywonder.apexios.token"
    private static var sideloadGroup: String? {
        let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        return KrispySigningGroups.sideloadGroup(configured: info("KrispyAppGroup"), provisioned: groups)
    }
    static var groupID: String? { sideloadGroup ?? info("KrispyAppGroup") }
    // A real App Groups entitlement also grants the group as a Keychain access
    // group. This avoids dependence on the original team prefix after re-signing.
    private static var keychainGroup: String? { sideloadGroup ?? info("KrispyKeychainGroup") }
    private static func info(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !value.isEmpty, !value.contains("$(") else { return nil }
        return value
    }
    static var root: URL? {
        groupID.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }
    }
    static var sharedAvailable: Bool { root != nil }
    private static func save<T: Encodable>(_ value: T, file: String) throws {
        guard let root else { throw WingFailure.storage }
        try JSONEncoder().encode(value).write(to: root.appendingPathComponent(file), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    private static func load<T: Decodable>(_ type: T.Type, file: String) -> T? {
        guard let path = root?.appendingPathComponent(file), let data = try? Data(contentsOf: path) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    static func settings() -> WingSettings { load(WingSettings.self, file: "settings.json") ?? WingSettings() }
    static func save(_ settings: WingSettings) throws { try save(settings, file: "settings.json") }
    static func snapshot(for settings: WingSettings) -> WingSnapshot {
        guard let data = load(WingSnapshot.self, file: "snapshot.json"), data.account == settings.account else {
            return WingSnapshot(account: settings.account)
        }
        return data
    }
    static func save(_ snapshot: WingSnapshot) throws { try save(snapshot, file: "snapshot.json") }

    private static func keyQuery() -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
            kSecAttrAccount as String: "als", kSecAttrSynchronizable as String: false
        ]
        if let keychainGroup { query[kSecAttrAccessGroup as String] = keychainGroup }
        return query
    }
    static func token() -> String? {
        var query = keyQuery()
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnData as String] = true
        var value: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess, let bytes = value as? Data else { return nil }
        return String(data: bytes, encoding: .utf8)
    }
    static func setToken(_ token: String) throws {
        let query = keyQuery()
        let values = [kSecValueData as String: Data(token.utf8)]
        let result = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if result == errSecSuccess { return }
        if result == errSecItemNotFound {
            var insert = query.merging(values) { _, rhs in rhs }
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            if SecItemAdd(insert as CFDictionary, nil) == errSecSuccess { return }
        }
        throw WingFailure.storage
    }
    static func deleteToken() throws {
        let status = SecItemDelete(keyQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw WingFailure.storage }
    }
}

enum WingArtwork {
    struct Catalog: Decodable {
        var maps: [String: String]
        var ranks: [String: String]
    }
    static let catalog: Catalog = {
        let url = Bundle.main.url(forResource: "catalog", withExtension: "json", subdirectory: "assets")
        guard let url, let data = try? Data(contentsOf: url), let parsed = try? JSONDecoder().decode(Catalog.self, from: data) else {
            return .init(maps: [:], ranks: [:])
        }
        return parsed
    }()
    static func rankFile(_ tier: String, division: Int? = nil) -> String {
        let key = WingSlot.key(tier)
        return "rank-" + key + (division.map { "-\($0)" } ?? "")
    }
    static func mapFile(_ slot: WingSlot) -> String { "map-" + slot.key }
    static func path(_ file: String) -> URL? {
        guard !(file.contains("/") || file.contains("..")), let root = WingStore.root else { return nil }
        return root.appendingPathComponent("art", isDirectory: true).appendingPathComponent(file + ".png")
    }
    private static func assetURL(_ remote: String?, catalog: String?) -> URL? {
        if let remote, let url = URL(string: remote), url.scheme == "https",
           url.user == nil, url.password == nil, url.port == nil,
           let host = url.host?.lowercased(),
           ["apexlegendsstatus.com", "mozambiquehe.re", "apexlegendsapi.com"].contains(where: {
               host == $0 || host.hasSuffix("." + $0)
           }) { return url }
        guard let catalog, let url = URL(string: catalog), url.scheme == "https", url.user == nil, url.password == nil else { return nil }
        return url
    }
    static func store(_ remote: String?, fallback catalogURL: String?, as name: String, now: Date) async {
        guard let file = path(name), let url = assetURL(remote, catalog: catalogURL) else { return }
        let cached = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if let cached, now.timeIntervalSince(cached) < 14 * 86400 { return }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 8
        config.httpShouldSetCookies = false
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              data.count <= 6_291_456,
              let src = CGImageSourceCreateWithData(data as CFData, nil) else {
            if remote != nil, let catalogURL, catalogURL != remote {
                await store(nil, fallback: catalogURL, as: name, now: now)
            }
            return
        }
        let isMap = name.hasPrefix("map-")
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: isMap ? 620 : 192,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary),
              let png = CFDataCreateMutable(nil, 0),
              let output = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(output, image, nil)
        guard CGImageDestinationFinalize(output) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (png as Data).write(to: file, options: [.atomic])
    }
    static func cache(rank: WingRank?, maps: [WingMode: [WingSlot]], now: Date) async {
        await withTaskGroup(of: Void.self) { jobs in
            if let rank {
                let key = WingSlot.key(rank.tier)
                let exact = rank.division.flatMap { catalog.ranks[key + "-\($0)"] }
                jobs.addTask { await store(rank.icon, fallback: exact ?? catalog.ranks[key], as: rankFile(rank.tier, division: rank.division), now: now) }
                if let goal = rank.goal {
                    jobs.addTask { await store(nil, fallback: catalog.ranks[WingSlot.key(goal)], as: rankFile(goal), now: now) }
                }
            }
            var seen = Set<String>()
            for mode in WingMode.allCases {
                for slot in (maps[mode] ?? []).prefix(2) where seen.insert(slot.key).inserted {
                    jobs.addTask { await store(slot.asset, fallback: catalog.maps[slot.key], as: mapFile(slot), now: now) }
                }
            }
        }
    }
}

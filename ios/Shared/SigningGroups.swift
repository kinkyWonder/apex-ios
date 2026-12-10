import Foundation

/// AltStore adds the provisioning profile’s actual group IDs to each installed
/// bundle. Only accept this project's original group or its team-scoped variant.
enum KrispySigningGroups {
    static func sideloadGroup(configured: String?, provisioned: [String]) -> String? {
        guard let configured, configured.hasPrefix("group.") else { return nil }
        if provisioned.contains(configured) { return configured }
        let prefix = configured + "."
        let candidates = Set(provisioned.filter {
            guard $0.hasPrefix(prefix) else { return false }
            let suffix = $0.dropFirst(prefix.count)
            return suffix.utf8.count == 10 && suffix.utf8.allSatisfy {
                (48...57).contains($0) || (65...90).contains($0)
            }
        })
        return candidates.count == 1 ? candidates.first : nil
    }
}

import Foundation

@main
enum CoreSmoke {
    static func main() {
        let start = 1_797_000_000, end = 1_798_000_000
        let now = Date(timeIntervalSince1970: Double(start + 300))
        let fields: [String: Any] = [
            "rankScore": "13200", "rankName": "Diamond", "rankDiv": 3,
            "rankedSeason": "season31_split_1",
            "rankedSeasonMeta": ["start": start, "end": end*1000],
            "rankImg": "https://apexlegendsstatus.com/assets/ranks/icons/opt/diamond3.png"
        ]
        let payload = ["global": ["name": "Fixture", "rank": fields]]
        let rank = WingDecode.rank(payload, at: now)!
        precondition(rank.name == "Diamond III" && rank.rp == 13200 && rank.split == 1 && rank.season == 31)
        precondition(rank.splitEnd?.timeIntervalSince1970 == Double(end))
        precondition(rank.remaining == 2800)
        precondition(WingDecode.rank(payload, at: Date(timeIntervalSince1970: Double(end)))?.splitEnd == nil)
        precondition(WingDecode.goal("Diamond", division: 3, rp: 13200, season: 32) == nil)
        precondition(WingDecode.predator(["RP": ["PC": ["val": 20_000]]], platform: .pc) == 20_000)

        let nowEpoch = Int(now.timeIntervalSince1970)
        let raw: [String: Any] = [
            "ranked": ["current": ["map": "World’s Edge", "start": nowEpoch-60, "end": nowEpoch+120]],
            "battle_royale": ["next": ["map": "Storm Point", "start": nowEpoch+120, "end": nowEpoch+240]],
            "ltm": ["current": ["map": "Bot Royale", "start": nowEpoch-60, "end": nowEpoch+120]],
            "wildcard": ["current": ["map": "Olympus - Freestyle", "start": nowEpoch-60, "end": nowEpoch+120]]
        ]
        let maps = WingDecode.maps(raw, at: now)
        precondition(maps.count == 3)
        precondition(maps[.ranked]?.first?.title(.ru) == "Край света")
        precondition(maps[.wildcard]?.first?.title(.en) == "Olympus")
        precondition(!WingSnapshot().shouldRefreshWidget(maps: false, at: now, period: 900))
        var cached = WingSnapshot(rankAt: now.addingTimeInterval(-901), mapsAt: now)
        precondition(cached.shouldRefreshWidget(maps: false, at: now, period: 900))
        precondition(!cached.shouldRefreshWidget(maps: true, at: now, period: 900))
        cached.attemptAt = now.addingTimeInterval(-1)
        precondition(!cached.shouldRefreshWidget(maps: false, at: now, period: 900))
        cached.attemptAt = nil
        cached.retryAt = now.addingTimeInterval(60)
        precondition(!cached.shouldRefreshWidget(maps: false, at: now, period: 900))
        var data = WingSnapshot(maps: maps)
        precondition(data.current(.pubs, at: now) == nil)
        precondition(data.upcoming(.pubs, at: now).first?.key == "storm-point")
        let sameDay = Calendar.current.startOfDay(for: now).addingTimeInterval(400)
        data.record(rank, at: sameDay)
        var r2 = rank
        r2.rp += 100
        data.record(r2, at: sameDay.addingTimeInterval(1))
        precondition(data.today(sameDay.addingTimeInterval(2)).delta == 100)
        r2.split = 2
        r2.rp = 11_100
        data.record(r2, at: sameDay.addingTimeInterval(3))
        precondition(data.today(sameDay.addingTimeInterval(4)).delta == 0)
        let html = """
        <h3>World&#039;s Edge</h3><span data-tz="\(nowEpoch-60)">A</span><span data-tz="\(nowEpoch+120)">B</span>
        <h3>Olympus</h3><span data-tz="\(nowEpoch+120)">C</span><span data-tz="\(nowEpoch+240)">D</span>
        """
        precondition(WingPublicRotation.parse(html, at: now).map(\.key) == ["worlds-edge", "olympus"])
        let group = "group.com.kinkywonder.apexios"
        precondition(KrispySigningGroups.sideloadGroup(configured: group, provisioned: []) == nil)
        precondition(KrispySigningGroups.sideloadGroup(configured: group, provisioned: [group + ".A1B2C3D4E5"]) == group + ".A1B2C3D4E5")
        precondition(KrispySigningGroups.sideloadGroup(configured: group, provisioned: [group, "group.com.altstore.X1X2X3X4X5"]) == group)
        precondition(KrispySigningGroups.sideloadGroup(configured: group, provisioned: [group + ".A1B2C3D4E5", group + ".A1B2C3D4E6"]) == nil)
        precondition(KrispySigningGroups.sideloadGroup(configured: group, provisioned: [group + ".bad"]) == nil)
        let defaults = WingSettings(uid: "123456", theme: .glass, mapMode: .ranked)
        let rankWidget = defaults.withWidgetPresentation(theme: .classic, mapMode: nil)
        let mapWidget = defaults.withWidgetPresentation(theme: nil, mapMode: .wildcard)
        precondition(rankWidget.theme == .classic && rankWidget.mapMode == .ranked)
        precondition(mapWidget.theme == .glass && mapWidget.mapMode == .wildcard)
        precondition(defaults.theme == .glass && defaults.mapMode == .ranked)
        precondition(rankWidget.account == defaults.account && mapWidget.account == defaults.account)
        print("Krispy iOS core smoke passed")
    }
}

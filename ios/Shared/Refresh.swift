import Foundation

actor WingRefresher {
    static let shared = WingRefresher()
    private var running: [String: Task<WingSnapshot, Never>] = [:]

    func refresh(_ settings: WingSettings, period: TimeInterval, force: Bool = false) async -> WingSnapshot {
        var snapshot = WingStore.snapshot(for: settings)
        guard settings.hasUID, let token = WingStore.token(), !token.isEmpty else { return snapshot }
        if let task = running[settings.account] { return await task.value }
        let now = Date()
        if let retry = snapshot.retryAt, retry > now { return snapshot }
        if let attempt = snapshot.attemptAt, now.timeIntervalSince(attempt) < (force ? 10 : period) { return snapshot }
        snapshot.attemptAt = now
        try? WingStore.save(snapshot)
        let task = Task {
            await Self.update(snapshot, settings: settings, token: token)
        }
        running[settings.account] = task
        let value = await task.value
        running[settings.account] = nil
        return value
    }

    // The full app sync can involve several requests, sleeps, and artwork downloads.
    // SpringBoard only needs one small update and must always get a usable cached entry.
    func refreshForWidget(_ settings: WingSettings, maps: Bool) async -> WingSnapshot {
        var before = WingStore.snapshot(for: settings)
        let now = Date()
        guard before.shouldRefreshWidget(maps: maps, at: now, period: settings.widgetInterval),
              !widgetBusy, running[settings.account] == nil,
              settings.hasUID, let token = WingStore.token(), !token.isEmpty else { return before }
        widgetBusy = true
        defer { widgetBusy = false }
        before.attemptAt = now
        try? WingStore.save(before)

        let api = WingAPI(key: token, widget: true)
        do {
            if maps {
                let fresh = try await api.maps()
                guard WingStore.settings().account == settings.account, WingStore.token() == token else {
                    return WingSnapshot(account: settings.account)
                }
                var result = WingStore.snapshot(for: settings)
                for (mode, slots) in fresh {
                    let later = (result.maps[mode] ?? []).filter { old in
                        old.start >= (slots.last?.end ?? now) && old.end > now
                    }
                    result.maps[mode] = slots + later
                }
                result.mapsAt = .now
                result.mapError = nil
                try? WingStore.save(result)
                return result
            }
            var rank = try await api.rank(settings)
            guard WingStore.settings().account == settings.account, WingStore.token() == token else {
                return WingSnapshot(account: settings.account)
            }
            var result = WingStore.snapshot(for: settings)
            if let previous = result.rank, rank.tier == "Master", previous.tier == "Master",
               rank.season == previous.season, rank.split == previous.split {
                rank.target = previous.target
            }
            result.rank = rank
            result.rankAt = .now
            result.rankError = nil
            result.record(rank, at: .now)
            try? WingStore.save(result)
            return result
        } catch {
            guard WingStore.settings().account == settings.account, WingStore.token() == token else {
                return WingSnapshot(account: settings.account)
            }
            var result = WingStore.snapshot(for: settings)
            if let retry = (error as? WingAPI.ResponseFailure)?.retry {
                result.retryAt = Date().addingTimeInterval(retry)
                try? WingStore.save(result)
            }
            return result
        }
    }

    private var widgetBusy = false

    private static func update(_ previous: WingSnapshot, settings: WingSettings, token: String) async -> WingSnapshot {
        let api = WingAPI(key: token)
        let now = Date()
        var data = previous
        data.retryAt = nil
        do {
            let fresh = try await api.rank(settings)
            data.rank = fresh
            data.rankAt = now
            data.rankError = nil
            data.record(fresh, at: now)
        } catch {
            let failure = error as? WingAPI.ResponseFailure
            data.rankError = failure?.kind ?? .network
            if let retry = failure?.retry { data.retryAt = now.addingTimeInterval(retry) }
        }
        if data.retryAt == nil && data.rankError != .unauthorized {
            try? await Task.sleep(for: .seconds(2.15))
            let existing: [WingMode: [WingSlot]]
            do {
                existing = try await api.maps()
                data.mapError = nil
            } catch {
                existing = [:]
                let failure = error as? WingAPI.ResponseFailure
                data.mapError = failure?.kind ?? .network
                if let retry = failure?.retry { data.retryAt = now.addingTimeInterval(retry) }
            }
            if data.retryAt == nil, data.mapError != .unauthorized {
                let fresh = await WingPublicRotation.augment(existing, at: .now)
                if !fresh.isEmpty {
                    for (mode, slots) in fresh { data.maps[mode] = slots }
                    data.mapsAt = now
                    data.mapError = nil
                }
            }
        }
        if data.retryAt == nil, data.rankError == nil, data.rank?.tier == "Master" {
            try? await Task.sleep(for: .seconds(2.15))
            do { data.rank?.target = try await api.predator(settings.platform) }
            catch {
                if let retry = (error as? WingAPI.ResponseFailure)?.retry { data.retryAt = now.addingTimeInterval(retry) }
                if data.rank?.season == previous.rank?.season, data.rank?.split == previous.rank?.split {
                    data.rank?.target = previous.rank?.target
                }
            }
        }
        // Never leak one account's state to widgets after switching/clearing credentials.
        guard WingStore.settings().account == settings.account, WingStore.token() == token else {
            return WingStore.snapshot(for: WingStore.settings())
        }
        do { try WingStore.save(data) } catch { data.rankError = .storage }
        await WingArtwork.cache(rank: data.rank, maps: data.maps, now: now)
        return data
    }
}

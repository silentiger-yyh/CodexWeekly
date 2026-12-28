import Foundation

// A confirmed missing weekly window invalidates any older on-disk quota.
// Only a new online reading may re-enable fallback for this account.
struct QuotaState {
    private(set) var quota: WeeklyQuota?
    private(set) var error: String?
    private(set) var allowsCache = true

    mutating func accept(_ result: QuotaResult, cached: WeeklyQuota?) {
        switch result {
        case .current(let reading):
            quota = reading
            allowsCache = true
            error = nil
        case .noWeek:
            allowsCache = false
            quota = nil
            error = "当前账户没有周额度"
        case .unavailable(let message):
            if allowsCache, let cached, cached.observed > (quota?.observed ?? .distantPast) {
                quota = cached
            }
            error = message
        }
    }

    mutating func expire(at now: Date) {
        if let quota, quota.reset <= now { self.quota = nil }
    }

    func isStale(at now: Date) -> Bool {
        guard let quota else { return false }
        return error != nil || now.timeIntervalSince(quota.observed) >= 120
    }
}

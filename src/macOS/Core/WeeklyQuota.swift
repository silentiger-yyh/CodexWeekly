import Foundation
import CoreFoundation

// Both Codex protocols express resets as Unix seconds. A short usage window
// must never be substituted for a weekly window, even when it is the only one.
struct WeeklyQuota {
    typealias Object = [String: Any]
    static let minutes = 7 * 24 * 60
    static let interval: TimeInterval = 30
    let left: Double
    let reset: Date
    let observed: Date

    func target(_ now: Date) -> Double {
        min(100, max(0, 100 * reset.timeIntervalSince(now) / (Double(Self.minutes) * 60)))
    }
    static func percent(_ x: Double) -> String {
        let tenths = Int((10 * min(100, max(0, x))).rounded())
        return String(tenths / 10) + (tenths % 10 == 0 ? "" : ".\(tenths % 10)") + "%"
    }
    static func number(_ value: Any?) -> Double? {
        guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
            n.doubleValue.isFinite
        else { return nil }
        return n.doubleValue
    }
    static func parse(_ bucket: Object?, at now: Date, local: Bool = false) -> WeeklyQuota? {
        guard let bucket = bucket else { return nil }
        let id = bucket[local ? "limit_id" : "limitId"]
        if let id = id, !(id is NSNull), id as? String != "codex" { return nil }
        for key in ["primary", "secondary"] {
            guard let slot = bucket[key] as? Object,
                number(slot[local ? "window_minutes" : "windowDurationMins"]) == Double(minutes),
                let used = number(slot[local ? "used_percent" : "usedPercent"]),
                let unix = number(slot[local ? "resets_at" : "resetsAt"]),
                unix > 0, unix <= 253402300799
            else { continue }
            let end = Date(timeIntervalSince1970: unix)
            if end <= now || end.timeIntervalSince(now) > Double(minutes + 2) * 60 { continue }
            return WeeklyQuota(left: min(100, max(0, 100 - used)), reset: end, observed: now)
        }
        return nil
    }
    static func api(_ result: Object, at now: Date) -> WeeklyQuota? {
        let buckets = result["rateLimitsByLimitId"] as? Object
        return parse((buckets?["codex"] ?? result["rateLimits"]) as? Object, at: now)
    }
    static func event(_ data: Data, now: Date) -> WeeklyQuota? {
        guard data.count <= 65536, let root = try? JSONSerialization.jsonObject(with: data) as? Object,
            root["type"] as? String == "event_msg", let payload = root["payload"] as? Object,
            payload["type"] as? String == "token_count", let stamp = root["timestamp"] as? String
        else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = iso.date(from: stamp) ?? ISO8601DateFormatter().date(from: stamp),
            date.timeIntervalSince(now) <= 120,
            let q = parse(payload["rate_limits"] as? Object, at: date, local: true),
            q.reset > now
        else { return nil }
        return q
    }
}

enum QuotaResult {
    case current(WeeklyQuota)
    case noWeek
    case unavailable(String)
}

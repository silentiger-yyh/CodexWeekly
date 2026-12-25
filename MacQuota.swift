import Foundation
import CoreFoundation
import Darwin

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
              n.doubleValue.isFinite else { return nil }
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
                  unix > 0, unix <= 253402300799 else { continue }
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
              q.reset > now else { return nil }
        return q
    }
}

enum QuotaResult {
    case current(WeeklyQuota)
    case noWeek
    case unavailable(String)
}

enum MacSource {
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static func executable() -> URL? {
        let env = ProcessInfo.processInfo.environment
        var candidates = [env["CODEX_CLI"] ?? "",
            "/Applications/Codex.app/Contents/Resources/codex",
            home.appendingPathComponent("Applications/Codex.app/Contents/Resources/codex").path,
            "/opt/homebrew/bin/codex", "/usr/local/bin/codex",
            home.appendingPathComponent(".local/bin/codex").path]
        for path in (env["PATH"] ?? "").split(separator: ":") where path.hasPrefix("/") {
            candidates.append(String(path) + "/codex")
        }
        return candidates.first { path in
            var directory: ObjCBool = false
            return path.hasPrefix("/") && FileManager.default.fileExists(atPath: path, isDirectory: &directory)
                && !directory.boolValue && FileManager.default.isExecutableFile(atPath: path)
        }.map { URL(fileURLWithPath: $0) }
    }

    // The pipe is private to this one read. Do not load auth.json or store responses.
    static func fetch() -> QuotaResult {
        guard let binary = executable() else { return .unavailable("请安装 Codex 并登录") }
        let task = Process(), input = Pipe(), output = Pipe()
        task.executableURL = binary
        task.arguments = ["app-server", "--stdio"]
        task.currentDirectoryURL = home
        task.standardInput = input
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = [binary.deletingLastPathComponent().path, "/opt/homebrew/bin",
                                "/usr/local/bin", environment["PATH"] ?? "/usr/bin:/bin"].joined(separator: ":")
        task.environment = environment
        let writer = input.fileHandleForWriting, reader = output.fileHandleForReading
        func send(_ line: String) throws {
            try writer.write(contentsOf: Data((line + "\n").utf8))
        }
        do {
            try task.run()
            defer {
                try? writer.close()
                try? reader.close()
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) {
                    if task.isRunning { task.terminate() }
                }
            }
            try send(#"{"id":1,"method":"initialize","params":{"clientInfo":{"name":"weekly_quota_widget","title":"Weekly Quota","version":"1.19.0"}}}"#)
            let deadline = ProcessInfo.processInfo.systemUptime + 20
            var pending = Data(), sent = false
            var fd = pollfd(fd: reader.fileDescriptor, events: Int16(POLLIN), revents: 0)
            while true {
                let ms = Int32((deadline - ProcessInfo.processInfo.systemUptime) * 1000)
                if ms <= 0 { return .unavailable("查询超时") }
                let status = poll(&fd, 1, ms)
                if status < 0 && errno == EINTR { continue }
                if status <= 0 { return .unavailable("查询超时") }
                let chunk = reader.availableData
                if chunk.isEmpty { break }
                pending.append(chunk)
                if pending.count > 1048576 { break }
                while let lf = pending.firstIndex(of: 10) {
                    let line = pending[..<lf]
                    pending.removeSubrange(...lf)
                    guard let message = try? JSONSerialization.jsonObject(with: line) as? WeeklyQuota.Object,
                          let id = message["id"] as? Int else { continue }
                    if message["error"] != nil { return .unavailable("请检查 Codex 登录和网络") }
                    if id == 1 && !sent {
                        sent = true
                        try send(#"{"method":"initialized","params":{}}"#)
                        try send(#"{"id":2,"method":"account/rateLimits/read","params":{}}"#)
                    } else if id == 2 && sent, let result = message["result"] as? WeeklyQuota.Object {
                        guard let q = WeeklyQuota.api(result, at: Date()) else { return .noWeek }
                        return .current(q)
                    }
                }
            }
        } catch { return .unavailable("无法连接本机 Codex") }
        return .unavailable("请检查 Codex 登录和网络")
    }

    // Offline fallback. Check recent dated folders only and read a bounded tail.
    static func cached(now: Date = Date()) -> WeeklyQuota? {
        let custom = ProcessInfo.processInfo.environment["CODEX_HOME"] ?? ""
        let base = custom.hasPrefix("/") ? URL(fileURLWithPath: custom) : home.appendingPathComponent(".codex")
        let sessions = base.appendingPathComponent("sessions")
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy/MM/dd"
        var files: [(URL, Date)] = []
        for days in 0...8 {
            let dir = sessions.appendingPathComponent(fmt.string(from: now.addingTimeInterval(-86400 * Double(days))))
            let keys: Set<URLResourceKey> = [.contentModificationDateKey, .isRegularFileKey, .isSymbolicLinkKey]
            guard let items = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: Array(keys)) else { continue }
            for file in items where file.pathExtension == "jsonl" {
                if let v = try? file.resourceValues(forKeys: keys), v.isRegularFile == true, v.isSymbolicLink != true {
                    files.append((file, v.contentModificationDate ?? .distantPast))
                }
            }
        }
        var best: WeeklyQuota?
        for (url, _) in files.sorted(by: { $0.1 > $1.1 }).prefix(10) {
            guard let stream = try? FileHandle(forReadingFrom: url) else { continue }
            defer { try? stream.close() }
            do {
                let size = try stream.seekToEnd()
                let maxBytes = 512 * 1024
                try stream.seek(toOffset: size > UInt64(maxBytes) ? size - UInt64(maxBytes) : 0)
                guard let data = try stream.read(upToCount: maxBytes) else { continue }
                var end = data.endIndex
                while end > data.startIndex {
                    let sep = data[..<end].lastIndex(of: 10)
                    if sep == nil && size > UInt64(maxBytes) { break }
                    let start = sep.map { $0 + 1 } ?? data.startIndex
                    let line = data[start..<end]
                    if line.count <= 65536, line.range(of: Data("\"token_count\"".utf8)) != nil,
                       let q = WeeklyQuota.event(line, now: now) {
                        if q.observed > (best?.observed ?? .distantPast) { best = q }
                        break
                    }
                    end = sep ?? data.startIndex
                }
            } catch { continue }
        }
        return best
    }
}

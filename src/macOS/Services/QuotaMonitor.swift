import Foundation

// The widget has one monitor regardless of how many surfaces show the quota.
@MainActor
final class QuotaMonitor {
    enum Change { case loading, reading }

    var onChange: ((Change) -> Void)?
    private(set) var state = QuotaState()
    private(set) var syncing = false
    private(set) var suspended = false
    private var pollTimer: Timer?
    private var expiry: Timer?

    func suspend() {
        suspended = true
        pollTimer?.invalidate()
        pollTimer = nil
        expiry?.invalidate()
        expiry = nil
    }

    func resume() {
        suspended = false
        update()
        sync()
    }

    func sync() {
        guard !suspended else { return }
        // Re-arm after wake even if the pre-sleep request is still in flight.
        if pollTimer == nil {
            pollTimer = Timer.scheduledTimer(withTimeInterval: WeeklyQuota.interval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync() }
            }
            pollTimer?.tolerance = 0.3
        }
        guard !syncing else { return }
        syncing = true
        pollTimer?.fireDate = Date(timeIntervalSinceNow: WeeklyQuota.interval)
        if (state.quota?.reset ?? .distantPast) <= Date() { update() } else { onChange?(.loading) }

        let fallback = state.allowsCache
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = MacSource.fetch()
            let cached: WeeklyQuota?
            if case .unavailable = result, fallback { cached = MacSource.cached() } else { cached = nil }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.syncing = false
                self.state.accept(result, cached: cached)
                self.update()
            }
        }
    }

    private func update() {
        state.expire(at: Date())
        let reset = state.quota?.reset
        if expiry?.fireDate != reset || suspended {
            expiry?.invalidate()
            expiry = nil
        }
        if let reset, !suspended, expiry?.isValid != true {
            let timer = Timer(fire: reset, interval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.update()
                    self?.sync()
                }
            }
            expiry = timer
            RunLoop.main.add(timer, forMode: .common)
        }
        onChange?(.reading)
    }
}

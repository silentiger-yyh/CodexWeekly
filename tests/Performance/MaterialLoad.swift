import Darwin
import Foundation
import Metal
import QuartzCore

// Optional wall-clock run for machines without an active display. No settings,
// account access or windows. The measurement excludes WindowServer composition.
enum MaterialLoad {
    private static func cpuSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
            + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000_000
    }

    private static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { p in
            p.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        precondition(status == KERN_SUCCESS)
        return Double(info.phys_footprint) / 1_048_576
    }

    static func run(id: String, side: Int, seconds: Int) {
        guard let renderer = MaterialRenderer.offline(id) else { fatalError("Cannot open " + id) }
        let images = (0..<3).compactMap { _ in renderer.surface(side: side) }
        precondition(images.count == 3)
        let queue = DispatchQueue(label: "weekly.performance.playback", qos: .userInteractive)
        let clock = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        let done = DispatchSemaphore(value: 0)
        let slots = DispatchSemaphore(value: 2)
        var frame = MaterialFrame()
        frame.timing = SIMD4(0, 0.41, 0.68, MaterialFrame.samples(side: side))
        var frames = 0
        var initial = 0.0, started = 0.0, cpu = 0.0, memory = 0.0
        clock.schedule(deadline: .now(), repeating: .nanoseconds(16_666_667), leeway: .microseconds(100))
        clock.setEventHandler {
            autoreleasepool {
                let now = CACurrentMediaTime()
                if initial == 0 { initial = now }
                // Exclude device setup, shader compilation and a one-second warm-up.
                if started == 0 && now - initial >= 1 {
                    started = now
                    frames = 0
                    cpu = cpuSeconds()
                    memory = footprint()
                }
                if started != 0 && now - started >= Double(seconds) {
                    clock.cancel()
                    slots.wait()
                    slots.wait()
                    slots.signal()
                    slots.signal()
                    let duration = now - started
                    let cost = (cpuSeconds() - cpu) * 100 / duration
                    let message = String(
                        format: "%@ %dpx %.2fs %d frames %.2f fps CPU %.2f%% footprint %.2f -> %.2f MiB",
                        id, side, duration, frames, Double(frames) / duration, cost, memory, footprint())
                    print(message)
                    fflush(stdout)
                    done.signal()
                    return
                }
                guard slots.wait(timeout: .now()) == .success else { return }
                frame.setTime(now - initial)
                guard let command = renderer.encode(frame, into: images[frames % images.count]) else {
                    fatalError("Cannot encode " + id)
                }
                command.addCompletedHandler {
                    precondition($0.status == .completed)
                    slots.signal()
                }
                command.commit()
                frames += 1
            }
        }
        clock.activate()
        done.wait()
    }
}

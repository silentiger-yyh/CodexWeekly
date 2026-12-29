import Foundation
import Metal
import QuartzCore

// Offscreen only. Reuse the drawable-sized target; measure GPU work separately
// from app CPU, display-link scheduling and window compositor overhead.
@main
struct MaterialBenchmark {
    static func main() throws {
        guard let device = MaterialRenderer.device else {
            print("No Metal device, skipping GPU timings.")
            return
        }
        print("Metal: \(device.name)")
        if CommandLine.arguments.count == 6 && CommandLine.arguments[2] == "--playback" {
            let args = CommandLine.arguments
            guard let side = Int(args[4]), (56...448).contains(side),
                let duration = Int(args[5]), duration > 0
            else { fatalError("Invalid playback size or duration") }
            for id in args[3].split(separator: ",") {
                autoreleasepool { MaterialLoad.run(id: String(id), side: side, seconds: duration) }
            }
            return
        }
        let path = CommandLine.arguments[1]
        let catalog =
            try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as! [String: Any]
        let groups = catalog["sections"] as! [[String: Any]]
        let ids = groups.flatMap { ($0["themes"] as! [[String: Any]]).map { ($0["id"] as! String).lowercased() } }
        let steps = 120
        for id in ids {
            autoreleasepool {
                guard let renderer = MaterialRenderer.offline(id) else { fatalError("Cannot load " + id) }
                var result = "\(id) \(renderer.textureBytes / 1024) KiB"
                for side in [112, 224, 448] {
                    guard let target = renderer.surface(side: side) else { fatalError("Cannot allocate surface") }
                    var frame = MaterialFrame()
                    frame.timing = SIMD4(0, 0.41, 0.68, MaterialFrame.samples(side: side))
                    var times: [Double] = []
                    times.reserveCapacity(steps)
                    for n in -8..<steps {
                        autoreleasepool {
                            frame.setTime(Double(max(0, n)) * 12 / Double(steps))
                            guard let command = renderer.encode(frame, into: target) else {
                                fatalError("Cannot encode")
                            }
                            command.commit()
                            command.waitUntilCompleted()
                            guard command.status == .completed else { fatalError("GPU failure in " + id) }
                            if n >= 0 { times.append((command.gpuEndTime - command.gpuStartTime) * 1000) }
                        }
                    }
                    times.sort()
                    result += String(
                        format: "   %dpx p50 %.3f p95 %.3f ms", side, times[steps / 2], times[steps * 95 / 100])
                }
                print(result)
            }
        }
    }
}

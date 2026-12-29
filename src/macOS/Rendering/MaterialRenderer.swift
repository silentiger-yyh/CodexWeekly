import CoreGraphics
import Foundation
import Metal
import QuartzCore

// The two float4s are also the constant buffer used by the Windows compute shader.
// Keep the 12 second phase small so precision is unchanged after days on the desktop.
struct MaterialFrame: Equatable {
    var timing = SIMD4<Float>(0, -1, -1, 2)
    var pointer = SIMD4<Float>.zero

    static func samples(side: Int) -> Float {
        side <= 144 ? 3 : (side <= 288 ? 2 : 1)
    }

    mutating func setTime(_ elapsed: TimeInterval) {
        timing.x = Float(elapsed.truncatingRemainder(dividingBy: 12) / 12)
    }

    mutating func setQuota(_ quota: WeeklyQuota?, now: Date) {
        timing.y = quota.map { Float($0.left / 100) } ?? -1
        timing.z = quota.map { Float($0.target(now) / 100) } ?? -1
    }
}

// Only shader programs are cached. A closed preview releases its textures, even
// when the compiled program is retained for quickly returning to that theme.
private final class MaterialProgram {
    let draw: MTLComputePipelineState
    let bake: MTLComputePipelineState?
    let secondChannel: Int

    init(_ device: MTLDevice, id: String) throws {
        func read(_ name: String, _ ext: String = "inc") throws -> String {
            guard let path = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Materials")
            else { throw CocoaError(.fileNoSuchFile) }
            return try String(contentsOf: path, encoding: .utf8)
        }
        let theme = try read(id)
        secondChannel =
            theme.contains("#define SECOND_CHANNEL 2") ? 2 : (theme.contains("#define SECOND_CHANNEL 1") ? 1 : 0)
        var parts = [try read("material")]
        if theme.contains("#define HAS_TRAIL") { parts.append(try read("trail")) }
        parts.append(theme)
        parts.append(try read("lens"))
        let source = try read("Material", "metal").replacingOccurrences(
            of: "#include \"Scene.inc\"", with: parts.joined(separator: "\n"))
        let library = try device.makeLibrary(source: source, options: nil)
        guard let kernel = library.makeFunction(name: "draw") else { throw CocoaError(.fileReadCorruptFile) }
        draw = try device.makeComputePipelineState(function: kernel)
        bake = try library.makeFunction(name: "bake").map { try device.makeComputePipelineState(function: $0) }
    }
}

final class MaterialRenderer {
    static let device = MTLCreateSystemDefaultDevice()
    // Two live drawables plus room for a preview and its scenery pass.
    // A default command queue can retain many more driver allocations.
    private static weak var sharedQueue: MTLCommandQueue?
    private let queue: MTLCommandQueue
    private static let loader = DispatchQueue(label: "weekly.materials.loader", qos: .userInitiated)
    private static let programs: NSCache<NSString, MaterialProgram> = {
        let cache = NSCache<NSString, MaterialProgram>()
        cache.countLimit = 3
        return cache
    }()
    private static weak var sharedField: MTLTexture?
    private static var sharedChannel = -1
    private let program: MaterialProgram
    private let field: MTLTexture
    private let atlas: MTLTexture

    var textureBytes: Int { field.allocatedSize + atlas.allocatedSize }

    // All access to the weak shared noise field and program cache is serialized.
    // The synchronous entry is only used by offline previews and checks.
    static func offline(_ id: String) -> MaterialRenderer? {
        loader.sync { autoreleasepool { MaterialRenderer(id) } }
    }

    static func prepare(_ id: String, completion: @escaping @MainActor (MaterialRenderer?) -> Void) -> DispatchWorkItem
    {
        let work = DispatchWorkItem {
            let renderer = autoreleasepool { MaterialRenderer(id) }
            DispatchQueue.main.async { completion(renderer) }
        }
        loader.async(execute: work)
        return work
    }

    private init?(_ id: String) {
        guard let device = Self.device,
            let active = Self.sharedQueue ?? device.makeCommandQueue(maxCommandBufferCount: 4)
        else { return nil }
        queue = active
        Self.sharedQueue = active
        if let cached = Self.programs.object(forKey: id as NSString) {
            program = cached
        } else {
            do {
                program = try MaterialProgram(device, id: id)
                Self.programs.setObject(program, forKey: id as NSString)
            } catch {
                NSLog("Cannot load material %@: %@", id, String(describing: error))
                return nil
            }
        }
        let channel = program.secondChannel
        let existing = channel == Self.sharedChannel ? Self.sharedField : nil
        guard let volume = existing ?? Self.volume(device, channel: channel) else { return nil }
        Self.sharedChannel = channel
        Self.sharedField = volume
        field = volume
        // Stationary scenery (mountains, flowers, etc.) is evaluated once.
        let side = program.bake == nil ? 1 : 1280
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: side, height: side, mipmapped: false)
        desc.storageMode = .private
        desc.usage = [.shaderRead, .shaderWrite]
        guard let texture = device.makeTexture(descriptor: desc) else { return nil }
        atlas = texture
        if let bake = program.bake {
            guard let command = queue.makeCommandBuffer(),
                let encoder = command.makeComputeCommandEncoder()
            else { return nil }
            encoder.setComputePipelineState(bake)
            encoder.setTexture(field, index: 0)
            encoder.setTexture(atlas, index: 1)
            Self.dispatch(encoder, side: side)
            command.commit()
            command.waitUntilCompleted()
            guard command.status == .completed else { return nil }
        }
    }

    // A fixed xorshift32 stream gives the same cloud, water and rock detail on both GPUs.
    // Upload one slice at a time to avoid a second volume-sized heap allocation.
    private static func volume(_ device: MTLDevice, channel: Int) -> MTLTexture? {
        let size = 128
        let stride = channel == 0 ? 1 : 2
        let desc = MTLTextureDescriptor()
        desc.textureType = .type3D
        desc.pixelFormat = channel == 0 ? .r8Unorm : .rg8Unorm
        desc.width = size
        desc.height = size
        desc.depth = size
        desc.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: desc) else { return nil }
        var slice = [UInt8](repeating: 0, count: size * size * stride)
        var seed: UInt32 = 19_830_719
        func next() -> UInt8 {
            seed ^= seed << 13
            seed ^= seed >> 17
            seed ^= seed << 5
            return UInt8(truncatingIfNeeded: seed >> 24)
        }
        // Retain only the one or two channels sampled by this program. Advance
        // the complete original RGBA sequence to preserve the exact patterns.
        slice.withUnsafeMutableBufferPointer { buffer in
            for z in 0..<size {
                for i in 0..<(size * size) {
                    buffer[i * stride] = next()
                    let green = next(), blue = next()
                    if channel != 0 { buffer[i * stride + 1] = channel == 1 ? green : blue }
                    _ = next()
                }
                texture.replace(
                    region: MTLRegionMake3D(0, 0, z, size, size, 1), mipmapLevel: 0, slice: 0,
                    withBytes: buffer.baseAddress!, bytesPerRow: size * stride, bytesPerImage: buffer.count)
            }
        }
        return texture
    }

    private static func dispatch(_ encoder: MTLComputeCommandEncoder, side: Int) {
        let groups = (side + 7) / 8
        encoder.dispatchThreadgroups(
            MTLSize(width: groups, height: groups, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
        encoder.endEncoding()
    }

    func encode(_ frame: MaterialFrame, into image: MTLTexture) -> MTLCommandBuffer? {
        guard let command = queue.makeCommandBuffer(),
            let encoder = command.makeComputeCommandEncoder()
        else { return nil }
        var values = frame
        encoder.setComputePipelineState(program.draw)
        encoder.setTexture(field, index: 0)
        encoder.setTexture(atlas, index: 1)
        encoder.setTexture(image, index: 2)
        encoder.setBytes(&values, length: MemoryLayout<MaterialFrame>.stride, index: 0)
        Self.dispatch(encoder, side: image.width)
        return command
    }

    // Offscreen export and tests only. Live presentation writes directly to the drawable.
    func surface(side: Int) -> MTLTexture? {
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: side, height: side, mipmapped: false)
        desc.usage = [.shaderWrite, .shaderRead]
        desc.storageMode = Self.device?.hasUnifiedMemory == true ? .shared : .managed
        return Self.device?.makeTexture(descriptor: desc)
    }

    func snapshot(_ frame: MaterialFrame, side: Int) -> CGImage? {
        guard let image = surface(side: side), let command = encode(frame, into: image) else { return nil }
        if image.storageMode == .managed {
            guard let sync = command.makeBlitCommandEncoder() else { return nil }
            sync.synchronize(resource: image)
            sync.endEncoding()
        }
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard
            let context = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8,
                bytesPerRow: side * 4, space: space, bitmapInfo: info),
            let bytes = context.data
        else { return nil }
        image.getBytes(bytes, bytesPerRow: side * 4, from: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0)
        return context.makeImage()
    }
}

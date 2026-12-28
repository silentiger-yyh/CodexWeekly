import AppKit

// Finder expects the tile on an 824 pt continuous-corner grid within a
// 1024 pt canvas. Trace a single corner, then rotate it to keep all four equal.
func tilePath() -> CGPath {
    let path = CGMutablePath()
    let start = CGPoint(x: 392, y: 100)
    path.move(to: start)
    for corner in 0..<4 {
        let turn = CGAffineTransform(translationX: 512, y: 512)
            .rotated(by: -CGFloat(corner) * .pi / 2).translatedBy(x: -512, y: -512)
        path.addLine(to: start, transform: turn)
        path.addCurve(
            to: CGPoint(x: 165, y: 165), control1: CGPoint(x: 244, y: 100),
            control2: CGPoint(x: 208, y: 122), transform: turn)
        path.addCurve(
            to: CGPoint(x: 100, y: 392), control1: CGPoint(x: 122, y: 208),
            control2: CGPoint(x: 100, y: 244), transform: turn)
    }
    path.closeSubpath()
    return path
}

let source = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
guard let artwork = NSImage(contentsOf: source), artwork.size.width == artwork.size.height else {
    fatalError("Expected a square application icon")
}
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let tile = tilePath()
// Centre the slightly asymmetric transparent margins in the original artwork.
let side: CGFloat = 894
let rect = CGRect(x: 512 - side * 615 / 1254, y: 512 - side * 620 / 1254, width: side, height: side)

// Let the system derive list sizes from the 128 px master. With separate
// low-resolution masks, macOS may wrap the same tile in a second frame.
for points in [128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        let unit = CGFloat(pixels) / 1024
        let cg = context.cgContext
        cg.scaleBy(x: unit, y: unit)
        cg.addPath(tile)
        cg.clip()
        cg.setFillColor(NSColor(white: 0.895, alpha: 1).cgColor)
        cg.fill(tile.boundingBox)
        artwork.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let name = "icon_\(points)x\(points)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
    }
}

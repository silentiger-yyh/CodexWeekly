import AppKit

// Render the same layers used on the desktop without starting a clock,
// contacting Codex, changing settings or keeping inactive scenes alive.
@MainActor
enum ThemePreview {
    static let sample = WeeklyQuota(left: 41, reset: Date(timeIntervalSince1970: 604800 * 0.68),
                                    observed: Date(timeIntervalSince1970: 0))
    private static var icons: [String: NSImage] = [:]

    static func icon(for theme: OrbTheme) -> NSImage? {
        if let image = icons[theme.rawValue] { return image }
        // A normal menu open should never construct a set of live scenes.
        // Keep the renderer as a fallback for a standalone executable.
        let url = Bundle.main.url(forResource: theme.rawValue, withExtension: "png", subdirectory: "ThemeIcons")
        guard let image = url.flatMap(NSImage.init(contentsOf:)) ?? renderIcon(theme).map({
            NSImage(cgImage: $0, size: .zero)
        }) else { return nil }
        image.size = NSSize(width: 24, height: 24)
        icons[theme.rawValue] = image
        return image
    }

    static func writeIcons(to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for theme in OrbTheme.allCases {
            try autoreleasepool {
                guard let image = renderIcon(theme),
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: directory.appendingPathComponent(theme.rawValue + ".png"), options: .atomic)
            }
        }
    }

    private static func renderIcon(_ theme: OrbTheme) -> CGImage? {
        // One cached asset serves the 24 pt system item and the larger Retina gallery.
        let pixels = 112
        guard let context = bitmap(width: pixels, height: pixels) else { return nil }
        if let renderer = MaterialRenderer.offline(theme.rawValue) {
            var frame = MaterialFrame()
            frame.setQuota(sample, now: sample.observed)
            frame.timing.w = 3
            return renderer.snapshot(frame, side: pixels)
        }
        let face = theme.make()
        face.show(sample, now: sample.observed, scale: 2)
        context.interpolationQuality = .high
        context.scaleBy(x: CGFloat(pixels) / face.root.bounds.width, y: CGFloat(pixels) / face.root.bounds.height)
        face.root.render(in: context)
        return context.makeImage()
    }

    private static func bitmap(width: Int, height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    static func sheet() -> Data? {
        let columns = 5
        let rows = (OrbTheme.allCases.count + columns - 1) / columns
        let width = columns * 150, height = rows * 147 + 12
        guard let context = bitmap(width: width * 2, height: height * 2) else { return nil }
        context.scaleBy(x: 2, y: 2)
        context.setFillColor(rgb(0x101622).cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        for (index, theme) in OrbTheme.allCases.enumerated() {
            let face: any OrbFace
            if let renderer = MaterialRenderer.offline(theme.rawValue) {
                face = MaterialFace(theme: theme, snapshot: renderer)
            } else {
                face = theme.make()
            }
            let ball = MacOrb(theme: theme, face: face)
            ball.show(sample, now: sample.observed, scale: 2)
            context.saveGState()
            context.translateBy(x: CGFloat((index % columns) * 150 + 19),
                                y: CGFloat((rows - index / columns - 1) * 147 + 33))
            ball.root.render(in: context)
            let title = NSAttributedString(string: theme.title, attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: rgb(0xe1e9ff)
            ])
            title.draw(at: CGPoint(x: 56 - title.size().width / 2, y: -19))
            context.restoreGState()
        }
        guard let image = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}

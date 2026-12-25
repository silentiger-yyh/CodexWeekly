import AppKit
import QuartzCore

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

private extension CALayer {
    func loop(_ key: String, _ values: [Any], _ seconds: Double, phase: Double = 0) {
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = values
        a.duration = seconds
        a.repeatCount = .infinity
        a.timeOffset = phase
        a.calculationMode = .linear
        add(a, forKey: key)
    }
    func glow(_ color: NSColor, radius: CGFloat, strength: Float = 0.8) {
        shadowColor = color.cgColor
        shadowOpacity = strength
        shadowRadius = radius
        shadowOffset = .zero
    }
}

// All geometry is expressed in points. Core Animation owns the animation clock.
// The quota, marker and digits are siblings of the moving layers, so they stay still.
@MainActor
final class MacOrb {
    let root = CALayer()
    private let motion = CALayer(), face = CALayer(), water = CALayer()
    private let arc = CAShapeLayer(), gold = CALayer(), tip = CALayer()
    private let label = CATextLayer()
    private(set) var running = true
    static let center = CGPoint(x: 56, y: 56)
    static let radius: CGFloat = 33.5
    static let stroke: CGFloat = 4.5
    static func point(_ percent: Double) -> CGPoint { point(percent, radius: radius) }
    static func point(_ percent: Double, radius r: CGFloat) -> CGPoint {
        let angle = CGFloat(percent) * .pi / 50
        return CGPoint(x: 56 + r * sin(angle), y: 56 + r * cos(angle))
    }
    @discardableResult private func circle(_ parent: CALayer, _ point: CGPoint, _ r: CGFloat, _ color: NSColor) -> CALayer {
        let l = CALayer()
        l.bounds = CGRect(x: 0, y: 0, width: 2*r, height: 2*r)
        l.cornerRadius = r
        l.position = point
        l.backgroundColor = color.cgColor
        parent.addSublayer(l)
        return l
    }
    private func gradient(_ parent: CALayer, _ bounds: CGRect, _ colors: [Int]) -> CAGradientLayer {
        let g = CAGradientLayer()
        g.frame = bounds
        g.colors = colors.map { rgb($0).cgColor }
        g.startPoint = CGPoint(x: 0.28, y: 1)
        g.endPoint = CGPoint(x: 0.71, y: 0)
        parent.addSublayer(g)
        return g
    }
    private func ring(_ layer: CAShapeLayer, _ value: Double, _ color: NSColor) {
        layer.frame = root.bounds
        layer.fillColor = nil
        layer.strokeColor = color.cgColor
        layer.lineWidth = Self.stroke
        layer.lineCap = .round
        if value >= 100 {
            layer.path = CGPath(ellipseIn: root.bounds.insetBy(dx: 22.5, dy: 22.5), transform: nil)
        } else if value > 0 {
            let path = CGMutablePath()
            path.addArc(center: Self.center, radius: Self.radius, startAngle: .pi/2,
                        endAngle: .pi/2 - CGFloat(value) * .pi/50, clockwise: true)
            layer.path = path
        } else { layer.path = nil }
    }
    private func tails() {
        let rotor = CALayer()
        rotor.frame = root.bounds
        motion.addSublayer(rotor)
        for i in 0...1 {
            let c = rgb(i == 0 ? 0x62eeff : 0xe19cff)
            let path = CGMutablePath()
            for sign in [1.0, -1.0] {
                for k in 0...60 {
                    let j = sign > 0 ? k : 60 - k
                    let t = CGFloat(j) / 60
                    let p = Self.point(Double(i * 50) - Double(t) * 33,
                                       radius: 38.35 + CGFloat(sign) * (1.15 - 1.12*t))
                    if k == 0 && sign > 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
            }
            path.closeSubpath()
            let tail = CAShapeLayer()
            tail.frame = root.bounds
            tail.fillColor = c.cgColor
            tail.path = path
            tail.glow(c, radius: 2.8, strength: 1)
            rotor.addSublayer(tail)
            let head = circle(rotor, Self.point(Double(i * 50), radius: 38.35), 1.45, .white)
            head.glow(c, radius: 3, strength: 1)
        }
        rotor.loop("transform.rotation.z", [0.0, -2 * Double.pi], 7.5)
    }
    private func stars() {
        let palette = [0x49f6ff,0x6397ff,0xdf80ff,0xfc76c7,0x69fee9,0x956dff]
        for i in 0..<13 {
            let l = CAShapeLayer()
            let radius = CGFloat(i % 3 == 0 ? 5.3 : 2.45)
            let path = CGMutablePath()
            for k in 0..<8 {
                let a = CGFloat(k) * .pi / 4
                let r = k % 2 == 0 ? radius : radius * 0.22
                let point = CGPoint(x: cos(a)*r, y: sin(a)*r)
                if k == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
            l.path = path
            l.bounds = CGRect(x: -radius, y: -radius, width: 2*radius, height: 2*radius)
            l.fillColor = rgb(palette[i % palette.count]).cgColor
            l.glow(rgb(0x7a91ff), radius: 1.7)
            motion.addSublayer(l)
            var positions = [NSValue](), colors = [CGColor](), light = [Double]()
            // Move to a different part of the sky only between two zero-opacity keys.
            for generation in 0..<11 {
                let angle = Double(i) * 100 / 13 + Double(generation) * 38.2 + Double.random(in: -3...3)
                let tint = Int.random(in: 0..<palette.count)
                let distance = CGFloat.random(in: 45.5...49)
                for j in 0...5 {
                    let p = Self.point(angle + Double(j)*0.65, radius: distance + sin(CGFloat(j)))
                    positions.append(NSValue(point: p))
                    colors.append(rgb(palette[(tint + j/2) % palette.count]).cgColor)
                    light.append([0.0,0.64,1.0,0.42,0.83,0.0][j])
                }
            }
            positions.append(positions[0]); colors.append(colors[0]); light.append(0)
            let duration = Double.random(in: 48...68), offset = Double.random(in: 0...duration)
            l.loop("position", positions, duration, phase: offset)
            l.loop("fillColor", colors, duration, phase: offset)
            l.loop("opacity", light, duration, phase: offset)
        }
    }
    private func neon(_ parent: CALayer, inset: CGFloat, colors: [Int], period: Double, tilt: CGFloat) {
        let g = gradient(parent, parent.bounds, colors)
        g.type = .conic
        g.startPoint = CGPoint(x: 0.5, y: 0.5)
        g.endPoint = CGPoint(x: 0.5, y: 1)
        let path = CAShapeLayer()
        path.frame = g.bounds
        path.path = CGPath(ellipseIn: g.bounds.insetBy(dx: inset, dy: inset + tilt), transform: nil)
        path.fillColor = nil
        path.strokeColor = NSColor.white.cgColor
        path.lineWidth = tilt > 1 ? 2.3 : 1.3
        path.lineCap = .round
        g.mask = path
        g.loop("transform.rotation.z", [0.0, period > 0 ? 2 * Double.pi : -2 * Double.pi], abs(period))
        g.loop("transform.scale", [0.92,1.08,0.92], abs(period) * 0.44)
    }
    init() {
        root.frame = CGRect(x: 0, y: 0, width: 112, height: 112)
        let shell = gradient(root, root.bounds.insetBy(dx: 15, dy: 15),
                             [0x8bafff,0x283a77,0x050c27,0x283267])
        shell.cornerRadius = 41
        shell.borderColor = rgb(0xc3dcff, 0.67).cgColor
        shell.borderWidth = 0.8
        shell.glow(rgb(0x11183a), radius: 4)
        let track = CAShapeLayer()
        ring(track, 100, rgb(0x4c699a,0.68))
        root.addSublayer(track)
        motion.frame = root.bounds
        root.addSublayer(motion)
        tails()
        stars()
        let glass = gradient(motion, root.bounds.insetBy(dx: 26, dy: 26), [0x6452cc,0x332878,0x1d1753,0x214796])
        glass.cornerRadius = 30
        glass.masksToBounds = true
        face.frame = glass.bounds
        glass.addSublayer(face)
        water.frame = CGRect(x: -24, y: -100, width: 110, height: 100)
        water.backgroundColor = rgb(0x1d9efa, 0.3).cgColor
        water.cornerRadius = 32
        water.borderColor = rgb(0x70eefe, 0.4).cgColor
        water.borderWidth = 0.8
        face.addSublayer(water)
        water.loop("transform.rotation.z", [-0.09,0.09,-0.09], 4.2)
        neon(face, inset: 5.5, colors: [0xff76bc,0xff8d79,0x884bff,0x49e5ff,0xff76bc], period: 6.4, tilt: 3)
        neon(face, inset: 6.5, colors: [0x6bfaff,0xffffff,0xb45bff,0xff69c7,0x6bfaff], period: -4.7, tilt: 0.7)
        let shine = circle(glass, CGPoint(x: 21, y: 50), 13, rgb(0xffffff, 0.39))
        shine.transform = CATransform3DScale(CATransform3DMakeRotation(0.43, 0, 0, 1), 1, 0.25, 1)
        shine.glow(.white, radius: 4)
        glass.borderColor = rgb(0xdeebff, 0.72).cgColor
        glass.borderWidth = 0.8
        root.addSublayer(arc)
        arc.glow(rgb(0x3ff9c0), radius: 1.1, strength: 0.55)
        for (dot, r, color) in [(gold, CGFloat(3), rgb(0xffca61)), (tip, CGFloat(1.8), NSColor.white)] {
            dot.bounds = CGRect(x: 0, y: 0, width: 2*r, height: 2*r)
            dot.cornerRadius = r
            dot.backgroundColor = color.cgColor
            root.addSublayer(dot)
        }
        label.alignmentMode = .center
        label.glow(rgb(0x100429), radius: 2)
        root.addSublayer(label)
        setRunning(false)
    }
    func show(_ q: WeeklyQuota?, now: Date, scale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let actual = q?.left ?? 0
        ring(arc, actual, rgb(0x49f6c4))
        gold.isHidden = q == nil
        gold.position = Self.point(q?.target(now) ?? 0)
        tip.isHidden = actual == 0
        tip.position = Self.point(actual)
        water.isHidden = actual == 0
        water.position.y = CGFloat(actual)*0.6 - 50
        let value = q.map { WeeklyQuota.percent($0.left) } ?? "–"
        let baseSize: CGFloat = value.count >= 5 ? 16 : (value.count == 4 ? 19 : 23)
        let font = NSFont.monospacedDigitSystemFont(ofSize: baseSize * 1.09, weight: .semibold)
        let text = NSMutableAttributedString(string: value, attributes: [.font: font, .foregroundColor: NSColor.white])
        if value.hasSuffix("%") {
            text.addAttribute(.font, value: NSFont.systemFont(ofSize: 13, weight: .semibold),
                              range: NSRange(location: text.length-1, length: 1))
        }
        label.frame = CGRect(x: 21, y: 56-ceil(text.size().height)/2, width: 70, height: ceil(text.size().height)+1)
        label.contentsScale = scale
        label.string = text
        CATransaction.commit()
    }
    func setRunning(_ value: Bool) {
        guard running != value else { return }
        running = value
        let now = CACurrentMediaTime()
        if value {
            let paused = motion.timeOffset
            motion.speed = 1
            motion.timeOffset = 0
            motion.beginTime = 0
            motion.beginTime = motion.convertTime(now, from: nil) - paused
        } else {
            let paused = motion.convertTime(now, from: nil)
            motion.speed = 0
            motion.timeOffset = paused
        }
    }
    func hover(_ point: CGPoint?) {
        guard running else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.22)
        let p = point ?? Self.center
        face.position = CGPoint(x: 30+(p.x-56)*0.046, y: 30+(p.y-56)*0.046)
        CATransaction.commit()
    }
}

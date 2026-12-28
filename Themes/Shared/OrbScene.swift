import AppKit
import QuartzCore
import SwiftUI

// The dial and reference marker are shared. Only the artwork below them
// moves, so running a theme never animates the actual or expected quota.
@MainActor
final class OrbScene: OrbFace {
    let root = CALayer()
    private let drawing: any OrbArtwork
    private let motion: CALayer
    private let meter = CALayer()
    private let tip = CALayer()
    private let marker = CALayer()
    private let hint = CATextLayer()
    private var remaining: Double?
    private var hintText: String?
    var showingPace: Bool { !hint.isHidden }

    init(_ artwork: any OrbArtwork) {
        drawing = artwork
        let stage = OrbStage()
        motion = stage.motion
        root.frame = CGRect(origin: .zero, size: Layout.ball.size)
        root.contents = OrbStage.image(artwork.drawShell)
        root.addSublayer(motion)
        artwork.install(in: stage)
        meter.frame = root.bounds
        root.addSublayer(meter)
        marker.bounds = CGRect(x: 0, y: 0, width: 5.5, height: 5.5)
        marker.cornerRadius = 2.75
        marker.backgroundColor = rgb(0xffab14).cgColor
        marker.borderColor = NSColor.white.cgColor
        marker.borderWidth = 0.9
        marker.shadowColor = NSColor.black.cgColor
        marker.shadowOpacity = 0.9
        marker.shadowRadius = 1
        marker.shadowOffset = .zero
        marker.shadowPath = CGPath(ellipseIn: marker.bounds, transform: nil)
        root.addSublayer(marker)
        // A white center leaves a gold rim when both readings coincide.
        tip.bounds = CGRect(x: 0, y: 0, width: 3.2, height: 3.2)
        tip.cornerRadius = 1.6
        tip.backgroundColor = NSColor.white.cgColor
        root.addSublayer(tip)
        hint.frame = CGRect(x: 28, y: 38, width: 56, height: 12)
        hint.backgroundColor = rgb(0x080c1b, 0.74).cgColor
        hint.cornerRadius = 5
        hint.alignmentMode = .center
        hint.isHidden = true
        root.addSublayer(hint)
    }

    func show(_ quota: WeeklyQuota?, now: Date, scale: CGFloat) {
        if meter.contents == nil || remaining != quota?.left {
            remaining = quota?.left
            meter.contents = OrbStage.image { [drawing, remaining] in
                drawing.drawMeter(in: &$0, remaining: remaining)
            }
        }
        marker.contentsScale = scale
        tip.contentsScale = scale
        tip.isHidden = (quota?.left ?? 0) <= 0
        if let quota { tip.position = MacOrb.point(quota.left) }
        marker.isHidden = quota == nil
        guard let pace = quota?.target(now) else { hover(nil); return }
        marker.position = MacOrb.point(pace)
        hint.contentsScale = scale
        let text = "应剩 " + WeeklyQuota.percent(pace)
        guard text != hintText else { return }
        hintText = text
        hint.string = NSAttributedString(string: text, attributes: [
            .foregroundColor: NSColor.white, .font: NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)
        ])
    }

    func hover(_ point: CGPoint?) {
        let near = !marker.isHidden && (point.map {
            abs($0.x - marker.position.x) <= 9.5 && abs($0.y - marker.position.y) <= 9.5
        } ?? false)
        guard near != showingPace else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hint.isHidden = !near
        marker.setAffineTransform(near ? CGAffineTransform(scaleX: 1.15, y: 1.15) : .identity)
        CATransaction.commit()
    }

    // Only this subtree stops. A resumed animation keeps its angle even when
    // the app spent hours hidden, docked or asleep.
    func setRunning(_ running: Bool) {
        guard running != (motion.speed != 0) else { return }
        let now = CACurrentMediaTime()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if running {
            motion.beginTime = now - motion.timeOffset
            motion.timeOffset = 0
            motion.speed = 1
        } else {
            let offset = motion.convertTime(now, from: nil)
            motion.speed = 0
            motion.timeOffset = offset
        }
        CATransaction.commit()
    }
}

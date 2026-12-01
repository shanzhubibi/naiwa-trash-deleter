import AppKit

private func color(_ rgb: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
            green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

final class ConfirmationCard: NSView {
    static let size = NSSize(width: 257, height: 114)
    static let titleColor = color(0x342819)

    private let tailX: CGFloat
    private let eyesX: CGFloat?

    init(frame: NSRect, tailX: CGFloat, eyesX: CGFloat?) {
        self.tailX = min(max(tailX, 47), frame.width - 47)
        self.eyesX = eyesX
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let bottom: CGFloat = 12
        let edge = bounds.insetBy(dx: 0.5, dy: 0.5)
        let radius: CGFloat = 22
        let card = NSBezierPath()
        card.move(to: NSPoint(x: edge.minX + radius, y: bottom))
        card.line(to: NSPoint(x: tailX - 22, y: bottom))
        card.curve(to: NSPoint(x: tailX - 2, y: 1.4),
                   controlPoint1: NSPoint(x: tailX - 13, y: bottom),
                   controlPoint2: NSPoint(x: tailX - 8, y: 4))
        card.curve(to: NSPoint(x: tailX + 12, y: bottom),
                   controlPoint1: NSPoint(x: tailX + 4, y: -1),
                   controlPoint2: NSPoint(x: tailX + 4, y: bottom))
        card.appendArc(from: NSPoint(x: edge.maxX, y: bottom),
                       to: NSPoint(x: edge.maxX, y: edge.maxY), radius: radius)
        card.appendArc(from: NSPoint(x: edge.maxX, y: edge.maxY),
                       to: NSPoint(x: edge.minX, y: edge.maxY), radius: radius)
        card.appendArc(from: NSPoint(x: edge.minX, y: edge.maxY),
                       to: NSPoint(x: edge.minX, y: bottom), radius: radius)
        card.appendArc(from: NSPoint(x: edge.minX, y: bottom),
                       to: NSPoint(x: edge.minX + radius, y: bottom), radius: radius)
        card.close()

        NSGradient(starting: color(0xfff3d6), ending: color(0xfffcf2))?.draw(in: card, angle: 90)
        color(0xe5c985).setStroke()
        card.lineWidth = 1
        card.stroke()

        if let eyesX {
            for x in [eyesX, eyesX + 8] {
                color(0x587044).setFill()
                NSBezierPath(ovalIn: NSRect(x: x, y: 78, width: 6.2, height: 8.5)).fill()
                color(0xf3f1cd).setFill()
                NSBezierPath(ovalIn: NSRect(x: x + 3.4, y: 82.9, width: 1.3, height: 1.3)).fill()
            }
        }
    }
}

final class ConfirmationButton: NSButton {
    var primary = false

    private var face: NSBezierPath {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
    }

    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { face.fill() }

    override func draw(_ dirtyRect: NSRect) {
        let shape = face
        let pressed = cell?.isHighlighted == true
        if primary {
            let bottom = pressed ? color(0xe3a329) : color(0xefb43e)
            let top = pressed ? color(0xf4c05a) : color(0xffd26d)
            NSGradient(starting: bottom, ending: top)?.draw(in: shape, angle: isFlipped ? -90 : 90)
            color(0xd89a25, alpha: 0.75).setStroke()
            shape.lineWidth = 1
            shape.stroke()
        } else {
            color(pressed ? 0xe9dbb8 : 0xf2e8cf).setFill()
            shape.fill()
        }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: primary ? .semibold : .medium),
            .foregroundColor: color(primary ? 0x33210f : 0x58432e)
        ]
        let label = title as NSString
        let size = label.size(withAttributes: attributes)
        label.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
                   withAttributes: attributes)
    }
}

import AppKit

final class ProgressBar: NSView {
    var progress: Double = 0 {
        didSet {
            needsDisplay = true
            setAccessibilityValue("\(Int(progress * 100))%")
        }
    }
    private let color: NSColor
    private let barHeight: CGFloat

    init(color: NSColor, height: CGFloat = 6, label: String) {
        self.color = color
        self.barHeight = height
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.progressIndicator)
        setAccessibilityLabel(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var intrinsicContentSize: NSSize { NSSize(width: 170, height: barHeight) }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(roundedRect: bounds, xRadius: barHeight / 2, yRadius: barHeight / 2)
        color.withAlphaComponent(0.2).setFill()
        track.fill()
        let fraction = min(1, max(0, progress))
        guard fraction > 0 else { return }
        NSGraphicsContext.saveGraphicsState()
        track.addClip()
        color.setFill()
        NSRect(x: bounds.minX, y: bounds.minY, width: bounds.width * fraction, height: bounds.height).fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}

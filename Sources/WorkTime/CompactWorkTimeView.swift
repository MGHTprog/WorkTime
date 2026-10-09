import AppKit

/// Shared compact layout used by WorkTime and the Quota integration.
final class CompactWorkTimeView: NSView {
    private let labels = [NSTextField(labelWithString: ""), NSTextField(labelWithString: "")]
    private var fractions = [0.0, 0.0]
    override var intrinsicContentSize: NSSize { NSSize(width: 156, height: 26) }

    override init(frame: NSRect) {
        super.init(frame: frame)
        for (index, label) in labels.enumerated() {
            label.font = .monospacedDigitSystemFont(ofSize: 10, weight: .medium)
            label.textColor = index == 0 ? .systemBlue : .systemTeal
            label.frame = NSRect(x: 2, y: index == 0 ? 13 : 0, width: 97, height: 13)
            addSubview(label)
        }
        widthAnchor.constraint(equalToConstant: 156).isActive = true
        heightAnchor.constraint(equalToConstant: 26).isActive = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(morning: String, afternoon: String, morningProgress: Double, afternoonProgress: Double) {
        labels[0].stringValue = "上午 \(morning)"
        labels[1].stringValue = "下午 \(afternoon)"
        fractions = [morningProgress, afternoonProgress].map { min(1, max(0, $0)) }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        for index in 0..<2 {
            let rect = NSRect(x: 103, y: index == 0 ? 17 : 4, width: 51, height: 5)
            let color: NSColor = index == 0 ? .systemBlue : .systemTeal
            let track = NSBezierPath(roundedRect: rect, xRadius: 2.5, yRadius: 2.5)
            color.withAlphaComponent(0.25).setFill(); track.fill()
            NSGraphicsContext.saveGraphicsState()
            track.addClip()
            color.setFill()
            NSRect(x: rect.minX, y: rect.minY, width: rect.width * fractions[index], height: rect.height).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}

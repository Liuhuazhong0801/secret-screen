import AppKit
import QuartzCore
import SecretScreenCore

@MainActor
final class EffectPreviewView: NSView {
    private let desktopView = SyntheticDesktopView(frame: .zero)
    private let effectView = NSVisualEffectView(frame: .zero)
    private let fillView = MaskFillView(frame: .zero)
    private let effectMaskLayer = CAShapeLayer()
    private var style: MaskStyle = .solid
    private var spotlightSize: SpotlightSize = .medium
    private var isSpotlightEnabled = true
    private var dimmedTransparency = DimmedTransparency.defaultValue

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        updateBorderColor()

        effectView.blendingMode = .withinWindow
        effectView.material = .hudWindow
        effectView.state = .active
        effectView.isEmphasized = true
        effectView.wantsLayer = true
        effectMaskLayer.fillColor = NSColor.white.cgColor
        effectMaskLayer.fillRule = .evenOdd
        effectView.layer?.mask = effectMaskLayer

        fillView.spotlightCornerRadius = 24
        addSubview(desktopView)
        addSubview(effectView)
        addSubview(fillView)
        applyAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        desktopView.frame = bounds
        effectView.frame = bounds
        fillView.frame = bounds
        updateSpotlight()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateBorderColor()
    }

    func refresh(with state: AppPresentationState) {
        style = state.maskStyle
        spotlightSize = state.spotlightSize
        isSpotlightEnabled = state.isSpotlightEnabled
        dimmedTransparency = state.dimmedTransparency
        applyAppearance()
        updateSpotlight()
    }

    func accessibilityDisplayOptionsDidChange() {
        applyAppearance()
    }

    private func applyAppearance() {
        let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        switch style {
        case .solid:
            effectView.isHidden = true
            fillView.fillColor = .black
        case .dimmed:
            effectView.isHidden = true
            fillView.fillColor = NSColor.black.withAlphaComponent(
                DimmedTransparency.maskOpacity(for: dimmedTransparency)
            )
        case .frosted:
            effectView.isHidden = reduceTransparency
            fillView.fillColor = NSColor.black.withAlphaComponent(
                reduceTransparency ? 0.85 : 0.20
            )
        }
    }

    private func updateBorderColor() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.65).cgColor
        }
    }

    private func updateSpotlight() {
        guard !bounds.isEmpty else { return }

        let spotlightRect: CGRect?
        if isSpotlightEnabled {
            let center = CGPoint(x: bounds.midX, y: bounds.midY)
            let previewScale = min(bounds.width / 1_440, bounds.height / 900)
            let dimensions = spotlightSize.dimensions
            let preferredSize = CGSize(
                width: dimensions.width * previewScale,
                height: dimensions.height * previewScale
            )
            spotlightRect = SpotlightGeometry.clampedRect(
                centeredAt: center,
                inside: bounds,
                preferredSize: preferredSize
            )
        } else {
            spotlightRect = nil
        }

        fillView.spotlightRect = spotlightRect
        updateEffectMask(spotlightRect: spotlightRect)
    }

    private func updateEffectMask(spotlightRect: CGRect?) {
        let path = CGMutablePath()
        path.addRect(bounds)
        if let spotlightRect {
            let radius = min(24, spotlightRect.width / 2, spotlightRect.height / 2)
            path.addRoundedRect(
                in: spotlightRect,
                cornerWidth: radius,
                cornerHeight: radius
            )
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        effectMaskLayer.frame = bounds
        effectMaskLayer.path = path
        CATransaction.commit()
    }
}

@MainActor
private final class SyntheticDesktopView: NSView {
    override var isOpaque: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let background = NSGradient(colors: [
            NSColor(red: 0.10, green: 0.18, blue: 0.31, alpha: 1),
            NSColor(red: 0.22, green: 0.42, blue: 0.56, alpha: 1),
            NSColor(red: 0.54, green: 0.66, blue: 0.67, alpha: 1),
        ])
        background?.draw(in: bounds, angle: 90)

        drawMountainLayer(
            color: NSColor(red: 0.14, green: 0.24, blue: 0.31, alpha: 0.92),
            baseline: bounds.height * 0.18,
            peaks: [0.00, 0.34, 0.20, 0.50, 0.42, 0.28, 0.58, 0.36, 0.78, 0.24, 1.00, 0.34]
        )
        drawMountainLayer(
            color: NSColor(red: 0.08, green: 0.15, blue: 0.20, alpha: 0.96),
            baseline: 0,
            peaks: [0.00, 0.16, 0.12, 0.31, 0.34, 0.19, 0.58, 0.38, 0.78, 0.14, 1.00, 0.28]
        )
        drawMenuBar()
        drawDock()
    }

    private func drawMountainLayer(color: NSColor, baseline: CGFloat, peaks: [CGFloat]) {
        let path = NSBezierPath()
        path.move(to: CGPoint(x: bounds.minX, y: baseline))
        let pairCount = peaks.count / 2
        for index in 0..<pairCount {
            let x = bounds.width * peaks[index * 2]
            let y = bounds.height * peaks[index * 2 + 1]
            path.line(to: CGPoint(x: x, y: y))
        }
        path.line(to: CGPoint(x: bounds.maxX, y: baseline))
        path.close()
        color.setFill()
        path.fill()
    }

    private func drawMenuBar() {
        let menuHeight = max(18, bounds.height * 0.065)
        let menuRect = NSRect(x: 0, y: bounds.height - menuHeight, width: bounds.width, height: menuHeight)
        NSColor.white.withAlphaComponent(0.78).setFill()
        menuRect.fill()

        let dotRadius = max(2, menuHeight * 0.12)
        for index in 0..<5 {
            let rect = NSRect(
                x: 18 + CGFloat(index) * 18,
                y: menuRect.midY - dotRadius,
                width: dotRadius * 2,
                height: dotRadius * 2
            )
            NSColor.black.withAlphaComponent(0.42).setFill()
            NSBezierPath(ovalIn: rect).fill()
        }

        for index in 0..<3 {
            let width = CGFloat(10 + index * 4)
            let rect = NSRect(
                x: bounds.maxX - 28 - CGFloat(index) * 24,
                y: menuRect.midY - 3,
                width: width,
                height: 6
            )
            NSColor.black.withAlphaComponent(0.45).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3).fill()
        }
    }

    private func drawDock() {
        let iconSize = min(30, bounds.height * 0.095)
        let count = 10
        let spacing = iconSize * 0.24
        let dockWidth = CGFloat(count) * iconSize + CGFloat(count + 1) * spacing
        let dockRect = NSRect(
            x: bounds.midX - dockWidth / 2,
            y: 12,
            width: dockWidth,
            height: iconSize + spacing * 2
        )
        NSColor.white.withAlphaComponent(0.32).setFill()
        NSBezierPath(roundedRect: dockRect, xRadius: 12, yRadius: 12).fill()

        let colors: [NSColor] = [.systemBlue, .systemTeal, .systemOrange, .systemPink, .systemPurple]
        for index in 0..<count {
            let iconRect = NSRect(
                x: dockRect.minX + spacing + CGFloat(index) * (iconSize + spacing),
                y: dockRect.minY + spacing,
                width: iconSize,
                height: iconSize
            )
            colors[index % colors.count].withAlphaComponent(0.90).setFill()
            NSBezierPath(roundedRect: iconRect, xRadius: iconSize * 0.24, yRadius: iconSize * 0.24).fill()
        }
    }
}

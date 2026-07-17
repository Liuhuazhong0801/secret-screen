import AppKit
import QuartzCore
import SecretScreenCore

@MainActor
final class MaskFillView: NSView {
    var fillColor: NSColor = .black {
        didSet {
            if !oldValue.isEqual(fillColor) {
                needsDisplay = true
            }
        }
    }

    var spotlightRect: CGRect? {
        didSet {
            if oldValue != spotlightRect {
                needsDisplay = true
            }
        }
    }

    var spotlightCornerRadius: CGFloat = 28 {
        didSet {
            if oldValue != spotlightCornerRadius {
                needsDisplay = true
            }
        }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let path = NSBezierPath(rect: bounds)
        if let spotlightRect {
            let radius = min(spotlightCornerRadius, spotlightRect.width / 2, spotlightRect.height / 2)
            path.appendRoundedRect(spotlightRect, xRadius: radius, yRadius: radius)
            path.windingRule = .evenOdd
        }

        fillColor.setFill()
        path.fill()
    }
}

@MainActor
final class OverlayContentView: NSView {
    private let effectView = NSVisualEffectView(frame: .zero)
    private let fillView = MaskFillView(frame: .zero)
    private let effectMaskLayer = CAShapeLayer()

    private(set) var style: MaskStyle
    private(set) var spotlightRect: CGRect?
    private(set) var dimmedTransparency: Double

    init(frame frameRect: NSRect, style: MaskStyle, dimmedTransparency: Double) {
        self.style = style
        self.dimmedTransparency = DimmedTransparency.clamped(dimmedTransparency)
        super.init(frame: frameRect)

        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        effectView.blendingMode = .behindWindow
        effectView.material = .hudWindow
        effectView.state = .active
        effectView.isEmphasized = true
        effectView.wantsLayer = true
        effectMaskLayer.fillColor = NSColor.white.cgColor
        effectMaskLayer.fillRule = .evenOdd
        effectView.layer?.mask = effectMaskLayer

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
        effectView.frame = bounds
        fillView.frame = bounds
        updateEffectMask()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        effectMaskLayer.contentsScale = window?.backingScaleFactor ?? 2
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        effectMaskLayer.contentsScale = window?.backingScaleFactor ?? 2
    }

    func update(style: MaskStyle, dimmedTransparency: Double, spotlightRect: CGRect?) {
        let resolvedTransparency = DimmedTransparency.clamped(dimmedTransparency)
        let styleChanged = self.style != style
        let transparencyChanged = self.dimmedTransparency != resolvedTransparency
        let spotlightChanged = self.spotlightRect != spotlightRect
        guard styleChanged || transparencyChanged || spotlightChanged else { return }

        self.style = style
        self.dimmedTransparency = resolvedTransparency
        self.spotlightRect = spotlightRect
        if styleChanged || transparencyChanged {
            applyAppearance()
        }
        if spotlightChanged {
            fillView.spotlightRect = spotlightRect
            updateEffectMask()
        }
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

    private func updateEffectMask() {
        let path = CGMutablePath()
        path.addRect(bounds)

        if let spotlightRect {
            let radius = min(
                fillView.spotlightCornerRadius,
                spotlightRect.width / 2,
                spotlightRect.height / 2
            )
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

import CoreGraphics

public enum SpotlightGeometry {
    public static func clampedRect(
        centeredAt cursor: CGPoint,
        inside bounds: CGRect,
        preferredSize: CGSize
    ) -> CGRect {
        guard bounds.width > 0, bounds.height > 0 else {
            return .zero
        }

        let width = min(max(preferredSize.width, 0), bounds.width)
        let height = min(max(preferredSize.height, 0), bounds.height)

        let halfWidth = width / 2
        let halfHeight = height / 2
        let centerX = min(max(cursor.x, bounds.minX + halfWidth), bounds.maxX - halfWidth)
        let centerY = min(max(cursor.y, bounds.minY + halfHeight), bounds.maxY - halfHeight)

        return CGRect(
            x: centerX - halfWidth,
            y: centerY - halfHeight,
            width: width,
            height: height
        )
    }
}

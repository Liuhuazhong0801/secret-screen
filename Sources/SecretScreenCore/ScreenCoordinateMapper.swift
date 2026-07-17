import CoreGraphics

public enum ScreenCoordinateMapper {
    public static func contains(_ point: CGPoint, in frame: CGRect) -> Bool {
        point.x >= frame.minX
            && point.x < frame.maxX
            && point.y >= frame.minY
            && point.y < frame.maxY
    }

    public static func localPoint(for globalPoint: CGPoint, in screenFrame: CGRect) -> CGPoint {
        CGPoint(
            x: globalPoint.x - screenFrame.minX,
            y: globalPoint.y - screenFrame.minY
        )
    }
}

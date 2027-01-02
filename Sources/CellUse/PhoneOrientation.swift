import Foundation

/// Display orientation of a screenshot frame. Frames are already oriented for
/// display; the touch digitizer remains in native portrait coordinates.
public enum PhoneScreenOrientation: String, Codable, Sendable, CaseIterable {
    case portrait, portraitUpsideDown, landscapeLeft, landscapeRight

    public var isPortrait: Bool { self == .portrait || self == .portraitUpsideDown }
    public var isLandscape: Bool { !isPortrait }

    /// Maps a displayed normalized point into native portrait normalized coordinates.
    public func nativeNormalizedPoint(displayedX: Double, displayedY: Double) -> (x: Double, y: Double) {
        switch self {
        case .portrait:
            return (x: displayedX, y: displayedY)
        case .portraitUpsideDown:
            return (x: 1 - displayedX, y: 1 - displayedY)
        case .landscapeLeft:
            return (x: 1 - displayedY, y: displayedX)
        case .landscapeRight:
            return (x: displayedY, y: 1 - displayedX)
        }
    }

    /// `displayWidth`/`displayHeight` are the displayed frame dimensions.
    /// Returns native portrait pixel coordinates.
    public func nativePixelPoint(displayedX: Double, displayedY: Double,
                                 displayWidth: Int, displayHeight: Int) -> (x: Double, y: Double) {
        let native = nativeNormalizedPoint(displayedX: displayedX, displayedY: displayedY)
        func clamped(_ value: Double) -> Double {
            guard value.isFinite else { return value }
            return min(max(value, 0), 1)
        }
        let nativeWidth = isPortrait ? displayWidth : displayHeight
        let nativeHeight = isPortrait ? displayHeight : displayWidth
        return (x: clamped(native.x) * Double(nativeWidth), y: clamped(native.y) * Double(nativeHeight))
    }
}

import Foundation
import Testing
@testable import CellUse

@Test func screenOrientationMapsDisplayedPointsToNativePortrait() {
    #expect(PhoneScreenOrientation.portrait.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).x == 0.25)
    #expect(PhoneScreenOrientation.portrait.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).y == 0.75)
    #expect(PhoneScreenOrientation.portraitUpsideDown.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).x == 0.75)
    #expect(PhoneScreenOrientation.portraitUpsideDown.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).y == 0.25)
    #expect(PhoneScreenOrientation.landscapeLeft.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).x == 0.25)
    #expect(PhoneScreenOrientation.landscapeLeft.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).y == 0.25)
    #expect(PhoneScreenOrientation.landscapeRight.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).x == 0.75)
    #expect(PhoneScreenOrientation.landscapeRight.nativeNormalizedPoint(displayedX: 0.25, displayedY: 0.75).y == 0.75)

    let portrait = PhoneScreenOrientation.portrait.nativePixelPoint(displayedX: 0.25, displayedY: 0.75,
        displayWidth: 100, displayHeight: 200)
    #expect(portrait.x == 25 && portrait.y == 150)
    let upsideDown = PhoneScreenOrientation.portraitUpsideDown.nativePixelPoint(displayedX: 0.25, displayedY: 0.75,
        displayWidth: 100, displayHeight: 200)
    #expect(upsideDown.x == 75 && upsideDown.y == 50)
    let left = PhoneScreenOrientation.landscapeLeft.nativePixelPoint(displayedX: 0.25, displayedY: 0.75,
        displayWidth: 200, displayHeight: 100)
    #expect(left.x == 25 && left.y == 50)
    let right = PhoneScreenOrientation.landscapeRight.nativePixelPoint(displayedX: 0.25, displayedY: 0.75,
        displayWidth: 200, displayHeight: 100)
    #expect(right.x == 75 && right.y == 150)

    #expect(PhoneScreenOrientation.portrait.isPortrait && PhoneScreenOrientation.portraitUpsideDown.isPortrait)
    #expect(PhoneScreenOrientation.landscapeLeft.isLandscape && PhoneScreenOrientation.landscapeRight.isLandscape)
    #expect(PhoneScreenOrientation.allCases.count == 4)
}

@Test func screenOrientationClampsFiniteOutOfRangeCoordinates() {
    let low = PhoneScreenOrientation.portrait.nativePixelPoint(displayedX: -0.5, displayedY: 1.5,
        displayWidth: 100, displayHeight: 200)
    #expect(low.x == 0 && low.y == 200)
    let high = PhoneScreenOrientation.portrait.nativePixelPoint(displayedX: 2, displayedY: -3,
        displayWidth: 100, displayHeight: 200)
    #expect(high.x == 100 && high.y == 0)
    let landscape = PhoneScreenOrientation.landscapeLeft.nativePixelPoint(displayedX: -0.5, displayedY: 1.5,
        displayWidth: 200, displayHeight: 100)
    #expect(landscape.x == 0 && landscape.y == 0)
}

@Test func screenOrientationPassesNonFiniteCoordinatesThroughWithoutCrashing() {
    let nan = PhoneScreenOrientation.landscapeLeft.nativeNormalizedPoint(displayedX: 0.25, displayedY: .nan)
    #expect(nan.x.isNaN && nan.y == 0.25)
    let infinite = PhoneScreenOrientation.portrait.nativePixelPoint(displayedX: .infinity, displayedY: 0.5,
        displayWidth: 100, displayHeight: 200)
    #expect(infinite.x.isInfinite && infinite.y == 100)
}

@Test func phoneFrameDecodesLegacyPortraitFlag() throws {
    let id = UUID(), runID = UUID()
    let legacy = """
    {"id":"\(id.uuidString)","runID":"\(runID.uuidString)","width":1206,"height":2622,"capturedAt":3.5,"portrait":false}
    """
    let frame = try JSONDecoder().decode(PhoneFrame.self, from: Data(legacy.utf8))
    #expect(frame.orientation == .landscapeLeft)
    #expect(!frame.portrait)
    let roundTripped = try JSONDecoder().decode(PhoneFrame.self, from: try JSONEncoder().encode(frame))
    #expect(roundTripped == frame)
}

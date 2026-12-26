import XCTest
@testable import FogWrite

@MainActor
final class FogTests: XCTestCase {
    private let size = CGSize(width: 200, height: 300)

    private func makeFog() -> Fog { Fog(size: size, scale: 2, scene: Art.night(size: size, scale: 2)) }

    func testWipeClearsTheFog() {
        let fog = makeFog()
        XCTAssertGreaterThan(fog.opacity(at: CGPoint(x: 100, y: 150)), 0.95)
        fog.wipe(from: CGPoint(x: 40, y: 150), to: CGPoint(x: 160, y: 150))
        XCTAssertLessThan(fog.opacity(at: CGPoint(x: 100, y: 150)), 0.2)
        XCTAssertGreaterThan(fog.opacity(at: CGPoint(x: 100, y: 250)), 0.95)
    }

    func testOverlappingWipesLeaveNoSeam() {
        let fog = makeFog()
        fog.wipe(from: CGPoint(x: 40, y: 150), to: CGPoint(x: 100, y: 150))
        fog.wipe(from: CGPoint(x: 100, y: 150), to: CGPoint(x: 160, y: 150))
        let joint = fog.opacity(at: CGPoint(x: 100, y: 150))
        XCTAssertEqual(joint, fog.opacity(at: CGPoint(x: 70, y: 150)), accuracy: 0.02)
    }

    func testBreathBringsTheFogBack() {
        let fog = makeFog()
        fog.wipe(from: CGPoint(x: 40, y: 150), to: CGPoint(x: 160, y: 150))
        fog.breathe()
        for _ in 0..<120 { fog.step(1.0 / 60) }
        XCTAssertGreaterThan(fog.opacity(at: CGPoint(x: 100, y: 150)), 0.9)
    }

    func testWritingWipesTheLetters() {
        let fog = makeFog()
        fog.write("一二")
        XCTAssertTrue(fog.isWriting)
        for _ in 0..<600 where fog.isWriting { fog.step(1.0 / 60) }
        XCTAssertFalse(fog.isWriting)
        var cleared = 0
        for x in stride(from: CGFloat(10), to: 190, by: 4) {
            for y in stride(from: CGFloat(40), to: 140, by: 4) where fog.opacity(at: CGPoint(x: x, y: y)) < 0.3 { cleared += 1 }
        }
        XCTAssertGreaterThan(cleared, 20)
    }

    func testDripSlidesDownAndLeavesATrail() {
        let fog = makeFog()
        fog.spawnDrip(at: CGPoint(x: 100, y: 40))
        for _ in 0..<240 { fog.step(1.0 / 60) }
        let clearest = stride(from: CGFloat(94), through: 106, by: 0.5).map { fog.opacity(at: CGPoint(x: $0, y: 60)) }.min() ?? 1
        XCTAssertLessThan(clearest, 0.4)
    }

    func testEmptyAndLongTextAreSafe() {
        let fog = makeFog()
        fog.write("   ")
        XCTAssertFalse(fog.isWriting)
        fog.write("这是一句特别特别长的话呀呀呀呀")
        XCTAssertTrue(fog.isWriting)
        fog.step(1.0 / 60)
    }

    func testSnapshotHasTheGlassSize() {
        let view = GlassView(frame: CGRect(x: 0, y: 0, width: 200, height: 300))
        view.layoutIfNeeded()
        view.layoutSubviews()
        XCTAssertEqual(view.snapshot()?.size, size)
    }
}

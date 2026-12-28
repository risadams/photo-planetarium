import PhotoPlanetariumCore
import Testing
import simd

@Suite struct TileFieldTests {
    private func field(_ poses: [TilePose], aspect: Float = 1) -> TileField {
        var field = TileField()
        field.reset(to: poses, aspects: poses.map { _ in aspect })
        return field
    }

    @Test func easesIntoPlaceAndThenStops() {
        var field = field([TilePose(position: [0, 0, -2], size: 0.3)])
        let movedAtRest = field.step(0.011)
        #expect(!movedAtRest)
        field.aim(at: [TilePose(position: [3, 1, -4], size: 0.1, outward: 1)])
        #expect(!field.isSettled)
        var frames = 0
        while field.step(1 / 90) { frames += 1 }
        #expect(field.position[0] == [3, 1, -4] && field.size[0] == 0.1 && field.outward[0] == 1)
        #expect(frames > 30 && frames < 300, "\(frames) frames")
    }

    @Test func changingTheFrameOfReferenceMovesNothing() {
        var field = field([TilePose(position: [0, 0, -2], size: 0.3)])
        field.aim(at: [TilePose(position: [1, 0, -2], size: 0.3)])
        field.step(0.05)
        let before = field.position[0], pivot = SIMD3<Float>(0, 0, -4.6)
        field.remap { $0 - pivot }
        #expect(simd_distance(field.position[0] + pivot, before) < 1e-5 && field.target[0].position == [1, 0, 2.6])
        while field.step(1 / 90) {}
        #expect(simd_distance(field.position[0] + pivot, [1, 0, -2]) < 1e-5)
    }

    @Test func aStalledFrameNeverOvershoots() {
        var field = field([TilePose(position: [0, 0, -2], size: 0.3)])
        field.aim(at: [TilePose(position: [1, 0, -2], size: 0.3)])
        field.step(30)
        #expect(field.position[0].x > 0 && field.position[0].x < 1)
    }

    @Test func cornersFaceTheViewerAndKeepTheirShape() {
        let field = field([TilePose(position: [0, 0, -2], size: 0.4)], aspect: 2)
        var corners = [Float](repeating: 0, count: 12)
        corners.withUnsafeMutableBytes { field.writeCorners(into: $0, eye: .zero) }
        #expect(corners == [-0.2, -0.1, -2, 0.2, -0.1, -2, 0.2, 0.1, -2, -0.2, 0.1, -2])
    }

    @Test func farSideOfTheTowerIsNeverMirrored() {
        // Same tower, near side and far side, seen from +z: both read left to right.
        for z: Float in [1, -1] {
            let axes = field([TilePose(position: [0, 0, z], size: 0.3, outward: 1)]).facing(0, eye: [0, 0, 5])
            #expect(axes.columns.0.x > 0.99 && axes.columns.2.z > 0.99)
        }
    }

    @Test func nearestKeepsTheBiggestLooking() {
        let poses = (0..<500).map { TilePose(position: [0, 0, -1 - Float(($0 * 37) % 500) / 10], size: 0.3) }
        let near = field(poses).nearest(20, eye: .zero)
        #expect(near.count == 20)
        #expect(near.map { ($0 * 37) % 500 } == Array(0..<20))
        #expect(field(poses).nearest(3, eye: .zero, always: [400]).first == 400)
        #expect(field(poses).nearest(9_999, eye: .zero).count == 500)
        #expect(field([TilePose](repeating: poses[0], count: 50)).nearest(7, eye: .zero).count == 7)
    }

    @Test func pickingTakesTheFrontPhotoAndForgivesASmallMiss() {
        let field = field([TilePose(position: [0, 0, -8], size: 0.3), TilePose(position: [0, 0, -2], size: 0.3), TilePose(position: [2, 0, -20], size: 0.1)])
        #expect(field.pick(from: .zero, toward: [0, 0, -1]) == 1)
        #expect(field.pick(from: .zero, toward: [0, 0, -1], skipping: [1]) == 0)
        #expect(field.pick(from: .zero, toward: [2, 0.2, -20]) == 2)
        #expect(field.pick(from: .zero, toward: [0, 1, 0]) == nil)
        #expect(field.pick(from: .zero, toward: .zero) == nil)
    }
}

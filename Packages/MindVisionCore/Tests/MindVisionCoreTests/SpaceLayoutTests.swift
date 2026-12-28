import Foundation
import MindVisionCore
import MindVisionSamples
import Testing
import simd

private func library(_ perYear: [Int] = Array(repeating: 100, count: 12)) -> PhotoLibrary {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    calendar.locale = Locale(identifier: "en_US")
    return PhotoLibrary(photos: SampleLibrary.samples(perYear: perYear).map(\.item), calendar: calendar)
}

private let everyArrangement: [Arrangement] = [.sphere, .spiral, .islands(.place), .islands(.album), .islands(.kind)]
/// A real library: a trickle of old scans, then thousands a year.
private let lopsided = [3, 0, 1, 40, 900, 2_500, 6_000, 11_000]

/// Seen from the eye: how much of the average photo shows, and what share of photos are completely covered.
/// Checks every `step`th photo against everything nearer.
private func visibility(_ poses: [TilePose], aspects: [Float], step: Int = 1) -> (showing: Double, hidden: Double) {
    struct Seen { var toward, right, up: SIMD3<Float>; var half: SIMD2<Float>; var distance: Float }
    let seen = zip(poses, aspects).map { pose, aspect -> Seen in
        let distance = simd_length(pose.position), toward = pose.position / distance, right = simd_normalize(simd_cross(toward, [0, 1, 0]))
        let half = (aspect >= 1 ? SIMD2(1, 1 / aspect) : SIMD2(aspect, 1)) * pose.size / 2 / distance
        return Seen(toward: toward, right: right, up: simd_cross(right, toward), half: half, distance: distance)
    }.sorted { $0.distance < $1.distance }
    let spots: [SIMD2<Float>] = [-0.8, 0, 0.8].flatMap { x in [-0.8, 0, 0.8].map { [x, $0] } }
    var showing = 0.0, hidden = 0
    let checked = stride(from: 0, to: seen.count, by: step)
    for i in checked {
        let tile = seen[i], open = spots.count { spot in
            let ray = tile.toward + tile.right * spot.x * tile.half.x + tile.up * spot.y * tile.half.y
            return !seen[..<i].contains { near in
                let along = simd_dot(ray, near.toward)
                return along > 0.9 && abs(simd_dot(ray, near.right)) < near.half.x * along && abs(simd_dot(ray, near.up)) < near.half.y * along
            }
        }
        showing += Double(open) / Double(spots.count)
        if open == 0 { hidden += 1 }
    }
    return (showing / Double(checked.underestimatedCount), Double(hidden) / Double(checked.underestimatedCount))
}

@Suite struct SpaceLayoutTests {
    @Test(arguments: everyArrangement)
    func everyPhotoGetsASpot(_ arrangement: Arrangement) {
        for counts in [[1], [2, 0, 1], Array(repeating: 100, count: 12), lopsided] {
            let library = library(counts)
            for focus in [0, Double(library.count) / 2, Double(library.count - 1), -50, 1e9] {
                let poses = SpaceLayout.poses(for: library, in: arrangement, focus: focus)
                #expect(poses.count == library.count)
                #expect(poses.allSatisfy { $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite && $0.size > 0 && $0.size < 0.5 })
            }
        }
    }

    @Test func emptyLibraryHasNoTilesOrMarks() {
        for arrangement in everyArrangement {
            #expect(SpaceLayout.poses(for: .empty, in: arrangement, focus: 0).isEmpty)
            #expect(SpaceLayout.marks(for: .empty, in: arrangement, focus: 0).isEmpty)
            #expect(SpaceLayout.facing(.empty, in: arrangement, focus: 0, heading: 0) == nil)
        }
    }

    @Test func sphereKeepsFocusCloseAndTheRestFartherAway() {
        let library = library(), poses = SpaceLayout.poses(for: library, in: .sphere, focus: 600)
        let distance = poses.map { simd_length($0.position) }
        #expect(abs(distance[600] - 1.9) < 0.01)
        #expect(distance.allSatisfy { $0 >= 1.89 })
        #expect(distance[600] < distance[700] && distance[700] < distance[1_199])
        #expect(distance.max()! < 60)
    }

    @Test func hugeLibraryStaysWithinReason() {
        let poses = SpaceLayout.poses(for: library(lopsided), in: .sphere, focus: 20_000)
        #expect(poses.map { simd_length($0.position) }.max()! < 80)
    }

    /// Older photos have to show between newer ones, not line up behind them, however many there are.
    @Test(arguments: [25, 100, 800, 4_000], [0.0, 0.5, 0.8, 1])
    func olderPhotosShowBetweenNewerOnes(_ perYear: Int, _ when: Double) {
        let library = library(Array(repeating: perYear, count: 12))
        let poses = SpaceLayout.poses(for: library, in: .sphere, focus: when * Double(library.count - 1))
        let seen = visibility(poses, aspects: library.photos.map(\.aspect), step: max(1, library.count / 1_500))
        print("sphere of \(library.count) at \(when): \((seen.showing * 100).rounded())% of the average photo shows, \((seen.hidden * 1_000).rounded() / 10)% hidden")
        #expect(seen.showing > 0.9 && seen.hidden < 0.01)
    }

    @Test(arguments: [[100, 100, 100, 100, 100, 100, 100, 100, 100, 100, 100, 100], lopsided])
    func spiralStaysBetweenFloorAndCeiling(_ counts: [Int]) {
        let library = library(counts)
        for focus in [0.0, Double(library.count / 2), Double(library.count - 1)] {
            let heights = SpaceLayout.poses(for: library, in: .spiral, focus: focus).map(\.position.y)
            #expect(heights.min()! > -1.25 && heights.max()! < 1.1, "\(heights.min()!)...\(heights.max()!)")
        }
    }

    @Test func yearNamesNeverPileUp() {
        for focus in [0.0, 600, 1_199] {
            let marks = SpaceLayout.marks(for: library(), in: .spiral, focus: focus)
            #expect(marks.count >= 4)
            for a in marks { for b in marks where a.id != b.id { #expect(abs(a.position.y - b.position.y) > 0.17) } }
        }
    }

    @Test func datesGetFinerWhenATurnIsOnlyDays() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        /// Titles when consecutive photos are this many hours apart.
        func titles(_ hours: Double) -> [String] {
            let photos = (0..<2_000).map { PhotoItem(id: "\($0)", date: start.addingTimeInterval(Double($0) * hours * 3_600), aspect: 1) }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            calendar.locale = Locale(identifier: "en_US")
            return SpaceLayout.marks(for: PhotoLibrary(photos: photos, calendar: calendar), in: .sphere, focus: 1_000).map(\.title)
        }
        for hours in [0.1, 6, 200] { print("labels at \(hours) h apart:", titles(hours)) }
        #expect([0.1, 6, 200].allSatisfy { Set(titles($0)).count >= 5 })
    }

    @Test func spiralClimbsWithTime() {
        let library = library(), poses = SpaceLayout.poses(for: library, in: .spiral, focus: 600)
        #expect(poses[0].position.y < poses[600].position.y && poses[600].position.y < poses[1_199].position.y)
    }

    @Test(arguments: [0.0, 10, 600, 1_199])
    func everyDirectionOfTheSphereHasADate(_ focus: Double) {
        let library = library(), marks = SpaceLayout.marks(for: library, in: .sphere, focus: focus)
        #expect(marks.count == 6)
        for mark in marks {
            // Turn until the label's straight ahead, and it should name the month of the photo you're facing.
            let ahead = SpaceLayout.facing(library, in: .sphere, focus: focus, heading: atan2(mark.position.x, -mark.position.z))!
            let near = (max(ahead - 2, 0)...min(ahead + 2, library.count - 1)).map { library.photos[$0].date.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "en_US"))) }
            if (5..<1_190).contains(ahead) { #expect(near.contains(mark.title), "\(mark.title) vs \(near)") }
        }
    }

    @Test func islandsDontOverlap() {
        let marks = SpaceLayout.marks(for: library(), in: .islands(.place), focus: 1_199)
        #expect(marks.count == 8)
        #expect(marks.compactMap { $0.detail }.compactMap { Int($0) }.reduce(0, +) == 1_200)
        for a in marks { for b in marks where a.id != b.id { #expect(simd_distance(a.position, b.position) > 0.4) } }
    }

    @Test func facingFollowsATurn() {
        let library = library()
        // Untouched, the photo in front is the one whose direction matches straight ahead.
        for focus in [300.0, 777, 1_150] {
            for heading in stride(from: Float(-3), through: 3, by: 0.5) {
                let i = SpaceLayout.facing(library, in: .sphere, focus: focus, heading: heading)!
                guard i > 0, i < library.count - 1 else { continue }
                let p = SpaceLayout.poses(for: library, in: .sphere, focus: focus)[i].position
                let seen = simd_quatf(angle: heading, axis: [0, 1, 0]).act(p)
                #expect(abs(atan2(seen.x, -seen.z)) < 0.04)
            }
        }
        let spiral = SpaceLayout.poses(for: library, in: .spiral, focus: 600)
        for heading in stride(from: Float(-3), through: 3, by: 0.5) {
            let i = SpaceLayout.facing(library, in: .spiral, focus: 600, heading: heading)!
            let seen = simd_quatf(angle: heading, axis: [0, 1, 0]).act(spiral[i].position)
            #expect(abs(atan2(seen.x, seen.z)) < 0.3)
        }
    }

    @Test func headingPutsAPhotoStraightAhead() {
        let library = library()
        for i in [0, 1, 333, 640, 1_199] {
            let sphere = SpaceLayout.facing(library, in: .sphere, focus: Double(i), heading: SpaceLayout.heading(toward: i, of: library, in: .sphere))!
            #expect(abs(sphere - i) <= 1)
            let spiral = SpaceLayout.facing(library, in: .spiral, focus: Double(i), heading: SpaceLayout.heading(toward: i, of: library, in: .spiral))!
            #expect(abs(spiral - i) <= 1 || abs(spiral - i) >= 98)
        }
    }

    @Test(arguments: everyArrangement)
    func matchesGatherInFrontHoweverFarYouveTurned(_ arrangement: Arrangement) {
        let library = library(), base = SpaceLayout.poses(for: library, in: arrangement, focus: 1_199), matches = Array(stride(from: 5, to: 1_200, by: 9))
        for heading: Float in [0, 1.2, -2.9] {
            let poses = SpaceLayout.gather(matches, over: base, in: arrangement, heading: heading) { library.photos[$0].aspect }
            for i in matches {
                let eye = simd_quatf(angle: heading, axis: [0, 1, 0]).act(poses[i].position) + arrangement.pivot
                #expect(eye.z < 0 && abs(atan2(eye.x, -eye.z)) < 0.85 && !poses[i].dimmed)
            }
            #expect(poses.filter(\.dimmed).count == library.count - matches.count)
        }
    }

    @Test func bigLibraryLaysOutFastEnoughToFollowAPull() {
        let library = library(lopsided + [15_000, 15_000]), clock = ContinuousClock()
        #expect(library.count > 50_000)
        for arrangement in everyArrangement {
            let time = clock.measure { _ = SpaceLayout.poses(for: library, in: arrangement, focus: 40_000) }
            print(arrangement.key, library.count, time)
            #expect(time < .milliseconds(400))
        }
    }
}

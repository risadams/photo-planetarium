import Foundation
import PhotoPlanetariumCore

/// A made-up library: twelve years of trips and dinners that never happened. For the simulator, tests and screenshots.
public enum SampleLibrary {
    public enum Scene: String, CaseIterable, Sendable {
        case sea, lake, mountain, snow, forest, city, desert, garden, meal, night
    }

    public struct Sample: Sendable {
        public let item: PhotoItem
        public let scene: Scene
        public let seed: UInt64
    }

    struct Place { let name: String; let latitude: Double; let longitude: Double; let scenes: [Scene] }
    static let places = [
        Place(name: "Portland", latitude: 45.52, longitude: -122.68, scenes: [.garden, .meal, .city, .forest, .meal]),
        Place(name: "Lisbon", latitude: 38.72, longitude: -9.14, scenes: [.sea, .city, .meal, .sea, .garden]),
        Place(name: "Kyoto", latitude: 35.01, longitude: 135.77, scenes: [.forest, .garden, .meal, .forest, .night]),
        Place(name: "Big Sur", latitude: 36.27, longitude: -121.81, scenes: [.sea, .mountain, .sea, .forest, .night]),
        Place(name: "Reykjavik", latitude: 64.15, longitude: -21.94, scenes: [.snow, .mountain, .night, .sea, .snow]),
        Place(name: "Oaxaca", latitude: 17.07, longitude: -96.73, scenes: [.desert, .meal, .garden, .desert, .city]),
        Place(name: "New York", latitude: 40.71, longitude: -74.01, scenes: [.city, .meal, .city, .garden, .night]),
        Place(name: "Lake Tahoe", latitude: 39.10, longitude: -120.03, scenes: [.lake, .forest, .snow, .lake, .night]),
    ]
    static let albums: [Scene: String] = [
        .sea: "Big skies", .lake: "Big skies", .mountain: "Walks", .snow: "Walks", .forest: "Walks",
        .city: "After dark", .night: "After dark", .garden: "Garden", .meal: "Good meals",
    ]

    /// - Parameter perYear: how many photos each year gets, oldest first.
    public static func samples(perYear: [Int] = Array(repeating: 100, count: 12), lastYear: Int = 2026) -> [Sample] {
        var random = SplitMix(seed: 20_261), out: [Sample] = []
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        for (y, count) in perYear.enumerated() {
            let year = lastYear - perYear.count + 1 + y
            for n in 0..<count {
                let event = n * 5 / max(count, 1), place = event == 0 || event == 3 ? places[0] : places[1 + (y * 3 + event) % 7]
                let start = [40, 128, 190, 280, 340][event], within = Double(n * 5 % max(count, 1)) / Double(max(count, 1))
                let day = DateComponents(calendar: calendar, year: year, month: 1, day: 1).date!.addingTimeInterval((Double(start) + within * 9) * 86_400 + Double.random(in: 0..<3_600, using: &random))
                let scene = place.scenes.randomElement(using: &random)!, roll = Double.random(in: 0..<1, using: &random)
                let wide = [.sea, .lake, .mountain, .desert].contains(scene) && roll < 0.14
                let kind: PhotoItem.Kind = wide ? .panorama : y >= perYear.count - 3 && roll > 0.9 ? .spatial : roll > 0.6 ? .live : .photo
                let album = random.next() % 3 == 0 ? albums[scene] : nil
                let item = PhotoItem(
                    id: "sample-\(year)-\(n)", date: day, aspect: wide ? 2.4 : roll > 0.4 && roll < 0.65 ? 0.75 : 4 / 3, kind: kind, isFavorite: random.next() % 17 == 0,
                    coordinate: .init(latitude: place.latitude + Double.random(in: -0.04...0.04, using: &random), longitude: place.longitude + Double.random(in: -0.04...0.04, using: &random)),
                    place: place.name, albums: album.map { [$0] } ?? [])
                out.append(Sample(item: item, scene: scene, seed: random.next()))
            }
        }
        return out
    }
}

/// Small, fast, and the same every time.
public struct SplitMix: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

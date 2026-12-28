import Foundation
import MindVisionCore
import MindVisionSamples
import Testing

private var gmt: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    calendar.locale = Locale(identifier: "en_US")
    return calendar
}
private func day(_ text: String) -> Date { try! Date(text + "T12:00:00Z", strategy: .iso8601) }

@Suite struct PhotoLibraryTests {
    @Test func sortsOldestFirstAndFindsYears() {
        let library = PhotoLibrary(photos: [
            PhotoItem(id: "c", date: day("2024-06-01"), aspect: 1), PhotoItem(id: "a", date: day("2019-12-31"), aspect: 1),
            PhotoItem(id: "b", date: day("2020-01-01"), aspect: 1), PhotoItem(id: "d", date: day("2024-07-01"), aspect: 1),
        ], calendar: gmt)
        #expect(library.photos.map(\.id) == ["a", "b", "c", "d"])
        #expect(library.years.map(\.year) == [2019, 2020, 2024])
        #expect(library.years.last?.range == 2..<4)
        #expect(library.index(of: "c") == 2 && library.index(of: "zzz") == nil)
        #expect(library.yearPosition == [0, 1, 2, 2.5])
        #expect(library.photos.indices.allSatisfy { library.index(atYearPosition: library.yearPosition[$0]) == $0 })
        #expect(library.index(atYearPosition: -4) == 0 && library.index(atYearPosition: 99) == 3)
    }

    @Test func neighborsStayWithinTheWeek() {
        let library = PhotoLibrary(photos: ["2020-01-01", "2020-01-03", "2020-01-04", "2020-01-20"].enumerated().map { PhotoItem(id: "\($0)", date: day($1), aspect: 1) }, calendar: gmt)
        #expect(library.neighbors(of: 1) == [0, 2])
        #expect(library.neighbors(of: 3).isEmpty)
        #expect(library.neighbors(of: 1, limit: 1) == [2])
        #expect(library.neighbors(of: 99).isEmpty)
    }

    @Test func oddShapesAreTamed() {
        #expect(PhotoItem(id: "x", date: .now, aspect: .nan).aspect == 1)
        #expect(PhotoItem(id: "x", date: .now, aspect: 0).aspect == 1)
        #expect(PhotoItem(id: "x", date: .now, aspect: 40).aspect == 5)
    }
}

@Suite struct FinderTests {
    let library = PhotoLibrary(photos: [
        PhotoItem(id: "0", date: day("2019-04-02"), aspect: 1, isFavorite: true, place: "Kyoto", albums: ["Good meals"]),
        PhotoItem(id: "1", date: day("2021-05-02"), aspect: 1, kind: .spatial, place: "São Paulo"),
        PhotoItem(id: "2", date: day("2021-06-02"), aspect: 1, kind: .screenshot),
    ], calendar: gmt)

    @Test(arguments: [
        ("kyoto", [0]), ("Kyoto in April", [0]), ("sao paulo", [1]), ("2021", [1, 2]), ("photos from 2021 june", [2]), ("favorites", [0]), ("favourites", [0]),
        ("spatial", [1]), ("meals", [0]), ("oto", []), ("nowhere", []),
    ] as [(String, [Int])])
    func finds(_ query: String, _ expected: [Int]) { #expect(Finder(library: library).matches(query) == expected) }

    @Test(arguments: ["", "   ", "the", "photos of"]) func nothingToLookFor(_ query: String) { #expect(Finder(library: library).matches(query) == nil) }
}

@Suite struct MoveStoreTests {
    let here = TilePose(position: [1, 2, 3], size: 0.3), there = TilePose(position: [4, 5, 6], size: 0.3)

    @Test func movesAreKeptPerArrangement() {
        var store = MoveStore()
        store.move("a", to: here, in: .sphere)
        #expect(store.isMoved("a", in: .sphere) && !store.isMoved("a", in: .spiral) && !store.isMoved("a", in: .islands(.place)))
    }

    @Test func undoWalksBackThroughEverythingYouCanSee() {
        var store = MoveStore()
        store.move("a", to: here, in: .sphere)
        store.move("a", to: there, in: .sphere)
        store.move("b", to: here, in: .spiral)
        store.putAllBack(in: .sphere)
        #expect(store.moves(in: .sphere).isEmpty)
        store.undo(in: .sphere)
        #expect(store.moves(in: .sphere)["a"] == there)
        store.undo(in: .sphere)
        #expect(store.moves(in: .sphere)["a"] == here)
        store.undo(in: .sphere)
        let undidNothing = !store.undo(in: .sphere)
        #expect(store.moves(in: .sphere).isEmpty && !store.canUndo(in: .sphere) && undidNothing)
        #expect(store.isMoved("b", in: .spiral) && store.canUndo(in: .spiral))
    }

    @Test func puttingBackNothingLeavesNothingToUndo() {
        var store = MoveStore()
        store.putBack("a", in: .sphere)
        store.putAllBack(in: .sphere)
        #expect(!store.canUndo(in: .sphere))
    }

    @Test func survivesASaveAndLoad() throws {
        var store = MoveStore()
        store.move("a/L0/001", to: here, in: .islands(.album))
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/moves.json")
        try store.write(to: url)
        #expect(try MoveStore(contentsOf: url).moves(in: .islands(.album)) == ["a/L0/001": here])
        try FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
}

@Test func samplesPaint() {
    let samples = SampleLibrary.samples(perYear: [40])
    #expect(samples.count == 40 && Set(samples.map(\.item.id)).count == 40)
    for sample in samples {
        let image = ScenePainter.image(for: sample, longSide: 128)
        #expect(image != nil && max(image!.width, image!.height) == 128)
    }
}

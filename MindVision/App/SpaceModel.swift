import MindVisionCore
import Observation
import Photos
import SwiftUI

/// Everything the windows and the space agree on. Views change it, the renderer reads it once a frame.
@MainActor @Observable
final class SpaceModel {
    enum Access { case unknown, ready, limited, blocked, empty }

    // MARK: The library

    private(set) var access = Access.unknown
    private(set) var isReading = false
    private(set) var isSample = false
    private(set) var library = PhotoLibrary.empty
    private(set) var hasChanges = false
    /// How many small copies have arrived in the space.
    var thumbnailsReady = 0
    @ObservationIgnored private(set) var source: any PhotoSource = SampleSource(perYear: 0)
    @ObservationIgnored private var finder = Finder(library: .empty)
    @ObservationIgnored private var watcher: LibraryWatcher?
    @ObservationIgnored private var naming: Task<Void, Never>?

    // MARK: The space

    var isInside = false
    private(set) var arrangement = Arrangement.sphere
    private(set) var grouping = Grouping.place
    /// Which photo is closest, as a position in the library.
    private(set) var focus = 0.0
    private(set) var facing: Int?
    private(set) var query = ""
    private(set) var matches: [Int]?
    private(set) var open: Int?
    private(set) var week: [Int] = []
    private(set) var moves = MoveStore()
    var isDrifting = false
    /// How much of your room shows behind the photos, 0 to 1.
    var room = 0.45

    @ObservationIgnored var reduceMotion = false
    @ObservationIgnored var heading: Float = 0
    @ObservationIgnored var isTurning = false
    /// Radians still to turn, from the Look buttons.
    @ObservationIgnored var pendingLook: Float = 0
    /// The renderer lays everything out again when these change.
    @ObservationIgnored private(set) var layoutRevision = 0
    @ObservationIgnored private(set) var libraryRevision = 0
    /// Set when the change is big enough that Reduce Motion should fade rather than fly.
    @ObservationIgnored var isBigChange = false
    /// Which way you were turned when the results gathered, so they stay put if you turn afterward.
    @ObservationIgnored private var gatherHeading: Float = 0
    /// Photos picked up while finding stay where they're put instead of snapping back to the results.
    @ObservationIgnored private var placedWhileFinding: Set<Int> = []

    // MARK: Opening the library

    /// Libraries take a while to read. If someone picks another one in the meantime, the last pick wins.
    @ObservationIgnored private var latestTicket = 0
    private func nextTicket() -> Int { latestTicket += 1; return latestTicket }

    /// Picks up where Photos left off, without asking anything new.
    func checkAccess() async {
        guard !isSample else { return }
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized where access != .ready, .limited where access != .limited: await readLibrary()
        case .denied, .restricted: access = .blocked
        default: break
        }
    }

    /// Reading needs "read and write" permission. There's no read-only version to ask for.
    func askForAccess() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if status == .authorized || status == .limited { await readLibrary() } else { access = .blocked }
    }

    func readLibrary() async {
        guard !isReading else { return }
        isReading = true
        defer { isReading = false }
        let ticket = nextTicket(), source = PhotoKitSource(), limited = PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited
        let library = await Self.arrange(source.items())
        guard ticket == latestTicket else { return }
        isSample = false
        adopt(library, from: source, moves: "moves.json")
        access = library.isEmpty ? (limited ? .limited : .empty) : limited ? .limited : .ready
        watcher?.stop()
        watcher = LibraryWatcher { [weak self] in self?.hasChanges = true }
        naming = Task { [weak self] in
            await PlaceNamer().name(library.photos) { names in
                // Names go by position, so they're no use to a library that has since been swapped for another.
                if !Task.isCancelled { self?.setPlaces(names) }
            }
        }
    }

    func useSample(perYear: Int = 100) async {
        let ticket = nextTicket(), source = SampleSource(perYear: perYear), library = await Self.arrange(source.items())
        guard ticket == latestTicket else { return }
        isSample = true
        watcher?.stop()
        watcher = nil
        adopt(library, from: source, moves: "sample-moves.json")
        access = .ready
    }

    nonisolated private static func arrange(_ items: [PhotoItem]) async -> PhotoLibrary {
        await Task.detached(priority: .userInitiated) { PhotoLibrary(photos: items) }.value
    }

    private func adopt(_ library: PhotoLibrary, from source: any PhotoSource, moves file: String) {
        naming?.cancel()
        let was = self.library.isEmpty ? nil : self.library.photos[Int(focus.rounded())].id
        self.library = library
        self.source = source
        finder = Finder(library: library)
        movesFile = .applicationSupportDirectory.appending(path: file)
        moves = (try? MoveStore(contentsOf: movesFile)) ?? MoveStore()
        hasChanges = false
        thumbnailsReady = 0
        open = nil
        week = []
        focus = Double(was.flatMap(library.index(of:)) ?? max(library.count - 1, 0))
        if was == nil { heading = SpaceLayout.heading(toward: Int(focus), of: library, in: arrangement) }
        if !hasAlbums, grouping == .album { grouping = .place }
        search(query)
        libraryRevision += 1
        layoutRevision += 1
        facingChanged()
    }

    private func setPlaces(_ names: [Int: String]) {
        library.setPlaces(names)
        finder = Finder(library: library)
        if matches != nil { search(query) } else if arrangement == .islands(.place) { changed(big: true) }
    }

    var hasAlbums: Bool { library.photos.contains { !$0.albums.isEmpty } }

    // MARK: Moving through it

    private func changed(big: Bool = false) {
        layoutRevision += 1
        isBigChange = isBigChange || big
    }

    func arrange(_ next: Arrangement) {
        guard next != arrangement else { return }
        if case .islands(let by) = next { grouping = by }
        closePhoto()
        arrangement = next
        heading = SpaceLayout.heading(toward: Int(focus.rounded()), of: library, in: next)
        gatherHeading = heading
        changed(big: true)
        facingChanged()
    }

    /// Year position: 3.5 is halfway through the fourth year you have photos from.
    var yearPosition: Double {
        get { library.isEmpty ? 0 : Double(library.yearPosition[Int(focus.rounded())]) }
        set { goTo(library.index(atYearPosition: Float(newValue))) }
    }

    func goTo(_ index: Int) { goTo(Double(index)) }
    func goTo(_ position: Double) {
        let next = min(max(position, 0), Double(max(library.count - 1, 0)))
        guard next != focus else { return }
        focus = next
        changed()
        facingChanged()
    }

    /// One year older or newer, for anyone who'd rather press than pull.
    func stepYear(_ by: Int) { yearPosition = min(max(yearPosition + Double(by), 0), Double(library.years.count) - 0.001) }

    func look(_ radians: Float) { pendingLook += radians }

    func turn(to heading: Float) {
        self.heading = heading
        facingChanged()
    }

    func facingChanged() {
        let now = SpaceLayout.facing(library, in: arrangement, focus: focus, heading: heading)
        if now != facing { facing = now }
    }

    // MARK: Opening one

    func openPhoto(_ index: Int) {
        guard library.photos.indices.contains(index), open != index else { return }
        open = index
        if !week.contains(index) { week = [] }
        changed()
    }

    func closePhoto() {
        guard open != nil else { return }
        open = nil
        week = []
        changed()
    }

    /// Steps through the results if you're finding something, or through the whole library if you aren't.
    func openNext(_ by: Int) {
        guard let open, let next = neighbor(of: open, by: by) else { return }
        openPhoto(next)
    }

    func neighbor(of index: Int, by: Int) -> Int? {
        if week.isEmpty, let matches, let at = matches.firstIndex(of: index) {
            return matches.indices.contains(at + by) ? matches[at + by] : nil
        }
        return library.photos.indices.contains(index + by) ? index + by : nil
    }

    func toggleWeek() {
        guard let open else { return }
        week = week.isEmpty ? library.neighbors(of: open, limit: 16) : []
        changed()
    }

    // MARK: Finding

    func search(_ text: String) {
        query = text
        placedWhileFinding = []
        let found = finder.matches(text)
        guard found != matches else { return }
        matches = found
        gatherHeading = heading
        changed(big: true)
    }

    // MARK: Moving photos

    @ObservationIgnored private var movesFile = URL.applicationSupportDirectory.appending(path: "moves.json")
    var movedCount: Int { moves.moves(in: arrangement).count }
    var canUndo: Bool { moves.canUndo(in: arrangement) }
    func isMoved(_ index: Int) -> Bool { library.photos.indices.contains(index) && moves.isMoved(library.photos[index].id, in: arrangement) }

    func move(_ index: Int, to pose: TilePose) {
        moves.move(library.photos[index].id, to: pose, in: arrangement)
        if matches != nil { placedWhileFinding.insert(index) }
        movesChanged()
    }
    func putBack(_ index: Int) { moves.putBack(library.photos[index].id, in: arrangement); placedWhileFinding.remove(index); movesChanged() }
    func putAllBack() { moves.putAllBack(in: arrangement); placedWhileFinding = []; movesChanged() }
    func undoMove() { moves.undo(in: arrangement); placedWhileFinding = []; movesChanged() }

    private func movesChanged() {
        try? moves.write(to: movesFile)
        changed()
    }

    // MARK: Where everything belongs right now

    var request: LayoutRequest {
        LayoutRequest(library: library, arrangement: arrangement, focus: focus, moves: moves.moves(in: arrangement), matches: matches, placed: placedWhileFinding, heading: gatherHeading)
    }
}

/// Everything it takes to work out where the photos go, so that can happen away from the main thread.
struct LayoutRequest: Sendable {
    let library: PhotoLibrary
    let arrangement: Arrangement
    let focus: Double
    let moves: MoveStore.Moves
    let matches: [Int]?
    let placed: Set<Int>
    let heading: Float

    func poses() -> [TilePose] {
        var poses = SpaceLayout.poses(for: library, in: arrangement, focus: focus)
        for (id, pose) in moves { if let i = library.index(of: id) { poses[i] = pose } }
        // Nothing found? Then nothing moves.
        guard let matches, !matches.isEmpty else { return poses }
        var found = SpaceLayout.gather(matches.filter { !placed.contains($0) }, over: poses, in: arrangement, heading: heading) { library.photos[$0].aspect }
        for i in placed {
            found[i] = poses[i]
            found[i].dimmed = false
        }
        return found
    }
}

// MARK: - Words

extension SpaceModel {
    var note: String {
        guard let facing, !library.isEmpty else { return "" }
        let near = library.photos[Int(focus.rounded())].date.formatted(.dateTime.year())
        switch arrangement {
        case .sphere, .spiral: return "you're in \(near), facing \(library.photos[facing].date.formatted(.dateTime.month(.wide).year()))"
        case .islands: return "you're in \(near), and its photos are on top"
        }
    }

    /// Something to search for that's really in here, so the hint never leads nowhere.
    var searchExample: String {
        guard !library.isEmpty else { return "Kyoto, May 2025" }
        // Somewhere in the last few years, but not the very latest thing.
        let start = library.count * 4 / 5, near = (start..<library.count).first { library.photos[$0].place != nil } ?? start, photo = library.photos[near]
        let when = photo.date.formatted(.dateTime.month(.wide).year())
        return photo.place.map { "\($0), \(when)" } ?? when
    }

    var findingText: String? {
        guard let matches else { return nil }
        switch matches.count {
        case 0: return "Nothing matches. Try a place, a month, a year or an album."
        case 1: return "1 photo, right in front of you"
        default: return "\(matches.count.formatted()) photos, gathered in front of you"
        }
    }

    var countText: String {
        let count = library.count == 1 ? "1 photo" : "\(library.count.formatted()) photos"
        guard let first = library.years.first?.year, let last = library.years.last?.year else { return count }
        return first == last ? "\(count) from \(String(first))" : "\(count), \(String(first)) to \(String(last))"
    }
}

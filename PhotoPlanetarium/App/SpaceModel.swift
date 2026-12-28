import Observation
import PhotoPlanetariumCore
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
    /// Place names are still on their way.
    private(set) var isNaming = false
    @ObservationIgnored private(set) var source: any PhotoSource = SampleSource(perYear: 0)
    @ObservationIgnored private var finder = Finder(library: .empty)
    @ObservationIgnored private var watcher: LibraryWatcher?
    @ObservationIgnored private var naming: Task<Void, Never>?
    @ObservationIgnored private var indexing: Task<Void, Never>?

    // MARK: The space

    var isInside = false
    /// The controls were closed, or left behind out of sight. The space offers them back.
    var controlsAreAway = false
    private(set) var arrangement = Arrangement.sphere
    private(set) var grouping = Grouping.place
    /// Which photo is closest, as a position in the library.
    private(set) var focus = 0.0
    private(set) var facing: Int?
    private(set) var query = ""
    private(set) var matches: [Int]?
    private(set) var open: Int?
    private(set) var week: [Int] = []
    /// How many photos there are from that week, gathered or not.
    private(set) var weekTotal = 0
    /// The open photo's full picture couldn't be fetched, and we're trying again.
    var isOpenStuck = false
    private(set) var moves = MoveStore()
    var isDrifting = false
    /// Dragging turns the space even when you've grabbed a photo, so nothing gets moved by accident. Remembered between visits.
    var locksPhotos = UserDefaults.standard.bool(forKey: "locksPhotos") {
        didSet { UserDefaults.standard.set(locksPhotos, forKey: "locksPhotos") }
    }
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
    /// Photos have new names to read out.
    @ObservationIgnored private(set) var namesRevision = 0
    /// Which way you're looking, from the renderer.
    @ObservationIgnored var headYaw: () -> Float = { 0 }
    /// Set when the change is big enough that Reduce Motion should fade rather than fly.
    @ObservationIgnored var isBigChange = false
    /// Which way the space was turned, and you were, when the results gathered, so they stay put if either turns afterward.
    @ObservationIgnored private var gatherHeading: Float = 0
    @ObservationIgnored private var gatherYaw: Float = 0
    /// Photos picked up while finding stay where they're put instead of snapping back to the results. Each arrangement has its
    /// own, like the moves themselves.
    @ObservationIgnored private var placed: [String: Set<Int>] = [:]
    private var placedWhileFinding: Set<Int> {
        get { placed[arrangement.key] ?? [] }
        set { placed[arrangement.key] = newValue }
    }

    // MARK: Opening the library

    /// Libraries take a while to read. If someone picks another one in the meantime, the last pick wins.
    @ObservationIgnored private var latestTicket = 0
    private func nextTicket() -> Int { latestTicket += 1; return latestTicket }

    /// Picks up where Photos left off, without asking anything new.
    func checkAccess() async {
        // Looking at the made-up photos is a choice, so it stands. Being refused your own isn't, so look again.
        guard !isSample || access == .blocked else { return }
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
        // Watch before reading, so a photo that lands in the middle isn't missed.
        hasChanges = false
        watcher?.stop()
        watcher = LibraryWatcher { [weak self] in self?.hasChanges = true }
        let ticket = nextTicket(), source = PhotoKitSource(), limited = PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited
        let namer = PlaceNamer(), (library, finder) = await Self.arrange(namer.withKnownNames(source.items()))
        guard ticket == latestTicket else { return }
        isSample = false
        adopt(library, finder, from: source, moves: "moves.json")
        access = library.isEmpty ? (limited ? .limited : .empty) : limited ? .limited : .ready
        isNaming = true
        naming = Task { [weak self] in
            // Names go by position, so they're no use to a library that has since been swapped for another.
            let found: @MainActor ([Int: String]) -> Void = { names in if !Task.isCancelled { self?.setPlaces(names) } }
            await namer.name(library.photos, found: found)
            // Search only knows the last names once they're indexed.
            await self?.indexing?.value
            guard !Task.isCancelled else { return }
            self?.isNaming = false
            // Everything has its name by now, so this part goes unmentioned.
            await namer.name(library.photos, again: true, found: found)
        }
    }

    func useSample(perYear: Int = 100) async {
        let ticket = nextTicket(), source = SampleSource(perYear: perYear), (library, finder) = await Self.arrange(source.items())
        guard ticket == latestTicket else { return }
        isSample = true
        watcher?.stop()
        watcher = nil
        hasChanges = false
        adopt(library, finder, from: source, moves: "sample-moves.json")
        access = .ready
    }

    nonisolated private static func arrange(_ items: [PhotoItem]) async -> (PhotoLibrary, Finder) {
        await Task.detached(priority: .userInitiated) { let library = PhotoLibrary(photos: items); return (library, Finder(library: library)) }.value
    }

    private func adopt(_ library: PhotoLibrary, _ finder: Finder, from source: any PhotoSource, moves file: String) {
        naming?.cancel()
        indexing?.cancel()
        isNaming = false
        let was = self.library.isEmpty ? nil : self.library.photos[Int(focus.rounded())].id
        let wasAhead = SpaceLayout.heading(toward: Int(focus.rounded()), of: self.library, in: arrangement)
        self.library = library
        self.source = source
        self.finder = finder
        movesFile = .applicationSupportDirectory.appending(path: file)
        moves = (try? MoveStore(contentsOf: movesFile)) ?? MoveStore()
        open = nil
        week = []
        let kept = was.flatMap(library.index(of:))
        focus = Double(kept ?? max(library.count - 1, 0))
        if !hasAlbums {
            if grouping == .album { grouping = .place }
            if arrangement == .islands(.album) { arrangement = .islands(.place) }
        }
        let ahead = SpaceLayout.heading(toward: Int(focus.rounded()), of: library, in: arrangement)
        if kept == nil { heading = ahead } else {
            // Older photos arriving move everything along. Turn by as much, so what was in front of you still is.
            heading += ahead - wasAhead
            gatherHeading += ahead - wasAhead
        }
        // Positions in the library mean something else now.
        placed = [:]
        search(query)
        libraryRevision += 1
        layoutRevision += 1
        facingChanged()
    }

    private func setPlaces(_ names: [Int: String]) {
        library.setPlaces(names)
        namesRevision += 1
        if arrangement == .islands(.place) { changed() }
        // Reading every photo's words again takes a moment in a big library, so not here.
        indexing?.cancel()
        let library = library
        indexing = Task { [weak self] in
            let finder = await Task.detached(priority: .utility) { Finder(library: library) }.value
            guard let self, !Task.isCancelled else { return }
            self.finder = finder
            let found = finder.matches(query)
            guard found != matches else { return }
            // More of the same results, so nothing you've set aside goes back and the wall stays where it is. If there wasn't
            // a wall yet, it goes up in front of you.
            let isFirst = matches?.isEmpty ?? true
            matches = found
            if isFirst { gatherInFront() }
            changed(big: isFirst)
        }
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
        gatherInFront()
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

    /// One year older or newer, for anyone who'd rather press than pull. When there are more results than fit in front of you,
    /// one wall of them at a time, or some would never come up.
    func stepYear(_ by: Int) {
        if let page = resultsPage, let matches, matches.count > page.count {
            if by < 0, page.lowerBound > 0 { goTo(matches[page.lowerBound - 1]) }
            if by > 0, page.upperBound < matches.count { goTo(matches[page.upperBound]) }
            return
        }
        yearPosition = min(max(yearPosition + Double(by), 0), Double(library.years.count) - 0.001)
    }

    /// Looks right by this much, or left if it's negative.
    func look(_ radians: Float) {
        guard open == nil else { return }
        pendingLook += radians * arrangement.turnSign
    }

    /// Coming in, or holding the Digital Crown, puts "ahead" wherever you're facing now. What's in front of you comes too.
    func recentered() {
        gatherInFront()
        if matches != nil || open != nil { changed() }
    }

    private func gatherInFront() {
        gatherHeading = heading
        gatherYaw = headYaw()
    }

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
        // Picking another from the gathered week trades places with it.
        if let was = open, week.contains(index) { week = (week.filter { $0 != index } + [was]).sorted() } else { week = [] }
        open = index
        isOpenStuck = false
        // A turn that's still easing out would carry the photo away from its details.
        pendingLook = 0
        changed()
    }

    func closePhoto() {
        guard open != nil else { return }
        open = nil
        week = []
        isOpenStuck = false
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
        weekTotal = library.neighbors(of: open, limit: .max).count
        changed()
    }

    // MARK: Finding

    func search(_ text: String) {
        if text != query {
            placed = [:]
            // Results gather where the open photo is.
            if !text.isEmpty { closePhoto() }
        }
        query = text
        let found = finder.matches(text)
        guard found != matches else { return }
        matches = found
        gatherInFront()
        changed(big: true)
    }

    /// Which of the results are in front of you.
    var resultsPage: Range<Int>? { matches.map { Finder.page(of: $0, around: Int(focus.rounded())) } }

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
    func undoMove() { moves.undo(in: arrangement); placedWhileFinding = placedWhileFinding.filter(isMoved); movesChanged() }

    /// For anyone who'd rather press than carry. Closes the photo, so you can see where it went.
    func nudge(_ index: Int, closer: Bool) {
        guard library.photos.indices.contains(index) else { return }
        closePhoto()
        // One at a time, so two quick presses are two steps.
        let earlier = nudging, revision = libraryRevision
        nudging = Task { [weak self] in
            await earlier?.value
            guard let self, revision == libraryRevision else { return }
            let request = request
            let pose = await Task.detached(priority: .userInitiated) { request.layout().poses[index] }.value
            guard revision == libraryRevision, request.arrangement == arrangement else { return }
            let eye = simd_quatf(angle: -heading, axis: [0, 1, 0]).act(-arrangement.pivot)
            let next = pose.nudged(closer: closer, from: eye)
            // As close as it goes already? Then there's nothing to undo.
            if simd_distance(next.position, pose.position) > 0.001 { move(index, to: next) }
        }
    }
    @ObservationIgnored private var nudging: Task<Void, Never>?

    private func movesChanged() {
        try? moves.write(to: movesFile)
        changed()
    }

    // MARK: Where everything belongs right now

    var request: LayoutRequest {
        LayoutRequest(library: library, arrangement: arrangement, focus: focus, moves: moves.moves(in: arrangement), matches: matches, placed: placedWhileFinding, heading: gatherHeading, yaw: gatherYaw)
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
    let yaw: Float

    func layout() -> (poses: [TilePose], marks: [Mark]) {
        var (poses, marks) = SpaceLayout.layout(for: library, in: arrangement, focus: focus)
        for (id, pose) in moves { if let i = library.index(of: id) { poses[i] = pose } }
        // Nothing found? Then nothing moves.
        guard let matches, !matches.isEmpty else { return (poses, marks) }
        let page = Finder.page(of: matches, around: Int(focus.rounded())), waiting = Array(matches[..<page.lowerBound] + matches[page.upperBound...])
        var found = SpaceLayout.gather(matches[page].filter { !placed.contains($0) }, waiting: waiting, over: poses, in: arrangement, heading: heading, yaw: yaw) { library.photos[$0].aspect }
        for i in placed {
            found[i] = poses[i]
            found[i].dimmed = false
        }
        return (found, marks)
    }
}

// MARK: - Words

extension SpaceModel {
    var note: String {
        if library.isEmpty { return "no photos to hang, so press Leave to choose some" }
        guard let facing else { return "" }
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
        case 0: return isNaming ? "Nothing yet, but I'm still looking up your places." : "Nothing matches. Try a place, a month, a year or an album."
        case 1: return "1 photo, right in front of you"
        case ...Finder.perPage: return "\(matches.count.formatted()) photos, gathered in front of you"
        default:
            return "\(matches.count.formatted()) photos. Showing \(pageText ?? ""). Slide Year for more."
        }
    }

    /// "1,101 to 1,300, from 2021", when there are more results than fit in front of you.
    var pageText: String? {
        guard let matches, let page = resultsPage, matches.count > page.count else { return nil }
        let first = page.lowerBound + 1, last = page.upperBound
        let from = library.photos[matches[page.lowerBound]].date.formatted(.dateTime.year()), to = library.photos[matches[last - 1]].date.formatted(.dateTime.year())
        return "\(first == last ? "number \(first)" : "\(first.formatted()) to \(last.formatted())"), from \(from == to ? from : "\(from) to \(to)")"
    }

    var countText: String {
        let count = library.count == 1 ? "1 photo" : "\(library.count.formatted()) photos"
        guard let first = library.years.first?.year, let last = library.years.last?.year else { return count }
        return first == last ? "\(count) from \(String(first))" : "\(count), \(String(first)) to \(String(last))"
    }
}

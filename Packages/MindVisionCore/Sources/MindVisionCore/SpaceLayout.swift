import Foundation
import simd

/// Works out where every photo hangs. Pure math: same library, arrangement and focus in, same poses out.
///
/// `focus` is a position in the library (0 is the oldest photo, `count - 1` the newest). Photos taken around then
/// are at arm's reach, and everything else recedes from there.
public enum SpaceLayout {
    // MARK: Sphere

    /// Arm's reach, in metres.
    static let near: Float = 1.9
    static let nearSize: Float = 0.32
    /// One full turn of the sphere holds this many consecutive photos. Not a whole number, on purpose: at exactly 102,
    /// every photo in the library would share the same 102 directions.
    static let perTurn = 102.5322
    /// The sphere stops short of straight up and straight down. This is the sine of its highest angle.
    static let band: Float = 0.75
    /// How far up or down each photo sits from the one before, as a share of the band. This and `perTurn` were tuned
    /// together, by search, to hide the fewest photos in libraries from 300 to 48,000. `olderPhotosShowBetweenNewerOnes`
    /// measures it: change either one and that test will tell you.
    private static let climbPerPhoto = 0.37231176

    public static func poses(for library: PhotoLibrary, in arrangement: Arrangement, focus: Double) -> [TilePose] {
        guard !library.isEmpty else { return [] }
        let focus = min(max(focus, 0), Double(library.count - 1))
        return switch arrangement {
        case .sphere: sphere(library, focus: focus)
        case .spiral: spiral(library, focus: focus)
        case .islands(let grouping): islands(library, by: grouping, focus: focus).poses
        }
    }

    /// The photos and their labels together. The islands need the same work for both, so this does it once.
    public static func layout(for library: PhotoLibrary, in arrangement: Arrangement, focus: Double) -> (poses: [TilePose], marks: [Mark]) {
        guard !library.isEmpty else { return ([], []) }
        guard case .islands(let grouping) = arrangement else { return (poses(for: library, in: arrangement, focus: focus), marks(for: library, in: arrangement, focus: focus)) }
        let made = islands(library, by: grouping, focus: min(max(focus, 0), Double(library.count - 1)))
        return (made.poses, made.islands.map(\.mark))
    }

    /// How quickly photos recede. Solved so the whole library covers a steady share of the sphere, whether it holds a
    /// hundred photos or a hundred thousand: big libraries recede faster, so far photos still show between near ones.
    static func falloff(count: Int) -> Double {
        let tile = Double(nearSize * nearSize * 0.75 / (near * near))
        let budget = 4 * Double.pi * Double(band) * 0.45 / tile
        let half = Double(count) / 2
        var low = 0.5, high = 5_000.0
        for _ in 0..<50 {
            let mid = (low + high) / 2
            if 2 * mid * log(1 + half / mid) < budget { low = mid } else { high = mid }
        }
        return low
    }

    static func turnLength(count: Int) -> Double { min(perTurn, Double(max(count, 1))) }

    /// Direction is order: each photo hangs a little to the right of the one before it, once around every `perTurn`.
    /// Distance is time. Nearest photos go up first, and each layer after that hangs in the gaps the nearer ones leave,
    /// so even in a library of tens of thousands the old ones aren't lost behind the new.
    private static func sphere(_ library: PhotoLibrary, focus: Double) -> [TilePose] {
        let count = library.count, turn = turnLength(count: count), fall = falloff(count: count)
        let center = Int(focus.rounded()), last = max(center, count - 1 - center)
        var poses = [TilePose](repeating: TilePose(position: .zero, size: nearSize), count: count)

        // A map of the sphere, half a degree to a square, of what's already spoken for.
        let columns = 720, rows = 240
        var taken = [Bool](repeating: false, count: columns * rows)
        var gaps = [Int16](repeating: 0, count: columns * rows), gapCount = [Int](repeating: 0, count: columns)

        func distance(_ lag: Double) -> Float { near * Float((1 + lag / fall).squareRoot()) }

        func hang(_ i: Int, margin: SIMD2<Float>, between: Bool) {
            let share = (Double(i) / turn).truncatingRemainder(dividingBy: 1), level = Float((Double(i) * climbPerPhoto).truncatingRemainder(dividingBy: 1))
            let column = min(Int(share * Double(columns)), columns - 1)
            var height = level
            if between, gapCount[column] > 0 {
                // Spread over whatever's open in this direction, keeping lower photos lower.
                let at = level * Float(gapCount[column]), step = min(Int(at), gapCount[column] - 1)
                height = (Float(gaps[column * rows + step]) + at - Float(step)) / Float(rows)
            }
            let up = band * (2 * height - 1), flat = (1 - up * up).squareRoot(), around = Float(share * 2 * .pi), away = distance(abs(Double(i) - focus))
            poses[i].position = SIMD3(sin(around) * flat, up, -cos(around) * flat) * away

            let aspect = library.photos[i].aspect, half = nearSize / 2 / away
            let wide = ((aspect >= 1 ? half : half * aspect) + margin.x) / flat / (2 * .pi) * Float(columns)
            let tall = ((aspect >= 1 ? half / aspect : half) + margin.y) * flat / (2 * band) * Float(rows)
            let low = max(Int((height * Float(rows) - tall).rounded()), 0), high = min(Int((height * Float(rows) + tall).rounded()), rows)
            guard low < high else { return }
            let from = Int((Float(share) * Float(columns) - wide).rounded()), to = Int((Float(share) * Float(columns) + wide).rounded())
            for c in from..<max(to, from) {
                let start = ((c % columns) + columns) % columns * rows
                for r in low..<high { taken[start + r] = true }
            }
        }

        var lag = 0, layer = Int(turn / 2) + 1
        while lag <= last {
            let end = min(lag + layer, last + 1)
            // Leave some room for the next layer's photos. All of it would use up the gaps too soon.
            let next = nearSize / 2 / distance(Double(end)), margin = SIMD2(next * 0.5, next * 0.375)
            if lag > 0 {
                for c in 0..<columns {
                    var open = 0
                    for r in 0..<rows where !taken[c * rows + r] { gaps[c * rows + open] = Int16(r); open += 1 }
                    gapCount[c] = open
                }
            }
            for k in lag..<end {
                if center - k >= 0 { hang(center - k, margin: margin, between: lag > 0) }
                if k > 0, center + k < count { hang(center + k, margin: margin, between: lag > 0) }
            }
            lag = end
            layer = max(layer, lag * 3 / 20)
        }
        return poses
    }

    /// Which photo you're facing, given how far the space has been turned (radians, positive turns it left).
    public static func facing(_ library: PhotoLibrary, in arrangement: Arrangement, focus: Double, heading: Float) -> Int? {
        guard !library.isEmpty else { return nil }
        switch arrangement {
        case .sphere:
            let turn = turnLength(count: library.count)
            let ahead = Double(heading) / (2 * .pi) - focus / turn
            let offset = (ahead - ahead.rounded()) * turn
            return min(max(Int((focus + offset).rounded()), 0), library.count - 1)
        case .spiral:
            let year = library.years[yearIndex(library, focus: focus)]
            let around = -Double(heading) / (2 * .pi)
            let share = around - around.rounded(.down)
            return min(year.range.lowerBound + Int(share * Double(year.range.count)), year.range.upperBound - 1)
        case .islands:
            return min(max(Int(focus.rounded()), 0), library.count - 1)
        }
    }

    /// The heading that puts a photo straight ahead.
    public static func heading(toward index: Int, of library: PhotoLibrary, in arrangement: Arrangement) -> Float {
        guard library.photos.indices.contains(index) else { return 0 }
        switch arrangement {
        case .sphere:
            let turn = turnLength(count: library.count)
            return Float((Double(index) / turn).truncatingRemainder(dividingBy: 1) * 2 * .pi)
        case .spiral:
            let share = library.yearPosition[index].truncatingRemainder(dividingBy: 1)
            return -share * 2 * .pi
        case .islands: return 0
        }
    }

    // MARK: Time spiral

    private static let ribbon: Float = 0.8
    private static let radius: Float = 2.1
    /// How much farther out each row hangs than the one above it, as a share of the photo's size. Rows overlap when a lot of
    /// years squeeze the tower. In one plane, which photo is on top would change with every move of your head.
    private static let shingle: Float = 0.02

    static func yearIndex(_ library: PhotoLibrary, focus: Double) -> Int {
        let i = min(max(Int(focus.rounded()), 0), library.count - 1)
        return min(max(Int(library.yearPosition[i]), 0), library.years.count - 1)
    }

    private static func yearPosition(_ library: PhotoLibrary, focus: Double) -> Float {
        let low = Int(focus), high = min(low + 1, library.count - 1)
        return simd_mix(library.yearPosition[low], library.yearPosition[high], Float(focus - Double(low)))
    }

    private static func climb(_ delta: Float) -> Float { (delta < 0 ? -1 : 1) * log(1 + 0.7 * abs(delta)) / 0.7 * 0.84 }
    private static func shrink(_ delta: Float) -> Float { 1 / (1 + 0.7 * abs(delta)) }

    /// Squeezes the whole tower between the floor and a comfortable look up.
    private static func fit(_ library: PhotoLibrary, center: Float) -> (scale: Float, shift: Float) {
        let low = climb(-center) - ribbon / 2, high = climb(Float(library.years.count) - center) + ribbon / 2
        let scale = min(1, 2.1 / (high - low))
        let shift = min(max(0, -1.1 - low * scale), 1 - high * scale)
        return (scale, shift)
    }

    private static func spiral(_ library: PhotoLibrary, focus: Double) -> [TilePose] {
        let center = yearPosition(library, focus: focus), fit = fit(library, center: center)
        var poses = [TilePose](repeating: TilePose(position: .zero, size: 0), count: library.count)
        for (ordinal, year) in library.years.enumerated() {
            let n = year.range.count
            let size = min(0.31, (2 * .pi * radius * ribbon / Float(n)).squareRoot() * 0.94)
            let rows = max(1, Int(ribbon / (0.85 * size)))
            let columns = max(1, (n + rows - 1) / rows)
            for i in year.range {
                let rank = i - year.range.lowerBound, column = rank / rows, row = rank % rows
                let share = Float(column) / Float(columns), delta = Float(ordinal) + share - center
                let q = shrink(delta), tile = pow(q, 0.85), around = share * 2 * .pi
                let below = Float(row) - Float(rows - 1) / 2, step = -below * 0.85 * size * tile
                let out = radius * (0.35 + 0.65 * q) + below * shingle * size * tile
                let wide = library.photos[i].aspect > 2 ? Float(0.75) : 1
                poses[i] = TilePose(
                    position: [sin(around) * out, (climb(delta) + step) * fit.scale + fit.shift, cos(around) * out],
                    size: size * tile * wide, outward: 1)
            }
        }
        return poses
    }

    // MARK: Islands

    struct Island {
        var name: String; var members: [Int]; var center: SIMD3<Float>; var radius: Float
        var mark: Mark { Mark(id: "islands.\(name)", title: name, detail: members.count.formatted(), position: center + [0, 0.9 * radius + 0.1, 0]) }
    }
    /// About this many photos on top of an island are big enough to make out. The rest shrink toward the shore.
    private static let onTop: Float = 60
    static let mostIslands = 12

    static func groupName(_ photo: PhotoItem, _ grouping: Grouping) -> String {
        switch grouping {
        case .place: photo.place ?? (photo.coordinate == nil ? "No location" : "Somewhere")
        case .album: photo.albums.first ?? "Not in an album"
        case .kind: photo.kind.plural
        }
    }

    private static func islands(_ library: PhotoLibrary, by grouping: Grouping, focus: Double) -> (poses: [TilePose], islands: [Island]) {
        var groups: [String: [Int]] = [:]
        for (i, photo) in library.photos.enumerated() { groups[groupName(photo, grouping), default: []].append(i) }
        var ordered = groups.sorted { $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count }.map { ($0.key, $0.value) }
        if ordered.count > mostIslands {
            let rest = ordered[(mostIslands - 1)...].flatMap(\.1)
            ordered = Array(ordered[..<(mostIslands - 1)]) + [("Everything else", rest)]
        }
        var poses = [TilePose](repeating: TilePose(position: .zero, size: 0), count: library.count), result: [Island] = []
        for (g, group) in ordered.enumerated() {
            let around = Float(g - 1) / Float(max(1, ordered.count - 1)) * 2 * .pi + 0.35
            let center: SIMD3<Float> = g == 0 ? .zero : [sin(around) * 1.55, 0, cos(around) * 1.55]
            // Whatever's nearest in time to where you are sits on top.
            let members = group.1.sorted { abs(Double($0) - focus) == abs(Double($1) - focus) ? $0 > $1 : abs(Double($0) - focus) < abs(Double($1) - focus) }
            // How far out the nth photo sits, in spacings. Every photo covers the same share of the ground around it.
            func out(_ n: Float) -> Float { (onTop * log(1 + n / onTop)).squareRoot() }
            let whole = out(Float(members.count)), spacing = min(0.045, (g == 0 ? 0.85 : 0.42) / whole), reach = spacing * whole
            for (n, i) in members.enumerated() {
                let away = spacing * out(Float(n) + 0.5), angle = Float(n) * 2.399_963
                let height = 0.9 * reach * (1 - (away * away) / (reach * reach))
                let size = spacing * (library.photos[i].aspect > 2 ? 2.1 : 1.7) / (1 + Float(n) / onTop).squareRoot()
                poses[i] = TilePose(position: center + [cos(angle) * away, height, sin(angle) * away], size: size)
            }
            result.append(Island(name: group.0, members: members, center: center, radius: reach))
        }
        return (poses, result)
    }

    // MARK: Find

    /// Matches gather in a wall in front of you; everything else steps back and dims, but never leaves.
    /// - Parameters:
    ///   - waiting: more matches than fit on the wall. They step back too, but stay lit.
    ///   - heading: how far the space has been turned.
    ///   - yaw: which way you're looking, in radians, positive to the left.
    public static func gather(_ matches: [Int], waiting: [Int] = [], over base: [TilePose], in arrangement: Arrangement, heading: Float, yaw: Float = 0, aspects: (Int) -> Float) -> [TilePose] {
        var poses = base
        for i in poses.indices {
            if arrangement == .sphere {
                let p = poses[i].position, d = simd_length(p)
                poses[i].position = p * ((d * 1.25 + 1.6) / max(d, 0.001))
            }
            poses[i].dimmed = true
        }
        for i in waiting where poses.indices.contains(i) { poses[i].dimmed = false }
        guard !matches.isEmpty else { return poses }
        let n = matches.count, columns = Int((Double(n) * 2.2).squareRoot().rounded(.up)), rows = (n + columns - 1) / columns
        let across = min(11, 88 / Float(columns)) * .pi / 180, down = across * 0.8, distance: Float = 2.1
        let turnBack = simd_quatf(angle: -heading, axis: [0, 1, 0]), ahead = simd_quatf(angle: yaw, axis: [0, 1, 0])
        for (order, i) in matches.reversed().enumerated() where poses.indices.contains(i) {
            let row = order / columns, inRow = row == rows - 1 ? n - columns * (rows - 1) : columns
            let side = (Float(order % columns) - Float(inRow - 1) / 2) * across, up = (Float(rows - 1) / 2 - Float(row)) * down + 0.07
            let eye = SIMD3<Float>(sin(side) * cos(up), sin(up), -cos(side) * cos(up)) * distance
            let aspect = aspects(i), cellWidth = distance * across * 0.9, cellHeight = distance * down * 0.9
            let width = min(cellWidth, cellHeight * aspect)
            poses[i] = TilePose(position: turnBack.act(ahead.act(eye) - arrangement.pivot), size: aspect >= 1 ? width : width / aspect)
        }
        return poses
    }

    // MARK: Marks

    public static func marks(for library: PhotoLibrary, in arrangement: Arrangement, focus: Double) -> [Mark] {
        guard !library.isEmpty else { return [] }
        let focus = min(max(focus, 0), Double(library.count - 1))
        switch arrangement {
        case .sphere:
            let turn = turnLength(count: library.count), start = focus / turn
            // In a big library one turn can be a week, or a single wedding, and six labels saying "December 2026" help nobody.
            let sweep = Int(focus - turn / 2)..<Int(focus + turn / 2), held = library.photos.indices.clamped(to: sweep)
            let days = held.isEmpty ? .infinity : library.photos[held.upperBound - 1].date.timeIntervalSince(library.photos[held.lowerBound].date) / 86_400
            var style = Date.FormatStyle(calendar: library.calendar).month(.wide)
            style = days < 4 ? style.day().hour() : days < 90 ? style.day() : style.year()
            style.timeZone = library.calendar.timeZone
            return (0..<6).compactMap { n in
                let ahead = (Double(n) + 0.5) / 6 - 0.5
                // Past either end of the library, that direction holds the photos from one turn back.
                let i = [0, -turn, turn].map { Int((focus + ahead * turn + $0).rounded()) }.first(where: library.photos.indices.contains)
                guard let i else { return nil }
                let around = Float((start + ahead) * 2 * .pi)
                return Mark(id: "sphere.\(n)", title: library.photos[i].date.formatted(style), position: SIMD3(sin(around), -0.27, -cos(around)) * (near * 0.92))
            }
        case .spiral:
            let center = yearPosition(library, focus: focus), fit = fit(library, center: center)
            let all = library.years.enumerated().map { n, year in
                let delta = Float(n) + 0.5 - center, q = shrink(delta)
                return Mark(id: "spiral.\(year.year)", title: String(year.year), position: [-(radius * (0.35 + 0.65 * q) + 0.5), climb(delta) * fit.scale + fit.shift, 0], emphasis: q)
            }
            // Far years bunch up. Starting from the closest, keep only the ones with room to be read.
            var kept: [Mark] = []
            for mark in all.sorted(by: { $0.emphasis > $1.emphasis }) where kept.allSatisfy({ abs($0.position.y - mark.position.y) > 0.17 }) { kept.append(mark) }
            return kept
        case .islands(let grouping):
            return islands(library, by: grouping, focus: focus).islands.map(\.mark)
        }
    }
}

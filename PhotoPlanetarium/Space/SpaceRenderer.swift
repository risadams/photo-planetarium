import PhotoPlanetariumCore
import RealityKit
import SwiftUI
import os

/// Hangs the photos and moves them. Reads the model once a frame; everything it shows follows from that.
@MainActor
final class SpaceRenderer {
    /// Sits at your eyes. Everything else hangs from it.
    let root = Entity()
    /// Turns with the space.
    private let turntable = Entity()
    /// Same place, but doesn't turn. Holds the year names beside the spiral.
    private let still = Entity()
    private let panel = Entity()
    /// Offers the controls back when they've been closed.
    private let wayBack = Entity()
    private let model: SpaceModel
    private let head = HeadTracker()

    private var field = TileField()
    private var cloud: PhotoCloud?
    private var near: [Int: NearPhoto] = [:]
    /// Close enough to join `near`, biggest first. They join a few a frame, so nobody sees a stutter.
    private var arriving: ArraySlice<Int> = []
    private var hidden: [Bool] = []
    /// Which photos have a small copy in the atlas.
    private var drawn: [Bool] = []
    private var hung: (library: PhotoLibrary, isSample: Bool) = (.empty, true)
    private var marks: [String: (entity: Entity, mark: Mark)] = [:]

    private var libraryRevision = -1
    private var layoutRevision = -1
    private var namesRevision = 0
    private var shown: (arrangement: Arrangement, heading: Float)?
    private var shownOpen: Int?
    private var openAt = SIMD2<Float>(0, 0)
    private var needsRegroup = false
    private var needsNear = false
    private var sinceNear: Float = 1
    /// Starts half a second behind. Each page's first upload waits on the system for memory, and while the space is opening the
    /// system's so busy that the wait shows.
    private var sinceUpload: Float = -0.5
    private var arrived = 0
    private var loadingSince = ContinuousClock.now
    static let log = Logger(subsystem: "com.risadams.photoplanetarium", category: "space")
    private var loader: Task<Void, Never>?
    private var isCentered = false

    /// How many photos get a sharp picture, a highlight and a target of their own.
    private static let nearLimit = 220
    private static let turnstile = Turnstile(8)
    /// The photo you open doesn't wait behind the others.
    private static let express = Turnstile(4)

    init(model: SpaceModel, showControls: @escaping () -> Void) {
        self.model = model
        model.headYaw = { [head] in head.yaw }
        root.position = [0, 1.35, 0]
        root.addChild(turntable)
        root.addChild(still)
        root.addChild(panel)
        root.addChild(wayBack)
        root.addChild(Self.walls())
        panel.components.set(ViewAttachmentComponent(rootView: DetailPanel().environment(model)))
        panel.isEnabled = false
        wayBack.components.set(ViewAttachmentComponent(rootView: ShowControlsButton(action: showControls)))
        wayBack.isEnabled = false
    }

    /// Something to pinch where there's no photo: six thin walls well behind the near ones.
    private static func walls() -> Entity {
        let walls = Entity(), reach: Float = 9
        walls.name = "empty space"
        let shapes = [SIMD3<Float>(1, 0, 0), [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]].map { side -> ShapeResource in
            let size = SIMD3<Float>(repeating: reach * 2) * (1 - simd_abs(side)) + simd_abs(side) * 0.1
            return .generateBox(size: size).offsetBy(translation: side * reach)
        }
        walls.components.set(CollisionComponent(shapes: shapes, mode: .trigger))
        walls.components.set(InputTargetComponent())
        return walls
    }

    func start() async {
        await head.start()
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "hands") { await rehearseHands() }
        #endif
    }

    func stop() {
        loader?.cancel()
        head.stop()
        for photo in near.values { photo.retire() }
        near = [:]
        arriving = []
        whenDark = nil
    }

    /// Puts the space back around your eyes, wherever you are now.
    func recenter() { isCentered = false }

    // MARK: Every frame

    func step(_ seconds: Float) {
        #if DEBUG
        let began = ContinuousClock.now
        defer { Rehearsal.timed(ContinuousClock.now - began) }
        #endif
        if !isCentered, let eyes = head.position {
            root.position = eyes
            isCentered = true
            // Whatever was in front of you comes round to where "in front" is now.
            openAt.x = -head.yaw
            wayBack.isEnabled = false
            model.recentered()
            #if DEBUG
            Self.log.info("centred on your eyes, \(eyes.y, privacy: .public) m up")
            #endif
        }
        offerControls()
        if libraryRevision != model.libraryRevision { rebuild() }
        guard let cloud else { return }

        advanceFade(seconds)
        turn(seconds)
        turnTable()
        if layoutRevision != model.layoutRevision, !isFadingOut {
            layoutRevision = model.layoutRevision
            let big = model.isBigChange
            model.isBigChange = false
            if model.reduceMotion, big {
                fadeThrough { [weak self] in self?.turnTable(); self?.relayout() }
            } else if field.count > Self.manyPhotos {
                layOutElsewhere()
            } else { relayout() }
        }

        let moved = field.step(seconds)
        if moved || redraw {
            redraw = false
            cloud.write(field, eye: eye)
            for photo in near.values { photo.place(field, eye: eye) }
        }
        if namesRevision != model.namesRevision { namesRevision = model.namesRevision; needsNear = true }

        sinceNear += seconds
        if needsNear, sinceNear > 0.12 { refreshNear() }
        welcomeArrivals()
        if needsRegroup { needsRegroup = false; cloud.regroup(field, hidden: hidden) }

        sinceUpload += seconds
        if sinceUpload > 0.2 {
            sinceUpload = 0
            cloud.atlas.upload()
            cloud.refreshMaterials()
        }
    }
    private var redraw = false

    /// Your eyes, as the turntable sees them.
    private var eye: SIMD3<Float> { toTurntable(.zero) }
    private func toTurntable(_ p: SIMD3<Float>) -> SIMD3<Float> { turntable.orientation.inverse.act(p - turntable.position) }
    private func fromTurntable(_ p: SIMD3<Float>) -> SIMD3<Float> { turntable.orientation.act(p) + turntable.position }

    private func offerControls() {
        guard wayBack.isEnabled != model.controlsAreAway else { return }
        wayBack.isEnabled = model.controlsAreAway
        // Low and close, where the controls would be, but wherever you're facing now.
        wayBack.position = simd_quatf(angle: head.yaw, axis: [0, 1, 0]).act([0, -0.45, -1.1])
        wayBack.look(at: .zero, from: wayBack.position, relativeTo: root, forward: .positiveZ)
    }

    // MARK: Turning, without making anyone queasy

    private var opacity: Float = 1
    private var whenDark: (() -> Void)?
    private var isFadingOut: Bool { whenDark != nil }

    private func fadeThrough(_ change: @escaping () -> Void) {
        let earlier = whenDark
        whenDark = { earlier?(); change() }
    }

    private func advanceFade(_ seconds: Float) {
        // All around you, a moving world reads as you moving. So photos thin out while they turn, and your room holds still.
        let goal: Float = isFadingOut ? 0 : model.isTurning && model.arrangement == .sphere ? 0.5 : 1
        // Already dark, and something else wants doing in the dark? Then that still has to happen.
        guard opacity != goal || isFadingOut else { return }
        let speed: Float = isFadingOut ? 8 : 5
        opacity = opacity < goal ? min(opacity + seconds * speed, goal) : max(opacity - seconds * speed, goal)
        if opacity == 0, let change = whenDark { whenDark = nil; change() }
        if opacity >= 1 { turntable.components.remove(OpacityComponent.self) } else { turntable.components.set(OpacityComponent(opacity: opacity)) }
    }

    private func turn(_ seconds: Float) {
        if model.pendingLook != 0, !isFadingOut {
            if model.arrangement == .sphere || model.reduceMotion {
                let by = model.pendingLook
                model.pendingLook = 0
                fadeThrough { [model] in model.turn(to: model.heading + by) }
            } else {
                // The spiral and the islands are things in front of you, so they can simply turn.
                let share = abs(model.pendingLook) < 0.002 ? 1 : 1 - exp(-6 * min(seconds, 0.1)), by = model.pendingLook * share
                model.pendingLook -= by
                model.turn(to: model.heading + by)
            }
        } else if model.isDrifting, !model.isTurning, model.open == nil, model.matches == nil, carrying == nil {
            model.turn(to: model.heading + 0.025 * min(seconds, 0.1))
        }
    }

    /// Brings the turntable to where the model says it is.
    private func turnTable() {
        let next = model.arrangement, heading = model.heading, isNew = shown.map { $0.arrangement != next } ?? false
        guard shown?.arrangement != next || shown?.heading != heading else { return }
        // A new arrangement turns around a different point. With Reduce Motion, wait until nobody can see it.
        if isNew, model.reduceMotion, opacity > 0 { return }
        let old = turntable.transform
        shown = (next, heading)
        turntable.transform = Transform(rotation: simd_quatf(angle: heading, axis: [0, 1, 0]), translation: next.pivot)
        still.position = next.pivot
        if isNew {
            // Photos start from where you last saw them, not from the same numbers around the new point.
            func convert(_ p: SIMD3<Float>) -> SIMD3<Float> { toTurntable(old.rotation.act(p) + old.translation) }
            field.remap(convert)
            if let held = carrying?.start.position { carrying?.start.position = convert(held) }
            for mark in marks.values { mark.entity.removeFromParent() }
            marks = [:]
        }
        // Around a sphere's centre everything already faces you, so turning it doesn't redraw a thing. Anywhere else, turning
        // brings different photos to the front.
        if isNew || next != .sphere { redraw = true; needsNear = true }
        for (entity, _) in marks.values { face(entity) }
    }

    // MARK: A new library

    private func rebuild() {
        libraryRevision = model.libraryRevision
        layoutRevision = -1
        loader?.cancel()
        for photo in near.values { photo.retire() }
        near = [:]
        arriving = []
        let before = (cloud: cloud, hung: hung, drawn: drawn)
        cloud?.entity.removeFromParent()
        shownOpen = nil
        shown = nil
        carrying = nil
        turning = nil
        let photos = model.library.photos
        hung = (model.library, model.isSample)
        drawn = Array(repeating: false, count: photos.count)
        cloud = PhotoCloud(count: photos.count)
        guard let cloud else {
            // Nothing to hang. The old photos' places have to go too, or a layout still on its way would be the wrong size.
            hidden = []
            field.reset(to: [], aspects: [])
            relabel([])
            return
        }
        turntable.addChild(cloud.entity)
        hidden = Array(repeating: false, count: photos.count)
        field.reset(to: model.request.layout().poses, aspects: photos.map(\.aspect))
        redraw = true
        needsRegroup = true
        var kept: Set<Int> = []
        if let old = before.cloud, !hung.isSample, !before.hung.isSample {
            // An edited photo keeps its id, so check that it's still the same picture.
            let earlier = before.hung.library
            let was = photos.map { photo in earlier.index(of: photo.id).flatMap { earlier.photos[$0].modified == photo.modified ? $0 : nil } }
            kept = cloud.atlas.carryOver(from: old.atlas, was: was, drawn: before.drawn)
            for index in kept { drawn[index] = true }
            cloud.refreshMaterials()
        }
        if before.cloud != nil { Self.log.info("refreshed: \(kept.count) of \(photos.count) small copies kept") }
        loadThumbnails(into: cloud.atlas, skipping: kept)
    }

    /// Small copies of everything, starting with what's closest in time to where you are.
    private func loadThumbnails(into atlas: PhotoAtlas, skipping kept: Set<Int>) {
        let photos = model.library.photos, source = model.source, focus = Int(model.focus)
        arrived = kept.count
        loadingSince = .now
        loader = Task.detached(priority: .utility) { [weak self] in
            // What's on this Vision Pro first, so a few slow downloads can't hold up everything else. Then iCloud, a few times
            // over in case it's out of reach for a moment.
            func isCloser(_ a: Int, _ b: Int) -> Bool { abs(a - focus) < abs(b - focus) }
            let arrived: @MainActor @Sendable (Int) -> Void = { self?.thumbnailArrived($0) }
            var missing = await Self.load(photos.indices.filter { !kept.contains($0) }.sorted(by: isCloser), of: photos, from: source, into: atlas, downloading: false, arrived: arrived)
            for wait in [0, 10, 20, 40, 80] where !missing.isEmpty && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(wait))
                missing = await Self.load(missing.sorted(by: isCloser), of: photos, from: source, into: atlas, downloading: true, arrived: arrived)
            }
            for index in missing { await self?.thumbnailArrived(index, isDrawn: false) }
        }
    }

    /// Eight at a time. Returns the ones that didn't come.
    nonisolated private static func load(_ wanted: [Int], of photos: [PhotoItem], from source: any PhotoSource, into atlas: PhotoAtlas, downloading: Bool, arrived: @escaping @MainActor @Sendable (Int) -> Void) async -> [Int] {
        let next = OSAllocatedUnfairLock(initialState: 0)
        return await withTaskGroup(of: [Int].self) { group in
            for _ in 0..<8 {
                group.addTask {
                    var missing: [Int] = []
                    while !Task.isCancelled {
                        let n = next.withLock { defer { $0 += 1 }; return $0 }
                        guard n < wanted.count else { break }
                        let index = wanted[n]
                        guard let slot = await atlas.slot(for: index) else { continue }
                        let image = await source.thumbnail(photos[index].id, longSide: slot.cell * 3 / 2, downloading: downloading)
                        if Task.isCancelled { break }
                        guard let image else { missing.append(index); continue }
                        slot.draw(image)
                        await arrived(index)
                    }
                    return missing
                }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }
    }

    private func thumbnailArrived(_ index: Int, isDrawn: Bool = true) {
        guard !Task.isCancelled else { return }
        cloud?.atlas.finished(index)
        drawn[index] = isDrawn
        arrived += 1
        if arrived == field.count { Self.log.info("\(self.arrived) small copies in \(self.loadingSince.duration(to: .now), privacy: .public)") }
    }

    // MARK: Where things go

    /// Past this many photos, working out where they go takes a good part of a frame. Then it happens on another thread, and
    /// photos keep gliding toward the last answer until the next one's ready.
    private static let manyPhotos = 4_000
    private var layingOut = false
    private var layoutIsStale = false

    private func layOutElsewhere() {
        guard !layingOut else { layoutIsStale = true; return }
        layingOut = true
        layoutIsStale = false
        let request = model.request, revision = libraryRevision
        Task { [weak self] in
            let layout = await Task.detached(priority: .userInitiated) { request.layout() }.value
            guard let self else { return }
            layingOut = false
            if revision == libraryRevision, request.arrangement == model.arrangement, request.matches == model.matches { relayout(layout) } else { layoutIsStale = true }
            if layoutIsStale { layOutElsewhere() }
        }
    }

    private func relayout(_ ready: (poses: [TilePose], marks: [Mark])? = nil) {
        guard libraryRevision == model.libraryRevision, field.count > 0 else { return }
        var (poses, marks) = ready ?? model.request.layout()
        if let open = model.open {
            if shownOpen == nil {
                // Opens toward wherever the photo was, so you don't have to turn to see it.
                let from = fromTurntable(field.position[open])
                openAt = [atan2(from.x, -from.z), min(max(asin(from.y / max(simd_length(from), 0.01)), -0.04), 0.12)]
            }
            for i in poses.indices { poses[i].dimmed = true }
            hang(open, week: model.week, in: &poses)
        }
        shownOpen = model.open
        panel.isEnabled = model.open != nil
        if let carrying { poses[carrying.index] = field.target[carrying.index] }
        field.aim(at: poses)
        if model.reduceMotion { field.jump(); redraw = true }
        needsNear = true
        needsRegroup = true
        relabel(model.matches == nil && model.open == nil ? marks : [])
    }

    private static let openDistance: Float = 1.3

    private func spot(_ across: Float, _ up: Float, distance: Float = openDistance) -> SIMD3<Float> {
        SIMD3(sin(across) * cos(up), sin(up), -cos(across) * cos(up)) * distance
    }

    /// Hangs the open photo and its panel side by side, with the rest of that week in rows underneath.
    private func hang(_ open: Int, week: [Int], in poses: inout [TilePose]) {
        let d = Self.openDistance, aspect = model.library.photos[open].aspect, panelWidth: Float = 0.32, gap: Float = 0.05
        let long: Float = aspect > 1.9 ? 1.1 : aspect >= 1 ? 0.74 : 0.62
        let width = aspect >= 1 ? long : long * aspect, height = aspect >= 1 ? long / aspect : long
        // Lifted when there's a week underneath, so the rows clear the controls.
        let up = week.isEmpty ? openAt.y : max(openAt.y, 0) + 0.2
        poses[open] = TilePose(position: toTurntable(spot(openAt.x - (gap + panelWidth) / 2 / d, up)), size: long)
        panel.position = spot(openAt.x + (width + gap) / 2 / d, up, distance: d - 0.02)
        panel.look(at: .zero, from: panel.position, relativeTo: root, forward: .positiveZ)

        let perRow = 8, step: Float = 0.165
        for (n, i) in week.enumerated() {
            let row = n / perRow, inRow = min(perRow, week.count - row * perRow)
            let across = openAt.x + (Float(n % perRow) - Float(inRow - 1) / 2) * step / d
            let down = up - (height / 2 + 0.1 + Float(row) * 0.14) / d, shape = model.library.photos[i].aspect
            // Fit each one in a 15 by 12 cm cell, whatever its shape.
            let size = shape >= 1 ? min(0.15, 0.12 * shape) : 0.12
            poses[i] = TilePose(position: toTurntable(spot(across, down)), size: size)
        }
    }

    // MARK: The near ones

    private func refreshNear() {
        needsNear = false
        sinceNear = 0
        var always = Set(model.week)
        if let open = model.open { always.insert(open) }
        // Every result in front of you gets to be sharp and within reach, ahead of the ones still waiting their turn.
        if model.open == nil, let found = model.matches, let page = model.resultsPage { always.formUnion(found[page]) }
        if let carrying { always.insert(carrying.index) }
        // Taking down the photo you're turning the space by would end the turn.
        if let held = turning?.held { always.insert(held) }
        let wanted = field.nearest(Self.nearLimit, eye: eye, always: always), keep = Set(wanted)
        for (index, photo) in near where !keep.contains(index) {
            photo.retire()
            near[index] = nil
            hidden[index] = false
        }
        for photo in near.values { settle(photo) }
        arriving = wanted.filter { near[$0] == nil }[...]
        needsRegroup = true
    }

    private func welcomeArrivals() {
        guard !arriving.isEmpty else { return }
        for index in arriving.prefix(20) {
            let photo = NearPhoto(index: index, item: model.library.photos[index])
            near[index] = photo
            photo.place(field, eye: eye)
            turntable.addChild(photo.entity)
            settle(photo)
        }
        arriving = arriving.dropFirst(20)
    }

    /// What it says to VoiceOver, and how sharp it is.
    private func settle(_ photo: NearPhoto) {
        let index = photo.index
        photo.speak(as: model.open == nil || model.week.contains(index) ? .hanging : index == model.open ? .open : .behind, model.library.photos[index])
        sharpen(photo)
    }

    private func sharpen(_ photo: NearPhoto) {
        let index = photo.index, isOpen = index == model.open, pose = field.target[index], looks = pose.size / max(simd_distance(pose.position, eye), 0.1)
        // About 34 pixels a degree is as sharp as the displays get.
        let pixels = isOpen ? NearPhoto.full : looks * 1950 > 260 ? 512 : looks * 1950 > 130 ? 256 : 128
        photo.sharpen(to: pixels, item: model.library.photos[index], from: model.source, turnstile: isOpen ? Self.express : Self.turnstile) { [weak self, weak photo] came in
            guard let self, let photo, near[index] === photo else { return }
            if came { hidden[index] = true; needsRegroup = true }
            guard index == model.open else { return }
            model.isOpenStuck = !came
            // You're looking right at this one, so keep asking.
            if !came { Task { [weak self, weak photo] in
                try? await Task.sleep(for: .seconds(5))
                if let self, let photo, near[index] === photo, index == model.open { sharpen(photo) }
            } }
        }
    }

    // MARK: Dates, years and island names

    private func relabel(_ wanted: [Mark]) {
        let ids = Set(wanted.map(\.id))
        for (id, old) in marks where !ids.contains(id) { old.entity.removeFromParent(); marks[id] = nil }
        for mark in wanted {
            let entity = marks[mark.id]?.entity ?? Entity()
            if marks[mark.id]?.mark.title != mark.title || marks[mark.id]?.mark.detail != mark.detail {
                entity.components.set(ViewAttachmentComponent(rootView: MarkView(title: mark.title, detail: mark.detail)))
            }
            entity.position = mark.position
            entity.components.set(OpacityComponent(opacity: 0.6 + 0.4 * mark.emphasis))
            let parent = model.arrangement == .spiral ? still : turntable
            if entity.parent !== parent { parent.addChild(entity) }
            marks[mark.id] = (entity, mark)
            face(entity)
        }
    }

    /// Turns a name toward you. It keeps the same apparent size however far off it hangs.
    private func face(_ entity: Entity) {
        guard let parent = entity.parent else { return }
        let toEye = root.convert(position: .zero, to: parent) - entity.position
        guard simd_length_squared(toEye) > 1e-6 else { return }
        entity.scale = .init(repeating: max(simd_length(toEye), 0.5) / 1.2)
        let forward = simd_normalize(toEye), right = simd_normalize(simd_cross([0, 1, 0], forward))
        entity.orientation = simd_quatf(simd_float3x3(right, simd_cross(forward, right), forward))
    }

    // MARK: Hands

    /// A pinch, on a photo or on the wall behind everything.
    func tap(_ entity: Entity, at location: SIMD3<Float>) {
        if let index = entity.components[PhotoComponent.self]?.index {
            guard isHanging(entity, index) else { return }
            if model.open == nil || model.week.contains(index) { model.openPhoto(index) } else if index != model.open { model.closePhoto() }
            return
        }
        guard model.open == nil else { model.closePhoto(); return }
        // Too far off to have a target of its own, so work out what you were looking at.
        let from = head.position.map { root.convert(position: $0, from: nil) } ?? .zero
        let eyes = toTurntable(from), to = toTurntable(root.convert(position: location, from: nil))
        guard let index = field.pick(from: eyes, toward: to - eyes, skipping: Set(near.keys)) else { return }
        let looks = field.size[index] / simd_distance(field.position[index], eyes)
        if model.arrangement == .sphere, model.matches == nil, looks < 0.05 {
            // A speck. Bring its moment close first, so you can see what you're opening.
            model.goTo(index)
        } else { model.openPhoto(index) }
    }

    private(set) var carrying: (index: Int, start: TilePose)?
    /// How far this drag has turned the space, and the photo it was pinched on, if it was one.
    private var turning: (by: Float, held: Int?)?
    /// A comfortable sweep of the hand covers about a third of the space.
    private static let turnGain: Float = 1.5

    /// A pinch that moves. It carries the photo it started on, unless photos are locked. Anywhere else it turns the space.
    /// - Parameters:
    ///   - start: where the pinch began, in the scene.
    ///   - moved: how far the hand has gone since, in the scene.
    func drag(_ entity: Entity, from start: SIMD3<Float>, by moved: SIMD3<Float>) {
        let index = entity.components[PhotoComponent.self]?.index
        if let index, turning == nil, carrying != nil || !model.locksPhotos {
            pickUp(index, by: entity)
            carry(by: moved)
        } else if model.open == nil, carrying == nil {
            // What you pinched can be close by or far off, so measure the turn as an angle: it follows your hand across your view.
            let by = model.arrangement.turn(from: root.convert(position: start, from: nil), moved: moved) * Self.turnGain
            let before = turning ?? (by, index.flatMap { isHanging(entity, $0) ? $0 : nil })
            turning = (by, before.held)
            model.isTurning = true
            // Only what's new since last time, so a refresh or a Look button in the middle of a turn doesn't make it leap.
            model.turn(to: model.heading + by - before.by)
        }
    }

    func endDrag() {
        letGo()
        turning = nil
        model.isTurning = false
    }

    /// Hands can hold on to a photo after a refresh has taken it down. Its number belongs to some other photo by then.
    private func isHanging(_ entity: Entity, _ index: Int) -> Bool { libraryRevision == model.libraryRevision && near[index]?.entity === entity }

    func pickUp(_ index: Int, by entity: Entity) {
        guard carrying == nil, model.open == nil, isHanging(entity, index) else { return }
        carrying = (index, TilePose(position: field.position[index], size: field.target[index].size, outward: field.outward[index]))
    }

    /// - Parameter offset: how far the hand has gone since the pinch, in the room.
    func carry(by offset: SIMD3<Float>) {
        guard let carrying else { return }
        var pose = carrying.start
        pose.position += turntable.orientation.inverse.act(offset)
        // Not inside your head.
        let away = pose.position - eye
        if simd_length(away) < TilePose.closest { pose.position = eye + simd_normalize(away) * TilePose.closest }
        field.aim(carrying.index, at: pose, now: true)
        near[carrying.index]?.place(field, eye: eye)
        redraw = near[carrying.index]?.isShowing != true
    }

    func letGo() {
        guard let carrying else { return }
        self.carrying = nil
        guard libraryRevision == model.libraryRevision else { return }
        model.move(carrying.index, to: field.target[carrying.index])
    }

    /// The VoiceOver way to move a photo.
    func nudge(_ entity: Entity, closer: Bool) {
        guard let index = entity.components[PhotoComponent.self]?.index, isHanging(entity, index) else { return }
        model.nudge(index, closer: closer)
    }
}

#if DEBUG
extension SpaceRenderer {
    /// Does with code what hands do, through the same functions the gestures call, and logs whether it worked.
    /// It can't check that visionOS recognizes the pinch in the first place. That takes a person.
    func rehearseHands() async {
        func check(_ what: String, _ ok: Bool) { Self.log.notice("rehearsal \(ok ? "ok" : "FAILED", privacy: .public): \(what, privacy: .public)") }
        /// Waits until everything's stopped moving, fading and loading.
        func settle() async {
            for _ in 0..<60 {
                try? await Task.sleep(for: .milliseconds(50))
                if field.isSettled, opacity == 1, !isFadingOut, !layingOut, !needsNear, arriving.isEmpty, layoutRevision == model.layoutRevision, libraryRevision == model.libraryRevision, model.pendingLook == 0, sinceNear > 0.1 { return }
            }
        }
        await settle()
        model.putAllBack()
        await settle()
        check("a refresh brings the right small copies over at once", PhotoAtlas.rehearseCarryOver())

        // Carry the closest photo half a metre up and to the right.
        let index = field.nearest(1, eye: eye)[0], start = field.position[index]
        pickUp(index, by: near[index]!.entity)
        for part in 1...10 { carry(by: SIMD3(0.4, 0.3, 0) * Float(part) / 10); try? await Task.sleep(for: .milliseconds(16)) }
        let held = simd_distance(field.position[index], start)
        letGo()
        await settle()
        check("a carried photo stays where it's put (\(held) m)", abs(held - 0.5) < 0.01 && simd_distance(field.position[index], start) > 0.49 && model.movedCount == 1)
        check("its entity went with it", near[index].map { simd_distance($0.entity.position, field.position[index]) < 0.002 } ?? false)
        model.goTo(model.focus - 40)
        await settle()
        check("it stays put when the year changes", abs(simd_distance(field.position[index], start) - 0.5) < 0.01)
        model.undoMove()
        await settle()
        check("undo puts it back", model.movedCount == 0 && !model.canUndo)

        // Pinch a photo that has a target of its own, then empty space.
        let photo = near.values.first { $0.isShowing }!
        tap(photo.entity, at: photo.entity.position(relativeTo: nil))
        await settle()
        let away = simd_distance(field.position[photo.index], eye)
        check("a pinch opens a photo in front of you (\(away) m)", model.open == photo.index && abs(away - Self.openDistance) < 0.01)
        check("the panel comes with it", panel.isEnabled)
        let wall = root.children.first { $0.name == "empty space" }!
        tap(wall, at: root.convert(position: [0, 0, -9], to: nil))
        await settle()
        check("a pinch on nothing closes it", model.open == nil && !panel.isEnabled)

        // Pinch a speck: aim at the wall behind it, the way the gesture reports it.
        let specks = Set(field.target.indices).subtracting(near.keys)
        if let speck = specks.max(by: { simd_distance(field.position[$0], eye) < simd_distance(field.position[$1], eye) }) {
            let direction = simd_normalize(fromTurntable(field.position[speck])), before = simd_distance(field.position[speck], eye)
            let seen = head.position.map { root.convert(position: $0, from: nil) } ?? .zero
            tap(wall, at: root.convert(position: seen + simd_normalize(direction * before - seen) * 9, to: nil))
            await settle()
            let after = simd_distance(field.position[Int(model.focus)], eye)
            check("a pinch on a speck brings its moment close (\(before) m to \(after) m)", model.open == nil && abs(Int(model.focus) - speck) < 3 && after < 2.1)
        }

        // Turning.
        let heading = model.heading
        model.look(0.55)
        await settle()
        check("Look right turns once and fades back in", abs(model.heading - heading - 0.55) < 0.001 && opacity == 1)
        check("search gathers in front", {
            model.search("kyoto")
            relayout(model.request.layout())
            let found = model.matches ?? []
            let page = found[Finder.page(of: found, around: Int(model.focus.rounded()))]
            return !page.isEmpty && page.allSatisfy { fromTurntable(field.target[$0].position).z < 0 } && found.allSatisfy { !field.target[$0].dimmed }
        }())
        // Set two results aside and undo one. The other stays where it was put.
        await settle()
        let results = model.matches ?? [], aside = Array(results[Finder.page(of: results, around: Int(model.focus.rounded()))].suffix(2))
        for i in aside { pickUp(i, by: near[i]!.entity); carry(by: [0, 0.6, 0]); letGo() }
        model.undoMove()
        await settle()
        check("undoing one move leaves the other set aside", model.isMoved(aside[0]) && !model.isMoved(aside[1]) && simd_distance(field.position[aside[0]], model.moves.moves(in: .sphere)[model.library.photos[aside[0]].id]!.position) < 0.01)
        // Turn away from the results, then hold the Digital Crown.
        func isOnTheWall(_ i: Int) -> Bool { fromTurntable(field.target[i].position).z < 0 && simd_distance(field.target[i].position, eye) < 2.3 }
        func inFront() -> [Int] { let found = model.matches ?? []; return Array(found[Finder.page(of: found, around: Int(model.focus.rounded()))]) }
        model.turn(to: model.heading + .pi)
        await settle()
        let wasBehind = inFront().contains { !isOnTheWall($0) }
        recenter()
        try? await Task.sleep(for: .milliseconds(50))
        await settle()
        check("the Digital Crown brings the results round to the front", wasBehind && inFront().allSatisfy { $0 == aside[0] || isOnTheWall($0) })
        check("every result in front of you is within reach", inFront().allSatisfy { near[$0] != nil })
        model.arrange(.spiral)
        await settle()
        check("one set aside in the sphere is back among the results in the spiral", inFront().allSatisfy(isOnTheWall))
        model.arrange(.sphere)
        await settle()
        model.putAllBack()
        model.search("2020")
        if let all = model.matches, all.count > Finder.perPage {
            model.goTo(all.last!)
            var seen = Set(inFront()), here = -1.0
            while here != model.focus { here = model.focus; model.stepYear(-1); seen.formUnion(inFront()) }
            check("stepping through the results reaches all \(all.count)", seen.count == all.count)
        }
        model.search("")
        await settle()

        // Look, twice in a row, before the first has finished fading.
        let once = model.heading
        model.look(0.2)
        try? await Task.sleep(for: .milliseconds(50))
        model.look(0.2)
        await settle()
        check("two quick Looks both happen, and the photos come back", abs(model.heading - once - 0.4) < 0.001 && opacity == 1)

        // Open one, gather its week, pick another from it, then search.
        let first = model.library.count / 2
        model.openPhoto(first)
        model.toggleWeek()
        await settle()
        if let other = model.week.last {
            tap(near[other]!.entity, at: .zero)
            await settle()
            check("picking from the week trades places", model.open == other && model.week.contains(first) && field.size[other] > 0.5 && field.size[first] < 0.2)
        }
        model.look(0.5)
        check("an open photo doesn't turn away from its details", model.pendingLook == 0)
        model.search("2020")
        await settle()
        check("searching closes the open photo", model.open == nil && field.target[model.matches![0]].dimmed == false)
        model.search("")
        await settle()
        let far = Int(model.focus) > 600 ? 0 : model.library.count - 1
        model.nudge(far, closer: true)
        for _ in 0..<40 where !model.isMoved(far) { try? await Task.sleep(for: .milliseconds(25)) }
        await settle()
        check("Hang closer brings a far photo near", abs(simd_distance(field.position[far], eye) - 2.25) < 0.01 && model.isMoved(far))
        for _ in 0..<12 { model.nudge(far, closer: true) }
        for _ in 0..<40 where simd_distance(field.position[far], eye) > TilePose.closest + 0.001 { try? await Task.sleep(for: .milliseconds(50)) }
        await settle()
        model.undoMove()
        await settle()
        check("Hang closer stops short of your face, and doesn't pile up empty undos", simd_distance(field.position[far], eye) > TilePose.closest + 0.01)
        model.putAllBack()
        await settle()

        // Changing the arrangement: nothing may jump on the first frame.
        let watched = Array(near.keys), before = watched.map { fromTurntable(field.position[$0]) }
        model.arrange(.spiral)
        turnTable()
        check("nothing jumps when the arrangement changes", shown?.arrangement == .spiral && zip(watched, before).allSatisfy { simd_distance(fromTurntable(field.position[$0]), $1) < 0.001 })
        await settle()
        // Locked, a drag that starts on a photo turns the space and moves nothing.
        let wasLocked = model.locksPhotos, grabbed = near.values.max { $0.entity.position(relativeTo: root).z < $1.entity.position(relativeTo: root).z }!, facing = model.heading
        model.locksPhotos = true
        let grip = grabbed.entity.position(relativeTo: nil), across = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), root.convert(position: grip, from: nil)))
        for part in 1...20 { drag(grabbed.entity, from: grip, by: across * Float(part) / 8); try? await Task.sleep(for: .milliseconds(25)) }
        try? await Task.sleep(for: .milliseconds(200))
        check("locked, dragging a photo turns the space and moves nothing", model.isTurning && carrying == nil && abs(model.heading - facing) > 0.5 && model.movedCount == 0)
        check("the photo you turn by stays in your hand", near[grabbed.index] === grabbed)
        let turned = model.heading
        turning = nil
        drag(grabbed.entity, from: grip, by: across * 2.5)
        check("a refresh in the middle of a turn doesn't make it leap", abs(model.heading - turned) < 0.001)
        endDrag()
        tap(grabbed.entity, at: grip)
        check("locked photos still open", model.open == grabbed.index && !model.isTurning)
        model.closePhoto()
        model.locksPhotos = false
        await settle()
        let free = near.values.first { $0.isShowing }!
        drag(free.entity, from: free.entity.position(relativeTo: nil), by: [0.1, 0.1, 0])
        endDrag()
        check("unlocked, dragging a photo moves it", model.isMoved(free.index))
        model.putAllBack()
        model.locksPhotos = wasLocked
        await settle()

        let front = Set(near.keys)
        model.turn(to: model.heading + .pi)
        await settle()
        check("turning the spiral brings other photos within reach", front.subtracting(near.keys).count > 20)
        let was = model.reduceMotion
        model.reduceMotion = true
        model.arrange(.sphere)
        turnTable()
        let waits = shown?.arrangement == .spiral && opacity > 0
        await settle()
        check("with Reduce Motion it waits for the dark", waits && shown?.arrangement == .sphere && opacity == 1 && field.isSettled)
        model.reduceMotion = was

        model.controlsAreAway = true
        await settle()
        check("closed controls are offered back", wayBack.isEnabled)
        model.controlsAreAway = false

        // A smaller library lands while a photo's in your hand and small copies are still loading.
        let held2 = near.values.max { $0.index < $1.index }!, entity = held2.entity
        pickUp(held2.index, by: entity)
        carry(by: [0.1, 0, 0])
        await model.useSample(perYear: 20)
        letGo()
        pickUp(held2.index, by: entity)
        carry(by: [0.2, 0, 0])
        letGo()
        await settle()
        check("a refresh in mid-carry moves nothing", model.library.count == 240 && field.count == 240 && model.movedCount == 0 && carrying == nil)
        Self.log.notice("rehearsal done")
    }
}
#endif

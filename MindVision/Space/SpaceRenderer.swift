import MindVisionCore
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
    private let model: SpaceModel
    private let head = HeadTracker()

    private var field = TileField()
    private var cloud: PhotoCloud?
    private var near: [Int: NearPhoto] = [:]
    private var hidden: [Bool] = []
    private var marks: [String: (entity: Entity, mark: Mark)] = [:]

    private var libraryRevision = -1
    private var layoutRevision = -1
    private var shownHeading: Float = .nan
    private var shownArrangement: Arrangement?
    private var shownOpen: Int?
    private var openAt = SIMD2<Float>(0, 0)
    private var needsRegroup = false
    private var needsNear = false
    private var sinceNear: Float = 1
    private var sinceUpload: Float = 0
    private var arrived = 0
    private var loadingSince = ContinuousClock.now
    static let log = Logger(subsystem: "com.risadams.mindvision", category: "space")
    private var loader: Task<Void, Never>?
    private var isCentered = false

    /// How many photos get a sharp picture, a highlight and a target of their own.
    private static let nearLimit = 220
    private static let turnstile = Turnstile(8)

    init(model: SpaceModel) {
        self.model = model
        root.position = [0, 1.35, 0]
        root.addChild(turntable)
        root.addChild(still)
        root.addChild(panel)
        root.addChild(Self.walls())
        panel.components.set(ViewAttachmentComponent(rootView: DetailPanel().environment(model)))
        panel.isEnabled = false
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
            Self.log.info("centred on your eyes, \(eyes.y, privacy: .public) m up")
        }
        if libraryRevision != model.libraryRevision { rebuild() }
        guard let cloud else { return }

        advanceFade(seconds)
        turn(seconds)
        if layoutRevision != model.layoutRevision, !isFadingOut {
            layoutRevision = model.layoutRevision
            let big = model.isBigChange
            model.isBigChange = false
            if model.reduceMotion, big { fadeThrough { [self] in relayout(); field.jump(); redraw = true } } else if !big, field.count > Self.manyPhotos, !model.reduceMotion {
                layOutElsewhere()
            } else {
                relayout()
                if model.reduceMotion { field.jump(); redraw = true }
            }
        }

        let moved = field.step(seconds), turned = shownHeading != model.heading || shownArrangement != model.arrangement
        if turned {
            shownHeading = model.heading
            shownArrangement = model.arrangement
            turntable.transform = Transform(rotation: simd_quatf(angle: model.heading, axis: [0, 1, 0]), translation: model.arrangement.pivot)
            still.position = model.arrangement.pivot
        }
        // Around a sphere's centre everything already faces you, so turning it doesn't redraw a thing.
        if moved || redraw || (turned && model.arrangement != .sphere) {
            redraw = false
            cloud.write(field, eye: eye)
            for photo in near.values { photo.place(field, eye: eye) }
        }
        if turned { for (entity, _) in marks.values { face(entity) } }

        sinceNear += seconds
        if needsNear, sinceNear > 0.12 { refreshNear() }
        if needsRegroup { needsRegroup = false; cloud.regroup(field, hidden: hidden) }

        sinceUpload += seconds
        if sinceUpload > 0.2 {
            sinceUpload = 0
            cloud.atlas.upload()
            cloud.refreshMaterials()
            if model.thumbnailsReady != arrived { model.thumbnailsReady = arrived }
        }
    }
    private var redraw = false

    /// Your eyes, as the turntable sees them.
    private var eye: SIMD3<Float> { toTurntable(.zero) }
    private func toTurntable(_ p: SIMD3<Float>) -> SIMD3<Float> { simd_quatf(angle: -model.heading, axis: [0, 1, 0]).act(p - model.arrangement.pivot) }
    private func fromTurntable(_ p: SIMD3<Float>) -> SIMD3<Float> { simd_quatf(angle: model.heading, axis: [0, 1, 0]).act(p) + model.arrangement.pivot }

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
        guard opacity != goal else { return }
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

    // MARK: A new library

    private func rebuild() {
        libraryRevision = model.libraryRevision
        layoutRevision = -1
        loader?.cancel()
        for photo in near.values { photo.retire() }
        near = [:]
        cloud?.entity.removeFromParent()
        shownOpen = nil
        carrying = nil
        arrived = 0
        let photos = model.library.photos
        cloud = PhotoCloud(count: photos.count)
        guard let cloud else { relabel(); return }
        turntable.addChild(cloud.entity)
        hidden = Array(repeating: false, count: photos.count)
        field.reset(to: model.request.poses(), aspects: photos.map(\.aspect))
        redraw = true
        needsRegroup = true
        shownHeading = .nan
        loadThumbnails(photos)
    }

    /// Small copies of everything, starting with what's closest in time to where you are.
    private func loadThumbnails(_ photos: [PhotoItem]) {
        let source = model.source, focus = Int(model.focus)
        let order = photos.indices.sorted { abs($0 - focus) < abs($1 - focus) }
        let next = OSAllocatedUnfairLock(initialState: 0)
        loadingSince = .now
        loader = Task.detached(priority: .utility) { [weak self] in
            await withTaskGroup(of: Void.self) { group in
                for _ in 0..<8 {
                    group.addTask {
                        while !Task.isCancelled {
                            let n = next.withLock { defer { $0 += 1 }; return $0 }
                            guard n < order.count, let slot = await self?.cloud?.atlas.slot(for: order[n]) else { return }
                            let image = await source.thumbnail(photos[order[n]].id, longSide: slot.cell * 3 / 2)
                            if Task.isCancelled { return }
                            if let image { slot.draw(image) }
                            await self?.thumbnailArrived(order[n])
                        }
                    }
                }
            }
        }
    }

    private func thumbnailArrived(_ index: Int) {
        guard !Task.isCancelled else { return }
        cloud?.atlas.finished(index)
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
            let poses = await Task.detached(priority: .userInitiated) { request.poses() }.value
            guard let self else { return }
            layingOut = false
            if revision == libraryRevision, request.arrangement == model.arrangement, request.matches == model.matches { relayout(poses) } else { layoutIsStale = true }
            if layoutIsStale { layOutElsewhere() }
        }
    }

    private func relayout(_ ready: [TilePose]? = nil) {
        guard field.count == model.library.count, field.count > 0 else { return }
        var poses = ready ?? model.request.poses()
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
        needsNear = true
        needsRegroup = true
        relabel()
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
        if let carrying { always.insert(carrying.index) }
        let wanted = field.nearest(Self.nearLimit, eye: eye, always: always), keep = Set(wanted), photos = model.library.photos
        for (index, photo) in near where !keep.contains(index) {
            photo.retire()
            near[index] = nil
            hidden[index] = false
        }
        for index in wanted {
            let photo: NearPhoto
            if let have = near[index] { photo = have } else {
                photo = NearPhoto(index: index, item: photos[index])
                near[index] = photo
                photo.place(field, eye: eye)
                turntable.addChild(photo.entity)
            }
            let pose = field.target[index], looks = pose.size / max(simd_distance(pose.position, eye), 0.1)
            // About 34 pixels a degree is as sharp as the displays get.
            let pixels = index == model.open ? 2048 : looks * 1950 > 260 ? 512 : looks * 1950 > 130 ? 256 : 128
            photo.sharpen(to: pixels, item: photos[index], from: model.source, turnstile: Self.turnstile) { [weak self, weak photo] in
                guard let self, let photo, near[index] === photo else { return }
                hidden[index] = true
                needsRegroup = true
            }
        }
        needsRegroup = true
    }

    // MARK: Dates, years and island names

    private func relabel() {
        let show = model.matches == nil && model.open == nil
        let wanted = show ? SpaceLayout.marks(for: model.library, in: model.arrangement, focus: model.focus) : []
        let ids = Set(wanted.map(\.id))
        for (id, old) in marks where !ids.contains(id) { old.entity.removeFromParent(); marks[id] = nil }
        for mark in wanted {
            let entity = marks[mark.id]?.entity ?? Entity()
            if marks[mark.id]?.mark.title != mark.title || marks[mark.id]?.mark.detail != mark.detail {
                entity.components.set(ViewAttachmentComponent(rootView: MarkView(title: mark.title, detail: mark.detail)))
            }
            entity.position = mark.position
            entity.scale = .init(repeating: scale(for: mark))
            entity.components.set(OpacityComponent(opacity: 0.6 + 0.4 * mark.emphasis))
            let parent = model.arrangement == .spiral ? still : turntable
            if entity.parent !== parent { parent.addChild(entity) }
            marks[mark.id] = (entity, mark)
            face(entity)
        }
    }

    /// Text keeps the same apparent size however far off it hangs.
    private func scale(for mark: Mark) -> Float {
        let away = simd_length(mark.position + model.arrangement.pivot)
        return max(away, 0.5) / 1.2
    }

    private func face(_ entity: Entity) {
        guard let parent = entity.parent else { return }
        let toEye = root.convert(position: .zero, to: parent) - entity.position
        guard simd_length_squared(toEye) > 1e-6 else { return }
        let forward = simd_normalize(toEye), right = simd_normalize(simd_cross([0, 1, 0], forward))
        entity.orientation = simd_quatf(simd_float3x3(right, simd_cross(forward, right), forward))
    }

    // MARK: Hands

    /// A pinch, on a photo or on the wall behind everything.
    func tap(_ entity: Entity, at location: SIMD3<Float>) {
        if let index = entity.components[PhotoComponent.self]?.index {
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

    func pickUp(_ index: Int) {
        guard carrying == nil, model.open == nil else { return }
        carrying = (index, TilePose(position: field.position[index], size: field.target[index].size, outward: field.outward[index]))
    }

    /// - Parameter offset: how far the hand has gone since the pinch, in the room.
    func carry(by offset: SIMD3<Float>) {
        guard let carrying else { return }
        var pose = carrying.start
        pose.position += simd_quatf(angle: -model.heading, axis: [0, 1, 0]).act(offset)
        // Not inside your head.
        let away = pose.position - eye
        if simd_length(away) < 0.45 { pose.position = eye + simd_normalize(away) * 0.45 }
        field.aim(carrying.index, at: pose, now: true)
        near[carrying.index]?.place(field, eye: eye)
        redraw = near[carrying.index]?.isShowing != true
    }

    func letGo() {
        guard let carrying else { return }
        self.carrying = nil
        model.move(carrying.index, to: field.target[carrying.index])
    }
}

#if DEBUG
extension SpaceRenderer {
    /// Does with code what hands do, through the same functions the gestures call, and logs whether it worked.
    /// It can't check that visionOS recognizes the pinch in the first place. That takes a person.
    func rehearseHands() async {
        func check(_ what: String, _ ok: Bool) { Self.log.notice("rehearsal \(ok ? "ok" : "FAILED", privacy: .public): \(what, privacy: .public)") }
        func settle() async { try? await Task.sleep(for: .seconds(1.2)) }
        await settle()
        model.putAllBack()
        await settle()

        // Carry the closest photo half a metre up and to the right.
        let index = field.nearest(1, eye: eye)[0], start = field.position[index]
        pickUp(index)
        for part in 1...10 { carry(by: SIMD3(0.4, 0.3, 0) * Float(part) / 10); try? await Task.sleep(for: .milliseconds(16)) }
        let held = simd_distance(field.position[index], start)
        letGo()
        await settle()
        check("a carried photo stays where it's put (\(held) m)", abs(held - 0.5) < 0.01 && simd_distance(field.position[index], start) > 0.49 && model.movedCount == 1)
        check("its entity went with it", near[index].map { simd_distance($0.entity.position, field.position[index]) < 0.001 } ?? false)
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
            relayout()
            let found = model.matches ?? []
            return !found.isEmpty && found.allSatisfy { let p = fromTurntable(field.target[$0].position); return p.z < 0 && !field.target[$0].dimmed }
        }())
        model.search("")
        await settle()
        Self.log.notice("rehearsal done")
    }
}
#endif

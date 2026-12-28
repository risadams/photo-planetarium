import Foundation
import PhotoPlanetariumCore

/// Drives the app from launch arguments, for screenshots and quick checks in the simulator. Debug builds only.
///
///     xcrun simctl launch booted com.risadams.photoplanetarium -sample 100 -arrangement spiral -open 1190
enum Rehearsal {
    @MainActor
    static func run(_ model: SpaceModel, enter: () async -> Void, closeControls: () -> Void, leave: () async -> Void) async {
        #if DEBUG
        let said = UserDefaults.standard
        guard !model.isInside, !hasRun else { return }
        hasRun = true
        if said.object(forKey: "sample") != nil { await model.useSample(perYear: max(said.integer(forKey: "sample"), 1)) } else if said.bool(forKey: "enter") {
            await model.checkAccess()
            while model.isReading { try? await Task.sleep(for: .milliseconds(50)) }
        } else { return }
        switch said.string(forKey: "arrangement") {
        case "spiral": model.arrange(.spiral)
        case "place": model.arrange(.islands(.place))
        case "album": model.arrange(.islands(.album))
        case "kind": model.arrange(.islands(.kind))
        default: break
        }
        if said.object(forKey: "room") != nil { model.room = said.double(forKey: "room") }
        // The same as pressing "Use my own photos". With access already refused, Photos answers without asking anyone.
        if said.bool(forKey: "ask") { await model.askForAccess() }
        if said.bool(forKey: "wait") { return }
        await enter()
        try? await Task.sleep(for: .seconds(2))
        if said.object(forKey: "year") != nil { model.yearPosition = said.double(forKey: "year") }
        if let find = said.string(forKey: "find") { model.search(find) }
        if said.object(forKey: "look") != nil { model.look(said.float(forKey: "look")) }
        try? await Task.sleep(for: .seconds(1))
        if said.object(forKey: "open") != nil { model.openPhoto(said.integer(forKey: "open")) }
        if said.bool(forKey: "week") { model.toggleWeek() }
        if said.bool(forKey: "closeControls") { closeControls() }
        if said.bool(forKey: "leave") { await leave() }
        if said.bool(forKey: "refresh") {
            // Waits for a photo to arrive, then refreshes the way the button does.
            while !model.hasChanges { try? await Task.sleep(for: .milliseconds(100)) }
            await model.readLibrary()
        }
        if said.bool(forKey: "cancels") {
            // Asks for far more than anyone waits for, then gives up on all of it. Every request still has to come back.
            let source = model.source, ids = model.library.photos.prefix(200).map(\.id), began = ContinuousClock.now
            await withTaskGroup(of: Void.self) { group in
                for (n, id) in ids.enumerated() {
                    group.addTask {
                        let asking = Task { await source.picture(id, longSide: 1_024) }
                        try? await Task.sleep(for: .milliseconds(n % 40))
                        asking.cancel()
                        _ = await asking.value
                    }
                }
            }
            SpaceRenderer.log.notice("cancels: \(ids.count) requests came back in \(began.duration(to: .now), privacy: .public)")
        }
        if let name = said.string(forKey: "demo") { await demo(name, model) }
        if said.bool(forKey: "pull") {
            // Slides through every year and back, the way a two-handed pull does.
            for i in 0..<540 { model.yearPosition = Double(model.library.years.count) * (0.5 + 0.499 * cos(Double(i) / 540 * 2 * .pi)); try? await Task.sleep(for: .milliseconds(11)) }
        }
        #endif
    }
    /// The simulator's screenshots can't look down, so this puts the controls where they can see them.
    static var showsControlsUpFront: Bool { flag("controlsUpFront") }

    static func flag(_ name: String) -> Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: name)
        #else
        false
        #endif
    }

    #if DEBUG
    /// With `-demo sphere`, `spiral` or `islands`, plays a short tour of that arrangement, for recording the videos in the docs.
    /// Each step is logged as it starts.
    @MainActor private static func demo(_ name: String, _ model: SpaceModel) async {
        func step(_ what: String, _ then: Double, _ change: () async -> Void) async {
            SpaceRenderer.log.notice("demo: \(what, privacy: .public)")
            await change()
            try? await Task.sleep(for: .seconds(then))
        }
        func glide(_ seconds: Double, _ move: (Double) -> Void) async {
            let began = ContinuousClock.now
            var t = 0.0
            while t < 1 {
                t = min(began.duration(to: .now) / .seconds(seconds), 1)
                move(t * t * (3 - 2 * t))
                try? await Task.sleep(for: .milliseconds(11))
            }
        }
        func turn(_ radians: Float, _ seconds: Double) async {
            let from = model.heading
            model.isTurning = true
            await glide(seconds) { model.turn(to: from + radians * Float($0)) }
            model.isTurning = false
        }
        func slide(_ years: Double, _ seconds: Double) async {
            let from = model.yearPosition
            await glide(seconds) { model.yearPosition = from + years * $0 }
        }
        /// Someone would open a photo they're facing, so not just any from that moment.
        func ahead() -> Int {
            let now = Int(model.focus.rounded()), nearby = max(now - 40, 0)...min(now + 40, model.library.count - 1)
            return nearby.min { offCentre($0) < offCentre($1) } ?? now
        }
        func offCentre(_ index: Int) -> Float {
            abs(remainder(SpaceLayout.heading(toward: index, of: model.library, in: model.arrangement) - model.heading, 2 * .pi)) + (model.library.photos[index].aspect > 1.2 ? 0 : 1)
        }

        await step("start", 1.5) {}
        switch name {
        case "sphere":
            await step("turn", 1) { await turn(1.1, 3.5) }
            await step("years", 1.5) { await slide(-4, 5) }
            await step("open", 3) { model.openPhoto(ahead()) }
            await step("week", 3.5) { model.toggleWeek() }
            await step("close", 2) { model.closePhoto() }
        case "spiral":
            await step("turn", 1) { await turn(3.6, 6) }
            await step("years", 1.5) { await slide(-5, 6) }
            await step("open", 3) { model.openPhoto(ahead()) }
            await step("close", 2) { model.closePhoto() }
        default:
            await step("turn", 1) { await turn(1.4, 4) }
            await step("kind", 4) { model.arrange(.islands(.kind)) }
            await step("album", 4) { model.arrange(.islands(.album)) }
            await step("place", 3) { model.arrange(.islands(.place)) }
            await step("open", 3) { model.openPhoto(ahead()) }
            await step("close", 2) { model.closePhoto() }
        }
        await step("end", 0) {}
    }

    @MainActor private static var hasRun = false
    @MainActor private static var times: [Duration] = []

    /// With `-timing 1`, logs how long the slowest frames take us, a few hundred frames at a time.
    @MainActor static func timed(_ time: Duration) {
        guard UserDefaults.standard.bool(forKey: "timing") else { return }
        times.append(time)
        guard times.count == 270 else { return }
        times.sort()
        SpaceRenderer.log.notice("timing: typical \(times[135], privacy: .public), 1 in 20 over \(times[256], privacy: .public), worst \(times[269], privacy: .public)")
        times = []
    }
    #endif
}

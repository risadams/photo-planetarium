import Foundation
import MindVisionCore

/// Drives the app from launch arguments, for screenshots and quick checks in the simulator. Debug builds only.
///
///     xcrun simctl launch booted com.risadams.mindvision -sample 100 -arrangement spiral -open 1190
enum Rehearsal {
    @MainActor
    static func run(_ model: SpaceModel, enter: () async -> Void) async {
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
        if said.bool(forKey: "wait") { return }
        await enter()
        try? await Task.sleep(for: .seconds(2))
        if said.object(forKey: "year") != nil { model.yearPosition = said.double(forKey: "year") }
        if let find = said.string(forKey: "find") { model.search(find) }
        if said.object(forKey: "look") != nil { model.look(said.float(forKey: "look")) }
        try? await Task.sleep(for: .seconds(1))
        if said.object(forKey: "open") != nil { model.openPhoto(said.integer(forKey: "open")) }
        if said.bool(forKey: "week") { model.toggleWeek() }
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

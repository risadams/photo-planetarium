import MindVisionCore
import RealityKit
import SwiftUI

struct SpaceView: View {
    @Environment(SpaceModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var renderer: SpaceRenderer?
    @State private var turnedFrom: Float?
    @State private var pulledFrom: Double?
    /// Where the drag began that turned into half of a two-handed pull. It's done for: when the other hand lets go first, this
    /// one shouldn't grab a photo.
    @State private var spentDrag: Point3D?
    // SwiftUI resets these however a gesture ends. onEnded only runs when it ends well.
    @GestureState private var isDragging = false
    @GestureState private var isPulling = false

    var body: some View {
        RealityView { content in
            let renderer = SpaceRenderer(model: model) { openWindow(id: SceneID.controls) }
            self.renderer = renderer
            content.add(renderer.root)
            Task { await renderer.start() }
            _ = content.subscribe(to: SceneEvents.Update.self) { renderer.step(Float($0.deltaTime)) }
            _ = content.subscribe(to: AccessibilityEvents.Activate.self) { event in renderer.tap(event.entity, at: event.entity.position(relativeTo: nil)) }
            _ = content.subscribe(to: AccessibilityEvents.CustomAction.self) { event in renderer.nudge(event.entity, closer: event.key == NearPhoto.closer) }
        }
        .gesture(tap)
        .simultaneousGesture(drag)
        .simultaneousGesture(pull)
        .onChange(of: isDragging) { if !isDragging { endDrag() } }
        .onChange(of: isPulling) { if !isPulling { pulledFrom = nil } }
        .preferredSurroundingsEffect(.dim(intensity: 1 - model.room))
        .onChange(of: reduceMotion, initial: true) { model.reduceMotion = reduceMotion }
        .onWorldRecenter { renderer?.recenter() }
        .onAppear { model.isInside = true }
        .onDisappear {
            renderer?.stop()
            model.isTurning = false
            model.closePhoto()
            model.isInside = false
            // However you leave, and whether or not the controls are still around, you land on the first screen.
            openWindow(id: SceneID.welcome)
            dismissWindow(id: SceneID.controls)
        }
    }

    private var tap: some Gesture {
        SpatialTapGesture().targetedToAnyEntity().onEnded { value in
            renderer?.tap(value.entity, at: value.convert(value.location3D, from: .local, to: .scene))
        }
    }

    /// Pinch a photo and it comes with you. Pinch the space between them and the whole thing turns.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 12).targetedToAnyEntity()
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { value in
                guard let renderer else { return }
                if pulledFrom != nil { spentDrag = value.startLocation3D }
                guard spentDrag != value.startLocation3D else { return }
                let moved = value.convert(value.translation3D, from: .local, to: .scene)
                if let index = value.entity.components[PhotoComponent.self]?.index, turnedFrom == nil {
                    renderer.pickUp(index, by: value.entity)
                    renderer.carry(by: moved)
                } else if model.open == nil {
                    let start = turnedFrom ?? model.heading
                    turnedFrom = start
                    model.isTurning = true
                    // The wall you pinched is far away, so measure the turn as an angle: it follows your hand across your view.
                    let from = renderer.root.convert(position: value.convert(value.startLocation3D, from: .local, to: .scene), from: nil)
                    model.turn(to: start + model.arrangement.turn(from: from, moved: moved) * Self.turnGain)
                }
            }
            .onEnded { _ in endDrag() }
    }
    /// A comfortable sweep of the hand covers about a third of the space.
    private static let turnGain: Float = 1.5

    private func endDrag() {
        renderer?.letGo()
        turnedFrom = nil
        model.isTurning = false
    }

    /// Two hands: spread to pull older years in, close to come back.
    private var pull: some Gesture {
        MagnifyGesture().targetedToAnyEntity()
            .updating($isPulling) { _, isPulling, _ in isPulling = true }
            .onChanged { value in
                guard model.open == nil, renderer?.carrying == nil else { return }
                if pulledFrom == nil { endDrag() }
                let start = pulledFrom ?? model.yearPosition
                pulledFrom = start
                model.yearPosition = min(max(start - log2(max(value.magnification, 0.05)) * 2, 0), Double(model.library.years.count) - 0.001)
            }
            .onEnded { _ in pulledFrom = nil }
    }
}

/// All that's left when the controls have been closed.
struct ShowControlsButton: View {
    let action: () -> Void

    var body: some View {
        Button("Show controls", systemImage: "slider.horizontal.3", action: action).quietButton().padding(12).glassBackgroundEffect(in: .capsule)
    }
}

/// A date, a year or an island's name, floating among the photos.
struct MarkView: View {
    let title: String
    let detail: String?

    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(Brand.label(20)).foregroundStyle(Brand.ink)
            if let detail { Text(detail).font(Brand.number(15)).foregroundStyle(Brand.inkSoft) }
        }
        .fixedSize()
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(Color.black.opacity(0.45), in: .capsule)
        .glassBackgroundEffect(in: .capsule)
        .accessibilityElement(children: .combine)
        .allowsHitTesting(false)
    }
}

import MindVisionCore
import RealityKit
import SwiftUI

struct SpaceView: View {
    @Environment(SpaceModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var renderer: SpaceRenderer?
    @State private var turnedFrom: Float?
    @State private var pulledFrom: Double?

    var body: some View {
        RealityView { content in
            let renderer = SpaceRenderer(model: model)
            self.renderer = renderer
            content.add(renderer.root)
            Task { await renderer.start() }
            _ = content.subscribe(to: SceneEvents.Update.self) { renderer.step(Float($0.deltaTime)) }
            _ = content.subscribe(to: AccessibilityEvents.Activate.self) { event in renderer.tap(event.entity, at: event.entity.position(relativeTo: nil)) }
        }
        .gesture(tap)
        .simultaneousGesture(drag)
        .simultaneousGesture(pull)
        .preferredSurroundingsEffect(.dim(intensity: 1 - model.room))
        .onChange(of: reduceMotion, initial: true) { model.reduceMotion = reduceMotion }
        .onWorldRecenter { renderer?.recenter() }
        .onAppear { model.isInside = true }
        .onDisappear {
            renderer?.stop()
            model.isTurning = false
            model.isInside = false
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
            .onChanged { value in
                guard let renderer, pulledFrom == nil else { return }
                let moved = value.convert(value.translation3D, from: .local, to: .scene)
                if let index = value.entity.components[PhotoComponent.self]?.index, turnedFrom == nil {
                    renderer.pickUp(index)
                    renderer.carry(by: moved)
                } else if model.open == nil {
                    let start = turnedFrom ?? model.heading
                    turnedFrom = start
                    model.isTurning = true
                    // The wall you pinched is far away, so measure the turn as an angle: it follows your hand across your view.
                    let from = renderer.root.convert(position: value.convert(value.startLocation3D, from: .local, to: .scene), from: nil)
                    model.turn(to: start - moved.x * sign(-from.z) / max(simd_length(SIMD2(from.x, from.z)), 1) * Self.turnGain)
                }
            }
            .onEnded { _ in endDrag() }
    }
    /// A comfortable sweep of the hand covers about a third of the space.
    private static let turnGain: Float = 1.5
    private func sign(_ x: Float) -> Float { x < 0 ? -1 : 1 }

    private func endDrag() {
        renderer?.letGo()
        turnedFrom = nil
        model.isTurning = false
    }

    /// Two hands: spread to pull older years in, close to come back.
    private var pull: some Gesture {
        MagnifyGesture().targetedToAnyEntity()
            .onChanged { value in
                guard model.open == nil, renderer?.carrying == nil else { return }
                let start = pulledFrom ?? model.yearPosition
                pulledFrom = start
                model.yearPosition = min(max(start - log2(max(value.magnification, 0.05)) * 2, 0), Double(model.library.years.count) - 0.001)
            }
            .onEnded { _ in pulledFrom = nil }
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

import MindVisionCore
import RealityKit
import UIKit

/// Marks an entity as a photo you can look at, pinch and carry.
struct PhotoComponent: Component { var index: Int }

/// One photo close enough to be a thing of its own: a sharp picture, a highlight when you look at it, and something to pinch.
@MainActor
final class NearPhoto {
    let entity = Entity()
    private(set) var index: Int
    /// Until the sharp copy lands, the cloud keeps drawing the small one.
    private(set) var isShowing = false
    private var pixels = 0
    private var texture: TextureResource?
    private var loading: Task<Void, Never>?
    private var isDimmed = false
    private var spoken: (role: Role, place: String?)?

    /// What VoiceOver can do with it. While a photo's open, the ones behind it would only close it, so they keep quiet.
    enum Role { case hanging, open, behind }
    static let closer: LocalizedStringResource = "Hang it closer", farther: LocalizedStringResource = "Hang it farther"

    private static var shapes: [Int: (mesh: MeshResource, collider: ShapeResource)] = [:]
    /// Rounding to a hundredth lets photos of nearly the same shape share a mesh.
    private static func shape(_ aspect: Float) -> (mesh: MeshResource, collider: ShapeResource) {
        let key = Int((aspect * 100).rounded())
        if let made = shapes[key] { return made }
        let width = aspect >= 1 ? 1 : aspect, height = aspect >= 1 ? 1 / aspect : 1
        let shape = (MeshResource.generatePlane(width: width, height: height, cornerRadius: 0.03), ShapeResource.generateBox(width: width, height: height, depth: 0.02))
        shapes[key] = shape
        return shape
    }

    /// The highlight needs something to light up. Until the sharp copy's here, that's a clear pane over the small one. They all
    /// share this, because making a couple of hundred materials at once is slow enough to see.
    private static let clear: UnlitMaterial = {
        var clear = UnlitMaterial(applyPostProcessToneMap: false)
        clear.blending = .transparent(opacity: 0.0)
        return clear
    }()

    init(index: Int, item: PhotoItem) {
        self.index = index
        entity.name = "photo"
        entity.components.set(PhotoComponent(index: index))
        entity.components.set(InputTargetComponent())
        entity.components.set(CollisionComponent(shapes: [Self.shape(item.aspect).collider], mode: .trigger))
        entity.components.set(HoverEffectComponent(.spotlight(.init(color: .white, strength: 0.7))))
        entity.components.set(ModelComponent(mesh: Self.shape(item.aspect).mesh, materials: [Self.clear]))
        speak(as: .hanging, item)
    }

    func speak(as role: Role, _ item: PhotoItem) {
        if let spoken, spoken.role == role, spoken.place == item.place { return }
        spoken = (role, item.place)
        var words = AccessibilityComponent()
        words.isAccessibilityElement = role != .behind
        words.traits = role == .hanging ? [.button, .image] : .image
        words.label = "\(item.kind.name)\(item.place.map { ", \($0)" } ?? ""), \(item.date.formatted(date: .long, time: .omitted))"
        if role == .hanging {
            words.systemActions = [.activate]
            words.customActions = [Self.closer, Self.farther]
        }
        entity.components.set(words)
    }

    /// The size of an open photo's picture.
    static let full = 2048

    /// Fetches a sharper copy if this photo has grown, or a smaller one if it was open and isn't now: a full-size picture is
    /// 17 MB, and they'd add up. `done` runs when what's on screen changes, or with false if the picture couldn't be had.
    func sharpen(to wanted: Int, item: PhotoItem, from source: any PhotoSource, turnstile: Turnstile, done: @escaping @MainActor (Bool) -> Void) {
        guard wanted > pixels || (pixels == Self.full && wanted < Self.full) else { return }
        pixels = wanted
        loading?.cancel()
        loading = Task { [weak self] in
            guard let image = await turnstile.pass({ Task.isCancelled ? nil : await source.picture(item.id, longSide: wanted) }), !Task.isCancelled,
                  let texture = try? await TextureResource(image: image, options: .init(semantic: .color, mipmapsMode: .allocateAndGenerateAll)), !Task.isCancelled,
                  let self else {
                // Leave the small copy up, and let it try again next time it's asked.
                if !Task.isCancelled, let self { pixels = 0; done(false) }
                return
            }
            self.texture = texture
            entity.components.set(ModelComponent(mesh: Self.shape(item.aspect).mesh, materials: [material()]))
            isShowing = true
            done(true)
        }
    }

    func place(_ field: TileField, eye: SIMD3<Float>) {
        // A millimetre in front of its own small copy, so the two never fight over which is on top.
        let facing = field.facing(index, eye: eye)
        entity.transform = Transform(scale: .init(repeating: max(field.size[index], 0.0001)), rotation: simd_quatf(facing), translation: field.position[index] + facing.columns.2 * 0.001)
        let dimmed = field.target[index].dimmed
        if dimmed != isDimmed {
            isDimmed = dimmed
            if isShowing { entity.components[ModelComponent.self]?.materials = [material()] }
        }
    }

    private func material() -> UnlitMaterial {
        var material = UnlitMaterial(applyPostProcessToneMap: false)
        material.color = .init(tint: isDimmed ? PhotoCloud.dimTint : .white, texture: texture.map { .init($0) })
        return material
    }

    func retire() {
        loading?.cancel()
        entity.removeFromParent()
    }
}

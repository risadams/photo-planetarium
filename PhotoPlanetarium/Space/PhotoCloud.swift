import Metal
import PhotoPlanetariumCore
import RealityKit
import UIKit

/// Every photo that isn't near enough to need its own picture, drawn as one mesh.
@MainActor
final class PhotoCloud {
    let entity = Entity()
    let atlas: PhotoAtlas
    private let mesh: LowLevelMesh
    private let count: Int
    private var bounds = BoundingBox(min: .init(repeating: -80), max: .init(repeating: 80))
    private var texturedPages = 0

    /// What a dimmed photo is multiplied by.
    static let dimTint = UIColor(white: 0.2, alpha: 1)
    static let blank = UIColor(red: 0.29, green: 0.255, blue: 0.227, alpha: 1)

    init?(count: Int) {
        guard count > 0, let atlas = PhotoAtlas(count: count) else { return nil }
        var descriptor = LowLevelMesh.Descriptor()
        descriptor.vertexCapacity = count * TileField.verticesPerTile
        descriptor.indexCapacity = count * TileField.indicesPerTile
        descriptor.indexType = .uint32
        // Corners change every frame something moves. Texture coordinates never do, so they get a buffer of their own.
        descriptor.vertexAttributes = [
            .init(semantic: .position, format: .float3, layoutIndex: 0, offset: 0),
            .init(semantic: .uv0, format: .float2, layoutIndex: 1, offset: 0),
        ]
        descriptor.vertexLayouts = [.init(bufferIndex: 0, bufferStride: 12), .init(bufferIndex: 1, bufferStride: 8)]
        guard let mesh = try? LowLevelMesh(descriptor: descriptor), let resource = try? MeshResource(from: mesh) else { return nil }
        self.atlas = atlas
        self.mesh = mesh
        self.count = count
        mesh.replaceUnsafeMutableBytes(bufferIndex: 1) { atlas.writeUVs(into: $0) }
        entity.components.set(ModelComponent(mesh: resource, materials: materials()))
    }

    func write(_ field: TileField, eye: SIMD3<Float>) {
        mesh.replaceUnsafeMutableBytes(bufferIndex: 0) { field.writeCorners(into: $0, eye: eye) }
    }

    func regroup(_ field: TileField, hidden: [Bool]) {
        var runs: [CloudRun] = []
        mesh.replaceUnsafeMutableIndices { runs = field.writeIndices(into: $0, perPage: atlas.perPage, hidden: hidden) }
        mesh.parts.replaceAll(runs.map {
            LowLevelMesh.Part(indexOffset: $0.start * MemoryLayout<UInt32>.stride, indexCount: $0.count, topology: .triangle, materialIndex: $0.page * 2 + ($0.dimmed ? 1 : 0), bounds: bounds)
        })
    }

    /// Pages get their texture the first time one of their photos arrives.
    func refreshMaterials() {
        let ready = (0..<atlas.pageCount).count { atlas.texture(page: $0) != nil }
        guard ready != texturedPages else { return }
        texturedPages = ready
        entity.components[ModelComponent.self]?.materials = materials()
    }

    private func materials() -> [any Material] {
        (0..<atlas.pageCount).flatMap { page -> [any Material] in
            [false, true].map { dimmed in
                var material = UnlitMaterial(applyPostProcessToneMap: false)
                if let texture = atlas.texture(page: page) {
                    var sampler = MaterialParameters.Texture.Sampler()
                    sampler.modify { $0.minFilter = .linear; $0.magFilter = .linear; $0.mipFilter = .linear }
                    material.color = .init(tint: dimmed ? Self.dimTint : .white, texture: .init(texture, sampler: sampler))
                } else {
                    material.color = .init(tint: dimmed ? UIColor(white: 0.07, alpha: 1) : Self.blank)
                }
                return material
            }
        }
    }
}

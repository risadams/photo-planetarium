import CoreGraphics
import Metal
import MindVisionCore
import RealityKit

/// Small copies of every photo, packed into a few big textures so tens of thousands can be drawn at once.
@MainActor
final class PhotoAtlas {
    nonisolated static let side = 2048

    /// Pixels along one side of a photo's square. Bigger libraries get smaller squares, so the whole thing stays near 200 MB.
    let cell: Int
    let perRow: Int
    let perPage: Int
    let pageCount: Int
    private let count: Int
    private let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private var pages: [Page?]
    private var nextUpload = 0

    @MainActor
    private final class Page {
        let texture: LowLevelTexture
        let resource: TextureResource
        var staging: (any MTLBuffer)?
        var isDirty = true
        var waiting: Int
        init(texture: LowLevelTexture, resource: TextureResource, staging: any MTLBuffer, waiting: Int) {
            self.texture = texture; self.resource = resource; self.staging = staging; self.waiting = waiting
        }
    }

    init?(count: Int) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = queue
        self.count = count
        cell = [64, 48, 32, 24].first { count * $0 * $0 * 4 <= 200_000_000 } ?? 16
        perRow = Self.side / cell
        perPage = perRow * perRow
        pageCount = max(1, (count + perPage - 1) / perPage)
        pages = Array(repeating: nil, count: pageCount)
    }

    /// Texture coordinates for a photo's corners, in the order `TileField.writeCorners` uses. Inset so neighbors don't bleed in.
    func writeUVs(into raw: UnsafeMutableRawBufferPointer) {
        let out = raw.bindMemory(to: SIMD2<Float>.self), side = Float(Self.side), inset: Float = 1
        for i in 0..<count {
            let slot = i % perPage, x = Float(slot % perRow * cell), y = Float(slot / perRow * cell)
            let left = (x + inset) / side, right = (x + Float(cell) - inset) / side
            let top = 1 - (y + inset) / side, bottom = 1 - (y + Float(cell) - inset) / side
            out[i * 4] = [left, bottom]; out[i * 4 + 1] = [right, bottom]; out[i * 4 + 2] = [right, top]; out[i * 4 + 3] = [left, top]
        }
    }

    func texture(page: Int) -> TextureResource? { pages[page]?.resource }

    /// A photo's square of memory, to be drawn into off the main thread. Two photos never share one.
    struct Slot: @unchecked Sendable {
        let pixels: UnsafeMutableRawPointer
        let keepAlive: any MTLBuffer
        let cell: Int

        func draw(_ image: CGImage) {
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: pixels, width: cell, height: cell, bitsPerComponent: 8, bytesPerRow: PhotoAtlas.side * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return }
            context.interpolationQuality = .medium
            // Stretched to a square here, and back to its own shape when it's drawn.
            context.draw(image, in: CGRect(x: 0, y: 0, width: cell, height: cell))
        }
    }

    func slot(for index: Int) -> Slot? {
        let number = index / perPage
        if pages[number] == nil { pages[number] = makePage(number) }
        guard let staging = pages[number]?.staging else { return nil }
        let slot = index % perPage, offset = (slot / perRow * cell * Self.side + slot % perRow * cell) * 4
        return Slot(pixels: staging.contents() + offset, keepAlive: staging, cell: cell)
    }

    /// Call once per photo, whether or not it could be read, so a finished page can let go of its working copy.
    func finished(_ index: Int) {
        guard let page = pages[index / perPage] else { return }
        page.waiting -= 1
        page.isDirty = true
    }

    /// Sends one changed page to the GPU. Takes turns, so a busy page can't keep the others waiting.
    func upload() {
        let turns = (0..<pageCount).map { (nextUpload + $0) % pageCount }
        guard let number = turns.first(where: { pages[$0]?.isDirty == true && pages[$0]?.staging != nil }), let page = pages[number], let staging = page.staging,
              let commands = queue.makeCommandBuffer() else { return }
        nextUpload = number + 1
        page.isDirty = false
        let texture = page.texture.replace(using: commands)
        guard let blit = commands.makeBlitCommandEncoder() else { return }
        let size = MTLSize(width: Self.side, height: Self.side, depth: 1)
        blit.copy(from: staging, sourceOffset: 0, sourceBytesPerRow: Self.side * 4, sourceBytesPerImage: Self.side * Self.side * 4, sourceSize: size, to: texture, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
        commands.commit()
        if page.waiting <= 0 { page.staging = nil }
    }

    private func makePage(_ number: Int) -> Page? {
        let descriptor = LowLevelTexture.Descriptor(textureType: .type2D, pixelFormat: .rgba8Unorm_srgb, width: Self.side, height: Self.side, mipmapLevelCount: 4, textureUsage: [.shaderRead, .renderTarget])
        guard let texture = try? LowLevelTexture(descriptor: descriptor), let resource = try? TextureResource(from: texture),
              let staging = device.makeBuffer(length: Self.side * Self.side * 4, options: .storageModeShared) else { return nil }
        // Photos that haven't arrived yet show as blank warm-gray prints.
        staging.contents().bindMemory(to: UInt32.self, capacity: Self.side * Self.side).update(repeating: 0xFF3A_4149, count: Self.side * Self.side)
        return Page(texture: texture, resource: resource, staging: staging, waiting: min(perPage, count - number * perPage))
    }
}

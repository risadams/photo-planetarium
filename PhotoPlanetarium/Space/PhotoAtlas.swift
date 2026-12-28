import CoreGraphics
import Metal
import PhotoPlanetariumCore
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
    /// One line for everyone, so a new atlas can't copy from an old one before the old one's pictures have landed.
    private static let sharedQueue = MTLCreateSystemDefaultDevice()?.makeCommandQueue()
    private var pages: [Page?]
    private var nextUpload = 0

    @MainActor
    private final class Page {
        let texture: LowLevelTexture
        let resource: TextureResource
        var staging: (any MTLBuffer)?
        var isDirty = true
        /// Until something's been sent, there's no telling what the texture holds.
        var hasPictures = false
        var waiting: Int
        init(texture: LowLevelTexture, resource: TextureResource, staging: any MTLBuffer, waiting: Int) {
            self.texture = texture; self.resource = resource; self.staging = staging; self.waiting = waiting
        }
    }

    init?(count: Int) {
        guard let queue = Self.sharedQueue else { return nil }
        device = queue.device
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

    /// Nil until the page has something to show.
    func texture(page: Int) -> TextureResource? { pages[page].flatMap { $0.hasPictures ? $0.resource : nil } }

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
        guard index < count else { return nil }
        let number = index / perPage
        if pages[number] == nil { pages[number] = makePage(number) }
        guard let staging = pages[number]?.staging else { return nil }
        let slot = index % perPage, offset = (slot / perRow * cell * Self.side + slot % perRow * cell) * 4
        return Slot(pixels: staging.contents() + offset, keepAlive: staging, cell: cell)
    }

    /// Copies the squares of photos that were already here before a refresh, so the space doesn't go blank over one new photo.
    /// Pages with pictures still on their way to the GPU are left out, and load again.
    /// - Parameters:
    ///   - was: for each photo now, where it was before.
    ///   - drawn: which of the photos before had a picture.
    /// - Returns: the photos that no longer need loading.
    func carryOver(from old: PhotoAtlas, was: [Int?], drawn: [Bool]) -> Set<Int> {
        guard old.cell == cell, let commands = queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder() else { return [] }
        var kept: Set<Int> = [], textures: [Int: any MTLTexture] = [:], i = 0
        while i < was.count {
            guard let before = was[i], drawn[before], let page = old.pages[before / perPage], !page.isDirty, slot(for: i) != nil, let staging = pages[i / perPage]?.staging else { i += 1; continue }
            // Most neighbors stay neighbors, so whole stretches of a row can go at once.
            var run = 1
            while i + run < was.count, was[i + run] == before + run, drawn[before + run], (i + run) % perRow != 0, (before + run) % perRow != 0 { run += 1 }
            let texture = textures[before / perPage] ?? page.texture.read(), from = before % perPage, to = i % perPage
            textures[before / perPage] = texture
            blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: from % perRow * cell, y: from / perRow * cell, z: 0), sourceSize: MTLSize(width: run * cell, height: cell, depth: 1),
                      to: staging, destinationOffset: (to / perRow * cell * Self.side + to % perRow * cell) * 4, destinationBytesPerRow: Self.side * 4, destinationBytesPerImage: Self.side * Self.side * 4)
            for n in i..<i + run { kept.insert(n); finished(n) }
            i += run
        }
        blit.endEncoding()
        // Straight on to the textures, all in one go. Taking turns would leave the photos around you blank for a second or two.
        for number in Set(kept.map { $0 / perPage }) { if let page = pages[number] { send(page, using: commands) } }
        commands.commit()
        return kept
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
        guard let number = turns.first(where: { pages[$0]?.isDirty == true && pages[$0]?.staging != nil }), let page = pages[number],
              let commands = queue.makeCommandBuffer() else { return }
        nextUpload = number + 1
        send(page, using: commands)
        commands.commit()
    }

    private func send(_ page: Page, using commands: any MTLCommandBuffer) {
        guard let staging = page.staging else { return }
        page.isDirty = false
        page.hasPictures = true
        let texture = page.texture.replace(using: commands)
        guard let blit = commands.makeBlitCommandEncoder() else { return }
        let size = MTLSize(width: Self.side, height: Self.side, depth: 1)
        blit.copy(from: staging, sourceOffset: 0, sourceBytesPerRow: Self.side * 4, sourceBytesPerImage: Self.side * Self.side * 4, sourceSize: size, to: texture, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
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

#if DEBUG
extension PhotoAtlas {
    /// Gives 3,000 photos a plain color each, brings them over with one new photo in front, and reads every color back.
    static func rehearseCarryOver() -> Bool {
        func color(_ i: Int) -> UInt32 { 0xFF00_0000 | UInt32(truncatingIfNeeded: i &* 2_654_435_761) & 0x00FF_FFFF }
        guard let old = PhotoAtlas(count: 3_000), let new = PhotoAtlas(count: 3_001) else { return false }
        for i in 0..<3_000 {
            guard let slot = old.slot(for: i) else { return false }
            for y in 0..<slot.cell { (slot.pixels + y * side * 4).bindMemory(to: UInt32.self, capacity: slot.cell).update(repeating: color(i), count: slot.cell) }
            old.finished(i)
        }
        for _ in 0..<old.pageCount { old.upload() }
        // The first is new, and number 1,500 was edited.
        let kept = new.carryOver(from: old, was: (0...3_000).map { $0 == 0 || $0 == 1_500 ? nil : $0 - 1 }, drawn: Array(repeating: true, count: 3_000))
        guard kept.count == 2_999, (0..<new.pageCount).allSatisfy({ new.texture(page: $0) != nil }) else { return false }
        for number in 0..<new.pageCount {
            guard let page = new.pages[number], let copy = new.device.makeBuffer(length: side * side * 4, options: .storageModeShared),
                  let commands = new.queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder() else { return false }
            blit.copy(from: page.texture.read(), sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: side, height: side, depth: 1), to: copy, destinationOffset: 0, destinationBytesPerRow: side * 4, destinationBytesPerImage: side * side * 4)
            blit.endEncoding()
            commands.commit()
            commands.waitUntilCompleted()
            let pixels = copy.contents().bindMemory(to: UInt32.self, capacity: side * side)
            for i in number * new.perPage..<min((number + 1) * new.perPage, 3_001) {
                let slot = i % new.perPage, middle = (slot / new.perRow * new.cell + new.cell / 2) * side + slot % new.perRow * new.cell + new.cell / 2
                guard pixels[middle] == (kept.contains(i) ? color(i - 1) : 0xFF3A_4149) else { return false }
            }
        }
        return true
    }
}
#endif

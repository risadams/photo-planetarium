import CoreGraphics
import PhotoPlanetariumCore
import PhotoPlanetariumSamples

/// Where photos come from. Photo Planetarium only ever reads, so there's nothing here that writes.
protocol PhotoSource: Sendable {
    /// Everything we're allowed to see, in any order.
    func items() async -> [PhotoItem]
    /// A small copy, even if it's soft. Without `downloading`, nil means it's only in iCloud.
    func thumbnail(_ id: String, longSide: Int, downloading: Bool) async -> CGImage?
    /// A sharp copy, fetched from iCloud if it isn't here.
    func picture(_ id: String, longSide: Int) async -> CGImage?
}

/// The made-up library, for the simulator and for looking around before you share your own.
struct SampleSource: PhotoSource {
    private let samples: [String: SampleLibrary.Sample]

    init(perYear: Int = 100) {
        let all = SampleLibrary.samples(perYear: Array(repeating: perYear, count: 12))
        samples = Dictionary(uniqueKeysWithValues: all.map { ($0.item.id, $0) })
    }

    func items() async -> [PhotoItem] { samples.values.map(\.item) }
    func thumbnail(_ id: String, longSide: Int, downloading: Bool) async -> CGImage? { samples[id].flatMap { ScenePainter.image(for: $0, longSide: longSide) } }
    func picture(_ id: String, longSide: Int) async -> CGImage? { await thumbnail(id, longSide: longSide, downloading: true) }
}

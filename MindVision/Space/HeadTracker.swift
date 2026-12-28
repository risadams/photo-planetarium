import ARKit
import QuartzCore
import simd

/// Where your eyes are, so the photos hang around them whether you're standing or sitting.
@MainActor
final class HeadTracker {
    private let session = ARKitSession()
    private let provider = WorldTrackingProvider()

    func start() async {
        guard WorldTrackingProvider.isSupported else { return }
        try? await session.run([provider])
    }

    func stop() { session.stop() }

    /// In metres from the space's origin on the floor. Nil until tracking settles.
    var position: SIMD3<Float>? {
        guard provider.state == .running, let anchor = provider.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()), anchor.isTracked else { return nil }
        let p = anchor.originFromAnchorTransform.columns.3
        // The first readings can say your eyes are on the floor. They aren't.
        return p.y > 0.2 ? SIMD3(p.x, p.y, p.z) : nil
    }
}

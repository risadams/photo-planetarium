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

    private var pose: simd_float4x4? {
        guard provider.state == .running, let anchor = provider.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()), anchor.isTracked else { return nil }
        return anchor.originFromAnchorTransform
    }

    /// Which way you're facing, in radians around the vertical, positive to the left. Zero is the way the space opened.
    var yaw: Float {
        guard let back = pose?.columns.2, abs(back.x) + abs(back.z) > 0.01 else { return 0 }
        return atan2(back.x, back.z)
    }

    /// In metres from the space's origin on the floor. Nil until tracking settles.
    var position: SIMD3<Float>? {
        guard let p = pose?.columns.3 else { return nil }
        // The first readings can say your eyes are on the floor. They aren't.
        return p.y > 0.2 ? SIMD3(p.x, p.y, p.z) : nil
    }
}

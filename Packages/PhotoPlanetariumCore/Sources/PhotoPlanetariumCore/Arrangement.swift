import Foundation
import simd

public enum Grouping: String, Codable, CaseIterable, Sendable {
    case place, album, kind
}

/// How the photos hang in the air.
public enum Arrangement: Hashable, Sendable {
    case sphere
    case spiral
    case islands(Grouping)

    /// Moves are remembered separately for each of these.
    public var key: String {
        switch self {
        case .sphere: "sphere"
        case .spiral: "spiral"
        case .islands(let grouping): "islands.\(grouping.rawValue)"
        }
    }

    /// Where the arrangement turns, relative to your eyes, in metres.
    public var pivot: SIMD3<Float> {
        switch self {
        case .sphere: [0, 0, 0]
        case .spiral: [0, 0, -4.6]
        case .islands: [0, -0.4, -3.1]
        }
    }

    /// You're inside the sphere, but you look at the spiral and the islands from outside. The side you see of those goes the
    /// other way when they turn, so turning them by hand or by button has to go the other way too.
    public var turnSign: Float { self == .sphere ? 1 : -1 }

    /// How far to turn when a hand that pinched at `from` has gone `moved`, both in metres and seen from your eyes.
    /// Measured as an angle around you, so it follows your hand whichever way you face, and pushing or pulling does nothing.
    public func turn(from: SIMD3<Float>, moved: SIMD3<Float>) -> Float {
        // Straight up or down there's no sideways to speak of, so hold back near there, however far away the pinch was.
        (from.z * moved.x - from.x * moved.z) / max(from.x * from.x + from.z * from.z, simd_length_squared(from) / 81, 0.0001) * turnSign
    }
}

/// Where one photo hangs, relative to its arrangement's pivot.
public struct TilePose: Hashable, Codable, Sendable {
    public var position: SIMD3<Float>
    /// Length of the photo's longer edge, in metres.
    public var size: Float
    /// 0 faces you. 1 faces outward from the arrangement's axis, like a poster on a column.
    public var outward: Float
    /// Stepped back because it doesn't match what you're looking for.
    public var dimmed: Bool

    public init(position: SIMD3<Float>, size: Float, outward: Float = 0, dimmed: Bool = false) {
        self.position = position
        self.size = size
        self.outward = outward
        self.dimmed = dimmed
    }

    /// Any closer to your eyes than this and it would be in your face.
    public static let closest: Float = 0.45

    /// The same photo a step closer to your eyes, or a step farther off, in the same direction.
    public func nudged(closer: Bool, from eye: SIMD3<Float>) -> TilePose {
        let away = position - eye, distance = simd_length(away)
        guard distance > 0.001 else { return self }
        var pose = self
        // From far off, one step closer is all the way to somewhere you can see it.
        pose.position = eye + away / distance * (closer ? min(distance, max(min(distance, 3) * 0.75, Self.closest)) : distance * 1.35)
        // A speck brought close should be a photo again.
        if closer { pose.size = max(size, 0.2) }
        pose.dimmed = false
        return pose
    }
}

/// A label floating in the space: a date, a year, or an island's name.
public struct Mark: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let position: SIMD3<Float>
    /// 1 is the closest or most relevant mark; smaller marks are farther off.
    public let emphasis: Float

    public init(id: String, title: String, detail: String? = nil, position: SIMD3<Float>, emphasis: Float = 1) {
        self.id = id
        self.title = title
        self.detail = detail
        self.position = position
        self.emphasis = emphasis
    }
}

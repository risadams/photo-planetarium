import Foundation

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

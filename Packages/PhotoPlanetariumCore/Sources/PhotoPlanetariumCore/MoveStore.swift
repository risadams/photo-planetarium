import Foundation

/// Remembers where you put photos. This is the only thing Photo Planetarium ever saves about them,
/// and it lives in the app: the photo library is never written to.
public struct MoveStore: Sendable, Equatable {
    public typealias Moves = [String: TilePose]
    public private(set) var moves: [String: Moves] = [:]
    private var history: [Step] = []
    private struct Step: Sendable, Equatable { var key: String; var before: Moves }

    public init() {}

    public func moves(in arrangement: Arrangement) -> Moves { moves[arrangement.key] ?? [:] }
    public func isMoved(_ id: String, in arrangement: Arrangement) -> Bool { moves[arrangement.key]?[id] != nil }
    public func canUndo(in arrangement: Arrangement) -> Bool { history.contains { $0.key == arrangement.key } }

    public mutating func move(_ id: String, to pose: TilePose, in arrangement: Arrangement) {
        remember(arrangement)
        moves[arrangement.key, default: [:]][id] = pose
    }

    public mutating func putBack(_ id: String, in arrangement: Arrangement) {
        guard isMoved(id, in: arrangement) else { return }
        remember(arrangement)
        moves[arrangement.key]?[id] = nil
    }

    public mutating func putAllBack(in arrangement: Arrangement) {
        guard !moves(in: arrangement).isEmpty else { return }
        remember(arrangement)
        moves[arrangement.key] = nil
    }

    /// Undoes the last move or put-back in the arrangement you're looking at, never one you can't see.
    @discardableResult
    public mutating func undo(in arrangement: Arrangement) -> Bool {
        guard let last = history.lastIndex(where: { $0.key == arrangement.key }) else { return false }
        let step = history.remove(at: last)
        moves[step.key] = step.before.isEmpty ? nil : step.before
        return true
    }

    private mutating func remember(_ arrangement: Arrangement) {
        history.append(Step(key: arrangement.key, before: moves(in: arrangement)))
        if history.count > 50 { history.removeFirst() }
    }

    // MARK: Saving

    public init(contentsOf url: URL) throws {
        moves = try JSONDecoder().decode([String: Moves].self, from: Data(contentsOf: url))
    }

    public func write(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(moves).write(to: url, options: .atomic)
    }
}

import Foundation
import simd

/// Every photo's current pose, easing toward where it belongs. Runs every frame a photo is moving, for every photo,
/// so it's flat arrays and no allocation.
public struct TileField: Sendable {
    /// Two triangles per photo, wound to face the viewer.
    public static let verticesPerTile = 4
    public static let indicesPerTile = 6

    public private(set) var position: [SIMD3<Float>] = []
    public private(set) var size: [Float] = []
    public private(set) var outward: [Float] = []
    public private(set) var target: [TilePose] = []
    public private(set) var isSettled = true
    private var halfExtent: [SIMD2<Float>] = []

    public init() {}

    public var count: Int { target.count }

    /// Starts over with a new set of photos, already in place.
    public mutating func reset(to poses: [TilePose], aspects: [Float]) {
        precondition(poses.count == aspects.count)
        target = poses
        halfExtent = aspects.map { $0 >= 1 ? SIMD2(0.5, 0.5 / $0) : SIMD2(0.5 * $0, 0.5) }
        jump()
    }

    /// Sends every photo toward a new pose.
    public mutating func aim(at poses: [TilePose]) {
        precondition(poses.count == count)
        target = poses
        isSettled = false
    }

    /// Sends one photo somewhere, or puts it there right now if it's in someone's hand.
    public mutating func aim(_ index: Int, at pose: TilePose, now: Bool = false) {
        target[index] = pose
        if now { place(index, pose) } else { isSettled = false }
    }

    public mutating func jump() {
        position = target.map(\.position)
        size = target.map(\.size)
        outward = target.map(\.outward)
        isSettled = true
    }

    /// Moves every photo, and where it's headed, into another frame of reference. Nothing appears to move.
    public mutating func remap(_ change: (SIMD3<Float>) -> SIMD3<Float>) {
        for i in target.indices {
            position[i] = change(position[i])
            target[i].position = change(target[i].position)
        }
    }

    private mutating func place(_ i: Int, _ pose: TilePose) {
        position[i] = pose.position
        size[i] = pose.size
        outward[i] = pose.outward
    }

    /// Moves everything one frame closer. Returns whether anything moved.
    @discardableResult
    public mutating func step(_ seconds: Float, quickness: Float = 5.5) -> Bool {
        guard !isSettled else { return false }
        let share = 1 - exp(-quickness * min(max(seconds, 0), 0.1))
        var farthest: Float = 0
        for i in target.indices {
            let gap = target[i].position - position[i], grow = target[i].size - size[i], turn = target[i].outward - outward[i]
            position[i] += gap * share
            size[i] += grow * share
            outward[i] += turn * share
            farthest = max(farthest, simd_length_squared(gap), grow * grow, turn * turn * 0.01)
        }
        if farthest < 1e-7 { jump() }
        return true
    }

    /// How far in front of its small copy a photo's sharp one hangs, so the two never fight over which is on top. It's a share
    /// of the photo's size, and well under a shingle's: any more would lift small photos over the ones that belong on top.
    public func lift(_ i: Int) -> Float { size[i] * 0.003 }

    /// Which way photo `i` faces: its right, up and toward-the-viewer directions.
    public func facing(_ i: Int, eye: SIMD3<Float>) -> simd_float3x3 { Self.axes(at: position[i], outward: outward[i], eye: eye) }

    @inline(__always)
    static func axes(at p: SIMD3<Float>, outward: Float, eye: SIMD3<Float>) -> simd_float3x3 {
        let toEye = eye - p
        var forward = simd_normalize(simd_length_squared(toEye) > 1e-8 ? toEye : [0, 0, 1])
        if outward > 0.001 {
            let flat = SIMD3<Float>(p.x, 0, p.z)
            if simd_length_squared(flat) > 1e-8 {
                var out = simd_normalize(flat)
                // Seen from behind, a photo turns around rather than showing you its mirror image.
                if simd_dot(out, toEye) < 0 { out = -out }
                let blend = forward * (1 - outward) + out * outward
                if simd_length_squared(blend) > 1e-8 { forward = simd_normalize(blend) }
            }
        }
        var right = simd_cross(SIMD3<Float>(0, 1, 0), forward)
        right = simd_length_squared(right) > 1e-8 ? simd_normalize(right) : [1, 0, 0]
        return simd_float3x3(right, simd_cross(forward, right), forward)
    }

    /// Writes four corners per photo (packed x, y, z floats): bottom left, bottom right, top right, top left.
    public func writeCorners(into raw: UnsafeMutableRawBufferPointer, eye: SIMD3<Float>) {
        let out = raw.bindMemory(to: Float.self)
        precondition(out.count >= count * Self.verticesPerTile * 3)
        for i in 0..<count {
            let axes = Self.axes(at: position[i], outward: outward[i], eye: eye), half = halfExtent[i] * size[i]
            let p = position[i], r = axes.columns.0 * half.x, u = axes.columns.1 * half.y
            let corners = (p - r - u, p + r - u, p + r + u, p - r + u)
            let at = i * 12
            out[at] = corners.0.x; out[at + 1] = corners.0.y; out[at + 2] = corners.0.z
            out[at + 3] = corners.1.x; out[at + 4] = corners.1.y; out[at + 5] = corners.1.z
            out[at + 6] = corners.2.x; out[at + 7] = corners.2.y; out[at + 8] = corners.2.z
            out[at + 9] = corners.3.x; out[at + 10] = corners.3.y; out[at + 11] = corners.3.z
        }
    }

    /// The photos that look biggest from here, biggest first. These get real pictures, hover and a target to pinch.
    public func nearest(_ limit: Int, eye: SIMD3<Float>, always: Set<Int> = []) -> [Int] {
        guard limit > 0, count > 0 else { return [] }
        var ranked: [(look: Float, index: Int)] = []
        ranked.reserveCapacity(count)
        for i in 0..<count {
            let pose = target[i], distance = simd_length_squared(pose.position - eye)
            var look = pose.size * pose.size / max(distance, 0.0001)
            if pose.dimmed { look *= 0.05 }
            if always.contains(i) { look = .infinity }
            ranked.append((look, i))
        }
        if ranked.count > limit {
            // Find the cutoff without sorting tens of thousands of photos to keep a couple of hundred.
            var sizes = ranked.map(\.look)
            let cutoff = Self.largest(limit, in: &sizes)
            ranked = ranked.filter { $0.look >= cutoff }
        }
        ranked.sort { $0.look == $1.look ? $0.index < $1.index : $0.look > $1.look }
        return ranked.prefix(limit).map(\.index)
    }

    /// Quickselect: the `k`th largest value.
    private static func largest(_ k: Int, in values: inout [Float]) -> Float {
        var low = 0, high = values.count - 1
        while low < high {
            let pivot = values[(low + high) / 2]
            var i = low, j = high
            while i <= j {
                while values[i] > pivot { i += 1 }
                while values[j] < pivot { j -= 1 }
                if i <= j { values.swapAt(i, j); i += 1; j -= 1 }
            }
            if k - 1 <= j { high = j } else if k - 1 >= i { low = i } else { break }
        }
        return values[k - 1]
    }

    /// The photo under a line of sight, for the ones too far off to have a target of their own.
    /// Gives a small photo some slack, since nobody can look at half a degree on purpose.
    public func pick(from eye: SIMD3<Float>, toward direction: SIMD3<Float>, slack: Float = 0.02, skipping: Set<Int> = []) -> Int? {
        guard simd_length_squared(direction) > 1e-8 else { return nil }
        let ray = simd_normalize(direction)
        var best: Int?, bestScore = Float.infinity
        for i in 0..<count where !skipping.contains(i) {
            let to = position[i] - eye, distance = simd_length(to)
            guard distance > 0.05 else { continue }
            let along = simd_dot(to, ray) / distance
            guard along > 0.9 else { continue }
            let off = acos(min(along, 1)), reach = max(simd_length(halfExtent[i]) * size[i] / distance * 0.8, slack)
            guard off < reach else { continue }
            // Nearer photos cover farther ones; within slack, closest to the line wins.
            let direct = off < simd_length(halfExtent[i]) * size[i] / distance * 0.8
            let score = (direct ? 0 : 1_000) + (direct ? distance : off * 100) + (target[i].dimmed ? 500 : 0)
            if score < bestScore { best = i; bestScore = score }
        }
        return best
    }
}

/// The far photos are drawn as one mesh, cut into a run per texture page, and again for the photos that are dimmed.
public struct CloudRun: Hashable, Sendable {
    public let page: Int
    public let dimmed: Bool
    /// In indices, not bytes.
    public let start: Int
    public let count: Int
}

extension TileField {
    /// Writes the triangles for every photo that isn't `hidden`, grouped so each page is drawn at most twice.
    public func writeIndices(into raw: UnsafeMutableRawBufferPointer, perPage: Int, hidden: [Bool]) -> [CloudRun] {
        let out = raw.bindMemory(to: UInt32.self)
        precondition(hidden.count == count && out.count >= count * Self.indicesPerTile && perPage > 0)
        var runs: [CloudRun] = [], at = 0
        for page in 0..<((count + perPage - 1) / perPage) {
            let tiles = page * perPage..<min((page + 1) * perPage, count)
            for dimmed in [false, true] {
                let start = at
                for i in tiles where !hidden[i] && target[i].dimmed == dimmed {
                    let v = UInt32(i * Self.verticesPerTile)
                    out[at] = v; out[at + 1] = v + 1; out[at + 2] = v + 2
                    out[at + 3] = v; out[at + 4] = v + 2; out[at + 5] = v + 3
                    at += 6
                }
                if at > start { runs.append(CloudRun(page: page, dimmed: dimmed, start: start, count: at - start)) }
            }
        }
        return runs
    }
}

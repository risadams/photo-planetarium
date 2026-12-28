/// Lets a few through at a time, so a couple of hundred sharp copies don't all decode at once.
actor Turnstile {
    private var free: Int
    private var line: [CheckedContinuation<Void, Never>] = []
    init(_ width: Int) { free = width }

    func pass<T: Sendable>(_ work: @Sendable () async -> T) async -> T {
        if free > 0 { free -= 1 } else { await withCheckedContinuation { line.append($0) } }
        let result = await work()
        if line.isEmpty { free += 1 } else { line.removeFirst().resume() }
        return result
    }
}

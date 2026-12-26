import Testing

/// Waits until it's so. By turns, not by the clock: every other test shares the main thread, and on a slow Mac it has
/// been away for longer than the limits tests used to have. A minute's turns in vain is a failure, where it waited, and
/// the end of the test.
@MainActor func wait(for done: () -> Bool, at place: SourceLocation = #_sourceLocation) async throws {
    for _ in 0..<3000 {
        if done() { return }
        try await Task.sleep(for: .milliseconds(20))
    }
    Issue.record("what this waits for never came", sourceLocation: place)
    throw NeverCame()
}

private struct NeverCame: Error {}

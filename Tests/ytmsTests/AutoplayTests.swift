import Foundation
import Testing
@testable import ytms

/// Autoplay against a stand-in radio; nothing plays (every stream fails to resolve).
@MainActor
@Suite(.serialized)
struct AutoplayTests {
    @Test func topsUpNearTheEndAndStepsAsideForTheListener() async throws {
        let player = Player(resolve: { _ in throw CancellationError() },
                            radio: { _ in ["y", "a", "b"].map(Self.item) })
        player.volume = 0
        player.play(["x", "y"].map(Self.item))
        player.autoplay = true   // down to its last two songs: Autoplay fetches more
        try await waitUntil(5) { player.queue.count == 4 }
        #expect(player.queue.map(\.videoID) == ["x", "y", "a", "b"], "a song already queued isn't added twice")
        #expect(player.queue[2...].allSatisfy(\.isAutoplay) && !player.queue[1].isAutoplay)

        player.addToQueue([Self.item("z")])
        #expect(player.queue.map(\.videoID) == ["x", "y", "z", "a", "b"], "what the listener queues goes first")

        player.autoplay = false
        #expect(player.queue.map(\.videoID) == ["x", "y", "z"], "turning it off takes its songs away")
        player.autoplay = true
    }

    @Test func aNewQueueDropsAFetchForTheOldOne() async throws {
        let player = Player(resolve: { _ in throw CancellationError() }, radio: { seed in
            try await Task.sleep(for: .milliseconds(300))
            return [Self.item(seed + "-like")]
        })
        player.play(["x"].map(Self.item))
        player.autoplay = true
        player.play(["p", "q", "r", "s"].map(Self.item))   // not near its end: nothing to fetch
        try await Task.sleep(for: .milliseconds(600))
        #expect(player.queue.map(\.videoID) == ["p", "q", "r", "s"])
    }

    nonisolated private static func item(_ id: String) -> QueueItem {
        QueueItem(videoID: id, title: id, artist: "")
    }

    private func waitUntil(_ seconds: Double, _ condition: () -> Bool) async throws {
        let deadline = Date.now.addingTimeInterval(seconds)
        while !condition() {
            guard Date.now < deadline else { throw CancellationError() }
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}

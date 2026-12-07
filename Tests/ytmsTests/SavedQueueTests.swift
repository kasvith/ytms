import Foundation
import Testing
@testable import ytms

/// What was playing at quit comes back at launch, paused where it was.
@MainActor
struct SavedQueueTests {
    @Test func opensOnTheLastSongPausedWhereItWas() throws {
        let url = URL.temporaryDirectory.appending(path: "ytms-\(UUID())/queue.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var items = ["a", "b", "c"].map { QueueItem(videoID: $0, title: $0, artist: "", duration: 200) }
        items[2].isAutoplay = true
        SavedQueue.write(SavedQueue(items: items, index: 1, position: 42, source: "Liked Songs"), to: url)

        let player = Player(resolve: { _ in throw CancellationError() })
        player.restore(try #require(SavedQueue.read(from: url)))
        #expect(player.queue.map(\.videoID) == ["a", "b", "c"] && player.queue[2].isAutoplay)
        #expect(player.current?.videoID == "b" && player.position == 42 && player.duration == 200)
        #expect(player.source == "Liked Songs" && !player.isPlaying, "it waits for Play")

        SavedQueue.write(nil, to: url)
        #expect(SavedQueue.read(from: url) == nil, "nothing playing at quit: nothing to open on")
    }
}

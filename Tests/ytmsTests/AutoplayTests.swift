import Foundation
import os
import Testing
@testable import ytms

/// Autoplay against a stand-in radio; nothing plays (every stream fails to resolve).
@MainActor
@Suite(.serialized)
struct AutoplayTests {
    @Test func topsUpNearTheEndAndStepsAsideForTheListener() async throws {
        let player = Player(resolve: { _ in throw CancellationError() },
                            radio: { _ in Self.songs("y", "a", "b") })
        player.volume = 0
        player.play(["x", "y"].map(Self.item))
        player.autoplay = true   // down to its last two songs: Autoplay fetches more
        try await wait { player.queue.count == 4 }
        #expect(player.queue.map(\.videoID) == ["x", "y", "a", "b"], "a song already queued isn't added twice")
        #expect(player.queue[2...].allSatisfy(\.isAutoplay) && !player.queue[1].isAutoplay)

        player.addToQueue([Self.item("z")])
        #expect(player.queue.map(\.videoID) == ["x", "y", "z", "a", "b"], "what the listener queues goes first")

        player.autoplay = false
        #expect(player.queue.map(\.videoID) == ["x", "y", "z"], "turning it off takes its songs away")
        player.autoplay = true
    }

    /// A video's radio can start with three songs; YouTube Music's goes on with its next pages, and so does this.
    @Test func aThinRadioGoesOnToItsNextPagesAndKeepsItsPlace() async throws {
        let player = Player(resolve: { _ in throw CancellationError() }, radio: { from in
            switch from {
            case .song: Player.RadioSongs(items: [Self.item("a")], more: "p2")
            case .more("p2"): Player.RadioSongs(items: "bcdefghijk".map { Self.item(String($0)) }, more: "p3")
            case .more: Self.songs("m")
            }
        })
        player.volume = 0
        player.play([Self.item("x")])
        player.autoplay = true
        try await wait { player.queue.count == 12 }
        #expect(player.queue.map(\.videoID).joined() == "xabcdefghijk", "a thin first page brings the next")
        player.start(11)
        player.topUp()
        try await wait { player.queue.count == 13 }
        #expect(player.queue.last?.videoID == "m", "the radio goes on from its next page, not a new one")
    }

    @Test func aNewQueueDropsAFetchForTheOldOne() async throws {
        let player = Player(resolve: { _ in throw CancellationError() }, radio: { _ in
            try await Task.sleep(for: .milliseconds(300))
            return Self.songs("like")
        })
        player.play(["x"].map(Self.item))
        player.autoplay = true
        player.play(["p", "q", "r", "s"].map(Self.item))   // not near its end: nothing to fetch
        try await Task.sleep(for: .milliseconds(600))
        #expect(player.queue.map(\.videoID) == ["p", "q", "r", "s"])
    }

    /// Songs on their way as Repeat All was turned on were added all the same. A Next that waited for them goes back to
    /// the first song, also if they never come.
    @Test(arguments: [false, true]) func repeatAllTurnsAwaySongsOnTheirWay(fails: Bool) async throws {
        let (loading, answer) = AsyncStream<Void>.makeStream()
        let asked = OSAllocatedUnfairLock(initialState: 0)
        let player = Player(resolve: { _ in throw CancellationError() }, radio: { _ in
            for await _ in loading {}
            if asked.withLock({ $0 += 1; return $0 }) == 1, fails { throw URLError(.timedOut) }
            return Self.songs("a")
        })
        keepingDefaults { player.autoplay = true }
        player.play(["x", "y"].map(Self.item), startingAt: 1)
        player.next()   // waits for Autoplay's songs
        player.repeats = .all
        answer.finish()
        try await wait { player.index != 1 }
        #expect(player.queue.map(\.videoID) == ["x", "y"], "the queue that repeats is the listener's")
        #expect(player.index == 0)

        player.repeats = .off   // two songs from the end
        try await wait { player.queue.count == 3 }
        #expect(player.queue.last?.videoID == "a", "Autoplay asks again")
    }

    @Test func aRadioForThePlayingSongFollowsItWithoutStartingOver() async throws {
        let player = Player(resolve: { _ in throw CancellationError() },
                            radio: { _ in Self.songs("x", "a", "b") })
        player.play(["x", "y"].map(Self.item))
        let playing = try #require(player.current)
        await player.playRadio(from: playing)
        #expect(player.queue.map(\.videoID) == ["x", "a", "b"])
        #expect(player.current?.id == playing.id && player.index == 0, "the same song, not a fresh start")
        #expect(player.source == "x Radio")

        await player.playRadio(from: Self.item("y"))   // another song's radio starts it
        #expect(player.current?.videoID == "x" && player.current?.id != playing.id)
    }

    @Test func anArtistsRadioFollowsThePlayingSong() {
        let player = Player(resolve: { _ in throw CancellationError() })
        player.playAfterCurrent(["a", "b"].map(Self.item), from: "Q Radio")
        #expect(player.current?.videoID == "a", "with no song, it starts")
        player.play(["x", "y"].map(Self.item))
        let playing = player.current
        player.playAfterCurrent(["a", "x", "b"].map(Self.item), from: "Q Radio")
        #expect(player.queue.map(\.videoID) == ["x", "a", "b"] && player.current?.id == playing?.id,
                "the song goes on, the mix after it in place of the rest")
        #expect(player.source == "Q Radio")
    }

    /// A radio's page that ends: no more after it.
    nonisolated private static func songs(_ ids: String...) -> Player.RadioSongs {
        Player.RadioSongs(items: ids.map(item), more: nil)
    }

    nonisolated private static func item(_ id: String) -> QueueItem {
        QueueItem(videoID: id, title: id, artist: "")
    }
}

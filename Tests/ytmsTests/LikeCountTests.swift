import Foundation
import Testing
@testable import YTMKit
@testable import ytms

/// The like-count cache (Application Support/ytms/like-counts.json) and the order "Most liked" shows:
/// counts highest first, each looked up once, a track without a count below every counted one.
struct LikeCountTests {
    private func track(_ id: String, entry: Bool = true) -> Track {
        var track = Track(videoID: id, title: "Song \(id)", artists: [], album: nil, duration: nil,
                          thumbnails: [], isExplicit: false)
        track.setVideoID = entry ? "e\(id)" : nil
        return track
    }

    /// The account's own playlist holding `tracks`.
    @MainActor
    private func own(_ tracks: [Track]) -> (PlaylistSongs, Account) {
        var page = CollectionPage(title: "Night Drive", subtitle: "", artists: [], summary: nil, thumbnails: [],
                                  isAlbum: false, tracks: tracks, continuation: nil)
        page.isEditable = true
        let songs = PlaylistSongs()
        let account = Account()
        songs.show(tracks, of: page, browseID: "VLPLnight", account: account, complete: true)
        return (songs, account)
    }

    // MARK: The cache itself

    @Test func entriesInsideTheTtlAreCounted() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ytms-likes-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "like-counts.json")
        var cache = LikeCountCache()
        cache.entries["fresh"] = .init(count: 12, fetchedAt: .now.addingTimeInterval(-3600))
        cache.entries["old"] = .init(count: 99, fetchedAt: .now.addingTimeInterval(-(LikeCountCache.ttl + 60)))
        try cache.write(to: url)

        let read = LikeCountCache.read(from: url)
        #expect(read == cache, "the file round-trips")
        #expect(read.counts == ["fresh": 12], "a day old is out, an hour old is in")
    }

    @Test func unreadableCacheIsEmpty() {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ytms-likes-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "like-counts.json")
        try? Data("not json".utf8).write(to: url)
        #expect(LikeCountCache.read(from: url).entries.isEmpty, "a newer ytms's file, or garbage: dropped")
        #expect(LikeCountCache.read(from: folder.appending(path: "missing.json")).entries.isEmpty)
    }

    // MARK: The order

    @MainActor
    @Test func mostLikedGoesHighestFirstAndKeepsThePageOrderWithoutCounts() {
        let (songs, account) = own([track("a"), track("b"), track("c"), track("d")])
        songs.likeCache.entries["b"] = .init(count: 5, fetchedAt: .now)
        songs.likeCache.entries["c"] = .init(count: 50, fetchedAt: .now)
        songs.sortChoice = .mostLiked
        #expect(songs.displayedTracks.map(\.videoID) == ["c", "b", "a", "d"],
                "counts first, highest first; a and d have none, in the page's order")
        withExtendedLifetime(account) {}
    }

    @MainActor
    @Test func thePageOrderComesBackOnAnyServerSort() {
        let (songs, account) = own([track("a"), track("b")])
        songs.likeCache.entries["b"] = .init(count: 5, fetchedAt: .now)
        songs.sortChoice = .mostLiked
        songs.sortChoice = .server(nil)
        #expect(songs.displayedTracks.map(\.videoID) == ["a", "b"], "the page's own order, not the like order")
        withExtendedLifetime(account) {}
    }

    @MainActor
    @Test func theOrderFollowsTheTracks() {
        let (songs, account) = own([track("a"), track("b")])
        songs.likeCache.entries["b"] = .init(count: 5, fetchedAt: .now)
        songs.sortChoice = .mostLiked
        #expect(songs.displayedTracks.map(\.videoID) == ["b", "a"])
        songs.show([track("c"), track("a"), track("b")],
                   of: CollectionPage(title: "t", subtitle: "", artists: [], summary: nil, thumbnails: [],
                                      isAlbum: false, tracks: [], continuation: nil),
                   browseID: "VLPLnight", account: account, complete: true)
        #expect(songs.displayedTracks.map(\.videoID) == ["b", "c", "a"], "rebuilt on the new tracks")
        withExtendedLifetime(account) {}
    }

    // MARK: The lookup

    // MARK: The lookup's answer

    /// A track whose count YouTube won't give (hidden, or the field never sent) isn't cached, and the order
    /// still shows it (below the counted ones). The live lookup itself needs a network, so the failed-request
    /// retry path is covered by the parser test below and the live run.
    @MainActor
    @Test func aTrackWithoutACountStaysInTheOrder() {
        let (songs, account) = own([track("a"), track("b")])
        songs.likeCache.entries["b"] = .init(count: 5, fetchedAt: .now)
        songs.sortChoice = .mostLiked
        #expect(songs.displayedTracks.map(\.videoID) == ["b", "a"],
                "the counted one first; the one without a count stays, below it")
        withExtendedLifetime(account) {}
    }

    // MARK: The lookup's answer

    @Test func theLookupTellsACountFromAnUnavailableOne() {
        let count: JSON = ["videoDetails": ["videoId": "v1"],
                           "microformat": ["playerMicroformatRenderer": ["likeCount": "42"]]]
        #expect(YTMClient.likeLookup(in: count, "v1") == .count(42))
        // A video that isn't there, or one that doesn't share its count: never worth asking again.
        let hidden: JSON = ["videoDetails": ["videoId": "v2"]]
        #expect(YTMClient.likeLookup(in: hidden, "v2") == .unavailable)
        let other: JSON = ["videoDetails": ["videoId": "v3"],
                           "microformat": ["playerMicroformatRenderer": ["likeCount": "7"]]]
        #expect(YTMClient.likeLookup(in: other, "different") == .unavailable)
        let negative: JSON = ["videoDetails": ["videoId": "v4"],
                              "microformat": ["playerMicroformatRenderer": ["likeCount": "-1"]]]
        #expect(YTMClient.likeLookup(in: negative, "v4") == .unavailable)
    }
}

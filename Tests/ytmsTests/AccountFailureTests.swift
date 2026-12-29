import os
import Security
import Testing
@testable import YTMKit
@testable import ytms

/// What fails takes back only itself, and never the account.
@MainActor
struct AccountFailureTests {
    /// A Keychain that wouldn't answer read as a session that had ended, and the account was signed out.
    @Test func aKeychainThatWontAnswerIsntAnEmptyOne() throws {
        #expect(try Keychain.isThere(errSecSuccess))
        #expect(try !Keychain.isThere(errSecItemNotFound))
        for status in [errSecAuthFailed, errSecUserCanceled, errSecInteractionNotAllowed] {
            #expect(throws: Keychain.Refused.self) { try Keychain.isThere(status) }
        }
    }

    /// A like YouTube refused took back every other made since.
    @Test func aRefusedLikeLeavesTheOthers() async {
        let account = Account()
        await account.rate("a", .like) { _, _ in
            await account.rate("b", .like) { _, _ in }
            throw YTMError.http(status: 500, message: "")
        }
        #expect(account.likedIDs == ["b"])
        #expect(account.problem != nil)
    }

    /// Undo pressed before YouTube has answered the dislike: it could get there first, and the song stayed disliked.
    /// Refused, both of them, the song is as it was before either.
    @Test(arguments: [false, true]) func undoWaitsItsTurn(refused: Bool) async {
        let account = Account(), sent = OSAllocatedUnfairLock(initialState: [Rating]())
        let (loading, answer) = AsyncStream<Void>.makeStream()
        let send: @Sendable (String, Rating) async throws -> Void = { _, rating in
            if rating == .dislike { for await _ in loading {} }
            sent.withLock { $0.append(rating) }
            if refused { throw YTMError.http(status: 500, message: "") }
        }
        await account.rate("a", .like) { _, _ in }
        async let disliked = account.rate("a", .dislike, send: send)
        while !account.dislikedIDs.contains("a") { await Task.yield() }
        async let undone = account.rate("a", .like, send: send)
        while !account.likedIDs.contains("a") { await Task.yield() }
        #expect(account.dislikedIDs.isEmpty, "it shows at once")
        answer.finish()
        #expect(await [disliked, undone] == [!refused, true])
        #expect(sent.withLock(\.self) == [.dislike, .like])
        #expect(account.likedIDs == ["a"] && account.dislikedIDs.isEmpty)
    }
}

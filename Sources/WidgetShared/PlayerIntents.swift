import AppIntents

/// What a widget button asks of the player.
public enum PlayerCommand: Sendable {
    case togglePlay, next, previous, toggleLike
    /// The Up Next song with this queue id.
    case play(id: String)
}

/// The widgets' buttons. Each is an `AudioPlaybackIntent`, so the system runs it in ytms's process
/// (launching ytms if need be), never in the widget extension's: ytms sets `handler` at launch.
/// The widget reloads the moment `perform()` returns, so the handler returns only once the widgets'
/// snapshot says what the button did.
@MainActor
public enum PlayerIntents {
    public static var handler: (@MainActor (PlayerCommand) async -> Void)?
}

public struct TogglePlayIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play or Pause"
    public init() {}

    @MainActor public func perform() async throws -> some IntentResult {
        await PlayerIntents.handler?(.togglePlay)
        return .result()
    }
}

public struct NextTrackIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Next Song"
    public init() {}

    @MainActor public func perform() async throws -> some IntentResult {
        await PlayerIntents.handler?(.next)
        return .result()
    }
}

public struct PreviousTrackIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Previous Song"
    public init() {}

    @MainActor public func perform() async throws -> some IntentResult {
        await PlayerIntents.handler?(.previous)
        return .result()
    }
}

public struct ToggleLikeIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Like or Unlike the Song"
    public init() {}

    @MainActor public func perform() async throws -> some IntentResult {
        await PlayerIntents.handler?(.toggleLike)
        return .result()
    }
}

/// A song in the widget's Up Next. Its id means nothing outside this run of ytms, so Shortcuts doesn't offer it.
public struct PlayQueuedIntent: AudioPlaybackIntent {
    public static let title: LocalizedStringResource = "Play Song from Up Next"
    public static let isDiscoverable = false
    @Parameter(title: "Song") public var id: String

    public init() {}
    public init(id: String) { self.id = id }

    @MainActor public func perform() async throws -> some IntentResult {
        await PlayerIntents.handler?(.play(id: id))
        return .result()
    }
}

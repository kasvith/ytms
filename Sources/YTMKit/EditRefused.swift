import Foundation

/// YouTube Music answered a change to the library with a status other than success
/// (`STATUS_FAILED`, …) and made none.
public struct EditRefused: Error, LocalizedError, Sendable, Hashable {
    public let status: String

    public var errorDescription: String? { "YouTube Music didn't make the change (\(status))." }
}

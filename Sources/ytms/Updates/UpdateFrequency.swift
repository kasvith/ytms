import Foundation

/// Settings › General › Check for updates. Daily unless changed; Never turns the checker off.
enum UpdateFrequency: String, CaseIterable, Identifiable {
    case hourly, daily, weekly, never

    static let key = "updateCheckFrequency"

    var id: Self { self }

    var title: String {
        switch self {
        case .hourly: "Hourly"
        case .daily: "Daily"
        case .weekly: "Weekly"
        case .never: "Never"
        }
    }

    /// Whether a check is owed, given the last one that reached GitHub.
    func isDue(lastChecked: Date?, now: Date = .now) -> Bool {
        let interval: TimeInterval = switch self {
        case .hourly: 60 * 60
        case .daily: 24 * 60 * 60
        case .weekly: 7 * 24 * 60 * 60
        case .never: .infinity
        }
        guard let lastChecked else { return self != .never }
        return now.timeIntervalSince(lastChecked) >= interval
    }
}

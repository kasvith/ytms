import Foundation

/// A part of a long upload, as its uploader named it: a DJ set's track, a podcast's topic.
public struct Chapter: Hashable, Sendable {
    public let title: String
    /// Where it starts, in seconds. It goes on to the next one's start.
    public let start: Double

    public init(title: String, start: Double) {
        self.title = title
        self.start = start
    }

    /// The chapters listed in an upload's description: lines with a time and a name, the time first ("00:02:40 Name",
    /// "[00:02:50] 2. Name", "3. 4:10 - Name") or last ("Name (4:10)"). By YouTube's own rule for what counts: the
    /// first at 0:00, at least three, none before the one above it.
    public static func list(in description: String) -> [Chapter] {
        let timeFirst = #/
            ^[^\p{L}\p{N}]* (?:\d{1,3}[.)]\s+[^\p{L}\p{N}]*)?      # a bullet, a bracket, a number
            (?:(\d{1,2}):)?(\d{1,3}):([0-5]\d)(?![\d:])
            (?:\s*[-–—]\s*[\d:]*:\d\d(?![\d:]))?                  # when it ends
            (.*)$
            /#
        let timeLast = /^(.*[^\p{N}:])(?:(\d{1,2}):)?(\d{1,3}):([0-5]\d)[\s\])]*$/
        func seconds(_ hours: Substring?, _ minutes: Substring, _ rest: Substring) -> Double {
            (Double(hours ?? "") ?? 0) * 3600 + (Double(minutes) ?? 0) * 60 + (Double(rest) ?? 0)
        }
        var chapters: [Chapter] = []
        for line in description.split(whereSeparator: \.isNewline) {
            let start: Double, name: Substring
            if let match = line.wholeMatch(of: timeFirst) {
                (start, name) = (seconds(match.1, match.2, match.3), match.4)
            } else if let match = line.wholeMatch(of: timeLast) {
                (start, name) = (seconds(match.2, match.3, match.4), match.1)
            } else {
                continue
            }
            let title = String(name).replacing(/^[\s\-–—:|\])]+|[\s\-–—:|\[(]+$/, with: "")
            guard !title.isEmpty else { continue }
            guard let last = chapters.last else {
                if start == 0 { chapters.append(Chapter(title: title, start: 0)) }
                continue
            }
            if start == last.start { continue }       // two tracks at once: YouTube has the first
            guard start > last.start else { break }   // another list, or times of something else
            chapters.append(Chapter(title: title, start: start))
        }
        return chapters.count >= 3 ? chapters : []
    }
}

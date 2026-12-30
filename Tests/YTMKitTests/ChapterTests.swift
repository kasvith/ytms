import Testing
@testable import YTMKit

@Suite struct ChapterTests {
    @Test(arguments: [
        "00:00:00 Intro\n00:02:40 Second\n01:10:05 Third",
        "Tracklist:\n[00:00:00] Intro\n[00:02:40] Second\n[01:10:05] Third\n\nFollow us: https://example.com",
        "0:00 - Intro\r\n2:40 - Second\r\n70:05 - Third",
        "1. 0:00 Intro\n2. 2:40 Second\n3. 1:10:05 Third",
        "• 0:00 – 2:40 Intro\n• 2:40 – 1:10:05 Second\n• 1:10:05 – 1:20:00 Third",
        "Intro 0:00\nSecond (2:40)\nThird - 1:10:05",
        "(0:00) Intro\n\nnotes between them\n(2:40) Second\n(1:10:05) Third",
    ]) func readsTheTimes(description: String) {
        #expect(Chapter.list(in: description) == [.init(title: "Intro", start: 0), .init(title: "Second", start: 160),
                                                  .init(title: "Third", start: 4205)])
    }

    /// What's written after the time stays as it is.
    @Test func keepsTheNames() {
        let list = Chapter.list(in: "0:00 1. A & B ‘One’ (C Edit)\n3:00 #1: Joy; Exercise\n6:00 日本語の曲\n9:00 24:7")
        #expect(list.map(\.title) == ["1. A & B ‘One’ (C Edit)", "#1: Joy; Exercise", "日本語の曲", "24:7"])
    }

    @Test(arguments: [
        "", "A song.\n\n℗ 2026 A Label",
        "0:00 Intro\n2:40 Second",                             // two aren't enough
        "Doors 19:00\nShow 20:00\nEnd 23:00",                  // none at 0:00
        "2:40 First\n5:00 Second\n7:00 Third",
        "0:00 Intro\n5:00 Second\n2:40 Before it",             // out of order
        "0:00\n2:40\n5:00",                                    // no names
        "Score 0:00 at half time, 1:00 later and 2:00 at the end.",
        "0:00 a\n0:00 b\n0:00 c",
        "Released 2026:12:30\n1:2:3:4\n00:00:00:00 x\n1:00:00:00 y\n2:00:00:00 z",
    ]) func turnsDownWhatOnlyLooksLikeThem(description: String) {
        #expect(Chapter.list(in: description).isEmpty)
    }

    /// Two tracks mixed into one another, given the same time. The list goes on; the first names it, as on YouTube.
    @Test func goesOnAfterTwoAtOneTime() {
        let list = Chapter.list(in: "[00:00] 1. a\n[04:30] 2. b\n[12:25] 3. c\n[12:25] 4. d\n[17:32] 5. e")
        #expect(list.map(\.title) == ["1. a", "2. b", "3. c", "5. e"])
    }

    /// A second list, or a time in the small print, doesn't join the first.
    @Test func stopsWhereTheTimesGoBack() {
        let list = Chapter.list(in: "0:00 a\n5:00 b\n9:00 c\n\nBonus\n0:00 d\n10:00 e\n20:00 f")
        #expect(list.map(\.title) == ["a", "b", "c"])
    }
}

import Testing
@testable import ytms

/// Rows and cards that pass under the pointer as a page scrolls: each was drawn again, its menu built.
@MainActor
struct HoverAtRestTests {
    private final class Page { var scrolls = true }

    @Test func onlyWhereThePageRests() async throws {
        let page = Page()
        var passedBy: [Bool] = [], stayedOver: [Bool] = []
        let first = HoverAtRest { page.scrolls }, second = HoverAtRest { page.scrolls }
        first.pointer(isOver: true) { passedBy.append($0) }
        first.pointer(isOver: false) { passedBy.append($0) }
        second.pointer(isOver: true) { stayedOver.append($0) }
        #expect(stayedOver.isEmpty, "not while it scrolls")
        page.scrolls = false
        try await wait { !stayedOver.isEmpty }
        #expect(passedBy.isEmpty && stayedOver == [true])
        second.pointer(isOver: false) { stayedOver.append($0) }
        first.pointer(isOver: true) { passedBy.append($0) }
        #expect(stayedOver == [true, false] && passedBy == [true], "at once, at rest")
    }
}

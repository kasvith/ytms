import SwiftUI
import YTMKit

/// Home: mood chips, then shelves; more shelves load as you reach the end.
struct HomeView: View {
    @State private var chips: [MoodChip] = []
    @State private var chip: MoodChip?
    @State private var shelves: [Shelf] = []
    @State private var continuation: String?
    @State private var error: String?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if !chips.isEmpty { chipRow }
                ForEach(shelves) { shelf in
                    ShelfView(shelf: shelf)
                        .task { if shelf.id == shelves.last?.id { await loadMore() } }
                }
            }
            .padding(24)
        }
        .overlay {
            if let error {
                ContentUnavailableView("Couldn't load Home", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if shelves.isEmpty {
                ProgressView()
            }
        }
        .navigationTitle(chip?.title ?? "Home")
        .task(id: chip) { await load() }
    }

    private var chipRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(chips, id: \.params) { item in
                    Toggle(item.title, isOn: $chip[selects: item])
                        .toggleStyle(.button)
                        .buttonBorderShape(.capsule)
                }
            }
        }
        .scrollIndicators(.never)
    }

    private func load() async {
        error = nil
        shelves = []
        do {
            let page = try await ytm.home(chip: chip)
            if chip == nil { chips = page.chips }
            shelves = page.shelves
            continuation = page.continuation
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let token = continuation else { return }
        continuation = nil
        do {
            let page = try await ytm.home(continuation: token)
            shelves += page.shelves
            continuation = page.continuation
        } catch {
            continuation = token   // tried again when the last shelf next appears
        }
    }
}

extension Optional where Wrapped: Hashable {
    /// Whether this holds `value`; setting true selects it, false clears it. For one-of-many toggles.
    subscript(selects value: Wrapped) -> Bool {
        get { self == value }
        set { self = newValue ? value : nil }
    }
}

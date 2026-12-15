import SwiftUI
import YTMKit

/// Unified contextual search: scope (where) and category (what) are independent.
/// Local results (Library, Downloads, Liked) render immediately; catalogue results stream in asynchronously.
struct SearchView: View {
    let query: String
    @Binding var context: SearchContext
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @State private var startedLiked: Bool
    @State private var top: ShelfItem?
    @State private var pages = SearchPages()
    @State private var moreFailed = false
    @State private var historyError: String?
    @State private var loadingOnline = false
    @State private var onlineError: String?
    @State private var columns = 6
    @State private var hits: [MusicHit] = []
    /// What `hits` are for.
    @State private var searched: MusicQuery.Input?

    init(query: String, context: Binding<SearchContext>) {
        self.query = query
        _context = context
        _startedLiked = State(initialValue: context.wrappedValue.scope == .liked)
    }

    private var availableScopes: [SearchScope] {
        var scopes: [SearchScope] = [.everywhere, .library, .downloads]
        if account.isSignedIn || context.scope == .history { scopes.append(.history) }
        if startedLiked || context.scope == .liked { scopes.append(.liked) }
        return scopes
    }

    private var activeQuery: MusicQuery {
        MusicQuery(query, context: context)
    }

    private var input: MusicQuery.Input {
        MusicQuery.Input(query: activeQuery, library: account.library.searchable, downloads: downloads.index,
                         liked: account.liked ?? [], history: account.library.history ?? [])
    }

    var body: some View {
        SteadyScrollView {
            VStack(alignment: .leading, spacing: 20) {
                controls
                if context.scope == .everywhere {
                    everywhereContent
                } else if !hits.isEmpty {
                    hitSections(hits)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .id(context)
        .shelfColumns($columns)
        .pageStatus { statusOverlay }
        .navigationTitle(query)
        .onChange(of: context.scope) { _, next in
            if next == .history && context.filter != .songs && context.filter != .videos { context.filter = nil }
            if next == .liked { startedLiked = true }
        }
        .task(id: context) { await loadOnline() }
        .task(id: context.scope) {
            guard account.isSignedIn, context.scope == .history || context.scope == .everywhere else { return }
            historyError = nil
            do {
                try await account.library.loadHistory()
            } catch {
                if !Task.isCancelled { historyError = error.localizedDescription }
            }
        }
        .task(id: input) {
            let input = input
            let found = await input.hits()
            guard !Task.isCancelled else { return }
            hits = found
            searched = input
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Scope", selection: $context.scope) {
                ForEach(availableScopes, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    categoryChip(nil, title: String(localized: "All"))
                    let filters: [SearchFilter] = context.scope == .history ? [.songs, .videos] : SearchFilter.allCases
                    ForEach(filters, id: \.self) { category in
                        categoryChip(category, title: category.title)
                    }
                }
            }
            .scrollIndicators(.never)
        }
    }

    private func categoryChip(_ value: SearchFilter?, title: String) -> some View {
        let selected = context.filter == value
        return Button {
            context.filter = value
        } label: {
            Text(title)
                .font(.callout.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(selected ? AnyShapeStyle(.tint.opacity(0.16)) : AnyShapeStyle(.fill.tertiary),
                            in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var everywhereContent: some View {
        let previews = SearchPreview.sections(hits, filter: context.filter)
        let awaitsTop = loadingOnline && context.filter == nil && !hits.isEmpty

        if top != nil || awaitsTop { SearchTopResult(top: top) }
        ForEach(previews) { preview in
            heading(preview.context.localSectionTitle, target: preview.showAll)
            hitList(preview.hits)
        }

        if let onlineError, !hits.isEmpty {
            Label("YouTube Music unavailable — showing personal results", systemImage: "wifi.slash")
                .font(.callout)
                .foregroundStyle(.secondary)
                .help(onlineError)
        } else if loadingOnline, !awaitsTop, !hits.isEmpty {
            ProgressView("Searching YouTube Music…").controlSize(.small)
        }

        let visible = Set(previews.flatMap(\.hits).map(\.id))
        let results = pages.hits.filter { !visible.contains($0.id) }
        if context.filter != nil, !hits.isEmpty, !results.isEmpty {
            Text("YouTube Music").font(.title2.bold())
        }
        hitSections(results)
        if let continuation = pages.continuation {
            if moreFailed {
                Button("Retry loading more") { moreFailed = false }
            } else {
                SearchFooter { await loadMore(continuation) }.id(continuation)
            }
        }
    }

    private func heading(_ title: String, target: SearchContext?) -> some View {
        HStack {
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            if let target {
                Button("Show All") { context = target }
                    .buttonStyle(.link)
                    .accessibilityLabel("Show all results for \(title)")
            }
        }
    }

    @ViewBuilder private var statusOverlay: some View {
        if hits.isEmpty, pages.hits.isEmpty, top == nil, pages.continuation == nil {
            if context.scope == .history && !account.isSignedIn {
                ContentUnavailableView("Sign in to search your history", systemImage: "clock")
            } else if let error = context.scope == .history ? historyError : onlineError {
                ContentUnavailableView("Search failed", systemImage: "magnifyingglass",
                                       description: Text(error))
            } else if loadingOnline || searched != input
                        || context.scope == .history && account.library.history == nil {
                ProgressView()
            } else {
                ContentUnavailableView.search(text: query)
            }
        }
    }

    @ViewBuilder
    private func hitSections(_ list: [MusicHit]) -> some View {
        if context.filter != nil {
            hitList(list)
        } else {
            ForEach(SearchHitGroup.grouped(list)) { group in
                let target = SearchContext(filter: group.kind)
                heading(group.title, target: context.scope == .everywhere ? target : nil)
                hitList(group.hits)
            }
        }
    }

    @ViewBuilder
    private func hitList(_ list: [MusicHit]) -> some View {
        let tracks = list.compactMap(\.item.track)
        let cards = list.filter { $0.item.track == nil }
        if !cards.isEmpty {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18), count: columns),
                      alignment: .leading, spacing: 18) {
                ForEach(cards) { hit in
                    PageLink(item: hit.item) {
                        CardView(item: hit.item)
                            .overlay(alignment: .topTrailing) {
                                if hit.downloaded {
                                    Image(systemName: "arrow.down.circle.fill")
                                        .foregroundStyle(.white)
                                        .padding(4)
                                        .background(.black.opacity(0.6), in: .circle)
                                        .padding(6)
                                        .accessibilityLabel("Downloaded")
                                }
                            }
                    }
                }
            }
        }
        if !tracks.isEmpty {
            LazyVStack(alignment: .leading, spacing: 4) {
                ForEach(tracks, id: \.videoID) { track in
                    Button { TrackActions.play(tracks, from: track, on: player) } label: {
                        TrackRow(track: track)
                    }
                    .buttonStyle(.plain)
                    .modifier(TrackActions(tracks: tracks, start: track))
                    Divider()
                }
            }
        }
    }

    private func loadOnline() async {
        onlineError = nil
        pages = SearchPages()
        top = nil
        moreFailed = false
        loadingOnline = context.scope == .everywhere
        guard loadingOnline else { return }
        do {
            let page = try await activeQuery.online(using: ytm)
            guard !Task.isCancelled, let page else { return }
            top = page.topResult
            pages.append(page, for: activeQuery)
        } catch {
            guard !Task.isCancelled else { return }
            onlineError = error.localizedDescription
        }
        loadingOnline = false
    }

    private func loadMore(_ token: String) async {
        do {
            let page = try await ytm.search(continuation: token)
            guard !Task.isCancelled, token == pages.continuation else { return }
            pages.append(page, for: activeQuery)
        } catch {
            if !Task.isCancelled { moreFailed = true }
        }
    }
}

private struct SearchFooter: View {
    let load: () async -> Void
    @State private var visible = false

    var body: some View {
        ProgressView()
            .frame(maxWidth: .infinity)
            .onScrollVisibilityChange { visible = $0 }
            .task(id: visible) {
                if visible { await load() }
            }
    }
}

/// Groups mixed search hits into display sections for the "All" category.
struct SearchHitGroup: Identifiable {
    typealias Kind = SearchFilter
    private static let order: [Kind] = [.artists, .albums, .playlists, .songs, .videos, .podcasts]

    let kind: Kind
    let hits: [MusicHit]
    var id: Kind { kind }
    var title: String { kind.title }

    static func grouped(_ hits: [MusicHit]) -> [SearchHitGroup] {
        var buckets: [Kind: [MusicHit]] = [:]
        for hit in hits {
            guard let kind = Kind.of(hit.item) else { continue }
            buckets[kind, default: []].append(hit)
        }
        return order.compactMap { kind in
            guard let list = buckets[kind], !list.isEmpty else { return nil }
            return SearchHitGroup(kind: kind, hits: list)
        }
    }
}

private extension SearchFilter {
    var title: String {
        switch self {
        case .artists: String(localized: "Artists")
        case .albums: String(localized: "Albums")
        case .playlists: String(localized: "Playlists")
        case .songs: String(localized: "Songs")
        case .videos: String(localized: "Videos")
        case .podcasts: String(localized: "Podcasts")
        }
    }

    static func of(_ item: ShelfItem) -> SearchFilter? {
        switch item {
        case .artist: .artists
        case .album: .albums
        case .playlist(let p): p.browseID.hasPrefix("MPSP") ? .podcasts : .playlists
        case .track(let t): t.isVideo ? .videos : .songs
        case .button: nil
        }
    }
}

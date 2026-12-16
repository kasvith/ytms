import YTMKit

/// A new query or category starts a new sequence. Overlapping pages never repeat rows.
struct SearchPages {
    private(set) var hits: [MusicHit] = []
    private(set) var continuation: String?
    private var tokens = Set<String>()
    private var seen = Set<String>()

    mutating func append(_ page: SearchResults, for query: MusicQuery) {
        if let top = page.topResult { seen.insert(top.id) }
        let items = page.sections.flatMap(\.items)
        for hit in query.results(library: [], downloads: [], catalogue: items) where seen.insert(hit.id).inserted {
            hits.append(hit)
        }
        continuation = nil
        if query.filter != nil, let token = page.continuation, tokens.insert(token).inserted {
            continuation = token
        }
    }
}

/// Each preview leads to a scope that contains all of its matches.
struct SearchPreview: Identifiable {
    let context: SearchContext
    let hits: [MusicHit]
    let allHits: [MusicHit]
    let showAll: SearchContext?
    var id: SearchScope { context.scope }

    static func sections(_ hits: [MusicHit], filter: SearchFilter?) -> [SearchPreview] {
        let groups = Dictionary(grouping: hits) { hit -> SearchScope in
            if hit.fromHistory { return .history }
            return hit.inLibrary ? .library : .downloads
        }
        let limit = 5
        return [SearchScope.library, .downloads, .history].compactMap { scope in
            guard let matches = groups[scope] else { return nil }
            let context = SearchContext(scope: scope, filter: filter)
            return SearchPreview(context: context, hits: Array(matches.prefix(limit)),
                                 allHits: matches, showAll: matches.count > limit ? context : nil)
        }
    }
}

import Foundation

public struct StationFilter: Equatable, Sendable {
    public var query = ""
    public var language: Language?
    public var genre: Genre?

    public init(query: String = "", language: Language? = nil, genre: Genre? = nil) {
        self.query = query
        self.language = language
        self.genre = genre
    }

    public var isActive: Bool { language != nil || genre != nil || !query.trimmed.isEmpty }

    public func apply(to stations: [Station]) -> [Station] {
        let terms = query.words
        return stations.filter { station in
            if let language, !station.languages.contains(language) { return false }
            if let genre, !station.genres.contains(genre) { return false }
            guard !terms.isEmpty else { return true }
            let name = station.name + " " + (station.network ?? "")
            // Ook aaneengeschreven, zodat "studiobrussel" en "q music" iets vinden.
            let words = name.words
            return terms.allSatisfy { term in words.contains { $0.hasPrefix(term) } }
                || name.squashed.contains(terms.joined())
        }
    }
}

import Foundation

public enum Language: String, Codable, CaseIterable, Sendable, Identifiable {
    case dutch = "nl", french = "fr", german = "de", english = "en"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .dutch: "Nederlands"
        case .french: "Frans"
        case .german: "Duits"
        case .english: "Engels"
        }
    }
}

public enum Genre: String, Codable, CaseIterable, Sendable, Identifiable {
    case hits, rock, dance, oldies, classical, jazz, news, urban, chill, local

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .hits: "Hits & pop"
        case .rock: "Rock & alternatief"
        case .dance: "Dance"
        case .oldies: "Oldies & classics"
        case .classical: "Klassiek"
        case .jazz: "Jazz, soul & blues"
        case .news: "Nieuws & praat"
        case .urban: "Urban"
        case .chill: "Rustig"
        case .local: "Schlager & Nederlandstalig"
        }
    }
}

public struct Station: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    /// De omroep of groep achter de zender, bv. "VRT".
    public let network: String?
    public let languages: [Language]
    public let genres: [Genre]
    /// In volgorde van voorkeur; de speler valt terug op de volgende als er een uitvalt.
    public let streams: [URL]
    public let artworkURL: URL?
    /// Merkkleur als "RRGGBB".
    public let color: String?
    /// Zit in onze eigen, met de hand gecontroleerde lijst.
    public let isFeatured: Bool

    public init(
        id: String, name: String, network: String? = nil, languages: [Language] = [],
        genres: [Genre] = [], streams: [URL], artworkURL: URL? = nil, color: String? = nil,
        isFeatured: Bool = false
    ) {
        self.id = id
        self.name = name
        self.network = network
        self.languages = languages
        self.genres = genres
        self.streams = streams
        self.artworkURL = artworkURL
        self.color = color
        self.isFeatured = isFeatured
    }

    public var subtitle: String {
        let parts = [network, genres.first?.label].compactMap { $0 }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        return languages.isEmpty ? "Radio" : languages.map(\.label).joined(separator: ", ")
    }

    /// Eén tot drie tekens voor de gekleurde tegel.
    public var monogram: String {
        let filler: Set<String> = ["radio", "fm", "de", "la", "le", "vrt", "rtbf", "the", "het"]
        let words = name.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        let useful = words.filter { !filler.contains($0.lowercased()) }
        let chosen = useful.isEmpty ? words : useful
        guard let first = chosen.first else { return "♪" }
        if first.count <= 3 { return first.uppercased() }
        if chosen.count > 1 { return chosen.prefix(2).compactMap(\.first).map(String.init).joined().uppercased() }
        return String(first.prefix(1)).uppercased()
    }
}

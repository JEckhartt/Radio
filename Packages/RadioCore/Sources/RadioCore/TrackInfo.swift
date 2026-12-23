import Foundation

/// Wat er nu op antenne is, uit de titel die de stream meestuurt.
public struct TrackInfo: Equatable, Sendable {
    public let artist: String?
    public let title: String

    /// Geeft nil bij reclamemarkeringen en als de zender enkel zijn eigen naam uitzendt.
    public init?(streamTitle raw: String, station: Station) {
        let text = raw.trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "-–")).trimmed
        guard !text.isEmpty else { return nil }

        let lower = text.lowercased()
        if lower == "ad" || lower == "unknown" || lower.hasPrefix("adbreak") || lower.hasPrefix("ad|") || lower.hasPrefix("http") { return nil }

        if let range = text.range(of: " - ") {
            let artist = String(text[..<range.lowerBound]).trimmed
            let title = String(text[range.upperBound...]).trimmed
            // "MNM hits - de grootste hits, non-stop" is een slogan, geen liedje.
            if artist.squashed == station.name.squashed { return nil }
            if !artist.isEmpty, !title.isEmpty {
                self.artist = artist
                self.title = title
                return
            }
        }

        let filler: Set<String> = ["vrt", "rtbf", "radio", "fm", "in", "live", "de", "la", "le"]
        let known = Set((station.name + " " + (station.network ?? "")).words).union(filler)
        if text.words.allSatisfy(known.contains) || text.squashed == station.name.squashed { return nil }
        artist = nil
        title = text
    }
}

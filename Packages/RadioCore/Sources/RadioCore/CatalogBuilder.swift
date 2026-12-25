import Foundation

/// Een zender zoals radio-browser.info hem aanlevert.
public struct RawStation: Codable, Sendable {
    public var stationuuid: String
    public var name: String
    public var url: String?
    public var url_resolved: String
    public var homepage: String?
    public var favicon: String?
    public var tags: String?
    public var language: String?
    public var codec: String?
    public var clickcount: Int?

    /// Slaat kapotte records over in plaats van de hele lijst te weigeren.
    public static func decodeList(_ data: Data) throws -> [RawStation] {
        struct Lossy: Decodable {
            let value: RawStation?
            init(from decoder: Decoder) throws { value = try? RawStation(from: decoder) }
        }
        return try JSONDecoder().decode([Lossy].self, from: data).compactMap(\.value)
    }
}

/// Voegt de eigen lijst samen met de communitydatabase: ontdubbelt, poetst op en filtert.
public struct CatalogBuilder: Sendable {
    struct Curated: Decodable, Sendable {
        let id, name, network, color: String
        let languages: [Language]
        let genres: [Genre]
        let streams: [URL]
        /// Stukjes stream-URL waaraan we dubbels in de communitylijst herkennen.
        let match: [String]
        let artwork: URL?

        var station: Station {
            Station(id: id, name: name, network: network, languages: languages, genres: genres,
                    streams: streams, artworkURL: artwork, color: color, isFeatured: true)
        }
    }

    let curated: [Curated]
    /// Taal per zender (eerste acht tekens van de uuid), waar de database niets zinnigs zegt.
    let languageOverrides: [String: Language]

    public init() throws {
        curated = try JSONDecoder().decode([Curated].self, from: Self.resource("curated"))
        let byLanguage = try JSONDecoder().decode([String: String].self, from: Self.resource("languages"))
        var overrides: [String: Language] = [:]
        for (code, ids) in byLanguage {
            guard let language = Language(rawValue: code) else { continue }
            for id in ids.split(separator: " ") { overrides[String(id)] = language }
        }
        languageOverrides = overrides
    }

    static func resource(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }

    /// De meegeleverde momentopname, zodat de app ook zonder netwerk een volle lijst toont.
    public static func bundledSnapshot() throws -> [RawStation] {
        try RawStation.decodeList(resource("snapshot"))
    }

    public func build(from raw: [RawStation]) -> [Station] {
        let fragments = curated.flatMap(\.match)
        var groups: [[RawStation]] = []
        var groupByStream: [String: Int] = [:]
        var groupByName: [String: Int] = [:]

        for var item in raw.sorted(by: { ($0.clickcount ?? 0, $1.stationuuid) > ($1.clickcount ?? 0, $0.stationuuid) }) {
            item.name = Self.cleanName(item.name)
            guard Self.isUsable(item) else { continue }
            let address = Self.address(item.url_resolved)
            if fragments.contains(where: address.contains) { continue }

            // Zelfde naam volstaat niet: "Radio Gold" bestaat vast twee keer.
            // Naam plus zelfde site of zelfde streamserver wel.
            let nameKeys = [item.homepage ?? "", item.url_resolved].compactMap { link -> String? in
                guard let host = Self.host(link) else { return nil }
                return item.name.squashed + "@" + host
            }
            let index = groupByStream[address] ?? nameKeys.compactMap { groupByName[$0] }.first ?? groups.count
            if index == groups.count { groups.append([]) }
            groups[index].append(item)
            groupByStream[address] = index
            for key in nameKeys { groupByName[key] = index }
        }

        let community = groups.map(station(from:)).sorted {
            $0.name.folded.compare($1.name.folded, options: .numeric) == .orderedAscending
        }
        return curated.map(\.station) + community
    }

    private func station(from group: [RawStation]) -> Station {
        let main = group[0]
        var streams: [URL] = []
        let candidates = group.map(\.url_resolved) + group.compactMap(\.url).filter { !Self.isPlaylist($0) }
        for link in candidates {
            if let url = URL(string: link.trimmed), !streams.contains(url) { streams.append(url) }
        }

        let languages = group.lazy.map { self.languages(of: $0) }.first { !$0.isEmpty } ?? []
        let artwork = group.lazy.compactMap { Self.artworkURL($0.favicon) }.first
        let tags = group.compactMap(\.tags).joined(separator: ",")
        return Station(id: main.stationuuid, name: main.name, languages: languages,
                       genres: Self.genres(tags: tags, name: main.name), streams: streams, artworkURL: artwork)
    }

    // MARK: - Opkuis

    static func isUsable(_ item: RawStation) -> Bool {
        guard !item.name.isEmpty, !item.name.contains("undefined"),
              let url = URL(string: item.url_resolved.trimmed), url.host != nil,
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return false }
        // AVPlayer speelt geen Ogg, en dit adres bevat losse nieuwsbulletins in plaats van een zender.
        let isOgg = item.codec?.uppercased() == "OGG" || url.pathExtension.lowercased() == "ogg"
        return !isOgg && url.host != "progressive-audio.vrtcdn.be"
    }

    static func cleanName(_ name: String) -> String {
        var result = name.trimmed
        let noise = [
            #"\s*[\[(][^\])]*(?:kbit|kbps|aac|mp3|ogg|low|new stream)[^\])]*[\])]"#,
            #"\s*[-|]\s*(?:aac\+?|mp3)$"#,
            #"\s*,\s*be$"#,
            #"\s+-?(?:aac|mp3|hq)$"#,
        ]
        for pattern in noise {
            result = result.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        return result.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmed
    }

    /// URL zonder protocol, zodat http- en https-varianten samenvallen.
    static func address(_ link: String) -> String {
        var result = link.trimmed.lowercased()
        if let range = result.range(of: "://") { result = String(result[range.upperBound...]) }
        while let last = result.last, "/;?".contains(last) { result.removeLast() }
        return result
    }

    static func host(_ link: String) -> String? {
        guard let host = URL(string: link.trimmed)?.host?.lowercased(), !host.contains("facebook.com") else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static func isPlaylist(_ link: String) -> Bool {
        ["m3u", "pls", "asx", "xspf"].contains(URL(string: link.trimmed)?.pathExtension.lowercased() ?? "")
    }

    /// iOS weigert afbeeldingen over http; de meeste sites hebben gewoon https.
    static func artworkURL(_ link: String?) -> URL? {
        guard let link = link?.trimmed, var parts = URLComponents(string: link), parts.host != nil else { return nil }
        parts.scheme = "https"
        return parts.url
    }

    func languages(of item: RawStation) -> [Language] {
        if let language = languageOverrides[String(item.stationuuid.prefix(8))] { return [language] }
        if Self.host(item.url_resolved)?.hasSuffix("rtbf.be") == true { return [.french] }
        let text = Set((item.language ?? "").words)
        var found: [Language] = []
        if !text.isDisjoint(with: ["dutch", "flemish", "flammish", "nederlands", "vlaams", "oilsjters"]) { found.append(.dutch) }
        if !text.isDisjoint(with: ["french", "francais", "franch"]) { found.append(.french) }
        if text.contains("german") { found.append(.german) }
        if text.contains("english") { found.append(.english) }
        // Alle landstalen tegelijk is een bulkimport, geen informatie.
        return Set(found).isSuperset(of: [.dutch, .french, .german]) ? [] : found
    }

    static func genres(tags: String, name: String) -> [Genre] {
        let text = " " + (tags + " " + name).words.joined(separator: " ") + " "
        let keywords: [(Genre, [String])] = [
            (.news, [" news", " nieuws", " talk", " info "]),
            (.classical, [" classical", " klassiek", " classique", " baroque", " opera "]),
            (.jazz, [" jazz", " soul ", " blues ", " funk"]),
            (.rock, [" rock", " metal", " alternative", " indie", " punk", " new wave", " gothic"]),
            (.dance, [" dance", " house ", " techno", " trance", " electro", " edm ", " retro ", " hardstyle", " deejay"]),
            (.urban, [" hip hop", " hiphop", " rap ", " rnb ", " r b ", " urban", " reggae", " afro"]),
            (.local, [" schlager", " nederlandstalig", " vlaams", " volksmuziek", " vloms"]),
            (.oldies, [" oldies", " classics", " gold", " 60s", " 70s", " 80s", " 90s", " 60 s ", " 70 s ", " 80 s ", " 90 s ", " 1980s", " 1990s", " jukebox"]),
            (.chill, [" ambient", " chill", " lounge", " relax", " easy listening", " instrumental", " slow ", " mynoise"]),
            (.hits, [" hits", " hit ", " hitradio", " pop ", " top 40", " top40"]),
        ]
        return keywords.filter { $0.1.contains(where: text.contains) }.map(\.0)
    }
}

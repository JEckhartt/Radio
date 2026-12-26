import XCTest
@testable import RadioCore

final class RadioCoreTests: XCTestCase {
    private func raw(_ id: String, _ name: String, _ url: String, homepage: String = "", language: String = "",
                     codec: String = "MP3", clicks: Int = 0) -> RawStation {
        RawStation(stationuuid: id, name: name, url: url, url_resolved: url, homepage: homepage, favicon: "",
                   tags: "", language: language, codec: codec, clickcount: clicks)
    }

    private func community(_ items: [RawStation]) throws -> [Station] {
        try CatalogBuilder().build(from: items).filter { !$0.isFeatured }
    }

    private let mnm = Station(id: "x", name: "MNM", network: "VRT", streams: [])

    // MARK: Catalogus

    func testBundledCatalogIsComplete() throws {
        let all = try CatalogBuilder().build(from: CatalogBuilder.bundledSnapshot())
        XCTAssertGreaterThan(all.count, 400)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "dubbele id's")
        XCTAssertTrue(all.allSatisfy { !$0.streams.isEmpty && !$0.name.isEmpty })
        for featured in all where featured.isFeatured {
            XCTAssertTrue(featured.streams.allSatisfy { $0.scheme == "https" }, featured.name)
            XCTAssertFalse(featured.genres.isEmpty, featured.name)
            XCTAssertEqual(featured.artworkURL?.scheme, "https", featured.name)
        }
        for name in ["studiobrussel", "qmusic", "classic21", "brf1"] {
            XCTAssertEqual(all.filter { $0.name.squashed == name }.count, 1, name)
        }
    }

    func testCommunityDuplicatesOfFeaturedStationsDisappear() throws {
        XCTAssertTrue(try community([raw("1", "StuBru!!", "http://icecast.vrtcdn.be/stubru-mid.mp3")]).isEmpty)
        // Maar een themakanaal is geen dubbel van de hoofdzender.
        XCTAssertEqual(try community([raw("1", "Iets", "http://icecast.vrtcdn.be/stubru_nieuw-high.mp3")]).count, 1)
    }

    func testSameStationMergesWithMostPopularStreamFirst() throws {
        let result = try community([
            raw("1", "Radio Test", "http://a.be/low", homepage: "https://www.test.be", clicks: 1),
            raw("2", "Radio Test [AAC 64 kbit]", "https://b.be/high", homepage: "http://test.be/live", clicks: 9),
        ])
        XCTAssertEqual(result.map(\.id), ["2"])
        XCTAssertEqual(result[0].streams.map(\.absoluteString), ["https://b.be/high", "http://a.be/low"])
    }

    func testSameNameOnDifferentSitesStaysSeparate() throws {
        XCTAssertEqual(try community([
            raw("1", "Gold FM", "http://a.be/1", homepage: "http://a.be"),
            raw("2", "Gold FM", "http://b.be/1", homepage: "http://b.be"),
        ]).count, 2)
    }

    func testUnplayableEntriesAreDropped() throws {
        XCTAssertTrue(try community([
            raw("1", "Ogg", "http://a.be/x", codec: "OGG"),
            raw("2", "  ", "http://a.be/y"),
            raw("3", "Nieuws", "http://progressive-audio.vrtcdn.be/content/fixed/x.mp3"),
            raw("4", "Raar", "rtmp://a.be/z"),
        ]).isEmpty)
    }

    func testEveryFeaturedStationIsOnTheHomeScreen() throws {
        let featured = try CatalogBuilder().build(from: []).map(\.id)
        let shelved = Shelf.home.flatMap(\.stationIDs)
        XCTAssertEqual(Set(shelved), Set(featured))
        for shelf in Shelf.home { XCTAssertEqual(Set(shelf.stationIDs).count, shelf.stationIDs.count, shelf.title) }
    }

    func testShortNameDropsOnlyTheStudioBrusselPrefix() throws {
        let stations = try CatalogBuilder().build(from: [])
        XCTAssertEqual(stations.first { $0.id == "vrt-vuurland" }?.shortName, "Vuurland")
        XCTAssertEqual(stations.first { $0.id == "vrt-stubru" }?.shortName, "Studio Brussel")
    }

    func testAccentIgnoresWhiteAndStaysReadable() {
        let white: [UInt8] = [255, 255, 255, 255], purple: [UInt8] = [184, 107, 255, 255]
        let accent = Accent(rgba: Array(repeating: white, count: 80).flatMap { $0 } + Array(repeating: purple, count: 20).flatMap { $0 })
        XCTAssertGreaterThan(accent.blue, accent.red)
        XCTAssertGreaterThan(accent.red, accent.green)
        XCTAssertLessThanOrEqual(accent.darkened(to: 0.14).luminance, 0.14)
        XCTAssertEqual(Accent(rgba: Array(repeating: white, count: 100).flatMap { $0 }), .neutral)
        XCTAssertEqual(Accent(rgba: []), .neutral)
    }

    func testTrackInfoHandlesStationQuirks() throws {
        let stations = try CatalogBuilder().build(from: [])
        let untz = try XCTUnwrap(stations.first { $0.id == "vrt-untz" }), brf = try XCTUnwrap(stations.first { $0.id == "brf2" })
        for noise in ["UNTZ - The party never stops", "PUB - AD INSERT", "ADINJECT_LENGTH_179997"] {
            XCTAssertNil(TrackInfo(streamTitle: noise, station: untz), noise)
        }
        XCTAssertEqual(TrackInfo(streamTitle: "Schlagermatinee :: Boney M. - Rasputin", station: brf)?.artist, "Boney M.")
    }

    func testTrackHistory() throws {
        func track(_ title: String) throws -> TrackInfo { try XCTUnwrap(TrackInfo(streamTitle: title, station: mnm)) }
        let start = Date(timeIntervalSince1970: 1_000_000)
        let first = try track("A - Een"), second = try track("B - Twee")
        var history = TrackHistory()
        XCTAssertTrue(history.add(first, for: "x", at: start))
        XCTAssertFalse(history.add(first, for: "x", at: start + 60))
        XCTAssertFalse(history.add(try track("Een losse slogan"), for: "x", at: start + 90))
        XCTAssertTrue(history.add(second, for: "x", at: start + 200))
        XCTAssertEqual(history.previous(for: "x", current: second, now: start + 210).map(\.track), [first])
        XCTAssertEqual(history.previous(for: "x", current: nil, now: start + 210).map(\.track), [second, first])
        XCTAssertTrue(history.previous(for: "y", current: nil, now: start).isEmpty)
        let stored = try JSONDecoder().decode(TrackHistory.self, from: JSONEncoder().encode(history))
        XCTAssertEqual(stored.previous(for: "x", current: second, now: start + 210).first?.date, start)
        XCTAssertTrue(stored.previous(for: "x", current: nil, now: start + 90_000).isEmpty)
        for number in 0..<60 { history.add(try track("C - \(number)"), for: "x", at: start + 300) }
        XCTAssertEqual(history.previous(for: "x", current: nil, now: start + 300).count, 50)
    }

    func testPlaybackSnapshotSurvivesTheTripToTheWidget() throws {
        for title in ["RAY DALTON - GO THAT HIGH", "Stromae - Papaoutai é 🎵\nx", String(repeating: "é", count: 200) + " - " + String(repeating: "🎵", count: 200)] {
            let snapshot = PlaybackSnapshot(station: mnm, track: try XCTUnwrap(TrackInfo(streamTitle: title, station: mnm)))
            XCTAssertEqual(snapshot.words.count, PlaybackSnapshot.wordCount)
            XCTAssertEqual(PlaybackSnapshot(words: snapshot.words), snapshot, title)
        }
        let plain = PlaybackSnapshot(station: mnm, track: nil)
        XCTAssertNil(PlaybackSnapshot(words: plain.words)?.title)
        XCTAssertNil(PlaybackSnapshot(words: Array(repeating: 0, count: PlaybackSnapshot.wordCount)))
        var torn = plain.words
        torn[1] ^= 1
        XCTAssertNil(PlaybackSnapshot(words: torn))
    }

    func testCleanName() {
        XCTAssertEqual(CatalogBuilder.cleanName(" Radio RGR Dance Rotselaar, Be"), "Radio RGR Dance Rotselaar")
        XCTAssertEqual(CatalogBuilder.cleanName("Radio Campus BXL 92.1 [AAC+]"), "Radio Campus BXL 92.1")
        XCTAssertEqual(CatalogBuilder.cleanName("Willy - aac"), "Willy")
        XCTAssertEqual(CatalogBuilder.cleanName("VRT - Radio 2 (Limburg)"), "VRT - Radio 2 (Limburg)")
    }

    func testBulkLanguageCountsAsUnknown() throws {
        let builder = try CatalogBuilder()
        XCTAssertEqual(builder.languages(of: raw("zz", "A", "http://a.be", language: "dutch,french,german")), [])
        XCTAssertEqual(builder.languages(of: raw("zz", "A", "http://a.be", language: "dutch,flemish")), [.dutch])
    }

    func testBrokenRecordDoesNotSinkTheList() throws {
        let json = #"[{"name":1},{"stationuuid":"a","name":"A","url_resolved":"http://a.be"}]"#
        XCTAssertEqual(try RawStation.decodeList(Data(json.utf8)).map(\.name), ["A"])
    }

    // MARK: Zoeken

    func testSearch() throws {
        let all = try CatalogBuilder().build(from: [])
        func names(_ q: String) -> [String] { StationFilter(query: q).apply(to: all).map(\.name) }
        XCTAssertEqual(names("studiobrussel"), names("studio brussel"))
        XCTAssertEqual(names("studio brussel").first, "Studio Brussel")
        XCTAssertEqual(names("studio brussel").count, 6, "hoofdzender plus vijf themakanalen")
        XCTAssertEqual(names("premiere"), ["La Première"])
        XCTAssertEqual(names("vivacite lie"), ["VivaCité Liège"])
        XCTAssertTrue(names("q music").contains("Qmusic"))
        XCTAssertEqual(StationFilter(language: .german).apply(to: all).map(\.name), ["BRF1", "BRF2"])
        XCTAssertTrue(names("bestaatniet").isEmpty)
    }

    // MARK: Nu op antenne

    func testTrackInfo() {
        let track = TrackInfo(streamTitle: "RAY DALTON - GO THAT HIGH", station: mnm)
        XCTAssertEqual(track?.artist, "RAY DALTON")
        XCTAssertEqual(track?.title, "GO THAT HIGH")
        XCTAssertEqual(TrackInfo(streamTitle: "Blowing In The Wind", station: mnm)?.title, "Blowing In The Wind")
    }

    func testTrackInfoIgnoresNoise() {
        for noise in ["", " - ", "AD", "adbreak_end", "ADBREAK_END", "VRT MNM", "MNM - de grootste hits"] {
            XCTAssertNil(TrackInfo(streamTitle: noise, station: mnm), noise)
        }
        let radio2 = Station(id: "y", name: "Radio 2 Antwerpen", network: "VRT", streams: [])
        XCTAssertNil(TrackInfo(streamTitle: "Radio 2 in Antwerpen", station: radio2))
    }

    // MARK: Herverbinden

    func testReconnectTriesOtherStreamFirstThenBacksOffThenStops() {
        var policy = ReconnectPolicy(streamCount: 2)
        var attempts: [ReconnectPolicy.Attempt] = []
        while let next = policy.next(afterPlayingFor: 0) { attempts.append(next) }
        XCTAssertEqual(attempts.map(\.streamIndex), [1, 0, 1, 0, 1, 0, 1])
        XCTAssertEqual(attempts.map(\.delay), [0, 1, 2, 4, 8, 15, 30])
    }

    func testReconnectResetsOnlyAfterStablePlayback() {
        var policy = ReconnectPolicy(streamCount: 1)
        for _ in 0..<6 { XCTAssertNotNil(policy.next(afterPlayingFor: 3)) }
        XCTAssertNil(policy.next(afterPlayingFor: 3))
        XCTAssertEqual(policy.next(afterPlayingFor: 60)?.delay, 1)
    }

    func testMonogram() {
        XCTAssertEqual(mnm.monogram, "MNM")
        XCTAssertEqual(Station(id: "", name: "Studio Brussel", streams: []).monogram, "SB")
        XCTAssertEqual(Station(id: "", name: "Radio 1", streams: []).monogram, "1")
    }
}

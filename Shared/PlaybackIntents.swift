import AppIntents

// De knoppen van de widget. iOS voert deze uit in de app zelf, zonder die te openen.
// De widget compileert ze mee om de knoppen te kunnen maken, maar doet er zelf niets mee.

struct PlayStationIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Speel zender"
    static let isDiscoverable = false

    @Parameter(title: "Zender") var stationID: String
    @Parameter(title: "Zenders in de widget") var list: [String]

    init() {}

    init(stationID: String, list: [String]) {
        self.stationID = stationID
        self.list = list
    }

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET
        await Services.shared.play(stationID, in: list)
        #endif
        return .result()
    }
}

struct SkipStationIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Andere zender"
    static let isDiscoverable = false

    @Parameter(title: "Stap") var step: Int
    @Parameter(title: "Zenders in de widget") var list: [String]

    init() {}

    init(step: Int, list: [String]) {
        self.step = step
        self.list = list
    }

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET
        await Services.shared.skip(step, in: list)
        #endif
        return .result()
    }
}

struct PauseRadioIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Pauzeer radio"
    static let isDiscoverable = false

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET
        Services.shared.player.stop()
        #endif
        return .result()
    }
}

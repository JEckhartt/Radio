import Foundation
import RadioCore
#if canImport(notify)
import notify
#endif

/// Geeft door wat er speelt, van de app aan de widget.
///
/// Normaal gaat dat via een App Group, maar die zit niet in elk profiel waarmee je sideloadt.
/// Darwin-meldingen kunnen elk 64 bits onthouden en vragen geen rechten. Sluit de app af,
/// dan verdwijnen de waarden vanzelf en weet de widget dat er niets meer speelt.
enum WidgetLink {
    private static func name(_ index: Int) -> String { "be.jeckhartt.radio.widget.\(index)" }

    static func read() -> PlaybackSnapshot? {
        // De app kan net aan het schrijven zijn; de controlesom merkt dat en dan lezen we opnieuw.
        for _ in 0..<3 {
            let words = (0..<PlaybackSnapshot.wordCount).map { index -> UInt64 in
                var token: Int32 = 0
                var value: UInt64 = 0
                guard notify_register_check(name(index), &token) == NOTIFY_STATUS_OK else { return 0 }
                notify_get_state(token, &value)
                notify_cancel(token)
                return value
            }
            if words[0] == 0 { return nil }
            if let snapshot = PlaybackSnapshot(words: words) { return snapshot }
        }
        return nil
    }

    #if !WIDGET
    /// Blijven geregistreerd zolang de app leeft, anders vergeet iOS de waarden.
    @MainActor private static let tokens: [Int32?] = (0..<PlaybackSnapshot.wordCount).map { index in
        var token: Int32 = 0
        return notify_register_check(name(index), &token) == NOTIFY_STATUS_OK ? token : nil
    }

    @MainActor static func write(_ snapshot: PlaybackSnapshot?) {
        let words = snapshot?.words ?? [UInt64](repeating: 0, count: PlaybackSnapshot.wordCount)
        // De kop als laatste, zodat de lezer geen halve tekst voor waar aanneemt.
        for index in words.indices.reversed() {
            if let token = tokens[index] { notify_set_state(token, words[index]) }
        }
    }
    #endif
}

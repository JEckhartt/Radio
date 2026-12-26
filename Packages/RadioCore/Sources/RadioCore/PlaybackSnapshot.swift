import Foundation

/// Wat er nu speelt, klein genoeg om als een rij getallen aan de widget door te geven.
public struct PlaybackSnapshot: Equatable, Sendable {
    public let stationID: String
    public let stationName: String
    public let title: String?
    public let artist: String?

    /// Eén kopwaarde plus de tekst, acht bytes per getal.
    public static let wordCount = 40

    public init(station: Station, track: TrackInfo?) {
        stationID = Self.clipped(station.id, 40)
        stationName = Self.clipped(station.name, 60)
        title = track.map { Self.clipped($0.title, 90) }
        artist = track?.artist.map { Self.clipped($0, 90) }
    }

    public var words: [UInt64] {
        let text = [stationID, stationName, title ?? "", artist ?? ""].joined(separator: "\n")
        let bytes = Array(text.utf8)
        var result = [UInt64](repeating: 0, count: Self.wordCount)
        for (index, byte) in bytes.enumerated() { result[1 + index / 8] |= UInt64(byte) << UInt64(index % 8 * 8) }
        result[0] = UInt64(bytes.count) << 32 | UInt64(Self.checksum(bytes))
        return result
    }

    /// Nil als er niets speelt, of als de getallen net halverwege overschreven worden.
    public init?(words: [UInt64]) {
        guard words.count == Self.wordCount else { return nil }
        let count = Int(words[0] >> 32)
        guard count > 0, count <= (Self.wordCount - 1) * 8 else { return nil }
        let bytes = (0..<count).map { UInt8(truncatingIfNeeded: words[1 + $0 / 8] >> UInt64($0 % 8 * 8)) }
        guard Self.checksum(bytes) == UInt32(truncatingIfNeeded: words[0]) else { return nil }
        let parts = String(decoding: bytes, as: UTF8.self).components(separatedBy: "\n")
        guard parts.count == 4 else { return nil }
        stationID = parts[0]
        stationName = parts[1]
        title = parts[2].isEmpty ? nil : parts[2]
        artist = parts[3].isEmpty ? nil : parts[3]
    }

    private static func clipped(_ text: String, _ limit: Int) -> String {
        var result = text.components(separatedBy: .newlines).joined(separator: " ")
        while result.utf8.count > limit { result.removeLast() }
        return result
    }

    private static func checksum(_ bytes: [UInt8]) -> UInt32 {
        bytes.reduce(2_166_136_261) { ($0 ^ UInt32($1)) &* 16_777_619 }
    }
}

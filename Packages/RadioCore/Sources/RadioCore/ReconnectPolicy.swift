import Foundation

/// Beslist welke stream we wanneer opnieuw proberen als het geluid wegvalt.
public struct ReconnectPolicy: Sendable {
    public struct Attempt: Equatable, Sendable {
        public let streamIndex: Int
        public let delay: TimeInterval
    }

    private static let backoff: [TimeInterval] = [1, 2, 4, 8, 15, 30]
    /// Pas na zoveel seconden geluid geldt een verbinding als gezond.
    private static let stableAfter: TimeInterval = 20

    private let streamCount: Int
    private var failures = 0

    public init(streamCount: Int) { self.streamCount = max(1, streamCount) }

    /// Nil betekent: opgeven. Eerst snel alle streams, daarna met oplopende pauzes.
    public mutating func next(afterPlayingFor seconds: TimeInterval) -> Attempt? {
        if seconds >= Self.stableAfter { failures = 0 }
        failures += 1
        let index = failures % streamCount
        if failures < streamCount { return Attempt(streamIndex: index, delay: 0) }
        let step = failures - streamCount
        guard step < Self.backoff.count else { return nil }
        return Attempt(streamIndex: index, delay: Self.backoff[step])
    }
}

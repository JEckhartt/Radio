import AVFoundation

/// Leest de artiest/titel die Icecast- en Shoutcast-servers in de stream verweven.
final class StreamTitleReader: NSObject, AVPlayerItemMetadataOutputPushDelegate {
    @MainActor var onTitle: ((String) -> Void)?

    /// Elke AVPlayerItem heeft een eigen output nodig.
    func makeOutput() -> AVPlayerItemMetadataOutput {
        let output = AVPlayerItemMetadataOutput(identifiers: nil)
        output.setDelegate(self, queue: .main)
        return output
    }

    nonisolated func metadataOutput(
        _ output: AVPlayerItemMetadataOutput,
        didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup],
        from track: AVPlayerItemTrack?
    ) {
        let items = groups.flatMap(\.items)
        guard let item = items.last(where: { $0.identifier == .icyMetadataStreamTitle || $0.commonKey == .commonKeyTitle })
        else { return }
        Task { @MainActor in
            guard let title = try? await item.load(.stringValue) else { return }
            onTitle?(title)
        }
    }
}

import MediaPlayer
import RadioCore
import UIKit

/// Vergrendelscherm, bedieningspaneel, koptelefoonknoppen en het CarPlay-scherm "Nu speelt".
@MainActor
final class NowPlayingCenter {
    private var artworkStationID: String?
    private var artwork: MPMediaItemArtwork?
    private var artworkTask: Task<Void, Never>?

    func connect(
        play: @escaping @MainActor () -> Void,
        pause: @escaping @MainActor () -> Void,
        toggle: @escaping @MainActor () -> Void,
        skip: @escaping @MainActor (Int) -> Void
    ) {
        let commands = MPRemoteCommandCenter.shared()
        Self.handle(commands.playCommand, play)
        Self.handle(commands.pauseCommand, pause)
        Self.handle(commands.stopCommand, pause)
        Self.handle(commands.togglePlayPauseCommand, toggle)
        Self.handle(commands.nextTrackCommand) { skip(1) }
        Self.handle(commands.previousTrackCommand) { skip(-1) }
    }

    func update(station: Station?, track: TrackInfo?, isPlaying: Bool, canSkip: Bool) {
        let commands = MPRemoteCommandCenter.shared()
        commands.nextTrackCommand.isEnabled = canSkip
        commands.previousTrackCommand.isEnabled = canSkip

        let center = MPNowPlayingInfoCenter.default()
        guard let station else {
            center.nowPlayingInfo = nil
            return
        }
        loadArtwork(for: station)

        var info: [String: Any] = [
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPMediaItemPropertyTitle: track?.title ?? station.name,
        ]
        if let track {
            info[MPMediaItemPropertyArtist] = [track.artist, station.name].compactMap { $0 }.joined(separator: " · ")
        } else {
            info[MPMediaItemPropertyArtist] = station.subtitle
        }
        info[MPMediaItemPropertyArtwork] = artwork
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }

    private func loadArtwork(for station: Station) {
        guard artworkStationID != station.id else { return }
        artworkStationID = station.id
        artwork = Self.makeArtwork(StationArtwork.tile(for: station, side: 600))
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            guard let logo = await StationArtwork.logo(for: station), !Task.isCancelled, let self else { return }
            let new = Self.makeArtwork(StationArtwork.framed(logo, side: 600))
            artwork = new
            MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPMediaItemPropertyArtwork] = new
        }
    }

    // MediaPlayer roept deze blokken op eigen threads aan, dus ze mogen niet aan de main actor hangen.

    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    private nonisolated static func handle(_ command: MPRemoteCommand, _ action: @escaping @MainActor () -> Void) {
        command.addTarget { _ in
            Task { @MainActor in action() }
            return .success
        }
    }
}

import AVFoundation
import Combine
import Observation
import RadioCore
import UIKit

/// Speelt één livestream. Pauzeren verbreekt de verbinding: bij radio wil je daarna live verder,
/// niet vanaf een oude buffer.
@MainActor @Observable
final class RadioPlayer {
    enum State: Equatable {
        case stopped, connecting, playing, failed
    }

    private(set) var station: Station?
    private(set) var state: State = .stopped
    private(set) var track: TrackInfo?
    /// Laatst beluisterde eerst.
    private(set) var recents: [Station] = []

    private(set) var history = TrackHistory()

    /// Wat er eerder op deze zender voorbijkwam terwijl je luisterde.
    var previousTracks: [TrackHistory.Entry] {
        station.map { history.previous(for: $0.id, current: state == .playing ? track : nil) } ?? []
    }

    var isActive: Bool { state == .playing || state == .connecting }
    var canSkip: Bool { queue.count > 1 }

    @ObservationIgnored private var queue: [Station] = []
    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private let nowPlaying = NowPlayingCenter()
    @ObservationIgnored private let widget = WidgetUpdater()
    @ObservationIgnored private let metadata = StreamTitleReader()
    @ObservationIgnored private var policy = ReconnectPolicy(streamCount: 1)
    @ObservationIgnored private var streamIndex = 0
    @ObservationIgnored private var playingSince: Date?
    @ObservationIgnored private var itemObservers: Set<AnyCancellable> = []
    @ObservationIgnored private var observers: Set<AnyCancellable> = []
    @ObservationIgnored private var reconnectTask: Task<Void, Never>?
    @ObservationIgnored private var watchdog: Task<Void, Never>?
    @ObservationIgnored private var resumeAfterInterruption = false
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid

    private static let recentsKey = "onlangs"
    private static let historyKey = "nummers"
    /// Zo lang mag een stream stilstaan voor we opnieuw verbinden.
    private static let stallTimeout: Duration = .seconds(15)

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, policy: .longFormAudio)
        if let data = UserDefaults.standard.data(forKey: Self.recentsKey) {
            recents = (try? JSONDecoder().decode([Station].self, from: data)) ?? []
            station = recents.first
        }
        if let data = UserDefaults.standard.data(forKey: Self.historyKey) {
            history = (try? JSONDecoder().decode(TrackHistory.self, from: data)) ?? TrackHistory()
        }
        observeSystem()
        metadata.onTitle = { [weak self] in self?.received(title: $0) }
        nowPlaying.connect(
            play: { [weak self] in self?.resume() },
            pause: { [weak self] in self?.stop() },
            toggle: { [weak self] in self?.toggle() },
            skip: { [weak self] in self?.skip($0) }
        )
        // Een net gestarte app speelt nog niets; de widget kan nog het oude nummer tonen.
        widget.update(station: nil, track: nil, isPlaying: false)
    }

    // MARK: - Bediening

    /// `list` bepaalt waar vorige/volgende naartoe gaat.
    func play(_ station: Station, in list: [Station] = []) {
        queue = list
        if station.id == self.station?.id, isActive { return }
        start(station)
    }

    func toggle() {
        if isActive { stop() } else { resume() }
    }

    func resume() {
        guard let station, !isActive else { return }
        start(station)
    }

    func stop() {
        resumeAfterInterruption = false
        tearDown()
        state = .stopped
        publish()
    }

    func skip(_ step: Int) {
        guard canSkip else { return }
        let current = queue.firstIndex { $0.id == station?.id } ?? 0
        start(queue[(current + step + queue.count) % queue.count])
    }

    /// Neemt nieuwe logo's en streams over uit een verse catalogus.
    func update(from catalog: [Station]) {
        let byID = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        recents = recents.map { byID[$0.id] ?? $0 }
        // Tijdens het spelen niet: de streamindex hoort bij de huidige lijst streams.
        if !isActive, let station { self.station = byID[station.id] ?? station }
    }

    // MARK: - Verbinding

    private func start(_ station: Station) {
        self.station = station
        recents = Array(([station] + recents.filter { $0.id != station.id }).prefix(12))
        UserDefaults.standard.set(try? JSONEncoder().encode(recents), forKey: Self.recentsKey)
        resumeAfterInterruption = false
        policy = ReconnectPolicy(streamCount: station.streams.count)
        streamIndex = 0
        track = nil
        do {
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Bijvoorbeeld tijdens een telefoongesprek.
            tearDown()
            state = .failed
            publish()
            return
        }
        connect()
    }

    private func connect() {
        guard let station, station.streams.indices.contains(streamIndex) else { return }
        tearDown()
        state = .connecting

        let item = AVPlayerItem(url: station.streams[streamIndex])
        item.add(metadata.makeOutput())
        item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in if status == .failed { self?.connectionLost() } }
            .store(in: &itemObservers)
        // Een livestream die "eindigt" is gewoon een server die ophangt.
        for name in [AVPlayerItem.didPlayToEndTimeNotification, AVPlayerItem.failedToPlayToEndTimeNotification] {
            NotificationCenter.default.publisher(for: name, object: item)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.connectionLost() }
                .store(in: &itemObservers)
        }
        player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.statusChanged($0) }
            .store(in: &itemObservers)

        player.replaceCurrentItem(with: item)
        player.play()
        startWatchdog()
        publish()
    }

    private func statusChanged(_ status: AVPlayer.TimeControlStatus) {
        // De waarde kan al achterhaald zijn tegen dat ze op de main queue aankomt.
        guard isActive, status == player.timeControlStatus else { return }
        switch status {
        case .playing:
            watchdog?.cancel()
            endBackgroundTask()
            playingSince = playingSince ?? .now
            state = .playing
            publish()
        case .waitingToPlayAtSpecifiedRate:
            guard state == .playing else { return }
            state = .connecting
            startWatchdog()
            publish()
        case .paused:
            // Alleen het systeem pauzeert buiten ons om; zelf breken we altijd af.
            if state == .playing { stop() }
        @unknown default:
            break
        }
    }

    private func startWatchdog() {
        watchdog?.cancel()
        watchdog = Task { [weak self] in
            try? await Task.sleep(for: Self.stallTimeout)
            guard !Task.isCancelled else { return }
            self?.connectionLost()
        }
    }

    private func connectionLost() {
        guard isActive else { return }
        let played = playingSince.map { -$0.timeIntervalSinceNow } ?? 0
        beginBackgroundTask()
        tearDown(keepBackgroundTask: true)
        guard let attempt = policy.next(afterPlayingFor: played) else {
            endBackgroundTask()
            state = .failed
            publish()
            return
        }
        state = .connecting
        publish()
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(attempt.delay))
            guard !Task.isCancelled, let self else { return }
            streamIndex = attempt.streamIndex
            connect()
        }
    }

    private func tearDown(keepBackgroundTask: Bool = false) {
        itemObservers.removeAll()
        reconnectTask?.cancel()
        watchdog?.cancel()
        playingSince = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        if !keepBackgroundTask { endBackgroundTask() }
    }

    /// Zonder geluid zet iOS de app op de achtergrond stil; dit geeft tijd om te herverbinden.
    private func beginBackgroundTask() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.endBackgroundTask() }
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    // MARK: - Titels en systeem

    private func received(title: String) {
        guard let station, isActive else { return }
        let new = TrackInfo(streamTitle: title, station: station)
        guard new != track else { return }
        track = new
        if let new, history.add(new, for: station.id) {
            UserDefaults.standard.set(try? JSONEncoder().encode(history), forKey: Self.historyKey)
        }
        publish()
    }

    private func publish() {
        nowPlaying.update(station: station, track: track, isPlaying: isActive, canSkip: canSkip)
        widget.update(station: station, track: track, isPlaying: isActive)
    }

    private func observeSystem() {
        let center = NotificationCenter.default
        center.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.interrupted($0) }
            .store(in: &observers)
        center.publisher(for: AVAudioSession.routeChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] note in
                // Oortjes uitgetrokken: niet door de speaker verder schallen.
                let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { self?.stop() }
            }
            .store(in: &observers)
    }

    private func interrupted(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            // Het systeem kan ons al gepauzeerd hebben voor deze melding aankomt.
            let wasActive = isActive
            stop()
            resumeAfterInterruption = wasActive
        case .ended:
            let options = AVAudioSession.InterruptionOptions(
                rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            if resumeAfterInterruption, options.contains(.shouldResume) { resume() }
            resumeAfterInterruption = false
        @unknown default:
            break
        }
    }
}

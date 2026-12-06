//
//  VQAudioPlayer.swift
//  VideoQuran
//
//  Port of ReelsAudioPlayer (Phase 1 subset). Audio resolution, downloads and per-ayah cue
//  timing are delegated to the shared AyahVideoExporter, which already handles gapless
//  (surah file + timing DB) and gapped (per-ayah file) reciters.
//

import AVFoundation
import MediaPlayer
import QuranKit
import QuranTextKit
import QuranViewFeature
import ReciterService
import SwiftUI

/// Recite-after-me gap after each ayah (Android RepeatPauseMode).
enum VQRecitePause: String, CaseIterable, Identifiable, Codable {
    case off, seconds2, seconds5, matchAyah
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: "Off"
        case .seconds2: "2s"
        case .seconds5: "5s"
        case .matchAyah: "Match Ayah"
        }
    }
}

/// Learning & Hifz Repeat session settings. Play counts: 1…25, or -1 for ∞.
struct VQLearningConfig: Equatable, Codable {
    var ayahPlays = 1
    var rangePlays = 1
    var pause: VQRecitePause = .off

    static let maxPlays = 25
    static let off = VQLearningConfig()
    var isActive: Bool { ayahPlays != 1 || rangePlays != 1 || pause != .off }

    static func label(_ plays: Int) -> String { plays == -1 ? "∞" : "\(plays)×" }

    /// Toolbar badge, e.g. "3×·∞" (Android formatLearningRepeatBadge).
    func badge(speed: Float) -> String? {
        let hasAyah = ayahPlays != 1, hasRange = rangePlays != 1
        if hasAyah && hasRange { return "\(Self.label(ayahPlays))·\(Self.label(rangePlays))" }
        if hasAyah { return Self.label(ayahPlays) }
        if hasRange { return Self.label(rangePlays) }
        if abs(speed - 1) >= 0.05 { return String(format: "%g×", speed) }
        switch pause {
        case .off: return nil
        case .seconds2: return "2s"
        case .seconds5: return "5s"
        case .matchAyah: return "Match"
        }
    }
}

@MainActor
final class VQAudioPlayer: ObservableObject {
    static let shared = VQAudioPlayer()

    enum Phase: Equatable {
        case idle
        case loading(String)
        case playing
        case paused

        var isActive: Bool { self != .idle }
        var isLoading: Bool { if case .loading = self { true } else { false } }
    }

    @Published private(set) var phase: Phase = .idle {
        didSet {
            let playing = phase == .playing
            guard playing != (oldValue == .playing) else { return }
            // Share Studio milestone tracker counts listening time.
            NotificationCenter.default.post(
                name: RecitationMilestoneTracker.audioStateNotification,
                object: nil,
                userInfo: ["playing": playing, "source": "video_quran_audio"]
            )
        }
    }
    @Published private(set) var currentAyah: AyahNumber?
    @Published private(set) var playingVerses: [AyahNumber] = []
    @Published private(set) var reciters: [AyahReciterOption] = []
    @Published private(set) var selectedReciterId: Int?
    @Published private(set) var qariName: String = ""
    @Published var errorMessage: String?
    @Published private(set) var sleepTimerEnds: Date?
    @Published var learning = VQLearningConfig.off { didSet { resetLearningCounters() } }
    @Published private(set) var ayahPlayIndex = 1
    @Published private(set) var rangePlayIndex = 1
    /// Seconds left in a recite-after-me pause.
    @Published private(set) var recitePauseRemaining: Int?
    /// Audio word being recited (word-by-word highlight), for `currentAyah`.
    @Published private(set) var activeWord: Int?

    private let exporter = AyahVideoExporter(appHost: VQConstants.appHost)
    private var player: AVPlayer?
    private var cues: [AyahAudioCue] = []
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var resumeAfterInterruption = false
    private var loadTask: Task<Void, Never>?
    private var onFinished: (() -> Void)?
    private var sleepTask: Task<Void, Never>?
    private var activeCue = 0
    private var handlingBoundary = false
    private var pauseTask: Task<Void, Never>?
    private var wordTimings: [Int: [Int: VQAyahWordTimings]] = [:]
    /// Whether word timings are loaded for the current reciter (Android playbackState.hasWordTimings).
    var hasWordTimings: Bool { !wordTimings.isEmpty }
    private var wordTask: Task<Void, Never>?

    private init() {
        configureRemoteCommands()
    }

    var selectedReciterName: String {
        reciters.first { $0.id == selectedReciterId }.map(Self.displayName) ?? "Reciter"
    }

    func reciterName(_ id: Int?) -> String {
        reciters.first { $0.id == id }.map(Self.displayName) ?? selectedReciterName
    }

    /// Android shows the plain name and a separate Gapless / Ayah by Ayah badge.
    static func displayName(_ option: AyahReciterOption) -> String {
        option.name.replacingOccurrences(of: " (gapped)", with: "")
    }

    func isPlaying(_ verse: AyahNumber) -> Bool { currentAyah == verse && phase.isActive }

    /// 0…1 position of the current ayah within the playing range.
    var rangeProgress: Double {
        guard let currentAyah, let index = playingVerses.firstIndex(of: currentAyah), !playingVerses.isEmpty else { return 0 }
        return Double(index + 1) / Double(playingVerses.count)
    }

    // MARK: - Reciters

    func loadReciters() async {
        reciters = await exporter.getAvailableReciters()
        if selectedReciterId == nil || !reciters.contains(where: { $0.id == selectedReciterId }) {
            selectedReciterId = exporter.getDefaultReciterId(from: reciters)
        }
    }

    func selectReciter(_ id: Int) {
        guard id != selectedReciterId else { return }
        selectedReciterId = id
        ReciterPreferences.shared.lastSelectedReciterId = id
        if phase.isActive, !playingVerses.isEmpty {
            let resumeFrom = currentAyah.flatMap { playingVerses.firstIndex(of: $0) } ?? 0
            play(Array(playingVerses[resumeFrom...]))
        }
    }

    /// Maps a feed `qariId` to an available reciter, falling back to the user's choice.
    func reciterId(forFeedQari qariId: Int?) -> Int? {
        guard let qariId, reciters.contains(where: { $0.id == qariId }) else { return selectedReciterId }
        return qariId
    }

    // MARK: - Playback

    /// Plays `verses`; `onFinished` runs when the range plays to its end (not on stop).
    func play(_ verses: [AyahNumber], reciterId: Int? = nil, onFinished: (() -> Void)? = nil) {
        guard !verses.isEmpty else { return }
        stop()
        self.onFinished = onFinished
        playingVerses = verses
        currentAyah = verses.first
        phase = .loading("Preparing audio…")

        let reciter = reciterId ?? selectedReciterId
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                if reciters.isEmpty { await loadReciters() }
                let segment = try await exporter.resolveAudio(for: verses, reciterId: reciter ?? selectedReciterId) { [weak self] progress in
                    guard let self, case .loading = phase else { return }
                    let percent = progress.percent.map { " \($0)%" } ?? ""
                    phase = .loading(progress.message + percent)
                }
                try Task.checkCancellation()
                let session = try await exporter.buildPreviewSession(from: segment)
                try Task.checkCancellation()
                start(session)
                loadWordTimings(for: verses, reciterId: reciter ?? selectedReciterId)
            } catch is CancellationError {
                // Superseded by another play/stop call.
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
                stop()
            }
        }
    }

    func togglePlayPause() {
        switch phase {
        case .playing: pause()
        case .paused: resume()
        case .idle, .loading: break
        }
    }

    func pause() {
        guard phase == .playing else { return }
        player?.pause()
        pauseTask?.cancel()
        pauseTask = nil
        recitePauseRemaining = nil
        phase = .paused
        updateNowPlaying()
    }

    func resume() {
        guard phase == .paused else { return }
        if let continueAfterPause {
            continueAfterPause()
            return
        }
        player?.playImmediately(atRate: VQSettings.shared.playbackSpeed)
        phase = .playing
        updateNowPlaying()
    }

    func stop() {
        onFinished = nil
        continueAfterPause = nil
        pauseTask?.cancel()
        pauseTask = nil
        recitePauseRemaining = nil
        resetLearningCounters()
        loadTask?.cancel()
        loadTask = nil
        wordTask?.cancel()
        wordTask = nil
        wordTimings = [:]
        activeWord = nil
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        if let failObserver { NotificationCenter.default.removeObserver(failObserver) }
        timeObserver = nil
        endObserver = nil
        failObserver = nil
        statusObservation = nil
        resumeAfterInterruption = false
        player?.pause()
        player = nil
        cues = []
        phase = .idle
        currentAyah = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func skip(by offset: Int) {
        guard let player, let current = currentAyah,
              let index = cues.firstIndex(where: { $0.suraNumber == current.sura.suraNumber && $0.ayahNumber == current.ayah })
        else { return }
        let target = index + offset
        guard cues.indices.contains(target) else { return }
        activeCue = target
        ayahPlayIndex = 1
        player.seek(to: CMTime(seconds: cues[target].relativeStartSec + 0.01, preferredTimescale: 600))
    }

    func applyPlaybackSpeed() {
        guard phase == .playing else { return }
        player?.rate = VQSettings.shared.playbackSpeed
    }

    /// Stops playback after `minutes`; `nil` cancels the timer.
    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        guard let minutes else {
            sleepTimerEnds = nil
            return
        }
        let end = Date().addingTimeInterval(TimeInterval(minutes * 60))
        sleepTimerEnds = end
        sleepTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled else { return }
            self?.stop()
            self?.sleepTimerEnds = nil
        }
    }

    // MARK: - Private

    private func start(_ session: AyahAudioPreviewSession) {
        try? AVAudioSession.sharedInstance().setActive(true)
        cues = session.cues
        activeCue = 0
        handlingBoundary = false
        qariName = session.qariName
        let player = AVPlayer(playerItem: session.playerItem)
        self.player = player

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.05, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated { self?.updateCurrentAyah(at: time.seconds) }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: session.playerItem,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.learning.isActive {
                    self.cueEnded(self.cues.count - 1)
                } else {
                    self.finish()
                }
            }
        }

        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: session.playerItem,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.recoverStall() }
        }
        // A player that was meant to be playing but went to `.paused` on its own (route change,
        // stall that gave up) is restarted instead of leaving the reel frozen.
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] observed, _ in
            guard observed.timeControlStatus == .paused else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { self?.recoverStall() }
            }
        }
        observeInterruptions()

        player.playImmediately(atRate: VQSettings.shared.playbackSpeed)
        phase = .playing
        updateNowPlaying()
    }

    private func recoverStall() {
        guard phase == .playing, !handlingBoundary, pauseTask == nil, let player,
              player.timeControlStatus == .paused,
              UIApplication.shared.applicationState != .background || player.currentItem != nil
        else { return }
        // Restart from a hair before the current position so the frozen ayah continues.
        let now = player.currentTime()
        player.seek(to: CMTimeSubtract(now, CMTime(seconds: 0.1, preferredTimescale: 600)))
        player.playImmediately(atRate: VQSettings.shared.playbackSpeed)
    }

    /// Calls, Siri and other apps' audio interrupt the session; pause cleanly and resume when the
    /// system says playback may continue (previously the phase stayed "playing" over a paused player).
    private func observeInterruptions() {
        guard interruptionObserver == nil else { return }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] note in
            let info = note.userInfo ?? [:]
            let type = (info[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            let options = AVAudioSession.InterruptionOptions(rawValue: info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated {
                guard let self else { return }
                switch type {
                case .began:
                    if self.phase == .playing {
                        self.resumeAfterInterruption = true
                        self.pause()
                    }
                case .ended:
                    guard self.resumeAfterInterruption, self.phase == .paused else { return }
                    self.resumeAfterInterruption = false
                    if options.contains(.shouldResume) {
                        try? AVAudioSession.sharedInstance().setActive(true)
                        self.resume()
                    }
                default:
                    break
                }
            }
        }
    }

    private func finish() {
        let finished = onFinished
        stop()
        finished?()
    }

    private func resetLearningCounters() {
        ayahPlayIndex = 1
        rangePlayIndex = 1
    }

    /// Skips the remaining recite-after-me countdown.
    func skipRecitePause() {
        guard let pauseTask else { return }
        pauseTask.cancel()
        self.pauseTask = nil
        recitePauseRemaining = nil
        continueAfterPause?()
    }

    private var continueAfterPause: (() -> Void)?

    /// Learning-mode boundary: the cue at `index` just finished playing.
    private func cueEnded(_ index: Int) {
        guard !handlingBoundary, cues.indices.contains(index), let player else { return }
        handlingBoundary = true

        // Android computeLearningAdvance.
        let repeatAyah = learning.ayahPlays == -1 || (learning.ayahPlays > 1 && ayahPlayIndex < learning.ayahPlays)
        var target: Int?
        if repeatAyah {
            target = index
            ayahPlayIndex += 1
        } else if index + 1 < cues.count {
            target = index + 1
            ayahPlayIndex = 1
        } else if learning.rangePlays == -1 || (learning.rangePlays > 1 && rangePlayIndex < learning.rangePlays) {
            target = 0
            ayahPlayIndex = 1
            rangePlayIndex += 1
        }

        guard let target else {
            handlingBoundary = false
            finish()
            return
        }

        let cue = cues[index]
        let resume = { [weak self] in
            guard let self, let player = self.player else { return }
            self.continueAfterPause = nil
            self.activeCue = target
            player.seek(to: CMTime(seconds: self.cues[target].relativeStartSec + 0.01, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                Task { @MainActor in
                    player.playImmediately(atRate: VQSettings.shared.playbackSpeed)
                    self.phase = .playing
                    self.handlingBoundary = false
                }
            }
        }

        let pauseSeconds: Double = {
            switch learning.pause {
            case .off: return 0
            case .seconds2: return 2
            case .seconds5: return 5
            case .matchAyah:
                let speed = Double(min(max(VQSettings.shared.playbackSpeed, 0.5), 2))
                return min(max(max(cue.relativeEndSec - cue.relativeStartSec, 1.5) / speed, 2), 30)
            }
        }()

        let contiguous = target == index + 1
        if pauseSeconds <= 0 {
            if contiguous {
                activeCue = target
                handlingBoundary = false
                if player.rate == 0 { player.playImmediately(atRate: VQSettings.shared.playbackSpeed) }
            } else {
                resume()
            }
            return
        }

        player.pause()
        continueAfterPause = resume
        recitePauseRemaining = Int(pauseSeconds.rounded(.up))
        pauseTask = Task { [weak self] in
            var remaining = pauseSeconds
            while remaining > 0 {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                remaining -= 0.25
                self?.recitePauseRemaining = max(1, Int(remaining.rounded(.up)))
            }
            guard let self, !Task.isCancelled else { return }
            self.pauseTask = nil
            self.recitePauseRemaining = nil
            resume()
        }
    }

    private func updateCurrentAyah(at seconds: Double) {
        defer { updateActiveWord(at: seconds) }
        if learning.isActive, !handlingBoundary, phase == .playing, cues.indices.contains(activeCue) {
            let end = activeCue + 1 < cues.count ? cues[activeCue + 1].relativeStartSec : cues[activeCue].relativeEndSec
            if activeCue + 1 < cues.count, seconds >= end - 0.04 {
                cueEnded(activeCue)
                return
            }
        }
        guard let cue = cues.last(where: { $0.relativeStartSec <= seconds + 0.05 }),
              let verse = AyahNumber(quran: VQContainer.quran, sura: cue.suraNumber, ayah: cue.ayahNumber),
              verse != currentAyah
        else { return }
        if !handlingBoundary, let index = cues.lastIndex(where: { $0.relativeStartSec <= seconds + 0.05 }) { activeCue = index }
        currentAyah = verse
        updateNowPlaying()
    }

    // MARK: - Word-by-word

    private func loadWordTimings(for verses: [AyahNumber], reciterId: Int?) {
        wordTask?.cancel()
        wordTimings = [:]
        activeWord = nil
        guard VQSettings.shared.wordHighlight,
              let reciter = reciters.first(where: { $0.id == reciterId })?.reciter,
              VQWordSync.databaseStem(reciter) != nil else { return }
        let suras = Array(Set(verses.map(\.sura.suraNumber)))
        wordTask = Task { [weak self] in
            let loaded = await Task.detached(priority: .utility) { () -> [Int: [Int: VQAyahWordTimings]] in
                guard await VQWordSync.prepare(reciter), let db = reciter.localDatabasePath?.url else { return [:] }
                return Dictionary(uniqueKeysWithValues: suras.map { ($0, VQWordSync.loadSurah(db, sura: $0)) })
            }.value
            guard !Task.isCancelled else { return }
            self?.wordTimings = loaded
        }
    }

    private func updateActiveWord(at seconds: Double) {
        var word: Int?
        if !wordTimings.isEmpty, phase == .playing, let current = currentAyah,
           let cue = cues.last(where: {
               $0.suraNumber == current.sura.suraNumber && $0.ayahNumber == current.ayah && $0.relativeStartSec <= seconds + 0.05
           }),
           let timing = wordTimings[cue.suraNumber]?[cue.ayahNumber] {
            // A leading Bismillah makes ayah 1's cue start at the top of the surah file.
            let anchorMs = cue.ayahNumber == 1 && current.sura.startsWithBesmAllah ? 0 : timing.startMs
            let positionMs = anchorMs + Int(((seconds - cue.relativeStartSec) * 1000).rounded())
            word = VQWordSync.activeWord(timing.words, positionMs: positionMs)
        }
        if word != activeWord { activeWord = word }
    }

    private func updateNowPlaying() {
        guard let currentAyah else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "\(currentAyah.sura.localizedName()) \(currentAyah.sura.suraNumber):\(currentAyah.ayah)",
            MPMediaItemPropertyArtist: qariName,
            MPMediaItemPropertyAlbumTitle: "Video Quran",
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player?.currentTime().seconds ?? 0,
            MPNowPlayingInfoPropertyPlaybackRate: phase == .playing ? 1.0 : 0.0,
        ]
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.skip(by: 1) }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.skip(by: -1) }
            return .success
        }
    }
}

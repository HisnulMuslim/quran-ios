//
//  VQVideoModeView.swift
//  VideoQuran
//
//  Port of ReelsVideoModeStage: full-screen ayah stage over an ambient video/photo/gradient
//  backdrop, with Silent (tap for next ayah) and Audio (recitation) modes.
//
//  Gestures (Android HANDOFF "Unified Gestures"): single tap toggles fullscreen; double tap
//  left/right = previous/next ayah, centre = play/pause (Audio); horizontal swipe = next/previous.
//

import QuranKit
import SwiftUI

struct VQVideoModeView: View {
    let request: VQVideoModeRequest

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @EnvironmentObject private var saved: VQSavedStore
    @StateObject private var catalog = VQTranslationCatalog.shared

    @State private var sura: Sura
    @State private var current: AyahNumber
    @State private var range: [AyahNumber]
    @State private var ayahs: [AyahNumber: VQAyah] = [:]
    @State private var audioMode = true
    @State private var fullscreen = false
    /// Like a video player: while reciting, the controls step aside after a few seconds untouched and a
    /// tap brings them back. Only an automatic hide is undone by a pause; a chosen fullscreen stays.
    @State private var autoHidden = false
    @State private var lastTouch = Date()
    /// Measured chrome, so the ayah sits between the bars that are showing (Android: measured too).
    @State private var topChromeHeight: CGFloat = 120
    @State private var panelHeight: CGFloat = 240
    /// Instant single tap: a second tap close behind undoes it and acts as the double tap.
    @State private var lastTap: (time: Date, x: CGFloat, fullscreenBefore: Bool)?
    @State private var repeatRange = false
    @State private var silentCount = 0
    @State private var media: VQBackdropMedia?
    @State private var localSheet: LocalSheet?
    @State private var recitation: VQRecitationSession?
    /// Between rounds of an item: when the next round starts (shown with a countdown), and its task.
    @State private var recitationPauseEnds: Date?
    @State private var recitationPauseTask: Task<Void, Never>?
    /// The routine just finished: its completion card is showing.
    @State private var completedRoutine: VQRecitationRoutine?
    @State private var alignment: [Int: [Int: [Int]]] = [:]
    /// Text size when the current pinch began (Android ReelsVideoModeStage pinch-to-zoom).
    @State private var pinchStartSize: Double?
    /// Hifz: the current ayah stays blurred until revealed; resets on every new ayah.
    @State private var hifzRevealed = false
    @State private var reachedEnd = false

    private enum LocalSheet: Identifiable {
        case backdrop, translations, saveTag([AyahNumber]), recitationSettings(VQRecitationSettings)
        var id: String {
            switch self {
            case .recitationSettings: "recitationSettings"
            case .backdrop: "backdrop"
            case .translations: "translations"
            case .saveTag: "saveTag"
            }
        }
    }

    init(request: VQVideoModeRequest) {
        self.request = request
        _sura = State(initialValue: request.sura)
        _current = State(initialValue: request.start)
        _range = State(initialValue: request.range)
        _recitation = State(initialValue: request.recitation)
        #if DEBUG
        // Simulator hook: VQ_SILENT=1 opens Video Mode in Silent (Hifz / tasbih dock screenshots).
        if ProcessInfo.processInfo.environment["VQ_SILENT"] == "1" { _audioMode = State(initialValue: false) }
        #endif
    }

    private var displayed: AyahNumber {
        if audioMode, player.phase.isActive, let playing = player.currentAyah, playing.sura == sura { return playing }
        return current
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                VQBackdropView(media: media, scrim: 0.3)

                stage
                    .padding(.horizontal, 26)
                    // Leave room for the top bar and control panel so long ayahs scale down instead of
                    // running under the chrome.
                    .padding(.top, fullscreen ? 56 : topChromeHeight + 8)
                    .padding(.bottom, fullscreen ? 24 : panelHeight + 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(swipeGesture)
                    .simultaneousGesture(pinchGesture)
                    .onTapGesture { location in tap(at: location.x, width: proxy.size.width) }

                VStack(spacing: 0) {
                    if fullscreen {
                        fullscreenHeader
                    } else {
                        VStack(spacing: 0) {
                            topBar
                            modeToggle.padding(.top, 10)
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topChromeHeight = $0 }
                    }
                    Spacer()
                    if !fullscreen {
                        controlPanel
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
                    }
                }
                .padding(.bottom, 8)

                if let ends = recitationPauseEnds, let recitation, recitation.steps.indices.contains(recitation.index),
                   let note = recitation.steps[recitation.index].pauseAfter.note {
                    let index = recitation.index
                    VQRecitationPauseCard(
                        icon: recitation.routine.icon, note: note,
                        countdown: { VQRecitationEngine.countdown(routine: recitation.routine, steps: recitation.steps, after: index, seconds: $0) },
                        endsAt: ends
                    ) {
                        goToRecitationStep(index + 1)
                    }
                }
                if let completedRoutine {
                    VQRecitationCompletionCard(routine: completedRoutine) { close() }
                        .transition(.opacity)
                }
            }
        }
        // Any touch counts as activity: the auto-hide countdown starts over.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in
            if Date().timeIntervalSince(lastTouch) > 0.5 { lastTouch = Date() }
        })
        .task(id: AutoHideKey(fullscreen: fullscreen, playing: player.phase == .playing, audioMode: audioMode,
                              held: controlsHeld, touch: lastTouch)) {
            guard !fullscreen, player.phase == .playing, audioMode, !controlsHeld else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation { autoHidden = true; fullscreen = true }
        }
        .onChange(of: (player.phase == .playing || player.phase.isLoading) && !controlsHeld) { _, keepHidden in
            // Paused, stopped (or a sheet/card opened) while auto-hidden: bring the controls back. Loading
            // the next ayah's audio (a skip past the range, a repeat loop, the next Before Sleep step) is
            // not a pause, so the controls stay hidden through it.
            if !keepHidden, autoHidden { withAnimation { autoHidden = false; fullscreen = false } }
        }
        .onChange(of: fullscreen) { _, isFull in if !isFull { autoHidden = false } }
        .foregroundStyle(.white)
        .statusBarHidden(fullscreen)
        .preferredColorScheme(.dark)
        .sheet(item: $localSheet) { sheet in
            Group {
                switch sheet {
                case .backdrop: VQBackdropPickerSheet()
                case .translations: VQTranslationsSheet()
                case .saveTag(let verses): VQSaveTagSheet(verses: verses)
                case .recitationSettings(.beforeSleep): VQNightCustomizeSheet()
                case .recitationSettings(.protection): VQProtectionCustomizeSheet()
                case .recitationSettings(.ruqyah): VQRuqyahSheet()
                case let .recitationSettings(.custom(id)): VQCustomRoutineSheet(routineId: id)
                }
            }
            .vqThemed()
        }
        .task { await loadSura() }
        .task(id: settings.backdrop) {
            media = await VQBackdropStore.shared.media(for: settings.backdrop, gradientIndex: sura.suraNumber)
        }
        .task(id: settings.activeTranslationId) { await loadSura() }
        .onAppear {
            if let recitation { playRecitationStep(recitation.index) } else if audioMode { startAudio(from: current) }
            VQCommunity.shared.enter()
        }
        .onDisappear { VQCommunity.shared.leave() }
        .onChange(of: displayed) { _, verse in
            hifzRevealed = false
            VQQuranDays.shared.recordSurah(verse.sura.suraNumber)
            VQCommunity.shared.recordAyahs(1)
            if !reachedEnd, let onReachEnd = request.onReachEnd, verse == request.range.last {
                reachedEnd = true
                onReachEnd()
            }
        }
        .onChange(of: player.currentAyah) { _, verse in
            if let verse, verse.sura == sura { current = verse }
        }
    }

    // MARK: - Stage

    private var isHiddenForHifz: Bool { !audioMode && settings.videoHifzBlur && !hifzRevealed }

    private func revealHifz() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.easeOut(duration: 0.25)) { hifzRevealed = true }
    }

    private var isBasmalaPlaying: Bool {
        audioMode && settings.wordHighlight && player.phase == .playing && player.currentAyah == displayed
            && player.hasWordTimings && player.activeWord == nil
    }

    @ViewBuilder
    private var stage: some View {
        if let ayah = ayahs[displayed] {
            VStack(spacing: 22) {
                if settings.effectiveDisplayMode.showsArabic, displayed.ayah == 1, sura.startsWithBesmAllah {
                    // Android ReelsVideoModeStage: Bismillah above ayah 1 (not Al-Fatihah or At-Tawbah),
                    // lit while the reciter says it (playing ayah 1, timings loaded, no word active yet).
                    Text("بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ")
                        .font(.quranArabic(settings.videoModeTextSize * 0.85, font: settings.arabicFont))
                        .foregroundStyle(isBasmalaPlaying ? hex(0xFFE082) : hex(0xEBD08A))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .animation(.easeInOut(duration: 0.25), value: isBasmalaPlaying)
                }
                if settings.effectiveDisplayMode.showsArabic {
                    if isHiddenForHifz {
                        Button { revealHifz() } label: {
                            Label("Tap to reveal", systemImage: "eye.fill")
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(hex(0x0E5A47).opacity(0.85), in: Capsule())
                                .overlay(Capsule().stroke(hex(0x80CBC4).opacity(0.65), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    Text(VQWordSync.highlighted(ayah, alignment: alignment, active: audioMode))
                        .font(.quranArabic(settings.videoModeTextSize, font: settings.arabicFont))
                        .lineSpacing(settings.videoModeTextSize * 0.5)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.4)
                        .blur(radius: isHiddenForHifz ? 12 : 0)
                        .opacity(isHiddenForHifz ? 0.14 : 1)
                        .accessibilityHidden(isHiddenForHifz)
                }
                if !settings.hideTranslationInVideo, settings.effectiveDisplayMode.showsTranslation, let translation = ayah.translation {
                    Text(translation)
                        .font(.system(size: settings.videoModeTextSize * 0.72, weight: .medium))
                        .multilineTextAlignment(.center)
                        .opacity(isHiddenForHifz ? 0.12 : 0.94)
                        .blur(radius: isHiddenForHifz ? 10 : 0)
                        .minimumScaleFactor(0.5)
                        .accessibilityHidden(isHiddenForHifz)
                }
                if !audioMode {
                    Text(silentCount > 0 ? "\(silentCount) ayahs read · Tap anywhere for next" : "Tap verse for next · Left edge for previous")
                        .font(.caption).opacity(0.6).padding(.top, 8)
                }
            }
            .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
            .id(displayed)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.35), value: displayed)
        } else {
            ProgressView().tint(.white)
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack(spacing: 8) {
            roundButton("xmark", "Exit Video Mode") { close() }
            Menu {
                ForEach(VQQuranRepository.shared.surahs) { surah in
                    Button("\(surah.number). \(surah.name)") { switchSura(surah.sura) }
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(sura.suraNumber). \(sura.vqName)").font(.subheadline.weight(.bold)).lineLimit(1)
                        Group {
                            Text("Ayah \(displayed.ayah) / \(sura.verses.count) · p. \(displayed.page.pageNumber)")
                        }
                        .font(.caption2.weight(.semibold)).foregroundStyle(vqGold)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(.black.opacity(0.45), in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))
            }
            roundButton(
                "captions.bubble", settings.hideTranslationInVideo ? "Show translation" : "Hide translation",
                highlighted: !settings.hideTranslationInVideo
            ) { settings.hideTranslationInVideo.toggle() }
            roundButton(saved.entry(containing: displayed) != nil ? "bookmark.fill" : "bookmark", "Save / Tag") {
                localSheet = .saveTag([displayed])
            }
            roundButton("arrow.up.left.and.arrow.down.right", "Fullscreen") { withAnimation { fullscreen = true } }
            roundButton("square.and.arrow.up", "Share", accent: true) {
                VQShare.present(verses: range.contains(displayed) ? range : [displayed], asVideo: true, reciterId: player.selectedReciterId)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    /// While the controls are hidden: just where you are (the routine step) and how far.
    private var fullscreenHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                if let recitation, let title = recitation.title(at: recitation.index) {
                    HStack(spacing: 5) {
                        Image(systemName: recitation.routine.icon).font(.caption2).accessibilityHidden(true)
                        Text(title).font(.footnote.weight(.semibold)).lineLimit(1)
                    }
                    .foregroundStyle(vqGold)
                } else {
                    Text("\(sura.vqName) · \(displayed.ayah) / \(sura.verses.count) · p. \(displayed.page.pageNumber)")
                        .font(.footnote.weight(.semibold)).opacity(0.8).lineLimit(1)
                }
                if audioMode {
                    ProgressView(value: Double(displayed.ayah), total: Double(max(sura.verses.count, 1)))
                        .tint(hex(0x25A180)).frame(height: 2.5)
                }
            }
            Spacer()
            Button { withAnimation { fullscreen = false } } label: {
                Image(systemName: "arrow.down.right.and.arrow.up.left").padding(8)
            }
            .accessibilityLabel("Show controls")
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    private var modeToggle: some View {
        HStack(spacing: 0) {
            modeButton("Silent", "speaker.slash.fill", selected: !audioMode) { setAudioMode(false) }
            modeButton("Audio", "speaker.wave.2.fill", selected: audioMode) { setAudioMode(true) }
        }
        .padding(3)
        .background(.black.opacity(0.5), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.15), lineWidth: 1))
    }

    private func modeButton(_ title: String, _ icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(selected ? hex(0x0E5A47) : .clear, in: Capsule())
                .foregroundStyle(selected ? .white : .white.opacity(0.7))
        }
        .buttonStyle(.plain)
    }

    /// Android SilentFocusTasbihDock: ‹ Prev · ayah ring (next, or reveal in Hifz) · Hifz eye.
    private var silentDock: some View {
        let awaitingReveal = isHiddenForHifz
        let total = sura.verses.count
        let canGoNext = displayed.ayah < total
        return HStack(spacing: 22) {
            panelIcon("backward.end.fill", "Previous ayah") { step(-1) }
                .disabled(displayed.ayah <= 1)
                .opacity(displayed.ayah <= 1 ? 0.35 : 1)
            Button { awaitingReveal ? revealHifz() : step(1) } label: {
                ZStack {
                    Circle().fill(hex(0x121817).opacity(0.72))
                    Circle().stroke(.white.opacity(0.16), lineWidth: 3.2)
                    Circle().trim(from: 0, to: Double(displayed.ayah) / Double(max(total, 1)))
                        .stroke(awaitingReveal ? hex(0xEBD08A) : hex(0x25A180), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.22), value: displayed.ayah)
                    if awaitingReveal {
                        VStack(spacing: 1) {
                            Image(systemName: "eye.fill").font(.system(size: 14))
                            Text("REVEAL").font(.system(size: 8, weight: .bold)).tracking(0.4)
                        }
                        .foregroundStyle(hex(0xEBD08A))
                    } else {
                        VStack(spacing: 0) {
                            Text("\(displayed.ayah)").font(.system(size: 15, weight: .bold)).monospacedDigit()
                            Text("/ \(total)").font(.system(size: 9, weight: .semibold)).opacity(0.72)
                        }
                    }
                }
                .frame(width: 56, height: 56)
            }
            .buttonStyle(.plain)
            .disabled(!awaitingReveal && !canGoNext)
            .accessibilityLabel(awaitingReveal ? "Tap to reveal" : "Next ayah, \(displayed.ayah) of \(total)")
            Button {
                settings.videoHifzBlur.toggle()
                hifzRevealed = false
            } label: {
                Image(systemName: settings.videoHifzBlur ? "eye.fill" : "eye.slash")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(settings.videoHifzBlur ? hex(0xFFE082) : .white.opacity(0.88))
                    .frame(width: 44, height: 44)
                    .background(settings.videoHifzBlur ? hex(0x0E5A47).opacity(0.88) : .white.opacity(0.08), in: Circle())
                    .overlay(Circle().stroke(settings.videoHifzBlur ? hex(0x80CBC4).opacity(0.75) : .white.opacity(0.2), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hifz")
            .accessibilityValue(settings.videoHifzBlur ? "On" : "Off")
        }
    }

    private var controlPanel: some View {
        VStack(spacing: 12) {
            if !audioMode {
                silentDock
                Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
            }
            if audioMode {
                // A routine shows its step here, in place of the range, so nothing covers the ayah.
                if let recitation, let title = recitation.title(at: recitation.index) {
                    recitationChip(title, session: recitation)
                } else {
                    Text(rangeLabel)
                        .font(.caption.weight(.bold)).monospacedDigit()
                        .foregroundStyle(vqGold)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(.black.opacity(0.4), in: Capsule())
                        .overlay(Capsule().stroke(vqGold.opacity(0.35), lineWidth: 1))
                }
                HStack {
                    panelIcon("repeat", repeatRange ? "Repeat on" : "Repeat", highlighted: repeatRange) {
                        repeatRange.toggle()
                        startAudio(from: repeatRange ? (range.first ?? current) : current)
                    }
                    Spacer()
                    panelIcon("backward.end.fill", "Previous ayah") { step(-1) }
                    Spacer()
                    Button { togglePlay() } label: {
                        Group {
                            if case .loading = player.phase {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: player.phase == .playing ? "pause.fill" : "play.fill").font(.title2)
                            }
                        }
                        .frame(width: 58, height: 58)
                        .background(hex(0x0E5A47), in: Circle())
                        .overlay(Circle().stroke(vqGold.opacity(0.7), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(player.phase == .playing ? "Pause" : "Play")
                    Spacer()
                    panelIcon("forward.end.fill", "Next ayah") { step(1) }
                    Spacer()
                    sleepMenu
                }
                .padding(.horizontal, 18)
                Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
            }
            HStack(alignment: .top) {
                Menu {
                    ForEach(player.reciters, id: \.id) { option in
                        Button {
                            player.selectReciter(option.id)
                        } label: {
                            Label(VQAudioPlayer.displayName(option), systemImage: option.id == player.selectedReciterId ? "checkmark" : "person.wave.2")
                        }
                    }
                } label: {
                    panelLabel("person.wave.2.fill", player.selectedReciterName)
                }
                .accessibilityLabel("Select Reciter")
                Button { localSheet = .translations } label: {
                    panelLabel("character.bubble", catalog.item(withId: settings.activeTranslationId)?.languageCode.uppercased() ?? "AR")
                }
                .accessibilityLabel("Change translation")
                Button { localSheet = .backdrop } label: { panelLabel("photo.on.rectangle", "Background") }
                    .accessibilityLabel("Video & Photo Background")
                VStack(spacing: 4) {
                    HStack(spacing: 10) {
                        Button { settings.videoModeTextSize = max(VQSettings.videoTextSizeRange.lowerBound, settings.videoModeTextSize - 2) } label: { Image(systemName: "minus") }
                            .accessibilityLabel("Decrease text size")
                        Text("\(Int(settings.videoModeTextSize))").font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(vqGold).fixedSize()
                        Button { settings.videoModeTextSize = min(VQSettings.videoTextSizeRange.upperBound, settings.videoModeTextSize + 2) } label: { Image(systemName: "plus") }
                            .accessibilityLabel("Increase text size")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(.white.opacity(0.1), in: Capsule())
                    .fixedSize()
                    Text("Size").font(.caption2.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.12), lineWidth: 1))
        .padding(.horizontal, 12)
    }

    private var sleepMenu: some View {
        Menu {
            ForEach([5, 10, 15, 30, 45, 60], id: \.self) { minutes in
                Button("\(minutes) min") { player.setSleepTimer(minutes: minutes) }
            }
            if player.sleepTimerEnds != nil {
                Button("Turn off", role: .destructive) { player.setSleepTimer(minutes: nil) }
            }
        } label: {
            Image(systemName: player.sleepTimerEnds == nil ? "moon" : "moon.fill")
                .font(.title3)
                .foregroundStyle(player.sleepTimerEnds == nil ? .white : vqGold)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Sleep timer")
    }

    private var rangeLabel: String {
        let source = repeatRange ? range : (player.playingVerses.isEmpty ? range : player.playingVerses)
        guard let first = source.first, let last = source.last else { return "" }
        return "\(first.ayah)–\(last.ayah)"
    }

    private func roundButton(_ icon: String, _ label: String, highlighted: Bool = false, accent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 40, height: 40)
                .background(accent ? hex(0x1C9C7B) : highlighted ? hex(0x2E5E57) : Color.black.opacity(0.45), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func panelIcon(_ icon: String, _ label: String, highlighted: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.title3).foregroundStyle(highlighted ? vqGold : .white).frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func panelLabel(_ icon: String, _ title: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.title3).foregroundStyle(hex(0x6FD3B8))
            Text(title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Behaviour

    private func loadSura() async {
        let suraNumber = sura.suraNumber
        Task.detached(priority: .utility) {
            let loaded = VQWordSync.loadAlignment(sura: suraNumber)
            await MainActor.run { if sura.suraNumber == suraNumber { alignment = loaded } }
        }
        let loaded = (try? await VQQuranRepository.shared.ayahs(of: sura, translationId: settings.activeTranslationId)) ?? []
        ayahs = Dictionary(uniqueKeysWithValues: loaded.map { ($0.number, $0) })
    }

    private func startAudio(from verse: AyahNumber) {
        guard audioMode else { return }
        recitation = nil // the user chose something else; stop following the routine
        if repeatRange, !range.isEmpty {
            player.play(range, onFinished: { startAudio(from: range.first ?? verse) })
        } else {
            player.play(verse.array(to: sura.lastVerse))
        }
    }

    // MARK: Recitation routine playlist

    private func playRecitationStep(_ index: Int) {
        guard let recitation, index < recitation.steps.count else { return }
        let verses = recitation.steps[index].segment.verses
        guard let first = verses.first else { return }
        recitation.index = index
        let suraChanged = first.sura != sura
        sura = first.sura
        current = first
        range = verses
        audioMode = true
        if suraChanged { Task { await loadSura() } }
        player.play(verses, onFinished: { recitationStepFinished(index) })
    }

    private func recitationStepFinished(_ index: Int) {
        guard let session = recitation, session.index == index else { return }
        let next = index + 1
        let pause = TimeInterval(session.steps[index].pauseAfter.seconds)
        guard pause > 0 else {
            if next < session.steps.count { playRecitationStep(next) } else { finishRecitation() }
            return
        }
        recitationPauseEnds = Date().addingTimeInterval(pause)
        recitationPauseTask?.cancel()
        recitationPauseTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(pause))
            guard !Task.isCancelled, recitation === session, session.index == index else { return }
            recitationPauseEnds = nil
            if next < session.steps.count { playRecitationStep(next) } else { finishRecitation() }
        }
    }

    private func cancelRecitationPause() {
        recitationPauseTask?.cancel()
        recitationPauseTask = nil
        recitationPauseEnds = nil
    }

    /// Next / Previous / Continue: jump to a step of the list now (past the last one finishes).
    private func goToRecitationStep(_ index: Int) {
        cancelRecitationPause()
        guard let recitation else { return }
        if index >= recitation.steps.count { finishRecitation() } else { playRecitationStep(max(0, index)) }
    }

    /// The last step ended: let the routine record it, then a quiet completion card (Done closes Video Mode).
    private func finishRecitation() {
        cancelRecitationPause()
        guard let session = recitation else { return }
        session.onComplete()
        recitation = nil
        player.stop()
        withAnimation { completedRoutine = session.routine }
    }

    /// In a routine, Next / Previous move ayah by ayah inside the step and on to the next or previous
    /// step at its edge, never out of the list (Android MushafPageReaderScreen nightSegment).
    private func stepRecitation(_ offset: Int, in session: VQRecitationSession) {
        let index = session.index
        let verses = session.steps[index].segment.verses
        cancelRecitationPause()
        let target = offset > 0 ? displayed.next : displayed.previous
        guard let target, verses.contains(displayed), verses.contains(target) else {
            goToRecitationStep(index + (offset > 0 ? 1 : -1))
            return
        }
        current = target
        if player.phase.isActive, player.playingVerses.contains(target) {
            player.skip(by: offset)
        } else {
            player.play(Array(verses.drop { $0 != target }), onFinished: { recitationStepFinished(index) })
        }
    }

    /// Tapping it opens the routine's settings (Before Sleep: what to recite, when, the reminder).
    @ViewBuilder
    private func recitationChip(_ title: String, session: VQRecitationSession) -> some View {
        let label = HStack(spacing: 6) {
            Image(systemName: session.routine.icon).font(.caption2).foregroundStyle(vqGold).accessibilityHidden(true)
            Text(title).font(.caption.weight(.bold)).foregroundStyle(vqGold).lineLimit(1).minimumScaleFactor(0.8)
            if session.settingsSheet != nil {
                Image(systemName: "slider.horizontal.3").font(.caption2).foregroundStyle(vqGold).accessibilityHidden(true)
            }
        }
        Group {
            if let settings = session.settingsSheet {
                Button { localSheet = .recitationSettings(settings) } label: { label }
                    .buttonStyle(.plain)
                    .accessibilityHint("\(session.routine.name) settings")
            } else {
                label
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 5)
        .background(.black.opacity(0.4), in: Capsule())
        .overlay(Capsule().stroke(vqGold.opacity(0.35), lineWidth: 1))
    }

    private func togglePlay() {
        if let recitation, player.phase == .idle {
            // In Before Sleep, Play continues the list instead of leaving it.
            goToRecitationStep(recitationPauseEnds != nil ? recitation.index + 1 : recitation.index)
        } else if player.phase == .idle {
            startAudio(from: current)
        } else {
            player.togglePlayPause()
        }
    }

    private func setAudioMode(_ enabled: Bool) {
        audioMode = enabled
        if enabled {
            startAudio(from: current)
        } else {
            player.stop()
            silentCount = 0
        }
    }

    private func step(_ offset: Int) {
        if let recitation, audioMode {
            stepRecitation(offset, in: recitation)
            return
        }
        let target = offset > 0 ? displayed.next : displayed.previous
        guard let target, target.sura == sura else { return }
        current = target
        if audioMode, player.phase.isActive {
            if player.playingVerses.contains(target) { player.skip(by: offset) } else { startAudio(from: target) }
        } else if !audioMode, offset > 0 {
            silentCount += 1
        }
    }

    /// Acts on the first tap at once (SwiftUI's double-tap recognizer would hold every single tap for
    /// ~0.3 s); a second tap close behind undoes the toggle and acts as the double tap.
    private func tap(at x: CGFloat, width: CGFloat) {
        if !audioMode { singleTap(at: x, width: width); return }
        if let last = lastTap, Date().timeIntervalSince(last.time) < 0.3, abs(last.x - x) < 100 {
            lastTap = nil
            withAnimation { fullscreen = last.fullscreenBefore }
            doubleTap(at: x, width: width)
            return
        }
        lastTap = (Date(), x, fullscreen)
        singleTap(at: x, width: width)
    }

    private var controlsHeld: Bool {
        localSheet != nil || recitationPauseEnds != nil || completedRoutine != nil
    }

    private struct AutoHideKey: Equatable {
        let fullscreen: Bool, playing: Bool, audioMode: Bool, held: Bool, touch: Date
    }

    private func singleTap(at x: CGFloat, width: CGFloat) {
        if !audioMode {
            // Android resolveSilentFocusTapAction: reveal first in Hifz, left 28% = previous.
            if isHiddenForHifz { revealHifz() } else { step(x < width * 0.28 ? -1 : 1) }
            return
        }
        withAnimation { fullscreen.toggle() }
    }

    private func doubleTap(at x: CGFloat, width: CGFloat) {
        if x < width / 3 {
            step(-1)
        } else if x > width * 2 / 3 {
            step(1)
        } else if audioMode {
            togglePlay()
        }
    }

    /// Pinch scales the Arabic text continuously, clamped like Android (18…64).
    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = pinchStartSize ?? settings.videoModeTextSize
                if pinchStartSize == nil { pinchStartSize = start }
                let range = VQSettings.videoTextSizeRange
                let target = (start * min(max(value.magnification, 0.35), 3.6)).rounded()
                let clamped = min(max(target, range.lowerBound), range.upperBound)
                if clamped != settings.videoModeTextSize { settings.videoModeTextSize = clamped }
            }
            .onEnded { _ in pinchStartSize = nil }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 40).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) else { return }
            // Arabic reading order: swipe right-to-left = next.
            step(value.translation.width < 0 ? 1 : -1)
        }
    }

    private func switchSura(_ newSura: Sura) {
        player.stop()
        sura = newSura
        current = newSura.firstVerse
        range = [newSura.firstVerse]
        Task {
            await loadSura()
            if audioMode { startAudio(from: newSura.firstVerse) }
        }
    }

    private func close() {
        cancelRecitationPause()
        recitation = nil
        player.stop()
        player.setSleepTimer(minutes: nil)
        dismiss()
    }
}

//
//  VQForYouView.swift
//  VideoQuran
//
//  Port of PreviewTabScreen ("For You"): a vertical full-screen pager of curated verses, each
//  over its own ambient video, auto-reciting with 1× Next / 3× Next / ∞ Loop behaviour.
//

import QuranKit
import SwiftUI

struct VQForYouView: View {
    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @EnvironmentObject private var router: VQRouter
    @StateObject private var feed = VQDailyVerseFeed.shared

    @State private var topic: VQFeedTopic = .all
    @State private var activeId: String?
    @State private var loopsDone = 0
    /// Set while auto-advance moves to the next reel, so the mid-ayah hint only follows user swipes.
    @State private var autoAdvancing = false
    private static var midAyahHintShownThisLaunch = false
    private static let midAyahHintKey = "vq.feedMidAyahHintShownAt"

    /// Android injectedLaunchEntry: a pushed reel that is not in the feed, pinned first (All only).
    @State private var injected: VQVerseEntry?

    private var entries: [VQVerseEntry] {
        let list = feed.previewEntries(topic: topic)
        guard topic == .all, let injected, Self.index(of: injected, in: list) == nil else { return list }
        return [injected] + list
    }

    /// Android ForYouReelsCatalog.findEntryIndex: same surah and ayah range.
    private static func index(of target: VQVerseEntry, in list: [VQVerseEntry]) -> Int? {
        list.firstIndex { $0.sura == target.sura && $0.startAyah == target.startAyah && $0.endAyah == target.endAyah }
    }

    /// Android PreviewTabScreen pendingLaunchTarget: switch to All, then scroll to (or pin) the reel.
    private func consumeLaunch() {
        guard let target = router.forYouLaunch else { return }
        router.forYouLaunch = nil
        topic = .all
        let list = feed.previewEntries(topic: .all)
        if let index = Self.index(of: target, in: list) {
            activeId = list[index].id
        } else {
            injected = target
            activeId = target.id
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        VQForYouPage(entry: entry, index: index, isActive: activeId == entry.id)
                            .containerRelativeFrame([.horizontal, .vertical])
                            .id(entry.id)
                    }
                }
                .scrollTargetLayout()
            }
            // View-aligned snapping + a top anchor keep each reel flush with the screen after both
            // swipes and auto-advance (`.paging` with a minimal-scroll position could stop between reels).
            .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
            .scrollPosition(id: $activeId, anchor: .top)
            .scrollIndicators(.hidden)
            .ignoresSafeArea(edges: .top)
            // A pinned (pushed) reel is prepended: start a fresh pager on it instead of shifting
            // the current one, which would leave it between reels.
            .id(injected?.id ?? "feed")

            topBar
        }
        .preferredColorScheme(.dark)
        .onAppear {
            consumeLaunch()
            if activeId == nil { activeId = entries.first?.id }
            playActive()
        }
        .onChange(of: router.forYouLaunch) { _, launch in
            if launch != nil { consumeLaunch() }
        }
        .onDisappear { player.stop() }
        .onChange(of: activeId) { _, _ in
            if !autoAdvancing, player.phase == .playing, !settings.feedMuted, player.rangeProgress < 0.96 {
                showMidAyahHintIfEligible()
            }
            autoAdvancing = false
            loopsDone = 0
            playActive()
        }
        .onChange(of: topic) { _, _ in activeId = entries.first?.id }
        .onChange(of: settings.feedMuted) { _, muted in
            if muted { player.stop() } else { playActive() }
        }
        .onChange(of: settings.feedReciterId) { _, _ in playActive() }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(VQFeedTopic.allCases) { item in
                    Button { topic = item } label: {
                        Label(item.title, systemImage: topic == item ? "checkmark" : "")
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(topic.title).font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(.black.opacity(0.45), in: Capsule())
            }
            Spacer()
            Button { settings.feedLoopMode = settings.feedLoopMode.next } label: {
                HStack(spacing: 6) {
                    Capsule().fill(.white.opacity(0.35)).frame(width: 22, height: 12)
                        .overlay(alignment: settings.feedLoopMode == .once ? .leading : .trailing) {
                            Circle().fill(.white).frame(width: 10).padding(1)
                        }
                    Text(loopLabel).font(.footnote.weight(.semibold)).monospacedDigit()
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(.black.opacity(0.45), in: Capsule())
            }
            .accessibilityLabel("Auto-next")
            circle("character.bubble", settings.hideTranslationInFeed ? "Show translation" : "Hide translation", highlighted: !settings.hideTranslationInFeed) {
                settings.hideTranslationInFeed.toggle()
            }
            circle(settings.feedMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", settings.feedMuted ? "Unmute audio" : "Mute audio") {
                settings.feedMuted.toggle()
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    private var loopLabel: String {
        if settings.feedLoopMode == .three, loopsDone > 0 { return "3× (\(loopsDone)/3)" }
        return settings.feedLoopMode.title
    }

    private func circle(_ icon: String, _ label: String, highlighted: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(highlighted ? vqGold : .white)
                .frame(width: 36, height: 36)
                .background(.black.opacity(0.45), in: Circle())
                .overlay(Circle().stroke(highlighted ? vqGold.opacity(0.7) : .clear, lineWidth: 1.2))
        }
        .accessibilityLabel(label)
    }

    // MARK: - Playback

    private func playActive() {
        guard !settings.feedMuted, router.tab == .forYou,
              let entry = entries.first(where: { $0.id == activeId }) else { return }
        let verses = VQQuranRepository.shared.verses(sura: entry.sura, from: entry.startAyah, to: entry.endAyah)
        player.play(verses, reciterId: reciterId(for: entry)) { finished(entry) }
    }

    private func reciterId(for entry: VQVerseEntry) -> Int? {
        settings.feedReciterId ?? player.reciterId(forFeedQari: entry.qariId)
    }

    private func finished(_ entry: VQVerseEntry) {
        guard entry.id == activeId else { return }
        loopsDone += 1
        switch settings.feedLoopMode {
        case .infinite:
            playActive()
        case .three where loopsDone < 3:
            playActive()
        case .once, .three:
            advance()
        }
    }

    private func advance() {
        guard let index = entries.firstIndex(where: { $0.id == activeId }), index + 1 < entries.count else { return }
        autoAdvancing = true
        withAnimation { activeId = entries[index + 1].id }
    }

    /// Android consumePreviewMidAyahSwipeHintIfEligible: at most once per launch and per 24 h.
    private func showMidAyahHintIfEligible() {
        guard !Self.midAyahHintShownThisLaunch else { return }
        Self.midAyahHintShownThisLaunch = true
        let defaults = UserDefaults.standard
        let last = defaults.double(forKey: Self.midAyahHintKey)
        let now = Date().timeIntervalSince1970
        guard last == 0 || now - last >= 24 * 60 * 60 else { return }
        defaults.set(now, forKey: Self.midAyahHintKey)
        router.showToast("It is better to let the ayah finish")
    }
}

private struct VQForYouPage: View {
    let entry: VQVerseEntry
    let index: Int
    let isActive: Bool

    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var saved: VQSavedStore
    @State private var ayahs: [VQAyah] = []
    @State private var media: VQBackdropMedia?
    @State private var alignment: [Int: [Int: [Int]]] = [:]

    private var verses: [AyahNumber] {
        VQQuranRepository.shared.verses(sura: entry.sura, from: entry.startAyah, to: entry.endAyah)
    }

    private var shownAyah: VQAyah? {
        if isActive, let current = player.currentAyah, let match = ayahs.first(where: { $0.number == current }) { return match }
        return ayahs.first
    }

    var body: some View {
        ZStack {
            if isActive || media != nil {
                VQBackdropView(media: media, scrim: 0.32)
            } else {
                VQPalette.gradient(index).ignoresSafeArea()
            }

            if let ayah = shownAyah {
                VStack(spacing: 16) {
                    Text(VQWordSync.highlighted(ayah, alignment: alignment, active: isActive))
                        .font(.quranArabic(24, font: settings.arabicFont))
                        .lineSpacing(14)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.45)
                    if !settings.hideTranslationInFeed, settings.effectiveDisplayMode.showsTranslation, let translation = ayah.translation {
                        Capsule().fill(vqGold.opacity(0.8)).frame(width: 40, height: 2)
                        Text(translation)
                            .font(.system(size: 17, weight: .medium))
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.5)
                    }
                    Text("\(ayah.number.sura.suraNumber):\(ayah.number.ayah)")
                        .font(.caption.weight(.bold)).foregroundStyle(vqGold)
                }
                .shadow(color: .black.opacity(0.5), radius: 8, y: 2)
                .padding(.horizontal, 26)
                .id(ayah.number)
                .transition(.opacity)
            } else {
                ProgressView().tint(.white)
            }

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("\(VQSurahNames.english(entry.sura)) • \(entry.reference)")
                            .font(.subheadline.weight(.bold)).foregroundStyle(vqGold)
                        Text(VQSurahNames.arabic(entry.sura)).font(.custom(.arabic, size: 15)).opacity(0.85)
                    }
                    reciterPill
                }
                Spacer()
                sideActions
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
            .frame(maxHeight: .infinity, alignment: .bottom)

            if isActive, player.phase == .paused {
                // Android "Calm Pause Overlay".
                HStack(spacing: 8) {
                    HStack(spacing: 3) {
                        Capsule().frame(width: 3.5, height: 13)
                        Capsule().frame(width: 3.5, height: 13)
                    }
                    .foregroundStyle(hex(0xEBD08A))
                    Text("Paused • Tap card to resume").font(.footnote.weight(.medium))
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(.black.opacity(0.65), in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.28), lineWidth: 1))
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            if isActive {
                VStack {
                    Spacer()
                    GeometryReader { proxy in
                        Rectangle().fill(vqGold)
                            .frame(width: proxy.size.width * player.rangeProgress, height: 2.5)
                            .animation(.linear(duration: 0.3), value: player.rangeProgress)
                    }
                    .frame(height: 2.5)
                }
            }
        }
        .foregroundStyle(.white)
        .contentShape(Rectangle())
        .onTapGesture {
            // Tap the card to pause or resume the recitation (Android PreviewTabScreen).
            guard isActive else { return }
            if player.phase == .playing { player.pause() } else if player.phase == .paused { player.resume() }
        }
        .accessibilityAction(named: player.phase == .paused ? "Resume" : "Pause") {
            if player.phase == .playing { player.pause() } else if player.phase == .paused { player.resume() }
        }
        .animation(.easeInOut(duration: 0.2), value: player.phase == .paused)
        .animation(.easeInOut(duration: 0.3), value: shownAyah?.number)
        .task(id: "\(entry.id)-\(settings.activeTranslationId ?? -1)") {
            ayahs = (try? await VQQuranRepository.shared.ayahs(verses, translationId: settings.activeTranslationId)) ?? []
        }
        .task(id: entry.sura) {
            let sura = entry.sura
            alignment = await Task.detached(priority: .utility) { VQWordSync.loadAlignment(sura: sura) }.value
        }
        .task(id: isActive) {
            guard isActive, media == nil else { return }
            media = await VQBackdropStore.shared.media(forBackgroundId: entry.backgroundId, fallbackIndex: index)
        }
    }

    private var reciterPill: some View {
        let auto = settings.feedReciterId == nil
        let name = player.reciterName(auto ? player.reciterId(forFeedQari: entry.qariId) : settings.feedReciterId)
        return Menu {
            Button { settings.feedReciterId = nil } label: {
                Label("Auto — Selects each reel’s reciter automatically", systemImage: auto ? "checkmark" : "sparkles")
            }
            ForEach(player.reciters, id: \.id) { option in
                Button { settings.feedReciterId = option.id } label: {
                    Label(VQAudioPlayer.displayName(option), systemImage: !auto && settings.feedReciterId == option.id ? "checkmark" : "person.wave.2")
                }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "waveform").font(.caption.weight(.bold))
                Text(name).font(.footnote.weight(.semibold)).lineLimit(1)
                if auto {
                    Text("Auto").font(.caption2.weight(.bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(vqGold.opacity(0.25), in: Capsule())
                        .foregroundStyle(vqGold)
                }
                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.black.opacity(0.5), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.15), lineWidth: 1))
        }
        .accessibilityLabel("Select Reciter")
    }

    private var sideActions: some View {
        VStack(spacing: 14) {
            side("square.and.arrow.up", "Share", accent: true) {
                VQShare.present(verses: verses, asVideo: true, reciterId: player.reciterId(forFeedQari: entry.qariId), backgroundId: entry.backgroundId)
            }
            side("pencil", "Edit") {
                VQShare.present(verses: verses, asVideo: true, reciterId: player.reciterId(forFeedQari: entry.qariId), backgroundId: entry.backgroundId)
            }
            side(saved.isSaved(verses) ? "bookmark.fill" : "bookmark", saved.isSaved(verses) ? "Saved" : "Save") {
                router.sheet = .saveTag(verses)
            }
            side("book", "Read") {
                player.stop()
                router.openReader(sura: entry.sura, ayah: entry.startAyah, select: true)
            }
        }
    }

    private func side(_ icon: String, _ title: String, accent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 46, height: 46)
                    .background(accent ? hex(0x1C9C7B) : Color.black.opacity(0.5), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
                Text(title).font(.caption2.weight(.semibold))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

//
//  VQReaderView.swift
//  VideoQuran
//
//  Port of MushafPageReaderScreen + ReelsReaderPager: a right-to-left pager over the 604 Madani
//  pages, each page listing its ayahs (Arabic + translation). Tap toggles immersive mode,
//  long-press selects ayahs, and the bottom bar plays, opens Video Mode, or shares.
//

import NoorUI
import QuranKit
import SwiftUI
import UIKit

struct VQReaderView: View {
    let target: VQReaderTarget

    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @EnvironmentObject private var saved: VQSavedStore
    @StateObject private var catalog = VQTranslationCatalog.shared
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    @State private var page: Int
    @State private var chromeVisible = true
    @State private var selectionStart: AyahNumber?
    @State private var selectionEnd: AyahNumber?
    @State private var footnote: String?
    @State private var pageAyahs: [Int: [VQAyah]] = [:]
    @State private var showLearning = false
    @ObservedObject private var khatmah = VQKhatmahStore.shared
    /// Android dismissedKhatmahEndPage / completedKhatmahBannerBlock.
    @State private var dismissedKhatmahEndPage: Int?
    @State private var completedKhatmahBlock: VQKhatmahBlock?
    /// When the reader reached the next block's last page, and whether its last ayah was recited:
    /// leaving after a real read (not a peek) counts the page, which no forward swipe ever will.
    @State private var heardBlockEnd = false
    /// Reading time on the block's last page: paused while a sheet covers it or the app is not active.
    private let blockDwell = VQBlockDwell()
    @Environment(\.scenePhase) private var scenePhase
    private static let blockEndDwell: TimeInterval = 20

    init(target: VQReaderTarget) {
        self.target = target
        _page = State(initialValue: target.page)
        _selectionStart = State(initialValue: target.highlight)
    }

    /// Chrome palette that follows the reading theme rather than the app theme.
    private var chrome: VQColors {
        colors.isDark ? (settings.darkStyle == .smokedEspresso ? .smokedEspresso : .obsidianEmerald) : .light
    }

    private var colors: VQReaderColors { VQReaderColors.resolve(settings.readingTheme, dark: settings.darkStyle == .smokedEspresso ? .smokedEspresso : .obsidianEmerald) }
    private var pageInfo: Page? { VQQuranRepository.shared.page(page) }
    private var pageFirstVerse: AyahNumber? { pageInfo?.firstVerse }

    private var selectedVerses: [AyahNumber] {
        guard let start = selectionStart else { return [] }
        let end = selectionEnd ?? start
        return start <= end ? start.array(to: end) : end.array(to: start)
    }

    var body: some View {
        ZStack {
            colors.canvas.ignoresSafeArea()
            TabView(selection: $page) {
                ForEach(1 ... VQQuranRepository.pageCount, id: \.self) { number in
                    VQReaderPage(
                        pageNumber: number,
                        colors: colors,
                        selection: Set(selectedVerses),
                        onTap: { withAnimation(.easeInOut(duration: 0.2)) { chromeVisible.toggle() } },
                        onLongPress: longPress,
                        onFootnote: { footnote = $0 },
                        onLoaded: { pageAyahs[number] = $0 }
                    )
                    .environment(\.layoutDirection, .leftToRight)
                    .tag(number)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .environment(\.layoutDirection, .rightToLeft)
            .ignoresSafeArea(edges: chromeVisible ? [] : [.top, .bottom])
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if chromeVisible { header.transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if chromeVisible {
                bottomBar.transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let info = pageInfo {
                Text("Page \(info.pageNumber) • Juz \(info.startJuz.juzNumber)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(colors.text)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(colors.bar.opacity(0.92), in: Capsule())
                    .padding(.bottom, 8)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .statusBarHidden(!chromeVisible)
        .preferredColorScheme(colors.isDark ? .dark : .light)
        .onAppear {
            settings.lastReadPage = page
            trackBlockEnd(page)
            VQCommunity.shared.enter()
        }
        .onDisappear {
            completeBlockOnLeave()
            VQCommunity.shared.leave()
        }
        .onChange(of: page) { oldPage, newPage in
            settings.lastReadPage = newPage
            // Turning forward finishes a page: its ayahs count towards "Together today".
            if newPage == oldPage + 1 {
                VQCommunity.shared.recordAyahs(VQQuranRepository.shared.page(oldPage)?.verses.count ?? 0)
            }
            VQKhatmahStore.shared.recordPageTransition(from: oldPage, to: newPage)
            trackBlockEnd(newPage)
        }
        .onChange(of: coveredByOverlay) { _, _ in syncBlockDwell() }
        .onChange(of: khatmahNextBlock?.endPage) { _, _ in trackBlockEnd(page) }
        .onChange(of: scenePhase) { _, phase in
            // Home button or app switcher: the reader is no longer on screen.
            if phase == .background { completeBlockOnLeave() } else { syncBlockDwell() }
        }
        .onChange(of: player.currentAyah) { oldVerse, newVerse in
            guard let block = khatmahNextBlock, page == block.endPage, let oldVerse,
                  oldVerse == VQQuranRepository.shared.page(block.endPage)?.lastVerse, newVerse != oldVerse else { return }
            heardBlockEnd = true
            // Recitation ended on the block's last ayah: the block is read.
            if newVerse == nil { finish(block) }
        }
        .onChange(of: player.currentAyah) { _, verse in
            guard let verse, player.phase.isActive else { return }
            let versePage = verse.page.pageNumber
            if versePage != page { withAnimation { page = versePage } }
        }
        .sheet(isPresented: $showLearning) {
            if let anchor = selectionStart ?? player.currentAyah ?? pageFirstVerse {
                VQLearningRepeatSheet(
                    anchor: anchor,
                    range: selectedVerses,
                    pageVerses: pageInfo?.verses ?? []
                ) { range in
                    player.play(range)
                }
                .vqThemed()
            }
        }
        .alert("Footnote", isPresented: Binding(get: { footnote != nil }, set: { if !$0 { footnote = nil } })) {
            Button("Close", role: .cancel) {}
        } message: {
            Text(footnote ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: {
                Image(systemName: "arrow.left").font(.system(size: 19, weight: .semibold)).frame(width: 40, height: 40)
            }
            .accessibilityLabel("Back")
            Button { router.sheet = .jump(pageFirstVerse) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(titleText).font(.headline)
                        Image(systemName: "chevron.down").font(.caption.weight(.bold))
                    }
                    Text(subtitleText).font(.caption).foregroundStyle(colors.secondary)
                }
            }
            .accessibilityLabel("Jump to Surah")
            Spacer()
            headerIcon("arrowshape.turn.up.right", "Jump to Ayah") { router.sheet = .jump(selectionStart ?? pageFirstVerse) }
            headerIcon("character.bubble", "Quran Translations") { router.sheet = .translations }
            headerIcon("slider.horizontal.3", "Reader & Reciter Settings") { router.sheet = .settings(.reading, readerTitle: true) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(colors.text)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(colors.bar.ignoresSafeArea(edges: .top))
    }

    private var titleText: String {
        guard let first = pageFirstVerse else { return "" }
        return "\(first.sura.suraNumber). \(first.sura.vqName)"
    }

    private var subtitleText: String {
        guard let info = pageInfo else { return "" }
        let language = settings.effectiveDisplayMode == .arabic
            ? "Arabic Only"
            : catalog.item(withId: settings.activeTranslationId).map { $0.languageEnglish ?? $0.languageTitle } ?? "Arabic Only"
        return "Page \(info.pageNumber) • Juz \(info.startJuz.juzNumber) • \(language)"
    }

    private func headerIcon(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(width: 40, height: 40)
        }
        .accessibilityLabel(label)
    }

    // MARK: - Bottom bar

    private var playTarget: AyahNumber? { selectionStart ?? pageFirstVerse }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            khatmahRow
            if !selectedVerses.isEmpty { selectionRow }
            VQLearningStatus(color: colors.text)
            HStack(spacing: 8) {
                playButton
                barButton(icon: "play.rectangle", title: "Video", label: "Video Mode") { openVideoMode() }
                VQReciterMenu(textColor: colors.text, background: colors.isDark ? chrome.pillBg : hex(0xF1EDE2))
                Button { showLearning = true } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "repeat")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(player.learning.isActive ? (colors.isDark ? hex(0x6FD3B8) : vq.accent) : colors.text)
                            .frame(width: 42, height: 40)
                            .background(colors.isDark ? chrome.pillBg : hex(0xF1EDE2), in: RoundedRectangle(cornerRadius: 10))
                        if let badge = player.learning.badge(speed: settings.playbackSpeed) {
                            Text(badge).font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(vqGold, in: Capsule())
                                .foregroundStyle(.black)
                                .offset(x: 4, y: -5)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Learning & Hifz Repeat")
                if player.phase.isActive {
                    squareButton("stop.fill", "Stop") { player.stop() }
                }
                if selectedVerses.isEmpty, let first = pageFirstVerse {
                    squareButton(saved.entry(containing: first) != nil ? "bookmark.fill" : "bookmark", "Save / Tag") {
                        router.sheet = .saveTag([first])
                    }
                }
            }
            HStack(spacing: 10) {
                VQPill(action: { share(asVideo: false) }) { Label("Share as Image", systemImage: "photo") }
                VQPill(filled: true, action: { share(asVideo: true) }) { Label("Share as Video", systemImage: "film") }
            }
            .environment(\.vq, chrome)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(colors.bar.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(colors.secondary.opacity(0.15)).frame(height: 0.5) }
    }

    // MARK: Khatmah block (Android reader "Finish block" row)

    private var khatmahNextBlock: VQKhatmahBlock? {
        guard let day = khatmah.today(), !day.plan.isPaused else { return nil }
        return day.nextPending
    }

    private func blockName(_ block: VQKhatmahBlock) -> String { block.shortName }

    /// Today's pending block that holds `page`, for the "Fajr · page 2 of 4" label.
    private func pendingBlock(containing page: Int) -> VQKhatmahBlock? {
        guard let day = khatmah.today(), !day.plan.isPaused else { return nil }
        return day.blocks.first { !$0.isCompleted && $0.contains(page: page) }
    }

    /// The done banner hides again if the user taps Undo.
    private func isStillCompleted(_ block: VQKhatmahBlock) -> Bool {
        khatmah.today()?.blocks.first { $0.id == block.id }?.isCompleted ?? false
    }

    private func trackBlockEnd(_ page: Int) {
        if khatmahNextBlock?.endPage == page {
            syncBlockDwell()
        } else {
            blockDwell.reset()
            heardBlockEnd = false
        }
    }

    /// Any sheet, the Learning panel or Video Mode covers the page.
    private var coveredByOverlay: Bool { showLearning || router.sheet != nil || router.videoMode != nil }

    private var dwellRunning: Bool {
        khatmahNextBlock?.endPage == page && scenePhase == .active && !coveredByOverlay
    }

    private func syncBlockDwell() { blockDwell.sync(running: dwellRunning) }

    private func finish(_ block: VQKhatmahBlock) {
        khatmah.markDone(block, offerUndo: true)
        withAnimation { completedKhatmahBlock = block }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    /// Leaving the reader (or the app) on the block's last page after reading it (≥ 20 s of reading,
    /// or its last ayah was recited) counts the block. A quick peek, or a dismissed Finish row,
    /// leaves it pending. A sheet on top only pauses the clock: nothing is decided yet.
    private func completeBlockOnLeave() {
        blockDwell.sync(running: false)
        guard !coveredByOverlay else { return }
        guard let block = khatmahNextBlock, page == block.endPage, dismissedKhatmahEndPage != block.endPage else { return }
        guard heardBlockEnd || blockDwell.total >= Self.blockEndDwell else { return }
        blockDwell.reset()
        heardBlockEnd = false
        khatmah.markDone(block, offerUndo: true)
    }

    @ViewBuilder
    private var khatmahRow: some View {
        let accent = colors.isDark ? hex(0x6FD3B8) : vq.accent
        if let done = completedKhatmahBlock, isStillCompleted(done) {
            HStack(spacing: 8) {
                Text("\(blockName(done)) completed!")
                    .font(.footnote.weight(.bold)).foregroundStyle(accent).lineLimit(1)
                Spacer(minLength: 4)
                Button("Share Reflection") {
                    completedKhatmahBlock = nil
                    if let last = VQQuranRepository.shared.page(done.endPage)?.lastVerse {
                        VQShare.present(verses: [last], asVideo: true)
                    }
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(colors.text)
                if let next = khatmahNextBlock {
                    Button("Next Block") {
                        completedKhatmahBlock = nil
                        withAnimation { page = next.resumePage }
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(hex(0x0E5A47))
                }
                Button { completedKhatmahBlock = nil } label: { Image(systemName: "xmark").font(.caption.weight(.semibold)) }
                    .foregroundStyle(colors.secondary)
                    .accessibilityLabel("Dismiss")
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else if let block = khatmahNextBlock, page == block.endPage, dismissedKhatmahEndPage != block.endPage {
            HStack(spacing: 8) {
                Button { finish(block) } label: {
                    Label("Finish \(blockName(block)) (\(block.pagesLabel))", systemImage: "checkmark")
                        .font(.footnote.weight(.bold)).lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(hex(0x0E5A47))
                Button { dismissedKhatmahEndPage = block.endPage } label: { Image(systemName: "xmark").font(.caption.weight(.semibold)) }
                    .foregroundStyle(colors.secondary)
                    .accessibilityLabel("Dismiss")
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else if let block = pendingBlock(containing: page) {
            // Pages inside a block: a quiet position label, no button (forward swipes count them).
            HStack(spacing: 6) {
                Image(systemName: "book.closed").font(.caption2.weight(.semibold))
                Text("\(blockName(block)) · page \(page - block.startPage + 1) of \(block.pageCount)")
                    .font(.caption.weight(.semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(colors.secondary)
            .accessibilityElement(children: .combine)
        }
    }

    private var selectionRow: some View {
        HStack(spacing: 4) {
            Text(selectionLabel).font(.subheadline.weight(.semibold)).foregroundStyle(colors.text)
            Spacer()
            iconOnly(saved.isSaved(selectedVerses) ? "bookmark.fill" : "bookmark", "Save / Tag") {
                router.sheet = .saveTag(selectedVerses)
            }
            iconOnly("doc.on.doc", "Copy") {
                let ayahs = selectedVerses.compactMap { verse in pageAyahs[verse.page.pageNumber]?.first { $0.number == verse } }
                if ayahs.count == selectedVerses.count {
                    VQShare.copy(ayahs)
                } else {
                    Task {
                        let loaded = (try? await VQQuranRepository.shared.ayahs(selectedVerses, translationId: settings.activeTranslationId)) ?? []
                        VQShare.copy(loaded)
                    }
                }
            }
            iconOnly("xmark", "Clear selection") { clearSelection() }
        }
    }

    private var selectionLabel: String {
        guard let first = selectedVerses.first, let last = selectedVerses.last else { return "" }
        let count = selectedVerses.count
        let range = first == last ? "\(first.sura.suraNumber):\(first.ayah)" : "\(first.sura.suraNumber):\(first.ayah)–\(last.ayah)"
        return "Selected \(range) • \(count == 1 ? "1 ayah" : "\(count) ayahs")"
    }

    private var playButton: some View {
        let active = player.phase.isActive
        let title: String = {
            if active, let current = player.currentAyah {
                if case .loading = player.phase { return "Loading…" }
                return "\(current.sura.suraNumber):\(current.ayah)"
            }
            guard let target = playTarget else { return "Play" }
            return "Play \(target.sura.suraNumber):\(target.ayah)"
        }()
        let icon = player.phase == .playing ? "pause.fill" : "play.fill"
        return barButton(icon: icon, title: title, label: active ? "Pause" : "Play", emphasized: true) {
            if active { player.togglePlayPause() } else { startPlayback() }
        }
    }

    private func barButton(icon: String, title: String, label: String, emphasized: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13, weight: .bold))
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).monospacedDigit()
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .foregroundStyle(colors.text)
            .background(colors.isDark ? chrome.pillBg : hex(0xF1EDE2), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(emphasized ? colors.secondary.opacity(0.6) : colors.secondary.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func squareButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(colors.text)
                .frame(width: 42, height: 40)
                .background(colors.isDark ? chrome.pillBg : hex(0xF1EDE2), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.secondary.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func iconOnly(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 17, weight: .medium)).foregroundStyle(colors.text).frame(width: 40, height: 36)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Actions

    /// Long-press selects; a long-press on another ayah of the same surah extends the range,
    /// and a long-press inside the selection clears it.
    private func longPress(_ verse: AyahNumber) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.easeInOut(duration: 0.15)) {
            chromeVisible = true
            if selectedVerses.contains(verse) {
                clearSelection()
            } else if let start = selectionStart, start.sura == verse.sura {
                selectionEnd = verse
            } else {
                selectionStart = verse
                selectionEnd = nil
            }
        }
    }

    private func clearSelection() {
        selectionStart = nil
        selectionEnd = nil
    }

    private func startPlayback() {
        if player.learning.isActive, let start = playTarget {
            player.play(selectedVerses.count > 1 ? selectedVerses : [start])
        } else if selectedVerses.count > 1 {
            player.play(selectedVerses)
        } else if let start = playTarget {
            player.play(start.array(to: start.sura.lastVerse))
        }
    }

    private func openVideoMode() {
        guard let start = selectionStart ?? player.currentAyah ?? pageFirstVerse else { return }
        player.stop()
        router.openVideoMode(VQVideoModeRequest(start: selectedVerses.first ?? start, range: selectedVerses.isEmpty ? nil : selectedVerses))
    }

    private func share(asVideo: Bool) {
        let verses: [AyahNumber] = selectedVerses.isEmpty ? (pageFirstVerse.map { [$0] } ?? []) : selectedVerses
        VQShare.present(verses: verses, asVideo: asVideo)
    }
}

// MARK: - Page

private struct VQReaderPage: View {
    let pageNumber: Int
    let colors: VQReaderColors
    let selection: Set<AyahNumber>
    let onTap: () -> Void
    let onLongPress: (AyahNumber) -> Void
    let onFootnote: (String) -> Void
    let onLoaded: ([VQAyah]) -> Void

    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @State private var ayahs: [VQAyah] = []
    @State private var failed = false
    @State private var pinchBase: CGFloat = 1

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if settings.effectiveDisplayMode == .arabic {
                    VQContinuousArabicPage(
                        pageNumber: pageNumber,
                        ayahs: ayahs,
                        colors: colors,
                        selection: selection,
                        playing: player.phase.isActive ? player.currentAyah : nil,
                        onTapAyah: onLongPress
                    )
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onTap)
                } else {
                LazyVStack(spacing: settings.ayahLayout == .cards ? 10 : 0) {
                    ForEach(Array(ayahs.enumerated()), id: \.element.id) { index, ayah in
                        if ayah.number.ayah == 1 {
                            VQSurahBanner(sura: ayah.number.sura, colors: colors)
                        }
                        VQAyahRow(
                            ayah: ayah,
                            index: index,
                            colors: colors,
                            isSelected: selection.contains(ayah.number),
                            isPlaying: player.isPlaying(ayah.number),
                            onFootnote: onFootnote
                        )
                        .id(ayah.number)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: onTap)
                        .onLongPressGesture(minimumDuration: 0.45) { onLongPress(ayah.number) }
                    }
                }
                .padding(.horizontal, settings.ayahLayout == .cards ? 12 : 0)
                .padding(.bottom, 24)
                }
            }
            .overlay {
                if ayahs.isEmpty {
                    if failed {
                        Text("Could not load this page.").foregroundStyle(colors.secondary)
                    } else {
                        ProgressView()
                    }
                }
            }
            .simultaneousGesture(pinchGesture)
            .onChange(of: player.currentAyah) { _, verse in
                guard let verse, verse.page.pageNumber == pageNumber else { return }
                withAnimation { proxy.scrollTo(verse, anchor: .center) }
            }
            .onAppear {
                if let first = selection.min(), first.page.pageNumber == pageNumber {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { proxy.scrollTo(first, anchor: .top) }
                }
            }
        }
        .task(id: settings.activeTranslationId) {
            do {
                ayahs = try await VQQuranRepository.shared.ayahs(onPage: pageNumber, translationId: settings.activeTranslationId)
                onLoaded(ayahs)
            } catch {
                failed = true
            }
        }
    }
}

extension VQReaderPage {
    /// Pinch to resize the reader text (Kannada Quran ContentTranslationView): every ~8% of pinch
    /// steps the Arabic and translation sizes one notch, with a haptic tick.
    fileprivate var pinchGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let ratio = value.magnification / pinchBase
                if ratio >= 1.08 {
                    pinchBase = value.magnification
                    stepTextSize(1)
                } else if ratio <= 0.92 {
                    pinchBase = value.magnification
                    stepTextSize(-1)
                }
            }
            .onEnded { _ in pinchBase = 1 }
    }

    private func stepTextSize(_ direction: Double) {
        let arabic = VQSettings.arabicSizeRange, translation = VQSettings.translationSizeRange
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.easeInOut(duration: 0.16)) {
            settings.arabicFontSize = min(max(settings.arabicFontSize + 2 * direction, arabic.lowerBound), arabic.upperBound)
            settings.translationFontSize = min(max(settings.translationFontSize + direction, translation.lowerBound), translation.upperBound)
        }
    }
}

/// Arabic-only page (Android TranslationView "onlyArabic"): each surah's ayahs flow as one
/// centered paragraph with inline end markers. Page 1, and a short page 2, are framed as a
/// frontispiece with the banner inside and a footer ornament.
private struct VQContinuousArabicPage: View {
    let pageNumber: Int
    let ayahs: [VQAyah]
    let colors: VQReaderColors
    let selection: Set<AyahNumber>
    let playing: AyahNumber?
    let onTapAyah: (AyahNumber) -> Void

    @EnvironmentObject private var settings: VQSettings

    private var isFrontispiece: Bool { pageNumber == 1 || (pageNumber == 2 && ayahs.count <= 7) }
    private var frameColor: Color { colors.isDark ? hex(0x80CBC4) : hex(0xA67C52) }

    private var groups: [(sura: Sura, ayahs: [VQAyah])] {
        var result: [(sura: Sura, ayahs: [VQAyah])] = []
        for ayah in ayahs {
            if let last = result.last, last.sura == ayah.number.sura {
                result[result.count - 1].ayahs.append(ayah)
            } else {
                result.append((ayah.number.sura, [ayah]))
            }
        }
        return result
    }

    var body: some View {
        Group {
            if isFrontispiece {
                content
                    .padding(14)
                    .overlay {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14).stroke(frameColor.opacity(0.35), lineWidth: 1.5)
                            RoundedRectangle(cornerRadius: 10).stroke(frameColor.opacity(0.6), lineWidth: 1.5).padding(5)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 12)
            } else {
                content.padding(.bottom, 24)
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "vqayah", let verse = ayahs.first(where: { "\($0.number.sura.suraNumber)-\($0.number.ayah)" == url.host() })?.number else {
                return .discarded
            }
            onTapAyah(verse)
            return .handled
        })
    }

    private var content: some View {
        VStack(spacing: 0) {
            ForEach(groups, id: \.sura) { group in
                if group.ayahs.first?.number.ayah == 1 || isFrontispiece {
                    VQSurahBanner(sura: group.sura, colors: colors, showsBesmAllah: group.ayahs.first?.number.ayah == 1)
                }
                Text(paragraph(group.ayahs))
                    .font(.quranArabic(settings.arabicFontSize, font: settings.arabicFont))
                    .lineSpacing(settings.arabicFontSize * 0.45)
                    .multilineTextAlignment(.center)
                    .tint(colors.text)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }
            if isFrontispiece {
                HStack(spacing: 12) {
                    Rectangle().fill(frameColor.opacity(0.35)).frame(height: 1)
                    Image(systemName: "seal").font(.system(size: 15)).foregroundStyle(frameColor.opacity(0.8))
                    Rectangle().fill(frameColor.opacity(0.35)).frame(height: 1)
                }
                .padding(.horizontal, 28)
                .padding(.top, 14)
                .padding(.bottom, 6)
            }
        }
    }

    private func paragraph(_ group: [VQAyah]) -> AttributedString {
        var result = AttributedString()
        for ayah in group {
            var run = AttributedString(ayah.arabicWithMarker)
            run.foregroundColor = colors.text
            run.link = URL(string: "vqayah://\(ayah.number.sura.suraNumber)-\(ayah.number.ayah)")
            if ayah.number == playing {
                run.backgroundColor = colors.accent.opacity(0.22)
            } else if selection.contains(ayah.number) {
                run.backgroundColor = colors.accent.opacity(0.14)
            }
            result.append(run)
            result.append(AttributedString(" "))
        }
        return result
    }
}

/// Ornamental surah frame (Android translationview header): wings + `Surah X` + `Makki • N Ayahs`.
struct VQSurahBanner: View {
    let sura: Sura
    let colors: VQReaderColors
    var showsBesmAllah = true

    @EnvironmentObject private var settings: VQSettings

    private var frameColor: Color { colors.isDark ? vqBannerTeal : hex(0x0E4A38) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                wing.scaleEffect(x: -1, y: 1)
                Spacer(minLength: 4)
                VStack(spacing: 2) {
                    Text("Surah \(sura.vqName)").font(.headline).foregroundStyle(frameColor)
                    Text("\(sura.isMakki ? "Makki" : "Madani") • \(sura.verses.count) Ayahs")
                        .font(.caption).foregroundStyle(frameColor.opacity(0.8))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .layoutPriority(1)
                Spacer(minLength: 4)
                wing
            }
            .frame(height: 54)
            .padding(.horizontal, 4)
            .overlay(Rectangle().stroke(frameColor, lineWidth: 1.5))
            .padding(.horizontal, 12)

            if showsBesmAllah, sura.startsWithBesmAllah {
                Text(VQContainer.quran.arabicBesmAllah)
                    .font(.quranArabic(settings.arabicFontSize, font: settings.arabicFont))
                    .foregroundStyle(colors.text)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    private var wing: some View {
        NoorImage.suraHeaderWing.image
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(frameColor)
            .frame(height: 46)
    }
}

/// One ayah: Arabic with its end marker, then translation with tappable footnote numbers.
struct VQAyahRow: View {
    let ayah: VQAyah
    let index: Int
    let colors: VQReaderColors
    let isSelected: Bool
    let isPlaying: Bool
    let onFootnote: (String) -> Void

    @EnvironmentObject private var settings: VQSettings

    private var mode: VQDisplayMode { settings.effectiveDisplayMode }
    private var layout: VQAyahLayout { settings.ayahLayout }

    var body: some View {
        HStack(spacing: 0) {
            if layout == .leftBar {
                Rectangle().fill(colors.accent.opacity(isSelected || isPlaying ? 0.9 : 0.35)).frame(width: 3)
                    .padding(.vertical, 12)
            }
            VStack(spacing: 12) {
                if mode.showsArabic {
                    Text(ayah.arabicWithMarker)
                        .font(.quranArabic(settings.arabicFontSize, font: settings.arabicFont))
                        .foregroundStyle(colors.text)
                        .lineSpacing(settings.arabicFontSize * 0.45)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                if mode.showsTranslation, !ayah.segments.isEmpty {
                    Text(translationText)
                        .font(.system(size: settings.translationFontSize))
                        .foregroundStyle(colors.text.opacity(0.92))
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.openURL, OpenURLAction { url in
                            guard url.scheme == "vqfoot", let number = Int(url.host ?? "") else { return .systemAction }
                            if case .footnote(_, let note)? = ayah.segments.first(where: {
                                if case .footnote(let n, _) = $0 { return n == number }
                                return false
                            }) {
                                onFootnote(note)
                            }
                            return .handled
                        })
                }
            }
            .padding(.horizontal, layout == .cards ? 14 : 16)
            .padding(.vertical, 14)
        }
        .background(background)
        .overlay(alignment: .bottom) {
            if layout == .divider {
                Rectangle().fill(colors.secondary.opacity(0.18)).frame(height: 1)
            }
        }
    }

    @ViewBuilder
    private var background: some View {
        let highlight: Color? = isSelected ? colors.accent.opacity(colors.isDark ? 0.16 : 0.1)
            : isPlaying ? colors.accent.opacity(colors.isDark ? 0.10 : 0.06) : nil
        switch layout {
        case .cards:
            RoundedRectangle(cornerRadius: 14).fill(highlight ?? colors.band)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.secondary.opacity(0.15), lineWidth: 1))
        case .bands:
            Rectangle().fill(highlight ?? (index.isMultiple(of: 2) ? Color.clear : colors.band))
        case .divider, .leftBar:
            Rectangle().fill(highlight ?? .clear)
        }
    }

    private var translationText: AttributedString {
        var result = AttributedString()
        for segment in ayah.segments {
            switch segment {
            case .text(let text):
                result += AttributedString(text)
            case .footnote(let number, _):
                var marker = AttributedString("\(number)")
                marker.baselineOffset = settings.translationFontSize * 0.4
                marker.font = .system(size: settings.translationFontSize * 0.65, weight: .semibold)
                marker.foregroundColor = colors.isDark ? vqBannerTeal : hex(0x0E7A5F)
                marker.link = URL(string: "vqfoot://\(number)")
                result += marker
            }
        }
        return result
    }
}

/// Reciter dropdown (Android "Select Reciter" chip) with Gapless / Ayah by Ayah badges.
struct VQReciterMenu: View {
    var textColor: Color
    var background: Color
    var includeAuto = false
    var autoSelected = false
    var onAuto: (() -> Void)?
    var onSelect: ((Int) -> Void)?

    @EnvironmentObject private var player: VQAudioPlayer

    var body: some View {
        Menu {
            if includeAuto {
                Button { onAuto?() } label: {
                    Label("Auto — Selects each reel’s reciter automatically", systemImage: autoSelected ? "checkmark" : "sparkles")
                }
            }
            ForEach(player.reciters, id: \.id) { option in
                Button {
                    if let onSelect { onSelect(option.id) } else { player.selectReciter(option.id) }
                } label: {
                    let selected = !autoSelected && option.id == player.selectedReciterId
                    Label(
                        "\(VQAudioPlayer.displayName(option)) · \(option.isGapped ? "Ayah by Ayah" : "Gapless")",
                        systemImage: selected ? "checkmark" : "person.wave.2"
                    )
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(player.selectedReciterName).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .foregroundStyle(textColor)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(textColor.opacity(0.18), lineWidth: 1))
        }
        .accessibilityLabel("Select Reciter")
        .task { if player.reciters.isEmpty { await player.loadReciters() } }
    }
}

/// Keeps the edge swipe-back gesture working while the reader hides the navigation bar.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

/// Time spent on a plan block's last page while it is visible and nothing covers it (VQReaderView).
@MainActor
final class VQBlockDwell {
    private var accumulated: TimeInterval = 0
    private var startedAt: Date?

    var total: TimeInterval { accumulated + (startedAt.map { Date().timeIntervalSince($0) } ?? 0) }

    func sync(running: Bool) {
        if running {
            if startedAt == nil { startedAt = Date() }
        } else if let start = startedAt {
            accumulated += Date().timeIntervalSince(start)
            startedAt = nil
        }
    }

    func reset() {
        accumulated = 0
        startedAt = nil
    }
}

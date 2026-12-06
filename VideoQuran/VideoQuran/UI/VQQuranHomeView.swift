//
//  VQQuranHomeView.swift
//  VideoQuran
//
//  Port of ReelsIndexShell / ReelsSurahsIndexContent / DailyVerseCard / ReelsSearchResultsContent.
//  One view, two tabs: Today (the home cards) and Quran (the Juz'-grouped surah index).
//

import QuranKit
import SwiftUI

struct VQQuranHomeView: View {
    /// `.home` shows the cards, `.quran` the surah index.
    let mode: VQTab
    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var settings: VQSettings
    @StateObject private var feed = VQDailyVerseFeed.shared
    @StateObject private var catalog = VQTranslationCatalog.shared
    @ObservedObject private var khatmah = VQKhatmahStore.shared
    @ObservedObject private var night = VQNightRecitation.shared
    @ObservedObject private var friday = VQFriday.shared
    @ObservedObject private var saved = VQSavedStore.shared
    @State private var clock = Date()
    @Environment(\.vq) private var vq

    @State private var query = ""
    @State private var results: [VQSearchResult] = []
    @State private var searchRunning = false

    private let sections: [VQJuzSection] = VQJuzSection.all()
    private var nightKey: String? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["VQ_NIGHT_DEMO"] == "1", night.isEnabled { return VQKhatmahEngine.dateKey() }
        #endif
        return night.visibleNightKey(now: clock)
    }

    /// With a plan active, the page last read outside it (Al-Kahf on Friday, say) gets its own
    /// Continue row; reading inside the plan resumes from the plan card.
    private var continueElsewherePage: Int? {
        guard settings.hasLastRead, let plan = khatmah.activePlan, !plan.justCompletedKhatmah else { return nil }
        let page = settings.lastReadPage
        return abs(page - plan.currentPage) > 1 ? page : nil
    }

    private var fridayKey: String? { friday.visibleFridayKey(now: clock) }

    private func fridaySection(_ key: String) -> some View {
        Section {
            VQFridayCard(fridayKey: key)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    private func nightSection(_ key: String) -> some View {
        Section {
            VQNightRecitationCard(nightKey: key)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    private var isQuerying: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private var path: Binding<[VQReaderTarget]> { mode == .quran ? $router.quranPath : $router.homePath }

    var body: some View {
        NavigationStack(path: path) {
            List {
                if isQuerying {
                    searchContent
                } else if mode == .quran {
                    surahIndex
                } else {
                    // Before Sleep is time-bound, so while it is pending it comes first.
                    if let nightKey, !night.isDone(nightKey: nightKey) { nightSection(nightKey) }
                    if let fridayKey, !friday.isDone(fridayKey) { fridaySection(fridayKey) }
                    if khatmah.activePlan != nil {
                        Section {
                            VQKhatmahHomeCard()
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                        if let page = continueElsewherePage {
                            Section {
                                NavigationLink(value: VQReaderTarget(page: page)) {
                                    VQContinueReadingRow(page: page)
                                }
                                .listRowBackground(vq.card)
                            }
                        }
                    } else if settings.hasLastRead {
                        Section {
                            NavigationLink(value: VQReaderTarget(page: settings.lastReadPage)) {
                                VQContinueReadingRow(page: settings.lastReadPage)
                            }
                            .listRowBackground(vq.card)
                        } footer: {
                            VQCommunityLine()
                        }
                    }
                    Section {
                        VQReadQuranCard()
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    Section {
                        Button { router.openPrayerTimes() } label: {
                            HStack {
                                VQPrayerTimesHomeRow()
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                                    .foregroundStyle(vq.textSecondary).accessibilityHidden(true)
                            }
                        }
                        .listRowBackground(vq.card)
                    }
                    Section {
                        Button { router.sheet = .journal } label: {
                            VQJourneyHomeRow(showWeek: khatmah.activePlan == nil)
                        }
                        .listRowBackground(vq.card)
                    }
                    if !saved.items.isEmpty {
                        Section {
                            Button { router.sheet = .saved } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Saved & Tags").font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                                        Text(saved.items.count == 1 ? "1 saved verse" : "\(saved.items.count) saved verses")
                                            .font(.caption).foregroundStyle(vq.textSecondary)
                                    }
                                } icon: {
                                    Image(systemName: "bookmark.fill").foregroundStyle(vq.isDark ? vq.textPrimary : vq.accent)
                                }
                            }
                            .listRowBackground(vq.card)
                        }
                    }
                    // Done tonight: a single line below the reading cards.
                    if let nightKey, night.isDone(nightKey: nightKey) { nightSection(nightKey) }
                    if let fridayKey, friday.isDone(fridayKey) { fridaySection(fridayKey) }
                    if let entry = feed.todaysVerse {
                        Section {
                            VQDailyVerseCard(entry: entry, label: feed.todaysLabel)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle(mode == .quran ? "Quran" : "Video Quran")
            .searchable(text: $query, prompt: "Search Surah, word, or 2:255…")
            .autocorrectionDisabled()
            .searchSuggestions {
                if !isQuerying {
                    VQSearchSuggestions(query: $query)
                }
            }
            .task(id: query) { await runSearch() }
            .onAppear { VQCommunity.shared.refreshIfStale() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                VQCommunity.shared.refreshIfStale()
            }
            .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { clock = $0 }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { router.sheet = .saved } label: { Image(systemName: "bookmark") }
                        .accessibilityLabel("Saved & Tags")
                    Button { router.sheet = .translations } label: {
                        Text(languageCode).font(.footnote.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(vq.pillBg, in: Capsule())
                    }
                    .accessibilityLabel("Quran Translations")
                    Button { router.sheet = .settings(.general, readerTitle: false) } label: { Image(systemName: "slider.horizontal.3") }
                        .accessibilityLabel("Settings")
                    VQMoreMenu()
                }
            }
            .navigationDestination(for: VQReaderTarget.self) { target in
                VQReaderView(target: target)
            }
            .navigationDestination(isPresented: mode == .home ? $router.showPrayerTimes : .constant(false)) {
                VQPrayerTimesPage()
            }
        }
    }

    @ViewBuilder
    private var surahIndex: some View {
        ForEach(sections) { section in
            Section {
                ForEach(section.surahs) { surah in
                    NavigationLink(value: VQReaderTarget(page: surah.sura.page.pageNumber)) {
                        VQSurahRow(surah: surah)
                    }
                    .listRowBackground(vq.card)
                }
            } header: {
                VQJuzHeader(section: section)
            }
        }
    }

    private var languageCode: String {
        catalog.item(withId: settings.activeTranslationId)?.languageCode.uppercased() ?? "AR"
    }

    // MARK: - Search

    @ViewBuilder
    private var searchContent: some View {
        if results.isEmpty, !searchRunning {
            ContentUnavailableView("No matching Surahs or Ayahs found", systemImage: "magnifyingglass")
                .listRowBackground(Color.clear)
        } else {
            let surahs = results.compactMap { if case .surah(let s) = $0 { s } else { nil } }
            let verses = results.compactMap { if case .verse(let v, let snippet) = $0 { (v, snippet) } else { nil } }
            if !surahs.isEmpty {
                Section("Surahs") {
                    ForEach(surahs) { surah in
                        NavigationLink(value: VQReaderTarget(page: surah.sura.page.pageNumber)) { VQSurahRow(surah: surah) }
                            .listRowBackground(vq.card)
                    }
                }
            }
            if !verses.isEmpty {
                Section(verses.count >= 50 ? "Matching Ayahs · 50+" : "Matching Ayahs · \(verses.count)") {
                    ForEach(verses, id: \.0) { verse, snippet in
                        NavigationLink(value: VQReaderTarget(verse: verse, select: true)) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verse.vqReference).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                                if !snippet.isEmpty {
                                    Text(highlighted(snippet)).font(.footnote).foregroundStyle(vq.textSecondary).lineLimit(3)
                                }
                            }
                        }
                        .listRowBackground(vq.card)
                    }
                }
            }
        }
    }

    private func highlighted(_ snippet: String) -> AttributedString {
        var text = AttributedString(snippet)
        let needle = query.trimmingCharacters(in: .whitespaces)
        if let range = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) {
            text[range].foregroundColor = vq.isDark ? hex(0x6FD3B8) : vq.accent
            text[range].font = .footnote.weight(.bold)
        }
        return text
    }

    private func runSearch() async {
        guard isQuerying else { results = []; return }
        searchRunning = true
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        let found = await VQSearchEngine.shared.search(query, translationId: settings.activeTranslationId)
        guard !Task.isCancelled else { return }
        results = found
        searchRunning = false
    }
}

// MARK: - Search suggestions

/// Android search empty state: hint, topic chips and "Quick Picks & Popular Topics".
struct VQSearchSuggestions: View {
    @Binding var query: String
    @EnvironmentObject private var router: VQRouter
    @Environment(\.dismissSearch) private var dismissSearch
    @Environment(\.vq) private var vq

    struct QuickPick: Identifiable {
        let title: String
        let subtitle: String
        let sura: Int
        let ayah: Int
        let arabic: String
        var id: String { "\(sura):\(ayah)" }
    }

    static let topics = ["2:255", "94:5", "Mercy", "Patience", "Forgiveness", "Paradise"]
    static let quickPicks = [
        QuickPick(title: "Al-Fatihah", subtitle: "1:1–7 • The Opening", sura: 1, ayah: 1, arabic: "بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ"),
        QuickPick(title: "Ayat al-Kursi", subtitle: "2:255 • Al-Baqarah", sura: 2, ayah: 255, arabic: "ٱللَّهُ لَا إِلَـٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ"),
        QuickPick(title: "Al-Kahf Opening", subtitle: "18:1–10 • Friday Reminder", sura: 18, ayah: 1, arabic: "ٱلْحَمْدُ لِلَّهِ ٱلَّذِى أَنزَلَ عَلَىٰ عَبْدِهِ ٱلْكِتَـٰبَ"),
        QuickPick(title: "Ar-Rahman", subtitle: "55:1–13 • Most Merciful", sura: 55, ayah: 1, arabic: "ٱلرَّحْمَـٰنُ ۝ عَلَّمَ ٱلْقُرْءَانَ"),
        QuickPick(title: "Al-Ikhlas", subtitle: "112:1–4 • Pure Tawheed", sura: 112, ayah: 1, arabic: "قُلْ هُوَ ٱللَّهُ أَحَدٌ ۝ ٱللَّهُ ٱلصَّمَدُ"),
    ]

    var body: some View {
        Text("Type an Ayah reference (e.g. 2:255), word, or Surah name")
            .font(.footnote).foregroundStyle(vq.textSecondary)
        Section("Quick Picks & Popular Topics") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.topics, id: \.self) { topic in
                        Button(topic) { query = topic }
                            .font(.footnote.weight(.semibold))
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                    }
                }
            }
            ForEach(Self.quickPicks) { pick in
                Button {
                    guard let verse = VQQuranRepository.shared.verse(sura: pick.sura, ayah: pick.ayah) else { return }
                    dismissSearch()
                    router.openReader(VQReaderTarget(verse: verse, select: true))
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pick.title).font(.subheadline.weight(.bold)).foregroundStyle(vq.textPrimary)
                            Text(pick.subtitle).font(.caption).foregroundStyle(vq.textSecondary)
                        }
                        Spacer(minLength: 8)
                        Text(pick.arabic)
                            .font(.quranArabic(15))
                            .foregroundStyle(vq.textSecondary)
                            .lineLimit(1)
                            .frame(maxWidth: 150, alignment: .trailing)
                    }
                }
            }
        }
    }
}

// MARK: - Read the Qur'an

/// Android ReadQuranHomeCard: the way from Today into the full index (Quran tab) and Jump to Ayah.
struct VQReadQuranCard: View {
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "book.pages.fill")
                    .font(.title3)
                    .foregroundStyle(vq.isDark ? vq.textPrimary : vq.accent)
                    .frame(width: 40, height: 40)
                    .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Read the Qur'an").font(.headline).foregroundStyle(vq.textPrimary)
                    Text("114 surahs · 30 juz' · 604 pages").font(.caption).foregroundStyle(vq.textSecondary)
                }
            }
            HStack(spacing: 8) {
                Button { router.tab = .quran } label: {
                    Text("Browse Surahs")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(vq.onAccentFill)
                        .background(vq.accentFill, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                Button { router.sheet = .jump(nil) } label: {
                    Text("Jump to Ayah")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 11)
                        .foregroundStyle(vq.textPrimary)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(vq.stroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Continue Reading

/// Android "CONTINUE READING · Al-Isra • 17:1 · Juz' 15" row.
struct VQContinueReadingRow: View {
    let page: Int
    @Environment(\.vq) private var vq

    /// Android goldAccent: emerald in light, off-white in dark.
    private var accent: Color { vq.isDark ? vq.textPrimary : vq.accent }

    private var subtitle: String {
        let pages = VQContainer.quran.pages
        let info = pages[min(max(page, 1), pages.count) - 1]
        return "\(info.firstVerse.vqReference) · Juz' \(info.startJuz.juzNumber)"
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("CONTINUE READING")
                    .font(.caption2.weight(.bold)).tracking(0.8)
                    .foregroundStyle(accent)
                Text(subtitle)
                    .font(.subheadline.weight(.bold)).foregroundStyle(vq.textPrimary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "arrow.up.right").foregroundStyle(accent).font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Continue Reading, \(subtitle)")
    }
}

// MARK: - Juz index

struct VQJuzSection: Identifiable {
    let juz: Juz
    let surahs: [VQSurahInfo]
    var id: Int { juz.juzNumber }

    static func all() -> [VQJuzSection] {
        let surahs = VQQuranRepository.shared.surahs
        return VQContainer.quran.juzs.map { juz in
            VQJuzSection(juz: juz, surahs: surahs.filter { $0.juz == juz.juzNumber })
        }
    }
}

private struct VQJuzHeader: View {
    let section: VQJuzSection
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    var body: some View {
        HStack {
            Text("Juz' \(section.juz.juzNumber)")
            Spacer()
            let first = section.juz.firstVerse
            if first.ayah != 1 {
                Button("\(first.sura.vqName) \(first.sura.suraNumber):\(first.ayah)") {
                    router.openReader(VQReaderTarget(page: first.page.pageNumber))
                }
                .font(.footnote)
                .textCase(nil)
            }
        }
    }
}

struct VQSurahRow: View {
    let surah: VQSurahInfo
    @Environment(\.vq) private var vq

    var body: some View {
        HStack(spacing: 14) {
            Text("\(surah.number)")
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(vq.textPrimary)
                .frame(width: 36, height: 36)
                .background(vq.pillBg, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(surah.name).font(.body.weight(.semibold)).foregroundStyle(vq.textPrimary)
                Text("\(surah.revelation) • \(surah.ayahCount) Verses").font(.footnote).foregroundStyle(vq.textSecondary)
            }
            Spacer()
            Text(surah.arabicName)
                .font(.custom(.arabic, size: 22))
                .foregroundStyle(vq.textPrimary)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

// MARK: - Daily verse card

struct VQDailyVerseCard: View {
    let entry: VQVerseEntry
    let label: String

    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @Environment(\.vq) private var vq
    @State private var ayahs: [VQAyah] = []
    @State private var shownEntry: VQVerseEntry?
    @ObservedObject private var reminder = VQDailyReminder.shared

    private var current: VQVerseEntry { shownEntry ?? entry }
    private var verses: [AyahNumber] {
        VQQuranRepository.shared.verses(sura: current.sura, from: current.startAyah, to: current.endAyah)
    }

    private var isPlayingThis: Bool {
        guard let ayah = player.currentAyah, player.phase.isActive else { return false }
        return verses.contains(ayah)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Text(shownEntry == nil ? label : "DAILY VERSE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.4)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(vq.textSecondary)
                    .padding(.horizontal, 7).padding(.vertical, 6)
                    .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 6))
                Spacer()
                circleButton(isPlayingThis && player.phase == .playing ? "pause.fill" : "play.fill", "Listen") {
                    if isPlayingThis { player.togglePlayPause() } else {
                        player.play(verses, reciterId: player.reciterId(forFeedQari: current.qariId))
                    }
                }
                circleButton(reminder.isEnabled ? "bell.fill" : "bell", "Toggle daily verse reminder") {
                    Task { router.showToast(await reminder.setEnabled(!reminder.isEnabled)) }
                }
                circleButton("arrow.clockwise", "Another verse") {
                    shownEntry = VQDailyVerseFeed.shared.randomVerse()
                }
            }

            Button { router.openReader(sura: current.sura, ayah: current.startAyah, select: true) } label: {
                HStack(spacing: 3) {
                    Text("\(VQSurahNames.english(current.sura)) • \(current.reference)")
                    Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                }
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(vq.textPrimary)
            }
            .buttonStyle(.plain)
            .padding(.top, -6)
            .accessibilityLabel("Read")

            if ayahs.isEmpty {
                ProgressView().frame(maxWidth: .infinity, minHeight: 80)
            } else {
                Text(ayahs.map(\.arabicWithMarker).joined(separator: " "))
                    .font(.quranArabic(20, font: settings.arabicFont))
                    .foregroundStyle(vq.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .lineSpacing(8)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                if settings.effectiveDisplayMode.showsTranslation {
                    let translation = ayahs.compactMap(\.translation).joined(separator: " ")
                    if !translation.isEmpty {
                        Text(translation)
                            .font(.system(size: 14))
                            .foregroundStyle(vq.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            HStack(spacing: 10) {
                VQPill(action: { VQShare.present(verses: verses, asVideo: false) }) {
                    Label("Share as Image", systemImage: "photo")
                }
                VQPill(filled: true, action: {
                    VQShare.present(
                        verses: verses,
                        asVideo: true,
                        reciterId: player.reciterId(forFeedQari: current.qariId),
                        backgroundId: current.backgroundId
                    )
                }) {
                    Label("Share as Video", systemImage: "film")
                }
            }
        }
        .padding(16)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(vq.stroke, lineWidth: 1))
        .task(id: "\(current.id)-\(settings.activeTranslationId ?? -1)") {
            ayahs = (try? await VQQuranRepository.shared.ayahs(verses, translationId: settings.activeTranslationId)) ?? []
        }
    }

    private func circleButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(vq.textPrimary)
                .frame(width: 31, height: 31)
                .background(vq.pillBg, in: Circle())
                .padding(2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - More menu

struct VQMoreMenu: View {
    @EnvironmentObject private var router: VQRouter
    @Environment(\.openURL) private var openURL
    @Environment(\.vq) private var vq

    var body: some View {
        Menu {
            Button { router.sheet = .saved } label: { Label("Saved & Tags", systemImage: "bookmark") }
            Button { router.sheet = .jump(nil) } label: { Label("Jump to Ayah", systemImage: "arrow.uturn.right") }
            Button { router.sheet = .khatmah } label: { Label("Reading Plan", systemImage: "calendar.badge.checkmark") }
            Button { router.sheet = .journal } label: { Label("My Qur’an Journey", systemImage: "map") }
            Divider()
            Button { VQAppInfo.rateApp(openURL) } label: { Label("Rate App", systemImage: "star") }
            Button { VQAppInfo.shareApp() } label: { Label("Share App", systemImage: "square.and.arrow.up") }
            Button { VQAppInfo.contactUs(openURL) } label: { Label("Contact Us", systemImage: "envelope") }
            Button { VQAppInfo.moreApps(openURL) } label: { Label("More Apps", systemImage: "square.grid.2x2") }
            Button { router.sheet = .aboutUs } label: { Label("About Us", systemImage: "info.circle") }
            Button { router.sheet = .aboutSources } label: { Label("About Sources", systemImage: "books.vertical") }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("More options")
    }
}

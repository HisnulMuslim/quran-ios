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
    @ObservedObject private var protection = VQProtection.shared
    @ObservedObject private var saved = VQSavedStore.shared
    @ObservedObject private var notificationAsk = VQNotificationAsk.shared
    @ObservedObject private var quranDays = VQQuranDays.shared
    @State private var clock = Date()
    @Environment(\.vq) private var vq

    @State private var query = ""
    @State private var results: [VQSearchResult] = []
    @State private var searchRunning = false
    // Hoisted above List so Daily Verse preloads when Today opens and survives scrolling without a spinner jump.
    @State private var dailyVerseOverride: VQVerseEntry?
    @State private var dailyVerseAyahs: [VQAyah] = []

    private var activeDailyVerse: VQVerseEntry? { dailyVerseOverride ?? feed.todaysVerse }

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
    private var protectionWindow: VQProtectionWindow? { protection.visibleWindow(now: clock) }

    /// A time-bound Sunnah recitation that is pending on Today.
    private enum SunnahCard: Hashable {
        case night(String), friday(String), protection(VQProtectionWindow)
    }

    /// Pending Sunnah recitations, the one whose window closes soonest first: only that one gets the
    /// full card, so Today never stacks them (Before Sleep closes at Fajr, Morning at Dhuhr, Evening
    /// at Isha, Friday at Maghrib).
    private var pendingSunnah: [SunnahCard] {
        let now = VQDayKey.minutes(clock)
        let today = VQKhatmahEngine.dateKey(clock)
        var cards: [(card: SunnahCard, minutesLeft: Int)] = []
        if let nightKey, !night.isDone(nightKey: nightKey) {
            let fajr = night.window(on: clock).fajr
            cards.append((.night(nightKey), nightKey == today && now >= fajr ? 24 * 60 - now + fajr : fajr - now))
        }
        if let fridayKey, !friday.isDone(fridayKey) {
            let maghrib = VQKhatmahStore.shared.prayer.schedule(for: clock).maghrib
            let sunset = maghrib > 0 ? maghrib : 18 * 60
            cards.append((.friday(fridayKey), fridayKey == today ? sunset - now : 24 * 60 - now + sunset))
        }
        if let protectionWindow, !protection.isDone(protectionWindow.key) {
            cards.append((.protection(protectionWindow), protectionWindow.closesAt - now))
        }
        return cards.sorted { $0.minutesLeft < $1.minutesLeft }.map(\.card)
    }

    @ViewBuilder
    private func sunnahCard(_ card: SunnahCard) -> some View {
        switch card {
        case .night(let key): nightSection(key)
        case .friday(let key): fridaySection(key)
        case .protection(let window): protectionSection(window)
        }
    }

    /// One line for a pending recitation while another card leads.
    @ViewBuilder
    private func sunnahRow(_ card: SunnahCard) -> some View {
        switch card {
        case .night:
            VQSunnahPendingRow(icon: "moon.stars.fill", title: "Before Sleep", subtitle: "until Fajr") {
                night.start(router: router)
            }
        case .friday:
            VQSunnahPendingRow(icon: "sun.max.fill", title: "Al-Kahf", subtitle: "until Maghrib Friday") {
                friday.start(router: router)
            }
        case .protection(let window):
            VQSunnahPendingRow(icon: window.period.icon, title: window.period.title, subtitle: window.period.until) {
                protection.start(window.period, router: router)
            }
        }
    }

    private func protectionSection(_ window: VQProtectionWindow) -> some View {
        Section {
            VQProtectionCard(window: window)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    private var journeyTileSubtitle: String {
        let count = VQQuranDays.shared.daysThisMonth
        return count == 0 ? "Starts with a single ayah" : "\(count) day\(count == 1 ? "" : "s") this month"
    }

    /// With no Reading Plan, the Journey card offers one: the plan survey (4 quick questions).
    private var planPromptRow: some View {
        Button { router.sheet = .khatmah } label: { VQPlanPromptRow() }
            .listRowBackground(vq.card)
    }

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

    @State private var showQuranSettings = false

    private var path: Binding<[VQReaderTarget]> { mode == .quran ? $router.quranPath : $router.homePath }

    var body: some View {
        NavigationStack(path: path) {
            List {
                if isQuerying {
                    searchContent
                } else if mode == .quran {
                    surahIndex
                } else {
                    // Today's header: the day, the Hijri date and the next prayer (opens Prayer Times).
                    Section {
                        Button { router.openPrayerTimes() } label: { VQTodayHeaderLine() }
                            .buttonStyle(.plain)
                            .listRowInsets(EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6))
                            .listRowBackground(Color.clear)
                    }
                    // Time-bound Sunnah recitations come first while pending: the one closing soonest
                    // as a card, any other as a line under it.
                    let pending = pendingSunnah
                    if let lead = pending.first { sunnahCard(lead) }
                    if pending.count > 1 {
                        Section {
                            ForEach(pending.dropFirst(), id: \.self) { card in
                                sunnahRow(card)
                                    .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                            }
                        }
                    }
                    if khatmah.activePlan != nil {
                        Section {
                            VQKhatmahHomeCard()
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                    }
                    // After 7 full days at this pace and today's portion read: "A bit more?".
                    if let day = khatmah.today(), khatmah.stepUpOffer(day) != nil {
                        Section {
                            VQPlanStepUpCard()
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                    }
                    // The Read card carries Continue Reading without a plan. With one, the plan card
                    // resumes the plan (reading it moves the plan's cursor, so the two stay together),
                    // and a page read outside it is only a one-line "Also reading" row.
                    Section {
                        VQReadQuranCard(
                            continuePage: khatmah.activePlan == nil && settings.hasLastRead ? settings.lastReadPage : nil,
                            alsoReadingPage: continueElsewherePage
                        )
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    } footer: {
                        if khatmah.activePlan == nil { VQCommunityLine() }
                    }
                    // The Daily Verse: fresh each day, right after the core reading cards.
                    if let entry = activeDailyVerse {
                        Section {
                            VQDailyVerseCard(
                                entry: entry,
                                label: dailyVerseOverride == nil ? feed.todaysLabel : "DAILY VERSE",
                                ayahs: dailyVerseAyahs,
                                onShuffle: { dailyVerseOverride = VQDailyVerseFeed.shared.randomVerse() }
                            )
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }
                    }
                    // The active recitation routines, to play any time; All recitations opens the full page.
                    Section {
                        VQRecitationsCard()
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    // Journey, with Saved & Tags beside it once anything is saved.
                    if saved.items.isEmpty {
                        Section {
                            Button { router.openJournal() } label: {
                                VQJourneyHomeRow(showWeek: khatmah.activePlan == nil)
                            }
                            .listRowBackground(vq.card)
                            if khatmah.activePlan == nil { planPromptRow }
                        }
                    } else {
                        Section {
                            HStack(spacing: 8) {
                                Button { router.openJournal() } label: {
                                    VQHomeTile(icon: "map.fill", title: "My Qur’an Journey", subtitle: journeyTileSubtitle)
                                }
                                Button { router.sheet = .saved } label: {
                                    VQHomeTile(
                                        icon: "bookmark.fill", title: "Saved & Tags",
                                        subtitle: saved.items.count == 1 ? "1 saved verse" : "\(saved.items.count) saved verses"
                                    )
                                }
                            }
                            .buttonStyle(.plain)
                            .fixedSize(horizontal: false, vertical: true)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }
                        if khatmah.activePlan == nil { Section { planPromptRow } }
                    }
                    // Once they've had a day with the Qur'an: one ask for banners (quiet until then).
                    if notificationAsk.shouldAsk && quranDays.totalDays > 0 {
                        Section {
                            VQNotificationAskRow().listRowBackground(vq.card)
                        }
                    }
                    // Done tonight: a single line below the reading cards.
                    if let nightKey, night.isDone(nightKey: nightKey) { nightSection(nightKey) }
                    if let fridayKey, friday.isDone(fridayKey) { fridaySection(fridayKey) }
                    if let protectionWindow, protection.isDone(protectionWindow.key) { protectionSection(protectionWindow) }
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
            .task(id: "\(mode == .home)-\(activeDailyVerse?.id ?? "")-\(settings.activeTranslationId ?? -1)") {
                guard mode == .home, let entry = activeDailyVerse else { return }
                let verses = VQQuranRepository.shared.verses(sura: entry.sura, from: entry.startAyah, to: entry.endAyah)
                dailyVerseAyahs = (try? await VQQuranRepository.shared.ayahs(verses, translationId: settings.activeTranslationId)) ?? []
            }
            .onAppear { VQCommunity.shared.refreshIfStale() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                VQCommunity.shared.refreshIfStale()
                Task { await VQNotificationAsk.shared.refresh() }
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
                    Button {
                        // A pushed page on this tab's stack, so Quran keeps its tab (Android HomeSettingsScreen).
                        if mode == .home { router.openHomeSettings() } else { showQuranSettings = true }
                    } label: { Image(systemName: "slider.horizontal.3") }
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
            .navigationDestination(isPresented: mode == .home ? $router.showJournal : .constant(false)) {
                VQJournalSheet(asPage: true)
            }
            .navigationDestination(item: mode == .home ? $router.recitationRoute : .constant(nil)) { route in
                VQRecitationRouteView(route: route)
            }
            .navigationDestination(isPresented: mode == .home ? $router.showHomeSettings : $showQuranSettings) {
                VQHomeSettingsView()
            }
            .navigationDestination(isPresented: mode == .home ? $router.showAbout : .constant(false)) {
                VQAboutView()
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

/// Android ReadQuranHomeCard: the way into the Qur'an from Today. With a last-read page it leads
/// with Continue Reading; Browse Surahs opens the Quran tab, Jump to Ayah the jump sheet.
struct VQReadQuranCard: View {
    /// Without a plan: the last page read, as the card's headline with a Resume button.
    let continuePage: Int?
    /// With a plan: a page read outside it, as one quiet row under the buttons.
    var alsoReadingPage: Int? = nil
    @EnvironmentObject private var router: VQRouter
    @Environment(\.vq) private var vq

    private var continueReference: String? { continuePage.map(reference) }

    private func reference(_ page: Int) -> String {
        let pages = VQContainer.quran.pages
        let info = pages[min(max(page, 1), pages.count) - 1]
        return "\(info.firstVerse.vqReference) · Juz' \(info.startJuz.juzNumber)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "book.pages.fill")
                    .font(.title3)
                    .foregroundStyle(vq.isDark ? vqGold : vq.accent)
                    .frame(width: 40, height: 40)
                    .background(vq.pillBg, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if let continueReference {
                        Text("CONTINUE READING")
                            .font(.caption2.weight(.bold)).tracking(0.8)
                            .foregroundStyle(vq.isDark ? vq.textPrimary : vq.accent)
                        Text(continueReference).font(.headline).foregroundStyle(vq.textPrimary).lineLimit(1)
                    } else {
                        Text("Read the Qur'an").font(.headline).foregroundStyle(vq.textPrimary)
                        Text("114 surahs · 30 juz' · 604 pages").font(.caption).foregroundStyle(vq.textSecondary)
                    }
                }
            }
            if let continuePage {
                button("Resume", filled: true, expand: true) { router.openReader(VQReaderTarget(page: continuePage)) }
                HStack(spacing: 8) {
                    button("Browse Surahs", filled: false, expand: true) { router.tab = .quran }
                    button("Jump to Ayah", filled: false, expand: true) { router.sheet = .jump(nil) }
                }
            } else {
                HStack(spacing: 8) {
                    button("Browse Surahs", filled: true, expand: true) { router.tab = .quran }
                    button("Jump to Ayah", filled: false, expand: false) { router.sheet = .jump(nil) }
                }
            }
            if let alsoReadingPage {
                Divider()
                Button { router.openReader(VQReaderTarget(page: alsoReadingPage)) } label: {
                    HStack(spacing: 6) {
                        Text("Also reading").font(.caption.weight(.semibold)).foregroundStyle(vq.textSecondary)
                        Text(reference(alsoReadingPage)).font(.caption).foregroundStyle(vq.textPrimary).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("Resume").font(.caption.weight(.semibold)).foregroundStyle(vq.isDark ? vqGold : vq.accent)
                        Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                            .foregroundStyle(vq.textSecondary).accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(14)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func button(_ title: String, filled: Bool, expand: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(filled ? .bold : .semibold))
                .lineLimit(1)
                .frame(maxWidth: expand ? .infinity : nil)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .foregroundStyle(filled ? vq.onAccentFill : vq.textPrimary)
                .background(filled ? vq.accentFill : .clear, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(filled ? .clear : vq.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Half-width Today tile (Journey, Saved & Tags).
struct VQHomeTile: View {
    let icon: String
    let title: String
    let subtitle: String
    @Environment(\.vq) private var vq

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(vq.isDark ? vqGold : hex(0x8A6A1F)).accessibilityHidden(true)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary).lineLimit(1)
            Text(subtitle).font(.caption).foregroundStyle(vq.textSecondary).lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
    let ayahs: [VQAyah]
    let onShuffle: () -> Void

    @EnvironmentObject private var router: VQRouter
    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @Environment(\.vq) private var vq
    @ObservedObject private var reminder = VQDailyReminder.shared

    private var verses: [AyahNumber] {
        VQQuranRepository.shared.verses(sura: entry.sura, from: entry.startAyah, to: entry.endAyah)
    }

    private var isPlayingThis: Bool {
        guard let ayah = player.currentAyah, player.phase.isActive else { return false }
        return verses.contains(ayah)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Text(label)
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
                        player.play(verses, reciterId: player.reciterId(forFeedQari: entry.qariId))
                    }
                }
                circleButton(reminder.isEnabled ? "bell.fill" : "bell", "Toggle daily verse reminder") {
                    Task { router.showToast(await reminder.setEnabled(!reminder.isEnabled)) }
                }
                circleButton("arrow.clockwise", "Another verse") {
                    onShuffle()
                }
            }

            Button { router.openReader(sura: entry.sura, ayah: entry.startAyah, select: true) } label: {
                HStack(spacing: 3) {
                    Text("\(VQSurahNames.english(entry.sura)) • \(entry.reference)")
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
                        reciterId: player.reciterId(forFeedQari: entry.qariId),
                        backgroundId: entry.backgroundId
                    )
                }) {
                    Label("Share as Video", systemImage: "film")
                }
            }
        }
        .padding(16)
        .background(vq.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(vq.stroke, lineWidth: 1))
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
            Section {
                Button { router.sheet = .saved } label: { Label("Saved & Tags", systemImage: "bookmark") }
                Button { router.sheet = .jump(nil) } label: { Label("Jump to Ayah", systemImage: "arrow.uturn.right") }
                Button { router.sheet = .khatmah } label: { Label("Reading Plan", systemImage: "calendar.badge.checkmark") }
                Button { router.openJournal() } label: { Label("My Qur’an Journey", systemImage: "map") }
                Button { router.openRecitations() } label: { Label("Recitations & Routines", systemImage: "list.bullet.rectangle") }
                Button { router.openPrayerTimes() } label: { Label("Prayer Times", systemImage: "clock") }
                Button { router.sheet = .widgets } label: { Label("Widgets", systemImage: "rectangle.3.group") }
            }
            Section {
                Button { VQAppInfo.rateApp(openURL) } label: { Label("Rate App", systemImage: "star") }
                Button { VQAppInfo.shareApp() } label: { Label("Share App", systemImage: "square.and.arrow.up") }
                Button { VQAppInfo.moreApps(openURL) } label: { Label("More Apps", systemImage: "square.grid.2x2") }
                Button { router.openAbout() } label: { Label("About Us", systemImage: "info.circle") }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("More options")
    }
}

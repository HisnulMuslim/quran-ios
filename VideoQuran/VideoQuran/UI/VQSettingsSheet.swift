//
//  VQSettingsSheet.swift
//  VideoQuran
//
//  Settings (Android ReelsReaderSheets), as on Android:
//  - Home: a pushed full page, General | Reading | Audio (HomeSettingsScreen).
//  - Reader: a half-height sheet, Reading | Audio only (DisplaySettingsSheet), so the page
//    stays visible behind it.
//  Journey, Reading Plan, routines, Prayer Times and Support & About live in the Home ⋮ menu.
//

import QuranViewFeature
import SwiftUI

/// Home Settings: a page of its own, pushed from the Home toolbar.
struct VQHomeSettingsView: View {
    @Environment(\.vq) private var vq

    var body: some View {
        VQSettingsForm(tabs: [.general, .reading, .audio], showsPreview: true)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
    }
}

/// Reader & Reciter settings: a half-height sheet over the page, Reading | Audio only.
struct VQSettingsSheet: View {
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VQSettingsForm(tabs: [.reading, .audio], showsPreview: false)
                .navigationTitle("Reader & Reciter")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// The tabbed settings form shared by Home Settings and the reader sheet.
private struct VQSettingsForm: View {
    let tabs: [VQSettingsTab]
    /// Home Settings has no page behind it, so Reading shows a live preview card (Android ReaderLivePreviewCard).
    let showsPreview: Bool

    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @Environment(\.vq) private var vq
    @ObservedObject private var reminder = VQDailyReminder.shared
    @ObservedObject private var night = VQNightRecitation.shared
    @ObservedObject private var protection = VQProtection.shared
    @ObservedObject private var downloads = VQAudioManager.shared
    @ObservedObject private var catalog = VQTranslationCatalog.shared
    @State private var selected: VQSettingsTab
    @State private var cacheBytes: Int64?
    @State private var showTranslations = false
    /// A routine's own page, pushed from its reminder row (Back returns to Settings).
    @State private var routinePage: VQRecitationSettings?

    init(tabs: [VQSettingsTab], showsPreview: Bool) {
        self.tabs = tabs
        self.showsPreview = showsPreview
        _selected = State(initialValue: tabs[0])
    }

    var body: some View {
        Form {
            switch selected {
            case .general: general
            case .reading: reading
            case .audio: audio
            }
        }
        .scrollContentBackground(.hidden)
        .background(vq.background)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .sheet(isPresented: $showTranslations) { VQTranslationsSheet().vqThemed() }
        .navigationDestination(item: $routinePage) { VQRecitationRouteView(route: .settings($0)) }
        .task {
            if player.reciters.isEmpty { await player.loadReciters() }
            await downloads.refresh(player.reciters)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Picker("Section", selection: $selected) {
                ForEach(tabs) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            if showsPreview, selected == .reading {
                VQReaderPreviewCard()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(vq.background)
    }

    // MARK: - General

    @ViewBuilder
    private var general: some View {
        Section("Appearance") {
            Picker("App Theme", selection: $settings.appearance) {
                ForEach(VQAppearance.allCases) { Text($0.title).tag($0) }
            }
            if vq.isDark {
                Picker("Dark Style", selection: $settings.darkStyle) {
                    ForEach(VQDarkStyle.allCases) { Text($0.title).tag($0) }
                }
            }
        }
        .listRowBackground(vq.card)

        Section("Reminders") {
            Toggle(isOn: Binding(
                get: { reminder.isEnabled },
                set: { value in Task { VQRouter.shared.showToast(await reminder.setEnabled(value)) } }
            )) {
                Label {
                    Text("Daily Verse Reminder")
                    Text("Receive one daily ayah notification with quick Share as Video")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "bell.badge") }
            }
            if reminder.isEnabled {
                DatePicker("Reminder Time", selection: Binding(get: { reminder.time }, set: { reminder.time = $0 }), displayedComponents: .hourAndMinute)
                Button("Preview Reminder") { Task { VQRouter.shared.showToast(await reminder.sendPreview()) } }
            }
            routineReminder(
                "Before Sleep", subtitle: night.scheduleSummary, icon: "moon.stars", page: .beforeSleep,
                isOn: night.isEnabled && night.reminderEnabled
            ) { on in
                if on { night.isEnabled = true }
                return await night.setReminderEnabled(on)
            }
            routineReminder(
                "Morning & Evening", subtitle: "At Fajr & Asr · Ayat al-Kursi & the three Quls", icon: "sunrise", page: .protection,
                isOn: protection.isEnabled && protection.reminderEnabled
            ) { on in
                if on { protection.isEnabled = true }
                return await protection.setReminderEnabled(on)
            }
        }
        .listRowBackground(vq.card)

        Section("Storage") {
            Button {
                // The export writes into Caches: clearing it mid-export would break the video.
                guard AyahVideoExportCoordinator.shared.running == nil else {
                    VQRouter.shared.showToast("Wait until the active video export finishes")
                    return
                }
                let freed = VQCacheManager.clear()
                cacheBytes = VQCacheManager.sizeBytes()
                VQRouter.shared.showToast(freed > 0 ? "Cleared \(VQCacheManager.format(freed)) cache" : "Cache is already empty")
            } label: {
                Label {
                    Text("Clear Cache").foregroundStyle(vq.textPrimary)
                    Text(cacheSubtitle).font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "trash") }
            }
            .task { cacheBytes = await Task.detached { VQCacheManager.sizeBytes() }.value }
        }
        .listRowBackground(vq.card)
    }

    /// A routine's reminder. A reminder only fires while the routine's card is on, so switching it on
    /// turns the card on too; switching it off leaves the card. Tapping the text opens the routine's page.
    private func routineReminder(
        _ title: String, subtitle: String, icon: String, page: VQRecitationSettings, isOn: Bool,
        set: @escaping (Bool) async -> String?
    ) -> some View {
        HStack(spacing: 12) {
            Button { routinePage = page } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).foregroundStyle(vq.textPrimary)
                        Text(subtitle).font(.caption).foregroundStyle(vq.textSecondary)
                    }
                    .multilineTextAlignment(.leading)
                } icon: { Image(systemName: icon) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            Toggle(title, isOn: Binding(
                get: { isOn },
                set: { value in Task { if let message = await set(value) { VQRouter.shared.showToast(message) } } }
            ))
            .labelsHidden()
        }
    }

    private var cacheSubtitle: String {
        guard let cacheBytes else { return "Temporary backgrounds & streamed clips" }
        if cacheBytes == 0 { return "No cached files (My Videos & downloads preserved)" }
        return "Temporary backgrounds & streamed clips • \(VQCacheManager.format(cacheBytes)) (keeps My Videos & downloads)"
    }

    // MARK: - Reading

    @ViewBuilder
    private var reading: some View {
        Section("Reading Theme") {
            HStack(spacing: 8) {
                ForEach(VQReadingTheme.allCases) { theme in
                    let colors = VQReaderColors.resolve(theme, dark: settings.darkStyle == .smokedEspresso ? .smokedEspresso : .obsidianEmerald)
                    let isSelected = settings.readingTheme == theme
                    Button { settings.readingTheme = theme } label: {
                        VStack(spacing: 6) {
                            Text("Aa").font(.headline).foregroundStyle(colors.text)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(colors.canvas, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? vq.activeBorder : vq.stroke, lineWidth: isSelected ? 2.5 : 1))
                            Text(theme.title).font(.caption).foregroundStyle(vq.textPrimary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(vq.card)

        Section {
            Button { showTranslations = true } label: {
                Label {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Translation").foregroundStyle(vq.textPrimary)
                            Text(translationName ?? "Arabic Only")
                                .font(.caption)
                                .foregroundStyle(translationName == nil ? vq.textSecondary : vq.accent)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(vq.textSecondary)
                    }
                } icon: { Image(systemName: "character.bubble") }
            }
            Picker("Text Mode", selection: Binding(
                get: { settings.effectiveDisplayMode },
                set: { settings.displayMode = $0 }
            )) {
                ForEach(VQDisplayMode.allCases) { Text($0.title).tag($0) }
            }
            .disabled(settings.activeTranslationId == nil)
            if settings.effectiveDisplayMode.showsTranslation {
                Picker("Ayah Layout", selection: $settings.ayahLayout) {
                    ForEach(VQAyahLayout.allCases) { Text($0.title).tag($0) }
                }
            }
        } footer: {
            if settings.activeTranslationId == nil {
                Text("Choose a translation above to show it with the Arabic.")
            }
        }
        .listRowBackground(vq.card)

        Section {
            sizeSlider("Arabic", value: $settings.arabicFontSize, range: VQSettings.arabicSizeRange)
            sizeSlider("Translation", value: $settings.translationFontSize, range: VQSettings.translationSizeRange)
        } header: {
            HStack {
                Text("Text Sizes")
                Spacer()
                Button("Reset") { settings.resetTextSizes() }.font(.footnote).textCase(nil)
            }
        }
        .listRowBackground(vq.card)

        Section("Arabic Script Font") {
            ForEach(VQArabicFont.allCases) { font in
                Button { settings.arabicFont = font } label: {
                    HStack {
                        Text(font.title).foregroundStyle(vq.textPrimary)
                        Spacer()
                        Text("بِسۡمِ ٱللَّهِ").font(.quranArabic(16, font: font)).foregroundStyle(vq.textPrimary)
                        Image(systemName: "checkmark").opacity(settings.arabicFont == font ? 1 : 0)
                    }
                }
            }
        }
        .listRowBackground(vq.card)
    }

    /// "Language · Translator" of the active translation; nil for Arabic only.
    private var translationName: String? {
        guard let item = catalog.item(withId: settings.activeTranslationId) else { return nil }
        let translator = item.translator ?? item.displayName
        return translator.isEmpty ? item.languageTitle : "\(item.languageTitle) · \(translator)"
    }

    private func sizeSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.wrappedValue)) pt").monospacedDigit().foregroundStyle(vq.textSecondary)
            }
            Slider(value: value, in: range, step: 1)
        }
    }

    // MARK: - Audio

    @ViewBuilder
    private var audio: some View {
        Section("Recitation") {
            Picker("Reciter", selection: Binding(
                get: { player.selectedReciterId ?? -1 },
                set: { player.selectReciter($0) }
            )) {
                ForEach(player.reciters, id: \.id) { reciter in
                    Text(VQAudioPlayer.displayName(reciter)).tag(reciter.id)
                }
            }
            .pickerStyle(.navigationLink)
            Picker("Playback Speed", selection: $settings.playbackSpeed) {
                ForEach(VQSettings.playbackSpeeds, id: \.self) { speed in
                    Text(speed == 1 ? "Normal" : String(format: "%g×", speed)).tag(speed)
                }
            }
            .onChange(of: settings.playbackSpeed) { _, _ in player.applyPlaybackSpeed() }
            Toggle(isOn: $settings.wordHighlight) {
                Text("Word-by-word highlight")
                Text("Highlight each word as it is recited (for supported reciters)")
            }
        }
        .listRowBackground(vq.card)

        Section("Offline") {
            NavigationLink {
                VQAudioManagerList()
            } label: {
                Label {
                    Text("Manage Offline Audio")
                    Text(downloadsSubtitle).font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "arrow.down.circle") }
            }
        }
        .listRowBackground(vq.card)
    }

    private var downloadsSubtitle: String {
        let count = downloads.totalDownloadedSuras
        if count == 0 { return "Tap to download surahs for offline listening" }
        let size = VQCacheManager.format(downloads.totalBytes)
        return count == 1 ? "1 surah downloaded • \(size)" : "\(count) surahs downloaded • \(size)"
    }
}

/// Android ReaderLivePreviewCard: the Bismillah and a sample translation in the chosen
/// reading theme, Arabic font, text sizes and text mode.
private struct VQReaderPreviewCard: View {
    @EnvironmentObject private var settings: VQSettings
    @Environment(\.vq) private var vq

    var body: some View {
        let colors = VQReaderColors.resolve(settings.readingTheme, dark: settings.darkStyle == .smokedEspresso ? .smokedEspresso : .obsidianEmerald)
        let mode = settings.effectiveDisplayMode
        VStack(spacing: 6) {
            if mode.showsArabic {
                Text("بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ")
                    .font(.quranArabic(min(max(settings.arabicFontSize, 16), 36), font: settings.arabicFont))
                    .foregroundStyle(colors.text)
                    .environment(\.layoutDirection, .rightToLeft)
            }
            if mode.showsTranslation {
                Text("In the name of Allah, the Entirely Merciful, the Especially Merciful.")
                    .font(.system(size: min(max(settings.translationFontSize, 12), 24)))
                    .foregroundStyle(colors.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(colors.canvas, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(vq.stroke, lineWidth: 1))
        .accessibilityLabel("Reading preview")
    }
}


/// "Quran Translations" — one active translation or Arabic only.
struct VQTranslationsSheet: View {
    @EnvironmentObject private var settings: VQSettings
    @StateObject private var catalog = VQTranslationCatalog.shared
    @Environment(\.vq) private var vq
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(title: "Arabic Only", subtitle: "Uthmani Mushaf text, no translation", id: nil)
                } footer: {
                    Text("Select one active translation or Arabic only")
                }
                .listRowBackground(vq.card)
                if !catalog.outdatedIds.isEmpty {
                    Section {
                        HStack {
                            Text(catalog.isUpdatingAll
                                ? "Updating translations…"
                                : "\(catalog.outdatedIds.count) translation update(s) available")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(vq.textPrimary)
                            Spacer()
                            if catalog.isUpdatingAll {
                                ProgressView()
                            } else {
                                Button("Update All") {
                                    Task { if await !catalog.updateAll() { failed = true } }
                                }
                                .font(.footnote.weight(.bold))
                                .buttonStyle(.borderedProminent)
                                .buttonBorderShape(.capsule)
                            }
                        }
                    }
                    .listRowBackground(vq.card)
                }
                Section("Translations") {
                    ForEach(catalog.items) { item in
                        row(
                            title: item.languageNative.map { native in
                                item.languageEnglish.map { $0 == native ? native : "\(native) • \($0)" } ?? native
                            } ?? item.displayName,
                            subtitle: item.translator ?? item.displayName,
                            id: item.id
                        )
                    }
                }
                .listRowBackground(vq.card)
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle("Quran Translations")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await catalog.refreshRemoteCatalog()
                await catalog.refreshInstalled()
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task { await catalog.refreshInstalled() }
            .alert("Download failed. Check your connection and try again.", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(title: String, subtitle: String, id: Int?) -> some View {
        let selected = settings.activeTranslationId == id
        let item = catalog.item(withId: id)
        return Button {
            Task {
                do { try await catalog.activate(item) } catch { failed = true }
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(vq.textPrimary)
                    Text(subtitle).font(.caption).foregroundStyle(vq.textSecondary).lineLimit(2)
                }
                Spacer()
                if let id, let progress = catalog.downloadProgress[id] {
                    ProgressView(value: progress).frame(width: 60)
                } else if let item, catalog.hasUpdate(item) {
                    Button("Update") {
                        Task { do { try await catalog.update(item) } catch { failed = true } }
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .disabled(catalog.isUpdatingAll)
                    if selected { Image(systemName: "checkmark").fontWeight(.semibold) }
                } else if selected {
                    Image(systemName: "checkmark").fontWeight(.semibold)
                } else if let item, !item.isBundled, !catalog.isInstalled(item) {
                    Image(systemName: "icloud.and.arrow.down").foregroundStyle(vq.textSecondary)
                        .accessibilityLabel("Download")
                }
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

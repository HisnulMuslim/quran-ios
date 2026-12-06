//
//  VQSettingsSheet.swift
//  VideoQuran
//
//  Settings (Android ReelsReaderSheets): the same options as Android, presented as a native
//  grouped form. Opened from the reader, Reading & Audio come first.
//

import QuranViewFeature
import SwiftUI

struct VQSettingsSheet: View {
    let initialTab: VQSettingsTab
    let readerTitle: Bool

    @EnvironmentObject private var settings: VQSettings
    @EnvironmentObject private var player: VQAudioPlayer
    @Environment(\.vq) private var vq
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var night = VQNightRecitation.shared
    @ObservedObject private var protection = VQProtection.shared
    @ObservedObject private var reminder = VQDailyReminder.shared
    @ObservedObject private var downloads = VQAudioManager.shared
    @State private var cacheBytes: Int64?

    init(initialTab: VQSettingsTab, readerTitle: Bool) {
        self.initialTab = initialTab
        self.readerTitle = readerTitle
    }

    private var order: [VQSettingsTab] {
        initialTab == .general && !readerTitle ? [.general, .reading, .audio] : [.reading, .audio, .general]
    }

    var body: some View {
        NavigationStack {
            Form {
                ForEach(order) { tab in
                    switch tab {
                    case .general: general
                    case .reading: reading
                    case .audio: audio
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(vq.background)
            .navigationTitle(readerTitle ? "Reader & Reciter" : "Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .navigationDestination(for: VQAboutView.Kind.self) { VQAboutView(kind: $0) }
        }
        .tint(vq.isDark ? hex(0x6FD3B8) : vq.accent)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - General

    @ViewBuilder
    private var general: some View {
        Section("Appearance") {
            Picker("App Theme", selection: $settings.appearance) {
                ForEach(VQAppearance.allCases) { Text($0.title).tag($0) }
            }
            Picker("Dark Style", selection: $settings.darkStyle) {
                ForEach(VQDarkStyle.allCases) { Text($0.title).tag($0) }
            }
        }
        .listRowBackground(vq.card)

        Section("Reading") {
            Button {
                dismiss()
                VQRouter.shared.sheet = .journal
            } label: { Label("My Qur’an Journey", systemImage: "map").foregroundStyle(vq.textPrimary) }
            Button {
                dismiss()
                VQRouter.shared.sheet = .khatmah
            } label: { Label("Reading Plan", systemImage: "calendar.badge.checkmark").foregroundStyle(vq.textPrimary) }
            Toggle(isOn: $night.isEnabled) {
                Label {
                    Text("Before Sleep card")
                    Text("\(night.scheduleSummary) · one-tap recite-along")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "moon.stars") }
            }
            if night.isEnabled {
                Button {
                    dismiss()
                    VQRouter.shared.openRecitations(.settings(.beforeSleep))
                } label: {
                    Label("Before Sleep Schedule & Reminder", systemImage: "clock").foregroundStyle(vq.textPrimary)
                }
            }
            Toggle(isOn: $protection.isEnabled) {
                Label {
                    Text("Morning & Evening card")
                    Text("Ayat al-Kursi & the three Quls · Fajr–Dhuhr, Asr–Isha")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "sunrise") }
            }
            if protection.isEnabled {
                Button {
                    dismiss()
                    VQRouter.shared.openRecitations(.settings(.protection))
                } label: {
                    Label("Morning & Evening Recitations & Reminder", systemImage: "clock").foregroundStyle(vq.textPrimary)
                }
            }
            Button {
                dismiss()
                VQRouter.shared.openPrayerTimes()
            } label: {
                Label {
                    Text("Prayer Times").foregroundStyle(vq.textPrimary)
                    Text("Today’s times with the reading after each Salah")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "clock") }
            }
            Button {
                dismiss()
                VQRouter.shared.sheet = .widgets
            } label: {
                Label {
                    Text("Add a Widget").foregroundStyle(vq.textPrimary)
                    Text("Prayer times & today’s reading on your Home or Lock Screen")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "square.grid.2x2") }
            }
            Stepper(value: $settings.hijriOffset, in: VQHijri.offsetRange) {
                Label {
                    Text("Hijri Date").foregroundStyle(vq.textPrimary)
                    Text(hijriSummary).font(.caption.weight(.semibold)).foregroundStyle(vq.accent)
                    Text("Shift by a day to match the moon sighting where you live")
                        .font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "moon") }
            }
        }
        .listRowBackground(vq.card)

        Section {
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
        } header: {
            Text("Notifications")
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

        Section("Support & About") {
            row("star", "Rate App") { VQAppInfo.rateApp(openURL) }
            row("square.and.arrow.up", "Share App") { VQAppInfo.shareApp() }
            row("envelope", "Contact Us") { VQAppInfo.contactUs(openURL) }
            row("square.grid.2x2", "More Apps") { VQAppInfo.moreApps(openURL) }
            NavigationLink(value: VQAboutView.Kind.us) { Label("About Us", systemImage: "info.circle") }
            NavigationLink(value: VQAboutView.Kind.sources) { Label("About Sources", systemImage: "books.vertical") }
        }
        .listRowBackground(vq.card)
    }

    /// "25 Jumada II 1448  (+1)"
    private var hijriSummary: String {
        let label = VQHijri.day(for: Date(), offset: settings.hijriOffset).label
        let offset = settings.hijriOffset
        return offset == 0 ? label : "\(label)  (\(offset > 0 ? "+" : "−")\(abs(offset)))"
    }

    private var cacheSubtitle: String {
        guard let cacheBytes else { return "Temporary backgrounds & streamed clips" }
        if cacheBytes == 0 { return "No cached files (My Videos & downloads preserved)" }
        return "Temporary backgrounds & streamed clips • \(VQCacheManager.format(cacheBytes)) (keeps My Videos & downloads)"
    }

    private var downloadsSubtitle: String {
        let count = downloads.totalDownloadedSuras
        if count == 0 { return "Tap to download surahs for offline listening" }
        let size = VQCacheManager.format(downloads.totalBytes)
        return count == 1 ? "1 surah downloaded • \(size)" : "\(count) surahs downloaded • \(size)"
    }

    private func row(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: icon).foregroundStyle(vq.textPrimary) }
    }

    // MARK: - Reading

    @ViewBuilder
    private var reading: some View {
        Section("Reading Theme") {
            HStack(spacing: 8) {
                ForEach(VQReadingTheme.allCases) { theme in
                    let colors = VQReaderColors.resolve(theme, dark: settings.darkStyle == .smokedEspresso ? .smokedEspresso : .obsidianEmerald)
                    let selected = settings.readingTheme == theme
                    Button { settings.readingTheme = theme } label: {
                        VStack(spacing: 6) {
                            Text("Aa").font(.headline).foregroundStyle(colors.text)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(colors.canvas, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? vq.activeBorder : vq.stroke, lineWidth: selected ? 2.5 : 1))
                            Text(theme.title).font(.caption).foregroundStyle(vq.textPrimary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
            Picker("Text Mode", selection: $settings.displayMode) {
                ForEach(VQDisplayMode.allCases) { Text($0.title).tag($0) }
            }
            .disabled(settings.activeTranslationId == nil)
            Picker("Ayah Layout", selection: $settings.ayahLayout) {
                ForEach(VQAyahLayout.allCases) { Text($0.title).tag($0) }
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
        Section("Audio") {
            NavigationLink {
                VQAudioManagerList()
            } label: {
                Label {
                    Text("Manage Offline Audio")
                    Text(downloadsSubtitle).font(.caption).foregroundStyle(vq.textSecondary)
                } icon: { Image(systemName: "arrow.down.circle") }
            }
            Picker("Default Reciter", selection: Binding(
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
                Text("Highlight each word during recitation in For You and Video Mode")
            }
        }
        .listRowBackground(vq.card)
        .task {
            if player.reciters.isEmpty { await player.loadReciters() }
            await downloads.refresh(player.reciters)
        }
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

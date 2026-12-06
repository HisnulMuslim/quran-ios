//
//  AyahStudioAttributionViews.swift
//  Quran
//
//  Attribution tab cards (Android StudioWatermarkMilestonesCard, StudioClosingDuaSection).
//

import Localization
import SwiftUI

struct AyahStudioWatermarkCard: View {
    @ObservedObject var viewModel: AyahShareImageViewModel
    @ObservedObject var tracker: RecitationMilestoneTracker
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(lChoice(kn: "ವಾಟರ್‌ಮಾರ್ಕ್ ಮತ್ತು ಮೈಲಿಗಲ್ಲುಗಳು", en: "Watermark & Milestones", ar: "العلامة المائية والإنجازات"))
                    .font(.system(size: 14.5, weight: .semibold))
                Spacer()
                if tracker.isFridayMultiplierActive {
                    Label(lChoice(kn: "ಜುಮಾ 2x", en: "Jumu'ah 2x", ar: "الجمعة 2x"), systemImage: "star.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .overlay(Capsule().stroke(accent.opacity(0.45), lineWidth: 1))
                }
            }

            Text(lChoice(
                kn: "ಸ್ವಚ್ಛ ರಫ್ತುಗಳನ್ನು ಅನ್‌ಲಾಕ್ ಮಾಡಲು ಕುರ್‌ಆನ್ ಓದಿ ಅಥವಾ ಕೇಳಿ — ಜಾಹೀರಾತುಗಳು ಅಥವಾ ಪಾವತಿಗಳಿಲ್ಲ.",
                en: "Read or listen to the Quran to unlock cleaner exports — zero ads or payments.",
                ar: "اقرأ القرآن أو استمع إليه لفتح تصديرات أنظف — بلا إعلانات أو مدفوعات."
            ))
            .font(.system(size: 12.5))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 5) {
                Text(statusText)
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundColor(.secondary)
                ProgressView(value: tracker.progressToNext)
                    .tint(accent)
            }

            HStack(spacing: 6) {
                ForEach(AyahCardWatermarkMode.allCases) { mode in
                    let unlocked = tracker.isUnlocked(mode)
                    let selected = viewModel.effectiveWatermark == mode
                    Button { viewModel.selectWatermark(mode) } label: {
                        HStack(spacing: 3) {
                            if !unlocked {
                                Image(systemName: "lock.fill").font(.system(size: 9.5, weight: .bold))
                            }
                            Text(mode.displayName)
                                .font(.system(size: 11.5, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundColor(selected ? .white : (unlocked ? .primary : .secondary))
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selected ? accent : Color(UIColor.tertiarySystemGroupedBackground).opacity(unlocked ? 1 : 0.65))
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityHint(unlocked ? "" : statusText)
                }
            }

            if viewModel.effectiveWatermark == .none {
                Text(lChoice(
                    kn: "ಕ್ರೆಡಿಟ್ ಇರಿಸುವುದರಿಂದ ಇತರರು ಕುರ್‌ಆನ್ ಅನ್ನು ಕಂಡುಕೊಳ್ಳಲು ಮತ್ತು ಪ್ರಯೋಜನವನ್ನು ಹಂಚಿಕೊಳ್ಳಲು ಸಹಾಯವಾಗುತ್ತದೆ.",
                    en: "Keeping attribution on helps others discover the Quran and share the benefit.",
                    ar: "إبقاء النسب يساعد الآخرين على اكتشاف القرآن ومشاركة الفائدة."
                ))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
            }

            #if DEBUG
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        debugChip("+15m") { tracker.addDebugBonus(15 * 60) }
                        debugChip("+1h") { tracker.addDebugBonus(60 * 60) }
                        debugChip("Jumu'ah 2x", selected: tracker.isDebugFridayForced) { tracker.toggleDebugFriday() }
                        debugChip(lChoice(kn: "ಮರುಹೊಂದಿಸಿ", en: "Reset", ar: "إعادة ضبط")) {
                            tracker.resetDebugProgress()
                            viewModel.applyWatermark(.fullBadge)
                        }
                    }
                }
            #endif
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .confirmationDialog(
            lChoice(kn: "ನಿರಂತರ ಪುಣ್ಯದಲ್ಲಿ ಪಾಲ್ಗೊಳ್ಳಿ", en: "Share in Ongoing Reward", ar: "شارك في الأجر المستمر"),
            isPresented: $viewModel.showNoBadgeDialog,
            titleVisibility: .visible
        ) {
            Button(lChoice(kn: "ಸರಳ ಲಿಂಕ್ ಇರಿಸಿ", en: "Keep Minimal Link", ar: "إبقاء رابط مختصر")) {
                viewModel.applyWatermark(.minimalText)
            }
            Button(lChoice(kn: "ಪೂರ್ಣ ಬ್ಯಾಡ್ಜ್ ಇರಿಸಿ (QR)", en: "Keep Full Badge (QR)", ar: "إبقاء الشارة الكاملة (QR)")) {
                viewModel.applyWatermark(.fullBadge)
            }
            Button(lChoice(kn: "ಆದರೂ ಮರೆಮಾಡಿ", en: "Hide Anyway", ar: "إخفاء على أي حال"), role: .destructive) {
                viewModel.applyWatermark(.none)
            }
        } message: {
            Text(lChoice(
                kn: "ಸಣ್ಣ ಬ್ಯಾಡ್ಜ್ ಸೇರಿಸುವುದರಿಂದ ವೀಕ್ಷಕರು ಆ್ಯಪ್ ಅನ್ನು ಕಂಡುಕೊಂಡು ಕುರ್‌ಆನ್ ಕೇಳಲು ಮತ್ತು ಹಂಚಿಕೊಳ್ಳಲು ಸಾಧ್ಯವಾಗುತ್ತದೆ — ಇದು ನಿಮಗೆ ಸದಕಾ ಜಾರಿಯಾ ಆಗಬಹುದು, ಇನ್ ಶಾ ಅಲ್ಲಾಹ್.\n\nನೀವು ಬಯಸಿದರೆ ಈ ಹಂಚಿಕೆಗೆ ಎಲ್ಲಾ ಬ್ಯಾಡ್ಜ್‌ಗಳನ್ನು ಮರೆಮಾಡಬಹುದು.",
                en: "Including a small badge helps viewers discover and install the app to listen and share Qur'an reels — which can become Sadaqah Jariyah for you, in sha Allah.\n\nYou can still hide all badges for this share if you prefer.",
                ar: "إضافة شارة صغيرة تساعد المشاهدين على اكتشاف التطبيق وتثبيته للاستماع إلى مقاطع القرآن ومشاركتها — وقد تكون صدقة جارية لك إن شاء الله.\n\nيمكنك إخفاء جميع الشارات لهذه المشاركة إن أردت."
            ))
        }
    }

    private var statusText: String {
        guard let next = tracker.nextTargetPoints else {
            return lChoice(kn: "ಎಲ್ಲಾ ಕ್ರೆಡಿಟ್ ಹಂತಗಳು ಅನ್‌ಲಾಕ್ ಆಗಿವೆ", en: "All attribution tiers unlocked", ar: "تم فتح جميع مستويات النسب")
        }
        let have = RecitationMilestoneTracker.formatDurationCompact(tracker.points)
        let need = RecitationMilestoneTracker.formatDurationCompact(next)
        return lChoice(kn: "\(have) / \(need) ಮುಂದಿನ ಹಂತಕ್ಕೆ", en: "\(have) / \(need) to next tier", ar: "\(have) / \(need) للمستوى التالي")
    }

    private func debugChip(_ title: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? accent : Color(UIColor.tertiarySystemGroupedBackground)))
                .foregroundColor(selected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

struct AyahStudioClosingDuaCard: View {
    @ObservedObject var viewModel: AyahShareImageViewModel
    let accent: Color
    @FocusState private var nameFocused: Bool

    private var config: ClosingDuaConfig { viewModel.closingDua }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(lChoice(kn: "ಸಮಾಪನ ದುಆ ಕಾರ್ಡ್ (ಔಟ್ರೋ)", en: "Closing Du'a Card (Outro)", ar: "بطاقة الدعاء الختامي"))
                        .font(.system(size: 14.5, weight: .semibold))
                    Text(lChoice(
                        kn: "ಆಯತ್ ಪಠಣ ಮುಗಿದ ನಂತರ ಸಮಾಪನ ಚೌಕಟ್ಟಿಗೆ ನಿಧಾನವಾಗಿ ಬದಲಾಗುತ್ತದೆ.",
                        en: "Gently crossfades onto a closing frame after the Ayah recitation ends.",
                        ar: "ينتقل بهدوء إلى إطار ختامي بعد انتهاء تلاوة الآية."
                    ))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if config.isEnabledAndValid {
                    Text(String(format: "%.1fs", config.durationSec))
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(accent.opacity(0.14)))
                        .foregroundColor(accent)
                }
            }

            Picker("", selection: $viewModel.closingDua.mode) {
                ForEach(ClosingDuaMode.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)

            if config.mode == .parentsAndAll {
                chips(ClosingDuaPreset.allCases, selected: config.preset) { viewModel.closingDua.preset = $0 }
            }

            if config.mode == .customDeceased {
                chips(DeceasedDuaTemplate.allCases, selected: config.deceasedTemplate) { viewModel.closingDua.deceasedTemplate = $0 }

                VStack(alignment: .leading, spacing: 4) {
                    TextField(
                        lChoice(kn: "ಉದಾ., ಅಬ್ದುಲ್ಲಾ", en: "e.g., Abdullah", ar: "مثال: عبدالله"),
                        text: Binding(
                            get: { viewModel.closingDua.deceasedName },
                            set: { viewModel.closingDua.deceasedName = String($0.prefix(ClosingDuaConfig.maxNameLength * 2)) }
                        )
                    )
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(UIColor.tertiarySystemGroupedBackground)))
                    .accessibilityLabel(lChoice(kn: "ಮರಣಹೊಂದಿದವರ ಹೆಸರು", en: "Name of Deceased", ar: "اسم المتوفى"))

                    Text(config.isValid
                        ? "\(config.sanitizedName.count)/\(ClosingDuaConfig.maxNameLength)"
                        : lChoice(
                            kn: "ವೈಯಕ್ತಿಕ ಸಮಾಪನ ದುಆ ಕಾರ್ಡ್ ಸೇರಿಸಲು ಹೆಸರನ್ನು ನಮೂದಿಸಿ.",
                            en: "Enter a name to include the personalized closing Du'a card.",
                            ar: "أدخل اسمًا لإضافة بطاقة الدعاء الختامي."
                        ))
                        .font(.system(size: 11))
                        .foregroundColor(config.isValid ? .secondary : .red)
                }

                Picker("", selection: $viewModel.closingDua.gender) {
                    ForEach(DeceasedGender.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            if let lines = config.buildLines() {
                VStack(spacing: 6) {
                    Text(lines.headerLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundColor(accent)
                    Text(lines.standardArabicText)
                        .font(.system(size: 17, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .environment(\.layoutDirection, .rightToLeft)
                    if !lines.translationText.isEmpty {
                        Text(lines.translationText)
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { viewModel.previewingClosingDua.toggle() }
                    } label: {
                        Text(viewModel.previewingClosingDua
                            ? lChoice(kn: "ಆಯತ್‌ಗೆ ಹಿಂತಿರುಗಿ", en: "Back to Verse", ar: "العودة إلى الآية")
                            : lChoice(kn: "ಅಂತಿಮ ಕಾರ್ಡ್ ಪೂರ್ವವೀಕ್ಷಣೆ", en: "Preview End Card", ar: "معاينة البطاقة الختامية"))
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(viewModel.previewingClosingDua ? accent : accent.opacity(0.12)))
                            .foregroundColor(viewModel.previewingClosingDua ? .white : accent)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
            }
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }

    private func chips<Item: Identifiable & Hashable>(
        _ items: [Item],
        selected: Item,
        select: @escaping (Item) -> Void
    ) -> some View where Item: CaseIterable {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items) { item in
                    let isSelected = item == selected
                    Button { select(item) } label: {
                        Text(label(item))
                            .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(isSelected ? accent : Color(UIColor.tertiarySystemGroupedBackground)))
                            .foregroundColor(isSelected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func label(_ item: some Any) -> String {
        switch item {
        case let preset as ClosingDuaPreset: preset.displayName
        case let template as DeceasedDuaTemplate: template.displayName
        default: ""
        }
    }
}

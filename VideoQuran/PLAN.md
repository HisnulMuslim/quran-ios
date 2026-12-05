# Video Quran for iOS: port plan

The Android app (`quran-android/videoquran`, package `com.quran.video`, about 35k lines of Kotlin/Compose) is being ported to iOS as a second app in this repo. Like the Android module, which reuses `:feature:sharestudio`, `:common:audio` and the other shared modules, the iOS app reuses the QuranEngine Swift packages from this repo.

## Architecture

| Concern | Android | iOS |
|---|---|---|
| Project | `videoquran` Gradle module | `VideoQuran/VideoQuran.xcodeproj`, linked to the local package `..` |
| Bundle id | `com.quran.video` | `com.quran.video` (debug: `com.quran.video.debug` planned) |
| UI | Jetpack Compose | SwiftUI, iOS 17+ |
| Arabic text | bundled `quran.ar.uthmani.v2.db` | `QuranResources.quranUthmaniV2Database` (already in the package) |
| Translations | `ReelsTranslationCatalog` + `translations_reels.json` | `VQTranslationCatalog` + the same JSON; installs through `TranslationsDownloader` and `GRDBActiveTranslationsPersistence` |
| Offline English | bundled `quran.ensi.db` | the same file in `Resources/`, registered on first launch |
| Audio + timings | `ReelsAudioPlayer`, `PreviewAudioController` | `VQAudioPlayer` on `AyahVideoExporter.resolveAudio` + `buildPreviewSession` (gapless and gapped, with ayah cues) |
| Share image/video | `:feature:sharestudio` | `AyahShareImageViewController` (QuranViewFeature/ShareImage) |
| Reciters | catalog + `audio_updates` | `DynamicReciterCatalog` + `AudioUpdater` |
| Daily verse / Preview feed | `daily_verses.json` | the same JSON, bundled + remote refresh with TTL |

The source lives in a single file-system-synchronized group (`VideoQuran/VideoQuran/`). Files added there are compiled automatically, with no project edits.

## Phases

### Phase 1: MVP (this pass)
- App shell: 3 tabs (Quran, Preview, My Videos), light/dark theme, container and bootstrap
- First-run language onboarding: 9 translations (en bundled; ur, ml, ta, hi, kn, bn, id, tr downloadable) or Arabic only
- Surah index grouped by Juz, Daily Verse card, search (surah name/number, `2:255`, translation text)
- Ayah reader: Arabic + translation / translation only / Arabic only, font sizes, tap to select an ayah range
- Recitation: play a surah or selected range with any reciter, current-ayah highlight and auto-scroll, lock-screen controls
- Video Mode: full-screen stage that shows the current ayah synced to audio over a gradient backdrop
- Share as Image / Share as Video through the existing share studio; exported videos are saved to My Videos
- My Videos: list, play, share, delete

### Phase 2: reading companion
- Mushaf page reader (reuses QuranImageFeature pages)
- Bookmarks, tags and reading journal (`ReelsBookmarksStore`, `ReelsReadingJournalSheet`)
- Jump dialog (surah / juz / page / ayah)
- Word-by-word highlighting in Video Mode (`ReelsWordTimingEngine`, `word_alignment.db`)
- Playback speed, repeat modes and the learning/repeat sheet
- Offline audio manager (reuse AudioDownloadsFeature)

### Phase 3: habits and notifications
- Khatmah plans with Hijri calendar and reminders (`ReelsKhatmahPlan`, `ReelsKhatmahSheet`)
- Prayer-time calculator and city presets (`ReelsPrayerTimeCalculator`)
- Night recitation playlist (As-Sajdah, Al-Mulk, Ayat al-Kursi, end of Al-Baqarah, the three Quls)
- Daily verse local notifications (UNUserNotificationCenter replaces WorkManager/BroadcastReceiver)

### Phase 4: polish and release
- Preview feed with remote video backgrounds per entry (`backgroundId`), autoplay and caching
- Firebase Analytics/Crashlytics (needs a `com.quran.video` GoogleService-Info.plist, kept out of git)
- App Store assets: a 1024px icon (the current icon is upscaled from Android's 512px icon), screenshots, privacy manifest
- Cache manager, app info/credits screen, localization

## Risks and open questions
- **Remote endpoints:** the app uses the production `data/api/*` URLs. Android also has `api-test` variants; a debug switch is a Phase 4 item.
- **Large share studio:** QuranViewFeature pulls in the full reader feature graph. If app size matters, ShareImage can later move into its own package target.
- **Word timings:** iOS has no `word_alignment.db` consumer yet. Phase 2 needs a port of the Kotlin engine.

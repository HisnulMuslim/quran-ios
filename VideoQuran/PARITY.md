# Video Quran: Android → iOS parity checklist

> **Design rule (decided 2026-12-04):** features, flows, business logic, backend JSON, labels and brand
> (emerald/gold palette, dark styles, Quran fonts, surah banner, ambient video backdrops) match Android.
> UI chrome is native iOS: TabView, large-title NavigationStack, `.searchable`, grouped Form settings,
> swipe actions/context menus, segmented pickers. Immersive screens (Reader, Video Mode, For You)
> keep their custom chrome, as Apple Books and Photos do. "Parity" below means same capability,
> not same pixels.

Spec sources: the running Android app (`com.quran.video.debug` on the Pixel 9 Pro XL emulator), `videoquran/src/main/res/values/strings.xml`, and the Antigravity handoff notes. Every label below is Android's exact string.

Status: ✅ matches Android · 🟡 partial · ⬜ not started

## 1. App shell and theme
| Item | Android | Status |
|---|---|---|
| Tabs | Quran · For You · My Videos | ✅ |
| Light palette | `#F6F4EE` background, `#0E4A38` emerald | ✅ |
| Dark styles | Obsidian Emerald (`#101212`), Smoked Espresso (`#110F0D`) | ✅ |
| App Theme | System / Light / Dark | ✅ |
| Onboarding | Choose Your Quran Language, 2-column grid, Arabic Only tile, Download & Continue | ✅ |

## 2. Today and Quran tabs

4 tabs: **Today · Quran · For You · My Videos**. Today holds every home card below; Quran is the Juz'-grouped surah index alone. Readers opened from cards, notifications and widgets return to Today; from the index, to Quran.
| Item | Android | Status |
|---|---|---|
| Top bar | Video Quran · Save/Tag · Search · Languages (`EN` pill) · Appearance · More | ✅ |
| More menu | Saved & Tags · Jump to Ayah · My Qur'an Journal · Monthly Reading Plan · Rate App · Share App · Contact Us · More Apps · About Us · About Sources | ✅ |
| Monthly Plan card | MONTHLY PLAN · Juz' 1 · 5/604 · Manage; After Fajr · Ready now; 5 prayer slots; Read p. 5–8 / Listen | ✅ |
| Daily verse card | FRIDAY REMINDER / DAILY VERSE / FEATURED pill · `Al-Kahf • 18:10 ›` · play · reminder bell · Another verse; Arabic; translation; Share as Image / Share as Video | ✅ |
| Before Sleep card | Recite before you sleep (from its start time → Fajr), Recite along; ⋯ menu: Customize / Hide for tonight (Undo bar); first on Home while pending, a one-line "Recited tonight · Play again" row below the reading cards once done | ✅ Plays the fixed-order playlist in Video Mode (Quls ×3 with a 4 s pause before each repeat); marks the night done; same Home order and menu |
| Surah index | `Juz' N` sections with start marker (`Al-Baqarah 2:142`), number circle, clean English name, `Makki • 7 Verses`, Arabic name | ✅ |
| Search | Surahs / Matching Ayahs sections, prompt "Type an Ayah reference (e.g. 2:255), word, or Surah name" | ✅ |

## 3. Reader
| Item | Android | Status |
|---|---|---|
| Paging | Mushaf page pager, 604 pages, right-to-left | ✅ |
| Header | `1. Al-Fatihah ⌄` / `Page 1 • Juz 1 • English`; Jump · Translations · Settings | ✅ |
| Surah banner | Ornamental frame, `Surah Al-Fatihah`, `Makki • 7 Ayahs` | ✅ |
| Ayah row | Arabic with ayah-end number, translation with footnote markers, layout Divider/Bands/Cards/Left Bar | ✅ |
| Tap | Toggles immersive mode with a `Page 1 • Juz 1` pill | ✅ |
| Long-press | Selects an ayah; selection bar `Selected 1:3 • 1 ayah` · Save/Tag · Copy · Clear | ✅ |
| Bottom bar | Play 1:1 · Video · reciter ⌄ · Learning & Hifz Repeat · Save/Tag; Share as Image · Share as Video | ✅ |
| Playback | Highlight and auto-page while reciting | ✅ |
| Word-by-word highlight | `word_alignment.db` | 🟡 Video Mode and For You (Android scope), amber active word. Works for gapless reciters with schema-v2 timings; legacy DBs for Idrees Abkar, Minshawi Murattal and Yasser Dussary are upgraded from files.quran.app on first play. QDC `_wbw` reciters are not in the iOS catalog |

## 4. Video Mode
| Item | Android | Status |
|---|---|---|
| Top bar | ✕ · `1. Al-Fatihah ⌄ / Ayah 3 / 7 · p. 1` · hide translation · Save · Fullscreen · Share | ✅ |
| Silent / Audio toggle | Silent = tap verse for next | ✅ Hifz eye, tap to reveal, progress ring |
| Backdrop | Auto Ambient Video · Calm Gradient · Still Photos · Ambient Loop Videos | ✅ |
| Controls | range chip · Repeat · Prev · Play/Pause · Next · Sleep timer; reciter · translation · Background · Size −/+ | ✅ |
| Gestures | tap = fullscreen, double-tap left/right/center, horizontal swipe | ✅ |

## 5. For You
| Item | Android | Status |
|---|---|---|
| Feed | Vertical pager over curated verses with per-verse video backgrounds | ✅ |
| Top bar | `All ⌄` topics (All, Mercy, Sabr & Peace, Dua & Tawbah, Short Surahs) · `1× Next / 3× Next / ∞ Loop` · translation · mute | ✅ |
| Side actions | Share · Edit · Save · Read | ✅ |
| Footer | `At-Taghabun • 64:11 التغابن`, reciter pill with Auto, progress bar | ✅ |

## 6. My Videos
| Item | Android | Status |
|---|---|---|
| Generated Videos | List of exported videos | ✅ |
| Create card | Create your first Quran video · Select Ayahs (Surah, Start/End Ayah steppers, 1/2/3/5 Ayahs chips) · Create Video | ✅ |

## 7. Sheets and screens
| Item | Status |
|---|---|
| Settings sheet: General / Reading / Audio tabs (App Theme, Dark Style, Reading Theme Light/Cream/Sage/Slate/Dark, Text Sizes, Arabic Script Font Hafs Bold/Kitab/Naskh/System, Text Mode, Ayah Layout, Default Reciter, Default Playback Speed) | ✅ |
| Quran Translations sheet (Arabic Only + list with native name • English name, Download/Downloaded, Refresh list) | ✅ |
| Saved & Tags (All, Read Later, Memorize, Study, Make Video; notes; Read/Practice/Video/Edit; Manage Tags) | ✅ |
| Jump to Ayah (Page Number 1–604 OR Surah & Ayah; Share as Video · Go) | ✅ |
| About Us / About Sources / Rate / Share / Contact | ✅ |
| Learning & Hifz Repeat (range presets, repeat each ayah/range, recite-after-me pause, speed) | ✅ |
| Offline Audio Manager (reciter stats, per-surah download/remove, Download All, Remove All) | ✅ |
| My Qur'an Journal (private on-device time log, 60 s idle timeout, daily goal, last 7 days, Jumu'ah time) | ✅ Same clock as the watermark tiers (shared RecitationMilestoneTracker, Android keys and log format); the old reading_journal.json is imported once |
| Monthly Reading Plan (Khatmah, prayer times, reminders, My Plans) | ✅ Reader "Finish block" banner not ported |
| Daily Verse Reminder notifications (time, Preview Reminder, Share as Video / Share as Image actions; tapping opens For You on the day's reel with its reciter and background, like Android ACTION_PREVIEW) | ✅ iOS queues the next 7 days ahead and refreshes on launch |
| Before Sleep settings: on/off switch, When to show = After Isha (+30/60/90/120) or Set time (time picker), "Tonight: X until Fajr (Y)", optional bedtime reminder notification (off by default; skips nights recited or hidden), recitations; Settings row shows the schedule + "Schedule & reminder" link | ✅ |
| Home Screen widget "Today" (small/medium/large: next prayer + live countdown; plan block / Before Sleep / Continue Reading with Read button; no configuration, follows app settings) + Lock Screen "Next Prayer" (iOS only); add from Settings › Add a widget (Android: one-tap pin via the launcher; iOS: guide with live previews, as iOS has no pin API) and a one-time "Add widget" tip after creating the first plan | ✅ |
| Home Screen widget "Prayer Times" (small/medium/large: Fajr, Sunrise and the five prayers with the Hijri date; next highlighted with a live countdown, a prayer begun in the last 30 min reads "Now", switches to tomorrow 30 min after Isha) + Settings › Hijri date adjustment (−2…+2 days, used by the widget) | ✅ |
| Prayer Times page (a full page, not a sheet; opened from a Home row showing the next prayer, Settings and both widgets): the day's times with the Hijri date and next-prayer countdown, the plan block under each Salah (Read) and Before Sleep under Isha (Recite; at the top after Isha), City & method, Hijri adjustment, "follow your local masjid" note | ✅ |
| Before Sleep in Video Mode: progress label in the player panel, in place of the range pill so nothing covers the ayah ("Before Sleep · 3 of 5 · Ayat al-Kursi · Round 2 of 3"); Next / Previous move ayah by ayah inside a step and on to the next / previous step, never out of the list; between Quls rounds an 8 s prompt "Blow into your hands and wipe over your body · Round 2 of 3 starts in 8" with Continue; at the end a silent completion card with the sleeping dua (Bukhari 6324) and Done, which closes Video Mode | ✅ |
| Recitations page (a full page, not a sheet; "All recitations" on the Today card, notifications, Settings): Sunnah recitations (Before Sleep, Morning & Evening, Ruqyah) and My routines with Play, "On Today" for the active ones, New routine; each routine's settings opens as a page too (a sheet over Video Mode). The Today Recitations card shows only the active ones: Before Sleep and Morning & Evening while on, and every routine of your own | ✅ |
| Ruqyah settings: "Blow over" Yourself / Water (water: "Blow" after each recitation and the pause card reads "Blow lightly into the water"; nafth explained; reciting over water labelled a practice of the Salaf, not a stated Sunnah), "Time to blow" 5–60 s (default 8, 15 over water unless changed; Continue goes on sooner), "Show in Recitations card" (off by default) puts Ruqyah in the Recitations card on Today | ✅ |
| My routines: the same "Blow over" Yourself / Water and "Time to blow" per routine (shown once any recitation has Blow; saved with the routine, older routines read as Yourself · 8 s); copying Ruqyah takes its water and time settings | ✅ |
| My routines: "Show in Recitations card" switch per routine, off for a new routine (routines saved before it stay on); always listed in All recitations and the Recitations widget | ✅ |
| Clear Cache (Caches + tmp only; keeps My Videos and downloads) | ✅ |
| Pinch-to-zoom (Reader: stepped text size like Kannada Quran iOS; Video Mode: continuous 18–64 like Android) | ✅ |

## 8. Share Studio (shared with Kannada Quran, as on Android)
| Item | Status |
|---|---|
| Tabs: Video = Style · Audio & Range · Attribution; Image = Style · Attribution | ✅ |
| Bottom bar: Save · Export & Share | ✅ |
| Watermark & Milestones: Full Badge (QR) / Minimal Credit (45 min) / No Badge (3 h), Jumu'ah 2x, progress, unlock toast, debug chips | ✅ Tracker counts foreground activity (touch within 60 s) and recitation playback in both apps |
| "Share in Ongoing Reward" dialog (Keep Minimal Link / Keep Full Badge / Hide Anyway) | ✅ |
| Closing Du'a outro: Off / Preset Du'a (8) / For Deceased (3 templates, name, gender), Preview End Card, audio fade | ✅ 0.52 s crossfade into the end card |
| Accompanying Text (Media Only / Link Only / Full Text) | ✅ |
| Background generation: "Background" button + hint, progress row with Cancel in My Videos, "Quran video ready • Tap to view or share" / "Video export failed" notifications | ✅ iOS 26+: continued-processing task (system progress UI, cancellable there; CPU rendering while backgrounded). iOS 17–25: ~30 s after leaving the app, then "Open the app to finish" and it resumes on return |
| My Videos: inline create card only when empty; "+" toolbar → Create Video sheet ("Open in Edit Studio") | ✅ |
| My Videos gallery shared with Kannada Quran (studio toolbar button + Settings → My Videos on iOS and Android) | ✅ |
| Ayah Range "Change" row in Audio & Range ✅; Highlight word with audio in exports | 🟡 |

## 9. Gaps found by label sweep (2026-12-04)
Every label the Android app uses was checked against the iOS sources.
| Item | Android | Status |
|---|---|---|
| Continue Reading on Home: full card when no Khatmah plan; with a plan, a slim row under the plan card only when the last-read page is more than one page from the plan's page (not right after a Khatmah) | ReelsMainActivity | ✅ |
| Clear Cache blocked while a video export runs ("Wait until the active video export finishes") | ReelsReaderSheets | ✅ |
| Video Mode Bismillah line on ayah 1 (not 1:1 or 9:1), lit while the basmala is recited | ReelsVideoModeStage | ✅ |
| Search empty state: prompt + "Quick Picks & Popular Topics" chips; "No matching Surahs or Ayahs found" | ReelsMainActivity | ✅ |
| Khatmah reader banner: "<block> completed!" · Next Block · Share Reflection | ReelsMainActivity | ✅ |
| Video Mode Hifz: hide text, "Tap to reveal" | ReelsVideoModeStage | ✅ |
| Learning Repeat: "Choose Ayah" picker, "Restrict playback to range" | ReelsLearningRepeatSheet | ✅ |
| Audio Manager "Check for updates" (refresh outdated audio/timing files) | ReelsAudioManager | ✅ |
| Translations "N update(s) available" banner · Update All | ReelsReaderSheets | ✅ |
| For You: one-time "It is better to let the ayah finish" hint on mid-ayah swipe; "Paused • Tap card to resume" | PreviewTabScreen | ✅ |

| Reading plan: the circle is the tick (tap again to un-tick); every plan-screen tick and un-tick asks first and has no Undo; in the reader, counts the app makes on its own (swipe finishing a block, Finish row, leaving the last page, recitation end) show "… · Undo", "Fajr · page 2 of 4" in the reader, last page counted on leaving after ≥ 20 s or once its last ayah is recited; "Restart Page 1" removed (Settings › Current Page covers it) | ReelsKhatmahSheet · ReelsMainActivity (both platforms) | ✅ |
| Monthly Reading Plan renamed "Reading Plan" everywhere (titles, Home card label, notification channel) | ✅ |
| Prayer location: "Use my location" (Prayer Times page and Reading Plan settings) saves exact coordinates for wherever the user is, desert or road; named in the app's language, or "24.00°N, 39.60°E" where there is no place name. Runs only when tapped. Picking a listed city replaces it. One prayer setting feeds Prayer Times, both widgets, Reading Plan reminders and Before Sleep | ✅ |
| Prayer Times page after midnight: the Isha line shows the coming evening's Before Sleep; last night's, if not yet recited, shows at the top until Fajr | ✅ |
| Video Mode controls: the ayah area is measured between the bars showing (no text under the top bar, mode switch or player); single tap shows / hides at once (a second tap close behind undoes it and acts as the double tap); while reciting, controls hide after 4 s untouched, leaving only the Before Sleep step (or surah · ayah) and a progress line at the top; a pause, a sheet or a Before Sleep card brings them back | ✅ |
| Before Sleep settings in plain sight: "Customize" on the Home card (and an icon on the done-tonight line), and tapping the Before Sleep label in the player opens them | ✅ |

## 10. Motivation layer (iOS first, 2026-12-06): Android ✅ mirrored on `feature/vq-motivation-layer` (quran-android)

Built on iOS first. Android still has to get it (`videoquran`; keep the same pace raw values, preference keys and wording). Status below is Android's.

| Item | iOS source | Android |
|---|---|---|
| Gentle paces "2 Pages a Day" (`daily_2`) / "1 Page a Day" (`daily_1`), default name "Gentle Khatmah" | VQKhatmah | ✅ |
| Gentle paces after each Salah: the user picks which Salah(s) to read 1 page after (survey result, setup form, plan settings); defaults Fajr (1 page) and Fajr & Maghrib (2 pages); plans saved before keep Fajr (& Dhuhr). Stored as `salahs` on the plan | VQKhatmah (`resolveSalahs`, `salah(forBlock:)`), VQGentleSalahPicker | ✅ |
| Single daily block anchored to a Salah: "Read After" Fajr…Isha or Set Time (`dailyAnchor`, nil = fixed time); reminder after that Iqamah + buffer | VQKhatmah · VQKhatmahViews | ✅ |
| Plan math line ("4 pages after each Salah = 1 Juz’ a day = the whole Qur’an in a month", "N Khatmahs a year", "Just 1 page a day = … months") on setup and the Home card | VQMotivation | ✅ |
| Next landmark: "Today you reach Ayat al-Kursi" / "6 pages to Juz’ 4 · ~2 days"; also in today's reminder | VQMotivation · VQKhatmah | ✅ |
| Hasanat estimate: letters × 10 (Tirmidhi 2910), Uthmani letters 0621–063A, 0641–064A, 0671, 06C1, 06CC (1:1 = 19, 1:2 = 17: dagger alif not counted); bundled `letter_counts.json` from `VideoQuran/scripts/generate_letter_counts.py` (copy the same file to Android assets); "≈ N hasanat in this block"; on by default, hide switch `showHasanat` | VQMotivation | ✅ |
| Virtue lines when the block's pages hold Ayat al-Kursi (Muslim 810), end of Al-Baqarah (Bukhari 5009), first ten of Al-Kahf (Muslim 809), Al-Fatihah (Bukhari 4474), Al-Mulk (Tirmidhi 2891), Al-Ikhlas (Bukhari 5013), Al-Falaq/An-Nas (Muslim 814), Al-Baqarah (Muslim 780), Al ‘Imran (Muslim 804) | VQMotivation (`VQVirtue`) | ✅ |
| Plan reminders: one extra line, virtue → hasanat → plan math | VQKhatmah · VQMotivation | ✅ |
| Days with the Qur’an (never resets, no streaks): plan block, Before Sleep, Al-Kahf or ≥ 60 s Journal time marks the day; week dots + "N days with the Qur’an this month" on the plan card | VQQuranDays | ✅ |
| Block finished in the reader opens the same sheet (block title, week, "Which ayah stayed with you?", Next Block) instead of the "completed! · Share Reflection" banner; picked ayah kept per day (`keptAyahs`) | VQReaderView · VQQuranDays | ✅ |
| Day-complete sheet: Alhamdulillah · days this month · week dots · Bukhari 6464 · rotating closing ayah (29:69, 13:28, 94:5, 2:152) · "Which ayah stayed with you?" → share as video (Muslim 1893) | VQQuranDays | ✅ |
| Jumu’ah card: Al-Kahf from Thursday Maghrib to Friday Maghrib; virtue (Sahih al-Jami’ 6470), salawat / du’a hour line (Abu Dawud 1047/1048); Read · Recite along (done on reaching 18:110); ⋯ Remind Me Every Friday (after Fajr Iqamah) · Hide This Friday (Undo); done line "Done this Friday · Play again"; replaces the FRIDAY REMINDER daily verse while on; ⋯ Recite in 5 Parts Across the Day (balanced by letters, "Part N of 5 · 18:a–b"); ⋯ Remind Me of the Du’a Hour (an hour before Maghrib); tapping the Friday reminder opens Al-Kahf | VQFriday | ✅ |
| "My Qur’an Journal" → "My Qur’an Journey": week story, Days with the Qur’an, Khatmah path (30 Juz’), Surah map (114), Hasanat, Time, Gentle daily goal, Clear Journey History | VQJournal | ✅ |
| Journey: month calendar (Gregorian + Hijri) of days; This Month’s Recap card (kept ayah, days, surahs) shared as image, ayah as video | VQMonthlyRecap | ✅ |
| Community counts (backend `VideoQuranCommunity` module, `https://api.hisnulmuslimdua.com/api/vq/`): heartbeat every 60 s while Reader / Video Mode is on screen, ayahs batched to `ayahs-read`, Al-Kahf `kahf_complete`; "N reading the Qur’an now" (≥ 20) else "Together today: N ayahs read" (≥ 500), "N read Al-Kahf today" (≥ 10); hidden when unreachable | VQCommunity | ✅ (`platform: "android"`) |
| Home row "My Qur’an Journey" below Prayer Times: "N days this month · M of 114 surahs" (surahs once there are any; empty: "Your journey starts with a single ayah"), compact week dots when no Reading Plan card is showing; opens the Journey. Built on Android first (`JourneyHomeRow`) | VQJournal (`VQJourneyHomeRow`) · VQQuranHomeView | ✅ |
| 4 tabs (Today · Quran · For You · My Videos): home cards on Today plus a "Read the Qur'an" card (114 surahs · 30 juz' · 604 pages; Browse Surahs → Quran tab, Jump to Ayah), surah index alone on Quran (title "Quran"); each tab its own reader stack; Prayer Times page on Today. Built on Android first (`ReelsHomeTab.HOME`, `ReadQuranHomeCard`) | VQRootView · VQRouter (`homePath`) · VQQuranHomeView (`mode`, `VQReadQuranCard`) | ✅ |
| Today layout: header line (weekday · Hijri date · city, next prayer + countdown; opens Prayer Times) replaces the Prayer Times card; Continue Reading folds into the Read the Qur'an card (Resume, Browse Surahs, Jump to Ayah) when there is no plan; with a plan, the plan card resumes it and a page read outside it is one "Also reading · At-Tahrim 66:1 · Juz' 28 · Resume ›" row at the bottom of the Read card, with no big Resume button; Journey and Saved & Tags share a row of tiles once anything is saved. Built on Android first (`TodayHeaderLine`, `JourneyHomeTile`) | VQTodayHeaderLine · VQReadQuranCard · VQHomeTile | ✅ |
| Plan survey before a new Reading Plan: why · how often now ("No judgment") · how you read (~min/page: fluent 1.5, slow 3, translation 4, listening 1.5) · after each Salah or once a day + 5/10/20/30+ min → suggested pace on the ladder 1 page → 2 → 120 → 60 → 30 days (capped by habit; Reconnect ≤ 5/day); Ramadan targets the day before 1 Ramadan when it fits, else says what it would take; Lighter / A bit more; optional intention kept per plan on the device, shown on the plan card and the day-complete sheet; Set it up myself / Adjust details open the form (prefilled). Built on Android first (`ReelsPlanSurvey`) | VQPlanSurvey · VQKhatmahViews · VQQuranDays | ✅ |
| Survey, more: Once a day asks Read after Fajr · Dhuhr · Asr · Maghrib · Isha · Set time (written to the existing Read After anchor / daily time); result shows HOW IT ADDS UP (e.g. 4 pages after each Salah · × 5 Salah = 20 pages a day · 20 pages = 1 Juz’ · 30 days = the whole Qur’an · Only ~6 min after each Salah) and, for people reading daily or a few times a week (not Reconnect), "The way many finish every month" with Try it. Built on Android first | VQPlanSurvey | ✅ |
| Survey 4-pages offer for everyone: in Ramadan or the last two weeks of Sha'ban (Hijri), or when the user picks Prepare for Ramadan, a main KHATMAH IN RAMADAN card (4 pages after each Salah × 5 = 1 Juz’ a day · 30 days of Ramadan = the whole Qur’an · Try it) above HOW IT ADDS UP; otherwise "The way many finish every month" for regular readers and a gentle "When you’re ready" for Rarely, Starting fresh and Reconnect. Hidden when the plan already is 4 pages per Salah. Built on Android first (`ReelsPlanSurvey.fourPagesOffer`) | VQPlanSurvey (`fourPagesOffer`, `isRamadanSeason`) | ✅ |
| Firebase Analytics, Crashlytics and Cloud Messaging (project com-quran-video; off in debug for Analytics/Crashlytics): topics all_users / debug_testers, push `target` routes home · quran · surah · preview · share_video · share_image · plan · prayer_times · friday_kahf · night · protection · ruqyah · routine · journey · daily_verse · message · url, events home_tab_selected · daily_reminder_toggled · notification_opened. Needs the two GoogleService-Info plists (see VIDEO_QURAN_FIREBASE_PUSH.md). Video export events not logged on iOS yet (shared studio has no hook). Built on Android first (`ReelsPush`, `ReelsFirebaseMessagingService`) | VQFirebase · VQPush | ✅ |

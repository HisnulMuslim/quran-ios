# Video Quran · Firebase and push notifications (Analytics, Crashlytics, Cloud Messaging)

Firebase project: **com-quran-video**. Kannada Quran uses its own project (`com-quran-kannada-firebase`).

## Apps in the project

| Platform | Bundle / package | Config file | Where it goes |
| --- | --- | --- | --- |
| Android release | `com.quran.video` | `google-services.json` (one file for both) | `quran-android/videoquran/` (copy: `quran-confidential-files/google-services[videoquran].json`) |
| Android debug | `com.quran.video.debug` | same file | same |
| iOS release | `com.quran.video` | `GoogleService-Info.plist` | `VideoQuran/VideoQuran/Firebase/` |
| iOS debug | `com.quran.video.debug` | `GoogleService-Info-Debug.plist` (rename the downloaded file) | `VideoQuran/VideoQuran/Firebase/` |

The plists are git-ignored. Keep copies in `quran-confidential-files` as
`GoogleService-Info[videoquran].plist` and `GoogleService-Info-Debug[videoquran].plist`.
Without them the iOS app runs as before with Firebase off (`VQFirebase` logs a warning).

## One-time iOS setup

1. Firebase console → com-quran-video → Add app → iOS, bundle `com.quran.video`, then again for
   `com.quran.video.debug`. Download both plists and put them in place as above.
2. Project settings → Cloud Messaging → Apple app configuration → upload the APNs auth key
   (`AuthKey_7W8GHLGS7R.p8`, team `9VM9B8KX27`) for **both** iOS apps.
3. Apple Developer → Identifiers: enable **Push Notifications** for `com.quran.video` and
   `com.quran.video.debug` (Xcode automatic signing does this on the next device build).

Crashlytics dSYMs upload in Release builds only ("Upload Crashlytics dSYMs" build phase).
Analytics and Crashlytics are off in debug builds on both platforms (`ReelsAnalytics` / `VQFirebase`).

## Who receives pushes

- **iOS:** at launch the app asks for *provisional* permission (no prompt), so pushes reach everyone
  quietly in Notification Center. After their first day with the Qur'an, Today shows one
  "Stay close to the Qur'an" row (`VQNotificationAsk`) that leads to the system prompt for banners.
  Turning on any reminder also asks for banners.
- **Android 13+:** no quiet mode; the same Today row (`ReelsNotificationAsk`) asks for
  POST_NOTIFICATIONS. Older Android shows notifications by default.
- "Not now" hides the row for good.

## Sending a campaign

Messaging → New campaign → Firebase Notification messages.

- **Target:** Topic `all_users` (all release installs, Android + iOS) or `debug_testers` (debug installs).
- **Custom data** `target` picks what a tap opens (same keys on Android `ReelsPush` and iOS `VQPush`):

| `target` | Keys | Opens |
| --- | --- | --- |
| `home` | — | Today |
| `quran` | — | Quran tab |
| `surah` | `surah`, `ayah` | Reader at that ayah |
| `preview` | `surah`, `ayah`, `end_ayah`, `qari_id`, `background_id` | For You on that reel (pinned first with that reciter and background if not in the feed) |
| `share_video` / `share_image` | same as preview | Share studio |
| `plan` | — | Reading Plan (no plan yet → the plan survey) |
| `prayer_times` | — | Prayer Times |
| `friday_kahf` | — | Friday Al-Kahf |
| `night` (`sleep`) | — | Night Recitation setup: what to recite before sleep, and its reminder |
| `protection` (`morning`, `evening`) | — | Morning & Evening Protection setup |
| `ruqyah` | — | Ruqyah |
| `routine` | — | Make a routine of their own (My routines) |
| `journey` | — | My Qur’an Journey |
| `daily_verse` (`reminder`) | — | Settings, with the Daily Verse Reminder switch |
| `message` (`eid`, `announcement`) | `title`, `message` | In-app message with Share |
| `url` | `url` (https only) | Browser |

For `message`, put `title` and `message` in custom data too: Android only passes custom data to
the app when it was in the background.

### Ready-made campaigns

| When | Title | Text | `target` |
| --- | --- | --- | --- |
| ~10 days before 1 Ramadan | Ramadan is coming | Plan your Khatmah: 4 pages after each Salah = the whole Qur’an in Ramadan. | `plan` |
| Any evening, ~1 h after Isha | Sleep with the Sunnah | Al-Mulk and Ayat al-Kursi before you sleep. Set up your Night Recitation. | `night` |
| Morning, after Fajr | Your morning protection | Ayat al-Kursi and the three Quls: set up Morning & Evening Protection. | `protection` |
| Thursday evening | Friday is coming | Light between the two Fridays: recite Surah Al-Kahf. | `friday_kahf` |
| Start of a month | Your month with the Qur’an | See your days with the Qur’an and the surahs you read. | `journey` |
| Any time | One ayah a day | Get a daily verse to share as a video. | `daily_verse` |
| Any time | Your own routine | Put together the surahs you love and play them any time. | `routine` |
| Eid morning | Eid Mubarak | Taqabbal Allahu minna wa minkum. | `eid` (+ `title`, `message`) |

### Testing a route on the iOS simulator (debug builds)

`SIMCTL_CHILD_VQ_PUSH_TARGET=message SIMCTL_CHILD_VQ_PUSH_TITLE=… SIMCTL_CHILD_VQ_PUSH_MESSAGE=… xcrun simctl launch <sim> com.quran.video.debug`
(also `VQ_PUSH_SURAH`, `VQ_PUSH_AYAH`, `VQ_PUSH_URL`). On Android:
`adb shell "am start -n com.quran.video.debug/com.hisnulmuslimdua.reels.ReelsMainActivity --es target plan"`.

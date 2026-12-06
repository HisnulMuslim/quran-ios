//
//  VQFirebase.swift
//  VideoQuran
//
//  Firebase Analytics, Crashlytics and Cloud Messaging (Android ReelsAnalytics + ReelsPush;
//  setup after Kannada Quran's PushNotificationManager).
//
//  Config: GoogleService-Info.plist (com.quran.video) and GoogleService-Info-Debug.plist
//  (com.quran.video.debug) from Firebase project com-quran-video, placed in
//  VideoQuran/VideoQuran/Firebase/. They are git-ignored; keep copies in quran-confidential-files.
//  Without them the app runs as before and Firebase stays off.
//

import Analytics
import FirebaseAnalytics
import FirebaseCore
import FirebaseCrashlytics
import FirebaseMessaging
import UIKit
import VLogging

final class VQFirebase: NSObject {
    static let shared = VQFirebase()

    static let allUsersTopic = "all_users"
    static let debugTestersTopic = "debug_testers"

    private(set) var isConfigured = false

    /// Call once at launch. Registers for remote notifications without asking for permission:
    /// pushes show to people who allowed notifications (for reminders), like Android 13+.
    func configure(_ application: UIApplication) {
        #if DEBUG
        let plistName = "GoogleService-Info-Debug"
        #else
        let plistName = "GoogleService-Info"
        #endif
        guard let path = Bundle.main.path(forResource: plistName, ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path)
        else {
            logger.warning("\(plistName).plist missing; Firebase not configured.")
            return
        }
        if FirebaseApp.app() == nil {
            FirebaseApp.configure(options: options)
        }
        isConfigured = true

        // Android ReelsAnalytics: no analytics or crash reports from debug builds.
        #if DEBUG
        FirebaseAnalytics.Analytics.setAnalyticsCollectionEnabled(false)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(false)
        #else
        FirebaseAnalytics.Analytics.setAnalyticsCollectionEnabled(true)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        #endif

        Messaging.messaging().delegate = self
        application.registerForRemoteNotifications()
    }

    func didRegisterForRemoteNotifications(deviceToken: Data) {
        guard isConfigured else { return }
        Messaging.messaging().apnsToken = deviceToken
    }

    /// A push was tapped: lets Firebase count the open.
    func didOpen(_ userInfo: [AnyHashable: Any]) {
        guard isConfigured else { return }
        Messaging.messaging().appDidReceiveMessage(userInfo)
    }

    // MARK: Analytics (Android ReelsAnalytics.logEvent)

    static func logEvent(_ name: String, _ params: [String: String] = [:]) {
        logger.info("[Analytics] \(name) \(params)")
        #if !DEBUG
        guard FirebaseApp.app() != nil else { return }
        FirebaseAnalytics.Analytics.logEvent(sanitize(name), parameters: params.mapValues { String($0.prefix(100)) })
        #endif
    }

    static func sanitize(_ raw: String) -> String {
        var name = String(raw.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" })
        if let first = name.first, !first.isLetter { name = "e_" + name }
        if name.isEmpty { name = "event" }
        return String(name.prefix(40))
    }
}

extension VQFirebase: MessagingDelegate {
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard fcmToken != nil else { return }
        #if DEBUG
        logger.info("FCM token: \(fcmToken ?? "")")
        let subscribe = Self.debugTestersTopic, unsubscribe = Self.allUsersTopic
        #else
        let subscribe = Self.allUsersTopic, unsubscribe = Self.debugTestersTopic
        #endif
        messaging.subscribe(toTopic: subscribe) { error in
            if let error { logger.warning("FCM subscribe \(subscribe) failed: \(error)") }
        }
        messaging.unsubscribe(fromTopic: unsubscribe) { error in
            if let error { logger.warning("FCM unsubscribe \(unsubscribe) failed: \(error)") }
        }
    }
}

/// QuranEngine's analytics events (downloads, audio, …), sent to Firebase in release builds.
struct VQFirebaseAnalytics: AnalyticsLibrary {
    func logEvent(_ name: String, value: String) {
        VQFirebase.logEvent(name, ["value": value])
    }
}

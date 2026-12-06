//
//  PushNotificationManager.swift
//  QuranEngineApp
//

import AppStructureFeature
import FirebaseCore
import FirebaseMessaging
import QuranViewFeature
import UIKit
import UserNotifications
import VLogging

final class PushNotificationManager: NSObject {
    // MARK: Internal

    static let shared = PushNotificationManager()

    static let allUsersTopic = "all_users"
    static let debugTestersTopic = "debug_testers"

    var onRoute: ((AppDeepLinkRoute) -> Void)? {
        didSet {
            guard onRoute != nil, let route = pendingRoute else {
                return
            }
            pendingRoute = nil
            DispatchQueue.main.async {
                self.onRoute?(route)
            }
        }
    }

    func configure() {
        UNUserNotificationCenter.current().delegate = self

        #if DEBUG
        let plistName = "GoogleService-Info-Debug"
        #else
        let plistName = "GoogleService-Info"
        #endif

        guard let plistPath = Bundle.main.path(forResource: plistName, ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: plistPath)
        else {
            logger.warning("\(plistName).plist missing; Firebase Messaging not configured.")
            return
        }

        if FirebaseApp.app() == nil {
            FirebaseApp.configure(options: options)
        }
        Messaging.messaging().delegate = self

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error {
                logger.error("Notification authorization error: \(error)")
            }
            logger.notice("Notification permission granted: \(granted)")
            DispatchQueue.main.async {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
    }

    func didRegisterForRemoteNotifications(deviceToken: Data) {
        guard FirebaseApp.app() != nil else { return }
        Messaging.messaging().apnsToken = deviceToken
    }

    // MARK: Private

    private var pendingRoute: AppDeepLinkRoute?

    override private init() {
        super.init()
    }

    private func dispatch(route: AppDeepLinkRoute) {
        DispatchQueue.main.async {
            if let onRoute = self.onRoute {
                onRoute(route)
            } else {
                self.pendingRoute = route
            }
        }
    }
}

extension PushNotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Background video export ("Quran video ready" / failed) from the Share Studio.
        if MainActor.assumeIsolated({ AyahVideoExportCoordinator.shared.handle(response) }) {
            completionHandler()
            return
        }
        let content = response.notification.request.content
        let route = AppDeepLinkRoute.parse(
            userInfo: content.userInfo,
            fallbackTitle: content.title,
            fallbackBody: content.body
        )
        #if DEBUG
        print("Push notification tapped. Route: \(String(describing: route)), userInfo: \(content.userInfo)")
        #endif
        if let route {
            dispatch(route: route)
        }
        completionHandler()
    }
}

extension PushNotificationManager: MessagingDelegate {
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        #if DEBUG
        print("FCM registration token: \(fcmToken)")
        messaging.subscribe(toTopic: Self.debugTestersTopic) { error in
            if let error {
                logger.warning("Failed to subscribe to FCM topic \(Self.debugTestersTopic): \(error)")
            }
        }
        messaging.unsubscribe(fromTopic: Self.allUsersTopic) { error in
            if let error {
                logger.warning("Failed to unsubscribe from FCM topic \(Self.allUsersTopic): \(error)")
            }
        }
        #else
        messaging.subscribe(toTopic: Self.allUsersTopic) { error in
            if let error {
                logger.warning("Failed to subscribe to FCM topic \(Self.allUsersTopic): \(error)")
            }
        }
        messaging.unsubscribe(fromTopic: Self.debugTestersTopic) { error in
            if let error {
                logger.warning("Failed to unsubscribe from FCM topic \(Self.debugTestersTopic): \(error)")
            }
        }
        #endif
    }
}

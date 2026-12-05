//
//  AyahVideoExportCoordinator.swift
//  Quran
//
//  Background video generation (Android VideoExportCoordinator + VideoExportService), shared by
//  Kannada Quran and Video Quran: the user can leave the studio while a video is created, sees
//  progress in the app, and gets a local notification when it is ready or fails.
//
//  On iOS 26+ the export is a continued-processing task: it keeps running after the user leaves the
//  app and iOS shows its progress in a system Live Activity (cancellable there). On older iOS the
//  app only gets a short grace period in the background; if that runs out the user is told to
//  reopen the app to finish. Both apps list "<bundle id>.videoExport.*" in
//  BGTaskSchedulerPermittedIdentifiers.
//

import BackgroundTasks
import Combine
import Localization
import UIKit
import UserNotifications

@MainActor
public final class AyahVideoExportCoordinator: ObservableObject {
    public static let shared = AyahVideoExportCoordinator()

    public nonisolated static let notificationPrefix = "quran.videoExport."
    private static let urlKey = "videoURL"

    public struct Job: Equatable {
        public let title: String
        public var progress: AyahVideoProgress?
        public var isBackgrounded: Bool
    }

    /// The export in progress, if any (shown as a progress row in My Videos).
    @Published public private(set) var running: Job?

    /// App hook for a tapped "Quran video ready" notification. Default: a share sheet for the file.
    public var onOpenFinishedVideo: ((URL) -> Void)?

    private var cancelHandler: (() -> Void)?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    /// The running BGContinuedProcessingTask (iOS 26+), typed loosely to keep the iOS 15 deployment target.
    private var continuedTask: AnyObject?
    private var continuedTaskIdentifier: String?

    /// Read by the exporter's frame queue: GPU work is not allowed while the app is in the background.
    public nonisolated static var isAppInBackground: Bool { backgroundFlag.value }
    private nonisolated static let backgroundFlag = LockedFlag()
    private var lifecycleObservers: [NSObjectProtocol] = []

    private init() {
        let center = NotificationCenter.default
        lifecycleObservers = [
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
                Self.backgroundFlag.value = true
            },
            center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
                Self.backgroundFlag.value = false
            },
        ]
    }

    // MARK: Job lifecycle (called by the studio view model)

    func begin(title: String, cancel: @escaping () -> Void) {
        running = Job(title: title, progress: nil, isBackgrounded: false)
        cancelHandler = cancel
        beginBackgroundTime()
        if #available(iOS 26.0, *) {
            submitContinuedTask(title: title)
        }
    }

    func update(_ progress: AyahVideoProgress?) {
        guard running != nil else { return }
        running?.progress = progress
        if #available(iOS 26.0, *), let task = continuedTask as? BGContinuedProcessingTask, let percent = progress?.percent {
            task.progress.completedUnitCount = Int64(min(max(percent, 0), 99))
        }
    }

    /// The user tapped "Background": they will be told by notification when the video is ready.
    func moveToBackground() {
        running?.isBackgrounded = true
        Task { _ = await Self.requestNotificationAuthorization() }
    }

    /// Whether the finished export should be reported by notification instead of in the studio.
    var shouldNotifyOnCompletion: Bool {
        (running?.isBackgrounded ?? false) || UIApplication.shared.applicationState != .active
    }

    func finish(url: URL, savedToPhotos: Bool) {
        let job = running
        if job?.isBackgrounded == true || UIApplication.shared.applicationState != .active {
            post(
                id: "ready",
                title: lChoice(kn: "ಕುರ್‌ಆನ್ ವೀಡಿಯೊ ಸಿದ್ಧವಾಗಿದೆ", en: "Quran video ready", ar: "فيديو القرآن جاهز"),
                body: savedToPhotos
                    ? lChoice(kn: "ಫೋಟೋಗಳಿಗೆ ಉಳಿಸಲಾಗಿದೆ", en: "Saved to Photos & My Videos", ar: "تم الحفظ في الصور ومقاطعي")
                    : lChoice(
                        kn: "\(job?.title ?? "") • ವೀಕ್ಷಿಸಲು ಅಥವಾ ಹಂಚಿಕೊಳ್ಳಲು ಟ್ಯಾಪ್ ಮಾಡಿ",
                        en: "\(job?.title ?? "") • Tap to view or share",
                        ar: "\(job?.title ?? "") • اضغط للعرض أو المشاركة"
                    ),
                userInfo: [Self.urlKey: url.path]
            )
        }
        clear(success: true)
    }

    func fail(_ error: Error) {
        if running?.isBackgrounded == true || UIApplication.shared.applicationState != .active {
            post(
                id: "failed",
                title: lChoice(kn: "ವೀಡಿಯೊ ರಫ್ತು ವಿಫಲವಾಗಿದೆ", en: "Video export failed", ar: "فشل تصدير الفيديو"),
                body: error.localizedDescription,
                userInfo: [:]
            )
        }
        clear()
    }

    /// Cancelled by the user (My Videos progress row).
    public func cancel() {
        cancelHandler?()
        clear()
    }

    func cancelled() {
        clear()
    }

    private func clear(success: Bool = false) {
        running = nil
        cancelHandler = nil
        endBackgroundTime()
        if #available(iOS 26.0, *) {
            endContinuedTask(success: success)
        }
    }

    // MARK: Background time

    private func beginBackgroundTime() {
        endBackgroundTime()
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "QuranVideoExport") { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let job = self.running else { return }
                // A continued-processing task keeps the export alive: nothing to tell the user.
                guard self.continuedTask == nil else {
                    self.endBackgroundTime()
                    return
                }
                // Out of background time: iOS suspends the app, the export resumes when it reopens.
                self.post(
                    id: "paused",
                    title: lChoice(kn: "ಕುರ್‌ಆನ್ ವೀಡಿಯೊ ರಚಿಸಲಾಗುತ್ತಿದೆ", en: "Creating Quran video", ar: "جارٍ إنشاء فيديو القرآن"),
                    body: lChoice(
                        kn: "\(job.title) • ಮುಗಿಸಲು ಆ್ಯಪ್ ತೆರೆಯಿರಿ",
                        en: "\(job.title) • Open the app to finish",
                        ar: "\(job.title) • افتح التطبيق للإكمال"
                    ),
                    userInfo: [:]
                )
                self.endBackgroundTime()
            }
        }
    }

    private func endBackgroundTime() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    // MARK: Continued processing (iOS 26+)

    @available(iOS 26.0, *)
    private func submitContinuedTask(title: String) {
        endContinuedTask(success: false)
        guard let bundleId = Bundle.main.bundleIdentifier else { return }
        let identifier = "\(bundleId).videoExport.\(UUID().uuidString)"
        let scheduler = BGTaskScheduler.shared
        // Continued-processing handlers may be registered at any time; each identifier is unique.
        let registered = scheduler.register(forTaskWithIdentifier: identifier, using: nil) { [weak self] task in
            guard let task = task as? BGContinuedProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor in
                guard let self, self.continuedTaskIdentifier == identifier, self.running != nil else {
                    task.setTaskCompleted(success: false)
                    return
                }
                self.attach(task)
            }
        }
        guard registered else { return }
        let request = BGContinuedProcessingTaskRequest(
            identifier: identifier,
            title: lChoice(kn: "ಕುರ್‌ಆನ್ ವೀಡಿಯೊ ರಚಿಸಲಾಗುತ್ತಿದೆ", en: "Creating Quran video", ar: "جارٍ إنشاء فيديو القرآن"),
            subtitle: title
        )
        // Run now or not at all: a queued request would start after the export already finished.
        request.strategy = .fail
        do {
            try scheduler.submit(request)
            continuedTaskIdentifier = identifier
        } catch {
            continuedTaskIdentifier = nil
        }
    }

    @available(iOS 26.0, *)
    private func attach(_ task: BGContinuedProcessingTask) {
        continuedTask = task
        task.progress.totalUnitCount = 100
        if let percent = running?.progress?.percent {
            task.progress.completedUnitCount = Int64(min(max(percent, 0), 99))
        }
        task.expirationHandler = { [weak self] in
            // The user cancelled from the system UI, or iOS needed the resources back.
            Task { @MainActor in
                guard let self, self.continuedTask === task else { return }
                self.continuedTask = nil
                self.continuedTaskIdentifier = nil
                task.setTaskCompleted(success: false)
                self.cancel()
            }
        }
    }

    @available(iOS 26.0, *)
    private func endContinuedTask(success: Bool) {
        if let task = continuedTask as? BGContinuedProcessingTask {
            if success { task.progress.completedUnitCount = task.progress.totalUnitCount }
            task.setTaskCompleted(success: success)
        }
        continuedTask = nil
        continuedTaskIdentifier = nil
    }

    // MARK: Notifications

    private func post(id: String, title: String, body: String, userInfo: [String: Any]) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = userInfo
        content.threadIdentifier = "quran.videoExport"
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [Self.notificationPrefix + "paused"])
        center.add(UNNotificationRequest(identifier: Self.notificationPrefix + id, content: content, trigger: nil))
    }

    static func requestNotificationAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        }
    }

    /// Call from the app's notification delegate. Returns true when the response was an export one.
    public func handle(_ response: UNNotificationResponse) -> Bool {
        let request = response.notification.request
        guard request.identifier.hasPrefix(Self.notificationPrefix) else { return false }
        if let path = request.content.userInfo[Self.urlKey] as? String {
            let url = URL(fileURLWithPath: path)
            if let onOpenFinishedVideo {
                onOpenFinishedVideo(url)
            } else {
                presentGallery()
            }
        }
        return true
    }

    /// Default for a tapped "ready" notification: open My Videos (Android opens GeneratedVideosActivity).
    private func presentGallery() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController ?? scene?.windows.first?.rootViewController else { return }
        while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
        guard #available(iOS 16.0, *) else { return }
        if top is GeneratedVideosViewController { return }
        top.present(GeneratedVideosViewController(), animated: true)
    }
}

/// A Bool readable from any thread (the exporter's frame queue).
private final class LockedFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var stored = false

    var value: Bool {
        get { lock.lock(); defer { lock.unlock() }; return stored }
        set { lock.lock(); stored = newValue; lock.unlock() }
    }
}

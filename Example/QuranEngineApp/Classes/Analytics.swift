//
//  Analytics.swift
//  QuranEngineApp
//
//  Created by Mohamed Afifi on 2023-06-24.
//

import Analytics
import FirebaseAnalytics
import FirebaseCore
import Logging
import VLogging

struct LoggingAnalyticsLibrary: AnalyticsLibrary {
    func logEvent(_ name: String, value: String) {
        logger.info("[Analytics] \(name)=\(value)")
        guard FirebaseApp.app() != nil else { return }
        let eventName = sanitizeEventName(name)
        FirebaseAnalytics.Analytics.logEvent(eventName, parameters: [
            "value": String(value.prefix(100)),
        ])
    }

    private func sanitizeEventName(_ rawName: String) -> String {
        let mapped = rawName.map { char -> Character in
            char.isASCII && (char.isLetter || char.isNumber || char == "_") ? char : "_"
        }
        var sanitized = String(mapped)
        if let first = sanitized.first, !first.isLetter {
            sanitized = "e_" + sanitized
        }
        if sanitized.isEmpty {
            sanitized = "event"
        }
        return String(sanitized.prefix(40))
    }
}

// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation
import UserNotifications

enum Notifier {
    static let whatsAppOrganizerUndoActionIdentifier =
        "com.tina.notification.whatsapp-organizer.undo"
    private static let whatsAppOrganizerTransactionKey =
        "com.tina.notification.whatsapp-organizer.transaction"
    private static let whatsAppOrganizerCategoryIdentifier =
        "com.tina.notification.whatsapp-organizer"

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            // A denied prompt is the user's call; a request that ERRORS means
            // notifications silently cannot work at all — leave a trace so
            // that state is diagnosable instead of invisible.
            if let error {
                AppLog.error(.notifications, "notification authorization failed: \(AppLog.errorSummary(error))")
            } else if !granted {
                AppLog.notice(.notifications, "notification authorization not granted")
            }
        }
    }

    /// Reports on the main queue whether Notification Center accepted the request.
    static func post(title: String, body: String, completion: ((Bool) -> Void)? = nil) {
        post(title: title, body: body, categoryIdentifier: nil, userInfo: [:], completion: completion)
    }

    static func postLocalSend(title: String, body: String, identifier: String) {
        post(title: title, body: body, identifier: identifier, categoryIdentifier: nil, userInfo: [:])
    }

    static func postWhatsAppOrganization(title: String,
                                         body: String,
                                         undoTitle: String,
                                         transactionID: UUID) {
        let center = UNUserNotificationCenter.current()
        let undo = UNNotificationAction(
            identifier: whatsAppOrganizerUndoActionIdentifier,
            title: undoTitle,
            options: [.foreground])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: whatsAppOrganizerCategoryIdentifier,
                                   actions: [undo], intentIdentifiers: [], options: []),
        ])
        post(title: title, body: body,
             categoryIdentifier: whatsAppOrganizerCategoryIdentifier,
             userInfo: [whatsAppOrganizerTransactionKey: transactionID.uuidString])
    }

    static func whatsAppOrganizerTransactionID(from response: UNNotificationResponse) -> UUID? {
        guard response.actionIdentifier == whatsAppOrganizerUndoActionIdentifier,
              let raw = response.notification.request.content.userInfo[
                whatsAppOrganizerTransactionKey] as? String else { return nil }
        return UUID(uuidString: raw)
    }

    private static func post(title: String,
                             body: String,
                             identifier: String = UUID().uuidString,
                             categoryIdentifier: String?,
                             userInfo: [AnyHashable: Any],
                             completion: ((Bool) -> Void)? = nil) {
        func finish(accepted: Bool) {
            guard let completion else { return }
            DispatchQueue.main.async { completion(accepted) }
        }

        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional else {
                AppLog.notice(.notifications,
                              "notification dropped: authorization status \(settings.authorizationStatus.rawValue)",
                              rateLimitKey: "dropped:\(settings.authorizationStatus.rawValue)",
                              interval: 60)
                finish(accepted: false)
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            if let categoryIdentifier { content.categoryIdentifier = categoryIdentifier }
            content.userInfo = userInfo
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
            center.add(request) { error in
                if let error {
                    AppLog.error(.notifications, "notification delivery failed: \(AppLog.errorSummary(error))")
                }
                finish(accepted: error == nil)
            }
        }
    }
}

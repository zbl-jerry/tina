// SPDX-License-Identifier: MIT
// Copyright (C) 2026 Vorssaint

import Foundation
import UserNotifications

enum Notifier {
    enum LocalSendAction { case reveal, copy }

    static let whatsAppOrganizerUndoActionIdentifier =
        "com.tina.notification.whatsapp-organizer.undo"
    static let localSendRevealActionIdentifier =
        "com.tina.notification.localsend.reveal"
    static let localSendCopyActionIdentifier =
        "com.tina.notification.localsend.copy"
    private static let whatsAppOrganizerTransactionKey =
        "com.tina.notification.whatsapp-organizer.transaction"
    private static let whatsAppOrganizerCategoryIdentifier =
        "com.tina.notification.whatsapp-organizer"
    private static let localSendFilesCategoryIdentifier =
        "com.tina.notification.localsend.files"
    private static let localSendTextCategoryIdentifier =
        "com.tina.notification.localsend.text"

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

    static func postLocalSend(title: String, body: String, identifier: String,
                              action: LocalSendAction? = nil, actionTitle: String? = nil) {
        guard let action, let actionTitle, !actionTitle.isEmpty else {
            post(title: title, body: body, identifier: identifier, categoryIdentifier: nil, userInfo: [:])
            return
        }
        let actionID = action == .reveal ? localSendRevealActionIdentifier : localSendCopyActionIdentifier
        let categoryID = action == .reveal ? localSendFilesCategoryIdentifier : localSendTextCategoryIdentifier
        let category = UNNotificationCategory(
            identifier: categoryID,
            actions: [UNNotificationAction(identifier: actionID, title: actionTitle, options: [.foreground])],
            intentIdentifiers: [],
            options: []
        )
        registerCategory(category) {
            post(title: title, body: body, identifier: identifier, categoryIdentifier: categoryID, userInfo: [:])
        }
    }

    static func postWhatsAppOrganization(title: String,
                                         body: String,
                                         undoTitle: String,
                                         transactionID: UUID) {
        let undo = UNNotificationAction(
            identifier: whatsAppOrganizerUndoActionIdentifier,
            title: undoTitle,
            options: [.foreground])
        let category = UNNotificationCategory(
            identifier: whatsAppOrganizerCategoryIdentifier,
            actions: [undo], intentIdentifiers: [], options: [])
        registerCategory(category) {
            post(title: title, body: body,
                 categoryIdentifier: whatsAppOrganizerCategoryIdentifier,
                 userInfo: [whatsAppOrganizerTransactionKey: transactionID.uuidString])
        }
    }

    private static func registerCategory(_ category: UNNotificationCategory, then completion: @escaping () -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationCategories { existing in
            var updated = existing.filter { $0.identifier != category.identifier }
            updated.insert(category)
            center.setNotificationCategories(updated)
            completion()
        }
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

import Foundation
import UserNotifications
import ChronoFlowDomain

struct NotificationScheduler {
    func bootstrap(with settings: ReminderSettings) async {
        await requestAuthorizationIfNeeded()
        await rescheduleNotifications(settings: settings)
    }

    func requestAuthorizationIfNeeded() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    func rescheduleNotifications(
        settings: ReminderSettings,
        planner: ReminderPlanner = ReminderPlanner()
    ) async {
        let center = UNUserNotificationCenter.current()
        let identifiers = await pendingIdentifiers(center: center)
        let flowIdentifiers = identifiers.filter { $0.hasPrefix("chronoflow.checkin.") }
        if !flowIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: flowIdentifiers)
        }

        guard settings.pushNotificationsEnabled else { return }

        let upcoming = planner.upcomingCheckIns(from: .now, settings: settings, count: 28)
        for date in upcoming {
            let content = UNMutableNotificationContent()
            content.title = "Chrono Flow"
            content.body = "你现在在做什么？刚才这一小时完成了多少？"
            content.sound = .default
            content.userInfo = ["type": "hourly_check_in"]

            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: "chronoflow.checkin.\(Int(date.timeIntervalSince1970))",
                content: content,
                trigger: trigger
            )

            try? await center.add(request)
        }
    }

    private func pendingIdentifiers(center: UNUserNotificationCenter) async -> [String] {
        await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { requests in
                continuation.resume(returning: requests.map(\.identifier))
            }
        }
    }
}

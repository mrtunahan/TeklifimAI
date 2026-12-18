import SwiftUI
import UserNotifications

/// The persisted quote is authoritative. Reconcile after writes, clock changes and returning to the app.
@MainActor
final class ReminderCenter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    struct Selection: Identifiable { let id: UUID }

    @Published private(set) var now = Date()
    @Published private(set) var authorized = false
    @Published private(set) var issue: String?
    @Published var selection: Selection?

    private let center = UNUserNotificationCenter.current()
    private var queued: [Quote]?
    private var running = false

    override init() {
        super.init()
        center.delegate = self
    }

    // Called only by explicit reminder actions, never when opening the archive.
    func requestAccess() async -> Bool {
        do {
            authorized = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            authorized = false
        }
        return authorized
    }

    func test() async -> String {
        guard await requestAccess() else { return "Bildirim izni kapalı. iPhone ayarlarından izin verebilirsin." }
        let content = UNMutableNotificationContent()
        content.title = "Ödeme hatırlatması · Deneme"
        content.body = "Vadesi yaklaşan ödemelerini Tahsilatlar bölümünde görebilirsin."
        content.sound = .default
        do {
            try await center.add(UNNotificationRequest(identifier: "test-payment", content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)))
            return "Deneme bildirimi 3 saniye sonrası için ayarlandı."
        } catch {
            return "Deneme bildirimi ayarlanamadı. Tekrar dene."
        }
    }

    func refresh(_ quotes: [Quote]) {
        now = Date()
        queued = quotes
        guard !running else { return }
        running = true
        Task {
            while let snapshot = queued {
                queued = nil
                await synchronize(snapshot)
            }
            running = false
        }
    }

    private func synchronize(_ quotes: [Quote]) async {
        let settings = await center.notificationSettings()
        authorized = [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
        let pending = await center.pendingNotificationRequests()
        let delivered = await center.deliveredNotifications()
        guard queued == nil else { return }
        let planned = authorized ? PaymentAlert.upcoming(quotes, now: Date()) : []
        // Leave space for tests and any other notifications. Keep the closest deadlines.
        let own = Set(pending.map(\.identifier).filter { $0.hasPrefix(PaymentAlert.prefix) })
        let scheduled = planned.prefix(max(0, 60 - (pending.count - own.count)))
        let stale = own.subtracting(scheduled.map(\.id))
        if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: Array(stale)) }

        let valid = Set(PaymentAlert.upcoming(quotes, now: .distantPast).map(\.id))
        let obsolete = delivered.map { $0.request.identifier }.filter {
            $0.hasPrefix(PaymentAlert.prefix) && !valid.contains($0)
        }
        if !obsolete.isEmpty { center.removeDeliveredNotifications(withIdentifiers: obsolete) }

        issue = planned.count > scheduled.count ? "En yakın \(scheduled.count) bildirim planlandı. Uygulamayı açtıkça sıra yenilenir." : nil
        for alert in scheduled where !own.contains(alert.id) {
            guard queued == nil else { return }
            guard alert.fire > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = alert.stage.title
            content.body = alert.body
            content.sound = .default
            content.userInfo = ["quote": alert.quoteID.uuidString]
            var parts = PaymentDue.calendar.dateComponents([.year,.month,.day,.hour,.minute], from: alert.fire)
            parts.calendar = Calendar(identifier: .gregorian)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: alert.id, content: content, trigger: trigger))
            } catch {
                issue = "Bazı bildirimler planlanamadı. Uygulamayı tekrar açarak yenileyebilirsin."
            }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        if let value = response.notification.request.content.userInfo["quote"] as? String, let id = UUID(uuidString: value) {
            Task { @MainActor in self.selection = Selection(id: id) }
        }
        completionHandler()
    }
}

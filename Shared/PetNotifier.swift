import Foundation
import UserNotifications

/// Optional local notifications (off by default). Scheduled on the phone
/// itself, so they need no server and no paid developer account. At most one
/// of each kind is ever pending, so the dog can't spam you.
enum PetNotifier {
    static let enabledKey = "notificationsOn"

    static var enabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) }

    static func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(granted, forKey: enabledKey)
        return granted
    }

    static func setEnabled(_ on: Bool, pet: PetState) async -> Bool {
        if on {
            let granted = await requestPermission()
            if granted { await sync(pet) }
            return granted
        }
        UserDefaults.standard.set(false, forKey: enabledKey)
        await cancelAll()
        return false
    }

    static func cancelAll() async {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    static func sync(_ pet: PetState) async {
        guard enabled else { return }
        let center = UNUserNotificationCenter.current()
        let now = Date()

        if let at = pet.hungryAt, at > now {
            await schedule(id: "hungry", at: at, title: pet.name,
                           body: "My tummy is rumbling… could I have a snack? 🦴")
        } else {
            center.removePendingNotificationRequests(withIdentifiers: ["hungry"])
        }

        if let away = pet.awaySince {
            let at = away.addingTimeInterval(PetBrain.missThreshold(pet))
            if at > now {
                await schedule(id: "missYou", at: at, title: pet.name,
                               body: "Still sitting by the door. I miss you! 🏠")
            }
        } else {
            center.removePendingNotificationRequests(withIdentifiers: ["missYou"])
        }
    }

    private static func schedule(id: String, at date: Date, title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, date.timeIntervalSinceNow),
                                                        repeats: false)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

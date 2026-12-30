import Foundation
import UserNotifications

/// Xếp thông báo ngay trên máy, không qua máy chủ nào.
enum Reminders {
    /// iOS chỉ giữ 64 thông báo chờ cho mỗi app. Chừa một chỗ cho lời nhắc xé lịch và một chỗ cho lời nhắc mở app.
    private static let limit = 62
    private static let refillID = "refill", tearID = "tear"

    @MainActor private static var current: Task<Void, Never>?

    /// Xếp lại từ đầu theo cài đặt hiện tại. Gọi khi mở app và khi đổi cài đặt.
    @MainActor static func refresh() {
        let previous = current
        previous?.cancel()
        current = Task.detached(priority: .utility) {
            // Đợi lượt trước dừng hẳn, để hai lượt không ghi đè lên nhau.
            await previous?.value
            guard !Task.isCancelled else { return }
            await schedule()
        }
    }

    private static func schedule() async {
        let store = BlocStore(), center = UNUserNotificationCenter.current()
        let prefs = ReminderPrefs(store.defaults.string(forKey: ReminderPrefs.key) ?? "")
        let all = ReminderPlan.all(from: .now, prefs: prefs, sets: HolidaySet.active, rituals: .active, personal: PersonalDay.active)
        var (kept, refill) = ReminderPlan.fitting(all, limit: limit)
        // Ngày lặp vài năm một lần có thể nằm ngoài tầm xếp lịch, nên vẫn nhắc mở app.
        if refill == nil && prefs.personal.isOn && PersonalDay.active.contains(where: { $0.next(from: SolarDay(.now)) != nil }) {
            refill = SolarDay(.now) + 399
        }
        guard !Task.isCancelled else { return }
        center.removeAllPendingNotificationRequests()
        for reminder in kept {
            await add(center, id: "\(reminder.day.jdn)-\(reminder.minute)-\(reminder.title)", reminder.title, reminder.body,
                      at: components(reminder.day, reminder.minute))
        }
        // Người chỉ dùng widget có thể rất lâu không mở app, nên lời nhắc cuối cùng báo là sắp hết.
        if let refill {
            await add(center, id: refillID, "Mở Lịch Việt để được nhắc tiếp",
                      "Các lời nhắc đã xếp sẵn vừa hết. Mở app một lần là lịch nhắc được xếp tiếp.",
                      at: components(refill, 10 * 60))
        }
        if prefs.tear.isOn && store.tearsByHand {
            await add(center, id: tearID, "Tới giờ xé lịch", "Nếu bạn chưa xé tờ hôm qua thì xé trước 8 giờ nhé.",
                      at: DateComponents(hour: prefs.tear.minute / 60, minute: prefs.tear.minute % 60), repeats: true)
        }
    }

    private static func components(_ day: SolarDay, _ minute: Int) -> DateComponents {
        let d = day.ymd
        return DateComponents(calendar: Calendar(identifier: .gregorian), year: d.year, month: d.month, day: d.day,
                              hour: minute / 60, minute: minute % 60)
    }

    private static func add(_ center: UNUserNotificationCenter, id: String, _ title: String, _ body: String,
                            at date: DateComponents, repeats: Bool = false) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        try? await center.add(UNNotificationRequest(
            identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: repeats)))
    }
}

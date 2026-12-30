import Foundation

/// Những gì người dùng muốn được nhắc. Mặc định tắt hết.
struct ReminderPrefs: Equatable {
    static let key = "reminders"

    /// Nhắc trước bao nhiêu ngày và vào phút thứ mấy trong ngày.
    struct Rule: Equatable {
        var isOn = false
        var lead: Int
        var minute: Int
    }

    var personal = Rule(lead: 1, minute: 19 * 60)
    /// Ngày của người dùng: đã báo trước thì sáng hôm đó nhắc lại lần nữa.
    var repeatsOnDay = true
    var holidays = Rule(lead: 1, minute: 19 * 60)
    var majorOnly = true
    var rituals = Rule(lead: 1, minute: 19 * 60)
    var tear = Rule(lead: 0, minute: 6 * 60 + 30)

    var isAnyOn: Bool { personal.isOn || holidays.isOn || rituals.isOn || tear.isOn }

    init() {}

    init(_ raw: String) {
        let n = raw.split(separator: ",").compactMap { Int($0) }
        guard n.count == 13 else { return }
        holidays = Rule(isOn: n[0] == 1, lead: n[1], minute: n[2])
        majorOnly = n[3] == 1
        rituals = Rule(isOn: n[4] == 1, lead: n[5], minute: n[6])
        tear = Rule(isOn: n[7] == 1, lead: 0, minute: n[8])
        personal = Rule(isOn: n[9] == 1, lead: n[10], minute: n[11])
        repeatsOnDay = n[12] == 1
    }

    var raw: String {
        [holidays.isOn ? 1 : 0, holidays.lead, holidays.minute, majorOnly ? 1 : 0,
         rituals.isOn ? 1 : 0, rituals.lead, rituals.minute, tear.isOn ? 1 : 0, tear.minute,
         personal.isOn ? 1 : 0, personal.lead, personal.minute, repeatsOnDay ? 1 : 0].map(String.init).joined(separator: ",")
    }
}

/// Một lời nhắc đã xếp lịch.
struct Reminder: Equatable {
    var day: SolarDay
    var minute: Int
    var title: String
    var body: String
    /// Có ngày của người dùng, trừ ngày lặp dày. Được giữ chỗ trước.
    var isPersonal = false
}

/// Chọn ra các lời nhắc sắp tới, chưa đụng gì tới iOS.
enum ReminderPlan {
    /// Sáng hôm đó nhắc lại ngày của người dùng vào giờ này.
    static let morning = 7 * 60

    /// Các lời nhắc sắp tới, gần nhất trước. Nhiều việc của cùng một ngày, nhắc cùng lúc thì gộp làm một.
    static func all(from now: Date, prefs: ReminderPrefs, sets: [HolidaySet], rituals: Rituals, personal: [PersonalDay],
                    days: Int = 400) -> [Reminder] {
        guard prefs.personal.isOn || prefs.holidays.isOn || prefs.rituals.isOn else { return [] }
        let today = SolarDay(now)
        let clock = Calendar.current.dateComponents([.hour, .minute], from: now)
        let nowMinute = (clock.hour ?? 0) * 60 + (clock.minute ?? 0)
        var found: [Reminder] = []
        for n in 0..<days {
            let info = DayInfo(today + n, sets: sets, rituals: rituals, personal: personal)
            guard !info.holidays.isEmpty || !info.rituals.isEmpty else { continue }
            var groups: [(lead: Int, minute: Int, names: [String], isExpected: Bool, isPersonal: Bool)] = []
            func add(_ lead: Int, _ minute: Int, _ names: [String], isExpected: Bool = false, isPersonal: Bool = false) {
                guard !names.isEmpty else { return }
                if let i = groups.firstIndex(where: { $0.lead == lead && $0.minute == minute }) {
                    groups[i].names += names.filter { !groups[i].names.contains($0) }
                    groups[i].isExpected = groups[i].isExpected || isExpected
                } else {
                    groups.append((lead, minute, names, isExpected, isPersonal))
                }
            }
            // Thứ tự gộp cũng là thứ tự ưu tiên: ngày của người dùng, ngày lễ, nghi lễ.
            if prefs.personal.isOn {
                let mine = info.holidays.filter { $0.isPersonal && !$0.isFrequent }.map(\.name)
                add(prefs.personal.lead, prefs.personal.minute, mine, isPersonal: true)
                if prefs.repeatsOnDay && prefs.personal.lead > 0 { add(0, morning, mine, isPersonal: true) }
            }
            if prefs.holidays.isOn {
                let shown = info.holidays.filter { !$0.isPersonal && ($0.isMajor || !prefs.majorOnly) }
                add(prefs.holidays.lead, prefs.holidays.minute, shown.map(\.name), isExpected: shown.contains { $0.hedge != nil })
            }
            if prefs.personal.isOn {
                // Ngày lặp dày chỉ nhắc một lần; dày hơn mỗi tuần thì nhắc ngay sáng hôm đó.
                let often = info.holidays.filter { $0.isPersonal && $0.isFrequent }
                add(prefs.personal.lead, prefs.personal.minute, often.filter { $0.gap >= 7 }.map(\.name))
                add(0, morning, often.filter { $0.gap < 7 }.map(\.name))
            }
            if prefs.rituals.isOn {
                // Ramadan chỉ nhắc ngày đầu, không nhắc đủ ba mươi hôm.
                let kept = info.rituals.filter { $0 != .ramadan(isFirst: false) }
                add(prefs.rituals.lead, prefs.rituals.minute,
                    kept.map { $0 == .ramadan(isFirst: true) ? "Bắt đầu tháng Ramadan" : $0.name },
                    isExpected: kept.contains(.ramadan(isFirst: true)))
            }
            for group in groups {
                let fire = info.day + -group.lead
                guard fire > today || (fire == today && group.minute > nowMinute) else { continue }
                let d = info.day.ymd
                found.append(Reminder(
                    day: fire, minute: group.minute,
                    title: "\(when(group.lead)): \(group.names.joined(separator: " · "))",
                    body: "\(info.weekday), \(d.day)/\(d.month), \(info.lunarDate.lowercased()) âm lịch."
                        + (group.isExpected ? " Ngày dự kiến, có thể lệch." : ""),
                    isPersonal: group.isPersonal))
            }
        }
        return found.sorted { ($0.day.jdn, $0.minute) < ($1.day.jdn, $1.minute) }
    }

    /// Lấy vừa đủ số chỗ iOS cho phép. Ngày của người dùng giữ chỗ trước, phần còn lại dành cho những ngày gần nhất.
    /// `refill` là ngày cần mở app để xếp tiếp.
    static func fitting(_ all: [Reminder], limit: Int) -> (kept: [Reminder], refill: SolarDay?) {
        let mine = all.filter(\.isPersonal).prefix(limit)
        let others = all.filter { !$0.isPersonal }
        let room = limit - mine.count
        let kept = (mine + others.prefix(room)).sorted { ($0.day.jdn, $0.minute) < ($1.day.jdn, $1.minute) }
        let dropped = [others.dropFirst(room).first, all.filter(\.isPersonal).dropFirst(limit).first].compactMap { $0?.day }.min()
        return (kept, dropped ?? all.last.map { $0.day + 1 })
    }

    private static func when(_ lead: Int) -> String {
        switch lead {
        case 0: "Hôm nay"
        case 1: "Ngày mai"
        case 7: "Còn 1 tuần"
        default: "Còn \(lead) ngày"
        }
    }
}

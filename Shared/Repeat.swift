import Foundation

/// Cách lặp của một ngày, theo lối của app Lịch trên iPhone.
/// Được lưu cùng ngày của người dùng, nên thêm trường mới thì phải để tùy chọn.
struct Repeat: Codable, Hashable {
    enum Unit: String, Codable, CaseIterable {
        case day, week, month, year

        var name: String {
            switch self {
            case .day: "ngày"
            case .week: "tuần"
            case .month: "tháng"
            case .year: "năm"
            }
        }
    }

    var unit: Unit
    var every = 1
    /// Ngày bắt đầu, và năm của ngày đó theo đúng loại lịch đã chọn.
    var startJDN = 0
    var startYear = 0
    // Để trống thì lấy theo ngày bắt đầu.
    /// 0 là Chủ Nhật.
    var weekdays: [Int]?
    var monthDays: [Int]?
    var months: [Int]?
    /// Lần thứ mấy trong tháng, -1 là cuối cùng; đi cùng `ordinalDay`. Chỉ dùng cho dương lịch.
    var ordinal: Int?
    /// 0...6 là thứ trong tuần, 7 là ngày bất kỳ, 8 là Thứ Hai tới Thứ Sáu, 9 là cuối tuần.
    var ordinalDay: Int?
    var untilJDN: Int?

    static let ordinals = [1, 2, 3, 4, 5, -1]
    static let ordinalDays = [1, 2, 3, 4, 5, 6, 0, 7, 8, 9]

    static func fits(_ weekday: Int, _ kind: Int) -> Bool {
        switch kind {
        case 7: true
        case 8: (1...5).contains(weekday)
        case 9: weekday == 0 || weekday == 6
        default: weekday == kind
        }
    }

    static func ordinalName(_ n: Int) -> String { n < 0 ? "cuối cùng" : n == 1 ? "đầu tiên" : "lần thứ \(n)" }

    static func ordinalDayName(_ kind: Int) -> String {
        switch kind {
        case 7: "Ngày"
        case 8: "Ngày làm việc"
        case 9: "Ngày cuối tuần"
        default: DayInfo.weekdays[kind]
        }
    }
}

/// Một tháng âm hoặc dương.
struct MonthSpan {
    var year: Int, month: Int, isLeap = false, first: SolarDay, length: Int

    init(_ d: SolarDay) {
        (year, month, _) = d.ymd
        first = SolarDay(year, month, 1)
        length = (month == 12 ? SolarDay(year + 1, 1, 1) : SolarDay(year, month + 1, 1)).jdn - first.jdn
    }

    init(_ l: LunarDay) {
        (year, month, isLeap, length) = (l.year, l.month, l.isLeap, l.monthLength)
        first = SolarDay(jdn: l.monthStart)
    }
}

extension PersonalDay {
    /// "Mỗi năm vào Chủ Nhật đầu tiên của tháng 1".
    var summary: String {
        let lunar = isLunar ? " âm lịch" : ""
        if let onceJDN {
            let d = SolarDay(jdn: onceJDN).ymd
            return isLunar ? "Một lần, \(day)/\(month) âm lịch" : "Một lần, \(d.day)/\(d.month)/\(d.year)"
        }
        let r = rule
        var s = r.every == 1 ? "Mỗi \(r.unit.name)" : "Mỗi \(r.every) \(r.unit.name)"
        let nth = r.ordinal.flatMap { n in
            r.ordinalDay.map { "\(Repeat.ordinalDayName($0)) \(Repeat.ordinalName(n))" }
        }
        switch r.unit {
        case .day: break
        case .week:
            let days = (r.weekdays ?? [SolarDay(jdn: r.startJDN).weekday]).sorted { ($0 + 6) % 7 < ($1 + 6) % 7 }
            s += " vào " + days.map { DayInfo.weekdays[$0] }.joined(separator: ", ")
        case .month:
            s += " vào " + (nth ?? "ngày " + Self.list(r.monthDays ?? [day]) + lunar)
        case .year:
            let months = "tháng " + Self.list(r.months ?? [month])
            s += " vào " + (nth.map { "\($0) của \(months)" } ?? "ngày \(day) \(months)\(lunar)")
        }
        if let until = r.untilJDN {
            let d = SolarDay(jdn: until).ymd
            s += ", tới \(d.day)/\(d.month)/\(d.year)"
        }
        return s
    }

    private static func list(_ n: [Int]) -> String { n.sorted().map(String.init).joined(separator: ", ") }
}

/// Bản nháp khi thêm hoặc sửa một ngày.
struct PersonalDraft {
    enum Preset: String, CaseIterable {
        case once = "Không lặp", daily = "Mỗi ngày", weekly = "Mỗi tuần", biweekly = "Mỗi 2 tuần"
        case monthly = "Mỗi tháng", yearly = "Mỗi năm", custom = "Tùy chỉnh"

        fileprivate var rule: Repeat? {
            switch self {
            case .daily: Repeat(unit: .day)
            case .weekly: Repeat(unit: .week)
            case .biweekly: Repeat(unit: .week, every: 2)
            case .monthly: Repeat(unit: .month)
            case .yearly: Repeat(unit: .year)
            case .once, .custom: nil
            }
        }
    }

    var day: PersonalDay
    var year: Int
    var preset: Preset { didSet { if let r = preset.rule { rule = Repeat(unit: r.unit, every: r.every, untilJDN: rule.untilJDN) } } }
    /// Cách lặp đang soạn; phần ngày bắt đầu chỉ điền khi lưu.
    var rule: Repeat
    let today: SolarDay

    init(_ day: PersonalDay, today: SolarDay) {
        self.day = day
        self.today = today
        rule = day.rule
        year = day.repeats?.startYear ?? 0
        if let once = day.onceJDN {
            preset = .once
            let d = SolarDay(jdn: once)
            year = day.isLunar ? AmLich.lunar(d).year : d.ymd.year
        } else {
            var plain = rule
            (plain.startJDN, plain.startYear, plain.untilJDN) = (0, 0, nil)
            preset = Preset.allCases.first { $0.rule == plain } ?? .custom
            if day.repeats == nil { moveAhead() }
        }
    }

    var start: SolarDay { PersonalDay.solar(isLunar: day.isLunar, year, day.month, day.day) }
    var thisYear: Int { day.isLunar ? AmLich.lunar(today).year : today.ymd.year }

    var lastDay: Int {
        day.isLunar ? 30 : day.month == 2 ? 29 : [4, 6, 9, 11].contains(day.month) ? 30 : 31
    }

    /// Đổi ngày hay tháng thì chọn năm gần nhất mà ngày ấy chưa qua.
    mutating func moveAhead() {
        day.day = min(day.day, lastDay)
        year = thisYear
        while start < today { year += 1 }
    }

    /// Đổi âm sang dương hay ngược lại. Đang để ở hôm nay thì vẫn là hôm nay; đã chọn ngày khác thì giữ con số.
    mutating func switchCalendar() {
        let l = AmLich.lunar(today), s = today.ymd
        let old = day.isLunar ? (s.month, s.day) : (l.month, l.day), new = day.isLunar ? (l.month, l.day) : (s.month, s.day)
        if (day.month, day.day) == old { (day.month, day.day) = new }
        moveAhead()
    }

    /// Bản sẽ lưu. Lặp mỗi năm, không hẹn ngày kết thúc thì giữ nguyên dạng của bản đầu.
    var result: PersonalDay {
        var saved = day
        saved.name = String(day.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        saved.onceJDN = nil
        saved.repeats = nil
        switch preset {
        case .once: saved.onceJDN = start.jdn
        case .yearly where rule.untilJDN == nil: break
        default:
            var r = rule
            r.startJDN = start.jdn
            r.startYear = year
            r.untilJDN = r.untilJDN.map { max($0, start.jdn) }
            if r.unit != .week { r.weekdays = nil }
            if r.unit != .month { r.monthDays = nil }
            if r.unit != .year { r.months = nil }
            if day.isLunar || r.unit == .day || r.unit == .week { (r.ordinal, r.ordinalDay) = (nil, nil) }
            if day.isLunar { r.monthDays = r.monthDays.map { Array(Set($0.map { min($0, 30) })).sorted() } }
            saved.repeats = r
        }
        return saved
    }
}

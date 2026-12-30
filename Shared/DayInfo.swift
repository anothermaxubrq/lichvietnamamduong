import Foundation

/// Mọi chữ in trên một tờ lịch.
struct DayInfo {
    let day: SolarDay
    let lunar: LunarDay
    /// Các tiết khí rơi vào tháng âm này: (ngày âm, chỉ số tiết).
    let terms: [(lunarDay: Int, term: Int)]
    /// Các lễ rơi vào ngày này, theo những bộ lễ đang bật.
    let holidays: [Holiday]
    /// Ngày chay, ngày cúng mà người dùng đang giữ.
    let rituals: [Ritual]
    private let sets: [HolidaySet]
    private let personal: [PersonalDay]

    init(_ day: SolarDay, sets: [HolidaySet] = HolidaySet.active, rituals: Rituals = .active,
         personal: [PersonalDay] = PersonalDay.active) {
        self.day = day
        self.sets = sets
        self.personal = personal
        lunar = AmLich.lunar(day)
        let start = lunar.monthStart
        terms = (0..<lunar.monthLength).compactMap { i in
            AmLich.solarTerm(startingOn: start + i).map { (i + 1, $0) }
        }
        holidays = Self.holidays(on: day, lunar, sets, personal)
        self.rituals = rituals.on(day, lunar: lunar)
    }

    // MARK: Dương lịch

    var number: String { String(day.ymd.day) }
    var year: String { String(day.ymd.year) }
    var month: String { "Tháng " + Self.months[day.ymd.month - 1] }
    var weekdayShort: String { Self.weekdaysShort[day.weekday] }
    var weekday: String { Self.weekdays[day.weekday] }

    // MARK: Âm lịch

    var lunarMonth: String {
        "Tháng " + Self.lunarMonths[lunar.month - 1] + (lunar.isLeap ? " nhuận" : "")
    }
    var lunarShort: String { "\(lunar.day)/\(lunar.month)" + (lunar.isLeap ? "N" : "") }
    /// "Mùng 2", "Rằm", "20".
    var lunarDayName: String {
        switch lunar.day {
        case ...10: "Mùng \(lunar.day)"
        case 15: "Rằm"
        default: "Ngày \(lunar.day)"
        }
    }

    /// "Mùng 2 tháng Giêng", "Rằm tháng Tám", "Ngày 22 tháng Mười Một".
    var lunarDate: String { lunarDayName + " t" + lunarMonth.dropFirst() }

    private var yearIndex: Int { Self.mod(lunar.year + 56, 60) }
    private var monthIndex: Int { Self.mod(lunar.year * 12 + lunar.month + 13, 60) }
    private var dayIndex: Int { Self.mod(day.jdn + 49, 60) }

    var canChiYear: String { Self.canChi(yearIndex) }
    var canChiMonth: String { Self.canChi(monthIndex) }
    var canChiDay: String { Self.canChi(dayIndex) }

    var termToday: String? {
        terms.first { $0.lunarDay == lunar.day }.map { Self.termNames[$0.term] }
    }

    // MARK: Ngày lễ và câu trích

    /// Số ngày tới mùng một Tết kế tiếp; đúng mùng một thì bằng 0.
    var daysToTet: Int {
        if lunar.month == 1 && !lunar.isLeap && lunar.day == 1 { return 0 }
        // Nhảy theo từng tháng âm, nhiều nhất là mười ba lần.
        var start = lunar.monthStart + lunar.monthLength
        while true {
            let next = AmLich.lunar(SolarDay(jdn: start))
            if next.month == 1 && !next.isLeap { return start - day.jdn }
            start += next.monthLength
        }
    }

    /// Dòng của Du xuân: đếm ngược tới Tết trong hai tháng cuối, còn lại là tên mùa.
    var springLine: String {
        if lunar.month == 1 && !lunar.isLeap && lunar.day <= 7 { return "Mùng \(lunar.day) Tết" }
        let n = daysToTet
        if n == 1 { return "Đêm nay giao thừa" }
        if n <= 60 { return "Còn \(n) ngày tới Tết" }
        return ["xuan": "Mùa xuân", "ha": "Mùa hạ", "thu": "Mùa thu"][Season(lunarMonth: lunar.month).rawValue] ?? "Mùa đông"
    }

    /// Ba ngày Tết.
    var isTet: Bool { lunar.month == 1 && !lunar.isLeap && lunar.day <= 3 }

    /// Ngày của người dùng đứng trước, rồi tới ngày lễ, sau cùng là những ngày lặp dày.
    private static func holidays(on day: SolarDay, _ lunar: LunarDay, _ sets: [HolidaySet], _ personal: [PersonalDay]) -> [Holiday] {
        let mine = personal.filter { $0.matches(day, lunar) }
            .map { Holiday(name: $0.name, isMajor: $0.gap >= 28, isPersonal: true, gap: $0.gap) }
        return mine.filter { !$0.isFrequent } + HolidaySet.holidays(on: day, lunar: lunar, sets: sets) + mine.filter(\.isFrequent)
    }

    /// Tên lễ in trên tờ lịch; nhiều lễ trùng ngày thì ghi hai tên đầu và số còn lại.
    var holiday: String? { Self.joined(holidays, upTo: 2) }
    /// Bản ngắn cho chỗ hẹp.
    var holidayShort: String? { Self.joined(holidays, upTo: 1) }

    /// "Ăn chay, cúng rằm".
    var ritualText: String? { rituals.isEmpty ? nil : Self.sentence(rituals.map(\.name)) }
    /// Mỗi loại dấu một lần, theo thứ tự nghi lễ.
    var ritualSymbols: [String] { rituals.map(\.symbol).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }

    /// Nối các tên, chỉ viết hoa chữ đầu câu.
    static func sentence(_ names: [String]) -> String {
        names.enumerated().map { $0 == 0 ? $1 : $1.prefix(1).lowercased() + $1.dropFirst() }.joined(separator: ", ")
    }

    private static func joined(_ holidays: [Holiday], upTo n: Int) -> String? {
        guard !holidays.isEmpty else { return nil }
        let rest = holidays.count - n
        return holidays.prefix(n).map(\.printed).joined(separator: " · ") + (rest > 0 ? "\u{00A0}+\(rest)" : "")
    }

    /// Lễ, hoặc tiết khí bắt đầu đúng hôm nay.
    var event: String? { holiday ?? termToday.map { "Tiết " + $0 } }

    /// Ngày của người dùng và ngày quan trọng gần nhất, ngày của người dùng đứng trước.
    /// Đếm từng ngày trong tuần cuối, xa hơn chỉ nhắc khi còn chẵn 2, 3, 4 tuần.
    private var upcoming: [(days: Int, holiday: Holiday)] {
        var mine: (Int, Holiday)?, other: (Int, Holiday)?
        for n in [1, 2, 3, 4, 5, 6, 7, 14, 21, 28] {
            let next = day + n
            for h in Self.holidays(on: next, AmLich.lunar(next), sets, personal) where h.isMajor {
                if h.isPersonal { mine = mine ?? (n, h) } else { other = other ?? (n, h) }
            }
            if other != nil && (mine != nil || personal.isEmpty) { break }
        }
        return [mine, other].compactMap { $0 }
    }

    /// "Còn 2 tuần nữa tới Tết Trung Thu".
    var countdown: String? { countdowns.first }

    /// Đủ chỗ hai dòng thì đếm cả ngày của người dùng lẫn ngày lễ.
    var countdowns: [String] {
        upcoming.map { n, h in
            n == 1 && h.hedge == nil ? "Ngày mai là \(h.printed)"
                : "Còn \(h.hedge == nil ? "" : "khoảng ")\(Self.span(n)) nữa tới \(h.printed)"
        }
    }

    /// "2 tuần nữa: Tết Trung Thu".
    var countdownShort: String? {
        upcoming.first.map { ($0.days == 1 ? "Ngày mai" : Self.span($0.days) + " nữa") + ": " + $0.holiday.printed }
    }

    private static func span(_ n: Int) -> String { n % 7 == 0 ? "\(n / 7) tuần" : "\(n) ngày" }

    var saying: Saying { Saying.all[Self.mod(day.jdn * 47, Saying.all.count)] }

    var spoken: String {
        var s = "\(weekday), ngày \(number) \(month.lowercased()) năm \(year). Âm lịch: \(lunarDayName.lowercased()) "
        s += "\(lunarMonth.lowercased()) năm \(canChiYear), ngày \(canChiDay)."
        if !holidays.isEmpty { s += " " + holidays.map(\.name).joined(separator: ", ") + "." }
        if let ritualText { s += " \(ritualText)." }
        for line in countdowns { s += " \(line)." }
        return s + " \(saying.text)"
    }

    // MARK: Bảng tra

    static func mod(_ a: Int, _ b: Int) -> Int { ((a % b) + b) % b }
    static func canChi(_ i: Int) -> String { can[i % 10] + " " + chi[i % 12] }
    static let can = ["Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý"]
    static let chi = ["Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi"]
    static let months = ["Một", "Hai", "Ba", "Tư", "Năm", "Sáu", "Bảy", "Tám", "Chín", "Mười", "Mười Một", "Mười Hai"]
    static let lunarMonths = ["Giêng", "Hai", "Ba", "Tư", "Năm", "Sáu", "Bảy", "Tám", "Chín", "Mười", "Mười Một", "Chạp"]
    static let weekdays = ["Chủ Nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"]
    static let weekdaysShort = ["CN", "T2", "T3", "T4", "T5", "T6", "T7"]
    static let termNames = ["Xuân phân", "Thanh minh", "Cốc vũ", "Lập hạ", "Tiểu mãn", "Mang chủng",
                            "Hạ chí", "Tiểu thử", "Đại thử", "Lập thu", "Xử thử", "Bạch lộ",
                            "Thu phân", "Hàn lộ", "Sương giáng", "Lập đông", "Tiểu tuyết", "Đại tuyết",
                            "Đông chí", "Tiểu hàn", "Đại hàn", "Lập xuân", "Vũ thủy", "Kinh trập"]
}

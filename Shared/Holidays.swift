import Foundation

struct Holiday: Equatable {
    var name: String
    /// Ngày quan trọng thì được đếm ngược.
    var isMajor = false
    /// Vì sao ngày này có thể lệch. Có ghi chú thì coi là ngày dự kiến.
    var hedge: String?
    /// Ngày do người dùng tự thêm, luôn đứng trước ngày lễ.
    var isPersonal = false
    /// Số ngày trung bình giữa hai lần.
    var gap = 365
    /// Ngày lặp dày, như cái hẹn hằng tuần: đứng sau ngày lễ và không đếm ngược, để ngày lớn vẫn nổi.
    var isFrequent: Bool { gap < 28 }

    /// Tên ngắn thì không ngắt giữa dòng khi in.
    var printed: String { name.count > 18 ? name : name.replacingOccurrences(of: " ", with: "\u{00A0}") }
}

/// Cách tìm ra ngày lễ trong năm.
enum HolidayRule {
    /// Tháng * 100 + ngày dương.
    case solar(Int)
    /// Tháng * 100 + ngày âm, bỏ qua tháng nhuận.
    case lunar(Int)
    /// Ngày cuối của một tháng âm.
    case lunarEnd(Int)
    /// Ngày bắt đầu một tiết khí.
    case term(String)
    /// Số ngày so với Chúa nhật Phục Sinh.
    case easter(Int)
    /// Tính theo năm dương.
    case yearly(@Sendable (Int) -> SolarDay?)
    /// Tháng, ngày theo lịch Hồi giáo Umm al-Qura.
    case islamic(Int, Int?)

    func matches(_ day: SolarDay, _ lunar: LunarDay) -> Bool {
        let d = day.ymd
        switch self {
        case .solar(let md): return d.month * 100 + d.day == md
        case .lunar(let md): return !lunar.isLeap && lunar.month * 100 + lunar.day == md
        case .lunarEnd(let m): return !lunar.isLeap && lunar.month == m && lunar.day == lunar.monthLength
        case .term(let name): return AmLich.solarTerm(startingOn: day.jdn).map { DayInfo.termNames[$0] } == name
        case .easter(let offset): return day == Self.easterSunday(d.year) + offset
        case .yearly(let find): return find(d.year) == day
        case .islamic(let m, let dd):
            let c = Self.islamicCalendar.dateComponents([.month, .day], from: day.startDate.addingTimeInterval(12 * 3600))
            return c.month == m && (dd == nil || c.day == dd)
        }
    }

    private static let islamicCalendar = Calendar(identifier: .islamicUmmAlQura)

    /// Chúa nhật Phục Sinh theo lịch Gregory (thuật toán Meeus/Jones/Butcher).
    static func easterSunday(_ y: Int) -> SolarDay {
        let a = y % 19, b = y / 100, c = y % 100
        let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
        let n = h + l - 7 * ((a + 11 * h + 22 * l) / 451) + 114
        return SolarDay(y, n / 31, n % 31 + 1)
    }

    /// Chúa nhật đầu tiên kể từ một ngày.
    static func sunday(onOrAfter day: SolarDay) -> SolarDay { day + (7 - day.weekday) % 7 }
}

/// Bộ lễ người dùng bật thêm. Lễ phổ thông luôn có, không nằm ở đây.
enum HolidaySet: String, CaseIterable, Identifiable {
    case phatGiao, congGiao, tinLanh, caoDai, hoaHao, hoiGiao
    case khmer, cham, hoa, tayNung, thai, mong

    typealias Entry = (rule: HolidayRule, holiday: Holiday)

    static let key = "holidaySets"
    static let limit = 3
    static let faiths: [HolidaySet] = [.phatGiao, .congGiao, .tinLanh, .caoDai, .hoaHao, .hoiGiao]
    static let peoples: [HolidaySet] = [.khmer, .cham, .hoa, .tayNung, .thai, .mong]

    var id: Self { self }

    /// Các bộ đang bật, đọc từ kho chung của app và widget.
    static var active: [HolidaySet] { parse(BlocStore().defaults.string(forKey: key) ?? "") }

    static func parse(_ raw: String) -> [HolidaySet] {
        Array(raw.split(separator: ",").compactMap { HolidaySet(rawValue: String($0)) }.prefix(limit))
    }

    /// Bật hoặc tắt một bộ. Đã đủ thì không bật thêm.
    static func toggling(_ set: HolidaySet, in raw: String) -> String {
        var sets = parse(raw)
        if let i = sets.firstIndex(of: set) { sets.remove(at: i) } else if sets.count < limit { sets.append(set) }
        return sets.map(\.rawValue).joined(separator: ",")
    }

    var name: String {
        switch self {
        case .phatGiao: "Phật giáo"
        case .congGiao: "Công giáo"
        case .tinLanh: "Tin Lành"
        case .caoDai: "Cao Đài"
        case .hoaHao: "Phật giáo Hòa Hảo"
        case .hoiGiao: "Hồi giáo"
        case .khmer: "Khmer"
        case .cham: "Chăm"
        case .hoa: "Hoa"
        case .tayNung: "Tày, Nùng"
        case .thai: "Thái"
        case .mong: "Mông"
        }
    }

    /// Lễ rơi vào một ngày: ngày quan trọng đứng trước, trùng tên chỉ giữ một.
    static func holidays(on day: SolarDay, lunar: LunarDay, sets: [HolidaySet]) -> [Holiday] {
        var found: [Holiday] = []
        for entry in sets.flatMap(\.entries) + common where entry.rule.matches(day, lunar) {
            if let i = found.firstIndex(where: { $0.name == entry.holiday.name }) {
                found[i].isMajor = found[i].isMajor || entry.holiday.isMajor
            } else {
                found.append(entry.holiday)
            }
        }
        return found.filter(\.isMajor) + found.filter { !$0.isMajor }
    }

    private static func major(_ rule: HolidayRule, _ name: String, _ hedge: String? = nil) -> Entry {
        (rule, Holiday(name: name, isMajor: true, hedge: hedge))
    }
    private static func minor(_ rule: HolidayRule, _ name: String, _ hedge: String? = nil) -> Entry {
        (rule, Holiday(name: name, hedge: hedge))
    }

    // MARK: Phổ thông

    static let common: [Entry] = [
        minor(.lunarEnd(12), "Giao thừa"), major(.lunar(101), "Tết Nguyên Đán"), minor(.lunar(102), "Mùng 2 Tết"),
        minor(.lunar(103), "Mùng 3 Tết"), minor(.lunar(115), "Tết Nguyên tiêu"), minor(.lunar(303), "Tết Hàn thực"),
        major(.lunar(310), "Giỗ Tổ Hùng Vương"), minor(.lunar(415), "Lễ Phật Đản"), minor(.lunar(505), "Tết Đoan Ngọ"),
        minor(.lunar(715), "Lễ Vu Lan"), major(.lunar(815), "Tết Trung Thu"), minor(.lunar(1015), "Tết Hạ nguyên"),
        minor(.lunar(1223), "Ông Công, Ông Táo chầu trời"),
        major(.solar(101), "Tết Dương lịch"), minor(.solar(203), "Ngày thành lập Đảng"), minor(.solar(214), "Lễ Tình nhân"),
        minor(.solar(227), "Ngày Thầy thuốc Việt Nam"), minor(.solar(308), "Quốc tế Phụ nữ"),
        minor(.solar(326), "Ngày thành lập Đoàn"), major(.solar(430), "Ngày Giải phóng miền Nam"),
        minor(.solar(501), "Quốc tế Lao động"), minor(.solar(507), "Chiến thắng Điện Biên Phủ"),
        minor(.yearly { HolidayRule.sunday(onOrAfter: SolarDay($0, 5, 8)) }, "Ngày của Mẹ"),
        minor(.solar(519), "Ngày sinh Chủ tịch Hồ Chí Minh"), minor(.solar(601), "Quốc tế Thiếu nhi"),
        minor(.yearly { HolidayRule.sunday(onOrAfter: SolarDay($0, 6, 15)) }, "Ngày của Cha"),
        minor(.solar(621), "Ngày Báo chí Việt Nam"), minor(.solar(628), "Ngày Gia đình Việt Nam"),
        minor(.solar(727), "Ngày Thương binh, Liệt sĩ"), minor(.solar(819), "Cách mạng Tháng Tám"),
        major(.solar(902), "Quốc khánh"), minor(.solar(1010), "Giải phóng Thủ đô"),
        minor(.solar(1013), "Ngày Doanh nhân Việt Nam"), minor(.solar(1020), "Ngày Phụ nữ Việt Nam"),
        minor(.solar(1031), "Halloween"), minor(.solar(1120), "Ngày Nhà giáo Việt Nam"),
        minor(.solar(1124), "Ngày Văn hóa Việt Nam"), minor(.solar(1222), "Ngày thành lập Quân đội Nhân dân"),
        major(.solar(1225), "Lễ Giáng sinh"),
    ]

    // MARK: Từng bộ

    var entries: [Entry] { Self.table[self] ?? [] }

    private static let moonSighting = "Lịch Umm al-Qura, có thể lệch một ngày theo việc xem trăng"

    private static let table: [HolidaySet: [Entry]] = [
        .phatGiao: [
            minor(.lunar(101), "Vía Đức Phật Di Lặc"), minor(.lunar(208), "Đức Phật xuất gia"),
            minor(.lunar(215), "Đức Phật nhập Niết bàn"), minor(.lunar(219), "Vía Quán Thế Âm đản sinh"),
            major(.lunar(415), "Lễ Phật Đản"), minor(.lunar(619), "Vía Quán Thế Âm thành đạo"),
            major(.lunar(715), "Lễ Vu Lan"), minor(.lunarEnd(7), "Vía Địa Tạng Vương Bồ Tát"),
            minor(.lunar(919), "Vía Quán Thế Âm xuất gia"), minor(.lunar(1117), "Vía Đức Phật A Di Đà"),
            major(.lunar(1208), "Đức Phật thành đạo"),
        ],
        .congGiao: [
            minor(.solar(101), "Đức Maria, Mẹ Thiên Chúa"),
            minor(.yearly { HolidayRule.sunday(onOrAfter: SolarDay($0, 1, 2)) }, "Lễ Chúa Hiển Linh"),
            major(.easter(-46), "Thứ Tư Lễ Tro"), minor(.yearly(saintJoseph), "Lễ Thánh Giuse"),
            minor(.yearly(annunciation), "Lễ Truyền Tin"), minor(.easter(-7), "Chúa nhật Lễ Lá"),
            minor(.easter(-3), "Thứ Năm Tuần Thánh"), minor(.easter(-2), "Thứ Sáu Tuần Thánh"),
            major(.easter(0), "Lễ Phục Sinh"),
            minor(.easter(42), "Lễ Chúa Thăng Thiên", "Có nơi mừng vào thứ Năm trước đó"),
            major(.easter(49), "Lễ Chúa Thánh Thần Hiện Xuống"), minor(.easter(56), "Lễ Chúa Ba Ngôi"),
            minor(.easter(63), "Lễ Mình Máu Thánh Chúa"), major(.solar(815), "Đức Mẹ Lên Trời"),
            minor(.solar(1101), "Lễ Các Thánh Nam Nữ"), minor(.solar(1102), "Lễ Các Đẳng Linh Hồn"),
            major(.yearly { advent($0) - 14 }, "Các Thánh Tử Đạo Việt Nam"),
            minor(.yearly { advent($0) - 7 }, "Lễ Chúa Kitô Vua"), minor(.yearly(advent), "Chúa nhật I Mùa Vọng"),
            minor(.yearly { y in
                let day = SolarDay(y, 12, 8)
                return day.weekday == 0 ? day + 1 : day
            }, "Đức Mẹ Vô Nhiễm Nguyên Tội"),
            major(.solar(1225), "Lễ Giáng sinh"),
        ],
        .tinLanh: [
            minor(.easter(-2), "Lễ Thương Khó"), major(.easter(0), "Lễ Phục Sinh"), minor(.easter(39), "Lễ Thăng Thiên"),
            major(.easter(49), "Lễ Ngũ Tuần"), minor(.solar(1031), "Kỷ niệm Cải Chánh"), major(.solar(1225), "Lễ Giáng sinh"),
        ],
        .caoDai: [
            major(.lunar(109), "Vía Đức Chí Tôn"), major(.lunar(815), "Hội Yến Diêu Trì Cung"),
            major(.lunar(1015), "Kỷ niệm Khai Đạo Cao Đài"),
        ],
        .hoaHao: [
            major(.lunar(518), "Kỷ niệm Khai sáng Đạo"), major(.lunar(1125), "Đản sinh Đức Huỳnh Giáo chủ"),
        ],
        .hoiGiao: [
            major(.islamic(9, 1), "Bắt đầu tháng Ramadan", moonSighting), major(.islamic(10, 1), "Lễ Eid al-Fitr", moonSighting),
            major(.islamic(12, 10), "Lễ Roya Haji", moonSighting), minor(.islamic(3, 12), "Lễ Maulid", moonSighting),
        ],
        .khmer: [
            major(.solar(414), "Tết Chol Chnam Thmay", "Có năm lệch một ngày"),
            major(.lunar(901), "Lễ Sene Dolta", "Lễ kéo dài ba ngày, ngày bắt đầu thay đổi theo năm và theo nơi"),
            major(.lunar(1015), "Lễ Ok Om Bok"),
        ],
        .cham: [
            major(.yearly { y in kate[y].map { SolarDay(y, $0 / 100, $0 % 100) } }, "Lễ hội Katê",
                  "Tính theo Chăm lịch, nên xem lại thông báo của địa phương"),
        ],
        .hoa: [
            major(.lunar(115), "Tết Nguyên tiêu"), major(.lunar(323), "Vía Bà Thiên Hậu"),
            minor(.lunar(624), "Vía Quan Thánh Đế Quân", "Người Triều Châu thường mừng ngày 13/5 âm lịch"),
            minor(.term("Đông chí"), "Tết Đông chí"), minor(.lunar(1224), "Tiễn Ông Táo"),
        ],
        .tayNung: [
            minor(.lunarEnd(1), "Tết Đắp Nọi"), major(.lunar(303), "Tết Thanh minh"),
            major(.lunar(715), "Tết Rằm tháng Bảy"),
        ],
        .thai: [major(.lunar(714), "Tết Xíp Xí", "Có nơi tổ chức sớm hơn vài ngày")],
        .mong: [major(.lunar(1201), "Tết Nào Pê Chầu", "Có nơi ăn Tết từ cuối tháng Mười Một âm lịch")],
    ]

    /// Ngày chính lễ Katê (1/7 Chăm lịch). Năm 2022, 2025 và 2026 khớp báo chí; các năm sau theo bảng của chambani.com.
    private static let kate = [2022: 1024, 2025: 1021, 2026: 1010, 2027: 930, 2028: 1018, 2029: 1007, 2030: 1026, 2031: 1015, 2032: 1003, 2033: 1023, 2034: 1012, 2035: 1002, 2036: 1019, 2037: 1009, 2038: 1028, 2039: 1017, 2040: 1005, 2041: 1024, 2042: 1014, 2043: 1003, 2044: 1021, 2045: 1010, 2046: 1029, 2047: 1018, 2048: 1007, 2049: 1026, 2050: 1015]

    /// Chúa nhật thứ nhất Mùa Vọng: bốn Chúa nhật trước Giáng sinh.
    @Sendable private static func advent(_ y: Int) -> SolarDay { HolidayRule.sunday(onOrAfter: SolarDay(y, 11, 27)) }

    /// 19/3, dời đi khi trùng Chúa nhật Mùa Chay hoặc Tuần Thánh.
    @Sendable static func saintJoseph(_ y: Int) -> SolarDay {
        let day = SolarDay(y, 3, 19), palm = HolidayRule.easterSunday(y) - 7
        if day >= palm { return palm - 1 }
        return day.weekday == 0 ? day + 1 : day
    }

    /// 25/3, dời sang sau Bát nhật Phục Sinh khi trùng Tuần Thánh hoặc Bát nhật.
    @Sendable static func annunciation(_ y: Int) -> SolarDay {
        let day = SolarDay(y, 3, 25), easter = HolidayRule.easterSunday(y)
        if day >= easter - 7 && day <= easter + 7 { return easter + 8 }
        return day.weekday == 0 ? day + 1 : day
    }
}

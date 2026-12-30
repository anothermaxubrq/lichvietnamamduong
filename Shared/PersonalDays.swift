import Foundation

/// Một ngày do người dùng tự thêm: giỗ, sinh nhật, kỷ niệm, cái hẹn lặp lại.
/// Dữ liệu này không tạo lại được, nên thêm trường mới thì phải để tùy chọn, và không đổi tên trường cũ.
struct PersonalDay: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var isLunar: Bool
    var month: Int
    var day: Int
    /// Ngày JDN nếu chỉ diễn ra một lần.
    var onceJDN: Int?
    /// Cách lặp. Không có, mà cũng không phải ngày một lần, thì lặp mỗi năm vào ngày và tháng trên.
    var repeats: Repeat?

    var rule: Repeat { repeats ?? Repeat(unit: .year) }

    /// Tháng không đủ ngày thì tính vào ngày cuối tháng, cả âm lẫn dương.
    func matches(_ solar: SolarDay, _ lunar: LunarDay) -> Bool {
        if let onceJDN { return solar.jdn == onceJDN }
        let r = rule
        guard solar.jdn >= r.startJDN, solar.jdn <= r.untilJDN ?? .max else { return false }
        switch r.unit {
        case .day: return (solar.jdn - r.startJDN) % r.every == 0
        case .week: return weekHits(r, solar)
        case .month, .year:
            let span = isLunar ? MonthSpan(lunar) : MonthSpan(solar)
            return takes(r, span) && dayHits(r, solar, span)
        }
    }

    /// Các lần sắp tới, kể cả hôm nay, tới hết năm 2100.
    func occurrences(from today: SolarDay, limit: Int) -> [SolarDay] {
        if let onceJDN { return onceJDN >= today.jdn ? [SolarDay(jdn: onceJDN)] : [] }
        let r = rule
        let end = min(SolarDay(2100, 12, 31).jdn, r.untilJDN ?? .max)
        var d = max(today, SolarDay(jdn: r.startJDN))
        var found: [SolarDay] = []
        while d.jdn <= end && found.count < limit {
            switch r.unit {
            case .day:
                let late = (d.jdn - r.startJDN) % r.every
                if late == 0 { found.append(d) }
                d = d + (r.every - late)
            case .week:
                if weekHits(r, d) { found.append(d) }
                d = d + 1
            case .month, .year:
                // Nhảy từng tháng, vì tính âm lịch cho từng ngày thì chậm.
                let span = isLunar ? MonthSpan(AmLich.lunar(d)) : MonthSpan(d)
                let next = span.first + span.length
                if takes(r, span) {
                    found += (d.jdn..<next.jdn).map(SolarDay.init(jdn:)).filter { $0.jdn <= end && dayHits(r, $0, span) }
                }
                d = next
            }
        }
        return Array(found.prefix(limit))
    }

    func next(from today: SolarDay) -> SolarDay? { occurrences(from: today, limit: 1).first }

    private func weekHits(_ r: Repeat, _ d: SolarDay) -> Bool {
        // JDN chia hết cho 7 là Thứ Hai, nên mỗi tuần bắt đầu từ Thứ Hai.
        (d.jdn / 7 - r.startJDN / 7) % r.every == 0
            && (r.weekdays ?? [SolarDay(jdn: r.startJDN).weekday]).contains(d.weekday)
    }

    /// Tháng này có nằm trong nhịp lặp không. Tháng nhuận chỉ tính khi lặp mỗi tháng.
    private func takes(_ r: Repeat, _ span: MonthSpan) -> Bool {
        if r.unit == .month {
            if span.isLeap { return r.every == 1 }
            return (span.year * 12 + span.month - r.startYear * 12 - month) % r.every == 0
        }
        return !span.isLeap && (span.year - r.startYear) % r.every == 0 && (r.months ?? [month]).contains(span.month)
    }

    private func dayHits(_ r: Repeat, _ d: SolarDay, _ span: MonthSpan) -> Bool {
        if let ordinal = r.ordinal, let kind = r.ordinalDay, !isLunar {
            guard Repeat.fits(d.weekday, kind) else { return false }
            let days = (0..<span.length).map { span.first + $0 }.filter { Repeat.fits($0.weekday, kind) }
            return ordinal < 0 ? days.last == d : days.count >= ordinal && days[ordinal - 1] == d
        }
        let days = (r.unit == .month ? r.monthDays : nil) ?? [day]
        return days.contains { min($0, span.length) == d.jdn - span.first.jdn + 1 }
    }

    /// Khoảng cách trung bình giữa hai lần, tính bằng ngày.
    var gap: Int {
        guard onceJDN == nil else { return .max }
        let r = rule
        switch r.unit {
        case .day: return r.every
        case .week: return 7 * r.every / max(r.weekdays?.count ?? 1, 1)
        case .month: return 30 * r.every / max(r.ordinal == nil ? r.monthDays?.count ?? 1 : 1, 1)
        case .year: return 365 * r.every / max(r.months?.count ?? 1, 1)
        }
    }

    /// Ngày dương của một ngày, tháng, năm; ngày âm thì lấy tháng chính, không lấy tháng nhuận.
    static func solar(isLunar: Bool, _ year: Int, _ month: Int, _ day: Int) -> SolarDay {
        guard isLunar else {
            let span = MonthSpan(SolarDay(year, month, 1))
            return span.first + (min(day, span.length) - 1)
        }
        var span = MonthSpan(AmLich.lunar(SolarDay(year, 1, 15)))
        for _ in 0..<16 where !(span.year == year && span.month == month && !span.isLeap) {
            span = MonthSpan(AmLich.lunar(span.first + span.length))
        }
        return span.first + (min(day, span.length) - 1)
    }

    // MARK: Lưu trữ

    static let key = "personalDays"
    private static let backupKey = "personalDaysBackup"

    static var active: [PersonalDay] { load(BlocStore().defaults) }

    static func load(_ defaults: UserDefaults) -> [PersonalDay] {
        defaults.data(forKey: key).flatMap(decode) ?? []
    }

    static func decode(_ data: Data) -> [PersonalDay]? { try? JSONDecoder().decode([PersonalDay].self, from: data) }

    static func save(_ days: [PersonalDay], to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(days) else { return }
        // Bản cũ không đọc được thì cất riêng, không ghi đè mất.
        if let old = defaults.data(forKey: key), decode(old) == nil { defaults.set(old, forKey: backupKey) }
        defaults.set(data, forKey: key)
    }
}

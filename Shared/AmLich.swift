import Foundation

/// Một ngày dương lịch, không gắn với giờ hay múi giờ.
struct SolarDay: Hashable, Comparable, Codable {
    /// Số ngày Julius (JDN) của ngày này.
    let jdn: Int

    init(jdn: Int) { self.jdn = jdn }

    init(_ year: Int, _ month: Int, _ day: Int) {
        let a = (14 - month) / 12
        let y = year + 4800 - a
        let m = month + 12 * a - 3
        jdn = day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    /// Ngày trên đồng hồ của người dùng tại thời điểm `date`.
    init(_ date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(c.year!, c.month!, c.day!)
    }

    var ymd: (year: Int, month: Int, day: Int) {
        let a = jdn + 32044
        let b = (4 * a + 3) / 146097
        let c = a - 146097 * b / 4
        let d = (4 * c + 3) / 1461
        let e = c - 1461 * d / 4
        let m = (5 * e + 2) / 153
        return (100 * b + d - 4800 + m / 10, m + 3 - 12 * (m / 10), e - (153 * m + 2) / 5 + 1)
    }

    /// 0 = Chủ Nhật … 6 = Thứ Bảy.
    var weekday: Int { (jdn + 1) % 7 }

    /// Nửa đêm đầu ngày theo múi giờ của máy.
    var startDate: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let d = ymd
        let date = calendar.date(from: DateComponents(year: d.year, month: d.month, day: d.day))!
        return calendar.startOfDay(for: date)
    }

    static func < (a: SolarDay, b: SolarDay) -> Bool { a.jdn < b.jdn }
    static func + (a: SolarDay, n: Int) -> SolarDay { SolarDay(jdn: a.jdn + n) }
    static func - (a: SolarDay, n: Int) -> SolarDay { SolarDay(jdn: a.jdn - n) }
}

struct LunarDay: Equatable {
    var day: Int
    var month: Int
    var year: Int
    var isLeap: Bool
    /// 30 là tháng đủ, 29 là tháng thiếu.
    var monthLength: Int
    /// JDN của mùng một.
    var monthStart: Int
}

/// Âm lịch Việt Nam: sóc và trung khí tính theo giờ UTC+7.
/// Công thức sóc và kinh độ Mặt Trời theo Jean Meeus.
enum AmLich {
    static let zone = 7.0 / 24.0

    static func lunar(_ day: SolarDay) -> LunarDay {
        let k = newMoonIndex(onOrBefore: day.jdn)
        let start = newMoonDay(k)
        let length = newMoonDay(k + 1) - start

        // Tháng 11 âm luôn chứa Đông chí.
        let y = day.ymd.year
        var k11 = month11(of: y)
        var year = y
        if k11 > k { k11 = month11(of: y - 1); year = y - 1 }
        let next11 = month11(of: year + 1)

        var offset = k - k11
        var isLeap = false
        if next11 - k11 == 13 {
            // Tháng nhuận là tháng đầu tiên không có trung khí.
            var leap = 1
            while hasMajorTerm(k11 + leap) { leap += 1 }
            if offset == leap { isLeap = true }
            if offset >= leap { offset -= 1 }
        }
        let month = (10 + offset) % 12 + 1
        return LunarDay(day: day.jdn - start + 1, month: month,
                        year: month >= 11 && offset < 2 ? year : year + 1,
                        isLeap: isLeap, monthLength: length, monthStart: start)
    }

    /// Chỉ số tiết khí bắt đầu trong ngày (0 = Xuân phân, 15° mỗi tiết), nếu có.
    static func solarTerm(startingOn jdn: Int) -> Int? {
        let before = termIndex(atStartOf: jdn), after = termIndex(atStartOf: jdn + 1)
        return before == after ? nil : after
    }

    /// Tiết khí của một ngày; ngày chuyển tiết thì tính tiết mới.
    static func solarTerm(on jdn: Int) -> Int { termIndex(atStartOf: jdn + 1) }

    // MARK: Thiên văn

    private static func termIndex(atStartOf jdn: Int) -> Int {
        Int(sunLongitude(Double(jdn) - 0.5 - zone) / 15) % 24
    }

    private static func hasMajorTerm(_ k: Int) -> Bool {
        termIndex(atStartOf: newMoonDay(k)) / 2 != termIndex(atStartOf: newMoonDay(k + 1)) / 2
    }

    /// Tháng chứa Đông chí của năm dương `year`.
    private static func month11(of year: Int) -> Int {
        var d = SolarDay(year, 12, 19).jdn
        while termIndex(atStartOf: d + 1) < 18 { d += 1 }
        return newMoonIndex(onOrBefore: d)
    }

    private static func newMoonIndex(onOrBefore jdn: Int) -> Int {
        var k = Int(((Double(jdn) - 2451550.1) / 29.530588861).rounded(.down)) + 1
        while newMoonDay(k) > jdn { k -= 1 }
        return k
    }

    static func newMoonDay(_ k: Int) -> Int {
        Int((newMoon(k) + 0.5 + zone).rounded(.down))
    }

    /// Chênh lệch TT − UT, tính bằng ngày.
    private static func deltaT(_ jd: Double) -> Double {
        let y = 2000 + (jd - 2451545) / 365.25
        let t = y - 2000
        let seconds: Double
        switch y {
        case ..<1961: seconds = 29.07 + 0.407 * (y - 1950) - pow(y - 1950, 2) / 233 + pow(y - 1950, 3) / 2547
        case ..<1986: seconds = 45.45 + 1.067 * (y - 1975) - pow(y - 1975, 2) / 260 - pow(y - 1975, 3) / 718
        case ..<2005: seconds = 63.86 + 0.3345 * t - 0.060374 * t * t + 0.0017275 * pow(t, 3) + 0.000651814 * pow(t, 4) + 0.00002373599 * pow(t, 5)
        default: seconds = 64.7 + 0.22 * (y - 2005)
        }
        return seconds / 86400
    }

    /// Thời điểm sóc thứ k kể từ 6/1/2000, ngày Julius theo UT (Meeus, chương 49).
    private static func newMoon(_ index: Int) -> Double {
        let k = Double(index), T = k / 1236.85
        func s(_ degrees: Double) -> Double { sin(degrees * .pi / 180) }
        let jde = 2451550.09766 + 29.530588861 * k + 0.00015437 * T * T - 0.00000015 * T * T * T
        let E = 1 - 0.002516 * T - 0.0000074 * T * T
        let M = 2.5534 + 29.1053567 * k - 0.0000014 * T * T
        let N = 201.5643 + 385.81693528 * k + 0.0107582 * T * T
        let F = 160.7108 + 390.67050284 * k - 0.0016118 * T * T
        let O = 124.7746 - 1.56375588 * k + 0.0020672 * T * T
        var c = -0.4072 * s(N) + 0.17241 * E * s(M) + 0.01608 * s(2 * N) + 0.01039 * s(2 * F)
        c += 0.00739 * E * s(N - M) - 0.00514 * E * s(N + M) + 0.00208 * E * E * s(2 * M)
        c += -0.00111 * s(N - 2 * F) - 0.00057 * s(N + 2 * F) + 0.00056 * E * s(2 * N + M)
        c += -0.00042 * s(3 * N) + 0.00042 * E * s(M + 2 * F) + 0.00038 * E * s(M - 2 * F)
        c += -0.00024 * E * s(2 * N - M) - 0.00017 * s(O) - 0.00007 * s(N + 2 * M)
        c += 0.00004 * s(2 * N - 2 * F) + 0.00004 * s(3 * M) + 0.00003 * s(N + M - 2 * F)
        c += 0.00003 * s(2 * N + 2 * F) - 0.00003 * s(N + M + 2 * F) + 0.00003 * s(N - M + 2 * F)
        c += -0.00002 * s(N - M - 2 * F) - 0.00002 * s(3 * N + M) + 0.00002 * s(4 * N)
        c += 0.000325 * s(299.77 + 0.107408 * k - 0.009173 * T * T) + 0.000165 * s(251.88 + 0.016321 * k)
        c += 0.000164 * s(251.83 + 26.651886 * k) + 0.000126 * s(349.42 + 36.412478 * k)
        c += 0.00011 * s(84.66 + 18.206239 * k) + 0.000062 * s(141.74 + 53.303771 * k)
        c += 0.00006 * s(207.14 + 2.453732 * k) + 0.000056 * s(154.84 + 7.30686 * k)
        let jd = jde + c
        return jd - deltaT(jd)
    }

    /// Kinh độ biểu kiến của Mặt Trời, tính bằng độ trong [0, 360).
    private static func sunLongitude(_ jdUT: Double) -> Double {
        let jd = jdUT + deltaT(jdUT)
        let T = (jd - 2451545) / 36525, P = (jd - 2415020) / 36525
        func s(_ degrees: Double) -> Double { sin(degrees * .pi / 180) }
        let L = 280.46646 + 36000.76983 * T + 0.0003032 * T * T
        let M = 357.52911 + 35999.05029 * T - 0.0001537 * T * T
        var l = L + (1.914602 - 0.004817 * T) * s(M) + (0.019993 - 0.000101 * T) * s(2 * M) + 0.000289 * s(3 * M)
        // Nhiễu loạn do Kim tinh, Mộc tinh và Mặt Trăng.
        l += 0.00134 * s(153.23 + 22518.7541 * P + 90) + 0.00154 * s(216.57 + 45037.5082 * P + 90)
        l += 0.002 * s(312.69 + 32964.3577 * P + 90) + 0.00179 * s(350.74 + 445267.1142 * P)
        l += 0.00178 * s(231.19 + 20.2 * P)
        // Quang sai và chương động.
        l += -0.00569 - 0.00478 * s(125.04 - 1934.136 * T)
        l = l.truncatingRemainder(dividingBy: 360)
        return l < 0 ? l + 360 : l
    }
}

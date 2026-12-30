import Foundation
import simd
import SwiftUI
import Testing

struct AmLichTests {
    /// Tờ lịch bloc thật ngày 18/4/2007.
    @Test func matchesPrintedSheet() {
        let i = DayInfo(SolarDay(2007, 4, 18))
        #expect(i.weekday == "Thứ Tư")
        #expect(i.lunar.day == 2 && i.lunarMonth == "Tháng Ba" && i.lunar.monthLength == 30)
        #expect(i.canChiYear == "Đinh Hợi" && i.canChiMonth == "Giáp Thìn")
        #expect(i.canChiDay == "Nhâm Ngọ")
        #expect(i.terms.map(\.lunarDay) == [4, 20] && i.terms.map { DayInfo.termNames[$0.term] } == ["Cốc vũ", "Lập hạ"])
    }

    /// Ngày Max muốn nhảy tới từ lịch tháng.
    @Test func farDay() {
        let i = DayInfo(SolarDay(1998, 1, 8))
        #expect(i.weekday == "Thứ Năm" && i.lunarDate == "Ngày 11 tháng Chạp" && i.canChiYear == "Đinh Sửu")
    }

    /// Các năm Tết Việt Nam sớm hơn Tết Trung Quốc: 1968, 1969, 1985, 2007, 2030, 2053.
    @Test(arguments: [(1968, 1, 29), (1969, 2, 16), (1985, 1, 21), (2007, 2, 17), (2024, 2, 10), (2025, 1, 29),
                      (2026, 2, 17), (2027, 2, 6), (2028, 1, 26), (2029, 2, 13), (2030, 2, 2), (2053, 2, 18)])
    func tet(y: Int, m: Int, d: Int) {
        let l = AmLich.lunar(SolarDay(y, m, d))
        #expect(l.day == 1 && l.month == 1 && l.year == y && !l.isLeap)
        #expect(DayInfo(SolarDay(y, m, d) - 1).holidays.map(\.name) == ["Giao thừa"])
    }

    @Test(arguments: [(2020, 4), (2023, 2), (2025, 6), (2028, 5), (2031, 3), (2033, 11)])
    func leapMonth(year: Int, month: Int) {
        let days = (0..<420).map { AmLich.lunar(SolarDay(year, 1, 1) + $0) }
        #expect(Set(days.filter { $0.isLeap && $0.year == year }.map(\.month)) == [month])
    }

    /// Đi hết 1968–2100: ngày âm liền mạch, tháng 29 hoặc 30 ngày, mỗi năm đủ 24 tiết.
    @Test func continuous() {
        var previous = AmLich.lunar(SolarDay(1967, 12, 31))
        for jdn in SolarDay(1968, 1, 1).jdn...SolarDay(2100, 12, 31).jdn {
            let l = AmLich.lunar(SolarDay(jdn: jdn))
            #expect(l.monthLength == 29 || l.monthLength == 30)
            if l.day != previous.day + 1 {
                #expect(l.day == 1 && previous.day == previous.monthLength)
            }
            previous = l
        }
    }

    @Test func solarRoundTrip() {
        for jdn in 2_439_000..<2_490_000 {
            let d = SolarDay(jdn: jdn).ymd
            #expect(SolarDay(d.year, d.month, d.day).jdn == jdn)
        }
    }
}

struct BlocStoreTests {
    let store: BlocStore
    let morning = SolarDay(2027, 2, 6).startDate.addingTimeInterval(7 * 3600)
    let today = SolarDay(2027, 2, 6)

    init() { store = BlocStore(defaults: UserDefaults(suiteName: "test-\(UUID())")!) }

    @Test func startsAtToday() {
        #expect(store.tearsByHand && store.topSheet(at: morning) == today)
        store.startIfNeeded(now: morning)
        #expect(!store.isWaiting(at: morning))
    }

    /// Sáng hôm sau: chạm lần đầu góc giấy vểnh, chạm nữa mới xé.
    @Test func yesterdayTearsOnSecondTap() {
        store.startIfNeeded(now: morning)
        let next = morning.addingTimeInterval(86400)
        #expect(store.isWaiting(at: next) && store.topSheet(at: next) == today)
        store.tap(at: next)
        #expect(store.liftEnd(at: next) != nil && store.topSheet(at: next) == today)
        store.tap(at: next.addingTimeInterval(2))
        #expect(!store.isWaiting(at: next.addingTimeInterval(3)) && store.topSheet(at: next.addingTimeInterval(3)) == today + 1)
        #expect(store.liftEnd(at: next.addingTimeInterval(3)) == nil)
    }

    /// Chưa xé thì tới 8 giờ sáng tự sang hôm nay, và sáng sau lại có tờ để xé.
    @Test func oldSheetLeavesAtEight() {
        store.startIfNeeded(now: morning)
        let next = (today + 1).startDate
        #expect(store.topSheet(at: next.addingTimeInterval(60)) == today)
        #expect(store.waitEnd(at: next) == next.addingTimeInterval(8 * 3600))
        #expect(store.topSheet(at: next.addingTimeInterval(8 * 3600 - 1)) == today)
        #expect(store.topSheet(at: next.addingTimeInterval(8 * 3600)) == today + 1)
        #expect(store.waitEnd(at: next.addingTimeInterval(8 * 3600)) == nil)
        #expect(store.topSheet(at: (today + 2).startDate) == today + 1)
    }

    /// Tờ hôm nay chạm bao nhiêu lần cũng không xé lố.
    @Test func todayOnlyLifts() {
        store.startIfNeeded(now: morning)
        for i in 0..<5 {
            let t = morning.addingTimeInterval(Double(i))
            store.tap(at: t)
            #expect((store.liftEnd(at: t) != nil) == (i % 2 == 0))
            #expect(store.topSheet(at: t) == today)
        }
        #expect(store.liftEnd(at: morning.addingTimeInterval(4 + BlocStore.liftDuration)) == nil)
    }

    @Test func offMeansNoWaiting() {
        store.startIfNeeded(now: morning)
        store.tearsByHand = false
        #expect(store.topSheet(at: (today + 1).startDate) == today + 1)
    }

    /// Xem ngày khác trong app không tính là đã xé tờ hôm qua.
    @Test func browsingKeepsYesterday() {
        store.startIfNeeded(now: morning)
        let next = morning.addingTimeInterval(86400)
        store.reached(today + 9, now: next)
        store.reached(SolarDay(1998, 1, 8), now: next)
        #expect(store.isWaiting(at: next))
        store.reached(today + 1, now: next)
        #expect(!store.isWaiting(at: next))
    }

    @Test func remembersDesign() {
        #expect(store.design == .moc)
        store.design = .trang
        #expect(store.design == .trang)
    }
}

struct InkTests {
    @Test func neighbouringSheetsDiffer() {
        for i in 0..<14 {
            let day = SolarDay(2026, 12, 27) + i
            #expect(DayInfo(day).ink != DayInfo(day + 1).ink)
        }
    }
}

struct HolidayTests {
    /// Bỏ dấu cách không ngắt để so chữ.
    private func plain(_ s: String?) -> String? { s?.replacingOccurrences(of: "\u{00A0}", with: " ") }
    private func names(_ y: Int, _ m: Int, _ d: Int, _ sets: HolidaySet...) -> [String] {
        DayInfo(SolarDay(y, m, d), sets: sets).holidays.map(\.name)
    }

    @Test(arguments: [(1998, 4, 12), (2000, 4, 23), (2008, 3, 23), (2024, 3, 31), (2025, 4, 20), (2026, 4, 5), (2027, 3, 28), (2038, 4, 25)])
    func easter(y: Int, m: Int, d: Int) { #expect(HolidayRule.easterSunday(y) == SolarDay(y, m, d)) }

    /// Đối chiếu với lịch phụng vụ Việt Nam 2027.
    @Test(arguments: [(1, 3, "Lễ Chúa Hiển Linh"), (2, 10, "Thứ Tư Lễ Tro"), (3, 19, "Lễ Thánh Giuse"), (3, 21, "Chúa nhật Lễ Lá"),
                      (4, 5, "Lễ Truyền Tin"), (5, 9, "Lễ Chúa Thăng Thiên"), (5, 16, "Lễ Chúa Thánh Thần Hiện Xuống"),
                      (5, 23, "Lễ Chúa Ba Ngôi"), (5, 30, "Lễ Mình Máu Thánh Chúa"), (11, 14, "Các Thánh Tử Đạo Việt Nam"),
                      (11, 21, "Lễ Chúa Kitô Vua"), (11, 28, "Chúa nhật I Mùa Vọng"), (12, 8, "Đức Mẹ Vô Nhiễm Nguyên Tội")])
    func catholic2027(m: Int, d: Int, name: String) { #expect(names(2027, m, d, .congGiao).contains(name)) }

    @Test func publishedDates() {
        #expect(names(2026, 5, 27, .hoiGiao) == ["Lễ Roya Haji"])
        #expect(names(2027, 3, 9, .hoiGiao) == ["Lễ Eid al-Fitr"])
        #expect(names(2026, 10, 10, .cham, .khmer) == ["Lễ hội Katê", "Lễ Sene Dolta", "Giải phóng Thủ đô"])
        #expect(names(2027, 5, 9) == ["Ngày của Mẹ"] && names(2027, 6, 20) == ["Ngày của Cha"])
    }

    @Test func sameDay() {
        #expect(names(2027, 12, 25, .congGiao, .tinLanh) == ["Lễ Giáng sinh"])
        let rich = DayInfo(SolarDay(2026, 10, 10), sets: [.cham, .khmer])
        #expect(plain(rich.holiday) == "Lễ hội Katê · Lễ Sene Dolta +1" && plain(rich.holidayShort) == "Lễ hội Katê +2")
    }

    @Test func offSetsStayQuiet() { #expect(names(2026, 5, 27).isEmpty && names(2026, 10, 10) == ["Giải phóng Thủ đô"]) }

    @Test func countdown() {
        func text(_ m: Int, _ d: Int) -> String? { plain(DayInfo(SolarDay(2027, m, d), sets: []).countdown) }
        #expect(text(9, 1) == "Ngày mai là Quốc khánh")
        #expect(text(8, 30) == "Còn 3 ngày nữa tới Quốc khánh")
        #expect(text(8, 26) == "Còn 1 tuần nữa tới Quốc khánh")
        #expect(text(8, 19) == "Còn 2 tuần nữa tới Quốc khánh")
        #expect(text(8, 20) == nil)
    }

    @Test func atMostThreeSets() {
        var raw = ""
        for set in [HolidaySet.phatGiao, .khmer, .hoa, .cham] { raw = HolidaySet.toggling(set, in: raw) }
        #expect(HolidaySet.parse(raw) == [.phatGiao, .khmer, .hoa])
        raw = HolidaySet.toggling(.khmer, in: raw)
        #expect(HolidaySet.parse(HolidaySet.toggling(.cham, in: raw)) == [.phatGiao, .hoa, .cham])
    }

    /// Mỗi lễ của mỗi bộ đều có mặt trong 400 ngày tới.
    @Test func everyEntryOccurs() {
        let days = (0..<400).map { SolarDay(2027, 1, 1) + $0 }.map { ($0, AmLich.lunar($0)) }
        for entry in HolidaySet.common + HolidaySet.allCases.flatMap(\.entries) {
            #expect(days.contains { entry.rule.matches($0.0, $0.1) }, "\(entry.holiday.name)")
        }
    }
}

struct RitualTests {
    private func make(_ plan: FastingPlan, custom: Set<Int> = []) -> Rituals {
        var r = Rituals()
        r.plan = plan
        r.customDays = custom
        return r
    }

    @Test func shortMonths() {
        #expect(make(.ten).fastingDays(monthLength: 29) == [1, 8, 14, 15, 18, 23, 24, 27, 28, 29])
        #expect(make(.six).fastingDays(monthLength: 29) == [8, 14, 15, 23, 28, 29])
        #expect(make(.four).fastingDays(monthLength: 29) == [1, 14, 15, 29])
        #expect(make(.eight).fastingDays(monthLength: 29) == [1, 8, 14, 15, 18, 23, 24, 29])
        #expect(make(.caoDai).fastingDays(monthLength: 29) == [1, 8, 14, 15, 23, 29])
        #expect(make(.custom, custom: [5, 30]).fastingDays(monthLength: 29) == [5, 29])
        for plan in FastingPlan.allCases { #expect(make(plan).fastingDays(monthLength: 30).count == plan.days.count) }
    }

    /// Mỗi tháng âm luôn đủ số ngày chay, kể cả khi bù sang mùng 1 tháng sau.
    @Test func hoaHaoMakesUp() {
        let r = make(.hoaHao)
        for n in 0..<800 {
            let day = SolarDay(2026, 1, 1) + n, lunar = AmLich.lunar(day)
            if lunar.day == 1 {
                #expect(r.on(day, lunar: lunar).contains(.fasting) == (AmLich.lunar(day + -1).monthLength == 29))
            }
        }
    }

    @Test func catholicDays() {
        var r = Rituals()
        r.catholic = .fridays
        func on(_ m: Int, _ d: Int) -> [Ritual] { let x = SolarDay(2027, m, d); return r.on(x, lunar: AmLich.lunar(x)) }
        #expect(on(2, 10) == [.catholicFast] && on(3, 26) == [.catholicFast])
        #expect(on(2, 12) == [.catholicAbstinence] && on(3, 12) == [.catholicAbstinence])
        #expect(on(3, 19).isEmpty && on(1, 1).isEmpty && on(4, 2).isEmpty && on(2, 13).isEmpty)
        r.catholic = .obligatory
        #expect(on(2, 12).isEmpty && on(2, 10) == [.catholicFast])
    }

    @Test func roundTrip() {
        var r = make(.custom, custom: [1, 15, 30])
        r.offers = true
        r.catholic = .fridays
        r.ramadan = true
        #expect(Rituals(r.raw) == r && Rituals("") == Rituals() && Rituals("").isEmpty)
        var p = ReminderPrefs()
        p.rituals.isOn = true
        p.tear.minute = 300
        #expect(ReminderPrefs(p.raw) == p && !ReminderPrefs("").isAnyOn)
    }
}

struct ReminderTests {
    private let now = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: SolarDay(2027, 9, 1).startDate)!

    private func plan(personal: [PersonalDay] = [], _ change: (inout ReminderPrefs) -> Void) -> [Reminder] {
        var p = ReminderPrefs(), r = Rituals()
        r.plan = .two
        r.offers = true
        change(&p)
        return ReminderPlan.all(from: now, prefs: p, sets: [], rituals: r, personal: personal)
    }

    @Test func offMeansNone() { #expect(plan { _ in }.isEmpty) }

    @Test func mergesSameDay() {
        let all = plan { $0.holidays.isOn = true; $0.rituals.isOn = true }
        #expect(all.first?.title == "Ngày mai: Quốc khánh" && all.first?.day == SolarDay(2027, 9, 1))
        #expect(all.contains { $0.day == SolarDay(2027, 9, 14) && $0.title == "Ngày mai: Tết Trung Thu · Ăn chay · Cúng rằm" })
        #expect(Set(all.map { "\($0.day.jdn)-\($0.minute)" }).count == all.count)
        #expect(zip(all, all.dropFirst()).allSatisfy { $0.day <= $1.day })
    }

    @Test func skipsPassedHours() {
        #expect(plan { $0.holidays.isOn = true; $0.holidays.minute = 8 * 60 }.first?.title != "Ngày mai: Quốc khánh")
    }

    @Test func ritualsAlone() {
        let all = plan { $0.rituals.isOn = true; $0.rituals.lead = 0 }
        #expect(all.first { $0.day == SolarDay(2027, 9, 15) }?.title == "Hôm nay: Ăn chay · Cúng rằm")
    }

    @Test func ramadanOnlyOnce() {
        var p = ReminderPrefs(), r = Rituals()
        p.rituals.isOn = true
        r.ramadan = true
        #expect(ReminderPlan.all(from: now, prefs: p, sets: [], rituals: r, personal: [], days: 350).count == 1)
    }

    /// Hết chỗ thì ngày của người dùng ở xa vẫn được giữ, ngày chay gần mới nhường.
    @Test func personalKeepsItsSeat() {
        let gio = PersonalDay(name: "Giỗ ông", isLunar: false, month: 7, day: 20)
        let all = plan(personal: [gio]) { $0.personal.isOn = true; $0.rituals.isOn = true }
        let (kept, refill) = ReminderPlan.fitting(all, limit: 10)
        #expect(kept.count == 10 && kept.filter(\.isPersonal).count == 2)
        #expect(kept.contains { $0.title == "Ngày mai: Giỗ ông" } && kept.contains { $0.title == "Hôm nay: Giỗ ông" })
        let lastRitual = kept.last { !$0.isPersonal }
        #expect(refill != nil && lastRitual != nil && refill! > lastRitual!.day)
    }
}

struct PersonalDayTests {
    private func dates(_ day: PersonalDay, _ years: ClosedRange<Int>) -> [SolarDay] {
        (SolarDay(years.lowerBound, 1, 1).jdn...SolarDay(years.upperBound, 12, 31).jdn).map(SolarDay.init(jdn:))
            .filter { day.matches($0, AmLich.lunar($0)) }
    }

    /// Mỗi năm âm đúng một lần, kể cả ngày 30 của tháng thiếu và năm có tháng nhuận.
    @Test(arguments: [1, 6, 12]) func lunarThirtieth(month: Int) {
        let found = dates(PersonalDay(name: "Giỗ", isLunar: true, month: month, day: 30), 2024...2040)
        #expect(Set(found.map { AmLich.lunar($0).year }).count == found.count && found.count >= 16)
        #expect(found.allSatisfy { let l = AmLich.lunar($0); return l.day == l.monthLength && !l.isLeap })
    }

    @Test func leapDay() {
        let found = dates(PersonalDay(name: "Sinh nhật", isLunar: false, month: 2, day: 29), 2026...2029)
        #expect(found == [SolarDay(2026, 2, 28), SolarDay(2027, 2, 28), SolarDay(2028, 2, 29), SolarDay(2029, 2, 28)])
    }

    @Test func once() {
        let day = PersonalDay(name: "Cưới", isLunar: false, month: 5, day: 2, onceJDN: SolarDay(2027, 5, 2).jdn)
        #expect(dates(day, 2026...2029) == [SolarDay(2027, 5, 2)])
        #expect(day.next(from: SolarDay(2027, 5, 3)) == nil && day.next(from: SolarDay(2027, 5, 2)) == SolarDay(2027, 5, 2))
    }

    /// Ngày của người dùng đứng trước lễ khi trùng ngày và khi đếm ngược.
    @Test func goesFirst() {
        let mine = [PersonalDay(name: "Giỗ bà", isLunar: false, month: 9, day: 2), PersonalDay(name: "Sinh nhật mẹ", isLunar: false, month: 9, day: 5)]
        #expect(DayInfo(SolarDay(2027, 9, 2), sets: [], personal: mine).holidays.map(\.name) == ["Giỗ bà", "Quốc khánh"])
        let eve = DayInfo(SolarDay(2027, 9, 1), sets: [], personal: [mine[1]])
        #expect(eve.countdown?.hasPrefix("Còn 4 ngày") == true && eve.countdowns.count == 2)
    }

    /// Dữ liệu đã lưu từ bản đầu phải luôn đọc được.
    @Test func readsFirstVersion() {
        let json = #"[{"id":"6F9619FF-8B86-D011-B42D-00CF4FC964FF","name":"Giỗ ông nội","isLunar":true,"month":3,"day":10}]"#
        let days = PersonalDay.decode(Data(json.utf8))
        #expect(days?.first?.name == "Giỗ ông nội" && days?.first?.onceJDN == nil)
    }

    @Test func keepsUnreadableData() {
        let name = "test-\(UUID().uuidString)", defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(Data("hỏng".utf8), forKey: PersonalDay.key)
        PersonalDay.save([PersonalDay(name: "A", isLunar: true, month: 1, day: 1)], to: defaults)
        #expect(PersonalDay.load(defaults).count == 1 && defaults.data(forKey: "personalDaysBackup") == Data("hỏng".utf8))
    }
}

struct RepeatTests {
    private let today = SolarDay(2026, 12, 30)

    private func day(_ start: SolarDay, lunar: Bool = false, _ rule: Repeat) -> PersonalDay {
        let l = AmLich.lunar(start), s = start.ymd
        var r = rule
        r.startJDN = start.jdn
        r.startYear = lunar ? l.year : s.year
        return PersonalDay(name: "Hẹn", isLunar: lunar, month: lunar ? l.month : s.month, day: lunar ? l.day : s.day, repeats: r)
    }

    /// Cái hẹn của Max: Chủ Nhật đầu tiên của tháng 1 mỗi năm.
    @Test func firstSundayOfJanuary() {
        let d = day(today, Repeat(unit: .year, months: [1], ordinal: 1, ordinalDay: 0))
        #expect(d.occurrences(from: today, limit: 3) == [SolarDay(2027, 1, 3), SolarDay(2028, 1, 2), SolarDay(2029, 1, 7)])
        #expect(d.summary == "Mỗi năm vào Chủ Nhật đầu tiên của tháng 1")
        #expect(DayInfo(SolarDay(2027, 1, 2), sets: [], personal: [d]).countdown == "Ngày mai là Hẹn")
    }

    @Test func weeks() {
        let d = day(today, Repeat(unit: .week, every: 2, weekdays: [1, 3]))
        // 30/12/2026 là Thứ Tư; tuần sau nghỉ, tuần kế tiếp có cả hai ngày.
        #expect(d.occurrences(from: today, limit: 4) == [today, SolarDay(2027, 1, 11), SolarDay(2027, 1, 13), SolarDay(2027, 1, 25)])
        #expect(d.summary == "Mỗi 2 tuần vào Thứ Hai, Thứ Tư")
    }

    @Test func daysAndEnd() {
        let d = day(today, Repeat(unit: .day, every: 3, untilJDN: SolarDay(2027, 1, 6).jdn))
        #expect(d.occurrences(from: SolarDay(2026, 12, 31), limit: 9) == [SolarDay(2027, 1, 2), SolarDay(2027, 1, 5)])
        #expect(d.next(from: SolarDay(2027, 1, 6)) == nil)
    }

    @Test func monthEnds() {
        let d = day(SolarDay(2027, 1, 31), Repeat(unit: .month))
        #expect(d.occurrences(from: today, limit: 3) == [SolarDay(2027, 1, 31), SolarDay(2027, 2, 28), SolarDay(2027, 3, 31)])
        let last = day(today, Repeat(unit: .month, every: 2, ordinal: -1, ordinalDay: 5))
        #expect(last.occurrences(from: today, limit: 2) == [SolarDay(2027, 2, 26), SolarDay(2027, 4, 30)])
        // Thứ Hai lần thứ 5 chỉ có ở vài tháng.
        let fifth = day(today, Repeat(unit: .month, ordinal: 5, ordinalDay: 1))
        #expect(fifth.occurrences(from: today, limit: 2) == [SolarDay(2027, 3, 29), SolarDay(2027, 5, 31)])
    }

    /// Mỗi tháng thì gồm cả tháng nhuận; mỗi hai năm thì theo năm âm và bỏ tháng nhuận.
    @Test func lunar() {
        let monthly = day(PersonalDay.solar(isLunar: true, 2028, 1, 15), lunar: true, Repeat(unit: .month))
        let rows = monthly.occurrences(from: today, limit: 13).map { AmLich.lunar($0) }
        #expect(rows.allSatisfy { $0.day == 15 && $0.year == 2028 } && rows.filter(\.isLeap).count == 1)
        let start = PersonalDay.solar(isLunar: true, 2027, 3, 10)
        let biennial = day(start, lunar: true, Repeat(unit: .year, every: 2))
        let years = biennial.occurrences(from: today, limit: 4).map { AmLich.lunar($0) }
        #expect(years.map(\.year) == [2027, 2029, 2031, 2033] && years.allSatisfy { $0.day == 10 && $0.month == 3 && !$0.isLeap })
        #expect(biennial.summary == "Mỗi 2 năm vào ngày 10 tháng 3 âm lịch")
    }

    /// Hai cách tìm, từng ngày và nhảy tháng, phải ra cùng kết quả.
    @Test func bothWaysAgree() {
        let rules = [Repeat(unit: .day, every: 10), Repeat(unit: .week, every: 3, weekdays: [0, 6]), Repeat(unit: .month, every: 5),
                     Repeat(unit: .month, monthDays: [1, 15, 30]), Repeat(unit: .year, every: 2, months: [2, 6, 12])]
        for rule in rules {
            for lunar in [true, false] {
                let d = day(today, lunar: lunar, rule)
                let slow = (0..<1500).map { today + $0 }.filter { d.matches($0, AmLich.lunar($0)) }
                #expect(!slow.isEmpty && d.occurrences(from: today, limit: slow.count) == slow)
            }
        }
    }

    @Test func draft() {
        // Ngày lưu từ bản đầu mở ra rồi lưu lại thì không đổi gì.
        let old = PersonalDay(name: "Giỗ", isLunar: true, month: 3, day: 10)
        #expect(PersonalDraft(old, today: today).preset == .yearly && PersonalDraft(old, today: today).result == old)
        let once = PersonalDay(name: "Cưới", isLunar: false, month: 5, day: 2, onceJDN: SolarDay(2025, 5, 2).jdn)
        #expect(PersonalDraft(once, today: today).result == once)
        for rule in [Repeat(unit: .week, every: 2), Repeat(unit: .year, months: [1], ordinal: 1, ordinalDay: 0), Repeat(unit: .year, untilJDN: today.jdn + 900)] {
            let d = day(today, rule)
            #expect(PersonalDraft(d, today: today).result == d)
        }
        // Chọn ngày đã qua trong năm thì nhảy sang năm sau.
        var new = PersonalDraft(PersonalDay(name: "A", isLunar: false, month: 5, day: 2), today: today)
        new.preset = .once
        #expect(new.result.onceJDN == SolarDay(2027, 5, 2).jdn)
    }

    /// Đúng đường Max sẽ đi: thêm ngày, đổi sang dương lịch, tùy chỉnh theo thứ.
    @Test func draftReachesNextSunday() {
        let l = AmLich.lunar(today)
        var d = PersonalDraft(PersonalDay(name: "Hẹn", isLunar: true, month: l.month, day: l.day), today: today)
        d.day.isLunar = false
        d.switchCalendar()
        d.preset = .custom
        d.rule.months = [1]
        (d.rule.ordinal, d.rule.ordinalDay) = (1, 0)
        #expect(d.start == today && d.result.next(from: today) == SolarDay(2027, 1, 3))
    }

    @Test func storesNewFields() throws {
        let d = day(today, Repeat(unit: .month, monthDays: [1, 15], untilJDN: 2_470_000))
        #expect(PersonalDay.decode(try JSONEncoder().encode([d])) == [d])
    }

    /// Cái hẹn dày đứng sau ngày lễ, không đếm ngược, chỉ nhắc một lần và không chiếm chỗ của ngày giỗ.
    @Test func frequentStaysModest() {
        let daily = day(today, Repeat(unit: .day)), gio = PersonalDay(name: "Giỗ ông", isLunar: false, month: 10, day: 20)
        let info = DayInfo(SolarDay(2027, 1, 1), sets: [], personal: [daily, gio])
        #expect(info.holidays.map(\.name) == ["Tết Dương lịch", "Hẹn"])
        #expect(DayInfo(SolarDay(2027, 3, 20), sets: [], personal: [daily]).countdowns.allSatisfy { !$0.contains("Hẹn") })
        var p = ReminderPrefs()
        p.personal.isOn = true
        let all = ReminderPlan.all(from: today.startDate, prefs: p, sets: [], rituals: Rituals(), personal: [daily, gio])
        #expect(all.filter { $0.title.contains("Hẹn") }.allSatisfy { $0.title.hasPrefix("Hôm nay") })
        #expect(ReminderPlan.fitting(all, limit: 62).kept.filter { $0.title.contains("Giỗ ông") }.count == 2)
    }
}

struct ScrapTests {
    private func store(_ name: String = "test-\(UUID().uuidString)") -> BlocStore { BlocStore(defaults: UserDefaults(suiteName: name)!) }
    private func at(_ d: SolarDay, _ hour: Int) -> Date { Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: d.startDate)! }

    @Test func pileGrowsWithTears() {
        let s = store(), d = SolarDay(2027, 1, 10)
        s.startIfNeeded(now: at(d, 12))
        // Hôm cài: chỉ có bảy tờ tặng.
        #expect(s.scraps(now: at(d, 12)) == (d - 7).jdn...(d - 1).jdn)
        // Sáng hôm sau chưa xé thì tờ hôm cài chưa rơi vào chồng; xé rồi, hoặc quá 8 giờ, thì có.
        #expect(s.scraps(now: at(d + 1, 6)).count == 7)
        #expect(s.scraps(now: at(d + 1, 9)) == (d - 7).jdn...d.jdn)
        s.reached(d + 1, now: at(d + 1, 6))
        #expect(s.scraps(now: at(d + 1, 6)) == (d - 7).jdn...d.jdn)
        #expect(s.scraps(now: at(d + 400, 12)).count == 407)
        // Vặn đồng hồ lùi cũng không hỏng.
        #expect(s.scraps(now: at(d - 9, 12)).count == 1)
    }

    /// Bản cũ chưa ghi ngày cài.
    @Test func upgradeKeepsOldestKnown() {
        let s = store(), d = SolarDay(2027, 1, 10)
        s.defaults.set(d.jdn, forKey: "sheet")
        s.startIfNeeded(now: at(d + 3, 12))
        #expect(s.scraps(now: at(d + 3, 12)) == (d - 7).jdn...(d + 2).jdn)
    }

    @Test func notes() throws {
        let n = BackNotes(folder: URL.temporaryDirectory.appending(path: UUID().uuidString)), d = SolarDay(2026, 12, 29)
        defer { try? FileManager.default.removeItem(at: n.folder) }
        #expect(n.all().isEmpty && n.text(d).isEmpty)
        #expect(n.save(text: "Đi chợ Tết\nmua lá dong", d) && n.save(drawing: Data([1, 2]), d - 3))
        #expect(n.all().map(\.day) == [d, d - 3] && n.all()[0].text.hasSuffix("lá dong") && n.all()[1].hasDrawing)
        n.save(text: "  ", d)
        n.save(drawing: nil, d - 3)
        #expect(n.all().isEmpty)
        // Ghi không được thì phải báo.
        #expect(!BackNotes(folder: URL(filePath: "/khong/co")).save(text: "a", d))
    }
}

struct ToyTests {
    private func play(_ bin: SIMD2<Double>, right: Double, up: Double) -> Toss.Phase {
        var t = Toss(bin: bin)
        t.launch(right: right, up: up)
        for _ in 0..<700 { t.step(1 / 60) }
        return t.phase
    }

    /// Hướng búng thẳng tới sọt trên màn hình.
    private func aim(_ bin: SIMD2<Double>) -> Double { bin.x / bin.y / ((Toss.eye - 0.75) - (Toss.eye - Toss.binHeight) / bin.y) }

    @Test(arguments: [SIMD2(0, 2.6), SIMD2(-0.5, 2.2), SIMD2(0.5, 3.4), SIMD2(0.3, 2.9)]) func goodFlicksScore(bin: SIMD2<Double>) {
        // Ở mỗi chỗ đặt sọt phải có một khoảng lực búng đủ rộng để người chơi trúng được.
        let hits = stride(from: 0.5, through: 4, by: 0.05).filter { play(bin, right: aim(bin) * $0, up: $0) == .scored }
        #expect(hits.count >= 12, "chỉ có \(hits.count) mức lực trúng")
        #expect(play(bin, right: aim(bin) * 0.3, up: 0.3) == .missed || bin.y < 2.3)
        #expect(play(bin, right: 6, up: 2) == .missed)
    }

    @Test func downwardFlickStays() {
        var t = Toss()
        t.launch(right: 1, up: -2)
        #expect(t.phase == .held)
    }

    @Test func glides() {
        var far: [Double] = []
        for power in stride(from: 0.0, through: 1, by: 0.1) {
            for angle in [-0.2, 0, 0.3, 0.6, 1.2] {
                var g = Glide(power: power, angle: angle)
                for _ in 0..<3600 where !g.isLanded { g.step(1 / 60) }
                #expect(g.isLanded && g.x.isFinite)
                far.append(g.distance)
            }
        }
        #expect(far.max()! > 15 && far.max()! < 80 && far.min()! < 9)
    }

    /// Gấp hay vò kiểu gì thì tờ giấy cũng không mất miếng nào.
    @Test func foldingKeepsTheSheet() {
        for p in stride(from: 0.0, through: 4, by: 0.25) {
            var area = 0.0
            for f in PaperMesh.plane(p) {
                for i in 1..<f.p.count - 1 {
                    let a: SIMD3<Double> = f.p[i] - f.p[0], b: SIMD3<Double> = f.p[i + 1] - f.p[0]
                    area += simd_length(simd_cross(a, b)) / 2
                }
            }
            #expect(abs(area - PaperMesh.ratio) < 1e-6)
        }
    }
}

struct CaroTests {
    private func at(_ x: Int, _ y: Int) -> Int { y * CaroBoard.cols + x }

    private func board(x: [Int], o: [Int]) -> CaroBoard {
        var b = CaroBoard()
        x.forEach { b.place($0, 1) }
        o.forEach { b.place($0, 2) }
        return b
    }

    @Test func rules() {
        for (dx, dy) in [(1, 0), (0, 1), (1, 1), (1, -1)] {
            let row = (-1...7).map { at(1 + $0 * dx, 7 + $0 * dy) }
            let five = Array(row[1...5])
            #expect(board(x: five, o: []).winner == 1)
            #expect(board(x: five, o: [row[0]]).winner == 1)
            // Chặn hai đầu thì năm không tính, sáu vẫn tính.
            #expect(board(x: five, o: [row[0], row[6]]).winner == nil)
            #expect(board(x: Array(row[1...6]), o: [row[0], row[7]]).winner == 1)
            #expect(board(x: Array(row[1...4]), o: []).winner == nil)
            #expect(Set(board(x: Array(row[1...6]), o: []).winningCells) == Set(row[1...6]))
        }
        // Mép giấy không phải quân chặn, và hàng không vắt sang dòng dưới.
        #expect(board(x: (0..<5).map { at($0, 3) }, o: [at(5, 3)]).winner == 1)
        #expect(board(x: (7..<12).map { at(0, 3) + $0 }, o: []).winner == nil)
    }

    /// Đi rồi đi lại thì điểm phải về đúng như cũ.
    @Test func bookkeepingIsReversible() {
        let moves = (0..<CaroBoard.count).shuffled()
        var b = CaroBoard()
        for (i, c) in moves.enumerated() { b.place(c, i % 2 + 1) }
        for c in moves.dropFirst(20).reversed() { b.clear(c) }
        let fresh = CaroBoard(moves: Array(moves.prefix(20)))
        #expect(b.score == fresh.score && b.fours == fresh.fours && b.fives == fresh.fives && b.filled == 20)
    }

    @Test(arguments: [CaroMatch.Rival.gentle, .strong]) func botTakesWinsAndBlocks(rival: CaroMatch.Rival) {
        let four = (2..<6).map { at($0, 6) }
        #expect([at(1, 6), at(6, 6)].contains(CaroBot.move(on: board(x: four, o: []), side: 1, rival: rival)))
        #expect(CaroBot.move(on: board(x: four, o: [at(1, 6)]), side: 2, rival: rival) == at(6, 6))
    }

    @Test func strongBotStopsOpenThree() {
        let b = board(x: (3..<6).map { at($0, 6) }, o: [at(4, 8), at(8, 2)])
        let move = CaroBot.move(on: b, side: 2, rival: .strong)
        #expect([at(1, 6), at(2, 6), at(6, 6), at(7, 6)].contains(move))
    }

    /// Bản gỡ lỗi tính chậm hơn bản bán nhiều lần, nên giờ nghĩ phải gần với trong app (0,7 giây) thì so mới đúng.
    @Test func strongBeatsGentle() async {
        let wins = await withTaskGroup(of: Bool.self) { group in
            for game in 0..<4 {
                group.addTask {
                    let strong = game % 2 + 1
                    var b = CaroBoard(), side = 1
                    while b.winner == nil && !b.isFull {
                        let move = CaroBot.move(on: b, side: side, rival: side == strong ? .strong : .gentle, seconds: 0.6)
                        #expect(b.cells[move] == 0)
                        b.place(move, side)
                        side = 3 - side
                    }
                    return b.winner == strong
                }
            }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        #expect(wins >= 3)
    }

    @Test func matchUndoAndSave() {
        var m = CaroMatch(moves: [1, 2, 3, 4], rival: .strong)
        #expect(m.side == 1 && !m.isBotTurn)
        m.undo()
        #expect(m.moves == [1, 2])
        m = CaroMatch(moves: [70], rival: .gentle, botStarts: true)
        #expect(!m.canUndo && m.side == 2)
        let d = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        m.save(to: d)
        #expect(CaroMatch.load(from: d) == m)
        d.set(Data("hong".utf8), forKey: "caro")
        #expect(CaroMatch.load(from: d) == CaroMatch())
        m.restart()
        #expect(m.moves.isEmpty && !m.botStarts)
    }
}

struct SheetLifeTests {
    @Test func rules() {
        var caro = SheetLife(), blank = SheetLife()
        caro.caro = CaroMatch(moves: [3])
        #expect(caro.refusal(.write, hasNote: false) != nil && caro.refusal(.caro, hasNote: false) == nil)
        #expect(blank.refusal(.caro, hasNote: true) != nil && blank.refusal(.write, hasNote: true) == nil)
        // Tờ từ bản cũ có cả hai thì mở được cả hai.
        #expect(caro.refusal(.write, hasNote: true) == nil && caro.refusal(.caro, hasNote: true) == nil)
        // Mở bàn cờ mà chưa đi quân nào thì vẫn viết được; chơi rồi xóa làm ván mới thì giấy vẫn có mực.
        blank.caro = CaroMatch()
        #expect(blank.refusal(.write, hasNote: false) == nil)
        caro.caro?.restart()
        #expect(caro.hasCaro && caro.caro?.moves.isEmpty == true)
        for use in [SheetLife.Use.toss, .plane] { #expect(caro.refusal(use, hasNote: true) == nil) }
        blank.folded = true
        #expect(blank.refusal(.plane, hasNote: false) == nil)
        blank.crumpled = true
        #expect(blank.refusal(.plane, hasNote: false) != nil && blank.refusal(.toss, hasNote: false) == nil)
    }

    @Test func storage() throws {
        let n = BackNotes(folder: URL.temporaryDirectory.appending(path: UUID().uuidString)), d = SolarDay(2026, 12, 29)
        defer { try? FileManager.default.removeItem(at: n.folder) }
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        // Ván cờ chung của bản cũ về tờ mới nhất, chữ trên tờ đó còn nguyên, và chỉ gắn một lần.
        n.save(text: "Đi chợ", d)
        CaroMatch(moves: [5, 6], rival: .strong).save(to: defaults)
        n.adoptOldCaro(from: defaults, onto: d)
        n.adoptOldCaro(from: defaults, onto: d + 1)
        #expect(n.life(d).caro?.moves == [5, 6] && n.text(d) == "Đi chợ" && n.life(d + 1) == SheetLife())
        #expect(n.lives().count == 1 && n.all().count == 1)
        try Data("hong".utf8).write(to: n.folder.appending(path: "\(d.jdn).json"))
        #expect(n.life(d) == SheetLife() && FileManager.default.fileExists(atPath: n.folder.appending(path: "\(d.jdn).json-hong").path))
        // Ván lưu từ bản trước không có trường games.
        #expect(try JSONDecoder().decode(CaroMatch.self, from: Data(#"{"moves":[1],"rival":2,"botStarts":false}"#.utf8)).isInked)
    }
}

struct SkinTests {
    /// Bộ có font riêng thì font phải nạp được, đủ dấu tiếng Việt, và luôn kèm giấy phép.
    @Test func ownFontsLoadWithLicense() throws {
        let skins = Skin.all.filter { $0.spec.fonts != nil }
        #expect(!skins.isEmpty)
        for skin in skins {
            for weight in [Font.Weight.black, .bold, .regular] {
                let font = try #require(skin.ctFont(20, weight))
                for c in "ĂÂĐÊÔƠƯẰẲẴẮẶẦẨẪẤẬỀỂỄẾỆỒỔỖỐỘỜỞỠỚỢỪỬỮỨỰỲỶỸÝỴăâđêôơưặậệộợựỹ0123456789→*" {
                    let text = Array(String(c).utf16)
                    var glyphs = [CGGlyph](repeating: 0, count: text.count)
                    #expect(CTFontGetGlyphsForCharacters(font, text, &glyphs, text.count), "thiếu \(c)")
                }
            }
            #expect(skin.license?.contains("SIL OPEN FONT LICENSE Version 1.1") == true)
        }
    }

    @Test func fillsPosterText() {
        let info = DayInfo(SolarDay(2027, 2, 6), sets: [], rituals: Rituals(""), personal: [])
        #expect(info.fill("{THỨ} {ngày}/{tháng}, {ngày âm}.{tháng âm}") == "THỨ BẢY 6/2, 1.1")
        #expect(!Skin.all.flatMap { s in SheetSize.allCases.flatMap { s.items($0) } }.contains { info.fill(($0.text ?? "") + ($0.rows ?? []).map(\.text).joined()).contains("{") })
    }

    /// Chưa mua thì widget không hiện bộ bán thêm, dù tên bộ đó đã nằm trong máy.
    @Test func unpaidSkinFallsBack() throws {
        let s = BlocStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        let skin = try #require(Design(rawValue: "phongcanh"))
        s.design = skin
        #expect(s.design == .moc)
        s.ownedSkins = ["phongcanh"]
        #expect(s.design == skin)
        // Bộ không còn trong app thì về bộ có sẵn.
        s.defaults.set("tet", forKey: Design.key)
        s.ownedSkins = ["phongcanh", "tet"]
        #expect(s.design == .moc)
        s.ownedSkins = []
        #expect(s.design == .moc)
        s.design = .trang
        #expect(s.design == .trang)
        #expect(Design(rawValue: "khong-co") == nil)
    }

    /// Bộ nào cũng phải có tên, mã bán riêng, hình bắt buộc, và chữ không tràn ra ngoài khung.
    /// Bộ Dê Con: vết cắn lớn dần từ thứ hai tới chủ nhật, mỗi tháng âm cao hơn tháng trước, tháng nhuận đứng giữa.
    @Test func goatFollowsTheCalendar() throws {
        let bites = [1, 2, 3, 4, 5, 6, 0].map { Bite.radius(100, weekday: $0) }
        #expect(zip(bites, bites.dropFirst()).allSatisfy { $0 < $1 } && bites[6] == 100)
        let heights = (0...22).map { Mountain<EmptyView>.ledge(1 + Double($0) / 2).y }
        #expect(zip(heights, heights.dropFirst()).allSatisfy { $0 > $1 })
        func info(_ d: SolarDay) -> DayInfo { DayInfo(d, sets: [], rituals: Rituals(""), personal: []) }
        let skin = try #require(Skin.all.first { $0.id == "decon" && $0.spec.figures == "climb" })
        // Năm 2028 nhuận tháng 5.
        let leap = try #require((0..<366).map { info(SolarDay(2028, 1, 1) + $0) }.first { $0.lunar.isLeap })
        #expect(leap.lunar.month == 5 && skin.climbStep(leap) == 5.5 && skin.figureNames(leap)[0] == "leo-05")
        let tet = SolarDay(2027, 2, 6)
        for n in 0..<(tet.jdn - SolarDay(2026, 2, 17).jdn) { #expect(info(tet - n).daysToTet == n) }
        #expect(info(tet).springLine == "Mùng 1 Tết" && info(tet - 1).springLine == "Đêm nay giao thừa" && info(tet - 38).springLine == "Còn 38 ngày tới Tết")
        #expect(info(tet + 7).springLine == "Mùa xuân")
    }

    @Test func everySkinIsComplete() {
        #expect(!Skin.all.isEmpty)
        #expect(Set(Skin.sets.map { $0[0].spec.productID }).count == Skin.sets.count)
        for skin in Skin.all {
            #expect(skin.spec.productID.hasPrefix("com.maxubrq.lichvietamduong.skin."))
            // Bộ dựng bằng chữ thì không có hình, nhưng phải có font (kiểm ở `ownFontsLoadWithLicense`).
            if skin.spec.fonts != nil && skin.spec.figures == nil {
                #expect(skin.spec.weekdays?.count == 7)
            } else if skin.spec.figures != nil {
                // Ngày nào trong năm cũng phải có đúng hình của nó, kể cả ngày của người dùng.
                for d in 0..<365 {
                    let info = DayInfo(SolarDay(2027, 1, 1) + d, sets: [], rituals: Rituals(""), personal: [])
                    #expect(skin.hasFile(skin.figureNames(info)[0]), "\(skin.rawValue) thiếu \(skin.figureNames(info)[0])")
                }
                #expect(skin.hasFile("hinh-gio") && skin.hasFile("hinh-sinhnhat"))
            } else if skin.spec.photo == nil {
                #expect(skin.hasFile("nen-dung") && skin.hasFile("hinh"), "\(skin.id) thiếu hình bắt buộc")
            } else {
                #expect(skin.photoName(DayInfo(SolarDay(2027, 1, 1), sets: [], rituals: Rituals(""), personal: [])) != nil)
            }
            for size in SheetSize.allCases {
                let items = skin.items(size), frame = CGRect(origin: .zero, size: size.canvas)
                // Mảng màu được tràn mép giấy, chữ thì không.
                #expect(items.allSatisfy { $0.box.count == 4 && ([.strip, .wave, .blob, .frame, .awning, .flower, .figure, .bite, .mountain, .redPaper].contains($0.show) || frame.contains($0.rect)) }, "\(skin.id) \(size)")
                func says(_ words: String) -> Bool { items.contains { (($0.text ?? "") + ($0.rows ?? []).map(\.text).joined()).lowercased().contains(words) } }
                #expect(items.contains { $0.show == .day } || says("{ngày}"), "\(skin.id) \(size) thiếu ngày dương")
                #expect(items.contains { $0.show == .lunarDate || $0.show == .lunarDay } || says("{ngày âm}"), "\(skin.id) \(size) thiếu ngày âm")
            }
        }
    }

    /// Mua một lần được cả ba biến thể, và lựa chọn đã lưu từ trước khi có biến thể vẫn còn nguyên.
    @Test func setsHaveVariants() throws {
        let set = try #require(Design.sets.first { $0.id == "phongcanh" })
        #expect(set.designs.map(\.rawValue) == ["phongcanh", "phongcanh.tranvien", "phongcanh.buuthiep"])
        #expect(set.designs.map(\.name) == ["Bloc", "Tràn viền", "Bưu thiếp"])
        #expect(Set(set.designs.compactMap(\.productID)).count == 1)
        #expect(Design.sets[0].designs == [.moc, .khoi, .trang])
        #expect(Set(Design.sets.flatMap(\.designs).map(\.rawValue)).count == Design.sets.flatMap(\.designs).count)
        let s = BlocStore(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        for design in set.designs {
            #expect(design.set == set && design.skin?.spec.layout?.count == 4)
            s.design = design
            s.ownedSkins = []
            #expect(s.design == .moc)
            s.ownedSkins = ["phongcanh"]
            #expect(s.design == design)
        }
        s.defaults.set("phongcanh", forKey: Design.key)
        #expect(s.design == set.designs[0])
    }

    @Test func figureFallsBack() throws {
        let skin = try #require(Skin.all.first)
        func info(_ d: SolarDay) -> DayInfo { DayInfo(d, sets: [], rituals: Rituals(""), personal: []) }
        #expect(skin.figureNames(info(SolarDay(2027, 2, 6))) == ["hinh-tet", "hinh-t7", "hinh-xuan", "hinh"])
        #expect(skin.figureNames(info(SolarDay(2027, 6, 14))) == ["hinh-t2", "hinh-ha", "hinh"])
        #expect(skin.figureNames(info(SolarDay(2027, 6, 14)), .small) == ["hinh-t2", "hinh"])
    }

    @Test func tetDaysAreRed() {
        #expect((0...3).map { DayInfo(SolarDay(2027, 2, 6) + $0, sets: [], rituals: Rituals(""), personal: []).isTet } == [true, true, true, false])
        #expect(!DayInfo(SolarDay(2027, 2, 5), sets: [], rituals: Rituals(""), personal: []).isTet)
    }
}

/// Mốc lấy từ tờ lịch in 1/1/2027 và lịch vạn niên của quantrimang.com, tra ngày 30/12/2026.
struct AlmanacTests {
    @Test(arguments: [
        (SolarDay(2026, 12, 30), "Tý Sửu Thìn Tỵ Mùi Tuất", "Thổ", "Đông chí", "Mãn", "Sâm", "Nhâm Tý"),
        (SolarDay(2026, 12, 31), "Tý Dần Mão Ngọ Mùi Dậu", "Thổ", "Đông chí", "Bình", "Tỉnh", "Giáp Tý"),
        (SolarDay(2027, 1, 1), "Dần Thìn Tỵ Thân Dậu Hợi", "Kim", "Đông chí", "Định", "Quỷ", "Bính Tý"),
        (SolarDay(2027, 1, 2), "Sửu Thìn Ngọ Mùi Tuất Hợi", "Kim", "Đông chí", "Chấp", "Liễu", "Mậu Tý"),
        (SolarDay(2027, 1, 3), "Tý Sửu Mão Ngọ Thân Dậu", "Mộc", "Đông chí", "Phá", "Tinh", "Canh Tý"),
        (SolarDay(2027, 1, 4), "Dần Mão Tỵ Thân Tuất Hợi", "Mộc", "Đông chí", "Nguy", "Trương", "Nhâm Tý"),
        (SolarDay(2027, 1, 5), "Tý Sửu Thìn Tỵ Mùi Tuất", "Thủy", "Tiểu hàn", "Nguy", "Dực", "Giáp Tý"),
        (SolarDay(2027, 1, 6), "Tý Dần Mão Ngọ Mùi Dậu", "Thủy", "Tiểu hàn", "Thành", "Chẩn", "Bính Tý"),
        (SolarDay(2027, 2, 4), "Tý Sửu Thìn Tỵ Mùi Tuất", "Thủy", "Lập xuân", "Kiến", "Giác", "Giáp Tý"),
        (SolarDay(2027, 2, 6), "Dần Thìn Tỵ Thân Dậu Hợi", "Thổ", "Lập xuân", "Mãn", "Đê", "Mậu Tý"),
        (SolarDay(2027, 6, 14), "Tý Sửu Mão Ngọ Thân Dậu", "Kim", "Mang chủng", "Phá", "Tất", "Giáp Tý"),
        (SolarDay(2027, 9, 16), "Dần Thìn Tỵ Thân Dậu Hợi", "Mộc", "Bạch lộ", "Trừ", "Giác", "Nhâm Tý"),
    ])
    func matchesPrintedAlmanac(_ day: SolarDay, _ hours: String, _ element: String, _ term: String, _ officer: String, _ star: String, _ hour: String) {
        let i = DayInfo(day, sets: [], rituals: Rituals(""), personal: [])
        #expect(i.goodHours.joined(separator: " ") == hours)
        #expect([i.element, i.term, i.officer, i.star, i.canChiFirstHour] == [element, term, officer, star, hour])
    }

    @Test func matchesSampleSheet() {
        let i = DayInfo(SolarDay(2027, 1, 1), sets: [], rituals: Rituals(""), personal: [])
        #expect(i.weekday == "Thứ Sáu" && i.weekdayEnglish == "Friday" && i.lunar.day == 24 && i.lunarMonthSized == "Tháng Mười Một (Đ)")
        #expect([i.canChiYear, i.canChiMonth, i.canChiDay] == ["Bính Ngọ", "Canh Tý", "Canh Thìn"])
    }
}

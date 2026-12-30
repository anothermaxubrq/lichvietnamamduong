import SwiftUI

/// Một nghi lễ rơi vào một ngày.
enum Ritual: Hashable {
    case fasting, newMoon, fullMoon, catholicFast, catholicAbstinence
    case ramadan(isFirst: Bool)

    var name: String {
        switch self {
        case .fasting: "Ăn chay"
        case .newMoon: "Cúng mùng một"
        case .fullMoon: "Cúng rằm"
        case .catholicFast: "Giữ chay, kiêng thịt"
        case .catholicAbstinence: "Kiêng thịt"
        case .ramadan: "Tháng chay Ramadan"
        }
    }

    var symbol: String {
        switch self {
        case .fasting, .catholicFast, .catholicAbstinence: "leaf.fill"
        case .newMoon, .fullMoon: "flame.fill"
        case .ramadan: "moon.stars.fill"
        }
    }
}

/// Các kiểu ăn chay theo ngày âm.
enum FastingPlan: String, CaseIterable, Identifiable {
    case off, two, four, fourAlt, six, eight, ten, caoDai, hoaHao, custom

    var id: Self { self }

    var name: String {
        switch self {
        case .off: "Không chọn"
        case .two: "2 ngày"
        case .four, .fourAlt: "4 ngày"
        case .six: "6 ngày"
        case .eight: "8 ngày"
        case .ten: "10 ngày"
        case .caoDai: "Cao Đài, 6 ngày"
        case .hoaHao: "Phật giáo Hòa Hảo, 4 ngày"
        case .custom: "Tự chọn ngày"
        }
    }

    /// Ngày âm của tháng đủ 30 ngày.
    var days: [Int] {
        switch self {
        case .off, .custom: []
        case .two: [1, 15]
        case .four: [1, 14, 15, 30]
        case .fourAlt: [1, 8, 15, 23]
        case .six: [8, 14, 15, 23, 29, 30]
        case .eight: [1, 8, 14, 15, 18, 23, 24, 30]
        case .ten: [1, 8, 14, 15, 18, 23, 24, 28, 29, 30]
        case .caoDai: [1, 8, 14, 15, 23, 30]
        case .hoaHao: [14, 15, 29, 30]
        }
    }
}

/// Người Công giáo chọn được nhắc những ngày nào.
enum CatholicPlan: Int, CaseIterable {
    case off, obligatory, fridays
}

/// Các nghi lễ người dùng đang giữ. Lưu thành một chuỗi trong kho chung của app và widget.
struct Rituals: Equatable {
    static let key = "rituals"

    var plan = FastingPlan.off
    /// Ngày âm người dùng tự chọn.
    var customDays: Set<Int> = []
    var offers = false
    var catholic = CatholicPlan.off
    var ramadan = false

    static var active: Rituals { Rituals(BlocStore().defaults.string(forKey: key) ?? "") }

    init() {}

    init(_ raw: String) {
        let parts = raw.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 5 else { return }
        plan = FastingPlan(rawValue: parts[0]) ?? .off
        customDays = Set(parts[1].split(separator: ",").compactMap { Int($0) }.filter { 1...30 ~= $0 })
        offers = parts[2] == "1"
        catholic = Int(parts[3]).flatMap(CatholicPlan.init) ?? .off
        ramadan = parts[4] == "1"
    }

    var raw: String {
        [plan.rawValue, customDays.sorted().map(String.init).joined(separator: ","),
         offers ? "1" : "0", String(catholic.rawValue), ramadan ? "1" : "0"].joined(separator: ";")
    }

    var isEmpty: Bool { (plan == .off || (plan == .custom && customDays.isEmpty)) && !offers && catholic == .off && !ramadan }

    /// Ngày chay của tháng âm có `length` ngày. Tháng thiếu thì ngày 30 lùi về ngày còn trống gần nhất,
    /// nên 28, 29, 30 thành 27, 28, 29.
    func fastingDays(monthLength length: Int) -> Set<Int> {
        var days = plan == .custom ? customDays : Set(plan.days)
        guard length < 30, days.remove(30) != nil, plan != .hoaHao else { return days }
        if let free = (1...length).last(where: { !days.contains($0) }) { days.insert(free) }
        return days
    }

    func on(_ day: SolarDay, lunar: LunarDay) -> [Ritual] {
        var found: [Ritual] = []
        if plan != .off {
            // Phật giáo Hòa Hảo: tháng thiếu thì mùng 1 tháng sau thay cho ngày 30.
            let isMakeUp = plan == .hoaHao && lunar.day == 1 && AmLich.lunar(day - 1).monthLength == 29
            if isMakeUp || fastingDays(monthLength: lunar.monthLength).contains(lunar.day) { found.append(.fasting) }
        }
        if offers {
            if lunar.day == 1 { found.append(.newMoon) }
            if lunar.day == 15 { found.append(.fullMoon) }
        }
        if catholic != .off {
            let easter = HolidayRule.easterSunday(day.ymd.year)
            if day == easter + -46 || day == easter + -2 {
                found.append(.catholicFast)
            } else if catholic == .fridays, day.weekday == 5, !Self.isSolemnFriday(day, easter: easter) {
                found.append(.catholicAbstinence)
            }
        }
        if ramadan, HolidayRule.islamic(9, nil).matches(day, lunar) {
            found.append(.ramadan(isFirst: HolidayRule.islamic(9, 1).matches(day, lunar)))
        }
        return found
    }

    /// Thứ Sáu trùng lễ trọng thì không buộc kiêng thịt (Giáo luật điều 1251).
    private static func isSolemnFriday(_ day: SolarDay, easter: SolarDay) -> Bool {
        let d = day.ymd
        return [101, 624, 629, 815, 1101, 1208, 1225].contains(d.month * 100 + d.day)
            || day == easter + 5 || day == easter + 68
            || day == HolidaySet.saintJoseph(d.year) || day == HolidaySet.annunciation(d.year)
    }
}

extension View {
    /// Treo `content` ngay dưới mép trái của view mà không đẩy các phần khác.
    func hanging(gap: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        overlay(alignment: .bottomLeading) {
            Color.clear.frame(width: 0, height: 0)
                .overlay(alignment: .topLeading) { content().padding(.top, gap) }
        }
    }
}

/// Dấu nghi lễ: hình nhỏ, có chữ khi đủ chỗ. Không có nghi lễ thì không chiếm chỗ.
struct RitualMark: View {
    var info: DayInfo
    var fontSize: CGFloat
    var design = Design.moc
    var showsText = false
    var isRow = false

    var body: some View {
        if !info.rituals.isEmpty {
            if showsText {
                let layout = isRow ? AnyLayout(HStackLayout(spacing: fontSize * 0.9))
                                   : AnyLayout(VStackLayout(alignment: .leading, spacing: fontSize * 0.2))
                layout {
                    ForEach(info.rituals, id: \.self) { ritual in
                        HStack(spacing: fontSize * 0.35) {
                            Image(systemName: ritual.symbol).font(.system(size: fontSize * 0.85))
                            Text(ritual.name)
                        }
                    }
                }
                .font(.system(size: fontSize, weight: .bold, design: design == .khoi ? .default : .serif))
                .lineLimit(1)
                .fixedSize()
            } else {
                HStack(spacing: fontSize * 0.2) {
                    ForEach(info.ritualSymbols, id: \.self) { Image(systemName: $0) }
                }
                .font(.system(size: fontSize * 0.85))
                .fixedSize()
            }
        }
    }
}

import SwiftUI

/// Tờ cả tháng, mở từ thanh dưới trên màn hình hẹp.
struct MonthSheet: View {
    @Binding var selected: SolarDay
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MonthView(selected: $selected) { dismiss() }
            .padding(16)
            .background { PaperBackground(seed: 7).ignoresSafeArea() }
            .presentationDetents([.fraction(0.65), .large])
            .presentationDragIndicator(.visible)
    }
}

/// Cả tháng dương với ngày âm bên dưới; chạm một ngày để lật lốc lịch tới đó.
struct MonthView: View {
    @Binding var selected: SolarDay
    var onPick: () -> Void
    @State private var year: Int
    @State private var month: Int
    @State private var isJumping = false
    @State private var target = Date.now

    init(selected: Binding<SolarDay>, onPick: @escaping () -> Void = {}) {
        _selected = selected
        self.onPick = onPick
        let d = selected.wrappedValue.ymd
        _year = State(initialValue: d.year)
        _month = State(initialValue: d.month)
    }

    var body: some View {
        let first = SolarDay(year, month, 1)
        let next = month == 12 ? SolarDay(year + 1, 1, 1) : SolarDay(year, month + 1, 1)
        let lead = (first.weekday + 6) % 7
        VStack(spacing: 14) {
            HStack {
                Button { step(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                    .accessibilityLabel("Tháng trước").disabled(year == 1968 && month == 1).opacity(isJumping ? 0 : 1)
                Spacer()
                Button { toggleJump() } label: {
                    HStack(spacing: 6) {
                        Text("Tháng \(month), \(String(year))").font(.system(size: 21, weight: .black, design: .serif)).lineLimit(1).fixedSize()
                        Image(systemName: "chevron.down").font(.system(size: 13, weight: .heavy))
                            .rotationEffect(.degrees(isJumping ? 180 : 0))
                    }
                    .frame(height: 44).contentShape(Rectangle())
                }
                .accessibilityHint("Chọn thẳng ngày, tháng, năm")
                Spacer()
                Button { step(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    .accessibilityLabel("Tháng sau").disabled(year == 2100 && month == 12).opacity(isJumping ? 0 : 1)
            }
            if isJumping {
                jump
                Spacer(minLength: 0)
            } else {
                grid(first: first, next: next, lead: lead)
                let days = (first.jdn..<next.jdn).map { DayInfo(SolarDay(jdn: $0)) }
                legend(days.flatMap(\.rituals))
                holidayList(days)
            }
        }
        .foregroundStyle(Color.ink)
        .buttonStyle(.plain)
        .onChange(of: selected) { _, day in
            year = day.ymd.year
            month = day.ymd.month
        }
    }

    private func grid(first: SolarDay, next: SolarDay, lead: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
            ForEach([1, 2, 3, 4, 5, 6, 0], id: \.self) { i in
                Text(DayInfo.weekdaysShort[i]).font(.system(size: 12, weight: .bold)).foregroundStyle(Color.inks[i])
            }
            ForEach(0..<lead, id: \.self) { Color.clear.frame(height: 1).id("trống\($0)") }
            ForEach(first.jdn..<next.jdn, id: \.self) { cell(DayInfo(SolarDay(jdn: $0))) }
        }
    }

    /// Chú giải các dấu nghi lễ có trong tháng.
    @ViewBuilder private func legend(_ rituals: [Ritual]) -> some View {
        let symbols = rituals.map(\.symbol).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        if !symbols.isEmpty {
            HStack(spacing: 16) {
                ForEach(symbols, id: \.self) { symbol in
                    HStack(spacing: 5) {
                        Image(systemName: symbol).font(.system(size: 10))
                        Text(symbol == "leaf.fill" ? "Ngày chay" : symbol == "flame.fill" ? "Ngày cúng" : "Ramadan")
                    }
                }
                Spacer(minLength: 0)
            }
            .font(.system(size: 13, weight: .medium, design: .serif))
            .foregroundStyle(Color(white: 0.3))
            .accessibilityHidden(true)
        }
    }

    /// Tên các lễ trong tháng, cuộn được khi nhiều.
    private func holidayList(_ days: [DayInfo]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(days.filter { $0.holidays.contains { !$0.isFrequent } }, id: \.day.jdn) { info in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(info.number).font(.system(size: 15, weight: .heavy, design: .serif)).frame(width: 24, alignment: .trailing)
                        if let first = info.holidays.first, first.isPersonal && !first.isFrequent { Image(systemName: "bookmark.fill").font(.system(size: 9)) }
                        Text(info.holidays.filter { !$0.isFrequent }.map(\.name).joined(separator: ", "))
                            .font(.system(size: 14, weight: .medium, design: .serif))
                    }
                    .foregroundStyle(info.ink)
                    .accessibilityElement(children: .combine)
                }
                // Ngày lặp dày gom về một dòng, không lặp lại tên.
                ForEach(frequent(in: days), id: \.name) { row in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "bookmark").font(.system(size: 11, weight: .bold)).frame(width: 24, alignment: .trailing)
                        Text("\(row.name): \(row.dates)").font(.system(size: 14, weight: .medium, design: .serif))
                    }
                    .foregroundStyle(Color(white: 0.3))
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .id(year * 12 + month)
    }

    private func frequent(in days: [DayInfo]) -> [(name: String, dates: String)] {
        var numbers: [String: [String]] = [:], names: [String] = []
        for info in days {
            for h in info.holidays where h.isFrequent {
                if numbers[h.name] == nil { names.append(h.name) }
                numbers[h.name, default: []].append(info.number)
            }
        }
        return names.map { name in
            let all = numbers[name] ?? []
            return (name, all.count == days.count ? "mỗi ngày" : "ngày " + all.joined(separator: ", "))
        }
    }

    /// Ba bánh xe ngày, tháng, năm để nhảy thẳng tới một ngày xa.
    private var jump: some View {
        let info = DayInfo(SolarDay(target))
        return VStack(spacing: 14) {
            DatePicker("Chọn ngày", selection: $target, in: SolarDay(1968, 1, 1).startDate...SolarDay(2100, 12, 31).startDate,
                       displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .environment(\.calendar, Calendar(identifier: .gregorian))
                .environment(\.colorScheme, .light)
            VStack(spacing: 3) {
                Text(info.weekday).font(.system(size: 17, weight: .bold, design: .serif))
                Text("Âm lịch: \(info.lunarDate.lowercased()), năm \(info.canChiYear)").font(.system(size: 15, weight: .medium, design: .serif))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(info.ink)
            Button {
                selected = info.day
                year = info.day.ymd.year
                month = info.day.ymd.month
                isJumping = false
                onPick()
            } label: {
                Text("Xem ngày này").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.paper)
                    .padding(.horizontal, 24).frame(height: 44)
                    .background(info.ink, in: .capsule)
            }
        }
    }

    private func toggleJump() {
        // Mở ra ở đúng tháng đang xem, giữ ngày đang chọn nếu cùng tháng.
        let d = selected.ymd
        let isSameMonth = d.year == year && d.month == month
        target = (isSameMonth ? selected : SolarDay(year, month, 1)).startDate
        withAnimation(.snappy) { isJumping.toggle() }
    }

    private func step(_ n: Int) {
        let m = year * 12 + month - 1 + n
        year = m / 12
        month = m % 12 + 1
    }

    private func cell(_ info: DayInfo) -> some View {
        let isSelected = info.day == selected, isToday = info.day == SolarDay(.now)
        return Button {
            selected = info.day
            onPick()
        } label: {
            VStack(spacing: 1) {
                Text(info.number).font(.system(size: 20, weight: .heavy, design: .serif))
                Text(info.lunar.day == 1 ? info.lunarShort : "\(info.lunar.day)")
                    .font(.system(size: 11, weight: info.lunar.day == 1 || info.lunar.day == 15 ? .heavy : .medium))
                HStack(spacing: 3) {
                    if let first = info.holidays.first, first.isPersonal && !first.isFrequent {
                        Image(systemName: "bookmark.fill").font(.system(size: 7))
                    } else if info.holidays.contains(where: { !$0.isFrequent }) {
                        Circle().frame(width: 4, height: 4)
                    } else if !info.holidays.isEmpty {
                        Image(systemName: "bookmark").font(.system(size: 7, weight: .bold))
                    }
                    ForEach(info.ritualSymbols, id: \.self) { Image(systemName: $0).font(.system(size: 7)) }
                }
                .frame(height: 7)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(isSelected ? Color.paper : info.ink)
            .background(isSelected ? info.ink : .clear)
            .overlay { if isToday { Rectangle().strokeBorder(info.ink, lineWidth: 1.5) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(info.spoken)
    }
}

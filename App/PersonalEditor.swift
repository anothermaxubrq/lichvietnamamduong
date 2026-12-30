import SwiftUI

/// Thêm hoặc sửa một ngày: tên, ngày, cách lặp, và vài lần tới để kiểm tra.
struct PersonalEditor: View {
    var isNew: Bool
    var onSave: (PersonalDay) -> Void
    var onDelete: () -> Void
    @State private var draft: PersonalDraft
    @FocusState private var isNaming: Bool
    @Environment(\.dismiss) private var dismiss

    init(day: PersonalDay, isNew: Bool, onSave: @escaping (PersonalDay) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: PersonalDraft(day, today: SolarDay(.now)))
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        let result = draft.result
        NavigationStack {
            Form {
                Section {
                    TextField("Tên ngày, ví dụ Sinh nhật mẹ", text: $draft.day.name).focused($isNaming)
                }
                Section {
                    Picker("Loại lịch", selection: $draft.day.isLunar) {
                        Text("Âm lịch").tag(true)
                        Text("Dương lịch").tag(false)
                    }
                    .pickerStyle(.segmented)
                    DateWheels(draft: $draft)
                } header: {
                    if draft.preset != .once && draft.preset != .yearly { Text("Bắt đầu từ") }
                }
                Section {
                    Picker("Lặp lại", selection: $draft.preset) {
                        ForEach(PersonalDraft.Preset.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    if draft.preset == .custom { CustomRepeat(rule: $draft.rule, day: draft.day, start: draft.start) }
                    if draft.preset != .once { RepeatEnd(until: $draft.rule.untilJDN, start: draft.start) }
                }
                Section {
                    Upcoming(day: result, today: draft.today)
                } footer: {
                    Text(note)
                }
                if !isNew {
                    Section {
                        Button("Xóa ngày này", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(isNew ? "Thêm ngày" : "Sửa ngày")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        onSave(result)
                        dismiss()
                    }
                    .disabled(result.name.isEmpty)
                }
            }
        }
        .tint(.ink)
        .environment(\.colorScheme, .light)
        .presentationBackground { PaperBackground(seed: 3).ignoresSafeArea() }
        // Chọn ngày thì cất bàn phím, để thấy các lần tới.
        .onChange(of: draft.day.isLunar) {
            isNaming = false
            draft.switchCalendar()
        }
        .onChange(of: [draft.day.day, draft.day.month]) {
            isNaming = false
            draft.moveAhead()
        }
        .onChange(of: draft.preset) { isNaming = false }
        .onAppear { isNaming = isNew }
    }

    private var note: String {
        let rule = draft.rule, isMonthly = draft.preset != .once && rule.unit == .month
        let isYearly = draft.preset != .once && rule.unit == .year
        guard isMonthly || isYearly else { return "" }
        if draft.day.isLunar {
            let leap = isMonthly && rule.every == 1 ? "Năm có tháng nhuận thì tháng nhuận cũng tính."
                : "Năm có tháng nhuận thì tính theo tháng chính, không tính tháng nhuận."
            let days = isMonthly ? rule.monthDays ?? [draft.day.day] : [draft.day.day]
            return (days.contains(30) ? "Tháng nào chỉ có 29 ngày thì tính vào ngày 29. " : "") + leap
        }
        if rule.ordinal != nil { return "" }
        let last = isMonthly ? (rule.monthDays ?? [draft.day.day]).max() ?? 1 : draft.day.day
        return last > 28 && (isMonthly || draft.day.month == 2 || rule.months != nil)
            ? "Tháng nào không có ngày \(last) thì tính vào ngày cuối tháng." : ""
    }
}

/// Bánh xe ngày và tháng; cần biết rõ lần đầu thì có thêm năm.
private struct DateWheels: View {
    @Binding var draft: PersonalDraft

    var body: some View {
        let hasYear = draft.preset != .yearly
        HStack(spacing: 0) {
            Picker("Ngày", selection: $draft.day.day) {
                ForEach(1...draft.lastDay, id: \.self) { Text(hasYear ? "\($0)" : "Ngày \($0)").tag($0) }
            }
            Picker("Tháng", selection: $draft.day.month) {
                ForEach(1...12, id: \.self) { Text(month($0, isShort: hasYear)).tag($0) }
            }
            if hasYear {
                Picker("Năm", selection: $draft.year) {
                    ForEach(min(draft.year, draft.thisYear)...2100, id: \.self) { Text(String($0)).tag($0) }
                }
            }
        }
        .pickerStyle(.wheel)
        .frame(height: 140)
    }

    private func month(_ m: Int, isShort: Bool) -> String {
        let name = draft.day.isLunar && m == 1 ? "Giêng" : draft.day.isLunar && m == 12 ? "Chạp" : nil
        return name.map { isShort ? $0 : "Tháng \($0)" } ?? "Tháng \(m)"
    }
}

/// Phần Tùy chỉnh: mỗi mấy ngày, tuần, tháng, năm, và rơi vào những ngày nào.
private struct CustomRepeat: View {
    @Binding var rule: Repeat
    var day: PersonalDay
    var start: SolarDay

    var body: some View {
        Picker("Đơn vị", selection: $rule.unit) {
            ForEach(Repeat.Unit.allCases, id: \.self) { Text($0.name.capitalized).tag($0) }
        }
        .pickerStyle(.segmented)
        Stepper(rule.every == 1 ? "Mỗi \(rule.unit.name)" : "Mỗi \(rule.every) \(rule.unit.name)", value: $rule.every, in: 1...99)
        switch rule.unit {
        case .day: EmptyView()
        case .week:
            Chips(values: [1, 2, 3, 4, 5, 6, 0], columns: 7, chosen: chosen(\.weekdays, start.weekday),
                  title: { DayInfo.weekdaysShort[$0] }, spoken: { DayInfo.weekdays[$0] })
        case .month:
            byPicker
            if isByWeekday { ordinalPickers } else {
                Chips(values: Array(1...(day.isLunar ? 30 : 31)), columns: 7, chosen: chosen(\.monthDays, day.day),
                      title: { "\($0)" }, spoken: { "Ngày \($0)" })
            }
        case .year:
            Chips(values: Array(1...12), columns: 6, chosen: chosen(\.months, day.month),
                  title: { "Th \($0)" }, spoken: { "Tháng \($0)" })
            byPicker
            if isByWeekday { ordinalPickers }
        }
    }

    private var isByWeekday: Bool { rule.ordinal != nil && !day.isLunar }

    /// Theo thứ chỉ có ở dương lịch.
    @ViewBuilder private var byPicker: some View {
        if !day.isLunar {
            Picker("Tính theo", selection: Binding { isByWeekday } set: { on in
                rule.ordinal = on ? 1 : nil
                rule.ordinalDay = on ? start.weekday : nil
            }) {
                Text(rule.unit == .year ? "Ngày \(day.day)" : "Theo ngày").tag(false)
                Text("Theo thứ").tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    @ViewBuilder private var ordinalPickers: some View {
        Picker("Thứ", selection: Binding { rule.ordinalDay ?? 0 } set: { rule.ordinalDay = $0 }) {
            ForEach(Repeat.ordinalDays, id: \.self) { Text(Repeat.ordinalDayName($0)).tag($0) }
        }
        Picker("Lần thứ mấy trong tháng", selection: Binding { rule.ordinal ?? 1 } set: { rule.ordinal = $0 }) {
            ForEach(Repeat.ordinals, id: \.self) { n in
                Text(n < 0 ? "Cuối cùng" : n == 1 ? "Đầu tiên" : "Lần thứ \(n)").tag(n)
            }
        }
    }

    /// Chưa chọn gì thì theo ngày bắt đầu.
    private func chosen(_ path: WritableKeyPath<Repeat, [Int]?>, _ fallback: Int) -> Binding<[Int]> {
        Binding { rule[keyPath: path] ?? [fallback] } set: { rule[keyPath: path] = $0 }
    }
}

/// Các ô bấm chọn nhiều, luôn còn ít nhất một ô.
private struct Chips: View {
    var values: [Int]
    var columns: Int
    @Binding var chosen: [Int]
    var title: (Int) -> String
    var spoken: (Int) -> String

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 4) {
            ForEach(values, id: \.self) { value in
                let isOn = chosen.contains(value)
                Button {
                    if !isOn { chosen.append(value) } else if chosen.count > 1 { chosen.removeAll { $0 == value } }
                } label: {
                    Text(title(value)).font(.system(size: 15, weight: isOn ? .bold : .regular, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(isOn ? Color.paper : .primary)
                        .background(isOn ? Color.ink : Color.paper, in: .rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(spoken(value))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

private struct RepeatEnd: View {
    @Binding var until: Int?
    var start: SolarDay

    var body: some View {
        Toggle("Có ngày kết thúc", isOn: Binding { until != nil } set: { until = $0 ? start.jdn + 365 : nil })
        if let until {
            DatePicker("Lặp tới hết ngày", selection: Binding { SolarDay(jdn: max(until, start.jdn)).startDate } set: { self.until = SolarDay($0).jdn },
                       in: start.startDate...SolarDay(2100, 12, 31).startDate, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .environment(\.calendar, Calendar(identifier: .gregorian))
        }
    }
}

/// Câu tóm tắt và vài lần tới.
private struct Upcoming: View {
    var day: PersonalDay
    var today: SolarDay

    var body: some View {
        let next = day.occurrences(from: today, limit: 4)
        Text(day.summary)
        LabeledContent("Lần tới", value: next.first.map { "\(DayInfo.weekdays[$0.weekday]), \(PersonalSettings.short($0))" } ?? "Đã qua")
        if next.count > 1 {
            LabeledContent("Sau đó") {
                Text(next.dropFirst().map(PersonalSettings.short).joined(separator: "\n")).multilineTextAlignment(.trailing)
            }
        }
    }
}

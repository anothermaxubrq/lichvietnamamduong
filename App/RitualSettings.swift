import SwiftUI

/// Chọn các ngày chay, ngày cúng để đánh dấu trên lịch và để nhắc.
struct RitualSettings: View {
    @Binding var raw: String

    private var rituals: Rituals { Rituals(raw) }

    var body: some View {
        Form {
            Section {
                ForEach(FastingPlan.allCases) { planRow($0) }
                if rituals.plan == .custom { DayGrid(days: binding(\.customDays)) }
            } header: {
                Text("Ăn chay theo ngày âm")
            } footer: {
                Text(planNote)
            }
            Section {
                Toggle("Cúng mùng một và rằm", isOn: binding(\.offers))
            }
            Section {
                Picker("Giữ chay, kiêng thịt", selection: binding(\.catholic)) {
                    Text("Không chọn").tag(CatholicPlan.off)
                    Text("Hai ngày buộc").tag(CatholicPlan.obligatory)
                    Text("Thêm các thứ Sáu").tag(CatholicPlan.fridays)
                }
            } header: {
                Text("Công giáo")
            } footer: {
                Text("Hai ngày buộc là Thứ Tư Lễ Tro và Thứ Sáu Tuần Thánh. Năm nào Lễ Tro trùng Tết, giáo phận có thể dời ngày. Ở Việt Nam, việc kiêng thịt các thứ Sáu khác có thể thay bằng một việc đạo đức hoặc bác ái. Thứ Sáu trùng lễ trọng thì không đánh dấu.")
            }
            Section {
                Toggle("Tháng chay Ramadan", isOn: binding(\.ramadan))
            } header: {
                Text("Hồi giáo")
            } footer: {
                Text("Ngày dự kiến theo lịch Umm al-Qura, có thể lệch một ngày theo việc xem trăng.")
            }
            if !rituals.isEmpty {
                Section("Sắp tới") { UpcomingRituals(rituals: rituals) }
            }
        }
        .scrollContentBackground(.hidden)
        .background { PaperBackground(seed: 3).ignoresSafeArea() }
        .navigationTitle("Nghi lễ")
    }

    private var planNote: String {
        switch rituals.plan {
        case .off: "Ngày chay có dấu lá nhỏ trên tờ lịch, widget và lịch tháng."
        case .two, .fourAlt: "Các ngày này không đổi khi tháng thiếu."
        case .hoaHao: "Tháng thiếu không có ngày 30 thì ăn chay mùng 1 tháng sau."
        case .custom: "Chạm để chọn ngày. Nếu bạn chọn ngày 30, tháng thiếu sẽ lùi về ngày gần nhất chưa chọn."
        default: "Tháng thiếu không có ngày 30 thì lùi về ngày gần nhất còn trống: \(shortMonth). Nơi bạn theo tính khác thì chọn Tự chọn ngày."
        }
    }

    private var shortMonth: String {
        let days = rituals.fastingDays(monthLength: 29).sorted()
        return "ăn chay " + days.suffix(3).map(String.init).joined(separator: ", ")
    }

    private func planRow(_ plan: FastingPlan) -> some View {
        let isOn = rituals.plan == plan
        return Button {
            var next = rituals
            // Bắt đầu từ kiểu đang giữ, để chỉ phải sửa ngày khác biệt.
            if plan == .custom && next.customDays.isEmpty { next.customDays = Set(next.plan.days) }
            next.plan = plan
            raw = next.raw
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.name)
                    if !plan.days.isEmpty {
                        Text(plan.days.map(String.init).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isOn { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.ink) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func binding<T>(_ path: WritableKeyPath<Rituals, T>) -> Binding<T> {
        Binding { rituals[keyPath: path] } set: { value in
            var next = rituals
            next[keyPath: path] = value
            raw = next.raw
        }
    }
}

/// Ba mươi ngày âm để tự đánh dấu.
private struct DayGrid: View {
    @Binding var days: Set<Int>

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 4) {
            ForEach(1...30, id: \.self) { day in
                let isOn = days.contains(day)
                Button { if isOn { days.remove(day) } else { days.insert(day) } } label: {
                    Text("\(day)")
                        .font(.system(size: 17, weight: isOn ? .bold : .regular, design: .serif))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(isOn ? Color.paper : .primary)
                        .background(isOn ? Color.ink : Color.paper, in: .rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ngày \(day) âm lịch")
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}

private struct UpcomingRituals: View {
    var rituals: Rituals

    var body: some View {
        let today = SolarDay(.now)
        let next = (0..<400).lazy.map { DayInfo(today + $0, sets: [], rituals: rituals, personal: []) }.filter { !$0.rituals.isEmpty }.prefix(5)
        ForEach(Array(next), id: \.day.jdn) { info in
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(info.ritualText ?? "")
                    Text(info.lunarDate).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Text("\(info.weekdayShort), \(info.day.ymd.day)/\(info.day.ymd.month)").monospacedDigit().foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

import SwiftUI

/// Chọn thêm tối đa ba bộ lễ ngoài lễ phổ thông.
struct HolidaySettings: View {
    @Binding var raw: String

    var body: some View {
        let active = HolidaySet.parse(raw)
        Form {
            Section {
                HolidayDates(title: "Phổ thông", entries: HolidaySet.common)
            } footer: {
                Text("Lễ phổ thông luôn có trên lịch.")
            }
            Section {
                ForEach(HolidaySet.faiths) { row($0, active) }
            } header: {
                Text("Tôn giáo")
            } footer: {
                Text(status(active))
            }
            Section {
                ForEach(HolidaySet.peoples) { row($0, active) }
            } header: {
                Text("Dân tộc")
            } footer: {
                Text(status(active))
            }
        }
        .scrollContentBackground(.hidden)
        .background { PaperBackground(seed: 3).ignoresSafeArea() }
        .navigationTitle("Ngày lễ")
    }

    private func status(_ active: [HolidaySet]) -> String {
        active.count < HolidaySet.limit
            ? "Bật thêm tối đa \(HolidaySet.limit) bộ, tính chung tôn giáo và dân tộc. Đang bật \(active.count)."
            : "Đã đủ \(HolidaySet.limit) bộ để tờ lịch còn thoáng. Tắt một bộ nếu bạn muốn đổi sang bộ khác."
    }

    private func row(_ set: HolidaySet, _ active: [HolidaySet]) -> some View {
        let isOn = active.contains(set)
        return VStack(spacing: 4) {
            Toggle(set.name, isOn: Binding { isOn } set: { on in
                if on != HolidaySet.parse(raw).contains(set) { raw = HolidaySet.toggling(set, in: raw) }
            })
                .disabled(!isOn && active.count >= HolidaySet.limit)
            HolidayDates(title: "Xem các ngày", entries: set.entries).font(.subheadline)
        }
    }
}

/// Danh sách lễ của một bộ với ngày sắp tới của từng lễ.
private struct HolidayDates: View {
    var title: String
    var entries: [HolidaySet.Entry]
    @State private var isOpen = false
    @State private var dates: [(day: SolarDay, holiday: Holiday)] = []

    var body: some View {
        DisclosureGroup(title, isExpanded: $isOpen) {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(dates, id: \.holiday.name) { item in
                    let d = item.day.ymd
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.holiday.name)
                            if let hedge = item.holiday.hedge {
                                Text("Dự kiến. \(hedge).").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 12)
                        Text("\(d.day)/\(d.month)/\(String(d.year))").monospacedDigit().foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.subheadline)
            .padding(.vertical, 4)
        }
        .onChange(of: isOpen) { if isOpen && dates.isEmpty { dates = upcoming() } }
    }

    /// Dò từ hôm nay tới khi gặp đủ các lễ. Hơn 13 tháng để không sót lễ âm trong năm nhuận.
    private func upcoming() -> [(day: SolarDay, holiday: Holiday)] {
        var left = entries, found: [(day: SolarDay, holiday: Holiday)] = []
        let today = SolarDay(.now)
        for n in 0..<400 where !left.isEmpty {
            let day = today + n, lunar = AmLich.lunar(day)
            left.removeAll { entry in
                guard entry.rule.matches(day, lunar) else { return false }
                found.append((day, entry.holiday))
                return true
            }
        }
        return found
    }
}

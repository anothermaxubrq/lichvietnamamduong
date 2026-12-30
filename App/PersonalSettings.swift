import SwiftUI

/// Danh sách các ngày người dùng tự thêm.
struct PersonalSettings: View {
    @Binding var days: [PersonalDay]
    @State private var editing: PersonalDay?

    var body: some View {
        let today = SolarDay(.now)
        let rows = days.map { (day: $0, next: $0.next(from: today)) }
            .sorted { ($0.next?.jdn ?? .max) < ($1.next?.jdn ?? .max) }
        Form {
            Section {
                ForEach(rows, id: \.day.id) { row in
                    Button { editing = row.day } label: { label(row.day, next: row.next, today: today) }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Xóa", role: .destructive) { days.removeAll { $0.id == row.day.id } }
                        }
                }
                Button("Thêm ngày", systemImage: "plus") {
                    let lunar = AmLich.lunar(today)
                    editing = PersonalDay(name: "", isLunar: true, month: lunar.month, day: lunar.day)
                }
            } footer: {
                Text("Các ngày này có đếm ngược và đứng trước ngày lễ trên tờ lịch, widget và thông báo. Riêng ngày lặp dày hơn bốn tuần một lần thì đứng sau ngày lễ và không đếm ngược. Dữ liệu chỉ nằm trên iPhone của bạn.")
            }
        }
        .scrollContentBackground(.hidden)
        .background { PaperBackground(seed: 3).ignoresSafeArea() }
        .navigationTitle("Ngày của bạn")
        .sheet(item: $editing) { day in
            PersonalEditor(day: day, isNew: !days.contains { $0.id == day.id }) { saved in
                if let i = days.firstIndex(where: { $0.id == saved.id }) { days[i] = saved } else { days.append(saved) }
            } onDelete: {
                days.removeAll { $0.id == day.id }
            }
        }
    }

    private func label(_ day: PersonalDay, next: SolarDay?, today: SolarDay) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(day.name)
                Text(day.summary)
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            Text(next.map { $0 == today ? "Hôm nay" : Self.short($0) } ?? "Đã qua").monospacedDigit().foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    static func short(_ day: SolarDay) -> String {
        let d = day.ymd
        return "\(d.day)/\(d.month)/\(d.year)"
    }
}

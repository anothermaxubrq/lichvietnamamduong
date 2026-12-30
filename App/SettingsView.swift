import SwiftUI
import WidgetKit

struct SettingsView: View {
    let store: BlocStore
    @Binding var design: Design
    @Binding var holidaySets: String
    @Binding var rituals: String
    @Binding var personal: [PersonalDay]
    @AppStorage(ReminderPrefs.key, store: BlocStore().defaults) private var reminders = ""
    @State private var byHand: Bool
    @Environment(\.dismiss) private var dismiss

    init(store: BlocStore, design: Binding<Design>, holidaySets: Binding<String>, rituals: Binding<String>, personal: Binding<[PersonalDay]>) {
        self.store = store
        _design = design
        _holidaySets = holidaySets
        _rituals = rituals
        _personal = personal
        _byHand = State(initialValue: store.tearsByHand)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DesignPicker(design: $design)
                } header: {
                    Text("Thiết kế")
                } footer: {
                    Text("Widget đổi theo thiết kế bạn chọn.")
                }
                Section {
                    Toggle("Tự tay xé mỗi sáng", isOn: $byHand)
                } footer: {
                    Text(byHand
                         ? "Tờ hôm qua nằm lại, góc giấy vểnh sẵn chờ bạn xé. Tới 8 giờ sáng mà chưa xé, lịch tự sang hôm nay. Tờ hôm nay chỉ giở lên xem được, không xé được."
                         : "Qua nửa đêm, lịch tự sang tờ mới. Tờ hôm nay chỉ giở lên xem được, không xé được.")
                }
                Section {
                    NavigationLink {
                        PersonalSettings(days: $personal)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Ngày của bạn")
                            Text(personal.isEmpty ? "Thêm ngày giỗ, sinh nhật, kỷ niệm" : personal.map(\.name).joined(separator: ", "))
                                .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    NavigationLink {
                        HolidaySettings(raw: $holidaySets)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Ngày lễ")
                            Text((["Phổ thông"] + HolidaySet.parse(holidaySets).map(\.name)).joined(separator: ", "))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    NavigationLink {
                        RitualSettings(raw: $rituals)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Nghi lễ")
                            Text(ritualSummary).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    NavigationLink {
                        ReminderSettings(tearsByHand: byHand)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Thông báo")
                            Text(reminderSummary).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Dùng widget") {
                    WidgetDemo(design: design, byHand: byHand).id(byHand)
                    Text("Để thêm widget, nhấn giữ màn hình chính, chọn Sửa, Thêm tiện ích rồi tìm Lịch Việt.")
                }
                Section("Đọc tờ lịch") {
                    ReadingGuide(design: design)
                }
                Section("Thông tin") {
                    Text("Tiếng xé giấy tắt khi iPhone ở chế độ im lặng.")
                    Text("Âm lịch tính theo giờ Việt Nam (UTC+7). App chạy hoàn toàn trên máy, không thu thập dữ liệu.")
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Xong") { dismiss() } }
        }
        .tint(.ink)
        .environment(\.colorScheme, .light)
        .presentationDetents([.medium, .large])
        .presentationBackground { PaperBackground(seed: 3).ignoresSafeArea() }
        .onChange(of: byHand) { _, on in
            store.tearsByHand = on
            Reminders.refresh()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private var ritualSummary: String {
        let r = Rituals(rituals)
        var names: [String] = []
        if r.plan != .off && !(r.plan == .custom && r.customDays.isEmpty) {
            names.append(r.plan == .custom ? "Ăn chay \(r.customDays.count) ngày tự chọn" : "Ăn chay \(r.plan.days.count) ngày")
        }
        if r.offers { names.append("Cúng mùng một và rằm") }
        if r.catholic != .off { names.append("Giữ chay Công giáo") }
        if r.ramadan { names.append("Ramadan") }
        return names.isEmpty ? "Chưa chọn" : names.joined(separator: ", ")
    }

    private var reminderSummary: String {
        let p = ReminderPrefs(reminders)
        let names = [p.personal.isOn ? "Ngày của bạn" : nil, p.holidays.isOn ? "Ngày lễ" : nil, p.rituals.isOn ? "Nghi lễ" : nil,
                     p.tear.isOn && byHand ? "Xé lịch buổi sáng" : nil].compactMap { $0 }
        return names.isEmpty ? "Đang tắt" : names.joined(separator: ", ")
    }
}

private struct DesignPicker: View {
    @Binding var design: Design
    private let info = DayInfo(SolarDay(.now))

    var body: some View {
        HStack(spacing: 14) {
            ForEach(Design.allCases) { item in
                Button { design = item } label: {
                    VStack(spacing: 8) {
                        // Vẽ cỡ thật rồi thu nhỏ, để chữ xếp đúng như trên tờ lịch.
                        GeometryReader { g in
                            SheetFace(info: info, design: item)
                                .background { PaperBackground(seed: 1) }
                                .frame(width: 300, height: 426)
                                .scaleEffect(g.size.width / 300, anchor: .topLeading)
                        }
                        .aspectRatio(300 / 426, contentMode: .fit)
                            .compositingGroup()
                            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                            .padding(5)
                            .overlay {
                                if item == design { RoundedRectangle(cornerRadius: 4).strokeBorder(info.ink, lineWidth: 2.5) }
                            }
                        Text(item.name).font(.system(size: 15, weight: item == design ? .bold : .regular, design: .serif))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Thiết kế \(item.name)")
                .accessibilityAddTraits(item == design ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.vertical, 6)
    }
}

/// Tờ hôm nay với từng phần đánh số, kèm lời giải thích.
private struct ReadingGuide: View {
    var design: Design

    var body: some View {
        let info = DayInfo(SolarDay(.now))
        VStack(spacing: 18) {
            SheetFace(info: info, design: design)
                .background { PaperBackground(seed: 1) }
                .frame(width: 250, height: 355)
                .compositingGroup()
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                .overlayPreferenceValue(PartAnchors.self) { anchors in
                    GeometryReader { g in
                        ForEach(design.parts) { part in
                            if let anchor = anchors[part] { badge(part).position(spot(part, g[anchor])) }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(design.parts) { part in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        badge(part)
                        Text(part.meaning)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 8)
    }

    private func badge(_ part: SheetPart) -> some View {
        Text("\((design.parts.firstIndex(of: part) ?? 0) + 1)")
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: 18, height: 18)
            .background(Color(white: 0.15), in: .circle)
            .overlay { Circle().strokeBorder(.white, lineWidth: 1) }
    }

    /// Số đặt ở mép trái của phần đó, riêng trăng đặt trên đỉnh cho khỏi đè lên chữ.
    private func spot(_ part: SheetPart, _ r: CGRect) -> CGPoint {
        part == .moon ? CGPoint(x: r.midX, y: r.minY) : CGPoint(x: max(10, r.minX - 9), y: r.midY)
    }
}

/// Hoạt cảnh lặp lại, vẽ bằng chính xấp giấy của widget: xé tờ hôm qua rồi giở xem ngày mai.
private struct WidgetDemo: View {
    var design: Design
    var byHand: Bool

    @State private var isWaiting: Bool
    @State private var isLifted = false
    @State private var isPressing = false

    init(design: Design, byHand: Bool) {
        self.design = design
        self.byHand = byHand
        _isWaiting = State(initialValue: byHand)
    }

    var body: some View {
        VStack(spacing: 14) {
            SheetPile(top: DayInfo(SolarDay(.now) - (isWaiting ? 1 : 0)), design: design, size: .small,
                      isWaiting: isWaiting, isLifted: isLifted)
                .frame(width: 158, height: 158)
                .background(Color.paperEdge)
                .clipShape(.rect(cornerRadius: 24))
                .overlay { finger }
                .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
            Text(caption)
                .font(.system(size: 15, weight: .semibold))
                .multilineTextAlignment(.center)
                .frame(minHeight: 40, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((byHand ? "Tờ hôm qua: chạm cho góc giấy vểnh cao, chạm lần nữa để xé. " : "")
                            + "Tờ hôm nay: chạm để giở xem ngày mai, chạm lần nữa thì giấy nằm xuống.")
        .task { await play() }
    }

    private var caption: String {
        switch (isWaiting, isLifted) {
        case (true, false): "Tờ hôm qua: chạm cho góc giấy vểnh cao"
        case (true, true): "Chạm lần nữa để xé"
        case (false, false): "Tờ hôm nay: chạm để giở xem ngày mai"
        case (false, true): "Chạm lần nữa, hoặc đợi, giấy nằm xuống"
        }
    }

    private var finger: some View {
        Circle()
            .fill(.black.opacity(isPressing ? 0.32 : 0.16))
            .overlay { Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2) }
            .frame(width: 34, height: 34)
            .scaleEffect(isPressing ? 0.8 : 1)
            .offset(x: -30, y: 34)
    }

    private func play() async {
        while !Task.isCancelled {
            if byHand {
                await tap(after: 1.8)
                isLifted = true
                await tap(after: 1.6)
                isLifted = false
                isWaiting = false
            }
            await tap(after: 2)
            isLifted = true
            await tap(after: 2.6)
            isLifted = false
            if byHand {
                try? await Task.sleep(for: .seconds(1.6))
                // Dán lại tờ hôm qua để diễn từ đầu, không cho thấy nó bay ngược lên.
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) { isWaiting = true }
            }
        }
    }

    private func tap(after seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
        withAnimation(.easeOut(duration: 0.15)) { isPressing = true }
        try? await Task.sleep(for: .seconds(0.22))
        withAnimation(.easeOut(duration: 0.15)) { isPressing = false }
    }
}

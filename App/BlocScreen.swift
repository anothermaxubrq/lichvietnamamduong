import SwiftUI
import WidgetKit

struct BlocScreen: View {
    @State private var top: SolarDay
    @State private var showsMonth = false
    @State private var showsSettings = false
    @State private var isPlaying = false
    @Environment(\.scenePhase) private var scenePhase
    /// Tờ hôm qua đang chờ tự tay xé, trước 8 giờ sáng.
    @State private var waiting: SolarDay?
    @AppStorage(Design.key, store: BlocStore().defaults) private var chosen = Design.moc
    /// Bộ bán thêm mà chưa mua, hay đã hoàn tiền, thì dùng bộ đi kèm app, giống như widget.
    private var design: Design { SkinStore.shared.isUsable(chosen) ? chosen : .moc }
    @AppStorage(HolidaySet.key, store: BlocStore().defaults) private var holidaySets = ""
    @AppStorage(Rituals.key, store: BlocStore().defaults) private var rituals = ""
    @AppStorage(ReminderPrefs.key, store: BlocStore().defaults) private var reminders = ""
    /// Các ngày người dùng tự thêm.
    @State private var personal = PersonalDay.active
    private let store = BlocStore()

    init() {
        let store = BlocStore(), now = Date.now
        store.startIfNeeded(now: now)
        _top = State(initialValue: store.topSheet(at: now))
        _waiting = State(initialValue: store.isWaiting(at: now) ? store.topSheet(at: now) : nil)
    }

    var body: some View {
        GeometryReader { g in
            // iPhone Duo mở ra đủ rộng để đặt lốc lịch cạnh tờ tháng.
            let isWide = g.size.width > max(600, g.size.height) && g.size.height > 440
            let half = (g.size.width + g.safeAreaInsets.leading + g.safeAreaInsets.trailing) / 2
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    BlocView(top: $top, design: design, isWaiting: top == waiting)
                        .id(ContentKey(sets: holidaySets, rituals: rituals, personal: personal))
                    bar(showsMonthButton: !isWide)
                }
                // Chia đúng ở bản lề, để không tờ nào nằm vắt qua nếp gập.
                .frame(width: isWide ? half - g.safeAreaInsets.leading : nil)
                if isWide {
                    MonthView(selected: $top)
                        .id(ContentKey(sets: holidaySets, rituals: rituals, personal: personal))
                        .padding(18)
                        .frame(maxWidth: 440, maxHeight: 540)
                        .background { PaperBackground(seed: 7) }
                        .compositingGroup()
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .background { WallBackground().ignoresSafeArea() }
        .onChange(of: top) { _, day in
            store.reached(day)
            WidgetCenter.shared.reloadAllTimelines()
            updateWaiting()
        }
        .onChange(of: design) { WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: holidaySets + rituals) {
            WidgetCenter.shared.reloadAllTimelines()
            Reminders.refresh()
        }
        .onChange(of: personal) { _, days in
            PersonalDay.save(days, to: store.defaults)
            WidgetCenter.shared.reloadAllTimelines()
            Reminders.refresh()
        }
        .onChange(of: reminders) { Reminders.refresh() }
        .task(id: waiting) {
            // App đang mở lúc 8 giờ thì tờ hôm qua cũng tự nhường chỗ.
            guard let end = store.waitEnd(at: .now) else { return }
            try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow + 0.5))
            guard !Task.isCancelled else { return }
            if top == waiting { top = store.topSheet(at: .now) }
            updateWaiting()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                refresh()
                Reminders.refresh()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            refresh()
        }
        .fullScreenCover(isPresented: $isPlaying, onDismiss: refresh) { PlayScreen(range: store.scraps(), design: design) }
        .sheet(isPresented: $showsMonth) { MonthSheet(selected: $top) }
        .sheet(isPresented: $showsSettings, onDismiss: refresh) { SettingsView(store: store, design: Binding { design } set: { chosen = $0 }, holidaySets: $holidaySets, rituals: $rituals, personal: $personal) }
    }

    private func refresh() {
        top = store.topSheet(at: .now)
        updateWaiting()
    }

    private func updateWaiting() {
        waiting = store.isWaiting(at: .now) ? store.topSheet(at: .now) : nil
    }

    private func bar(showsMonthButton: Bool) -> some View {
        HStack {
            barButton("arrow.uturn.backward", "Dán lại tờ trước") { top = top - 1 }
            Spacer()
            if top != SolarDay(.now) {
                Button("Về hôm nay") { top = SolarDay(.now) }
                    .font(.system(size: 16, weight: .bold))
                    .padding(.horizontal, 18).frame(height: 44)
                    .background(Color.ink, in: .capsule)
                    .buttonStyle(.plain)
            }
            Spacer()
            barButton("paperplane", "Chơi với lịch") { isPlaying = true }
            if showsMonthButton {
                barButton("calendar", "Xem cả tháng") { showsMonth = true }
            }
            barButton("gearshape", "Cài đặt") { showsSettings = true }
        }
        .foregroundStyle(Color.paper)
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private func barButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 19, weight: .semibold)).frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }
}

/// Những gì đổi thì phải vẽ lại tờ lịch, dù ngày vẫn thế.
private struct ContentKey: Hashable {
    var sets: String
    var rituals: String
    var personal: [PersonalDay]
}

/// Mặt bàn đá xanh.
struct WallBackground: View {
    var body: some View {
        ZStack {
            Color(red: 0.24, green: 0.37, blue: 0.28)
            RadialGradient(colors: [Color(red: 0.45, green: 0.58, blue: 0.44).opacity(0.7), .clear],
                           center: UnitPoint(x: 0.3, y: 0.2), startRadius: 0, endRadius: 520)
            RadialGradient(colors: [.black.opacity(0.28), .clear],
                           center: UnitPoint(x: 0.9, y: 1), startRadius: 0, endRadius: 480)
            Image("Grain").resizable(resizingMode: .tile).opacity(0.6).blendMode(.multiply)
        }
    }
}

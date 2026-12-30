import SwiftUI
import UserNotifications

/// Bật tắt từng loại thông báo, chọn giờ và báo trước mấy ngày.
struct ReminderSettings: View {
    var tearsByHand: Bool
    @AppStorage(ReminderPrefs.key, store: BlocStore().defaults) private var raw = ""
    @AppStorage(Rituals.key, store: BlocStore().defaults) private var ritualsRaw = ""
    @State private var isDenied = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    private var prefs: ReminderPrefs { ReminderPrefs(raw) }

    var body: some View {
        Form {
            if isDenied {
                Section {
                    Text("iPhone đang chặn thông báo của Lịch Việt.")
                    Button("Mở cài đặt thông báo") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
            }
            Section {
                Toggle("Ngày của bạn", isOn: enabling(\.personal))
                if prefs.personal.isOn {
                    Picker("Nhắc", selection: binding(\.personal.lead)) {
                        Text("Đúng ngày").tag(0)
                        Text("Trước 1 ngày").tag(1)
                        Text("Trước 3 ngày").tag(3)
                        Text("Trước 1 tuần").tag(7)
                    }
                    time(\.personal.minute)
                    if prefs.personal.lead > 0 { Toggle("Nhắc lại lúc 7 giờ sáng hôm đó", isOn: binding(\.repeatsOnDay)) }
                }
            } footer: {
                Text("Sinh nhật, ngày cưới và những ngày bạn tự thêm. Ngày lặp dày như mỗi tuần chỉ nhắc một lần, dày hơn nữa thì nhắc lúc 7 giờ sáng hôm đó.")
            }
            Section {
                Toggle("Ngày lễ", isOn: enabling(\.holidays))
                if prefs.holidays.isOn {
                    Picker("Nhắc", selection: binding(\.holidays.lead)) {
                        Text("Đúng ngày").tag(0)
                        Text("Trước 1 ngày").tag(1)
                        Text("Trước 3 ngày").tag(3)
                        Text("Trước 1 tuần").tag(7)
                    }
                    time(\.holidays.minute)
                    Toggle("Chỉ những ngày lớn", isOn: binding(\.majorOnly))
                }
            } footer: {
                Text("Nhắc theo các bộ lễ bạn đang bật. Ngày lớn là những ngày có đếm ngược trên tờ lịch.")
            }
            Section {
                Toggle("Nghi lễ", isOn: enabling(\.rituals))
                if prefs.rituals.isOn {
                    Picker("Nhắc", selection: binding(\.rituals.lead)) {
                        Text("Đúng ngày").tag(0)
                        Text("Hôm trước").tag(1)
                    }
                    time(\.rituals.minute)
                }
            } footer: {
                Text(Rituals(ritualsRaw).isEmpty
                     ? "Bạn chưa chọn nghi lễ nào. Chọn trong Cài đặt, mục Nghi lễ."
                     : "Nhắc ngày chay, ngày cúng bạn đã chọn. Tháng Ramadan chỉ nhắc ngày bắt đầu.")
            }
            Section {
                Toggle("Xé lịch buổi sáng", isOn: enabling(\.tear)).disabled(!tearsByHand)
                if prefs.tear.isOn && tearsByHand { time(\.tear.minute, in: 4 * 60...7 * 60 + 55) }
            } footer: {
                Text(tearsByHand
                     ? "Nhắc mỗi sáng trước 8 giờ, kể cả hôm bạn đã xé rồi."
                     : "Bật Tự tay xé mỗi sáng thì mới dùng được lời nhắc này.")
            }
        }
        .scrollContentBackground(.hidden)
        .background { PaperBackground(seed: 3).ignoresSafeArea() }
        .navigationTitle("Thông báo")
        .task(id: scenePhase) { await checkPermission() }
    }

    private func time(_ path: WritableKeyPath<ReminderPrefs, Int>, in range: ClosedRange<Int> = 0...1439) -> some View {
        let start = Calendar.current.startOfDay(for: .now)
        func date(_ minute: Int) -> Date {
            Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: start) ?? start
        }
        let minute = Binding { date(prefs[keyPath: path]) } set: { value in
            let c = Calendar.current.dateComponents([.hour, .minute], from: value)
            set(path, (c.hour ?? 0) * 60 + (c.minute ?? 0))
        }
        return DatePicker("Giờ nhắc", selection: minute, in: date(range.lowerBound)...date(range.upperBound), displayedComponents: .hourAndMinute)
            .environment(\.locale, Locale(identifier: "vi_VN"))
    }

    private func set<T>(_ path: WritableKeyPath<ReminderPrefs, T>, _ value: T) {
        var next = prefs
        next[keyPath: path] = value
        raw = next.raw
    }

    private func binding<T>(_ path: WritableKeyPath<ReminderPrefs, T>) -> Binding<T> {
        Binding { prefs[keyPath: path] } set: { set(path, $0) }
    }

    /// Lần đầu bật thì mới xin quyền. Bị từ chối thì công tắc trở về tắt.
    private func enabling(_ path: WritableKeyPath<ReminderPrefs, ReminderPrefs.Rule>) -> Binding<Bool> {
        let isOn = path.appending(path: \.isOn)
        return Binding { prefs[keyPath: isOn] } set: { on in
            set(isOn, on)
            guard on else { return }
            Task {
                let isAllowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
                if !isAllowed { set(isOn, false) }
                await checkPermission()
                // Lúc công tắc vừa bật thì chưa có quyền, nên xếp lại sau khi được phép.
                Reminders.refresh()
            }
        }
    }

    private func checkPermission() async {
        isDenied = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }
}

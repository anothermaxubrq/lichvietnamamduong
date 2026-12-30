import Foundation

/// Trạng thái dùng chung giữa app và widget: tờ nào đang nằm trên cùng, có đang được nhấc lên không.
/// Chỉ xé được tờ đã qua. Tờ hôm nay thì giở lên xem ngày mai rồi nằm xuống lại.
struct BlocStore {
    static let group = "group.com.maxubrq.lichvietamduong"
    /// Tờ giấy trên widget được nhấc lên chừng này giây, không chạm tiếp thì tự nằm xuống.
    static let liftDuration: TimeInterval = 15
    /// Tự tay xé: tờ hôm qua nằm lại tới giờ này buổi sáng.
    static let deadlineHour = 8

    var defaults: UserDefaults = UserDefaults(suiteName: group) ?? .standard

    static func deadline(on day: SolarDay) -> Date {
        Calendar.current.date(bySettingHour: deadlineHour, minute: 0, second: 0, of: day.startDate) ?? day.startDate
    }

    var design: Design {
        get {
            let design = defaults.string(forKey: Design.key).flatMap(Design.init) ?? .moc
            return design.isUsable(owned: ownedSkins) ? design : .moc
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Design.key) }
    }

    /// Các bộ bán thêm đã mua, chép từ App Store để widget đọc được.
    var ownedSkins: Set<String> {
        get { Set(defaults.stringArray(forKey: "ownedSkins") ?? []) }
        nonmutating set { defaults.set(newValue.sorted(), forKey: "ownedSkins") }
    }

    /// Bật (mặc định): qua nửa đêm tờ hôm qua vẫn nằm đó cho người dùng tự xé; tới 8 giờ sáng thì tự sang hôm nay.
    var tearsByHand: Bool {
        get { defaults.object(forKey: "tearsByHand") as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: "tearsByHand") }
    }

    /// Tờ mới nhất người dùng đã xé tới.
    private var sheet: SolarDay? {
        get { (defaults.object(forKey: "sheet") as? Int).map(SolarDay.init(jdn:)) }
        nonmutating set { defaults.set(newValue?.jdn, forKey: "sheet") }
    }

    /// Lần đầu dùng thì bắt đầu từ tờ hôm nay.
    func startIfNeeded(now: Date = .now) {
        if sheet == nil { sheet = SolarDay(now) }
        rememberInstall(now: now)
    }

    /// Tờ hôm qua còn nằm trên cùng, chờ tay người xé.
    func isWaiting(at now: Date) -> Bool {
        let today = SolarDay(now)
        guard tearsByHand, let sheet else { return false }
        return sheet < today && now < Self.deadline(on: today)
    }

    /// Lúc tờ hôm qua thôi chờ, nếu nó đang nằm trên cùng.
    func waitEnd(at now: Date) -> Date? { isWaiting(at: now) ? Self.deadline(on: SolarDay(now)) : nil }

    /// Tờ nằm trên cùng tại thời điểm `now`.
    func topSheet(at now: Date) -> SolarDay { isWaiting(at: now) ? SolarDay(now) - 1 : SolarDay(now) }

    /// Chạm trên widget. Tờ hôm qua: lần đầu góc giấy vểnh cao, chạm tiếp thì xé.
    /// Tờ hôm nay: giở lên xem ngày mai, chạm tiếp thì nằm xuống.
    func tap(at now: Date = .now) {
        if liftEnd(at: now) == nil {
            defaults.set([Double(topSheet(at: now).jdn), now.addingTimeInterval(Self.liftDuration).timeIntervalSince1970],
                         forKey: "lift")
        } else {
            defaults.removeObject(forKey: "lift")
            if isWaiting(at: now) { sheet = SolarDay(now) }
        }
    }

    /// Lúc tờ giấy nằm xuống lại, nếu tờ trên cùng đang được nhấc.
    func liftEnd(at now: Date) -> Date? {
        guard let raw = defaults.array(forKey: "lift") as? [Double], raw.count == 2,
              Int(raw[0]) == topSheet(at: now).jdn else { return nil }
        let until = Date(timeIntervalSince1970: raw[1])
        return now < until && until.timeIntervalSince(now) <= Self.liftDuration ? until : nil
    }

    /// App vừa mở tới tờ `day`. Xem ngày khác không tính là đã xé tờ hôm qua.
    func reached(_ day: SolarDay, now: Date = .now) {
        if day == SolarDay(now) { sheet = day }
    }
}

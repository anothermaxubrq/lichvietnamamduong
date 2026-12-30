import SwiftUI

/// Các thiết kế tờ lịch. Ba bộ đi kèm app vẽ bằng code, bộ bán thêm đọc từ thư mục hình (xem `Skin`).
enum Design: Hashable, Identifiable, RawRepresentable {
    case moc, khoi, trang
    case skin(Skin)

    static let key = "design"
    static let included: [Design] = [.moc, .khoi, .trang]
    static var extras: [Design] { Skin.all.map(Design.skin) }
    /// Bộ có sẵn đứng đầu, rồi tới các bộ bán thêm.
    static var sets: [DesignSet] { [DesignSet(designs: included)] + Skin.sets.map { DesignSet(designs: $0.map(Design.skin)) } }
    var id: Self { self }

    init?(rawValue: String) {
        guard let found = (Self.included + Self.extras).first(where: { $0.rawValue == rawValue }) else { return nil }
        self = found
    }

    var rawValue: String {
        switch self {
        case .moc: "moc"
        case .khoi: "khoi"
        case .trang: "trang"
        case .skin(let s): s.rawValue
        }
    }

    var name: String {
        switch self {
        case .moc: "Mộc"
        case .khoi: "Khối"
        case .trang: "Trăng"
        case .skin(let s): s.spec.look ?? s.spec.name
        }
    }

    /// Các thiết kế cùng bộ với thiết kế này.
    var set: DesignSet { Self.sets.first { $0.designs.contains(self) } ?? DesignSet(designs: [self]) }
    /// Chưa mua bộ thì không dùng được biến thể nào của bộ đó.
    func isUsable(owned: Set<String>) -> Bool { skin.map { owned.contains($0.id) } ?? true }

    var skin: Skin? { if case .skin(let s) = self { s } else { nil } }
    /// Mã bán trên App Store, nil là bộ đi kèm app.
    var productID: String? { skin?.spec.productID }

    /// Màu mực in trên mặt trước.
    func ink(_ info: DayInfo) -> Color { skin?.ink(info) ?? info.ink }
    /// Màu của tờ này khi nằm trên giấy ngà: nhãn ở mặt dưới tờ giấy, dấu trên chồng lịch, nút bấm.
    func tone(_ info: DayInfo) -> Color { skin?.tone(info) ?? info.ink }
    /// Màu giấy, để in nhãn trên nền mực.
    func paper(_ info: DayInfo) -> Color { skin?.paper(info) ?? .paper }

    /// Màu chữ trên dải tên lễ khi tờ lịch có ảnh.
    func bandPaper(_ info: DayInfo) -> Color? { skin?.spec.photo == nil && skin?.spec.bandColor == nil ? nil : paper(info) }
    func bandInk(_ info: DayInfo) -> Color { skin.flatMap { s in s.spec.bandColor.map { s.color($0, info) } } ?? ink(info) }

    func font(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        skin?.font(size, weight) ?? .system(size: size, weight: weight, design: self == .khoi ? .default : .serif)
    }

    /// Góc trên bên phải in kín mực, nên nhãn đặt ở đó phải đảo màu.
    func hasInkCorner(_ size: SheetSize) -> Bool { self == .khoi && size != .medium }

    /// Các phần có trên tờ lịch, theo thứ tự hướng dẫn đọc.
    var parts: [SheetPart] {
        if let skin {
            let shown = Set(skin.items(.page).compactMap(\.show.part))
            return SheetPart.allCases.filter(shown.contains)
        }
        return SheetPart.allCases.filter { $0 != .almanac && $0 != .week && (self != .khoi || $0 != .moon) }
    }
}

/// Một bộ gồm vài thiết kế cùng chủ đề, thường là ba. Mua một lần được cả bộ.
struct DesignSet: Identifiable, Hashable {
    let designs: [Design]

    private var skin: Skin? { designs[0].skin }
    var id: String { skin?.id ?? "" }
    var name: String { skin?.spec.name ?? "Có sẵn" }
    var tagline: String { skin?.spec.tagline ?? "Mộc, Khối và Trăng, đi kèm app." }
    var samples: [SolarDay] { skin?.samples ?? [SolarDay(2027, 2, 6), SolarDay(2027, 9, 15)] }
}

enum SheetSize: String, CaseIterable { case page, large, medium, small }

/// Từng phần thông tin trên tờ lịch, dùng để đánh số trong hướng dẫn đọc.
enum SheetPart: Int, CaseIterable, Identifiable {
    case day, weekday, month, lunar, moon, dots, canChi, almanac, week, note

    var id: Self { self }

    init?(name: String) {
        guard let found = Self.allCases.first(where: { "\($0)" == name }) else { return nil }
        self = found
    }

    var meaning: String {
        switch self {
        case .day: "Ngày dương lịch"
        case .weekday: "Thứ trong tuần"
        case .month: "Tháng và năm dương lịch"
        case .lunar: "Ngày và tháng âm lịch"
        case .moon: "Trăng của ngày âm đó, phần in mực là phần tối"
        case .dots: "Các ngày của tháng âm, mỗi chấm là một ngày. Chấm đậm là ngày đã qua, chấm màu là hôm nay, chấm nhạt là ngày chưa tới"
        case .canChi: "Can chi của ngày, tháng và năm âm lịch"
        case .almanac: "Giờ hoàng đạo là các giờ được xem là tốt trong ngày. Hành, sao, trực là cách xem ngày xưa, rồi tới tiết khí"
        case .week: "Các ngày kế bên, số trên là ngày dương, số dưới là ngày âm"
        case .note: "Tên ngày lễ trên dải mực, hoặc tiết khí. Ngày thường là một câu tục ngữ, ca dao, sắp tới ngày quan trọng thì có thêm dòng đếm ngược"
        }
    }
}

struct PartAnchors: PreferenceKey {
    static let defaultValue: [SheetPart: Anchor<CGRect>] = [:]
    static func reduce(value: inout [SheetPart: Anchor<CGRect>], nextValue: () -> [SheetPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

extension View {
    func part(_ part: SheetPart) -> some View {
        anchorPreference(key: PartAnchors.self, value: .bounds) { [part: $0] }
    }
}

/// Mặt in của một tờ lịch, chưa có giấy.
struct SheetFace: View {
    var info: DayInfo
    var design: Design
    var size = SheetSize.page
    /// Chừa góc trên bên phải cho nhãn.
    var hidesCorner = false

    var body: some View {
        switch (design, size) {
        case (.moc, .small): MocSmall(info: info, hidesCorner: hidesCorner)
        case (.moc, .medium): MocMedium(info: info, hidesCorner: hidesCorner)
        case (.moc, _): MocPage(info: info, compact: size == .large, hidesCorner: hidesCorner)
        case (.khoi, .small): KhoiSmall(info: info, hidesCorner: hidesCorner)
        case (.khoi, .medium): KhoiMedium(info: info, hidesCorner: hidesCorner)
        case (.khoi, _): KhoiPage(info: info, compact: size == .large, hidesCorner: hidesCorner)
        case (.skin(let skin), _): SkinFace(skin: skin, info: info, size: size, hidesCorner: hidesCorner)
        case (.trang, .small): TrangSmall(info: info, hidesCorner: hidesCorner)
        case (.trang, .medium): TrangMedium(info: info, hidesCorner: hidesCorner)
        case (.trang, _): TrangPage(info: info, compact: size == .large, hidesCorner: hidesCorner)
        }
    }
}

/// Giấy của mặt trước, gồm cả hình nền của bộ bán thêm. Mặt sau và chỗ rách vẫn trắng ngà.
struct SheetPaper: View {
    var info: DayInfo
    var design: Design
    var size = SheetSize.page

    var body: some View {
        PaperBackground(seed: info.day.jdn)
            .overlay {
                if let skin = design.skin {
                    ZStack {
                        if skin.spec.paper != nil {
                            skin.paper(info).opacity(0.96)
                            if skin.spec.isFlat != true {
                            RadialGradient(colors: [.white.opacity(0.13), .clear], center: UnitPoint(x: 0.5, y: 0.36), startRadius: 0, endRadius: 260)
                            }
                        }
                        if let name = skin.backdrop(size) { SkinBackdrop(skin: skin, name: name, ink: skin.ink(info)) }
                        Image("Grain").resizable(resizingMode: .tile).opacity(0.55).blendMode(.multiply)
                        SkinPhoto(skin: skin, info: info, size: size)
                    }
                }
            }
    }
}

/// Một tờ lịch cỡ widget: giấy, mặt in, nhãn ở góc và góc giấy vểnh.
struct SheetTile: View {
    var info: DayInfo
    var design: Design
    var size: SheetSize
    /// Tờ hôm qua đang chờ xé: có nhãn và góc giấy vểnh sẵn.
    var isWaiting = false
    var isLifted = false
    var showsPaper = true

    var body: some View {
        SheetFace(info: info, design: design, size: size, hidesCorner: isWaiting)
            .background { if showsPaper { SheetPaper(info: info, design: design, size: size) } }
            .overlay(alignment: .topTrailing) {
                if isWaiting { CornerTag(text: "Hôm qua", ink: design.ink(info), paper: design.paper(info), onInk: design.hasInkCorner(size)) }
            }
            .overlay(alignment: .bottomTrailing) {
                LiftedCorner(size: size == .large ? 80 : 52, label: "Xé", ink: design.tone(info))
                    .scaleEffect(!isWaiting ? 0.001 : isLifted ? 1.3 : 0.8, anchor: .bottomTrailing)
                    // Chỉ đặt ở góc giấy; đặt cho cả tờ thì nó lấn mất cảnh tờ giấy rơi.
                    .animation(.spring(duration: 0.35, bounce: 0.3), value: isLifted)
            }
            .clipShape(TornSheet(seed: info.day.jdn, depth: 3))
            .compositingGroup()
            .shadow(color: .black.opacity(showsPaper ? 0.35 : 0), radius: 1.5, y: 1)
            .padding(.top, 5)
            .padding(.bottom, 3)
    }
}

/// Nhãn ở góc trên bên phải của tờ hôm qua, để khỏi nhầm ngày.
struct CornerTag: View {
    var text: String
    var ink: Color
    var paper = Color.paper
    var onInk = false
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .serif))
            .foregroundStyle(onInk ? ink : paper)
            .padding(.horizontal, 10).frame(height: 25)
            .background(onInk ? paper : ink, in: .capsule)
            .padding(EdgeInsets(top: 13, leading: 14, bottom: 14, trailing: 14))
    }
}

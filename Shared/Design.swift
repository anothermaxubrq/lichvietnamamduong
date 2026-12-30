import SwiftUI

/// Ba thiết kế tờ lịch. Cùng một màu mực theo thứ, khác nhau ở bố cục và kiểu chữ.
enum Design: String, CaseIterable, Identifiable {
    case moc, khoi, trang

    static let key = "design"
    var id: Self { self }

    var name: String {
        switch self {
        case .moc: "Mộc"
        case .khoi: "Khối"
        case .trang: "Trăng"
        }
    }

    /// Góc trên bên phải in kín mực, nên nhãn đặt ở đó phải đảo màu.
    func hasInkCorner(_ size: SheetSize) -> Bool { self == .khoi && size != .medium }

    /// Các phần có trên tờ lịch, theo thứ tự hướng dẫn đọc.
    var parts: [SheetPart] { SheetPart.allCases.filter { self != .khoi || $0 != .moon } }
}

enum SheetSize { case page, large, medium, small }

/// Từng phần thông tin trên tờ lịch, dùng để đánh số trong hướng dẫn đọc.
enum SheetPart: Int, CaseIterable, Identifiable {
    case day, weekday, month, lunar, moon, canChi, note

    var id: Self { self }

    var meaning: String {
        switch self {
        case .day: "Ngày dương lịch"
        case .weekday: "Thứ trong tuần"
        case .month: "Tháng và năm dương lịch"
        case .lunar: "Ngày và tháng âm lịch"
        case .moon: "Trăng của ngày âm đó, phần in mực là phần tối"
        case .canChi: "Can chi của ngày, tháng và năm âm lịch"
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
        case (.trang, .small): TrangSmall(info: info, hidesCorner: hidesCorner)
        case (.trang, .medium): TrangMedium(info: info, hidesCorner: hidesCorner)
        case (.trang, _): TrangPage(info: info, compact: size == .large, hidesCorner: hidesCorner)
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
            .background { if showsPaper { PaperBackground(seed: info.day.jdn) } }
            .overlay(alignment: .topTrailing) {
                if isWaiting { CornerTag(text: "Hôm qua", ink: info.ink, onInk: design.hasInkCorner(size)) }
            }
            .overlay(alignment: .bottomTrailing) {
                LiftedCorner(size: size == .large ? 80 : 52, label: "Xé", ink: info.ink)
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
    var onInk = false
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .serif))
            .foregroundStyle(onInk ? ink : .paper)
            .padding(.horizontal, 10).frame(height: 25)
            .background(onInk ? Color.paper : ink, in: .capsule)
            .padding(EdgeInsets(top: 13, leading: 14, bottom: 14, trailing: 14))
    }
}

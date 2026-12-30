import SwiftUI

/// Xấp giấy trên widget: tờ trên cùng, tờ kế bên dưới và tờ vừa xé nằm ngoài khung.
/// Hoạt cảnh hướng dẫn trong app dùng chính nó, nên lúc nào cũng giống widget thật.
struct SheetPile: View {
    var top: DayInfo
    var design: Design
    var size: SheetSize
    /// Tờ trên cùng là tờ hôm qua, đang chờ xé.
    var isWaiting: Bool
    /// Tờ hôm qua thì góc vểnh cao, tờ hôm nay thì cuộn lên để lộ ngày mai.
    var isLifted: Bool
    var tearsByHand = true
    var showsPaper = true

    private var isPeeking: Bool { isLifted && !isWaiting }

    var body: some View {
        // Tờ vừa xé vẫn được vẽ, chỉ nằm ngoài khung; mỗi lần xé là một lần nó rơi từ gáy ra đó.
        ZStack {
            ForEach([DayInfo(top.day + 1), top, DayInfo(top.day - 1)], id: \.day.jdn) { info in
                let isTorn = info.day < top.day, isNext = info.day > top.day
                SheetTile(info: info, design: design, size: size,
                          isWaiting: isTorn ? tearsByHand : isWaiting && !isNext,
                          isLifted: isTorn || isLifted, showsPaper: showsPaper)
                    .modifier(RolledUp(isOpen: isPeeking && !isTorn && !isNext, label: "Ngày mai", ink: DayInfo(top.day + 1).ink))
                    // Lùi xuống một chút để màu mực không lộ qua mép xé của tờ trên.
                    .padding(.top, !isNext ? 0 : isPeeking ? RolledUp.thickness - 4 : 5)
                    // Không có nền giấy che thì giấu tờ dưới đi.
                    .opacity(isNext && !isPeeking && !showsPaper ? 0 : 1)
                    .rotationEffect(.degrees(isTorn ? 14 : 0), anchor: .topLeading)
                    .offset(y: isTorn ? dropDistance : 0)
                    .zIndex(isTorn ? 2 : isNext ? 0 : 1)
                    .transition(.identity)
                    .accessibilityHidden(isTorn || isNext != isPeeking)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeInOut(duration: 0.55), value: isPeeking)
        .animation(.easeInOut(duration: 0.8), value: top.day.jdn)
    }

    /// Đủ xa để tờ đã xé ra hẳn ngoài khung của từng cỡ widget.
    private var dropDistance: CGFloat { size == .large ? 520 : 260 }
}

/// Tờ giấy cuộn từ dưới lên gáy, như giở lịch lên xem trang sau.
private struct RolledUp: ViewModifier {
    static let thickness: CGFloat = 28

    var isOpen: Bool
    var label: String
    var ink: Color

    func body(content: Content) -> some View {
        GeometryReader { g in
            content
                .frame(width: g.size.width, height: g.size.height)
                .mask(alignment: .top) { Rectangle().frame(height: isOpen ? 1 : g.size.height) }
                .overlay(alignment: .top) {
                    // Lúc giấy nằm phẳng, cuộn giấy nằm khuất dưới mép khung.
                    roll.offset(y: isOpen ? 0 : g.size.height + 12)
                }
        }
    }

    private var roll: some View {
        Text(label)
            .font(.system(size: 12, weight: .bold, design: .serif))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity).frame(height: Self.thickness)
            .background {
                LinearGradient(stops: [
                    .init(color: Color(red: 0.80, green: 0.76, blue: 0.68), location: 0),
                    .init(color: Color(red: 0.97, green: 0.95, blue: 0.91), location: 0.35),
                    .init(color: Color(red: 0.93, green: 0.90, blue: 0.84), location: 0.7),
                    .init(color: Color(red: 0.70, green: 0.65, blue: 0.56), location: 1),
                ], startPoint: .top, endPoint: .bottom)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 3)
            }
    }
}

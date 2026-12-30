import SwiftUI

extension DayInfo {
    /// Mỗi thứ trong tuần một màu mực, như lịch bloc in nhiều màu ngày trước. Hai tờ liền nhau luôn khác màu.
    var ink: Color { Color.inks[day.weekday] }
    /// 0 là đầu tháng âm, 0,5 là rằm, 1 là cuối tháng.
    var moonPhase: Double { (Double(lunar.day) - 0.5) / Double(lunar.monthLength) }
}

extension Color {
    /// Từ Chủ Nhật tới Thứ Bảy.
    static let inks = [
        Color(red: 0.76, green: 0.12, blue: 0.10), // đỏ cờ
        Color(red: 0.11, green: 0.27, blue: 0.51), // xanh lam
        Color(red: 0.47, green: 0.22, blue: 0.12), // nâu cánh gián
        Color(red: 0.08, green: 0.38, blue: 0.23), // xanh lá
        Color(red: 0.40, green: 0.17, blue: 0.41), // tím sim
        Color(red: 0.75, green: 0.31, blue: 0.05), // cam gạch
        Color(red: 0.02, green: 0.36, blue: 0.41), // xanh cổ vịt
    ]
    static let ink = inks[0]
    static let paper = Color(red: 0.957, green: 0.937, blue: 0.886)
    static let paperEdge = Color(red: 0.87, green: 0.83, blue: 0.74)
}

/// Nền giấy ngà, ố nhẹ. Vết ố đổi chỗ theo từng tờ.
struct PaperBackground: View {
    var seed: Int
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Color.paper
                ForEach(0..<4, id: \.self) { i in
                    let a = Double(DayInfo.mod(seed * (31 + i * 17) + i * 53, 100)) / 100
                    let b = Double(DayInfo.mod(seed * (67 + i * 29) + i * 37, 100)) / 100
                    RadialGradient(colors: [Color(red: 0.78, green: 0.66, blue: 0.44).opacity(0.13), .clear],
                                   center: UnitPoint(x: a, y: b), startRadius: 0, endRadius: max(w, h) * (0.22 + 0.2 * b))
                }
                Image("Grain").resizable(resizingMode: .tile).opacity(0.5).blendMode(.multiply)
            }
        }
    }
}

/// Số ngày in thật to: có chân, hoặc nén cao kiểu chữ khắc gỗ.
struct BigNumber: View {
    var text: String
    var size: CGFloat
    var isCondensed = false
    var body: some View {
        Text(text)
            .font(isCondensed ? .system(size: size, weight: .black).width(.compressed)
                              : .system(size: size, weight: .black, design: .serif))
            .kerning(isCondensed ? 0 : -size * 0.025)
            .lineLimit(1)
            .fixedSize()
            // Bỏ khoảng trống trên dưới của font để tự xếp chỗ theo chiều cao con số.
            .frame(height: size * 0.72)
    }
}

/// Trăng của ngày âm: phần tối in mực, phần sáng để trống giấy.
struct MoonMark: View {
    var info: DayInfo
    var size: CGFloat
    var body: some View {
        ZStack {
            MoonShade(phase: info.moonPhase).fill(info.ink)
            Circle().strokeBorder(info.ink, lineWidth: max(0.8, size * 0.03))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Vùng tối của trăng, nhìn từ Việt Nam: đầu tháng sáng dần từ bên phải.
struct MoonShade: Shape {
    /// 0 là đầu tháng âm, 0,5 là rằm, 1 là cuối tháng.
    var phase: Double

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2, isWaxing = phase < 0.5
        let bulge = cos(2 * .pi * phase), side: Double = isWaxing ? -1 : 1
        var points: [CGPoint] = []
        for i in 0...40 { // mép ngoài, từ trên xuống
            let a = Double(i) / 40 * .pi
            points.append(CGPoint(x: rect.midX + side * r * sin(a), y: rect.midY - r * cos(a)))
        }
        for i in 0...40 { // ranh giới sáng tối, từ dưới lên
            let a = .pi - Double(i) / 40 * .pi
            points.append(CGPoint(x: rect.midX - side * bulge * r * sin(a), y: rect.midY - r * cos(a)))
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// Hai đường kẻ, một đậm một mảnh.
struct DoubleRule: View {
    var u: CGFloat
    var body: some View {
        VStack(spacing: 1.8 * u) {
            Rectangle().frame(height: 1.8 * u)
            Rectangle().frame(height: 0.6 * u)
        }
    }
}

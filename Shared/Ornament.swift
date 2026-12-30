import SwiftUI

/// Dấu triện "LỊCH VIỆT", vẽ riêng cho app trên lưới 100 × 100.
/// Chữ là lỗ trống trong mặt dấu, nên phải tô bằng luật chẵn lẻ.
struct SealMark: Shape {
    /// Các nét thẳng của chữ: x, y, rộng, cao. Các nét không được chồng lên nhau.
    private static let strokes: [(x: Double, y: Double, w: Double, h: Double)] = [
        // L
        (9, 9, 8, 29), (9, 38, 17, 8),
        // Ị
        (31, 9, 8, 25), (31, 38, 8, 8),
        // C
        (44, 9, 19, 8), (44, 17, 8, 21), (44, 38, 19, 8),
        // H
        (68, 9, 8, 37), (83, 9, 8, 37), (76, 23.5, 7, 8),
        // V: hai nét đứng chụm vào chân
        (9, 54, 8, 22), (21, 54, 8, 22), (11, 76, 16, 7), (15, 83, 8, 8),
        // I
        (34, 54, 8, 37),
        // Ệ: mũ, thân chữ, dấu nặng
        (53, 50, 7, 3.2), (49, 53.2, 15, 3.2), (47, 59.5, 19, 5.5), (47, 65, 7.5, 3), (47, 68, 16, 5),
        (47, 73, 7.5, 3), (47, 76, 19, 5.5), (52.5, 85, 8, 6),
        // T
        (71, 54, 20, 8), (77, 62, 8, 29),
    ]

    /// Tắt đi thì chỉ còn chữ, không có mặt dấu.
    var hasPlate = true

    func path(in rect: CGRect) -> Path {
        var path = hasPlate ? Path(roundedRect: CGRect(x: 0, y: 0, width: 100, height: 100), cornerRadius: 7) : Path()
        for s in Self.strokes { path.addRect(CGRect(x: s.x, y: s.y, width: s.w, height: s.h)) }
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width / 100, y: rect.height / 100))
    }
}

/// Tờ giấy có mép trên xé răng cưa. `seed` khiến mỗi tờ rách một kiểu.
struct TornSheet: Shape {
    var seed: Int
    var depth: CGFloat

    func path(in rect: CGRect) -> Path {
        var state = UInt64(bitPattern: Int64(seed)) &* 0x9E3779B97F4A7C15 | 1
        func next() -> CGFloat {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return CGFloat(state % 1000) / 1000
        }
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + depth * next()))
        let n = 46
        for i in 1..<n {
            path.addLine(to: CGPoint(x: rect.minX + rect.width * (CGFloat(i) + next() * 0.6 - 0.3) / CGFloat(n),
                                     y: rect.minY + depth * next()))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + depth * next()))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Góc giấy vểnh lên ở dưới bên phải, để lộ tờ kế tiếp. Vẽ trong ô vuông cạnh `size`.
struct LiftedCorner: View {
    var size: CGFloat
    /// Chữ nhắc in trên mặt giấy vểnh.
    var label: String?
    var ink = Color.ink
    var body: some View {
        ZStack {
            Triangle(isLower: true).fill(Color.paperEdge)
            Triangle(isLower: true).fill(LinearGradient(colors: [.black.opacity(0.35), .clear],
                                                        startPoint: UnitPoint(x: 0.48, y: 0.48), endPoint: UnitPoint(x: 0.85, y: 0.85)))
            Triangle(isLower: false)
                .fill(LinearGradient(stops: [
                    .init(color: Color(red: 0.97, green: 0.95, blue: 0.91), location: 0),
                    .init(color: Color(red: 0.93, green: 0.90, blue: 0.84), location: 0.55),
                    .init(color: .white, location: 0.8),
                    .init(color: Color(red: 0.80, green: 0.76, blue: 0.68), location: 1),
                ], startPoint: .topLeading, endPoint: .center))
                .shadow(color: .black.opacity(0.35), radius: size * 0.06, x: -size * 0.03, y: -size * 0.03)
        }
        .overlay {
            if let label {
                Text(label).font(.system(size: size * 0.23, weight: .black, design: .serif)).foregroundStyle(ink)
                    .rotationEffect(.degrees(-45))
                    .offset(x: -size * 0.2, y: -size * 0.2)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct Triangle: Shape {
    var isLower: Bool
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.minX, y: r.maxY),
                       isLower ? CGPoint(x: r.maxX, y: r.maxY) : CGPoint(x: r.minX, y: r.minY)])
        path.closeSubpath()
        return path
    }
}

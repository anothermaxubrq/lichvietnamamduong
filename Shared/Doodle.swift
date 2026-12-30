import SwiftUI

/// Các hình vẽ tay bằng bút mực: nét dày mỏng không đều, mảng màu tô hơi lệch nét.
/// Mọi độ lệch tính từ `seed` nên tờ lịch và widget vẽ ra y như nhau.

/// Tổng vài sóng lệch pha, trong khoảng -1…1, khép kín sau một vòng.
private func wobbleAt(_ t: Double, _ seed: Int) -> Double {
    let s = Double(seed % 97)
    return (sin(t * 3 + s) + sin(t * 7 + s * 1.7) * 0.6 + sin(t * 13 + s * 2.3) * 0.4) / 2
}

/// Hình hộp bo góc hoặc hình tròn méo nhẹ. Có `line` thì là khung mực rỗng giữa, tô bằng luật chẵn lẻ.
struct RoughShape: Shape {
    var seed: Int
    var isRound = false
    var wobble: CGFloat
    var line: CGFloat = 0

    func path(in r: CGRect) -> Path {
        var p = Path()
        ring(&p, r, inset: 0, seed)
        if line > 0 { ring(&p, r, inset: line, seed + 3) }
        return p
    }

    private func ring(_ p: inout Path, _ r: CGRect, inset: CGFloat, _ seed: Int) {
        let a = r.width / 2 - inset, b = r.height / 2 - inset, n = 160
        guard a > 0, b > 0 else { return }
        // Bo góc theo cạnh ngắn để hộp dài không bị tròn hai đầu.
        let corner = isRound ? 0 : min(a, b) * 0.42
        for i in 0..<n {
            let t = Double(i) / Double(n) * 2 * .pi, c = cos(t), s = sin(t)
            var x = a * c, y = b * s
            if !isRound {
                x = (a - corner) * (c < 0 ? -1 : 1) * min(1, abs(c) * 1.42) + corner * c
                y = (b - corner) * (s < 0 ? -1 : 1) * min(1, abs(s) * 1.42) + corner * s
            }
            let k = wobble * wobbleAt(t, seed)
            let at = CGPoint(x: r.midX + x + k * c, y: r.midY + y + k * s)
            i == 0 ? p.move(to: at) : p.addLine(to: at)
        }
        p.closeSubpath()
    }
}

/// Đường gợn sóng thay cho đường kẻ thẳng.
struct RoughWave: Shape {
    var seed: Int
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n = max(2, Int(r.width / 2))
        for i in 0...n {
            let x = Double(i) / Double(n)
            let at = CGPoint(x: r.minX + r.width * x, y: r.midY + r.height * 0.42 * (sin(x * r.width / r.height * 1.5) * 0.8 + wobbleAt(x * 6, seed) * 0.4))
            i == 0 ? p.move(to: at) : p.addLine(to: at)
        }
        return p
    }
}

/// Mái hiên sọc của tiệm bánh, viền dưới lượn tròn.
struct Awning: View {
    var color: Color, stripe: Color, ink: Color
    var u: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let n = max(5, Int((size.width / size.height * 1.7).rounded())) | 1, w = size.width / CGFloat(n), drop = min(w * 0.5, size.height * 0.4)
            for i in 0..<n {
                let x = CGFloat(i) * w, edge = size.height - drop - 2 * u
                var p = Path()
                p.move(to: CGPoint(x: x, y: -4 * u))
                p.addLine(to: CGPoint(x: x + w, y: -4 * u))
                p.addLine(to: CGPoint(x: x + w, y: edge))
                p.addQuadCurve(to: CGPoint(x: x, y: edge), control: CGPoint(x: x + w / 2, y: edge + drop * 2))
                p.closeSubpath()
                ctx.translateBy(x: -1.4 * u, y: 1.2 * u)
                ctx.fill(p, with: .color(i % 2 == 0 ? color : stripe))
                ctx.translateBy(x: 1.4 * u, y: -1.2 * u)
                // Nét mực dày mỏng theo từng múi, có chỗ hở cho ra nét tay.
                var l = Path()
                l.move(to: CGPoint(x: x + w * 0.98, y: edge - CGFloat(wobbleAt(Double(i), 5)) * u))
                l.addQuadCurve(to: CGPoint(x: x + w * 0.03, y: edge + CGFloat(wobbleAt(Double(i), 9)) * u), control: CGPoint(x: x + w / 2, y: edge + drop * 2))
                ctx.stroke(l, with: .color(ink), style: StrokeStyle(lineWidth: (1.8 + 0.6 * wobbleAt(Double(i) * 2, 3)) * u, lineCap: .round))
                if i > 0 {
                    var v = Path()
                    v.move(to: CGPoint(x: x + CGFloat(wobbleAt(Double(i), 11)) * u, y: -4 * u))
                    v.addLine(to: CGPoint(x: x, y: edge * (0.86 + 0.12 * wobbleAt(Double(i), 13))))
                    ctx.stroke(v, with: .color(ink), style: StrokeStyle(lineWidth: 1.5 * u, lineCap: .round))
                }
            }
        }
    }
}

/// Bông hoa sáu cánh, số ngày nằm giữa.
struct Flower: View {
    var seed: Int
    var color: Color, ink: Color
    var u: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2), r = min(size.width, size.height) / 2 - 3 * u
            func outline(_ k: Int) -> Path {
                var p = Path()
                for i in 0...240 {
                    let t = Double(i) / 240 * 2 * .pi
                    let petal = 0.80 + 0.20 * pow(abs(sin(t * 3 + 0.3)), 0.7)
                    let d = r * petal + 1.4 * u * wobbleAt(t, k)
                    let at = CGPoint(x: c.x + d * cos(t), y: c.y + d * sin(t))
                    i == 0 ? p.move(to: at) : p.addLine(to: at)
                }
                p.closeSubpath()
                return p
            }
            ctx.translateBy(x: -2.4 * u, y: 2 * u)
            ctx.fill(outline(seed), with: .color(color))
            ctx.translateBy(x: 2.4 * u, y: -2 * u)
            var line = outline(seed + 3)
            line.addPath(outline(seed + 3).applying(CGAffineTransform(translationX: c.x, y: c.y).scaledBy(x: 0.982, y: 0.978).translatedBy(x: -c.x, y: -c.y)))
            ctx.fill(line, with: .color(ink), style: FillStyle(eoFill: true))
        }
    }
}

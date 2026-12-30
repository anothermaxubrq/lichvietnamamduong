import CoreText
import SwiftUI

/// Các hình vẽ bằng bút lông đen của bộ Dê Con. Mọi độ lệch tính từ `seed` nên tờ lịch và widget vẽ ra y như nhau.

private func noise(_ t: Double, _ seed: Int) -> Double {
    let s = Double(seed % 89)
    return (sin(t + s) + sin(t * 2.3 + s * 1.9) * 0.7 + sin(t * 5.1 + s * 0.7) * 0.45) / 2.15
}

/// Đường gấp khúc qua các điểm, mỗi đoạn được chia nhỏ rồi xê dịch cho ra nét tay.
private func rough(_ points: [CGPoint], closed: Bool, amount: CGFloat, step: CGFloat, seed: Int) -> Path {
    var p = Path(), walked = 0.0
    let all = closed ? points + [points[0]] : points
    for (a, b) in zip(all, all.dropFirst()) {
        let length = hypot(b.x - a.x, b.y - a.y), n = max(1, Int(length / step))
        for i in 0..<n {
            let k = CGFloat(i) / CGFloat(n), t = (walked + length * k) / Double(step) * 0.55
            let at = CGPoint(x: a.x + (b.x - a.x) * k + amount * noise(t, seed), y: a.y + (b.y - a.y) * k + amount * noise(t, seed + 31))
            p.isEmpty ? p.move(to: at) : p.addLine(to: at)
        }
        walked += length
    }
    if closed { p.closeSubpath() } else if let last = points.last { p.addLine(to: last) }
    return p
}

/// Số ngày viết bằng bút lông: lấy đường nét chữ rồi làm sần mép.
struct MarkerText: View {
    var text: String
    var font: CTFont
    var color: Color

    var body: some View {
        let size = CTFontGetSize(font)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font, NSAttributedString.Key(kCTKernAttributeName as String): size * 0.01]))
        let shape = Self.outline(line, size), box = shape.boundingRect
        Canvas { ctx, area in
            let at = shape.applying(CGAffineTransform(translationX: area.width / 2 - box.midX, y: area.height / 2 - box.midY))
            ctx.fill(at, with: .color(color), style: FillStyle(eoFill: false))
            ctx.stroke(at, with: .color(color), style: StrokeStyle(lineWidth: size * 0.05, lineCap: .round, lineJoin: .round))
        }
        .frame(width: box.width + size * 0.1, height: box.height + size * 0.1)
    }

    private static func outline(_ line: CTLine, _ size: CGFloat) -> Path {
        var all = Path()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let n = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: n), at = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &at)
            let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            for i in 0..<n {
                guard let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) else { continue }
                for (k, ring) in rings(glyph).enumerated() where ring.count > 2 {
                    all.addPath(rough(ring.map { CGPoint(x: $0.x + at[i].x, y: -$0.y) }, closed: true, amount: size * 0.007, step: size * 0.02, seed: Int(glyphs[i]) + k * 5))
                }
            }
        }
        return all
    }

    /// Mỗi vòng nét của một chữ thành một dãy điểm.
    private static func rings(_ path: CGPath) -> [[CGPoint]] {
        var out: [[CGPoint]] = [], now: [CGPoint] = []
        path.applyWithBlock { e in
            let p = e.pointee.points, a = now.last ?? .zero
            func curve(_ f: (CGFloat) -> CGPoint) { for i in 1...10 { now.append(f(CGFloat(i) / 10)) } }
            switch e.pointee.type {
            case .moveToPoint: if !now.isEmpty { out.append(now) }; now = [p[0]]
            case .addLineToPoint: now.append(p[0])
            case .addQuadCurveToPoint:
                let c = p[0], b = p[1]
                curve { t in let s = 1 - t; return CGPoint(x: s * s * a.x + 2 * s * t * c.x + t * t * b.x, y: s * s * a.y + 2 * s * t * c.y + t * t * b.y) }
            case .addCurveToPoint:
                let c = p[0], d = p[1], b = p[2]
                curve { t in let s = 1 - t; return CGPoint(x: s * s * s * a.x + 3 * s * s * t * c.x + 3 * s * t * t * d.x + t * t * t * b.x, y: s * s * s * a.y + 3 * s * s * t * c.y + 3 * s * t * t * d.y + t * t * t * b.y) }
            default: break
            }
        }
        return now.isEmpty ? out : out + [now]
    }
}

/// Tờ giấy viền mực đặt trên nền đỏ, góc bị dê gặm. Phần giấy để trống cho nền giấy hiện ra.
struct Bite: View {
    /// Tâm và bán kính vết cắn, khoảng cách từ mép khung vẽ tới viền giấy, bán kính góc; tất cả tính bằng điểm trong khung này.
    var center: CGPoint
    var radius: CGFloat, inset: CGFloat, corner: CGFloat
    var color: Color, ink: Color
    var u: CGFloat

    var body: some View {
        Canvas { ctx, size in
            // Mỗi răng một múi, vết cắn lớn thì nhiều múi hơn chứ múi không to ra.
            let teeth = max(5, Int(radius / (8.5 * u))) * 2
            let bite = (0..<360).map { i in
                let t = Double(i) / 360 * 2 * .pi, d = radius * (1 + 0.04 * noise(t * 3, 5)) - min(5 * u, radius * 0.2) * (1 - abs(sin(t * Double(teeth) / 2)))
                return CGPoint(x: center.x + d * cos(t), y: center.y + d * sin(t))
            }
            let r = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
            let edge = [(r.maxX - corner, r.minY + corner, -90.0), (r.maxX - corner, r.maxY - corner, 0), (r.minX + corner, r.maxY - corner, 90), (r.minX + corner, r.minY + corner, 180)].flatMap { x, y, start in
                (0...6).map { k in let a = (start + Double(k) * 15) * .pi / 180; return CGPoint(x: x + corner * cos(a), y: y + corner * sin(a)) }
            }
            var hole = Path(); hole.addLines(bite); hole.closeSubpath()
            let sheet = rough(edge, closed: true, amount: 0.9 * u, step: 4 * u, seed: 17).subtracting(hole)
            var mat = Path(CGRect(origin: .zero, size: size))
            mat.addPath(sheet)
            ctx.fill(mat, with: .color(color), style: FillStyle(eoFill: true))
            ctx.stroke(sheet, with: .color(ink), style: StrokeStyle(lineWidth: 2.8 * u, lineCap: .round, lineJoin: .round))
        }
    }

    /// Đầu tuần khuyết một miếng, tới chủ nhật thì hết cỡ.
    static func radius(_ full: Double, weekday: Int) -> CGFloat { full * (0.36 + 0.64 * CGFloat((weekday + 6) % 7) / 6) }
}

/// Núi đen mười hai bậc, dê đứng ở bậc của tháng âm. Tháng nhuận đứng lưng chừng giữa hai bậc.
struct Mountain<Goat: View>: View {
    var month: Double
    var ink: Color, paper: Color, flag: Color
    var u: CGFloat
    /// Chiều cao con dê, tính theo khung vẽ.
    var goatHeight: CGFloat
    /// Tháng Chạp dê tự cầm cờ thì đỉnh núi không cắm cờ nữa.
    var hasFlag = true
    @ViewBuilder var goat: Goat

    /// Chỗ đứng của một tháng, theo tỉ lệ của khung: chân núi thoải, càng lên càng dốc.
    static func ledge(_ month: Double) -> CGPoint {
        let t = (month - 1) / 11
        return CGPoint(x: 0.10 + 0.70 * t, y: 0.60 * (1 - pow(t, 1.5)))
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, top = goatHeight * u, h = g.size.height - top
            let at = Self.ledge(month)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    ctx.translateBy(x: 0, y: top)
                    var line = [CGPoint(x: -8 * u, y: h * 0.63)]
                    for m in stride(from: 1.0, through: 12, by: 1) {
                        let p = Self.ledge(m), half = 0.026 * w
                        line += [CGPoint(x: p.x * w - half, y: p.y * h), CGPoint(x: p.x * w + half, y: p.y * h)]
                    }
                    // Đỉnh đủ rộng cho cả dê lẫn cờ, sườn bên kia dốc đứng.
                    line += [CGPoint(x: 0.93 * w, y: 0.012 * h), CGPoint(x: 0.955 * w, y: 0.3 * h), CGPoint(x: 0.94 * w, y: 0.36 * h), CGPoint(x: 0.985 * w, y: 0.6 * h), CGPoint(x: w + 8 * u, y: 0.66 * h)]
                    let rock = line + [CGPoint(x: w + 8 * u, y: h + 8 * u), CGPoint(x: -8 * u, y: h + 8 * u)]
                    let path = rough(rock, closed: true, amount: 0.9 * u, step: 3 * u, seed: 11)
                    ctx.fill(path, with: .color(ink))
                    ctx.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: 2 * u, lineJoin: .round))
                    // Vài vệt bút khô trên vách đá.
                    for (x, y, l) in [(0.66, 0.42, 0.10), (0.74, 0.28, 0.13), (0.86, 0.2, 0.16), (0.80, 0.45, 0.08), (0.5, 0.52, 0.06), (0.9, 0.5, 0.07)] {
                        let a = CGPoint(x: x * w, y: y * h), b = CGPoint(x: (x - 0.025) * w, y: (y + l) * h)
                        ctx.stroke(rough([a, b], closed: false, amount: 0.8 * u, step: 2 * u, seed: Int(x * 100)), with: .color(paper.opacity(0.75)), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
                    }
                    guard hasFlag else { return }
                    let foot = CGPoint(x: 0.915 * w, y: 0.012 * h), tall = 30 * u
                    ctx.fill(rough([CGPoint(x: foot.x, y: foot.y - tall), CGPoint(x: foot.x + 17 * u, y: foot.y - tall + 6 * u), CGPoint(x: foot.x, y: foot.y - tall + 13 * u)], closed: true, amount: 0.6 * u, step: 2 * u, seed: 3), with: .color(flag))
                    ctx.stroke(rough([CGPoint(x: foot.x, y: foot.y + 2 * u), CGPoint(x: foot.x, y: foot.y - tall - 2 * u)], closed: false, amount: 0.5 * u, step: 3 * u, seed: 8), with: .color(ink), style: StrokeStyle(lineWidth: 2 * u, lineCap: .round))
                }
                goat.frame(width: goatHeight * 1.05 * u, height: goatHeight * u, alignment: .bottom)
                    .offset(x: at.x * w - goatHeight * 0.52 * u, y: at.y * h + 2 * u)
            }
        }
    }
}

/// Tờ giấy đỏ dán Tết, xoay chéo, viền mực đen.
struct RedPaper: View {
    var color: Color, ink: Color
    var u: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 3 * u, dy: 3 * u)
            func diamond(_ k: CGFloat, _ seed: Int) -> Path {
                let a = r.width / 2 * k, b = r.height / 2 * k
                return rough([CGPoint(x: r.midX, y: r.midY - b), CGPoint(x: r.midX + a, y: r.midY), CGPoint(x: r.midX, y: r.midY + b), CGPoint(x: r.midX - a, y: r.midY)], closed: true, amount: 1.1 * u, step: 4 * u, seed: seed)
            }
            ctx.fill(diamond(1, 4), with: .color(color))
            ctx.stroke(diamond(1, 4), with: .color(ink), style: StrokeStyle(lineWidth: 3 * u, lineJoin: .round))
        }
    }
}

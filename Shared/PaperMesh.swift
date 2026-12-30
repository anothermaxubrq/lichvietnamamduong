import SwiftUI
import simd

/// Một mảnh giấy phẳng trong không gian. x sang phải, y lên, z về phía người xem; tờ giấy rộng 1.
struct PaperFace {
    /// Chỗ của từng góc trên mặt in, từ 0 tới 1, gốc ở góc trên bên trái.
    var uv: [CGPoint]
    var p: [SIMD3<Double>]
}

enum PaperMesh {
    static let ratio = 1.42

    private static func flat(_ uv: CGPoint) -> SIMD3<Double> { SIMD3(uv.x - 0.5, (0.5 - uv.y) * ratio, 0) }

    // MARK: Vò

    /// Tờ giấy đang vò: 0 là phẳng, 1 là tròn cục.
    static func crumpled(_ t: Double, seed: Int) -> [PaperFace] {
        let cols = 7, rows = 10, e = t * t * (3 - 2 * t), radius = 0.26
        func noise(_ i: Int, _ j: Int, _ k: Int) -> Double {
            var h = UInt64(truncatingIfNeeded: seed &* 1_000_003 &+ i &* 8191 &+ j &* 131 &+ k)
            h = (h ^ (h >> 30)) &* 0xBF58_476D_1CE4_E5B9
            h = (h ^ (h >> 27)) &* 0x94D0_49BB_1331_11EB
            return Double((h ^ (h >> 31)) % 2001) / 1000 - 1
        }
        var grid: [[(uv: CGPoint, p: SIMD3<Double>)]] = []
        for j in 0...rows {
            grid.append((0...cols).map { i in
                let isEdge = i == 0 || i == cols || j == 0 || j == rows
                let uv = CGPoint(x: (Double(i) + (isEdge ? 0 : 0.28 * noise(i, j, 1))) / Double(cols),
                                 y: (Double(j) + (isEdge ? 0 : 0.28 * noise(i, j, 2))) / Double(rows))
                let a = (uv.x - 0.5) * 2 * .pi, b = (0.5 - uv.y) * .pi
                let ball = SIMD3(sin(a) * cos(b), sin(b), cos(a) * cos(b)) * (radius * (0.84 + 0.17 * noise(i % cols, j, 3)))
                var p = mix(flat(uv), ball, t: e)
                let rumple = 0.13 * min(1, t * 3) * (1 - e)
                p += SIMD3(noise(i, j, 4) * 0.3, noise(i, j, 5) * 0.3, noise(i, j, 6)) * rumple
                return (uv, p)
            })
        }
        var faces: [PaperFace] = []
        for j in 0..<rows {
            for i in 0..<cols {
                let a = grid[j][i], b = grid[j + 1][i], c = grid[j + 1][i + 1], d = grid[j][i + 1]
                for tri in (i + j) % 2 == 0 ? [[a, b, c], [a, c, d]] : [[a, b, d], [b, c, d]] {
                    faces.append(PaperFace(uv: tri.map(\.uv), p: tri.map(\.p)))
                }
            }
        }
        return faces
    }

    // MARK: Gấp

    static let foldSteps = 4

    /// Máy bay đang gấp. Mỗi bước là 1 đơn vị: gập hai góc, gập hai mép, gập đôi, bẻ cánh.
    static func plane(_ progress: Double) -> [PaperFace] {
        func done(_ step: Int) -> Double { min(1, max(0, progress - Double(step))) }
        let corners = [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 0)]
        var faces = [PaperFace(uv: corners, p: corners.map(flat))]
        let nose = SIMD3(0, ratio / 2, 0)
        // Dừng trước 180 độ một chút, để các lớp giấy không dính vào nhau.
        for (step, lean, end) in [(0, Double.pi / 4, 176.0), (1, Double.pi / 8, 173.0)] where done(step) > 0 {
            for side in [1.0, -1.0] {
                let along = SIMD3(sin(lean) * side, -cos(lean), 0)
                faces = fold(faces, at: nose, along: along, away: SIMD3(cos(lean) * side, sin(lean), 0), by: done(step) * end)
            }
        }
        // Tách sẵn thân và cánh rồi mới xoay, vì hai nửa đối xứng nhau.
        let keel = 0.085, half = done(2) * 86, wing = done(3) * 80
        if half > 0 {
            for side in [1.0, -1.0] {
                faces = fold(faces, at: SIMD3(keel * side, 0, 0), along: SIMD3(0, -1, 0), away: SIMD3(side, 0, 0), by: -wing)
                faces = fold(faces, at: .zero, along: SIMD3(0, -1, 0), away: SIMD3(side, 0, 0), by: half)
            }
        }
        return faces
    }

    /// Cắt các mảnh theo nếp gấp, rồi xoay phần nằm bên `away` lên phía người xem.
    private static func fold(_ faces: [PaperFace], at o: SIMD3<Double>, along: SIMD3<Double>, away: SIMD3<Double>, by degrees: Double) -> [PaperFace] {
        // Trục quay chọn sao cho góc dương là gập về phía z dương.
        let axis = simd_dot(simd_cross(along, away), SIMD3(0, 0, 1)) > 0 ? along : -along
        let turn = simd_quatd(angle: degrees * .pi / 180, axis: axis)
        return faces.flatMap { face -> [PaperFace] in
            [clip(face, o, -away), clip(face, o, away).map { moved in
                PaperFace(uv: moved.uv, p: moved.p.map { turn.act($0 - o) + o })
            }].compactMap { $0 }
        }
    }

    /// Phần của mảnh giấy nằm về phía `n`.
    private static func clip(_ face: PaperFace, _ o: SIMD3<Double>, _ n: SIMD3<Double>) -> PaperFace? {
        var out = PaperFace(uv: [], p: [])
        for i in face.p.indices {
            let j = (i + 1) % face.p.count
            let a = simd_dot(face.p[i] - o, n), b = simd_dot(face.p[j] - o, n)
            if a >= -1e-9 { out.uv.append(face.uv[i]); out.p.append(face.p[i]) }
            if (a > 1e-9 && b < -1e-9) || (a < -1e-9 && b > 1e-9) {
                let k = a / (a - b)
                out.uv.append(CGPoint(x: face.uv[i].x + (face.uv[j].x - face.uv[i].x) * k, y: face.uv[i].y + (face.uv[j].y - face.uv[i].y) * k))
                out.p.append(mix(face.p[i], face.p[j], t: k))
            }
        }
        guard out.p.count >= 3 else { return nil }
        let area = (1..<out.p.count - 1).reduce(0) { $0 + simd_length(simd_cross(out.p[$1] - out.p[0], out.p[$1 + 1] - out.p[0])) }
        return area > 1e-7 ? out : nil
    }

    private static func mix(_ a: SIMD3<Double>, _ b: SIMD3<Double>, t: Double) -> SIMD3<Double> { a + (b - a) * t }

    // MARK: Hướng nhìn

    /// Từ lúc nhìn thẳng tờ giấy tới lúc nhìn máy bay từ bên hông, mũi về bên phải.
    static func planeTurn(_ progress: Double, pitch: Double = 0) -> simd_quatd {
        let front = simd_quatd(angle: 0, axis: SIMD3(1, 0, 0))
        let tilted = simd_quatd(angle: -0.9, axis: SIMD3(1, 0, 0)) * simd_quatd(angle: -0.5, axis: SIMD3(0, 0, 1))
        if progress <= 2 { return front }
        if progress <= 4 { return simd_slerp(front, tilted, (progress - 2) / 2) }
        return simd_slerp(tilted, flying(pitch: pitch), min(1, progress - 4))
    }

    /// Mũi hướng +x, lưng hướng +y, nhìn chếch từ trên xuống.
    static func flying(pitch: Double) -> simd_quatd {
        let side = simd_quatd(simd_double3x3(columns: (SIMD3(0, 0, 1), SIMD3(1, 0, 0), SIMD3(0, 1, 0))))
        return simd_quatd(angle: 0.5, axis: SIMD3(1, 0, 0)) * simd_quatd(angle: 0.45, axis: SIMD3(0, 1, 0))
            * simd_quatd(angle: pitch, axis: SIMD3(0, 0, 1)) * side
    }
}

/// Hai mặt của tờ giấy, đã chụp thành ảnh.
struct PaperSkin {
    var front: CGImage
    var back: CGImage

    /// Vẽ các mảnh giấy, xa trước gần sau, mỗi mảnh một độ sáng theo hướng nằm của nó.
    func draw(_ faces: [PaperFace], turn: simd_quatd = simd_quatd(angle: 0, axis: SIMD3(1, 0, 0)), center: CGPoint, width: CGFloat,
              in ctx: GraphicsContext) {
        let front = ctx.resolve(Image(decorative: front, scale: 1)), back = ctx.resolve(Image(decorative: back, scale: 1))
        let light = simd_normalize(SIMD3(-0.35, 0.55, 0.75))
        let posed = faces.map { f in (uv: f.uv, p: f.p.map(turn.act)) }
            .sorted { a, b in Self.depth(a.p) < Self.depth(b.p) }
        for f in posed {
            var n = SIMD3<Double>.zero
            for i in 1..<f.p.count - 1 { n += simd_cross(f.p[i] - f.p[0], f.p[i + 1] - f.p[0]) }
            guard simd_length(n) > 1e-9 else { continue }
            n = simd_normalize(n)
            let isFront = n.z > 0
            let screen = f.p.map { CGPoint(x: center.x + $0.x * width, y: center.y - $0.y * width) }
            var path = Path()
            path.addLines(screen)
            path.closeSubpath()
            // Nới mỗi mảnh ra nửa điểm, để không hở kẽ giữa hai mảnh kề nhau.
            let mid = CGPoint(x: screen.reduce(0) { $0 + $1.x } / Double(screen.count), y: screen.reduce(0) { $0 + $1.y } / Double(screen.count))
            var wide = Path()
            wide.addLines(screen.map { q in
                let d = max(hypot(q.x - mid.x, q.y - mid.y), 0.01), k = 1 + 0.7 / d
                return CGPoint(x: mid.x + (q.x - mid.x) * k, y: mid.y + (q.y - mid.y) * k)
            })
            wide.closeSubpath()
            // Mặt sau nhìn từ phía sau nên trái phải đảo nhau.
            if let m = Self.affine(f.uv.map { CGPoint(x: isFront ? $0.x : 1 - $0.x, y: $0.y) }, screen) {
                var inner = ctx
                inner.clip(to: wide)
                inner.concatenate(m)
                inner.draw(isFront ? front : back, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            let glow = simd_dot(isFront ? n : -n, light) - light.z
            ctx.fill(path, with: glow < 0 ? .color(.black.opacity(min(0.5, -glow * 0.55))) : .color(.white.opacity(min(0.5, glow * 0.8))))
            if faces.count < 40 { ctx.stroke(path, with: .color(.black.opacity(0.16)), lineWidth: 0.6) }
        }
    }

    private static func depth(_ p: [SIMD3<Double>]) -> Double { p.reduce(0) { $0 + $1.z } / Double(p.count) }

    /// Phép biến đổi đưa ba điểm đầu của `a` tới `b`.
    private static func affine(_ a: [CGPoint], _ b: [CGPoint]) -> CGAffineTransform? {
        // Chọn góc thứ ba sao cho tam giác không quá dẹt.
        func area(_ k: Int) -> CGFloat { (a[1].x - a[0].x) * (a[k].y - a[0].y) - (a[k].x - a[0].x) * (a[1].y - a[0].y) }
        guard let k = (2..<a.count).max(by: { abs(area($0)) < abs(area($1)) }), abs(area(k)) > 1e-9 else { return nil }
        let from = CGAffineTransform(a: a[1].x - a[0].x, b: a[1].y - a[0].y, c: a[k].x - a[0].x, d: a[k].y - a[0].y, tx: a[0].x, ty: a[0].y)
        let to = CGAffineTransform(a: b[1].x - b[0].x, b: b[1].y - b[0].y, c: b[k].x - b[0].x, d: b[k].y - b[0].y, tx: b[0].x, ty: b[0].y)
        return from.inverted().concatenating(to)
    }
}

/// Mặt sau tờ lịch: giấy trắng, mực mặt trước hằn qua mờ mờ, ngược chiều.
struct SheetBack: View {
    var info: DayInfo
    var design: Design

    var body: some View {
        ZStack {
            PaperBackground(seed: info.day.jdn + 1)
            SheetFace(info: info, design: design)
                .scaleEffect(x: -1)
                .blur(radius: 0.8)
                .opacity(0.09)
        }
        .accessibilityHidden(true)
    }
}

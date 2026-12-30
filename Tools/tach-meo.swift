// Tách các tấm nhiều dáng của bộ Mèo Trăng (SkinArt/meotrang/tam) thành từng hình trong SkinArt/meotrang/goc.
// Chạy ở thư mục dự án: swiftc -O -o /tmp/tach-meo Tools/tach-meo.swift && /tmp/tach-meo
// Sau đó: Tools/lam-skin.sh nhan meotrang
import AppKit
import ImageIO
import UniformTypeIdentifiers

typealias V = SIMD3<Double>
func dist(_ a: V, _ b: V) -> Double { let d = a - b; return (d * d).sum().squareRoot() }

/// Tên hình theo thứ tự trái sang phải, trên xuống dưới; số cột; các điểm nằm trong khoảng nền bị nét vẽ vây kín; ranh giới giữa các cột. Toạ độ đo trên hình rộng 2064.
let sheets: [(file: String, columns: Int, names: [String], holes: [(Int, Int)], splits: [Int])] = [
    ("tam-01", 3, ["trang-0", "trang-1", "trang-2", "trang-3", "trang-4", "hinh-gio"], [], [688, 1376]),
    ("tam-02", 4, ["mon-t2", "mon-t3", "mon-t4", "mon-t5", "mon-t6", "mon-t7", "mon-cn", "hinh-sinhnhat"], [(176, 484), (1561, 463), (905, 1032), (163, 1032)], [540, 1020, 1490]),
    ("tam-03", 3, (1...6).map { "hoa-0\($0)" }, [(1048, 132), (959, 151), (1011, 163), (934, 225), (625, 220), (648, 247), (1676, 269), (1744, 254), (1765, 263), (1816, 280), (1786, 340), (506, 342), (181, 350), (483, 398), (1495, 442), (402, 699), (423, 729), (268, 770), (509, 899), (514, 981), (1153, 782), (1111, 809), (1709, 842)], [765, 1335]),
    ("tam-04", 3, (7...12).map { $0 < 10 ? "hoa-0\($0)" : "hoa-\($0)" }, [(1073, 154), (1009, 162), (988, 196), (874, 217), (891, 267), (1202, 191), (1225, 279), (1166, 293), (842, 367), (874, 391), (916, 438), (1616, 171), (1648, 183), (1682, 193), (1607, 205), (1559, 223), (1748, 230), (1549, 264), (1863, 281), (1843, 311), (1833, 408), (640, 391), (327, 508), (456, 507), (1662, 790), (1753, 806), (1864, 889), (1905, 976), (1848, 993), (1531, 1019), (1496, 1024), (1702, 1024), (1569, 1047), (1626, 1060), (516, 890), (544, 907), (512, 938), (548, 971), (527, 998)], [745, 1355]),
]
/// Màu chung của bé mèo, và vùng dò màu tương ứng trên từng tấm.
let targets: [(near: V, to: V)] = [(V(1, 0.87, 0.47), V(1, 0.878, 0.46)), (V(1, 0.55, 0.52), V(1, 0.545, 0.52)), (V(0.68, 0.89, 0.74), V(0.66, 0.90, 0.74))]

func context(_ p: UnsafeMutableRawPointer, _ w: Int, _ h: Int) -> CGContext {
    CGContext(data: p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

for sheet in sheets {
    let home = "SkinArt/meotrang/"
    guard let src = CGImageSourceCreateWithURL(URL(filePath: home + "tam/\(sheet.file).png") as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("✗ \(sheet.file)"); continue }
    let w = image.width, h = image.height
    var raw = [UInt8](repeating: 255, count: w * h * 4)
    context(&raw, w, h).draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    var px = (0..<w * h).map { V(Double(raw[$0 * 4]), Double(raw[$0 * 4 + 1]), Double(raw[$0 * 4 + 2])) / 255 }
    let white = V(1, 1, 1)

    // Khoảng cách tới điểm có màu gần nhất, để nền không len qua khe nét đứt.
    let gap = 2
    var d = px.map { dist($0, white) < 0.05 ? 99 : 0 }
    for y in 0..<h { for x in 0..<w { let i = y * w + x; if x > 0 { d[i] = min(d[i], d[i - 1] + 1) }; if y > 0 { d[i] = min(d[i], d[i - w] + 1) } } }
    for y in (0..<h).reversed() { for x in (0..<w).reversed() { let i = y * w + x; if x < w - 1 { d[i] = min(d[i], d[i + 1] + 1) }; if y < h - 1 { d[i] = min(d[i], d[i + w] + 1) } } }
    func around(_ i: Int) -> [Int] {
        let x = i % w, y = i / w
        return [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < h - 1 ? i + w : -1].filter { $0 >= 0 }
    }
    var back = [Bool](repeating: false, count: w * h)
    var stack = (0..<w).flatMap { [$0, (h - 1) * w + $0] } + (0..<h).flatMap { [$0 * w, $0 * w + w - 1] }
    let k = Double(w) / 2064
    // Khoảng bị vây kín thì xoá trọn, khỏi chừa khe.
    var holes = sheet.holes.map { Int(Double($0.1) * k) * w + Int(Double($0.0) * k) }
    while let i = holes.popLast() { if !back[i], dist(px[i], white) < 0.09 { back[i] = true; holes += around(i) } }
    while let i = stack.popLast() { if !back[i], d[i] >= gap || (i < w || i >= w * (h - 1) || i % w == 0 || i % w == w - 1) { back[i] = true; stack += around(i) } }
    // Nới lại đúng phần đã chừa.
    var edge = (0..<w * h).filter { back[$0] }
    for _ in 0..<gap + 1 { var next: [Int] = []; for i in edge { for j in around(i) where !back[j] && d[j] > 0 { back[j] = true; next.append(j) } }; edge = next }

    // Kéo ba màu chính về màu chung.
    for t in targets {
        var bins: [SIMD3<Int>: Int] = [:]
        for c in px where dist(c, t.near) < 0.2 { bins[SIMD3(Int(c.x * 255) / 3, Int(c.y * 255) / 3, Int(c.z * 255) / 3), default: 0] += 1 }
        guard let top = bins.max(by: { $0.value < $1.value })?.key else { continue }
        let mode = V(Double(top.x) * 3 + 1, Double(top.y) * 3 + 1, Double(top.z) * 3 + 1) / 255, shift = t.to - mode
        print(sheet.file, "lệch màu", String(format: "%.3f", dist(mode, t.to)))
        for i in px.indices { let far = dist(px[i], mode); if far < 0.2 { px[i] = (px[i] + shift * min(1, (0.2 - far) / 0.1)).clamped(lowerBound: .zero, upperBound: white) } }
    }

    // Viền mềm: chỉ những điểm sát nền mới trong suốt một phần.
    var alpha = back.map { $0 ? 0.0 : 1.0 }
    var rim = Set<Int>()
    for i in 0..<w * h where !back[i] && around(i).contains(where: { back[$0] }) { rim.insert(i) }
    for i in rim { for j in around(i) where !back[j] { rim.insert(j) } }
    for i in rim { let a = min(1, max(0, dist(px[i], white) / 0.45)); alpha[i] = a; if a > 0.02 { px[i] = ((px[i] - white * (1 - a)) / a).clamped(lowerBound: .zero, upperBound: white) } }

    // Tấm 1 vẽ thiếu mũi: thêm một chấm mực nhỏ, nghiêng theo mặt.
    if sheet.file == "tam-01" {
        for (x, y, turn) in [(1120.0, 266.0, -0.36), (288, 848, -0.6), (965, 890, -0.5), (1570, 826, 0.15), (1509, 250, 0)] {
            for dy in -12...12 { for dx in -12...12 {
                let u = Double(dx) * cos(turn) + Double(dy) * sin(turn), v = -Double(dx) * sin(turn) + Double(dy) * cos(turn)
                // Tam giác bo tròn, đáy ở trên.
                let half = 8.0 - max(0, v + 3) * 0.95
                let inside = min(1, max(0, half - abs(u) + 0.5)) * min(1, max(0, 5.5 - abs(v) + 0.5)), i = Int(y * k + Double(dy)) * w + Int(x * k + Double(dx))
                px[i] = px[i] * (1 - inside) + V(0.36, 0.14, 0.32) * inside
            } }
        }
    }

    // Mỗi mảng rời thuộc về ô chứa tâm của nó, nên hình lấn sang ô bên vẫn nguyên.
    let rows = 2, cells = sheet.columns * rows
    var owner = [Int](repeating: -1, count: w * h)
    for start in 0..<w * h where alpha[start] > 0.02 && owner[start] < 0 {
        var part: [Int] = [], s = [start], x0 = w, x1 = 0, y0 = h, y1 = 0
        owner[start] = cells
        while let i = s.popLast() {
            part.append(i); x0 = min(x0, i % w); x1 = max(x1, i % w); y0 = min(y0, i / w); y1 = max(y1, i / w)
            for j in around(i) where alpha[j] > 0.02 && owner[j] < 0 { owner[j] = cells; s.append(j) }
        }
        let cell = min(rows - 1, (y0 + y1) / 2 * rows / h) * sheet.columns + sheet.splits.filter { Double($0) * k < Double(x0 + x1) / 2 }.count
        if part.count > 12 { for i in part { owner[i] = cell } }   // hạt bụi li ti thì bỏ
    }
    for (n, name) in sheet.names.enumerated() {
        var out = [UInt8](repeating: 0, count: w * h * 4), x0 = w, x1 = 0, y0 = h, y1 = 0
        for i in 0..<w * h where owner[i] == n {
            for c in 0..<3 { out[i * 4 + c] = UInt8(px[i][c] * alpha[i] * 255) }
            out[i * 4 + 3] = UInt8(alpha[i] * 255); x0 = min(x0, i % w); x1 = max(x1, i % w); y0 = min(y0, i / w); y1 = max(y1, i / w)
        }
        guard x1 > x0 else { print("✗ \(name) trống"); continue }
        let cut = context(&out, w, h).makeImage()!.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1))!
        let to = CGImageDestinationCreateWithURL(URL(filePath: home + "goc/\(name).png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(to, cut, nil); CGImageDestinationFinalize(to)
        print("✓ \(name) \(cut.width) × \(cut.height)")
    }
}

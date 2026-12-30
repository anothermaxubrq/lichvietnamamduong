// Tách các tấm nhiều dáng của bộ Dê Con (SkinArt/decon/tam) thành từng hình trong SkinArt/decon/goc.
// Chạy ở thư mục dự án: swiftc -O -o /tmp/tach-de Tools/tach-de.swift && /tmp/tach-de
// Sau đó: Tools/lam-skin.sh nhan decon
// Thân dê trắng như nền và nét viền có chỗ hở, nên phải bịt tạm khe hở trước khi xoá nền.
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Pose { var name: String; var box: CGRect; var holes: [(Int, Int)] = []; var keep: ((Int, Int) -> Bool)? }
/// Chia đều một tấm theo các ranh giới cột của từng hàng.
func grid(_ names: [String], _ rows: [[CGFloat]], split: CGFloat = 600, _ size: CGSize = CGSize(width: 2064, height: 1168)) -> [Pose] {
    var left = names[...]
    return rows.enumerated().flatMap { r, cuts -> [Pose] in
        let x = [6] + cuts + [size.width - 6], y0 = r == 0 ? 6 : split, y1 = r == 0 ? split : size.height - 6
        return zip(x, x.dropFirst()).map { Pose(name: left.removeFirst(), box: CGRect(x: $0, y: y0, width: $1 - $0, height: y1 - y0)) }
    }
}
/// Toạ độ đo trên chính tấm hình. `holes` là khoảng nền bị nét vẽ vây kín, `keep` bỏ phần thừa dính vào hình.
let sheets: [(file: String, poses: [Pose])] = [
    ("tam-00", [
        Pose(name: "de-dung", box: CGRect(x: 330, y: 40, width: 360, height: 530), holes: [(540, 490)]),
        Pose(name: "de-gam", box: CGRect(x: 1230, y: 70, width: 610, height: 460), holes: [(1400, 450)]),
        // Núi và lá cờ do app vẽ, nên chỉ lấy con dê.
        Pose(name: "de-leo", box: CGRect(x: 410, y: 605, width: 280, height: 265), holes: [(520, 822)], keep: { x, y in Double(y) < 861 - Double(x - 455) * 0.165 && !(x > 606 && y > 752) }),
        Pose(name: "de-ngoi", box: CGRect(x: 1270, y: 650, width: 450, height: 470)),
    ]),
    // Dáng tên "-" vẽ thừa tay, đã được thay bằng dáng trong tam-05.
    ("tam-01", grid(["an-t2", "an-t3", "an-t4", "an-t5", "an-t6", "an-t7", "an-cn", "hinh-gio"], [[555, 1080, 1615], [530, 1050, 1595]])),
    ("tam-02", grid(["leo-01", "-", "leo-03", "leo-04", "-", "leo-06"], [[690, 1350], [680, 1390]])),
    ("tam-03", grid(["-", "leo-08", "leo-09", "leo-10", "leo-11", "leo-12"], [[780, 1315], [750, 1320]])),
    ("tam-04", grid(["xuan-giaptet", "-", "xuan-tet", "xuan-xuan", "-", "xuan-thu", "xuan-dong", "hinh-sinhnhat"], [[585, 1035, 1628], [610, 1050, 1580]])),
    ("tam-05", grid(["leo-02", "leo-05", "leo-07", "xuan-banhchung", "xuan-ha", "-"], [[740, 1250], [740, 1330]], split: 660)),
]
/// Khe hở rộng nhất của nét viền là hai lần số này, tính bằng điểm ảnh.
let seal = 7

func context(_ p: UnsafeMutableRawPointer, _ w: Int, _ h: Int) -> CGContext {
    CGContext(data: p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// Sửa trên tấm hình trước khi tách. Toạ độ đo trên tấm, trục y hướng xuống.
func repair(_ file: String, _ image: CGImage) -> CGImage {
    guard file == "tam-01" || file == "tam-05" else { return image }
    let w = image.width, h = image.height
    var raw = [UInt8](repeating: 255, count: w * h * 4)
    let c = context(&raw, w, h)
    c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    func shape(_ p: [(Double, Double)], _ from: (Double, Double, Double)) -> CGPath {
        let path = CGMutablePath(); path.addLines(between: p.map { CGPoint(x: from.0 + $0.0 / from.2, y: Double(h) - (from.1 + $0.1 / from.2)) }); return path
    }
    c.setLineCap(.round); c.setLineJoin(.round)
    if file == "tam-01" {
        // Thứ sáu: xoá cái khung sau chòm râu.
        c.setFillColor(.white)
        for p in [[(502, 224), (537, 224), (537, 366), (502, 360)], [(524, 306), (596, 334), (640, 338), (724, 342), (724, 374), (610, 368), (528, 352)]] { c.addPath(shape(p.map { (Double($0.0), Double($0.1)) }, (80, 760, 3))); c.fillPath() }
        return c.makeImage()!
    }
    // Bánh chưng: bỏ vệt bóng, thay dây chữ thập bằng hai lạt dọc và hai lạt ngang.
    let o = (410.0, 880.0, 5.0)
    func at(_ x: Int, _ y: Int) -> (Double, Double) { ((Double(x) - o.0) * o.2, (Double(y) - o.1) * o.2) }
    let face = shape([(272, 300), (560, 238), (885, 172), (968, 755), (740, 806), (640, 835), (480, 835), (362, 850), (330, 640)], o)
    var hooves: [Int: [UInt8]] = [:]
    for y in 885..<1052 { for x in 425..<620 {
        let i = (y * w + x) * 4, (u, v) = at(x, y), r = Double(raw[i]), g = Double(raw[i + 1])
        let isRed = r - g > 40
        if ((265...465).contains(u) && (465...660).contains(v)) || ((860...1045).contains(u) && (355...530).contains(v)) { if !isRed && g < 200 { hooves[i] = Array(raw[i..<i + 4]) } }
        if isRed || (r - g > 12 && g < 245) { for k in 0..<3 { raw[i + k] = 255 } }
        else if face.contains(CGPoint(x: Double(x), y: Double(h - y))) { for k in 0..<3 { raw[i + k] = 255 } }
    } }
    c.setStrokeColor(CGColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 1)); c.setLineWidth(6)
    for p in [[(380.0, 172.0), (560, 124), (720, 100)], [(420, 243), (560, 214), (700, 183)], [(600, 880), (690, 866), (780, 836)]] { c.addPath(shape(p, o)); c.strokePath() }
    c.setStrokeColor(CGColor(red: 1, green: 0.2, blue: 0.18, alpha: 1)); c.setLineWidth(5.6)
    for p in [[(362.0, 182.0), (458, 240), (500, 520), (556, 838)], [(590, 122), (677, 198), (738, 500), (780, 812)], [(270, 478), (560, 414), (930, 362)], [(312, 688), (640, 640), (962, 584)]] { c.addPath(shape(p, o)); c.strokePath() }
    for (i, p) in hooves { for k in 0..<4 { raw[i + k] = p[k] } }
    return c.makeImage()!
}

for sheet in sheets {
    guard let src = CGImageSourceCreateWithURL(URL(filePath: "SkinArt/decon/tam/\(sheet.file).png") as CFURL, nil), let source = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("✗ \(sheet.file)"); continue }
    let image = repair(sheet.file, source)
    for pose in sheet.poses where pose.name != "-" {
        let cut = image.cropping(to: pose.box)!, w = cut.width, h = cut.height, n = w * h
        var raw = [UInt8](repeating: 255, count: n * 4)
        context(&raw, w, h).draw(cut, in: CGRect(x: 0, y: 0, width: w, height: h))
        if let keep = pose.keep { for i in 0..<n where !keep(i % w + Int(pose.box.minX), i / w + Int(pose.box.minY)) { for c in 0..<3 { raw[i * 4 + c] = 255 } } }
        /// Độ đậm so với nền trắng: 0 là nền, 1 là nét mực hay màu đỏ.
        let dark = (0..<n).map { i in 1 - Double(min(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2])) / 255 }
        func around(_ i: Int) -> [Int] { [i % w > 0 ? i - 1 : -1, i % w < w - 1 ? i + 1 : -1, i >= w ? i - w : -1, i < n - w ? i + w : -1].filter { $0 >= 0 } }
        /// Khoảng cách tới nét gần nhất.
        var d = dark.map { $0 > 0.35 ? 0.0 : 999 }
        for i in 0..<n { if i % w > 0 { d[i] = min(d[i], d[i - 1] + 1); if i >= w { d[i] = min(d[i], d[i - w - 1] + 1.41) } }; if i >= w { d[i] = min(d[i], d[i - w] + 1); if i % w < w - 1 { d[i] = min(d[i], d[i - w + 1] + 1.41) } } }
        for i in (0..<n).reversed() { if i % w < w - 1 { d[i] = min(d[i], d[i + 1] + 1); if i < n - w { d[i] = min(d[i], d[i + w + 1] + 1.41) } }; if i < n - w { d[i] = min(d[i], d[i + w] + 1); if i % w > 0 { d[i] = min(d[i], d[i + w - 1] + 1.41) } } }
        var back = [Bool](repeating: false, count: n)
        func flood(_ start: [Int], _ gap: Double) {
            var stack = start, edge: [Int] = []
            while let i = stack.popLast() { if !back[i], d[i] > gap { back[i] = true; edge.append(i); stack += around(i) } }
            for _ in 0..<Int(gap) + 2 { var next: [Int] = []; for i in edge { for j in around(i) where !back[j] && dark[j] < 0.35 { back[j] = true; next.append(j) } }; edge = next }
        }
        flood((0..<w).flatMap { [$0, n - w + $0] } + (0..<h).flatMap { [$0 * w, $0 * w + w - 1] }, Double(seal))
        flood(pose.holes.map { ($0.1 - Int(pose.box.minY)) * w + $0.0 - Int(pose.box.minX) }, 3)
        // Viền mềm: điểm sát nền trong theo độ đậm của nét.
        var out = [UInt8](repeating: 0, count: n * 4), x0 = w, x1 = 0, y0 = h, y1 = 0
        for i in 0..<n where !back[i] {
            let rim = around(i).contains { back[$0] } || around(i).flatMap(around).contains { back[$0] }
            let a = rim ? min(1, dark[i] / 0.85) : 1
            guard a > 0.03 else { continue }
            for c in 0..<3 { let v = Double(raw[i * 4 + c]) / 255; out[i * 4 + c] = UInt8(max(0, min(a, v - (1 - a))) * 255) }
            out[i * 4 + 3] = UInt8(a * 255); x0 = min(x0, i % w); x1 = max(x1, i % w); y0 = min(y0, i / w); y1 = max(y1, i / w)
        }
        let result = context(&out, w, h).makeImage()!.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1))!
        let to = CGImageDestinationCreateWithURL(URL(filePath: "SkinArt/decon/goc/\(pose.name).png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(to, result, nil); CGImageDestinationFinalize(to)
        print("✓ \(pose.name) \(result.width) × \(result.height)")
    }
}

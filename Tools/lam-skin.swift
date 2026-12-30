// Công cụ làm bộ thiết kế, chạy qua Tools/lam-skin.sh:
//   nhan <mã>   tách nền, cắt đúng cỡ, nén hình trong SkinArt/<mã>/goc rồi chép vào App/Skins/<mã>
//   mau <mã>    vẽ hình mẫu có đánh dấu vùng chữ vào SkinArt/<mã>
//   xem <mã>    vẽ thử tờ lịch và widget vào SkinArt/<mã>/xem-thu.png
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct Problem: Error { var text: String }

/// Ảnh RGBA 8 bit, màu chưa nhân với độ trong suốt.
struct Pixels {
    var w: Int, h: Int
    var px: [UInt8]

    init(_ url: URL, maxSide: Int) throws {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: maxSide] as CFDictionary)
        else { throw Problem(text: "không đọc được hình") }
        w = image.width; h = image.height
        px = [UInt8](repeating: 0, count: w * h * 4)
        Pixels.context(&px, w, h).draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 0, to: px.count, by: 4) where px[i + 3] > 0 && px[i + 3] < 255 {
            for c in 0..<3 { px[i + c] = UInt8(min(255, Int(px[i + c]) * 255 / Int(px[i + 3]))) }
        }
    }

    static func context(_ data: UnsafeMutableRawPointer, _ w: Int, _ h: Int) -> CGContext {
        let c = CGContext(data: data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.interpolationQuality = .high
        return c
    }

    var image: CGImage {
        var p = px
        for i in stride(from: 0, to: p.count, by: 4) { for c in 0..<3 { p[i + c] = UInt8(Int(p[i + c]) * Int(p[i + 3]) / 255) } }
        return Pixels.context(&p, w, h).makeImage()!
    }

    var hasAlpha: Bool { stride(from: 3, to: px.count, by: 4).lazy.filter { px[$0] < 128 }.prefix(w * h / 100 + 1).count > w * h / 100 }

    /// Màu nền phẳng ở bốn góc, nil nếu các góc khác màu nhau.
    var flatCorner: SIMD3<Double>? {
        let m = max(4, w / 80)
        let corners = [(0, 0), (w - m, 0), (0, h - m), (w - m, h - m)].map { x0, y0 -> SIMD3<Double> in
            var t = SIMD3<Double>.zero
            for y in y0..<y0 + m { for x in x0..<x0 + m { t += self[x, y] } }
            return t / Double(m * m)
        }
        let mean = corners.reduce(.zero, +) / 4
        return corners.allSatisfy { Pixels.distance($0, mean) < 0.09 } ? mean : nil
    }

    subscript(x: Int, y: Int) -> SIMD3<Double> { let i = (y * w + x) * 4; return SIMD3(Double(px[i]), Double(px[i + 1]), Double(px[i + 2])) / 255 }
    static func distance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { let d = a - b; return (d * d).sum().squareRoot() }

    /// Bỏ màu nền phẳng, giữ viền mềm và gỡ phần màu nền lem vào viền.
    mutating func cutOut(_ key: SIMD3<Double>) {
        let isVivid = key.max() - key.min() > 0.55
        // Nền rực thì bỏ cả những khoảng nằm trong hình; nền nhạt thì chỉ bỏ phần nối với mép, kẻo mất màu trắng trong hình.
        var outside = [Bool](repeating: isVivid, count: w * h)
        if !isVivid {
            var queue = (0..<w).flatMap { [$0, (h - 1) * w + $0] } + (0..<h).flatMap { [$0 * w, $0 * w + w - 1] }
            while let i = queue.popLast() {
                guard !outside[i], Pixels.distance(self[i % w, i / w], key) < 0.35 else { continue }
                outside[i] = true
                let x = i % w, y = i / w
                if x > 0 { queue.append(i - 1) }; if x < w - 1 { queue.append(i + 1) }
                if y > 0 { queue.append(i - w) }; if y < h - 1 { queue.append(i + w) }
            }
        }
        let low = isVivid ? 0.16 : 0.05, high = isVivid ? 0.62 : 0.32
        for i in 0..<w * h where outside[i] {
            let c = self[i % w, i / w]
            let a = min(1, max(0, (Pixels.distance(c, key) - low) / (high - low)))
            let clean = a > 0 ? (c - key * (1 - a)) / a : .zero
            for k in 0..<3 { px[i * 4 + k] = UInt8(min(255, max(0, clean[k] * 255))) }
            px[i * 4 + 3] = UInt8(a * Double(px[i * 4 + 3]))
        }
    }

    /// Phần có hình, bỏ lề trống.
    var bounds: CGRect {
        var x0 = w, x1 = -1, y0 = h, y1 = -1
        for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 24 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        return x1 < 0 ? .zero : CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
}

/// Cỡ điểm ảnh của từng hình nền: gấp ba khung vẽ, tờ lịch thì gấp bốn vì trên Duo mở nó to hơn.
let backdrops: [String: (size: SheetSize, w: Int, h: Int)] = [
    "nen-dung": (.page, 1200, 1704), "nen-vuong": (.large, 1092, 1146), "nen-ngang": (.medium, 1092, 510),
]
/// Ảnh phong cảnh theo tháng, luôn là hình kín.
let photos = ["anh"] + (1...12).map { "anh-" + ($0 < 10 ? "0" : "") + "\($0)" }
let figures = ["de-dung", "de-gam", "de-leo", "de-ngoi", "xuan-tet", "xuan-giaptet", "xuan-banhchung"] + Season.allCases.map { "xuan-" + $0.rawValue } + ["cn", "t2", "t3", "t4", "t5", "t6", "t7"].map { "an-" + $0 } + (1...12).map { "leo-" + ($0 < 10 ? "0" : "") + "\($0)" }
    + ["hinh", "hinh-tet", "hinh-gio", "hinh-sinhnhat"] + (0...4).map { "trang-\($0)" } + ["cn", "t2", "t3", "t4", "t5", "t6", "t7"].map { "mon-" + $0 }
    + (1...12).map { "hoa-" + ($0 < 10 ? "0" : "") + "\($0)" } + Season.allCases.map { "hinh-" + $0.rawValue } + ["cn", "t2", "t3", "t4", "t5", "t6", "t7"].map { "hinh-" + $0 }

func render(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage {
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let c = Pixels.context(&data, w, h)
    draw(c)
    return c.makeImage()!
}

func write(_ image: CGImage, _ url: URL, _ type: UTType, quality: Double = 0.8) throws {
    guard let d = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else { throw Problem(text: "không ghi được \(url.lastPathComponent)") }
    CGImageDestinationAddImage(d, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(d) else { throw Problem(text: "không ghi được \(url.lastPathComponent)") }
}

func importArt(_ from: URL, to: URL) throws {
    let files = try FileManager.default.contentsOfDirectory(at: from, includingPropertiesForKeys: nil)
        .filter { ["png", "jpg", "jpeg", "webp", "heic", "tif", "tiff"].contains($0.pathExtension.lowercased()) }
    for file in files.sorted(by: { $0.path < $1.path }) {
        let name = file.deletingPathExtension().lastPathComponent.lowercased()
        do {
            guard backdrops[name] != nil || figures.contains(name) || photos.contains(name) else { throw Problem(text: "tên lạ, xem lại bảng yêu cầu") }
            var p = try Pixels(file, maxSide: 2400)
            var note = ""
            if min(p.w, p.h) < 900 { note = " (hình nhỏ, in ra có thể hơi mờ)" }
            var isClear = p.hasAlpha && !photos.contains(name)
            if !isClear, !photos.contains(name), let key = p.flatCorner, backdrops[name] == nil || key.max() - key.min() > 0.55 {
                p.cutOut(key)
                isClear = true
            }
            let result: CGImage
            if photos.contains(name) {
                // Giữ cả bề ngang, app tự cắt theo cỡ quanh tâm `focus` khai trong skin.json.
                let image = p.image, h = 1000, w = Int((Double(p.w) / Double(p.h) * 1000).rounded())
                result = render(w, h) { $0.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)) }
            } else if let b = backdrops[name] {
                let image = p.image, box = p.bounds
                result = render(b.w, b.h) { c in
                    if isClear {
                        // Khung viền: bỏ lề rồi kéo cho cách mép giấy đúng 3%.
                        let inset = Double(b.w) * 0.03
                        c.draw(image.cropping(to: box)!, in: CGRect(x: inset, y: inset, width: Double(b.w) - 2 * inset, height: Double(b.h) - 2 * inset))
                    } else {
                        let k = max(Double(b.w) / Double(p.w), Double(b.h) / Double(p.h)), w = Double(p.w) * k, h = Double(p.h) * k
                        c.draw(image, in: CGRect(x: (Double(b.w) - w) / 2, y: (Double(b.h) - h) / 2, width: w, height: h))
                    }
                }
            } else {
                guard isClear else { throw Problem(text: "nền không phẳng một màu nên không tách được") }
                let box = p.bounds
                guard box.width > 20 else { throw Problem(text: "tách nền xong không còn gì, hình trùng màu với nền") }
                let k = min(1, 840 / max(box.width, box.height)), w = Int(box.width * k), h = Int(box.height * k), image = p.image
                result = render(w, h) { $0.draw(image.cropping(to: box)!, in: CGRect(x: 0, y: 0, width: w, height: h)) }
            }
            for ext in ["heic", "jpg", "png"] { try? FileManager.default.removeItem(at: to.appending(path: "\(name).\(ext)")) }
            let out = to.appending(path: name + (isClear || photos.contains(name) ? ".heic" : ".jpg"))
            try write(result, out, out.pathExtension == "heic" ? .heic : .jpeg, quality: photos.contains(name) ? 0.62 : 0.8)
            let kb = (try FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int ?? 0) / 1024
            print("✓ \(file.lastPathComponent) -> \(out.lastPathComponent), \(result.width) × \(result.height), \(kb) KB\(note)")
        } catch let e as Problem { print("✗ \(file.lastPathComponent): \(e.text)") }
    }
}

@MainActor func save(_ view: some View, _ url: URL, scale: CGFloat) throws {
    let r = ImageRenderer(content: view.environment(\.colorScheme, .light))
    r.scale = scale
    guard let image = r.cgImage else { throw Problem(text: "không vẽ được \(url.lastPathComponent)") }
    try write(image, url, .png)
}

func plain(_ d: SolarDay) -> DayInfo { DayInfo(d, sets: [], rituals: Rituals(""), personal: []) }

/// Hình mẫu: vùng chữ tô cam, vùng hình tô xanh, để Max đặt làm lớp dưới khi vẽ.
struct Template: View {
    var skin: Skin
    var size: SheetSize
    var body: some View {
        let c = size.canvas
        ZStack(alignment: .topLeading) {
            Color.white
            if let part = skin.photo(size) { Color.blue.opacity(0.10).frame(width: c.width * part.width, height: c.height * part.height).offset(x: c.width * part.minX, y: c.height * part.minY) }
            SkinFace(skin: skin, info: plain(SolarDay(2027, 12, 28)), size: size).colorMultiply(.black).opacity(0.22)
            ForEach(Array(skin.items(size).enumerated()), id: \.offset) { _, item in
                let color: Color = item.show == .figure ? .blue : .orange
                if item.show != .plate {
                    Rectangle().fill(color.opacity(0.14)).overlay { Rectangle().strokeBorder(color.opacity(0.8), lineWidth: 0.7) }
                        .overlay { if item.show == .figure { Text("HÌNH").font(.system(size: 12, weight: .bold)).foregroundStyle(.blue) } }
                        .frame(width: item.rect.width, height: item.rect.height).offset(x: item.rect.minX, y: item.rect.minY)
                }
            }
            Rectangle().strokeBorder(.red, style: StrokeStyle(lineWidth: 0.8, dash: [4, 3])).padding(c.width * 0.03)
        }
        .frame(width: c.width, height: c.height)
    }
}

@main struct Tool {
    @MainActor static func main() {
        let a = CommandLine.arguments
        let home = URL(filePath: FileManager.default.currentDirectoryPath)
        Skin.showsDrafts = true
        Skin.root = home.appending(path: "App/Skins")
        do {
            guard a.count == 3 else { throw Problem(text: "cách dùng: Tools/lam-skin.sh nhan|mau|xem <mã bộ>") }
            let art = home.appending(path: "SkinArt/\(a[2])")
            if a[1] == "nhan" { return try importArt(art.appending(path: "goc"), to: Skin.root.appending(path: a[2])) }
            guard let skin = Skin.all.first(where: { $0.id == a[2] }) else { throw Problem(text: "không có bộ \(a[2])") }
            try FileManager.default.createDirectory(at: art, withIntermediateDirectories: true)
            if a[1] == "mau" {
                for (name, b) in backdrops {
                    try save(Template(skin: skin, size: b.size), art.appending(path: "mau-\(name).png"), scale: CGFloat(b.w) / b.size.canvas.width)
                }
            } else {
                let days = [SolarDay(2026, 12, 30)] + skin.samples
                func tile(_ design: Design, _ d: SolarDay, _ s: SheetSize) -> some View {
                    SheetTile(info: plain(d), design: design, size: s).frame(width: s.canvas.width, height: s.canvas.height)
                        .background(Color.paperEdge).clipShape(.rect(cornerRadius: 24))
                }
                try save(VStack(alignment: .leading, spacing: 40) { ForEach(Skin.all.filter { $0.id == a[2] }.map(Design.skin)) { design in VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        ForEach(days.prefix(5), id: \.jdn) { d in
                            SheetFace(info: plain(d), design: design).background { SheetPaper(info: plain(d), design: design) }
                                .frame(width: 300, height: 426).clipShape(TornSheet(seed: d.jdn, depth: 5))
                        }
                    }
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 16) { tile(design, days[0], .small); tile(design, days[days.count - 1], .small) }
                        VStack(spacing: 16) { tile(design, days[0], .medium); tile(design, days[min(1, days.count - 1)], .medium) }
                        tile(design, days[min(1, days.count - 1)], .large)
                    }
                } } }.padding(20).background(Color(white: 0.35)), art.appending(path: "xem-thu.png"), scale: 2)
            }
        } catch let e as Problem { print("✗ \(e.text)"); exit(1) } catch { print("✗ \(error)"); exit(1) }
    }
}

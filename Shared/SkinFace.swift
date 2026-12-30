import SwiftUI

/// Mặt in của một bộ bán thêm, xếp theo `skin.json`.
struct SkinFace: View {
    var skin: Skin
    var info: DayInfo
    var size: SheetSize
    var hidesCorner = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { g in
            let canvas = size.canvas
            let u = min(g.size.width / canvas.width, g.size.height / canvas.height)
            // Widget nhỏ không có dòng ghi chú thì hạ phần dưới xuống cho cân.
            let drop: CGFloat = size == .small && (hidesCorner || !SmallNote.isShown(info)) ? 9 : 0
            ZStack(alignment: .topLeading) {
                ForEach(Array(skin.items(size).enumerated()), id: \.offset) { _, item in
                    if !(hidesCorner && (item.isCorner ?? false)) {
                        content(item, u)
                            .frame(width: item.rect.width * u, height: item.rect.height * u, alignment: alignment(item))
                            .modifier(Marked(part: item.part.flatMap(SheetPart.init(name:)) ?? item.show.part))
                            .shadow(color: .black.opacity(item.hasShadow == true ? 0.55 : 0), radius: 2.2 * u, y: 0.6 * u)
                            .offset(x: (item.rect.minX + biteShift(item)) * u, y: (item.rect.minY + (item.rect.minY > 40 && !skin.items(size).contains { $0.show == .bite || $0.show == .mountain } ? drop : 0)) * u)
                    }
                }
            }
            .frame(width: canvas.width * u, height: canvas.height * u, alignment: .topLeading)
            .frame(width: g.size.width, height: g.size.height)
            // Mảng màu tràn mép dừng ở mép tờ giấy; ở widget thì khung widget tự cắt.
            .clipShape(.rect.inset(by: size == .page ? 0 : -40))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }

    @ViewBuilder private func content(_ item: Skin.Item, _ u: CGFloat) -> some View {
        let fontSize = (item.size ?? 12) * u, ink = skin.color(item, info)
        switch item.show {
        case .plate:
            ZStack {
                NotchedFrame(notch: 6 * u).fill(ink)
                NotchedFrame(notch: 5 * u).stroke(skin.paper(info), lineWidth: 0.7 * u).padding(3 * u)
            }
        case .figure:
            if let name = skin.figureNames(info, size).first(where: skin.hasFile),
               let image = skin.image(name, maxPixel: max(item.rect.width, item.rect.height) * u * displayScale) {
                SkinImage(image: image, tint: skin.spec.tintsArt == true ? ink : nil, scale: displayScale).aspectRatio(contentMode: .fit)
                    .scaleEffect(x: name.hasPrefix("trang-") && skin.moonStep(info).isWaning ? -1 : 1)
            }
        // Con dấu nhường chỗ cho dòng nghi lễ.
        case .seal: if info.rituals.isEmpty || hidesCorner { SealMark().fill(ink, style: FillStyle(eoFill: true)) }
        case .strip: Rectangle().fill(ink)
        case .sash: Sash(color: ink)
        case .stamp: Stamp(color: ink)
        case .postmark: Postmark().stroke(ink.opacity(0.5), lineWidth: 1.1 * u)
        case .blob: RoughShape(seed: seed(item), isRound: item.isRound == true, wobble: 1.6 * u).fill(ink)
        case .frame: RoughShape(seed: seed(item) &+ 7, isRound: item.isRound == true, wobble: 1.3 * u, line: (item.size ?? 2.2) * u).fill(ink, style: FillStyle(eoFill: true))
        case .wave: RoughWave(seed: seed(item)).stroke(ink, style: StrokeStyle(lineWidth: (item.size ?? 2) * u, lineCap: .round, lineJoin: .round))
        case .awning: Awning(color: skin.color(item.accent ?? "weekday", info), stripe: skin.color("#FFF9EC", info), ink: ink, u: u)
        case .flower: Flower(seed: seed(item), color: skin.color(item.accent ?? "month", info), ink: ink, u: u)
        case .bite: 
            let at = item.center ?? item.rect.origin
            Bite(center: CGPoint(x: (at.x - item.rect.minX) * u, y: (at.y - item.rect.minY) * u), radius: Bite.radius(item.size ?? 90, weekday: info.day.weekday) * u,
                 inset: (item.gap ?? 8) * u, corner: (item.corner ?? 6) * u, color: skin.color(item.accent ?? "ink", info), ink: ink, u: u)
        case .redPaper: RedPaper(color: skin.color(item.accent ?? "ink", info), ink: ink, u: u)
        case .mountain:
            let tall = item.size ?? 60
            Mountain(month: skin.climbStep(info), ink: ink, paper: skin.paper(info), flag: skin.color(item.accent ?? "ink", info), u: u, goatHeight: tall, hasFlag: info.lunar.month < 12 || !skin.hasFile("leo-12")) {
                if let name = skin.figureNames(info, size).first(where: skin.hasFile), let image = skin.image(name, maxPixel: tall * 1.1 * u * displayScale) {
                    SkinImage(image: image, tint: nil, scale: displayScale).aspectRatio(contentMode: .fit)
                }
            }
        case .rule: Rectangle().fill(ink.opacity(0.45))
        case .week: WeekStrip(info: info, skin: skin, u: u)
        case .pillars: Pillars(info: info, skin: skin, fontSize: fontSize, color: ink)
        case .almanac: Almanac(info: info, skin: skin, fontSize: fontSize, isLong: item.rect.height > 48).foregroundStyle(ink)
        case .poster: Poster(rows: item.rows ?? [], info: info, skin: skin, color: ink, gap: (item.gap ?? 10) * u, isEven: item.isEven == true)
        case .dots: Dots(info: info, columns: item.columns ?? 10, color: ink, accent: skin.color(item.accent ?? "weekday", info))
        case .text:
            Text(info.fill(item.text ?? "")).font(skin.font(fontSize, weight(item, .bold))).foregroundStyle(ink)
                .lineSpacing(-fontSize * 0.08).minimumScaleFactor(0.6)
                .multilineTextAlignment(item.align == "leading" ? .leading : item.align == "trailing" ? .trailing : .center)
        case .moon: MoonMark(info: info, size: item.rect.height * u)
        case .rituals:
            if !hidesCorner { RitualMark(info: info, fontSize: fontSize, design: .skin(skin), showsText: size == .page, isRow: true).foregroundStyle(ink) }
        case .note where size == .small:
            if !hidesCorner { SmallNote(info: info, design: .skin(skin), fontSize: fontSize).foregroundStyle(ink) }
        case .note:
            NoteLine(info: info, design: .skin(skin), isYesterday: hidesCorner, fontSize: fontSize,
                     alignment: item.align == "leading" ? .leading : .center, showsBoth: size == .page)
                .foregroundStyle(ink)
        case .day:
            let points = (info.number.count == 1 ? item.sizeSingle ?? item.size ?? 100 : item.size ?? 100) * u
            if item.isRough == true, let font = skin.ctFont(points, .black) {
                MarkerText(text: info.number, font: font, color: ink)
            } else {
            Text(info.number).font(skin.font(points, weight(item, .black))).kerning(-points * 0.025).lineLimit(1).fixedSize()
                .frame(height: points * 0.72)
                .background {
                    if let accent = item.accent {
                        Text(info.number).font(skin.font(points, weight(item, .black))).kerning(-points * 0.025).lineLimit(1).fixedSize()
                            .foregroundStyle(skin.color(accent, info)).offset(x: -points * 0.035, y: points * 0.035)
                    }
                }
                .modifier(Outlined(color: ink, edge: item.outline.map { skin.color($0, info) }, width: points * 0.028))
            }
        default:
            let color = ink
            let font = skin.font(fontSize, weight(item, .bold))
            if item.isVertical == true {
                let words = item.show.text(info).split(separator: " ").map(String.init)
                VStack(spacing: 0) {
                    ForEach(words.indices, id: \.self) { Text(words[$0]).frame(maxHeight: .infinity) }
                }
                .font(font).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(color)
                .padding(.vertical, 9 * u).padding(.horizontal, 2 * u)
            } else {
                Text(item.isUppercase == true ? item.show.text(info).uppercased() : item.show.text(info)).font(font).italic(item.isItalic == true).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(color)
            }
        }
    }

    /// Hình đứng cạnh vết cắn thì mép phải của nó chạm đúng mép vết cắn hôm nay.
    private func biteShift(_ item: Skin.Item) -> CGFloat {
        guard item.isByBite == true, let bite = skin.items(size).first(where: { $0.show == .bite }), let at = bite.center else { return 0 }
        return at.x - Bite.radius(bite.size ?? 90, weekday: info.day.weekday) - 3 - item.rect.maxX
    }

    private func seed(_ item: Skin.Item) -> Int { Int(item.box[0] * 3 + item.box[1] * 7 + item.box[2]) }

    private func weight(_ item: Skin.Item, _ usual: Font.Weight) -> Font.Weight {
        switch item.weight {
        case "black": .black
        case "bold": .bold
        case "regular": .regular
        case "light": .light
        default: usual
        }
    }

    private func alignment(_ item: Skin.Item) -> Alignment {
        switch item.align {
        case "leading": .leading
        case "trailing": .trailing
        case "bottomTrailing": .bottomTrailing
        case "bottom": .bottom
        default: .center
        }
    }
}

/// Ảnh phong cảnh của tháng, tràn ra mép giấy.
struct SkinPhoto: View {
    var skin: Skin
    var info: DayInfo
    var size: SheetSize
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { g in
            if let part = skin.photo(size), let name = skin.photoName(info) {
                let w = g.size.width * part.width, h = g.size.height * part.height
                // Ảnh ngang 16:9 phủ kín khung thì cạnh dài nhất của nó là chừng này.
                if let image = skin.image(name, maxPixel: max(w, h * 1.78) * displayScale) {
                    let k = max(w / CGFloat(image.width), h / CGFloat(image.height)), full = CGFloat(image.width) * k
                    let shade = skin.spec.shade?[name] ?? 0.5
                    let veil = skin.spec.veil.map { $0[0] > 0 ? [max($0[0], shade)] + $0.dropFirst() : $0 } ?? [shade, shade > 0.5 ? 0.42 : 0.32, size == .small ? 0.42 : 0.12, 0.66]
                    let left = min(max(full * (skin.spec.focus?[name] ?? 0.5) - w / 2, 0), full - w)
                    Image(decorative: image, scale: displayScale).resizable()
                        .frame(width: full, height: CGFloat(image.height) * k)
                        .offset(x: -left)
                        .frame(width: w, height: h, alignment: .leading)
                        .overlay {
                            // Trời sáng thì chữ trắng phía trên khó đọc, nên tối đi một chút ở mép.
                            LinearGradient(stops: [.init(color: .black.opacity(veil[0]), location: 0), .init(color: .black.opacity(veil[0] * (shade > 0.5 ? 0.8 : 0.5)), location: veil[1] / 2), .init(color: .clear, location: veil[1]),
                                                   .init(color: .clear, location: veil[3]), .init(color: .black.opacity(veil[2]), location: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        }
                        .clipped()
                        .background {
                            if skin.spec.isFramed == true {
                                Rectangle().fill(.white).padding(-g.size.width * 0.013).shadow(color: .black.opacity(0.32), radius: 2, y: 1)
                            }
                        }
                        .offset(x: g.size.width * part.minX, y: g.size.height * part.minY)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Viền sáng quanh số ngày, rồi một bóng nhẹ, để số nổi trên ảnh sáng lẫn ảnh tối.
private struct Outlined: ViewModifier {
    var color: Color
    var edge: Color?
    var width: CGFloat

    func body(content: Content) -> some View {
        if let edge {
            ZStack {
                ZStack {
                    ForEach(0..<48, id: \.self) { i in
                        let a = Double(i) / 48 * 2 * .pi
                        content.foregroundStyle(edge).offset(x: cos(a) * width, y: sin(a) * width)
                    }
                }
                .compositingGroup()
                .shadow(color: .black.opacity(0.45), radius: width * 1.6, y: width * 0.6)
                content.foregroundStyle(color)
            }
        } else {
            content.foregroundStyle(color)
        }
    }
}

/// Khối chữ xếp dòng như áp phích. Vẽ bằng đường nét chữ để các dòng thẳng mép và dấu tiếng Việt không chạm nhau.
private struct Poster: View {
    var rows: [Skin.Row]
    var info: DayInfo
    var skin: Skin
    var color: Color
    var gap: CGFloat
    var isEven: Bool

    var body: some View {
        Canvas { ctx, size in
            // Mỗi dòng tính ở cỡ 100, trục y hướng lên.
            let lines: [(path: CGPath, box: CGRect, row: Skin.Row)] = rows.compactMap { row in
                guard let path = outline(info.fill(row.text)) else { return nil }
                return (path, path.boundingBoxOfPath, row)
            }
            guard !lines.isEmpty else { return }
            let widest = lines.map(\.box.width).max() ?? 1
            func scales(_ limit: CGFloat) -> [CGFloat] { lines.map { min(size.width / (isEven ? widest : $0.box.width), limit) } }
            func height(_ k: [CGFloat]) -> CGFloat { zip(lines, k).reduce(gap * CGFloat(lines.count - 1)) { $0 + $1.0.box.height * $1.1 } }
            // Cao quá khung thì hạ dòng to nhất trước, dòng nhỏ vẫn đầy bề ngang.
            var low: CGFloat = 0, high: CGFloat = size.height / 40
            for _ in 0..<24 { let mid = (low + high) / 2; if height(scales(mid)) <= size.height { low = mid } else { high = mid } }
            var y: CGFloat = 0
            for (line, k) in zip(lines, scales(low)) {
                let x = line.row.align == "trailing" ? size.width - line.box.width * k : 0
                let place = CGAffineTransform(a: k, b: 0, c: 0, d: -k, tx: x - line.box.minX * k, ty: y + line.box.maxY * k)
                ctx.fill(Path(line.path).applying(place), with: .color(line.row.color.map { skin.color($0, info) } ?? color))
                y += line.box.height * k + gap
            }
        }
    }

    private func outline(_ text: String) -> CGPath? {
        guard let font = skin.ctFont(100, .black), !text.isEmpty else { return nil }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
        let all = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let n = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: n), at = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &at)
            for i in 0..<n {
                if let p = CTFontCreatePathForGlyph(font, glyphs[i], nil) { all.addPath(p, transform: CGAffineTransform(translationX: at[i].x, y: at[i].y)) }
            }
        }
        return all.isEmpty ? nil : all
    }
}

/// Tháng âm bằng chấm tròn: mỗi chấm là một ngày, đã qua thì tô kín, hôm nay có màu, chưa tới thì nhạt.
private struct Dots: View {
    var info: DayInfo
    var columns: Int
    var color: Color
    var accent: Color

    var body: some View {
        Canvas { ctx, size in
            let today = info.lunar.day, last = AmLich.lunar(info.day + (30 - today)).day == 30 ? 30 : 29
            let rows = Int((30 / Double(columns)).rounded(.up))
            let d = min(size.width / CGFloat(columns), size.height / CGFloat(rows)) * 0.86
            // Chấm đầu và chấm cuối chạm đúng hai mép khối.
            let dx = (size.width - d) / CGFloat(columns - 1), dy = rows > 1 ? (size.height - d) / CGFloat(rows - 1) : 0
            for i in 0..<last {
                let box = CGRect(x: CGFloat(i % columns) * dx, y: CGFloat(i / columns) * dy, width: d, height: d)
                ctx.fill(Path(ellipseIn: box), with: .color(i + 1 == today ? accent : color.opacity(i + 1 < today ? 1 : 0.16)))
            }
        }
    }
}

extension DayInfo {
    /// Điền vào chỗ trống trong chữ của skin. Chữ trong ngoặc viết hoa thì kết quả viết hoa.
    func fill(_ text: String) -> String {
        guard text.contains("{") else { return text }
        let words = ["thứ": weekday, "ngày": number, "tháng": "\(day.ymd.month)", "năm": "\(day.ymd.year)",
                     "ngày âm": "\(lunar.day)", "tháng âm": "\(lunar.month)" + (lunar.isLeap ? " nhuận" : ""),
                     "can chi ngày": canChiDay, "can chi tháng": canChiMonth, "can chi năm": canChiYear, "tiết": term, "tới tết": springLine]
        return words.reduce(text) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value).replacingOccurrences(of: "{\($1.key.uppercased())}", with: $1.value.uppercased()) }
    }
}

/// Con tem răng cưa, ngày âm in ở giữa.
private struct Stamp: View {
    var color: Color
    var body: some View {
        Canvas { ctx, size in
            let r = size.width * 0.045, across = 7, down = Int((Double(across) * size.height / size.width).rounded())
            var bites = Path()
            func bite(_ x: Double, _ y: Double) { bites.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
            for i in 0...across { let x = size.width * Double(i) / Double(across); bite(x, 0); bite(x, size.height) }
            for i in 1..<down { let y = size.height * Double(i) / Double(down); bite(0, y); bite(size.width, y) }
            ctx.fill(Path(CGRect(origin: .zero, size: size)).subtracting(bites), with: .color(.white))
            ctx.fill(Path(CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.1, dy: size.width * 0.1)), with: .color(color))
        }
        .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
    }
}

/// Dấu bưu điện: hai vòng tròn và mấy đường sóng.
private struct Postmark: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let d = r.height
            p.addEllipse(in: CGRect(x: r.minX, y: r.minY, width: d, height: d))
            p.addEllipse(in: CGRect(x: r.minX, y: r.minY, width: d, height: d).insetBy(dx: d * 0.16, dy: d * 0.16))
            let start = r.minX + d * 1.04, step = (r.maxX - start) / 6
            for i in 0..<4 {
                let y = r.minY + d * (0.26 + 0.16 * Double(i))
                p.move(to: CGPoint(x: start, y: y))
                for k in 0..<3 {
                    let x = start + Double(k * 2) * step
                    p.addCurve(to: CGPoint(x: x + 2 * step, y: y), control1: CGPoint(x: x + step * 0.7, y: y - d * 0.09), control2: CGPoint(x: x + step * 1.3, y: y + d * 0.09))
                }
            }
        }
    }
}

/// Dải ruy băng gấp hai đầu.
private struct Sash: View {
    var color: Color
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, tail = h * 1.05, drop = h * 0.2
            for side in [false, true] {
                var c = ctx
                if side { c.translateBy(x: w, y: 0); c.scaleBy(x: -1, y: 1) }
                let back = Path { p in
                    p.move(to: CGPoint(x: 0, y: drop))
                    p.addLine(to: CGPoint(x: tail * 1.5, y: drop)); p.addLine(to: CGPoint(x: tail * 1.5, y: h)); p.addLine(to: CGPoint(x: 0, y: h))
                    p.addLine(to: CGPoint(x: h * 0.38, y: (h + drop) / 2)); p.closeSubpath()
                }
                c.fill(back, with: .color(color))
                c.fill(back, with: .color(.black.opacity(0.22)))
                c.fill(Path { p in
                    p.move(to: CGPoint(x: tail, y: h - drop)); p.addLine(to: CGPoint(x: tail * 1.5, y: h - drop)); p.addLine(to: CGPoint(x: tail * 1.5, y: h)); p.closeSubpath()
                }, with: .color(.black.opacity(0.45)))
            }
            ctx.fill(Path(CGRect(x: tail, y: 0, width: w - 2 * tail, height: h - drop)), with: .color(color))
        }
    }
}

/// Năm, tháng, ngày, giờ can chi.
private struct Pillars: View {
    var info: DayInfo
    var skin: Skin
    var fontSize: CGFloat
    var color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach([("sparkles", "Năm " + info.canChiYear), ("moon.fill", "Tháng " + info.canChiMonth), ("sun.max.fill", "Ngày " + info.canChiDay), ("clock.fill", "Giờ " + info.canChiFirstHour)], id: \.0) { icon, text in
                HStack(spacing: fontSize * 0.45) {
                    Image(systemName: icon).font(.system(size: fontSize * 0.72, weight: .bold)).foregroundStyle(skin.paper(info))
                        .frame(width: fontSize * 1.45, height: fontSize * 1.45).background(skin.ink(info), in: .circle)
                    Text(text).font(skin.font(fontSize, .bold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxHeight: .infinity)
            }
        }
    }
}

/// Giờ hoàng đạo, hành, sao, trực và tiết khí.
private struct Almanac: View {
    var info: DayInfo
    var skin: Skin
    var fontSize: CGFloat
    var isLong: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: fontSize * 0.22) {
            Text("Giờ hoàng đạo").font(skin.font(fontSize, .black)).foregroundStyle(skin.ink(info))
            Text(info.goodHours.joined(separator: ", ")).lineLimit(2)
            if isLong {
                Text("Hành \(info.element), sao \(info.star), trực \(info.officer)").lineLimit(2)
                Text("Tiết \(info.term)").lineLimit(1)
            }
        }
        .font(skin.font(fontSize, .semibold))
        .multilineTextAlignment(.leading).minimumScaleFactor(0.7)
    }
}

/// Các ngày kế bên: ngày dương trên, ngày âm dưới, hôm nay được tô kín.
private struct WeekStrip: View {
    var info: DayInfo
    var skin: Skin
    var u: CGFloat
    var body: some View {
        HStack(spacing: 2.5 * u) {
            ForEach(-3..<7, id: \.self) { i in
                let day = info.day + i, lunar = AmLich.lunar(day), color = Color.inks[day.weekday]
                VStack(spacing: 0) {
                    Text("\(day.ymd.day)").font(skin.font(9 * u, .black)).foregroundStyle(i == 0 ? skin.paper(info) : color)
                    Text(lunar.day == 1 ? "1/\(lunar.month)" : "\(lunar.day)").font(skin.font(6.5 * u, .bold)).foregroundStyle(i == 0 ? skin.paper(info) : .black.opacity(0.6))
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { RoundedRectangle(cornerRadius: 3 * u).fill(i == 0 ? skin.ink(info) : color.opacity(0.1)) }
            }
        }
    }
}

/// Lớp hình dưới chữ: nền của mặt trước.
struct SkinBackdrop: View {
    var skin: Skin
    var name: String
    var ink: Color
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { g in
            if let image = skin.image(name, maxPixel: max(g.size.width, g.size.height) * displayScale) {
                SkinImage(image: image, tint: skin.spec.tintsArt == true ? ink : nil, scale: displayScale)
                    // Khung trong suốt thì kéo cho vừa để viền không bị cắt, hình kín thì cắt bớt để khỏi méo.
                    .aspectRatio(skin.isOpaque(name) ? CGFloat(image.width) / CGFloat(image.height) : g.size.width / max(1, g.size.height), contentMode: .fill)
                    .frame(width: g.size.width, height: g.size.height).clipped()
            }
        }
        .accessibilityHidden(true)
    }
}

private struct SkinImage: View {
    var image: CGImage
    var tint: Color?
    var scale: CGFloat
    var body: some View {
        Image(decorative: image, scale: scale).renderingMode(tint == nil ? .original : .template).resizable().foregroundStyle(tint ?? .clear)
    }
}

private struct Marked: ViewModifier {
    var part: SheetPart?
    func body(content: Content) -> some View {
        if let part { content.part(part) } else { content }
    }
}

extension Skin.Item.Kind {
    /// Phần này ứng với mục nào trong hướng dẫn đọc.
    var part: SheetPart? {
        switch self {
        case .day: .day
        case .weekday, .weekdayShort: .weekday
        case .month, .monthShort, .monthYear: .month
        case .lunarDate, .lunarDay: .lunar
        case .moon: .moon
        case .canChi, .canChiDay, .pillars: .canChi
        case .almanac: .almanac
        case .week: .week
        case .note: .note
        default: nil
        }
    }

    fileprivate func text(_ info: DayInfo) -> String {
        switch self {
        case .weekday: info.weekday
        case .weekdayShort: info.weekdayShort
        case .month: info.month
        case .monthShort: "Th. \(info.day.ymd.month)"
        case .year: info.year
        case .monthYear: "Tháng \(info.day.ymd.month), \(info.year)"
        case .lunarDate: info.lunarDate
        case .lunarDay: "\(info.lunar.day)"
        case .lunarMonth: info.lunarMonthSized
        case .weekdayEnglish: info.weekdayEnglish
        case .wish: ["Vạn sự như ý", "An khang thịnh vượng", "Phúc lộc đầy nhà", "Sức khỏe dồi dào", "Gia đạo bình an", "Mưa thuận gió hòa", "Vui trọn từng ngày"][info.day.weekday]
        case .canChiDay: "Ngày \(info.canChiDay)"
        case .canChiYear: "Năm \(info.canChiYear)"
        case .canChi: "Ngày \(info.canChiDay) năm \(info.canChiYear)"
        default: ""
        }
    }
}

/// Khung bốn góc khuyết.
struct NotchedFrame: Shape {
    var notch: CGFloat
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX + notch, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - notch, y: r.minY))
            p.addArc(center: CGPoint(x: r.maxX, y: r.minY), radius: notch, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - notch))
            p.addArc(center: CGPoint(x: r.maxX, y: r.maxY), radius: notch, startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
            p.addLine(to: CGPoint(x: r.minX + notch, y: r.maxY))
            p.addArc(center: CGPoint(x: r.minX, y: r.maxY), radius: notch, startAngle: .degrees(0), endAngle: .degrees(270), clockwise: true)
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + notch))
            p.addArc(center: CGPoint(x: r.minX, y: r.minY), radius: notch, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
            p.closeSubpath()
        }
    }
}

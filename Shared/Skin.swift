import CoreText
import ImageIO
import SwiftUI

/// Một bộ thiết kế bán thêm: thư mục `App/Skins/<mã>` gồm `skin.json` và vài tấm hình.
/// Thêm bộ mới là thêm một thư mục, không phải sửa code. Hướng dẫn nằm ở `SkinArt/`.
struct Skin: Hashable {
    /// Mã bộ, cũng là tên thư mục. Mua là mua cả bộ.
    let id: String
    /// Mã biến thể trong bộ, biến thể đầu để trống. Đã phát hành thì không đổi, vì máy người dùng nhớ mã này.
    var variant = ""
    let spec: Spec

    var rawValue: String { variant.isEmpty ? id : "\(id).\(variant)" }

    static func == (a: Self, b: Self) -> Bool { a.id == b.id && a.variant == b.variant }
    func hash(into h: inout Hasher) { h.combine(id); h.combine(variant) }

    struct Spec: Decodable {
        var name: String
        /// Tên của biến thể. Các biến thể khai ở `variants`, mỗi cái chỉ ghi những mục khác với phần chung.
        var look: String?
        /// Mã bán trên App Store. Đã lên App Store thì không đổi được nữa.
        var productID: String
        var order: Int?
        var tagline: String
        /// Vài ngày để xem thử, dạng "2027-02-06".
        var samples: [String]?
        /// Màu giấy, mực, và màu của bộ này khi nằm trên giấy ngà. "weekday" là đổi theo thứ, còn lại là mã "#RRGGBB".
        var paper: String?
        var ink: String?
        var tone: String?
        /// Ba ngày Tết thì giấy luôn đỏ.
        var redOnTet: Bool?
        /// Hình chỉ có một màu thì nhuộm theo mực.
        var tintsArt: Bool?
        /// Ảnh tràn viền theo tháng dương (`anh-01` … `anh-12`, thiếu thì dùng `anh`): trái, trên, rộng, cao, tính theo phần của tờ giấy.
        var photo: [String: [Double]]?
        /// Tâm cắt theo bề ngang của từng ảnh, 0 là mép trái, 1 là mép phải; không khai thì cắt giữa.
        var focus: [String: Double]?
        /// Màu theo tháng dương, dùng khi màu ghi là "month".
        var months: [String]?
        /// Lớp tối trên ảnh: độ tối mép trên, hết ở đâu, độ tối mép dưới, bắt đầu từ đâu. Không khai thì theo mặc định.
        var veil: [Double]?
        /// Ảnh dán trên giấy: có viền trắng và bóng nhẹ.
        var isFramed: Bool?
        /// Độ tối ở mép trên của từng ảnh, cho ảnh có cành lá rối sau tên tháng; không khai thì 0.5.
        var shade: [String: Double]?
        /// Hình đổi theo gì: "moon" (trang-0 … trang-4, từ không trăng tới tròn), "weekday" (mon-cn, mon-t2 …), "month" (hoa-01 … hoa-12). Thiếu hình nào thì dùng `hinh`.
        var figures: String?
        /// Bộ còn đang làm: chỉ hiện ở bản chạy thử trên máy phát triển, bản bán không có.
        var isDraft: Bool?
        /// "serif", "sans" hoặc "rounded"; hoặc tên file font đặt trong thư mục.
        var font: String?
        /// Font riêng của bộ, theo độ đậm: "black" cho chữ lớn, "bold" và "regular" cho chữ nhỏ. Tên file trong thư mục.
        var fonts: [String: String]?
        /// Ghi công người làm font hay hình, kèm giấy phép.
        var credit: Credit?
        /// Bảy màu từ Chủ nhật tới thứ Bảy, thay cho màu mực theo thứ của app.
        var weekdays: [String]?
        /// Giấy in phẳng một màu, không ửng sáng ở giữa.
        var isFlat: Bool?
        /// Dải tên lễ: "ribbon", "box" hoặc "pill".
        var band: String?
        /// Màu của dải tên lễ; bỏ trống thì theo màu mực.
        var bandColor: String?
        /// Vị trí chữ của từng cỡ. Cỡ nào không ghi thì lấy ở `chung/skin.json`.
        var layout: [String: [Item]]?
    }

    struct Credit: Decodable {
        var text: String
        var link: String
        /// File giấy phép trong thư mục.
        var license: String
    }

    /// Một dòng của khối chữ áp phích.
    struct Row: Decodable {
        var text: String
        var align: String?
        var color: String?
    }

    /// Một phần trên tờ lịch, đặt trong khung vẽ của cỡ đó (`SheetSize.canvas`).
    struct Item: Decodable {
        enum Kind: String, Decodable {
            case plate, figure, seal, moon, rituals, note, strip, sash, stamp, postmark, rule, week, pillars, almanac, text, poster, dots
            /// Nét vẽ tay: mảng màu, khung mực, gợn sóng, mái hiên, bông hoa.
            case blob, frame, wave, awning, flower
            /// Nét bút lông: vết cắn lớn dần trong tuần, núi mười hai bậc, tờ giấy đỏ.
            case bite, mountain, redPaper
            case day, weekday, weekdayShort, month, monthShort, year, monthYear, weekdayEnglish, wish, lunarDate, lunarDay, lunarMonth, canChiDay, canChiYear, canChi
        }
        var show: Kind
        /// Trái, trên, rộng, cao.
        var box: [Double]
        var size: Double?
        /// Cỡ chữ khi ngày chỉ có một chữ số.
        var sizeSingle: Double?
        var weight: String?
        /// "ink" (mặc định), "paper" cho chữ nằm trên nền mực, hoặc mã "#RRGGBB".
        var color: String?
        var align: String?
        /// Mỗi tiếng một dòng, như câu đối.
        var isVertical: Bool?
        var isUppercase: Bool?
        var isItalic: Bool?
        /// Viền quanh số ngày và bóng dưới chữ, để đọc được trên mọi tấm ảnh.
        var outline: String?
        var hasShadow: Bool?
        /// Nằm ở góc trên bên phải, nhường chỗ cho nhãn "Hôm qua".
        var isCorner: Bool?
        /// Chữ của "text", với các chỗ điền như {ngày} (xem `DayInfo.fill`).
        var text: String?
        /// Các dòng của "poster": mỗi dòng giãn cho đầy bề ngang, hoặc `isEven` thì cùng một cỡ.
        var rows: [Row]?
        var isEven: Bool?
        /// Khoảng hở giữa hai dòng áp phích.
        var gap: Double?
        /// Mảng màu và khung mực hình tròn thay vì hình hộp.
        var isRound: Bool?
        /// Số ngày viết bằng bút lông, mép sần.
        var isRough: Bool?
        /// Hình đứng sát vết cắn, vết cắn to ra thì hình lùi lại.
        var isByBite: Bool?
        /// Tâm vết cắn theo toạ độ khung vẽ, và bán kính bốn góc tờ giấy. `size` là bán kính vết cắn lúc to nhất, `gap` là lề nền đỏ.
        var at: [Double]?
        var corner: Double?
        var center: CGPoint? { at.map { CGPoint(x: $0[0], y: $0[1]) } }
        /// Số cột của "dots", và màu của chấm hôm nay. Ở số ngày, `accent` là lớp màu in lệch dưới chữ.
        var columns: Int?
        var accent: String?
        /// Phần này là mục nào trong hướng dẫn đọc.
        var part: String?

        var rect: CGRect { CGRect(x: box[0], y: box[1], width: box[2], height: box[3]) }
    }

    // MARK: Tìm trong máy

    /// Hình chỉ chép một lần trong app; widget nằm ở `LichViet.app/PlugIns/…` nên đọc ngược ra.
    nonisolated(unsafe) static var root: URL = {
        var app = Bundle.main.bundleURL
        if app.pathExtension == "appex" { app = app.deletingLastPathComponent().deletingLastPathComponent() }
        let folder = app.appending(path: "Skins")
        #if DEBUG
        // Bài kiểm thử không nằm trong app nên đọc thẳng từ mã nguồn.
        if !FileManager.default.fileExists(atPath: folder.path) {
            return URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "App/Skins")
        }
        #endif
        return folder
    }()

    /// Mọi bộ, mỗi bộ gồm các biến thể theo thứ tự.
    static let sets: [[Skin]] = {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders.compactMap { folder in
            let id = folder.lastPathComponent
            guard id != "chung" else { return nil }
            let found = read(folder).map { Skin(id: id, variant: $0.variant, spec: $0.spec) }
            return found.isEmpty || (found[0].spec.isDraft == true && !showsDrafts) ? nil : found
        }
        .sorted { ($0[0].spec.order ?? 99, $0[0].id) < ($1[0].spec.order ?? 99, $1[0].id) }
    }()

    #if DEBUG
    nonisolated(unsafe) static var showsDrafts = true
    #else
    nonisolated(unsafe) static var showsDrafts = false
    #endif

    static let all: [Skin] = sets.flatMap { $0 }

    private static let common = read(root.appending(path: "chung")).first?.spec.layout ?? [:]

    private static func read(_ folder: URL) -> [(variant: String, spec: Spec)] {
        guard let data = try? Data(contentsOf: folder.appending(path: "skin.json")) else { return [] }
        do {
            guard let shared = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
            return try (shared["variants"] as? [[String: Any]] ?? [[:]]).map { own in
                let merged = try JSONSerialization.data(withJSONObject: shared.merging(own) { $1 })
                return (own["id"] as? String ?? "", try JSONDecoder().decode(Spec.self, from: merged))
            }
        } catch {
            assertionFailure("\(folder.lastPathComponent)/skin.json: \(error)")
            return []
        }
    }

    func items(_ size: SheetSize) -> [Item] { spec.layout?[size.rawValue] ?? Self.common[size.rawValue] ?? [] }

    var samples: [SolarDay] {
        (spec.samples ?? []).compactMap { text in
            let p = text.split(separator: "-").compactMap { Int($0) }
            return p.count == 3 ? SolarDay(p[0], p[1], p[2]) : nil
        }
    }

    // MARK: Màu và chữ

    func ink(_ info: DayInfo) -> Color { color(spec.ink ?? "weekday", info) }
    func paper(_ info: DayInfo) -> Color { spec.paper.map { color($0, info) } ?? .paper }
    func tone(_ info: DayInfo) -> Color { color(spec.tone ?? (spec.paper == "weekday" ? "weekday" : spec.ink ?? "weekday"), info) }

    func color(_ item: Item, _ info: DayInfo) -> Color {
        switch item.color ?? "ink" {
        case "ink": ink(info)
        case "paper": paper(info)
        case let hex: color(hex, info)
        }
    }

    func color(_ text: String, _ info: DayInfo) -> Color {
        if text == "month", let months = spec.months, months.count == 12 { return color(months[info.day.ymd.month - 1], info) }
        if text == "weekday", let days = spec.weekdays, days.count == 7 { return color(days[info.day.weekday], info) }
        if text == "weekday" { return spec.redOnTet == true && info.isTet ? .inks[0] : info.ink }
        let v = Int(text.dropFirst(), radix: 16) ?? 0
        return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }

    func font(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        if spec.fonts != nil, let font = ctFont(size, weight) { return Font(font) }
        return switch spec.font ?? "serif" {
        case "serif": .system(size: size, weight: weight, design: .serif)
        case "sans": .system(size: size, weight: weight)
        case "rounded": .system(size: size, weight: weight, design: .rounded)
        case let file: SkinFonts.font(Self.root.appending(path: "\(id)/\(file)"), size: size)
        }
    }

    /// Font riêng, để lấy cả đường nét chữ khi xếp áp phích.
    func ctFont(_ size: CGFloat, _ weight: Font.Weight) -> CTFont? {
        let key = weight == .black || weight == .heavy ? "black" : weight == .regular || weight == .light || weight == .medium ? "regular" : "bold"
        return spec.fonts?[key].flatMap { SkinFonts.ctFont(Self.root.appending(path: "\(id)/\($0)"), size: size) }
    }

    var license: String? {
        spec.credit.flatMap { try? String(contentsOf: Self.root.appending(path: "\(id)/\($0.license)"), encoding: .utf8) }
    }

    // MARK: Hình

    func photo(_ size: SheetSize) -> CGRect? {
        spec.photo?[size.rawValue].map { CGRect(x: $0[0], y: $0[1], width: $0[2], height: $0[3]) }
    }

    func photoName(_ info: DayInfo) -> String? {
        let m = info.day.ymd.month
        return ["anh-" + (m < 10 ? "0" : "") + "\(m)", "anh"].first(where: hasFile)
    }

    /// Hình minh họa của một ngày. Bộ nào thiếu hình riêng thì lùi dần về `hinh`.
    func figureNames(_ info: DayInfo, _ size: SheetSize = .page) -> [String] {
        if let by = spec.figures {
            var own: [String] = []
            if let mine = info.holidays.first(where: { $0.isPersonal && !$0.isFrequent }) {
                own.append(mine.name.lowercased().contains("giỗ") ? "hinh-gio" : "hinh-sinhnhat")
            }
            switch by {
            case "moon": own.append("trang-\(moonStep(info).step)")
            case "weekday": own.append("mon-" + ["cn", "t2", "t3", "t4", "t5", "t6", "t7"][info.day.weekday])
            // Bộ Dê Con: thiếu hình riêng thì dùng bốn dáng chung.
            case "nibble": own += ["an-" + ["cn", "t2", "t3", "t4", "t5", "t6", "t7"][info.day.weekday], info.day.weekday == 0 ? "de-ngoi" : "de-gam"]
            case "climb": own += ["leo-" + (info.lunar.month < 10 ? "0" : "") + "\(info.lunar.month)", "de-leo"]
            case "spring":
                if info.daysToTet == 0 || (info.lunar.month == 1 && !info.lunar.isLeap && info.lunar.day <= 7) { own += ["xuan-tet", "de-ngoi"] }
                else if info.daysToTet <= 7 { own += ["xuan-banhchung", "de-dung"] }
                else if info.daysToTet <= 60 { own += ["xuan-giaptet", "de-dung"] }
                else { own += ["xuan-" + Season(lunarMonth: info.lunar.month).rawValue, ["xuan": "de-ngoi", "ha": "de-gam", "thu": "de-gam"][Season(lunarMonth: info.lunar.month).rawValue] ?? "de-dung"] }
            default: own.append("hoa-" + (info.day.ymd.month < 10 ? "0" : "") + "\(info.day.ymd.month)")
            }
            return own + ["hinh"]
        }
        var names: [String] = []
        if info.lunar.month == 1, !info.lunar.isLeap, info.lunar.day <= 7 { names.append("hinh-tet") }
        names.append("hinh-" + ["cn", "t2", "t3", "t4", "t5", "t6", "t7"][info.day.weekday])
        // Hình mùa thường nằm ngang, vào widget nhỏ thì bé quá nên ở đó dùng `hinh`.
        if size != .small { names.append("hinh-" + Season(lunarMonth: info.lunar.month).rawValue) }
        return names + ["hinh"]
    }

    /// Trăng của ngày âm chia năm nấc; nửa sau tháng thì lật ngược hình.
    func moonStep(_ info: DayInfo) -> (step: Int, isWaning: Bool) {
        let d = info.lunar.day, near = min(abs(d - 15), 15)
        let step = near <= 1 ? 4 : near <= 5 ? 3 : near <= 9 ? 2 : near <= 13 ? 1 : 0
        return (step, d > 16)
    }

    /// Bậc núi của tháng âm; tháng nhuận đứng giữa hai bậc.
    func climbStep(_ info: DayInfo) -> Double { Double(info.lunar.month) + (info.lunar.isLeap ? 0.5 : 0) }

    func hasFile(_ name: String) -> Bool { file(name) != nil }
    func isOpaque(_ name: String) -> Bool { file(name)?.pathExtension == "jpg" }

    /// `.jpg` là hình kín, `.heic` và `.png` là hình có nền trong suốt.
    private func file(_ name: String) -> URL? {
        ["heic", "jpg", "png"].lazy.map { Self.root.appending(path: "\(id)/\(name).\($0)") }.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Đọc đúng cỡ cần vẽ, vì widget chỉ được dùng rất ít bộ nhớ.
    func image(_ name: String, maxPixel: CGFloat) -> CGImage? {
        guard let url = file(name) else { return nil }
        let pixel = Int((maxPixel / 100).rounded(.up)) * 100
        let key = "\(url.path)@\(pixel)" as NSString
        if let hit = SkinCache.images.object(forKey: key) { return hit }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: pixel,
              ] as CFDictionary) else { return nil }
        SkinCache.images.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }

    /// Hình nền cho một cỡ. Thiếu hình của widget thì cắt tạm từ hình tờ lịch, nếu đó là hình kín.
    func backdrop(_ size: SheetSize) -> String? {
        let name = size.backdrop
        if hasFile(name) { return name }
        return isOpaque("nen-dung") ? "nen-dung" : nil
    }
}

private enum SkinCache {
    nonisolated(unsafe) static let images: NSCache<NSString, CGImage> = {
        let c = NSCache<NSString, CGImage>()
        c.totalCostLimit = 24_000_000
        return c
    }()
}

private enum SkinFonts {
    nonisolated(unsafe) private static var found: [URL: CTFontDescriptor] = [:]
    private static let lock = NSLock()

    static func font(_ url: URL, size: CGFloat) -> Font {
        ctFont(url, size: size).map { Font($0) } ?? .system(size: size, weight: .bold, design: .serif)
    }

    static func ctFont(_ url: URL, size: CGFloat) -> CTFont? {
        lock.withLock {
            if found[url] == nil { found[url] = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first }
            return found[url].map { CTFontCreateWithFontDescriptor($0, size, nil) }
        }
    }
}

/// Mùa theo tháng âm: xuân từ tháng Chạp để hình xuân kịp có trước Tết.
enum Season: String, CaseIterable {
    case spring = "xuan", summer = "ha", autumn = "thu", winter = "dong"

    init(lunarMonth m: Int) {
        switch m {
        case 12, 1...3: self = .spring
        case 4...6: self = .summer
        case 7...9: self = .autumn
        default: self = .winter
        }
    }
}

extension SheetSize {
    /// Khung vẽ, tính bằng điểm. Tờ lịch và widget to nhỏ khác nhau thì phóng khung này lên hay xuống.
    var canvas: CGSize {
        switch self {
        case .page: CGSize(width: 300, height: 426)
        case .large: CGSize(width: 364, height: 382)
        case .medium: CGSize(width: 364, height: 170)
        case .small: CGSize(width: 170, height: 170)
        }
    }

    var backdrop: String {
        switch self {
        case .page: "nen-dung"
        case .large, .small: "nen-vuong"
        case .medium: "nen-ngang"
        }
    }
}

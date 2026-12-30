import Foundation

extension BlocStore {
    /// Ngày cài app. Bản cũ chưa ghi ngày này thì lấy tờ xa nhất còn nhớ.
    private var installed: SolarDay? { (defaults.object(forKey: "installed") as? Int).map(SolarDay.init(jdn:)) }

    func rememberInstall(now: Date = .now) {
        guard installed == nil else { return }
        let sheet = defaults.object(forKey: "sheet") as? Int ?? .max
        defaults.set(min(sheet, SolarDay(now).jdn), forKey: "installed")
    }

    /// Số tờ ngay trước hôm cài được tặng sẵn. Mỗi tờ chỉ viết, kẻ hay vò được một lần, nên một tờ thì không đủ thử hết các trò.
    static let gift = 7

    /// JDN các tờ đã rời khỏi lốc, cũ trước, kể cả các tờ tặng.
    func scraps(now: Date = .now) -> ClosedRange<Int> {
        let last = topSheet(at: now).jdn - 1
        return min((installed ?? SolarDay(now)).jdn - Self.gift, last)...last
    }
}

/// Chữ và nét vẽ ở mặt sau từng tờ, mỗi thứ một tệp mang số ngày. Tệp rời nên hỏng một tờ không mất tờ khác.
struct BackNotes {
    struct Note: Equatable, Identifiable {
        var day: SolarDay
        var text: String
        var hasDrawing: Bool
        var id: Int { day.jdn }
    }

    var folder = URL.applicationSupportDirectory.appending(path: "MatSau", directoryHint: .isDirectory)

    func text(_ day: SolarDay) -> String { (try? String(contentsOf: file(day, "txt"), encoding: .utf8)) ?? "" }
    func drawing(_ day: SolarDay) -> Data? { try? Data(contentsOf: file(day, "drawing")) }

    /// Trả về false nếu không ghi được, để màn hình báo cho người viết biết.
    @discardableResult func save(text: String, _ day: SolarDay) -> Bool {
        write(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : Data(text.utf8), file(day, "txt"))
    }

    @discardableResult func save(drawing: Data?, _ day: SolarDay) -> Bool { write(drawing, file(day, "drawing")) }

    /// Mọi tờ đã ghi, mới trước.
    func all() -> [Note] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let drawn = Set(files.filter { $0.pathExtension == "drawing" }.compactMap(Self.jdn))
        let written = Set(files.filter { $0.pathExtension == "txt" }.compactMap(Self.jdn))
        return drawn.union(written).sorted(by: >).map { jdn in
            let day = SolarDay(jdn: jdn)
            return Note(day: day, text: written.contains(jdn) ? text(day) : "", hasDrawing: drawn.contains(jdn))
        }
    }

    private func file(_ day: SolarDay, _ kind: String) -> URL { folder.appending(path: "\(day.jdn).\(kind)") }
    private static func jdn(_ url: URL) -> Int? { Int(url.deletingPathExtension().lastPathComponent) }

    private func write(_ data: Data?, _ url: URL) -> Bool {
        do {
            guard let data else {
                if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
                return true
            }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return true
        } catch { return false }
    }
}

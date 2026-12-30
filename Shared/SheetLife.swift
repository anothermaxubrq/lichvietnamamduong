import Foundation
import SwiftUI
import simd

/// Một tờ lịch đã qua những gì. Như giấy thật: nếp gấp, nếp nhàu và nét mực không mất đi.
struct SheetLife: Codable, Equatable {
    // Trường mới sau này phải để tùy chọn, để tệp cũ vẫn đọc được.
    var folded: Bool?
    var crumpled: Bool?
    var caro: CaroMatch?

    var isFolded: Bool { folded == true }
    var isCrumpled: Bool { crumpled == true }
    var hasCaro: Bool { caro?.isInked == true }

    enum Use { case write, caro, toss, plane }

    /// Vì sao tờ này không dùng vào việc đó được, hoặc nil nếu dùng được.
    /// Tờ từ bản cũ có cả chữ lẫn ván cờ thì vẫn mở được cả hai.
    func refusal(_ use: Use, hasNote: Bool) -> String? {
        switch use {
        case .write: return hasCaro && !hasNote ? "Đã kẻ ca rô" : nil
        case .caro: return hasNote && !hasCaro ? "Mặt sau đã viết" : nil
        case .plane: return isCrumpled ? "Giấy nhàu rồi" : nil
        case .toss: return nil
        }
    }
}

extension BackNotes {
    func life(_ day: SolarDay) -> SheetLife {
        let url = folder.appending(path: "\(day.jdn).json")
        guard let data = try? Data(contentsOf: url) else { return SheetLife() }
        if let life = try? JSONDecoder().decode(SheetLife.self, from: data) { return life }
        // Đọc không ra thì cất bản gốc sang một bên, đừng ghi đè lên.
        try? data.write(to: folder.appending(path: "\(day.jdn).json-hong"))
        return SheetLife()
    }

    @discardableResult func save(_ life: SheetLife, _ day: SolarDay) -> Bool {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(life).write(to: folder.appending(path: "\(day.jdn).json"), options: .atomic)
            return true
        } catch { return false }
    }

    func lives() -> [Int: SheetLife] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var out: [Int: SheetLife] = [:]
        for file in files where file.pathExtension == "json" {
            if let jdn = Int(file.deletingPathExtension().lastPathComponent) { out[jdn] = life(SolarDay(jdn: jdn)) }
        }
        return out
    }

    /// Bản trước chỉ có một ván cờ chung, chưa thuộc tờ nào: gắn nó vào tờ mới nhất.
    func adoptOldCaro(from defaults: UserDefaults, onto day: SolarDay) {
        let old = CaroMatch.load(from: defaults)
        guard old.isInked else { return }
        var life = life(day)
        if !life.hasCaro {
            life.caro = old
            guard save(life, day) else { return }
        }
        CaroMatch.forget(in: defaults)
    }
}

/// Dấu vết trên tờ giấy đã mở phẳng: vết gấp máy bay và các nếp nhàu.
struct PaperWear: View {
    var life: SheetLife
    var seed: Int
    /// Mặt sau thì trái phải đảo nhau.
    var isBack = false

    var body: some View {
        if life.isFolded || life.isCrumpled {
            Canvas { ctx, size in
                func at(_ p: CGPoint) -> CGPoint { CGPoint(x: (isBack ? 1 - p.x : p.x) * size.width, y: p.y * size.height) }
                if life.isCrumpled { crumples(ctx, at) }
                if life.isFolded { creases(ctx, at, size) }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func crumples(_ ctx: GraphicsContext, _ at: (CGPoint) -> CGPoint) {
        let light = simd_normalize(SIMD3(-0.35, 0.55, 0.75))
        for f in PaperMesh.crumpled(0.14, seed: seed) {
            let n = simd_normalize(simd_cross(f.p[1] - f.p[0], f.p[2] - f.p[0]))
            let glow = simd_dot(n, light) * (isBack ? -1 : 1) - light.z * (isBack ? -1 : 1)
            var path = Path()
            path.addLines(f.uv.map(at))
            path.closeSubpath()
            ctx.fill(path, with: glow < 0 ? .color(.black.opacity(min(0.2, -glow * 0.3))) : .color(.white.opacity(min(0.4, glow * 0.6))))
        }
    }

    private func creases(_ ctx: GraphicsContext, _ at: (CGPoint) -> CGPoint, _ size: CGSize) {
        let r = PaperMesh.ratio, tip = CGPoint(x: 0.5, y: 0)
        for (a, b) in [(tip, CGPoint(x: 0, y: 0.5 / r)), (tip, CGPoint(x: 1, y: 0.5 / r)),
                       (tip, CGPoint(x: 0, y: 0.5 / tan(.pi / 8) / r)), (tip, CGPoint(x: 1, y: 0.5 / tan(.pi / 8) / r)),
                       (tip, CGPoint(x: 0.5, y: 1)), (CGPoint(x: 0.415, y: 0.12), CGPoint(x: 0.415, y: 1)), (CGPoint(x: 0.585, y: 0.12), CGPoint(x: 0.585, y: 1))] {
            var line = Path()
            line.move(to: at(a))
            line.addLine(to: at(b))
            let w = max(1, size.width / 260)
            ctx.stroke(line, with: .color(.black.opacity(0.2)), lineWidth: w)
            ctx.stroke(line.offsetBy(dx: w, dy: 0), with: .color(.white.opacity(0.7)), lineWidth: w)
        }
    }
}

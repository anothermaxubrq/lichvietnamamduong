import Foundation
import simd

/// Ném cục giấy vào sọt. Đơn vị là mét: x sang phải, y lên cao, z ra xa người ném.
struct Toss {
    enum Phase { case held, flying, scored, missed }

    static let ball = 0.085, binRadius = 0.22, binHeight = 0.42
    static let hand = SIMD3(0, 0.75, 1.0)
    /// Mắt người ném cao chừng này.
    static let eye = 1.3
    private static let g = 9.8, slope = tan(55 * Double.pi / 180)

    /// Chỗ đặt sọt: ngang và xa.
    var bin = SIMD2(0.0, 2.6)
    private(set) var phase = Phase.held
    private(set) var pos = Toss.hand
    private(set) var vel = SIMD3<Double>.zero
    private(set) var isInside = false
    /// Số lần chạm sàn, chạm sọt; để phát tiếng đúng lúc.
    private(set) var hits = 0
    private var age = 0.0

    /// Búng tay: `right` và `up` tính bằng số lần chiều cao màn hình mỗi giây.
    mutating func launch(right: Double, up: Double) {
        guard phase == .held, up > 0.25 else { return }
        let dz = bin.y - Self.hand.z
        let vzIdeal = sqrt(Self.g / 2 * dz * dz / (Self.hand.y - Self.binHeight + dz * Self.slope))
        let cosine = 1 / sqrt(1 + Self.slope * Self.slope)
        let ideal = vzIdeal / cosine
        // Búng gần đúng thì đỡ tay một chút, vì màn hình không cho cảm giác nặng nhẹ như giấy thật.
        var speed = 2 + min(up, 4)
        if abs(speed - ideal) < 1 { speed = ideal + (speed - ideal) * 0.4 }
        // Hướng búng trên màn hình chỉ thẳng tới đâu thì bay tới đó.
        let rise = (Self.eye - Self.hand.y) / Self.hand.z - (Self.eye - Self.binHeight) / bin.y
        var x = right / up * rise * bin.y
        if abs(x - bin.x) < 0.5 { x = bin.x + (x - bin.x) * 0.4 }
        let vz = speed * cosine
        vel = SIMD3(x / dz * vz, vz * Self.slope, vz)
        phase = .flying
    }

    mutating func step(_ dt: Double) {
        guard phase == .flying else { return }
        var left = min(dt, 0.1)
        while left > 0 && phase == .flying {
            tick(min(left, 1 / 240))
            left -= 1 / 240
        }
    }

    private mutating func tick(_ dt: Double) {
        age += dt
        let before = pos.y
        vel.y -= Self.g * dt
        pos += vel * dt
        let d = SIMD2(pos.x, pos.z) - bin, far = max(simd_length(d), 1e-6), n = d / far
        let r = Self.ball, R = Self.binRadius, H = Self.binHeight
        if isInside {
            if far > R - r { place(bin + n * (R - r)); vel.x *= 0.3; vel.z *= 0.3 }
        } else if before >= H && pos.y < H && far < R - r * 0.35 {
            isInside = true
        } else if before >= H && pos.y < H && far < R + r {
            hits += 1
            pos.y = H
            vel = SIMD3(vel.x * 0.5 + n.x * 0.8, abs(vel.y) * 0.45, vel.z * 0.5 + n.y * 0.8)
        } else if pos.y < H && far < R + r {
            place(bin + n * (R + r))
            let push = vel.x * n.x + vel.z * n.y
            if push < 0 { hits += push < -0.4 ? 1 : 0; vel.x -= 1.4 * push * n.x; vel.z -= 1.4 * push * n.y }
        }
        if pos.z > 5 { pos.z = 5; vel.z *= -0.3 }
        if pos.y < r {
            if vel.y < -0.6 { hits += 1 }
            pos.y = r
            vel = SIMD3(vel.x * 0.7, abs(vel.y) * 0.4, vel.z * 0.7)
            if simd_length(vel) < 0.35 { phase = isInside ? .scored : .missed }
        }
        if age > 5 { phase = isInside ? .scored : .missed }
    }

    private mutating func place(_ p: SIMD2<Double>) { pos.x = p.x; pos.z = p.y }
}

/// Máy bay giấy lượn: nhanh thì ngóc lên, chậm thì chúi xuống, như máy bay giấy thật.
struct Glide {
    static let hand = 1.6
    private static let g = 9.8, trim = 4.2, ratio = 7.0

    private(set) var x = 0.0
    private(set) var y = Glide.hand
    private(set) var speed: Double
    /// Góc bay so với mặt đất, radian. Phóng mạnh có thể lộn trọn vòng.
    private(set) var angle: Double
    private(set) var isLanded = false

    /// `power` từ 0 tới 1.
    init(power: Double, angle: Double) {
        speed = 3.5 + 7.5 * min(max(power, 0), 1)
        self.angle = min(max(angle, -0.2), 1.2)
    }

    mutating func step(_ dt: Double) {
        var left = min(dt, 0.1)
        while left > 0 && !isLanded {
            let h = min(left, 1 / 240), lift = Self.g / (Self.trim * Self.trim)
            speed = max(0.8, speed + (-Self.g * sin(angle) - lift / Self.ratio * speed * speed) * h)
            angle += (lift * speed * speed - Self.g * cos(angle)) / speed * h
            x += speed * cos(angle) * h
            y += speed * sin(angle) * h
            if y <= 0 { y = 0; isLanded = true }
            left -= 1 / 240
        }
    }

    /// Bay ngược về sau tay thì tính là 0.
    var distance: Double { max(0, x) }
}

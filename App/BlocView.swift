import SwiftUI

/// Lốc lịch: tờ trên cùng kéo được. Tờ đã qua thì vuốt lên hay giật xuống là đứt khỏi gáy.
/// Tờ hôm nay trở đi dính chắc: giở lên xem tờ sau, thả tay thì nằm xuống.
struct BlocView: View {
    @Binding var top: SolarDay
    var design: Design
    /// Tờ trên cùng là tờ hôm qua, đang chờ xé.
    var isWaiting = false

    private enum Grip { case curl, pull }

    @State private var grip: Grip?
    @State private var start = CGPoint.zero
    @State private var finger = CGPoint.zero
    @State private var drop = CGSize.zero
    @State private var isTearing = false
    @State private var strain = 0
    @State private var tears = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            let page = pageRect(in: g.size)
            ZStack(alignment: .topLeading) {
                stack(page)
                sheet(top + 1, page: page, size: g.size)
                    .accessibilityHidden(true)
                sheet(top, page: page, size: g.size, isWaiting: isWaiting)
                    .modifier(SheetPose(start: start, finger: finger, drop: drop, page: page))
                    .id(top)
                    .transition(.identity)
                    .accessibilityActions { if canTear { Button("Xé tờ này") { tear(page) } } }
                binding(page)
            }
            .contentShape(Rectangle())
            .gesture(drag(page))
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.35), trigger: strain)
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 1), trigger: tears)
        .onAppear { PaperSound.warmUp(.tear) }
    }

    private func pageRect(in size: CGSize) -> CGRect {
        let w = min(size.width - 44, (size.height - 70) / 1.42)
        let h = w * 1.42
        return CGRect(x: (size.width - w) / 2, y: max(34, (size.height - h) / 2), width: w, height: h)
    }

    // MARK: Vẽ

    private func sheet(_ day: SolarDay, page: CGRect, size: CGSize, isWaiting: Bool = false) -> some View {
        let info = DayInfo(day)
        return SheetFace(info: info, design: design, hidesCorner: isWaiting)
            .background { SheetPaper(info: info, design: design) }
            .overlay(alignment: .topTrailing) {
                if isWaiting {
                    CornerTag(text: "Hôm qua", ink: design.ink(info), paper: design.paper(info), onInk: design.hasInkCorner(.page))
                        .scaleEffect(1.15, anchor: .topTrailing)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                // Góc vểnh sẵn để mời xé; nắm vào rồi thì nhường cho nếp cuộn theo ngón tay.
                if isWaiting && grip == nil && !isTearing { LiftedCorner(size: 84, label: "Xé", ink: design.tone(info)) }
            }
            .clipShape(TornSheet(seed: day.jdn, depth: 5))
            .frame(width: page.width, height: page.height)
            .offset(x: page.minX, y: page.minY)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .drawingGroup()
    }

    /// Xấp giấy còn lại, mỏng dần theo ngày trong năm.
    private func stack(_ page: CGRect) -> some View {
        let yearEnd = SolarDay(top.ymd.year, 12, 31)
        let layers = 2 + (yearEnd.jdn - top.jdn) * 7 / 365
        return ZStack(alignment: .topLeading) { ForEach((0..<layers).reversed(), id: \.self) { i in
            Rectangle()
                .fill(i % 2 == 0 ? Color.paperEdge : Color.paper)
                .frame(width: page.width, height: page.height)
                .offset(x: page.minX + CGFloat(i + 1) * 0.6, y: page.minY + CGFloat(i + 1) * 1.5)
        } }
        .compositingGroup()
        .shadow(color: .black.opacity(0.45), radius: 14, x: 4, y: 12)
    }

    /// Gáy lịch đè lên mép xé.
    private func binding(_ page: CGRect) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .fill(LinearGradient(colors: [Color(red: 0.72, green: 0.17, blue: 0.08), Color(red: 0.52, green: 0.10, blue: 0.05)],
                                     startPoint: .top, endPoint: .bottom))
            HStack {
                ForEach(0..<2, id: \.self) { i in
                    if i == 1 { Spacer() }
                    Capsule().fill(Color(white: 0.8)).frame(width: 26, height: 3)
                        .shadow(color: .black.opacity(0.5), radius: 0.5, y: 1)
                }
            }
            .padding(.horizontal, page.width * 0.2)
        }
        .frame(width: page.width + 8, height: 20)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 3)
        .offset(x: page.minX - 4, y: page.minY - 14)
        .accessibilityHidden(true)
    }

    // MARK: Xé

    private var canTear: Bool { top < SolarDay(.now) }

    private func drag(_ page: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { v in
                guard !isTearing else { return }
                if grip == nil {
                    guard page.contains(v.startLocation) else { return }
                    start = v.startLocation
                    finger = start
                    grip = v.translation.height > abs(v.translation.width) ? .pull : .curl
                }
                switch grip {
                case .curl:
                    guard canTear else { finger = peekTarget(v.location, page); return }
                    finger = curlTarget(v.location)
                    let lift = distance(start, finger)
                    strain = Int(lift / 28)
                    if foldReach(page) > 0.8 { tear(page) }
                case .pull:
                    // Giấy dính gáy nên kéo nặng tay, căng quá mức thì đứt.
                    let y = max(0, v.translation.height)
                    drop = CGSize(width: v.translation.width * 0.04, height: 14 * (1 - exp(-y / 60)))
                    strain = Int(y / 14)
                    if y > 95 && canTear { tear(page) }
                case nil: break
                }
            }
            .onEnded { v in
                guard !isTearing, grip != nil else { grip = nil; return }
                let flung = grip == .curl
                    ? -v.predictedEndTranslation.height > page.height * 0.55 || abs(v.predictedEndTranslation.width) > page.width * 0.9
                    : v.predictedEndTranslation.height > 220
                if flung && canTear { tear(page) } else { letGo() }
            }
    }

    /// Mép trên dính gáy, nên nếp gấp luôn phải chạy từ dưới lên.
    private func curlTarget(_ p: CGPoint) -> CGPoint {
        let dx = p.x - start.x, dy = p.y - start.y
        return CGPoint(x: p.x, y: start.y + min(dy, -abs(dx) * 0.35))
    }

    /// Giở tờ chưa tới ngày xé: nếp gấp dừng trước gáy và gần như nằm ngang, nên giấy không bao giờ rời gáy.
    private func peekTarget(_ p: CGPoint, _ page: CGRect) -> CGPoint {
        // Nếp gấp chạy ở nửa đường tới ngón tay, nên đi nhanh hơn ngón tay để lộ hết tờ sau.
        let c = curlTarget(CGPoint(x: start.x + (p.x - start.x) * 0.3, y: start.y + (p.y - start.y) * 1.6))
        return CGPoint(x: c.x, y: max(c.y, 2 * (page.minY + page.height * 0.13) - start.y))
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// Nếp gấp đã lên được bao nhiêu phần tờ giấy, 0 ở đáy và 1 ở gáy.
    private func foldReach(_ page: CGRect) -> CGFloat {
        let mid = (start.y + finger.y) / 2
        return (page.maxY - mid) / page.height * min(1, distance(start, finger) / (page.height * 0.45))
    }

    private func letGo() {
        withAnimation(canTear ? .spring(duration: 0.4, bounce: 0.15) : .easeInOut(duration: 0.55)) {
            finger = start
            drop = .zero
        }
        grip = nil
    }

    private func tear(_ page: CGRect) {
        guard !isTearing, canTear else { return }
        isTearing = true
        tears += 1
        let length = PaperSound.tear.play()
        if reduceMotion { finish(); return }
        if grip == nil {
            start = CGPoint(x: page.maxX - 20, y: page.maxY - 20)
            finger = start
            grip = .curl
        }
        // Rời gáy chậm, nhanh dần rồi êm lại, đúng nhịp to nhỏ của tiếng xé.
        withAnimation(.timingCurve(0.42, 0, 0.68, 1, duration: length)) {
            if grip == .curl {
                let d = max(distance(start, finger), 1)
                let nx = d > 4 ? (finger.x - start.x) / d : -0.45, ny = d > 4 ? (finger.y - start.y) / d : -0.9
                let far = page.height * 3.2
                finger = CGPoint(x: start.x + nx * far, y: start.y + ny * far)
            } else {
                drop = CGSize(width: drop.width * 8 - 40, height: page.height * 1.7)
            }
        } completion: {
            finish()
        }
    }

    private func finish() {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            top = top + 1
            start = .zero
            finger = .zero
            drop = .zero
            grip = nil
            isTearing = false
        }
    }
}

/// Đặt tờ giấy theo vị trí ngón tay; chạy được trong animation.
/// Phần giấy bị nhấc được lật gương qua nếp gấp để thành mặt sau, rồi đánh bóng cho ra cuộn giấy.
private struct SheetPose: ViewModifier, Animatable {
    var start: CGPoint
    var finger: CGPoint
    var drop: CGSize
    var page: CGRect

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGSize.AnimatableData> {
        get { .init(finger.animatableData, drop.animatableData) }
        set {
            finger.animatableData = newValue.first
            drop.animatableData = newValue.second
        }
    }

    func body(content: Content) -> some View {
        let dx = start.x - finger.x, dy = start.y - finger.y
        let d = hypot(dx, dy)
        let folded = d > 1
        // Nếp gấp là đường trung trực giữa chỗ nắm và ngón tay; `n` chỉ về phía mép bị nhấc.
        let fold = Fold(point: CGPoint(x: (start.x + finger.x) / 2, y: (start.y + finger.y) / 2),
                        normal: folded ? CGPoint(x: dx / d, y: dy / d) : CGPoint(x: 0, y: 1))
        let curl = min(1, d / 120)
        let fall = drop.height / max(page.height, 1)
        ZStack(alignment: .topLeading) {
            content.clipShape(HalfPlane(fold: fold, keepsLifted: false, isActive: folded))
            if folded {
                // Bóng đổ lên tờ bên dưới.
                fold.gradient([.init(color: .black.opacity(0.38 * curl), location: 0), .init(color: .clear, location: 1)],
                              length: 46 * curl + 1)
                    .clipShape(HalfPlane(fold: fold, keepsLifted: true, isActive: true))
                    .mask { Rectangle().frame(width: page.width, height: page.height).position(x: page.midX, y: page.midY) }
                content
                    .overlay { Color.paper }
                    .overlay {
                        fold.gradient([
                            .init(color: .black.opacity(0.34), location: 0),
                            .init(color: .black.opacity(0.10), location: 0.16),
                            .init(color: .white.opacity(0.42), location: 0.36),
                            .init(color: .black.opacity(0.07), location: 0.72),
                            .init(color: .clear, location: 1),
                        ], length: 90 * curl + 1)
                    }
                    .mask { content }
                    .clipShape(HalfPlane(fold: fold, keepsLifted: true, isActive: true))
                    .transformEffect(fold.mirror)
                    .shadow(color: .black.opacity(0.3 * curl), radius: 7, x: 0, y: 3)
            }
        }
        .rotationEffect(.degrees(max(0, fall - 0.05) * 14), anchor: .topLeading)
        .offset(drop)
        .shadow(color: .black.opacity(drop.height > 20 ? 0.3 : 0), radius: 10, y: 6)
    }
}

private struct Fold {
    var point: CGPoint
    var normal: CGPoint

    var mirror: CGAffineTransform {
        let n = normal, k = 2 * (point.x * n.x + point.y * n.y)
        return CGAffineTransform(a: 1 - 2 * n.x * n.x, b: -2 * n.x * n.y, c: -2 * n.x * n.y, d: 1 - 2 * n.y * n.y,
                                 tx: k * n.x, ty: k * n.y)
    }

    /// Dải màu chạy từ nếp gấp về phía mép bị nhấc.
    func gradient(_ stops: [Gradient.Stop], length: CGFloat) -> some View {
        GeometryReader { g in
            LinearGradient(stops: stops,
                           startPoint: UnitPoint(x: point.x / g.size.width, y: point.y / g.size.height),
                           endPoint: UnitPoint(x: (point.x + normal.x * length) / g.size.width,
                                               y: (point.y + normal.y * length) / g.size.height))
        }
    }
}

/// Nửa mặt phẳng ở một bên nếp gấp.
private struct HalfPlane: Shape {
    var fold: Fold
    var keepsLifted: Bool
    var isActive: Bool

    func path(in rect: CGRect) -> Path {
        guard isActive else { return Path(rect) }
        let s: CGFloat = 4000, n = fold.normal, p = fold.point
        let side: CGFloat = keepsLifted ? s : -s
        var path = Path()
        path.addLines([
            CGPoint(x: p.x - n.y * s, y: p.y + n.x * s),
            CGPoint(x: p.x + n.y * s, y: p.y - n.x * s),
            CGPoint(x: p.x + n.y * s + n.x * side, y: p.y - n.x * s + n.y * side),
            CGPoint(x: p.x - n.y * s + n.x * side, y: p.y + n.x * s + n.y * side),
        ])
        path.closeSubpath()
        return path
    }
}

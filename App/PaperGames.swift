import SwiftUI
import simd

private let decimal = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1)).locale(Locale(identifier: "vi_VN"))

/// Khung chung của hai trò: nút về, dòng nhắc, điểm.
private struct GameFrame<Scene: View>: View {
    var hint: String
    var score: String
    var best: String
    var onClose: () -> Void
    @ViewBuilder var scene: Scene

    var body: some View {
        ZStack(alignment: .top) {
            scene.ignoresSafeArea()
            VStack(spacing: 6) {
                HStack {
                    RoundButton(icon: "chevron.left", label: "Về chồng lịch", action: onClose)
                    Spacer()
                    Text(best).font(.system(size: 15, weight: .semibold, design: .serif)).monospacedDigit().padding(.trailing, 8)
                }
                if !score.isEmpty {
                    Text(score).font(.system(size: 30, weight: .black, design: .serif)).monospacedDigit()
                        .contentTransition(.numericText())
                }
                Text(hint).font(.system(size: 16, weight: .medium, design: .serif)).multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
            .padding(.horizontal, 12)
        }
    }
}

// MARK: Ném sọt rác

/// Xoa hoặc chụm tay lên tờ giấy cho tới khi thành cục, rồi búng vào sọt.
struct TossGame: View {
    var skin: PaperSkin
    var seed: Int
    /// Tờ đã vò từ trước thì cầm lên là ném được ngay.
    var isCrumpled: Bool
    var onCrumple: () -> Void
    var onClose: () -> Void

    @State private var squeeze = 0.0
    @State private var pinchStart: Double?
    @State private var touch: CGPoint?
    /// Ngón tay đang vò thì chưa tính là ném.
    @State private var isBusy = false
    @State private var ball: CGImage?
    @State private var toss = Toss()
    @State private var streak = 0
    @State private var inBin = 0
    @State private var crunches = 0
    @AppStorage("bestToss", store: BlocStore().defaults) private var best = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GameFrame(hint: hint, score: streak > 0 ? "\(streak)" : "", best: best > 0 ? "Liên tiếp nhiều nhất: \(best)" : "", onClose: onClose) {
            GeometryReader { g in
                TimelineView(.animation(paused: toss.phase != .flying)) { time in
                    Canvas { ctx, size in draw(ctx, View3(size: size)) }
                        .onChange(of: time.date) { old, new in toss.step(new.timeIntervalSince(old)) }
                }
                .contentShape(Rectangle())
                .gesture(rub(g.size))
                .simultaneousGesture(pinch)
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: crunches)
        .sensoryFeedback(.success, trigger: inBin)
        .onChange(of: toss.hits) { _, n in if n > 0 && !toss.isInside { PaperSound.floor.play() } }
        .onChange(of: toss.isInside) { _, isIn in if isIn { PaperSound.basket.play() } }
        .onChange(of: toss.phase) { _, phase in settle(phase) }
        .onAppear {
            PaperSound.warmUp(.crumple, .launch, .basket, .floor)
            if isCrumpled && ball == nil {
                squeeze = 1
                roll()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: ball == nil ? "Vò tờ giấy" : "Ném") {
            if ball == nil { crumple(by: 1) } else { toss.launch(right: 0, up: 2) }
        }
    }

    private var hint: String {
        if ball == nil { return squeeze == 0 ? "Xoa hoặc chụm tay để vò tờ giấy" : "Vò tiếp đi" }
        switch toss.phase {
        case .held: return inBin == 0 && streak == 0 ? "Búng cục giấy về phía sọt" : ""
        case .flying: return ""
        case .scored: return "Vào rồi"
        case .missed: return "Trượt mất rồi"
        }
    }

    private func rub(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                if ball == nil {
                    isBusy = true
                    if let touch { crumple(by: hypot(v.location.x - touch.x, v.location.y - touch.y) / 1400) }
                    touch = v.location
                }
            }
            .onEnded { v in
                touch = nil
                if isBusy { isBusy = false; return }
                let speed = v.velocity
                toss.launch(right: speed.width / size.height, up: -speed.height / size.height)
                if toss.phase == .flying { PaperSound.launch.play() }
            }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                guard ball == nil else { return }
                isBusy = true
                let start = pinchStart ?? squeeze
                pinchStart = start
                crumple(by: max(0, start + (1 - v.magnification) * 1.5 - squeeze))
            }
            .onEnded { _ in pinchStart = nil }
    }

    private func crumple(by amount: Double) {
        guard ball == nil, amount > 0 else { return }
        let next = min(1, squeeze + amount)
        // Cứ siết thêm một đoạn thì giấy kêu một tiếng.
        if Int(next * 7) > Int(squeeze * 7) || squeeze == 0 {
            PaperSound.crumple.play()
            crunches += 1
        }
        // Mới nhúc nhích thì giấy còn phẳng lại được, quá chừng này là nhàu hẳn.
        if next >= 0.25 && squeeze < 0.25 { onCrumple() }
        squeeze = next
        if squeeze == 1 { roll() }
    }

    /// Vo tròn: chụp cục giấy thành một ảnh để ném cho nhẹ.
    private func roll() {
        let faces = PaperMesh.crumpled(1, seed: seed)
        let renderer = ImageRenderer(content: Canvas { ctx, _ in
            skin.draw(faces, center: CGPoint(x: 110, y: 110), width: 380, in: ctx)
        }.frame(width: 220, height: 220))
        renderer.scale = 2
        ball = renderer.cgImage
    }

    private func settle(_ phase: Toss.Phase) {
        guard phase == .scored || phase == .missed else { return }
        if phase == .scored {
            inBin += 1
            withAnimation { streak += 1 }
            best = max(best, streak)
        }
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            if phase == .missed { withAnimation { streak = 0 } }
            // Trúng thì dời sọt đi chỗ khác, trượt thì ném lại đúng chỗ đó.
            let bin = phase == .scored ? SIMD2(Double.random(in: -0.5...0.5), Double.random(in: 2.2...3.4)) : toss.bin
            toss = Toss(bin: bin)
        }
    }

    // MARK: Vẽ

    /// Phối cảnh một điểm tụ, đủ cho căn phòng nhỏ này.
    private struct View3 {
        var size: CGSize
        var focal: CGFloat { size.height * 0.75 }
        func point(_ x: Double, _ y: Double, _ z: Double) -> CGPoint {
            CGPoint(x: size.width / 2 + focal * x / z, y: size.height * 0.3 + focal * (Toss.eye - y) / z)
        }
        func ring(_ c: SIMD2<Double>, _ y: Double, _ r: Double) -> CGRect {
            let mid = point(c.x, y, c.y), far = point(c.x, y, c.y + r).y, near = point(c.x, y, c.y - r).y
            let half = focal * r / c.y
            return CGRect(x: mid.x - half, y: far, width: half * 2, height: near - far)
        }
    }

    private func draw(_ ctx: GraphicsContext, _ v: View3) {
        room(ctx, v)
        let r = Toss.binRadius, p = toss.pos
        let isBehind = !toss.isInside && p.z > toss.bin.y + r * 0.5
        let isOver = toss.isInside || (abs(p.z - toss.bin.y) <= r * 1.2 && abs(p.x - toss.bin.x) < r * 1.2 && p.y > Toss.binHeight * 0.8)
        if isBehind { paper(ctx, v) }
        binBack(ctx, v)
        for i in 0..<max(0, min(inBin - (toss.phase == .scored ? 1 : 0), 3)) {
            let spot = SIMD3(toss.bin.x + [-0.07, 0.08, 0][i], [0.09, 0.09, 0.2][i], toss.bin.y)
            drawBall(ctx, v, at: spot, spin: Double(i) * 2)
        }
        if isOver && !isBehind { paper(ctx, v) }
        binFront(ctx, v)
        if !isBehind && !isOver { paper(ctx, v) }
    }

    /// Sàn gạch và bức tường.
    private func room(_ ctx: GraphicsContext, _ v: View3) {
        let floor = v.point(0, 0, 5.4).y, size = v.size
        ctx.fill(Path(CGRect(x: 0, y: floor, width: size.width, height: size.height - floor)),
                 with: .linearGradient(Gradient(colors: [Color(red: 0.42, green: 0.20, blue: 0.13), Color(red: 0.56, green: 0.28, blue: 0.18)]),
                                       startPoint: CGPoint(x: 0, y: floor), endPoint: CGPoint(x: 0, y: size.height)))
        var lines = Path()
        for i in -14...14 {
            lines.move(to: v.point(Double(i) * 0.4, 0, 5.4))
            lines.addLine(to: v.point(Double(i) * 0.4, 0, 0.9))
        }
        for i in 0..<12 {
            let y = v.point(0, 0, 5.4 - Double(i) * 0.4).y
            lines.move(to: CGPoint(x: 0, y: y))
            lines.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.stroke(lines, with: .color(.black.opacity(0.18)), lineWidth: 1)
        ctx.fill(Path(CGRect(x: 0, y: floor - 9, width: size.width, height: 9)), with: .color(.black.opacity(0.22)))
    }

    private func wires(_ v: View3, isFront: Bool) -> Path {
        let top = v.ring(toss.bin, Toss.binHeight, Toss.binRadius), foot = v.ring(toss.bin, 0, Toss.binRadius * 0.75)
        var path = Path()
        func at(_ box: CGRect, _ a: Double) -> CGPoint { CGPoint(x: box.midX + box.width / 2 * cos(a), y: box.midY + box.height / 2 * sin(a)) }
        for i in 0...12 {
            let a = Double(i) / 12 * .pi * (isFront ? 1 : -1)
            path.move(to: at(top, a))
            path.addLine(to: at(foot, a))
        }
        for k in [0.0, 0.33, 0.66, 1] {
            for i in 0...20 {
                let a = Double(i) / 20 * .pi * (isFront ? 1 : -1), p = at(top, a), q = at(foot, a)
                let s = CGPoint(x: p.x + (q.x - p.x) * k, y: p.y + (q.y - p.y) * k)
                if i == 0 { path.move(to: s) } else { path.addLine(to: s) }
            }
        }
        return path
    }

    private func binBack(_ ctx: GraphicsContext, _ v: View3) {
        ctx.fill(Path(ellipseIn: v.ring(toss.bin, 0, Toss.binRadius * 1.05)), with: .color(.black.opacity(0.35)))
        ctx.stroke(wires(v, isFront: false), with: .color(Color(red: 0.55, green: 0.58, blue: 0.52)), lineWidth: 1.2)
    }

    private func binFront(_ ctx: GraphicsContext, _ v: View3) {
        ctx.stroke(wires(v, isFront: true), with: .color(Color(red: 0.86, green: 0.87, blue: 0.80)), lineWidth: 1.6)
        ctx.stroke(Path(ellipseIn: v.ring(toss.bin, Toss.binHeight, Toss.binRadius)), with: .color(Color(red: 0.90, green: 0.91, blue: 0.85)), lineWidth: 3)
    }

    /// Tờ giấy đang vò, hoặc cục giấy đang ở đâu đó.
    private func paper(_ ctx: GraphicsContext, _ v: View3) {
        guard ball == nil else {
            drawBall(ctx, v, at: toss.pos, spin: reduceMotion || toss.phase == .held ? 0 : (toss.pos.z - 1) * 5)
            return
        }
        let hand = v.point(Toss.hand.x, Toss.hand.y, Toss.hand.z), small = v.focal * Toss.ball / 0.26
        let big = min(v.size.width * 0.74, v.size.height * 0.62 / PaperMesh.ratio)
        let t = squeeze
        skin.draw(PaperMesh.crumpled(t, seed: seed), center: CGPoint(x: v.size.width / 2, y: v.size.height * 0.56 * (1 - t) + hand.y * t),
                  width: big * (1 - t) + small * t, in: ctx)
    }

    private func drawBall(_ ctx: GraphicsContext, _ v: View3, at p: SIMD3<Double>, spin: Double) {
        guard let ball else { return }
        let c = v.point(p.x, p.y, p.z), half = v.focal * Toss.ball / p.z * 110 / 99
        if !toss.isInside || p != toss.pos {
            let shadow = v.ring(SIMD2(p.x, p.z), 0, Toss.ball * 0.9)
            ctx.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.28 / (1 + p.y))))
        }
        var c2 = ctx
        c2.translateBy(x: c.x, y: c.y)
        c2.rotate(by: .radians(spin))
        c2.draw(Image(decorative: ball, scale: 1), in: CGRect(x: -half, y: -half, width: half * 2, height: half * 2))
    }
}

// MARK: Máy bay giấy

/// Vuốt để gấp từng nếp, rồi phóng xem bay được bao xa.
struct PlaneGame: View {
    var skin: PaperSkin
    /// Tờ đã gấp từ trước thì phóng được ngay.
    var isFolded: Bool
    var onFold: () -> Void
    var onClose: () -> Void

    @State private var progress = 0.0
    @State private var step = 0
    @State private var glide: Glide?
    @State private var folds = 0
    @AppStorage("bestFlight", store: BlocStore().defaults) private var best = 0.0

    private var isReady: Bool { step >= PaperMesh.foldSteps }

    var body: some View {
        GameFrame(hint: hint, score: glide.map { "\($0.distance.formatted(decimal)) m" } ?? "",
                  best: best > 0 ? "Xa nhất: \(best.formatted(decimal)) m" : "", onClose: onClose) {
            GeometryReader { g in
                TimelineView(.animation(paused: glide.map(\.isLanded) ?? true)) { time in
                    ZStack {
                        if step > PaperMesh.foldSteps || glide != nil { ground.transition(.opacity) }
                        PlanePaper(skin: skin, progress: progress, glide: glide)
                    }
                    .onChange(of: time.date) { old, new in glide?.step(new.timeIntervalSince(old)) }
                }
                .contentShape(Rectangle())
                .gesture(swipe(g.size))
            }
        }
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.7), trigger: folds)
        .onChange(of: glide?.isLanded) { _, landed in
            guard landed == true, let glide else { return }
            best = max(best, (glide.distance * 10).rounded() / 10)
        }
        .onAppear {
            PaperSound.warmUp(.crease, .launch)
            if isFolded && step == 0 {
                step = PaperMesh.foldSteps + 1
                progress = Double(step)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: isReady ? "Phóng" : "Gấp bước tiếp") {
            if isReady { launch(power: 0.5, angle: 0.3) } else { fold() }
        }
    }

    private var hint: String {
        if let glide { return glide.isLanded ? "Chạm để nhặt lên phóng lại" : "" }
        switch step {
        case 0: return "Vuốt để gập hai góc trên"
        case 1: return "Vuốt nữa để gập hai mép"
        case 2: return "Vuốt để gập đôi"
        case 3: return "Vuốt để bẻ cánh"
        default: return "Vuốt sang phải để phóng, hơi chếch lên thì bay xa hơn"
        }
    }

    private func swipe(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                guard !isReady else { return }
                progress = Double(step) + min(1, hypot(v.translation.width, v.translation.height) / 220)
            }
            .onEnded { v in
                let far = hypot(v.translation.width, v.translation.height)
                if !isReady {
                    // Chạm một cái cũng gấp, vuốt nửa chừng thì tờ giấy mở lại.
                    if far < 8 || far > 70 { fold() } else { withAnimation(.spring(duration: 0.3)) { progress = Double(step) } }
                } else if let glide {
                    if glide.isLanded { withAnimation(.easeInOut(duration: 0.3)) { self.glide = nil } }
                } else if far > 20 {
                    let s = v.velocity, speed = hypot(s.width, s.height) / max(size.width, 1)
                    launch(power: (speed - 0.6) / 5, angle: atan2(-s.height, abs(s.width)))
                }
            }
    }

    private func fold() {
        guard !isReady else { return }
        PaperSound.crease.play()
        folds += 1
        step += 1
        if step == PaperMesh.foldSteps { onFold() }
        withAnimation(.easeInOut(duration: 0.38)) { progress = Double(step) } completion: {
            guard step == PaperMesh.foldSteps else { return }
            withAnimation(.easeInOut(duration: 0.6)) {
                step += 1
                progress = Double(step)
            }
        }
    }

    private func launch(power: Double, angle: Double) {
        guard glide == nil, progress >= 5 else { return }
        PaperSound.launch.play()
        glide = Glide(power: power, angle: angle)
    }

    /// Mặt đất với vạch từng mét, trôi về sau khi máy bay tiến tới.
    private var ground: some View {
        Canvas { ctx, size in
            let v = PlaneView(size: size), camera = v.camera(glide)
            let y = v.y(0, camera)
            ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: max(0, size.height - y) + 400)), with: .color(Color(red: 0.50, green: 0.25, blue: 0.16)))
            ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 3)), with: .color(.paperEdge))
            let first = Int((camera.x - v.start / v.scale).rounded(.down)), count = Int(size.width / v.scale) + 2
            for m in first...(first + count) where m >= 0 {
                let x = v.start + (Double(m) - camera.x) * v.scale, isFive = m % 5 == 0
                ctx.fill(Path(CGRect(x: x, y: y, width: isFive ? 2.5 : 1.2, height: isFive ? 20 : 11)), with: .color(.paperEdge))
                if isFive {
                    ctx.draw(Text("\(m)").font(.system(size: 14, weight: .bold, design: .serif)).foregroundStyle(Color.paper), at: CGPoint(x: x, y: y + 33))
                }
            }
            if best > 0 {
                let x = v.start + (best - camera.x) * v.scale
                if x > -20 && x < size.width + 20 {
                    var flag = Path()
                    flag.addLines([CGPoint(x: x, y: y - 34), CGPoint(x: x + 20, y: y - 27), CGPoint(x: x, y: y - 20)])
                    ctx.fill(Path(CGRect(x: x - 1.5, y: y - 34, width: 2, height: 34)), with: .color(.paper))
                    ctx.fill(flag, with: .color(Color.inks[0]))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Đổi mét ra điểm trên màn hình; khung nhìn chạy theo máy bay.
private struct PlaneView {
    var size: CGSize
    var scale: CGFloat { max(34, min(size.width / 8, size.height / 9)) }
    var start: CGFloat { size.width * 0.32 }
    func camera(_ g: Glide?) -> CGPoint { CGPoint(x: max(0, g?.x ?? 0), y: max(0, (g?.y ?? 0) - 4.5)) }
    func y(_ m: Double, _ camera: CGPoint) -> CGFloat { size.height * 0.8 - (m - camera.y) * scale }
}

private struct PlanePaper: View, Animatable {
    var skin: PaperSkin
    var progress: Double
    var glide: Glide?

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            let v = PlaneView(size: size), camera = v.camera(glide)
            let big = min(size.width * 0.74, size.height * 0.56 / PaperMesh.ratio), small = min(big * 0.42, 150)
            let fly = min(1, max(0, progress - 4))
            let air = CGPoint(x: v.start + ((glide?.x ?? 0) - camera.x) * v.scale, y: v.y(glide?.y ?? Glide.hand, camera) - small * 0.12)
            let desk = CGPoint(x: size.width / 2, y: size.height * 0.56)
            let center = CGPoint(x: desk.x + (air.x - desk.x) * fly, y: desk.y + (air.y - desk.y) * fly)
            if fly > 0 {
                let y = v.y(0, camera), w = small * 0.8 * fly
                ctx.fill(Path(ellipseIn: CGRect(x: center.x - w / 2, y: y - 3, width: w, height: 8)),
                         with: .color(.black.opacity(0.3 / (1 + (glide?.y ?? Glide.hand)))))
            }
            let pitch = glide.map { $0.isLanded ? 0 : $0.angle } ?? 0
            skin.draw(PaperMesh.plane(min(progress, 4)), turn: PaperMesh.planeTurn(progress, pitch: pitch), center: center,
                      width: big + (small - big) * fly, in: ctx)
        }
        .accessibilityHidden(true)
    }
}

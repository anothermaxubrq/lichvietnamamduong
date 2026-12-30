import SwiftUI

/// Cờ ca rô kẻ trên mặt sau một tờ lịch còn trắng. Ván cờ thuộc về tờ giấy đó.
struct CaroGame: View {
    var info: DayInfo
    var design: Design
    var store: BackNotes
    var onClose: () -> Void

    @State private var life: SheetLife
    @State private var match: CaroMatch
    @AppStorage("caroRival", store: BlocStore().defaults) private var lastRival = 0
    @State private var aim: Int?
    @State private var wins = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(info: DayInfo, design: Design, store: BackNotes, onClose: @escaping () -> Void) {
        self.info = info
        self.design = design
        self.store = store
        self.onClose = onClose
        let life = store.life(info.day)
        _life = State(initialValue: life)
        let rival = CaroMatch.Rival(rawValue: BlocStore().defaults.integer(forKey: "caroRival")) ?? .friend
        _match = State(initialValue: life.caro ?? CaroMatch(rival: rival))
    }

    private var board: CaroBoard { CaroBoard(moves: match.moves) }

    var body: some View {
        let board = board
        VStack(spacing: 6) {
            HStack {
                RoundButton(icon: "chevron.left", label: "Về chồng lịch", action: onClose)
                Spacer()
                Text(status(board)).font(.system(size: 19, weight: .bold, design: .serif)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 12)
            GeometryReader { g in
                // Duo mở ra: bàn cờ nằm trọn một bên bản lề, các nút bên kia.
                let half = g.leadingHalf, room = CGSize(width: half ?? g.size.width, height: g.size.height - (half == nil ? 150 : 6))
                let width = min(room.width - 16, room.height / PaperMesh.ratio, 620)
                sheet(board, width: width).frame(width: room.width, height: room.height)
                controls
                    .padding(.horizontal, 16)
                    .frame(width: half.map { g.size.width - $0 } ?? g.size.width, height: half == nil ? 150 : nil)
                    .frame(width: g.size.width, height: g.size.height, alignment: half == nil ? .bottom : .trailing)
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: match.moves.count) { $1 > $0 }
        .sensoryFeedback(.selection, trigger: aim)
        .sensoryFeedback(.success, trigger: wins)
        .onAppear { PaperSound.warmUp(.pen) }
        .onChange(of: match) {
            lastRival = match.rival.rawValue
            life.caro = match.isInked ? match : nil
            store.save(life, info.day)
        }
        .task(id: match) { await answer() }
    }

    private func status(_ board: CaroBoard) -> String {
        if let winner = board.winner {
            guard let bot = match.botSide else { return winner == 1 ? "X thắng" : "O thắng" }
            return winner == bot ? "Máy thắng" : "Bạn thắng"
        }
        if board.isFull { return "Hết ô, hòa nhau" }
        if let bot = match.botSide { return match.side == bot ? "Máy đang nghĩ" : "Tới bạn, cầm \(match.side == 1 ? "X" : "O")" }
        return match.side == 1 ? "Tới lượt X" : "Tới lượt O"
    }

    private func play(_ cell: Int) {
        let board = board
        guard board.cells[cell] == 0, board.winner == nil else { return }
        match.moves.append(cell)
        PaperSound.pen.play()
        if self.board.winner != nil { wins += 1 }
    }

    /// Máy nghĩ ở luồng khác, và chờ một nhịp cho nét mực vừa đi kịp khô.
    private func answer() async {
        guard match.isBotTurn, let side = match.botSide else { return }
        let board = board, rival = match.rival
        async let pause: Void? = try? Task.sleep(for: .seconds(0.55))
        let cell = await Task.detached(priority: .userInitiated) { CaroBot.move(on: board, side: side, rival: rival) }.value
        _ = await pause
        if !Task.isCancelled { play(cell) }
    }

    // MARK: Nút

    private var controls: some View {
        VStack(spacing: 10) {
            // Đổi đối thủ thì ván đang dở vẫn chơi tiếp, lỡ tay chạm không mất ván.
            Picker("Đối thủ", selection: $match.rival) {
                Text("Hai người").tag(CaroMatch.Rival.friend)
                Text("Máy, dễ").tag(CaroMatch.Rival.gentle)
                Text("Máy, khó").tag(CaroMatch.Rival.strong)
            }
            .pickerStyle(.segmented)
            .background(Color.paper.opacity(0.85), in: .capsule)
            HStack(spacing: 10) {
                button("arrow.uturn.backward", "Đi lại", isOn: match.canUndo && !match.isBotTurn) { match.undo() }
                button("square.grid.3x3", "Ván mới", isOn: !match.moves.isEmpty && !match.isBotTurn) { match.restart() }
            }
            Text("Năm quân liền nhau là thắng, bị chặn cả hai đầu thì không tính. Sáu quân trở lên thì chặn cũng thắng.")
                .font(.system(size: 13, design: .serif)).multilineTextAlignment(.center).opacity(0.85)
                .lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: 460)
    }

    private func button(_ icon: String, _ title: String, isOn: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon).font(.system(size: 15, weight: .bold))
                .foregroundStyle(design.tone(info))
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(Color.paper, in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .opacity(isOn ? 1 : 0.6)
        .disabled(!isOn)
    }

    // MARK: Bàn cờ

    private func sheet(_ board: CaroBoard, width: CGFloat) -> some View {
        let pen = CaroInk(seed: info.day.jdn, cell: width * CaroInk.share), cell = pen.cell, size = pen.size
        let canPlay = board.winner == nil && !board.isFull && !match.isBotTurn
        return ZStack {
            SheetBack(info: info)
            PaperWear(life: life, seed: info.day.jdn, isBack: true)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    ctx.translateBy(x: 6, y: 6)
                    pen.grid(ctx)
                    if let aim { target(ctx, pen, aim) }
                    for (i, c) in match.moves.dropLast().enumerated() { pen.stamp(ctx, c, i) }
                }
                // Nới khung ra để nét kẻ ngoài cùng không bị xén.
                .padding(-6)
                if let last = match.moves.last {
                    // Quân vừa đi được viết ra trước mắt, và có vệt mờ để dễ thấy.
                    Circle().fill(pen.ink(match.moves.count - 1).opacity(0.13))
                        .frame(width: cell, height: cell).position(pen.center(last))
                    InkStroke(path: pen.mark(last, match.moves.count - 1), color: pen.ink(match.moves.count - 1), width: cell * 0.09, isStill: reduceMotion)
                        .id(match.moves)
                }
                if board.winner != nil {
                    InkStroke(path: pen.strike(board.winningCells), color: Pen.inks[1].color.opacity(0.75), width: cell * 0.1, isStill: reduceMotion, delay: 0.3)
                        .id(match.moves.count)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(point(size, cell), including: canPlay ? .all : .none)
            .accessibilityChildren {
                VStack(spacing: 0) {
                    ForEach(0..<CaroBoard.rows, id: \.self) { y in
                        HStack(spacing: 0) {
                            ForEach(0..<CaroBoard.cols, id: \.self) { x in
                                let c = y * CaroBoard.cols + x
                                Rectangle()
                                    .accessibilityLabel("Hàng \(y + 1) cột \(x + 1), \(["trống", "X", "O"][Int(board.cells[c])])")
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityAction { if canPlay { play(c) } }
                            }
                        }
                    }
                }
            }
        }
        .frame(width: width, height: width * PaperMesh.ratio)
        .clipShape(TornSheet(seed: info.day.jdn, depth: 5))
        .compositingGroup()
        .shadow(color: .black.opacity(0.4), radius: 10, y: 7)
    }

    /// Ngón tay che mất ô, nên chạm xuống chỉ nhắm; nhấc tay mới đi. Kéo ra ngoài bàn cờ thì thôi.
    private func point(_ size: CGSize, _ cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                let x = Int((v.location.x / cell).rounded(.down)), y = Int((v.location.y / cell).rounded(.down))
                aim = (0..<CaroBoard.cols).contains(x) && (0..<CaroBoard.rows).contains(y) ? y * CaroBoard.cols + x : nil
            }
            .onEnded { _ in
                if let aim { play(aim) }
                aim = nil
            }
    }

    /// Ô đang nhắm: tô nhạt cả hàng cả cột, vì ngón tay che mất ô.
    private func target(_ ctx: GraphicsContext, _ pen: CaroInk, _ c: Int) {
        let cell = pen.cell, x = CGFloat(c % CaroBoard.cols) * cell, y = CGFloat(c / CaroBoard.cols) * cell
        let next = match.moves.count, color = pen.ink(next)
        ctx.fill(Path(CGRect(x: x, y: 0, width: cell, height: pen.size.height)), with: .color(color.opacity(0.07)))
        ctx.fill(Path(CGRect(x: 0, y: y, width: pen.size.width, height: cell)), with: .color(color.opacity(0.07)))
        if !match.moves.contains(c) {
            ctx.stroke(pen.mark(c, next), with: .color(color.opacity(0.4)), style: StrokeStyle(lineWidth: cell * 0.09, lineCap: .round))
        }
    }
}

/// Nét mực tự viết ra khi hiện lên.
private struct InkStroke: View {
    var path: Path
    var color: Color
    var width: CGFloat
    var isStill: Bool
    var delay = 0.0
    @State private var done = 0.0

    var body: some View {
        path.trim(from: 0, to: isStill ? 1 : done)
            .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            .onAppear { withAnimation(.easeInOut(duration: 0.28).delay(delay)) { done = 1 } }
            .allowsHitTesting(false)
    }
}

/// Nét bút của ván cờ, tính theo cỡ một ô.
struct CaroInk {
    var seed: Int
    var cell: CGFloat
    /// Một ô rộng bằng chừng này tờ giấy.
    static let share = 0.094
    var size: CGSize { CGSize(width: cell * CGFloat(CaroBoard.cols), height: cell * CGFloat(CaroBoard.rows)) }

    func side(_ index: Int) -> Int { index % 2 + 1 }
    func ink(_ index: Int) -> Color { Pen.inks[side(index) == 1 ? 2 : 0].color }
    func center(_ c: Int) -> CGPoint {
        CGPoint(x: (CGFloat(c % CaroBoard.cols) + 0.5) * cell, y: (CGFloat(c / CaroBoard.cols) + 0.5) * cell)
    }

    /// Tay kẻ nên lệch đi một chút, nhưng cùng một chỗ thì lần nào cũng lệch như nhau.
    func wobble(_ a: Int, _ b: Int) -> CGFloat { CGFloat(DayInfo.mod(a &* 7919 &+ b &* 104_729 &+ seed &* 31, 101)) / 50 - 1 }

    func grid(_ ctx: GraphicsContext) {
        var lines = Path()
        for i in 0...CaroBoard.cols {
            let x = CGFloat(i) * cell
            lines.move(to: CGPoint(x: x + wobble(i, 1), y: 0))
            lines.addQuadCurve(to: CGPoint(x: x + wobble(i, 2), y: size.height), control: CGPoint(x: x + wobble(i, 3) * 1.5, y: size.height / 2))
        }
        for i in 0...CaroBoard.rows {
            let y = CGFloat(i) * cell
            lines.move(to: CGPoint(x: 0, y: y + wobble(i, 4)))
            lines.addQuadCurve(to: CGPoint(x: size.width, y: y + wobble(i, 5)), control: CGPoint(x: size.width / 2, y: y + wobble(i, 6) * 1.5))
        }
        ctx.stroke(lines, with: .color(Pen.inks[0].color.opacity(0.34)), lineWidth: 1)
    }

    func stamp(_ ctx: GraphicsContext, _ c: Int, _ index: Int) {
        ctx.stroke(mark(c, index), with: .color(ink(index)), style: StrokeStyle(lineWidth: cell * 0.09, lineCap: .round, lineJoin: .round))
    }

    func mark(_ c: Int, _ index: Int) -> Path {
        let o = center(c), r = cell * 0.29, w = cell * 0.05
        func at(_ x: CGFloat, _ y: CGFloat, _ k: Int) -> CGPoint { CGPoint(x: o.x + x * r + wobble(c, k) * w, y: o.y + y * r + wobble(c, k + 9) * w) }
        var path = Path()
        if side(index) == 1 {
            path.move(to: at(-1, -1, 1))
            path.addQuadCurve(to: at(1, 1, 2), control: at(0.1, -0.1, 3))
            path.move(to: at(1, -1, 4))
            path.addQuadCurve(to: at(-1, 1, 5), control: at(-0.1, -0.1, 6))
        } else {
            // Vòng tròn viết tay: khép lại hơi quá chỗ bắt đầu.
            let start = -1.9 + Double(wobble(c, 7)) * 0.4, wide = 1.05 + wobble(c, 8) * 0.07
            for i in 0...26 {
                let a = start - Double(i) / 24 * 2 * .pi, k = 1 + CGFloat(i) * 0.004
                let p = CGPoint(x: o.x + cos(a) * r * wide * k, y: o.y + sin(a) * r * k)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
        return path
    }

    func strike(_ cells: [Int]) -> Path {
        guard let first = cells.first, let last = cells.last else { return Path() }
        let a = center(first), b = center(last), d = hypot(b.x - a.x, b.y - a.y)
        let ux = (b.x - a.x) / d * cell * 0.45, uy = (b.y - a.y) / d * cell * 0.45
        var path = Path()
        path.move(to: CGPoint(x: a.x - ux, y: a.y - uy))
        path.addLine(to: CGPoint(x: b.x + ux, y: b.y + uy))
        return path
    }
}

/// Ván cờ đã lưu, chỉ để xem.
struct CaroLayer: View {
    var match: CaroMatch
    var seed: Int

    var body: some View {
        Canvas { ctx, paper in
            let pen = CaroInk(seed: seed, cell: paper.width * CaroInk.share)
            ctx.translateBy(x: (paper.width - pen.size.width) / 2, y: (paper.height - pen.size.height) / 2)
            pen.grid(ctx)
            for (i, c) in match.moves.enumerated() { pen.stamp(ctx, c, i) }
            let won = CaroBoard(moves: match.moves).winningCells
            if !won.isEmpty { ctx.stroke(pen.strike(won), with: .color(Pen.inks[1].color.opacity(0.75)), lineWidth: pen.cell * 0.1) }
        }
    }
}

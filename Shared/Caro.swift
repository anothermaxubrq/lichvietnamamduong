import Foundation

/// Bàn cờ ca rô kẻ trên mặt sau tờ lịch. Năm quân liền nhau là thắng, bị đối phương chặn cả hai đầu thì không tính;
/// từ sáu quân trở lên thì chặn cũng thắng. Mép giấy không phải là quân chặn.
struct CaroBoard {
    static let cols = 10, rows = 14, count = cols * rows

    /// Năm ô liền nhau, cùng hai ô ở hai đầu (-1 là đã ra ngoài giấy).
    struct Window { var cells: [Int]; var before: Int; var after: Int }

    static let windows: [Window] = {
        var all: [Window] = []
        func cell(_ x: Int, _ y: Int) -> Int { (0..<cols).contains(x) && (0..<rows).contains(y) ? y * cols + x : -1 }
        for (dx, dy) in [(1, 0), (0, 1), (1, 1), (1, -1)] {
            for y in 0..<rows {
                for x in 0..<cols where cell(x + 4 * dx, y + 4 * dy) >= 0 {
                    all.append(Window(cells: (0..<5).map { cell(x + $0 * dx, y + $0 * dy) },
                                      before: cell(x - dx, y - dy), after: cell(x + 5 * dx, y + 5 * dy)))
                }
            }
        }
        return all
    }()

    /// Các cửa sổ có chứa ô, và các cửa sổ mà ô nằm ở đầu.
    static let inside: [[Int]] = (0..<count).map { c in windows.indices.filter { windows[$0].cells.contains(c) } }
    static let touching: [[Int]] = (0..<count).map { c in inside[c] + windows.indices.filter { windows[$0].before == c || windows[$0].after == c } }

    /// 0 là trống, 1 là quân đi trước (X), 2 là quân đi sau (O).
    private(set) var cells = [Int8](repeating: 0, count: CaroBoard.count)
    /// Điểm thế cờ của từng bên, và số cửa sổ chỉ thiếu một quân là thắng; cập nhật dần theo nước đi.
    private(set) var score = [0, 0, 0]
    private(set) var fours = [0, 0, 0]
    private(set) var fives = [0, 0, 0]
    private(set) var filled = 0

    init(moves: [Int] = []) {
        for (i, c) in moves.enumerated() { place(c, i % 2 == 0 ? 1 : 2) }
    }

    /// Bên đang có quân trong cửa sổ và số quân, hoặc nil nếu cửa sổ này không còn thắng được cho ai.
    private func holder(_ w: Window) -> (side: Int, count: Int)? {
        var side: Int8 = 0, n = 0
        for c in w.cells where cells[c] != 0 {
            if side != 0 && cells[c] != side { return nil }
            side = cells[c]
            n += 1
        }
        guard n > 0 else { return nil }
        let foe = 3 - side
        if w.before >= 0 && w.after >= 0 && cells[w.before] == foe && cells[w.after] == foe { return nil }
        return (Int(side), n)
    }

    private static let worth = [0, 1, 9, 60, 420, 0]

    private mutating func tally(_ c: Int, _ sign: Int) {
        for i in Self.touching[c] {
            guard let h = holder(Self.windows[i]) else { continue }
            score[h.side] += sign * Self.worth[h.count]
            if h.count == 4 { fours[h.side] += sign }
            if h.count == 5 { fives[h.side] += sign }
        }
    }

    mutating func place(_ c: Int, _ side: Int) {
        tally(c, -1)
        cells[c] = Int8(side)
        tally(c, 1)
        filled += 1
    }

    mutating func clear(_ c: Int) {
        tally(c, -1)
        cells[c] = 0
        tally(c, 1)
        filled -= 1
    }

    var isFull: Bool { filled == Self.count }
    var winner: Int? { fives[1] > 0 ? 1 : fives[2] > 0 ? 2 : nil }

    /// Các ô của hàng thắng, để gạch một đường qua. Hàng dài hơn năm thì lấy trọn hàng.
    var winningCells: [Int] {
        var found: [Int] = []
        for w in Self.windows { if let h = holder(w), h.count == 5 { if found.isEmpty || !Set(found).isDisjoint(with: w.cells) && Self.isInLine(found, w.cells) { found += w.cells.filter { !found.contains($0) } } } }
        return found.sorted()
    }

    private static func isInLine(_ a: [Int], _ b: [Int]) -> Bool { a[1] - a[0] == b[1] - b[0] }

    // MARK: Cho máy tính nước đi

    /// Các ô phải đi ngay để không thua: lấp chỗ thiếu, hoặc chặn nốt đầu còn lại.
    func blocks(against foe: Int) -> [Int] {
        var out: Set<Int> = []
        for w in Self.windows {
            guard let h = holder(w), h.side == foe, h.count == 4 else { continue }
            for c in w.cells + [w.before, w.after] where c >= 0 && cells[c] == 0 { out.insert(c) }
        }
        return out.sorted()
    }

    func finish(for side: Int) -> Int? {
        for w in Self.windows {
            if let h = holder(w), h.side == side, h.count == 4 { return w.cells.first { cells[$0] == 0 } }
        }
        return nil
    }

    /// Ô trống đáng đi nhất, hay nhất trước.
    func candidates(for side: Int, limit: Int) -> [(cell: Int, value: Int)] {
        let mine = [1, 10, 70, 500, 9000], foe = [0, 7, 45, 320, 6000]
        var out: [(cell: Int, value: Int)] = []
        for c in 0..<Self.count where cells[c] == 0 {
            var value = 0, isNear = false
            for i in Self.inside[c] {
                guard let h = holder(Self.windows[i]) else { continue }
                isNear = true
                value += h.side == side ? mine[h.count] : foe[h.count]
            }
            if isNear { out.append((c, value)) }
        }
        return Array(out.sorted { $0.value > $1.value }.prefix(limit))
    }
}

/// Ván cờ đang chơi, lưu lại để rời đi rồi quay lại vẫn còn.
struct CaroMatch: Codable, Equatable {
    enum Rival: Int, Codable, CaseIterable { case friend, gentle, strong }

    var moves: [Int] = []
    var rival = Rival.friend
    /// Máy đi trước thì máy cầm X.
    var botStarts = false
    /// Số ván đã chơi xong hoặc bỏ dở trên tờ giấy này.
    var games: Int?

    /// Đã có nét mực trên giấy. Mở ra mà chưa đi quân nào thì vẫn là tờ trắng.
    var isInked: Bool { !moves.isEmpty || (games ?? 0) > 0 }

    private static let key = "caro"

    static func forget(in defaults: UserDefaults) { defaults.removeObject(forKey: key) }

    static func load(from defaults: UserDefaults) -> CaroMatch {
        guard let data = defaults.data(forKey: key), let match = try? JSONDecoder().decode(CaroMatch.self, from: data),
              match.moves.allSatisfy({ (0..<CaroBoard.count).contains($0) }), Set(match.moves).count == match.moves.count else { return CaroMatch() }
        return match
    }

    func save(to defaults: UserDefaults) { defaults.set(try? JSONEncoder().encode(self), forKey: Self.key) }

    var side: Int { moves.count % 2 == 0 ? 1 : 2 }
    var botSide: Int? { rival == .friend ? nil : botStarts ? 1 : 2 }
    var isOver: Bool { let b = CaroBoard(moves: moves); return b.winner != nil || b.isFull }
    var isBotTurn: Bool { side == botSide && !isOver }

    /// Đánh với máy thì lùi về nước trước của mình.
    mutating func undo() {
        guard canUndo else { return }
        moves.removeLast()
        while let botSide, side == botSide, !moves.isEmpty { moves.removeLast() }
    }

    var canUndo: Bool { moves.count > (botStarts && rival != .friend ? 1 : 0) }

    /// Ván mới với máy thì đổi lượt đi trước.
    mutating func restart() {
        if rival != .friend && !moves.isEmpty { botStarts.toggle() }
        if !moves.isEmpty { games = (games ?? 0) + 1 }
        moves = []
    }
}

enum CaroBot {
    /// Nước đi của máy. `gentle` nhìn một nước và đôi khi lơ đãng; `strong` tính trước nhiều nước trong hạn thời gian.
    static func move(on board: CaroBoard, side: Int, rival: CaroMatch.Rival, seconds: Double = 0.7) -> Int {
        guard board.filled > 0 else { return CaroBoard.rows / 2 * CaroBoard.cols + CaroBoard.cols / 2 }
        if let win = board.finish(for: side) { return win }
        let blocks = board.blocks(against: 3 - side)
        var picks = board.candidates(for: side, limit: rival == .gentle ? 5 : 14)
        if !blocks.isEmpty {
            // Chỗ lấp vào hàng của địch đáng giá hơn chỗ chặn đầu, trừ khi tính sâu thấy khác.
            let ranked = board.candidates(for: side, limit: CaroBoard.count).filter { blocks.contains($0.cell) }
            if !ranked.isEmpty { picks = ranked }
        }
        guard let first = picks.first else { return board.cells.firstIndex(of: 0) ?? 0 }
        if rival == .gentle {
            guard blocks.isEmpty else { return first.cell }
            let near = picks.filter { $0.value * 10 >= first.value * 6 }
            return near.randomElement()!.cell
        }
        var search = Search(board: board, deadline: Date.now.addingTimeInterval(seconds))
        var best = first.cell, order = picks.map(\.cell)
        for depth in 1...8 {
            guard let result = search.root(order, side: side, depth: depth) else { break }
            best = result.cell
            order.removeAll { $0 == best }
            order.insert(best, at: 0)
            if abs(result.value) > Search.win / 2 { break }
        }
        return best
    }

    private struct Search {
        static let win = 1_000_000
        var board: CaroBoard
        var deadline: Date
        var nodes = 0
        var isOut = false

        mutating func root(_ cells: [Int], side: Int, depth: Int) -> (cell: Int, value: Int)? {
            var best = (cell: cells[0], value: -Self.win * 2)
            for c in cells {
                board.place(c, side)
                let value = -look(3 - side, depth - 1, -Self.win * 2, -best.value, 1)
                board.clear(c)
                if isOut { return nil }
                if value > best.value { best = (c, value) }
            }
            return best
        }

        private mutating func look(_ side: Int, _ depth: Int, _ low: Int, _ high: Int, _ ply: Int) -> Int {
            nodes += 1
            if nodes % 64 == 0 && Date.now > deadline { isOut = true }
            if isOut { return 0 }
            let foe = 3 - side
            if board.fives[foe] > 0 { return ply - Self.win }
            if board.isFull { return 0 }
            if board.fours[side] > 0 { return Self.win - ply - 1 }
            let isForced = board.fours[foe] > 0
            // Đang bị dọa thắng thì tính tiếp cho hết, không dừng giữa chừng.
            if depth <= 0 && (!isForced || ply > 14) { return board.score[side] * 5 / 4 - board.score[foe] }
            let cells = isForced ? board.blocks(against: foe) : board.candidates(for: side, limit: 9).map(\.cell)
            var low = low, best = -Self.win * 2
            for c in cells {
                board.place(c, side)
                let value = -look(foe, depth - (isForced ? 0 : 1), -high, -low, ply + 1)
                board.clear(c)
                if isOut { return 0 }
                best = max(best, value)
                low = max(low, value)
                if low >= high { break }
            }
            return cells.isEmpty ? 0 : best
        }
    }
}

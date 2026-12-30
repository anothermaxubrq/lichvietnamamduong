import PencilKit
import SwiftUI

/// Chơi với lịch: chồng tờ đã xé. Mỗi tờ viết được ở mặt sau, vò ném sọt rác, hoặc gấp máy bay.
/// Tờ nào cũng như giấy thật: mặt sau chỉ dùng vào một việc, vò rồi thì không gấp máy bay được nữa.
/// Chữ và ván cờ thì không trò nào làm mất.
struct PlayScreen: View {
    var range: ClosedRange<Int>
    var design: Design

    private enum Mode { case pile, write, toss, plane, caro }

    @State private var current: Int?
    @State private var mode = Mode.pile
    @State private var notes: [BackNotes.Note] = []
    @State private var lives: [Int: SheetLife] = [:]
    /// Việc vừa chọn mà tờ này không làm được.
    @State private var refused: SheetLife.Use?
    @State private var asksCrumple = false
    @State private var showsNotes = false
    @State private var skin: PaperSkin?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let store = BackNotes()

    init(range: ClosedRange<Int>, design: Design) {
        self.range = range
        self.design = design
        _current = State(initialValue: range.upperBound)
    }

    private var day: SolarDay { SolarDay(jdn: current ?? range.upperBound) }
    private func life(_ jdn: Int) -> SheetLife { lives[jdn] ?? SheetLife() }
    private func hasNote(_ jdn: Int) -> Bool { notes.contains { $0.day.jdn == jdn } }
    private func refusal(_ use: SheetLife.Use, _ jdn: Int) -> String? { life(jdn).refusal(use, hasNote: hasNote(jdn)) }

    private func reload() {
        notes = store.all()
        lives = store.lives()
    }

    private func mark(_ change: (inout SheetLife) -> Void) {
        var life = store.life(day)
        change(&life)
        store.save(life, day)
    }

    var body: some View {
        ZStack {
            WallBackground().ignoresSafeArea()
            switch mode {
            case .pile: pile.transition(.opacity)
            case .write: BackWriter(info: DayInfo(day), design: design, store: store, onClose: back).transition(.opacity)
            case .toss: if let skin { TossGame(skin: skin, seed: day.jdn, isCrumpled: life(day.jdn).isCrumpled, onCrumple: { mark { $0.crumpled = true } }, onClose: back).transition(.opacity) }
            case .caro: CaroGame(info: DayInfo(day), design: design, store: store, onClose: back).transition(.opacity)
            case .plane: if let skin { PlaneGame(skin: skin, isFolded: life(day.jdn).isFolded, onFold: { mark { $0.folded = true } }, onClose: back).transition(.opacity) }
            }
        }
        .foregroundStyle(Color.paper)
        .environment(\.colorScheme, .light)
        .statusBarHidden(mode == .toss || mode == .plane)
        // Nền tường tối nên chữ trên thanh trạng thái phải sáng, kể cả sau khi trò chơi vừa ẩn nó đi.
        .preferredColorScheme(mode == .write ? nil : .dark)
        .onAppear {
            store.adoptOldCaro(from: BlocStore().defaults, onto: SolarDay(jdn: range.upperBound))
            reload()
        }
        .alert(refusalTitle, isPresented: Binding(get: { refused != nil }, set: { if !$0 { refused = nil } }), presenting: refused) { use in
            if let other = other(for: use) {
                Button("Lấy tờ khác") { withAnimation { current = other } }
                Button("Thôi", role: .cancel) {}
            } else {
                Button("Được rồi", role: .cancel) {}
            }
        } message: { use in Text(refusalMessage(use)) }
        .alert("Vò tờ này nhé?", isPresented: $asksCrumple) {
            Button("Vò luôn", role: .destructive) { open(.toss) }
            Button("Thôi", role: .cancel) {}
        } message: {
            Text("Vò rồi thì giấy nhàu luôn, không gấp máy bay được nữa. \(hasNote(day.jdn) ? "Chữ" : "Ván cờ") ở mặt sau vẫn còn, mở ra vẫn xem được.")
        }
        .sheet(isPresented: $showsNotes) {
            NoteList(notes: notes) { picked in
                current = min(max(picked.jdn, range.lowerBound), range.upperBound)
            }
            .preferredColorScheme(.light)
        }
    }

    // MARK: Tờ này không làm được

    private var refusalTitle: String {
        switch refused {
        case .write: "Tờ này kẻ ca rô rồi"
        case .caro: "Tờ này viết rồi"
        case .plane: "Tờ này nhàu rồi"
        default: ""
        }
    }

    private func refusalMessage(_ use: SheetLife.Use) -> String {
        let why = switch use {
        case .write: "Mặt sau hết chỗ viết."
        case .caro: "Mặt sau có chữ, kẻ ô lên thì không đọc được nữa."
        case .plane: "Giấy nhàu thì gấp máy bay không bay được."
        case .toss: ""
        }
        return other(for: use) != nil ? "\(why) Lấy một tờ khác nhé." : "\(why) Mai có tờ mới, bạn để dành nhé."
    }

    /// Tờ gần nhất làm được việc đó, ưu tiên tờ còn nguyên.
    private func other(for use: SheetLife.Use) -> Int? {
        let near = range.filter { refusal(use, $0) == nil }.sorted { abs($0 - day.jdn) < abs($1 - day.jdn) }
        return near.first { life($0) == SheetLife() && !hasNote($0) } ?? near.first
    }

    private func start(_ use: SheetLife.Use) {
        if refusal(use, day.jdn) != nil { refused = use; return }
        switch use {
        case .write: open(.write)
        case .caro: open(.caro)
        case .plane: open(.plane)
        case .toss:
            let life = life(day.jdn)
            if !life.isCrumpled && (life.hasCaro || hasNote(day.jdn)) { asksCrumple = true } else { open(.toss) }
        }
    }

    private func back() {
        reload()
        withAnimation(.easeInOut(duration: 0.25)) { mode = .pile }
    }

    private func open(_ next: Mode) {
        if next == .toss || next == .plane { skin = snapshot() }
        withAnimation(.easeInOut(duration: 0.25)) { mode = next }
    }

    private func snapshot() -> PaperSkin? {
        let info = DayInfo(day), life = store.life(day), size = CGSize(width: 300, height: 300 * PaperMesh.ratio)
        func image(_ view: some View) -> CGImage? {
            let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height).environment(\.colorScheme, .light))
            renderer.scale = 3
            return renderer.cgImage
        }
        guard let front = image(SheetFace(info: info, design: design).background { SheetPaper(info: info, design: design) }
                  .overlay { PaperWear(life: life, seed: day.jdn) }),
              let back = image(SheetBack(info: info)
                  .overlay { PaperWear(life: life, seed: day.jdn, isBack: true) }
                  .overlay { if let caro = life.caro { CaroLayer(match: caro, seed: day.jdn) } }
                  .overlay { NoteLayer(text: store.text(day), drawing: store.drawing(day)) })
        else { return nil }
        return PaperSkin(front: front, back: back)
    }

    // MARK: Chồng giấy

    private var pile: some View {
        GeometryReader { g in
            // Duo mở ra: chồng giấy một bên, các nút một bên, chia đúng ở bản lề.
            let half = g.leadingHalf
            VStack(spacing: 0) {
                header
                if let half {
                    HStack(spacing: 0) {
                        carousel.frame(width: half)
                            // Tờ kế bên không được trôi sang phần của các nút.
                            .mask {
                                HStack(spacing: 0) {
                                    Rectangle()
                                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 36)
                                }
                                .padding(.vertical, -200).padding(.leading, -200)
                            }
                        VStack(spacing: 18) { caption; actions }.padding(.horizontal, 24).frame(maxWidth: .infinity)
                    }
                } else {
                    carousel
                    VStack(spacing: 14) { caption; actions }.padding(.horizontal, 20).padding(.bottom, 12)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            RoundButton(icon: "xmark", label: "Đóng") { dismiss() }
            Spacer()
            Text("Chơi với lịch").font(.system(size: 19, weight: .bold, design: .serif)).accessibilityAddTraits(.isHeader)
            Spacer()
            RoundButton(icon: "text.magnifyingglass", label: "Tìm tờ đã viết") { showsNotes = true }
        }
        .padding(.horizontal, 12)
    }

    private var carousel: some View {
        GeometryReader { g in
            let width = min(g.size.width * 0.72, (g.size.height - 50) / PaperMesh.ratio), side = max(0, (g.size.width - width) / 2)
            let noted = Set(notes.map(\.day.jdn))
            ScrollView(.horizontal) {
                LazyHStack(spacing: 14) {
                    ForEach(range, id: \.self) { jdn in
                        card(jdn, width: width, isNoted: noted.contains(jdn))
                            .scrollTransition(axis: .horizontal) { view, phase in
                                view.rotationEffect(.degrees(reduceMotion ? 0 : phase.value * 7), anchor: .bottom)
                                    .offset(y: reduceMotion ? 0 : abs(phase.value) * 18)
                                    .scaleEffect(1 - abs(phase.value) * 0.08)
                            }
                    }
                }
                .scrollTargetLayout()
                .frame(height: g.size.height)
            }
            .contentMargins(.horizontal, side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $current)
            .defaultScrollAnchor(.trailing)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private func card(_ jdn: Int, width: CGFloat, isNoted: Bool) -> some View {
        let info = DayInfo(SolarDay(jdn: jdn)), life = life(jdn)
        let badges = (isNoted ? ["pencil.line"] : []) + (life.hasCaro ? ["grid"] : []) + (life.isFolded && !life.isCrumpled ? ["paperplane"] : [])
        return Button {
            if jdn == current { start(life.hasCaro && !isNoted ? .caro : .write) } else { withAnimation { current = jdn } }
        } label: {
            SheetFace(info: info, design: design)
                .background { SheetPaper(info: info, design: design) }
                .overlay { PaperWear(life: life, seed: jdn) }
                .clipShape(TornSheet(seed: jdn, depth: 5))
                .frame(width: width, height: width * PaperMesh.ratio)
                .overlay(alignment: .bottomTrailing) {
                    HStack(spacing: 6) {
                        ForEach(badges, id: \.self) { icon in
                            Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.paper)
                                .frame(width: 40, height: 40).background(design.tone(info), in: .circle)
                        }
                    }
                    .offset(x: 10, y: 10)
                }
                .compositingGroup()
                .shadow(color: .black.opacity(0.4), radius: 10, y: 7)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(info.spoken + (isNoted ? " Mặt sau đã viết." : "") + (life.hasCaro ? " Mặt sau có ván ca rô." : "")
            + (life.isFolded ? " Đã gấp máy bay." : "") + (life.isCrumpled ? " Đã vò." : ""))
        .accessibilityHint(life.hasCaro && !isNoted ? "Mở ván ca rô" : "Viết mặt sau")
    }

    /// Tờ này đã qua chuyện gì.
    private var story: String? {
        let life = life(day.jdn)
        let paper = life.isCrumpled ? "Tờ này đã vò, mở ra vẫn xem được" : life.isFolded ? "Tờ này đã gấp máy bay, phóng lại lúc nào cũng được" : nil
        guard life.hasCaro, let caro = life.caro else { return paper }
        switch CaroBoard(moves: caro.moves).winner {
        case 1: return "Ván ca rô, X thắng"
        case 2: return "Ván ca rô, O thắng"
        default: return "Ván ca rô đang chơi dở"
        }
    }

    private var caption: some View {
        let note = notes.first { $0.day == day }
        let text = note.map { $0.text.isEmpty ? "Mặt sau có hình vẽ" : $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return Text(text ?? story ?? (range.count == BlocStore.gift ? "Tặng bạn \(BlocStore.gift) tờ để chơi. Từ mai, tờ nào xé rồi cũng nằm ở đây." : "Mặt sau còn trắng"))
            .font(.system(size: 15, weight: .medium, design: .serif))
            .lineLimit(2, reservesSpace: true).multilineTextAlignment(.center)
            .opacity(0.9)
    }

    private var actions: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                action("pencil.line", "Viết mặt sau", .write)
                action("grid", "Cờ ca rô", .caro)
            }
            GridRow {
                action("trash", life(day.jdn).isCrumpled ? "Ném sọt" : "Vò ném sọt", .toss)
                action("paperplane", life(day.jdn).isFolded && !life(day.jdn).isCrumpled ? "Phóng máy bay" : "Gấp máy bay", .plane)
            }
        }
        .frame(maxWidth: 460)
    }

    private func action(_ icon: String, _ title: String, _ use: SheetLife.Use) -> some View {
        let refusal = refusal(use, day.jdn)
        return Button { start(use) } label: {
            HStack(spacing: 9) {
                Image(systemName: icon).font(.system(size: 19, weight: .semibold)).frame(height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 15, weight: .bold))
                    if let refusal { Text(refusal).font(.system(size: 12, weight: .medium)) }
                }
                .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(design.tone(DayInfo(day)))
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(Color.paper.opacity(refusal == nil ? 1 : 0.62), in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

extension GeometryProxy {
    /// Bề rộng nửa trái tính tới bản lề của Duo, hoặc nil nếu màn hình không đủ rộng để chia đôi.
    var leadingHalf: CGFloat? {
        guard size.width > max(600, size.height) else { return nil }
        return (size.width + safeAreaInsets.leading + safeAreaInsets.trailing) / 2 - safeAreaInsets.leading
    }
}

struct RoundButton: View {
    var icon: String
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// Các tờ đã viết, tìm theo chữ.
private struct NoteList: View {
    var notes: [BackNotes.Note]
    var onPick: (SolarDay) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let found = query.isEmpty ? notes : notes.filter { $0.text.localizedStandardContains(query) || date($0.day).contains(query) }
        NavigationStack {
            List(found) { note in
                Button {
                    onPick(note.day)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(date(note.day)).font(.system(size: 15, weight: .bold, design: .serif)).foregroundStyle(DayInfo(note.day).ink)
                        Text(note.text.isEmpty ? "Hình vẽ" : note.text).lineLimit(2).foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .overlay {
                if notes.isEmpty {
                    ContentUnavailableView("Chưa có tờ nào có chữ", systemImage: "pencil.line", description: Text("Viết vào mặt sau một tờ lịch, rồi tìm lại ở đây."))
                } else if found.isEmpty {
                    ContentUnavailableView("Không tìm thấy", systemImage: "magnifyingglass", description: Text("Thử chữ khác, hoặc ngày như 30/12."))
                }
            }
            .scrollContentBackground(.hidden)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm chữ hoặc ngày")
            .navigationTitle("Tờ đã viết")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } } }
        }
        .tint(.ink)
        .environment(\.colorScheme, .light)
        .presentationBackground { PaperBackground(seed: 3).ignoresSafeArea() }
    }

    private func date(_ day: SolarDay) -> String { "\(DayInfo.weekdays[day.weekday]), \(PersonalSettings.short(day))" }
}

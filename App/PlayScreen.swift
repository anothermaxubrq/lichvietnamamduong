import PencilKit
import SwiftUI

/// Chơi với lịch: chồng tờ đã xé. Mỗi tờ viết được ở mặt sau, vò ném sọt rác, hoặc gấp máy bay.
/// Trò chơi chỉ dùng ảnh chụp tờ giấy, nên không trò nào đụng tới chữ đã viết.
struct PlayScreen: View {
    var range: ClosedRange<Int>
    var design: Design

    private enum Mode { case pile, write, toss, plane }

    @State private var current: Int?
    @State private var mode = Mode.pile
    @State private var notes: [BackNotes.Note] = []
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

    var body: some View {
        ZStack {
            WallBackground().ignoresSafeArea()
            switch mode {
            case .pile: pile.transition(.opacity)
            case .write: BackWriter(info: DayInfo(day), design: design, store: store, onClose: back).transition(.opacity)
            case .toss: if let skin { TossGame(skin: skin, seed: day.jdn, onClose: back).transition(.opacity) }
            case .plane: if let skin { PlaneGame(skin: skin, onClose: back).transition(.opacity) }
            }
        }
        .foregroundStyle(Color.paper)
        .environment(\.colorScheme, .light)
        .statusBarHidden(mode == .toss || mode == .plane)
        .onAppear { notes = store.all() }
        .sheet(isPresented: $showsNotes) {
            NoteList(notes: notes) { picked in
                current = min(max(picked.jdn, range.lowerBound), range.upperBound)
            }
        }
    }

    private func back() {
        notes = store.all()
        withAnimation(.easeInOut(duration: 0.25)) { mode = .pile }
    }

    private func open(_ next: Mode) {
        if next != .write { skin = snapshot() }
        withAnimation(.easeInOut(duration: 0.25)) { mode = next }
    }

    private func snapshot() -> PaperSkin? {
        let info = DayInfo(day), size = CGSize(width: 300, height: 300 * PaperMesh.ratio)
        func image(_ view: some View) -> CGImage? {
            let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height).environment(\.colorScheme, .light))
            renderer.scale = 3
            return renderer.cgImage
        }
        guard let front = image(SheetFace(info: info, design: design).background { PaperBackground(seed: day.jdn) }),
              let back = image(SheetBack(info: info, design: design).overlay { NoteLayer(text: store.text(day), drawing: store.drawing(day)) })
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
        let info = DayInfo(SolarDay(jdn: jdn))
        return Button {
            if jdn == current { open(.write) } else { withAnimation { current = jdn } }
        } label: {
            SheetFace(info: info, design: design)
                .background { PaperBackground(seed: jdn) }
                .clipShape(TornSheet(seed: jdn, depth: 5))
                .frame(width: width, height: width * PaperMesh.ratio)
                .overlay(alignment: .bottomTrailing) {
                    if isNoted {
                        Image(systemName: "pencil.line").font(.system(size: 17, weight: .bold)).foregroundStyle(Color.paper)
                            .frame(width: 40, height: 40).background(info.ink, in: .circle).offset(x: 10, y: 10)
                    }
                }
                .compositingGroup()
                .shadow(color: .black.opacity(0.4), radius: 10, y: 7)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(info.spoken + (isNoted ? " Mặt sau đã viết." : ""))
        .accessibilityHint("Viết mặt sau")
    }

    private var caption: some View {
        let note = notes.first { $0.day == day }
        let text = note.map { $0.text.isEmpty ? "Mặt sau có hình vẽ" : $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return Text(text ?? (range.count == 1 ? "Tặng bạn tờ đầu tiên. Từ mai, tờ nào xé rồi cũng nằm ở đây." : "Mặt sau còn trắng"))
            .font(.system(size: 15, weight: .medium, design: .serif))
            .lineLimit(2, reservesSpace: true).multilineTextAlignment(.center)
            .opacity(0.9)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            action("pencil.line", "Viết mặt sau") { open(.write) }
            action("trash", "Vò ném sọt") { open(.toss) }
            action("paperplane", "Gấp máy bay") { open(.plane) }
        }
        .frame(maxWidth: 460)
    }

    private func action(_ icon: String, _ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 21, weight: .semibold)).frame(height: 26)
                Text(title).font(.system(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(DayInfo(day).ink)
            .frame(maxWidth: .infinity).frame(height: 74)
            .background(Color.paper, in: .rect(cornerRadius: 14))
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

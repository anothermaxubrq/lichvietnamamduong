import PencilKit
import SwiftUI

enum Pen {
    static let inks: [(name: String, color: Color)] = [
        ("Mực xanh", Color(red: 0.10, green: 0.20, blue: 0.52)), ("Mực đen", Color(red: 0.13, green: 0.12, blue: 0.12)), ("Mực đỏ", .inks[0]),
    ]
    /// Cỡ chữ và lề tính theo bề rộng tờ giấy, để màn hình nào cũng xuống dòng gần như nhau.
    static func font(_ width: CGFloat) -> Font { .system(size: width * 0.056, weight: .medium, design: .serif) }
    static func margin(_ width: CGFloat) -> CGFloat { width * 0.06 }
    /// Nét vẽ được lưu theo tờ giấy rộng chừng này.
    static let canvas: CGFloat = 1000
}

/// Chữ và nét vẽ đã lưu, chỉ để xem.
struct NoteLayer: View {
    var text: String
    var drawing: Data?

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Text(text).font(Pen.font(g.size.width)).foregroundStyle(Pen.inks[0].color)
                    .padding(.horizontal, Pen.margin(g.size.width) + 5).padding(.vertical, Pen.margin(g.size.width) + 8)
                if let drawing = drawing.flatMap({ try? PKDrawing(data: $0) }) {
                    Image(uiImage: image(drawing)).resizable()
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            .clipped()
        }
    }

    private func image(_ drawing: PKDrawing) -> UIImage {
        var image = UIImage()
        // PencilKit tự đảo màu mực theo nền tối, mà giấy thì luôn sáng.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: CGRect(x: 0, y: 0, width: Pen.canvas, height: Pen.canvas * PaperMesh.ratio), scale: 1)
        }
        return image
    }
}

/// Lật tờ lịch lại để viết hoặc vẽ. Viết tới đâu lưu tới đó.
struct BackWriter: View {
    var info: DayInfo
    var design: Design
    var store: BackNotes
    var onClose: () -> Void

    private let life: SheetLife
    @State private var text: String
    @State private var drawing: PKDrawing
    @State private var isDrawing = false
    @State private var ink = 0
    @State private var isErasing = false
    @State private var undos = 0
    @State private var isFlipped = false
    @State private var keyboardTop = CGFloat.infinity
    @State private var hasFailed = false
    @FocusState private var isTyping: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(info: DayInfo, design: Design, store: BackNotes, onClose: @escaping () -> Void) {
        self.info = info
        self.design = design
        self.store = store
        self.onClose = onClose
        life = store.life(info.day)
        _text = State(initialValue: store.text(info.day))
        _drawing = State(initialValue: store.drawing(info.day).flatMap { try? PKDrawing(data: $0) } ?? PKDrawing())
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                RoundButton(icon: "chevron.left", label: "Về chồng lịch", action: onClose)
                Spacer()
                Text("Mặt sau \(info.weekday), \(PersonalSettings.short(info.day))").font(.system(size: 16, weight: .bold, design: .serif))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Button("Xong") { if isTyping { isTyping = false } else { onClose() } }
                    .font(.system(size: 16, weight: .bold)).frame(minWidth: 52, minHeight: 44)
            }
            .padding(.horizontal, 12)
            GeometryReader { g in
                // Duo mở ra: tờ giấy nằm trọn một bên bản lề, bút mực bên kia.
                let half = g.leadingHalf, room = CGSize(width: half ?? g.size.width, height: g.size.height - (half == nil ? 52 : 8))
                let width = min(room.width - 32, room.height / PaperMesh.ratio, 560)
                sheet(width: width, height: width * PaperMesh.ratio, visible: keyboardTop - g.frame(in: .global).minY - 10)
                    .frame(width: room.width, height: room.height, alignment: .top)
                tools.frame(width: half.map { g.size.width - $0 } ?? g.size.width)
                    .frame(width: g.size.width, height: g.size.height, alignment: half == nil ? .bottom : .trailing)
            }
            .padding(.bottom, 8)
        }
        .ignoresSafeArea(.keyboard)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            withAnimation(.easeOut(duration: 0.25)) { keyboardTop = frame.height < 80 ? .infinity : frame.minY }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardTop = .infinity }
        }
        .onChange(of: text) { if !store.save(text: text, info.day) { hasFailed = true } }
        .onChange(of: drawing) {
            if !store.save(drawing: drawing.strokes.isEmpty ? nil : drawing.dataRepresentation(), info.day) { hasFailed = true }
        }
        .alert("Chưa lưu được", isPresented: $hasFailed) {} message: {
            Text("iPhone có thể đã hết chỗ trống. Chữ vẫn còn trên màn hình này, bạn dọn bớt chỗ rồi viết tiếp nhé.")
        }
        .onAppear {
            if reduceMotion { isFlipped = true } else {
                withAnimation(.easeInOut(duration: 0.55).delay(0.1)) { isFlipped = true }
            }
        }
    }

    private func sheet(width: CGFloat, height: CGFloat, visible: CGFloat) -> some View {
        ZStack {
            page(width: width, height: height, visible: visible)
                .rotation3DEffect(.degrees(isFlipped ? 0 : 180), axis: (0, 1, 0), perspective: 0.4)
                .modifier(ShownAfterHalf(turn: isFlipped ? 1 : 0, isBack: true))
            SheetFace(info: info, design: design)
                .background { SheetPaper(info: info, design: design) }
                .overlay { PaperWear(life: life, seed: info.day.jdn) }
                .clipShape(TornSheet(seed: info.day.jdn, depth: 5))
                .rotation3DEffect(.degrees(isFlipped ? -180 : 0), axis: (0, 1, 0), perspective: 0.4)
                .modifier(ShownAfterHalf(turn: isFlipped ? 1 : 0, isBack: false))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(width: width, height: height)
        .shadow(color: .black.opacity(0.4), radius: 10, y: 7)
    }

    private func page(width: CGFloat, height: CGFloat, visible: CGFloat) -> some View {
        let margin = Pen.margin(width)
        return ZStack(alignment: .topLeading) {
            SheetBack(info: info)
            PaperWear(life: life, seed: info.day.jdn, isBack: true)
            if text.isEmpty && drawing.strokes.isEmpty && !isDrawing {
                Text("Viết gì đó vào đây").font(Pen.font(width)).foregroundStyle(Pen.inks[0].color.opacity(0.35))
                    .padding(.horizontal, margin + 5).padding(.vertical, margin + 8)
                    .accessibilityHidden(true)
            }
            TextEditor(text: $text)
                .focused($isTyping)
                .font(Pen.font(width))
                .foregroundStyle(Pen.inks[0].color)
                .tint(Pen.inks[0].color)
                .scrollContentBackground(.hidden)
                .padding(margin)
                // Bàn phím che nửa dưới tờ giấy, nên chữ chỉ cuộn trong phần còn thấy.
                .frame(height: max(120, min(height, visible)))
                .allowsHitTesting(!isDrawing)
                .accessibilityLabel("Chữ ở mặt sau")
            InkCanvas(drawing: $drawing, width: width, color: UIColor(Pen.inks[ink].color), isErasing: isErasing, isActive: isDrawing, undos: undos)
                .allowsHitTesting(isDrawing)
                .accessibilityHidden(!isDrawing)
        }
        .clipShape(TornSheet(seed: info.day.jdn, depth: 5))
    }

    private var tools: some View {
        HStack(spacing: 0) {
            Picker("Cách viết", selection: $isDrawing) {
                Text("Gõ chữ").tag(false)
                Text("Vẽ tay").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(width: 136)
            .background(Color.paper.opacity(0.85), in: .capsule)
            .onChange(of: isDrawing) { isTyping = false }
            Spacer(minLength: 4)
            if isDrawing {
                ForEach(Pen.inks.indices, id: \.self) { i in
                    let isOn = ink == i && !isErasing
                    Button { ink = i; isErasing = false } label: {
                        Circle().fill(Pen.inks[i].color).frame(width: 24, height: 24)
                            .overlay { Circle().strokeBorder(Color.paper, lineWidth: isOn ? 3 : 1) }
                            .scaleEffect(isOn ? 1.2 : 1)
                            .frame(width: 38, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel(Pen.inks[i].name)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
                Button { isErasing.toggle() } label: {
                    Image(systemName: isErasing ? "eraser.fill" : "eraser").font(.system(size: 19, weight: .semibold)).frame(width: 40, height: 44)
                }
                .accessibilityLabel("Tẩy").accessibilityAddTraits(isErasing ? .isSelected : [])
                Button { undos += 1 } label: {
                    Image(systemName: "arrow.uturn.backward").font(.system(size: 17, weight: .semibold)).frame(width: 40, height: 44)
                }
                .accessibilityLabel("Bỏ nét vừa vẽ")
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 460, minHeight: 44)
        .padding(.horizontal, 16)
    }
}

/// Tờ giấy đang lật: quá nửa vòng mới thấy mặt kia.
private struct ShownAfterHalf: ViewModifier, Animatable {
    var turn: Double
    var isBack: Bool
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    func body(content: Content) -> some View { content.opacity((turn > 0.5) == isBack ? 1 : 0) }
}

/// Khung vẽ bằng ngón tay của PencilKit.
private struct InkCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var width: CGFloat
    var color: UIColor
    var isErasing: Bool
    var isActive: Bool
    var undos: Int

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PKCanvasView {
        let view = PKCanvasView()
        view.drawingPolicy = .anyInput
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isScrollEnabled = false
        view.contentInsetAdjustmentBehavior = .never
        view.overrideUserInterfaceStyle = .light
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        let c = context.coordinator
        c.parent = self
        view.isUserInteractionEnabled = isActive
        view.tool = isErasing ? PKEraserTool(.vector) : PKInkingTool(.pen, color: color, width: width * 0.009)
        if c.width != width || c.last != drawing {
            c.width = width
            c.last = drawing
            c.isLoading = true
            let k = width / Pen.canvas
            view.drawing = drawing.transformed(using: CGAffineTransform(scaleX: k, y: k))
            c.isLoading = false
        }
        if c.undos != undos {
            c.undos = undos
            DispatchQueue.main.async { view.undoManager?.undo() }
        }
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: InkCanvas
        var width: CGFloat = 0
        var last: PKDrawing?
        var undos = 0
        var isLoading = false

        init(_ parent: InkCanvas) {
            self.parent = parent
            undos = parent.undos
        }

        func canvasViewDrawingDidChange(_ view: PKCanvasView) {
            guard !isLoading, width > 0 else { return }
            let k = Pen.canvas / width
            let drawing = view.drawing.transformed(using: CGAffineTransform(scaleX: k, y: k))
            guard drawing.strokes.count != last?.strokes.count || drawing != last else { return }
            last = drawing
            parent.drawing = drawing
        }
    }
}

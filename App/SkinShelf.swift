import SwiftUI

/// Một tờ lịch vẽ cỡ thật rồi thu nhỏ, để chữ xếp đúng như trên lốc lịch.
struct SheetThumb: View {
    var info: DayInfo
    var design: Design

    var body: some View {
        GeometryReader { g in
            SheetFace(info: info, design: design)
                .background { SheetPaper(info: info, design: design) }
                .frame(width: 300, height: 426)
                .scaleEffect(g.size.width / 300, anchor: .topLeading)
        }
        .aspectRatio(300 / 426, contentMode: .fit)
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
    }
}

/// Dòng của một bộ trong Cài đặt: ba tờ xòe ra, tên và giá.
struct SetRow: View {
    var item: DesignSet
    var isUsed: Bool
    private let shop = SkinStore.shared

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                ForEach(Array(item.designs.prefix(3).enumerated().reversed()), id: \.offset) { i, design in
                    SheetThumb(info: DayInfo(SolarDay(.now)), design: design).frame(width: 58)
                        .rotationEffect(.degrees(Double(i) * 8 - (item.designs.count > 1 ? 8 : 0)), anchor: .bottom)
                        .offset(x: CGFloat(i) * 15 - (item.designs.count > 1 ? 15 : 0))
                }
            }
            .frame(width: 104, height: 96)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.system(size: 18, weight: .bold, design: .serif))
                Text(item.tagline).font(.subheadline).foregroundStyle(.secondary)
                Text(status).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bộ \(item.name). \(item.tagline) \(status)")
    }

    private var status: String {
        if isUsed { return "Đang dùng" }
        if item.designs[0].productID == nil { return "Miễn phí" }
        if shop.isUsable(item.designs[0]) { return "Đã mua" }
        return shop.price(item.designs[0]) ?? "Xem thử"
    }
}

/// Xem thử một bộ: chọn thiết kế, xem vài tờ trong năm và widget. Chưa mua thì lịch và widget không đổi.
struct SetDetail: View {
    var item: DesignSet
    @Binding var design: Design
    /// Thiết kế đang xem, chưa chắc đã dùng.
    @State private var shown: Design
    @Bindable private var shop = SkinStore.shared
    @Environment(\.scenePhase) private var scenePhase

    init(item: DesignSet, design: Binding<Design>) {
        self.item = item
        _design = design
        _shown = State(initialValue: item.designs.contains(design.wrappedValue) ? design.wrappedValue : item.designs[0])
    }

    var body: some View {
        let today = SolarDay(.now)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if item.designs.count > 1 { DesignPicker(designs: item.designs, design: $shown).padding(.horizontal, 20) }
                ScrollView(.horizontal) {
                    HStack(spacing: 16) {
                        ForEach([today] + item.samples, id: \.jdn) { day in
                            VStack(spacing: 8) {
                                SheetThumb(info: DayInfo(day), design: shown).frame(width: 232)
                                Text(day == today ? "Hôm nay" : DayInfo(day).lunarDate).font(.subheadline)
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Trên màn hình chính").font(.headline)
                    ScrollView(.horizontal) {
                        HStack(spacing: 14) {
                            widget(.small, 158, 158)
                            widget(.medium, 338, 158)
                        }
                        .padding(.vertical, 6)
                    }
                    .scrollIndicators(.hidden).scrollClipDisabled()
                    Text("Máy bay giấy và cục giấy vò cũng đổi theo.")
                }
                .padding(.horizontal, 20)
                if let skin = shown.skin, let credit = skin.spec.credit {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ghi công").font(.headline)
                        Text(credit.text)
                        if let url = URL(string: credit.link) { Link("Xem câu chuyện của bộ chữ", destination: url) }
                        if let license = skin.license { NavigationLink("Giấy phép SIL Open Font License 1.1") { LicensePage(text: license) } }
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.vertical, 14)
        }
        .background { PaperBackground(seed: 3).ignoresSafeArea() }
        .safeAreaInset(edge: .bottom) { counter }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        // Mở trang hay quay lại app thì hỏi lại, không giữ mãi lần lỗi trước.
        .task(id: scenePhase) { if scenePhase == .active { await shop.loadPrices() } }
        .alert("Bộ \(item.name)", isPresented: Binding(get: { shop.message != nil }, set: { if !$0 { shop.message = nil } })) {
            Button("Được rồi", role: .cancel) {}
        } message: { Text(shop.message ?? "") }
    }

    private func widget(_ size: SheetSize, _ w: CGFloat, _ h: CGFloat) -> some View {
        SheetTile(info: DayInfo(SolarDay(.now)), design: shown, size: size)
            .frame(width: w, height: h)
            .background(Color.paperEdge)
            .clipShape(.rect(cornerRadius: 24))
            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
    }

    private var counter: some View {
        VStack(spacing: 8) {
            if shop.isUsable(shown) {
                main(design == shown ? "Đang dùng \(shown.name)" : "Dùng \(shown.name)", isOn: design != shown) { design = shown }
            } else if let price = shop.price(shown) {
                main(shop.isBuying ? "Đang mua" : "Mua \(price)", isOn: !shop.isBuying) {
                    Task { if await shop.buy(shown) { design = shown } }
                }
                Text("Mua một lần\(item.designs.count > 1 ? " được cả \(item.designs.count) thiết kế" : ""), dùng mãi. Đổi máy thì khôi phục lại được.").font(.footnote).foregroundStyle(.secondary)
                Button("Khôi phục giao dịch") { Task { await shop.restore() } }.font(.footnote.weight(.semibold)).disabled(shop.isBuying)
            } else if shop.loading == .failed {
                Text("Chưa lấy được giá từ App Store.").font(.footnote).foregroundStyle(.secondary)
                #if BAN_THU
                Text(shop.problem).font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)
                #endif
                main("Thử lại", isOn: true) { Task { await shop.loadPrices() } }
            } else {
                ProgressView().frame(height: 50)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background { PaperBackground(seed: 3).ignoresSafeArea().shadow(color: .black.opacity(0.15), radius: 4, y: -1) }
    }

    private func main(_ title: String, isOn: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title).font(.system(size: 17, weight: .bold)).foregroundStyle(Color.paper)
                .frame(maxWidth: 420).frame(height: 50)
                .background(Color.ink.opacity(isOn ? 1 : 0.55), in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(!isOn)
    }
}

/// Toàn văn giấy phép của font, giữ nguyên tiếng Anh vì đó là bản có hiệu lực.
private struct LicensePage: View {
    var text: String
    var body: some View {
        ScrollView { Text(text).font(.footnote).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(20) }
            .background { PaperBackground(seed: 3).ignoresSafeArea() }
            .navigationTitle("Giấy phép")
            .navigationBarTitleDisplayMode(.inline)
    }
}

import SwiftUI

/// Dòng ghi chú của tờ lịch. Ngày lễ in trên nền mực, tiết khí in đậm, ngày thường là một câu tục ngữ.
struct NoteLine: View {
    var info: DayInfo
    var design: Design
    /// Tờ hôm qua đang chờ xé thì không đếm ngược, kẻo số ngày bị hiểu sai.
    var isYesterday = false
    var fontSize: CGFloat
    var alignment = TextAlignment.center
    var lines = 2
    /// Đủ chỗ thì đếm ngược nằm dưới câu tục ngữ, không thì thay cho nó.
    var showsBoth = false

    var body: some View {
        let countdowns = isYesterday ? [] : info.countdowns
        VStack(alignment: alignment == .center ? .center : .leading, spacing: fontSize * 0.45) {
            if let holiday = info.holiday {
                HolidayBand(text: holiday, design: design, fontSize: fontSize, ink: design.bandInk(info), paper: design.bandPaper(info))
            } else if let event = info.event {
                Text(event).font(font(.bold))
            } else if countdowns.isEmpty || (showsBoth && countdowns.count == 1 && !(isTight && info.saying.text.contains("\n"))) {
                Text(info.saying.text).font(font(design == .khoi ? .semibold : .regular)).italic(design != .khoi && design.skin?.spec.fonts == nil)
                    .lineLimit(lines)
            }
            if showsBoth || info.event == nil {
                // Hai dòng đếm ngược thì thay cho câu tục ngữ; trùng ngày có lễ thì chỉ giữ dòng đầu.
                ForEach(countdowns.prefix(showsBoth && info.event == nil ? 2 : 1), id: \.self) { line in
                    Text(line).font(font(.bold, scale: showsBoth ? 0.88 : 1)).lineLimit(showsBoth ? 1 : 2)
                }
            }
        }
        .multilineTextAlignment(alignment)
        .minimumScaleFactor(0.65)
    }

    /// Khung ghi chú của skin chỉ đủ hai dòng, nên câu ca dao hai dòng nhường chỗ cho dòng đếm ngược.
    private var isTight: Bool { if case .skin = design { true } else { false } }

    private func font(_ weight: Font.Weight, scale: CGFloat = 1) -> Font {
        design.font(fontSize * scale, weight)
    }
}

/// Tên lễ để trắng trên một dải mực, hình dải theo từng thiết kế.
struct HolidayBand: View {
    var text: String
    var design: Design
    var fontSize: CGFloat
    var ink: Color
    var paper: Color?
    var lines = 2

    var body: some View {
        Text(text)
            .font(design.font(fontSize, design == .khoi ? .black : .bold))
            .lineLimit(lines)
            .minimumScaleFactor(0.65)
            .multilineTextAlignment(.center)
            .padding(.horizontal, fontSize * (design == .khoi ? 0.6 : 1.1))
            .padding(.vertical, fontSize * 0.28)
            // Trên ảnh thì chữ in màu giấy, vì khoét thủng sẽ lộ ảnh bên dưới.
            .foregroundStyle(paper ?? .black)
            .blendMode(paper == nil ? .destinationOut : .normal)
            .background {
                switch design.skin?.spec.band ?? (design == .khoi ? "box" : design == .trang ? "pill" : "ribbon") {
                case "box": Rectangle().fill(ink)
                case "pill": RoundedRectangle(cornerRadius: fontSize).fill(ink)
                default: Ribbon().fill(ink)
                }
            }
            .compositingGroup()
    }
}

/// Dải băng khuyết chữ V ở hai đầu.
private struct Ribbon: Shape {
    func path(in r: CGRect) -> Path {
        let notch = min(r.height * 0.28, 7)
        return Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - notch, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + notch, y: r.midY))
            p.closeSubpath()
        }
    }
}

/// Dòng dưới cùng của widget nhỏ: tên lễ hoặc đếm ngược, ngày thường thì không có.
struct SmallNote: View {
    var info: DayInfo
    var design: Design
    var fontSize: CGFloat

    static func isShown(_ info: DayInfo) -> Bool { info.holidayShort != nil || info.countdownShort != nil }

    var body: some View {
        if let holiday = info.holidayShort {
            HolidayBand(text: holiday, design: design, fontSize: fontSize, ink: design.bandInk(info), paper: design.bandPaper(info), lines: 1)
        } else if let countdown = info.countdownShort {
            Text(countdown)
                .font(design.font(fontSize, .bold))
                .lineLimit(1).minimumScaleFactor(0.65)
        }
    }
}

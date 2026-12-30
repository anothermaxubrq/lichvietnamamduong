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
                HolidayBand(text: holiday, design: design, fontSize: fontSize, ink: info.ink)
            } else if let event = info.event {
                Text(event).font(font(.bold))
            } else if countdowns.isEmpty || (showsBoth && countdowns.count == 1) {
                Text(info.saying.text).font(font(design == .khoi ? .semibold : .regular)).italic(design != .khoi)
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

    private func font(_ weight: Font.Weight, scale: CGFloat = 1) -> Font {
        .system(size: fontSize * scale, weight: weight, design: design == .khoi ? .default : .serif)
    }
}

/// Tên lễ để trắng trên một dải mực, hình dải theo từng thiết kế.
struct HolidayBand: View {
    var text: String
    var design: Design
    var fontSize: CGFloat
    var ink: Color
    var lines = 2

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: design == .khoi ? .black : .bold, design: design == .khoi ? .default : .serif))
            .lineLimit(lines)
            .minimumScaleFactor(0.65)
            .multilineTextAlignment(.center)
            .padding(.horizontal, fontSize * (design == .khoi ? 0.6 : 1.1))
            .padding(.vertical, fontSize * 0.28)
            .blendMode(.destinationOut)
            .background {
                switch design {
                case .moc: Ribbon().fill(ink)
                case .khoi: Rectangle().fill(ink)
                case .trang: RoundedRectangle(cornerRadius: fontSize).fill(ink)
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
            HolidayBand(text: holiday, design: design, fontSize: fontSize, ink: info.ink, lines: 1)
        } else if let countdown = info.countdownShort {
            Text(countdown)
                .font(.system(size: fontSize, weight: .bold, design: design == .khoi ? .default : .serif))
                .lineLimit(1).minimumScaleFactor(0.65)
        }
    }
}

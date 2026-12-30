import SwiftUI

// Mộc: chữ có chân, nhiều khoảng trắng, hai đường kẻ.

/// Bản đầy đủ, vẽ theo khung gốc rộng 300 đơn vị.
struct MocPage: View {
    var info: DayInfo
    /// Bản gần vuông cho widget lớn: số nhỏ hơn, các khoảng cách sít lại.
    var compact = false
    /// Chừa góc trên bên phải cho nút của widget.
    var hidesCorner = false

    var body: some View {
        GeometryReader { g in
            let u = compact ? min(g.size.width / 300, g.size.height / 314) : g.size.width / 300
            VStack(spacing: 0) {
                HStack(spacing: 7 * u) {
                    Text(info.month).part(.month)
                    Spacer()
                    Group {
                        Text(info.year)
                        SealMark().fill(style: FillStyle(eoFill: true)).frame(width: 24 * u, height: 24 * u)
                    }
                    .opacity(hidesCorner ? 0 : 1)
                }
                .font(serif(15 * u, .bold))
                DoubleRule(u: u).padding(.top, 7 * u)
                    .hanging(gap: (compact ? 4 : 6) * u) {
                        if !hidesCorner { RitualMark(info: info, fontSize: (compact ? 9.5 : 11) * u, showsText: true, isRow: true) }
                    }
                Spacer(minLength: 0)
                BigNumber(text: info.number, size: (info.rituals.isEmpty ? (compact ? 130 : 192) : (compact ? 116 : 180)) * u).part(.day)
                Spacer(minLength: 0)
                Text(info.weekday).font(serif((compact ? 22 : 27) * u, .bold)).part(.weekday)
                NoteLine(info: info, design: .moc, isYesterday: hidesCorner, fontSize: (compact ? 11.5 : 13) * u, showsBoth: !compact)
                    .part(.note)
                    .padding(.top, (compact ? 2 : 5) * u)
                    .padding(.horizontal, 12 * u)
                Spacer(minLength: 0)
                Rectangle().frame(height: 0.6 * u)
                bottom(u).padding(.top, (compact ? 8 : 13) * u)
            }
            .padding(EdgeInsets(top: (compact ? 19 : 25) * u, leading: 22 * u, bottom: (compact ? 13 : 20) * u, trailing: 22 * u))
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }

    private func bottom(_ u: CGFloat) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4 * u) {
                BigNumber(text: String(info.lunar.day), size: 40 * u)
                Text(info.lunarMonth).font(serif(11.5 * u, .bold))
            }
            .part(.lunar)
            .frame(maxWidth: .infinity, alignment: .leading)
            MoonMark(info: info, size: (compact ? 38 : 46) * u).part(.moon)
            VStack(alignment: .trailing, spacing: 1.5 * u) {
                Text("Ngày \(info.canChiDay)").font(serif(11.5 * u, .bold))
                Text("Tháng \(info.canChiMonth)")
                Text("Năm \(info.canChiYear)")
            }
            .font(serif(10.5 * u, .medium))
            .part(.canChi)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func serif(_ size: CGFloat, _ weight: Font.Weight) -> Font { .system(size: size, weight: weight, design: .serif) }
}

struct MocSmall: View {
    var info: DayInfo
    var hidesCorner: Bool
    var body: some View {
        GeometryReader { g in
            let u = g.size.height / 160
            VStack(spacing: 0) {
                HStack {
                    Text(hidesCorner ? info.weekdayShort : info.weekday)
                    Spacer(minLength: 0)
                    Text("Tháng \(info.day.ymd.month)").opacity(hidesCorner ? 0 : 1)
                }
                .font(.system(size: 13 * u, weight: .bold, design: .serif))
                Rectangle().frame(height: 1.2 * u).padding(.top, 5 * u)
                Spacer(minLength: 0)
                BigNumber(text: info.number, size: (!hidesCorner && SmallNote.isShown(info) ? 72 : 88) * u)
                Spacer(minLength: 0)
                HStack(spacing: 5 * u) {
                    MoonMark(info: info, size: 14 * u)
                    Text("\(info.lunar.day) \(info.lunarMonth.lowercased())")
                        .font(.system(size: 12 * u, weight: .semibold, design: .serif))
                        .minimumScaleFactor(0.7)
                    if !hidesCorner { RitualMark(info: info, fontSize: 12 * u) }
                }
                if !hidesCorner {
                    SmallNote(info: info, design: .moc, fontSize: 10.5 * u).padding(.top, 4 * u)
                }
            }
            .lineLimit(1)
            .padding(EdgeInsets(top: 18 * u, leading: 15 * u, bottom: 14 * u, trailing: 15 * u))
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

struct MocMedium: View {
    var info: DayInfo
    var hidesCorner: Bool
    var body: some View {
        GeometryReader { g in
            let u = min(g.size.height / 160, g.size.width / 340)
            let inner = g.size.width - 40 * u - 24 * u
            let left = inner * 0.47
            HStack(spacing: 12 * u) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    BigNumber(text: info.number, size: 112 * u)
                    Spacer(minLength: 0)
                    Text(info.weekday).font(serif(17 * u, .bold))
                }
                .frame(width: left)
                Rectangle().frame(width: 0.8 * u)
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Tháng \(info.day.ymd.month)")
                        Spacer(minLength: 0)
                        Text(info.year).opacity(hidesCorner ? 0 : 1)
                    }
                    .font(serif(13 * u, .bold))
                    Spacer(minLength: 0)
                    HStack(spacing: 8 * u) {
                        MoonMark(info: info, size: 27 * u)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 5 * u) {
                                Text("\(info.lunar.day) \(info.lunarMonth.lowercased())").font(serif(13 * u, .bold))
                                if !hidesCorner { RitualMark(info: info, fontSize: 13 * u) }
                            }
                            Text("Ngày \(info.canChiDay)").font(serif(11 * u, .medium))
                        }
                        .minimumScaleFactor(0.6)
                    }
                    Spacer(minLength: 0)
                    NoteLine(info: info, design: .moc, isYesterday: hidesCorner, fontSize: 11.5 * u, alignment: .leading, lines: 3)
                }
                .frame(width: inner - left)
            }
            .lineLimit(1)
            .padding(EdgeInsets(top: 20 * u, leading: 20 * u, bottom: 16 * u, trailing: 20 * u))
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }

    private func serif(_ size: CGFloat, _ weight: Font.Weight) -> Font { .system(size: size, weight: weight, design: .serif) }
}

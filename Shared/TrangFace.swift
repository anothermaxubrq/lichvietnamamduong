import SwiftUI

// Trăng: con số nằm trong vầng trăng đêm đó, ngày âm được viết đủ chữ.

/// Phần nằm trên vùng tối thì để trắng giấy, phần nằm trên vùng sáng thì in mực.
struct MoonNumber: View {
    var info: DayInfo
    var size: CGFloat

    var body: some View {
        let shade = MoonShade(phase: info.moonPhase)
        ZStack {
            ZStack {
                shade
                number.blendMode(.destinationOut)
            }
            .compositingGroup()
            ZStack {
                number
                shade.blendMode(.destinationOut)
            }
            .compositingGroup()
            Circle().strokeBorder(lineWidth: max(1, size * 0.011))
        }
        .frame(width: size, height: size)
    }

    private var number: some View { BigNumber(text: info.number, size: size * 0.62).part(.day) }
}

private func serif(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font { .system(size: size, weight: weight, design: .serif) }

struct TrangPage: View {
    var info: DayInfo
    var compact = false
    var hidesCorner = false

    var body: some View {
        GeometryReader { g in
            let u = compact ? min(g.size.width / 300, g.size.height / 314) : g.size.width / 300
            VStack(spacing: 0) {
                HStack {
                    Text(info.weekday).part(.weekday)
                    Spacer()
                    Text("Tháng \(info.day.ymd.month), \(info.year)").part(.month).opacity(hidesCorner ? 0 : 1)
                }
                .font(serif((compact ? 14 : 15) * u))
                .hanging(gap: (compact ? 3 : 5) * u) {
                    if !hidesCorner { RitualMark(info: info, fontSize: 10 * u, design: .trang, showsText: true) }
                }
                Spacer(minLength: 0)
                MoonNumber(info: info, size: (compact ? 164 : 222) * u).part(.moon)
                Spacer(minLength: 0)
                Text(info.lunarDate).font(serif((compact ? 18 : 20) * u, .black)).part(.lunar)
                Text("Ngày \(info.canChiDay), tháng \(info.canChiMonth), năm \(info.canChiYear)")
                    .font(serif(10.5 * u, .medium))
                    .part(.canChi)
                    .padding(.top, 4 * u)
                NoteLine(info: info, design: .trang, isYesterday: hidesCorner, fontSize: (compact ? 11 : 12) * u, showsBoth: !compact)
                    .frame(minHeight: compact ? 0 : 30 * u, alignment: .top)
                    .part(.note)
                    .padding(.top, (compact ? 6 : 12) * u)
                if !compact {
                    SealMark().fill(style: FillStyle(eoFill: true)).frame(width: 22 * u, height: 22 * u).padding(.top, 6 * u)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(EdgeInsets(top: (compact ? 18 : 25) * u, leading: 22 * u, bottom: (compact ? 15 : 20) * u, trailing: 22 * u))
            .frame(width: g.size.width, height: g.size.height)
            .overlay {
                if !compact { Rectangle().strokeBorder(lineWidth: 0.8 * u).padding(11 * u) }
            }
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

struct TrangSmall: View {
    var info: DayInfo
    var hidesCorner: Bool
    var body: some View {
        GeometryReader { g in
            let u = g.size.height / 152
            VStack(spacing: 0) {
                HStack {
                    Text(hidesCorner ? info.weekdayShort : info.weekday)
                    Spacer(minLength: 0)
                    Text("Th. \(info.day.ymd.month)").opacity(hidesCorner ? 0 : 1)
                }
                .font(serif(12 * u))
                Spacer(minLength: 0)
                MoonNumber(info: info, size: (!hidesCorner && SmallNote.isShown(info) ? 70 : 87) * u)
                Spacer(minLength: 0)
                HStack(spacing: 4 * u) {
                    Text(info.lunarDate).font(serif(11 * u)).minimumScaleFactor(0.7)
                    if !hidesCorner { RitualMark(info: info, fontSize: 11 * u) }
                }
                if !hidesCorner {
                    SmallNote(info: info, design: .trang, fontSize: 10.5 * u).padding(.top, 4 * u)
                }
            }
            .lineLimit(1)
            .padding(EdgeInsets(top: 14 * u, leading: 15 * u, bottom: 11 * u, trailing: 15 * u))
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

struct TrangMedium: View {
    var info: DayInfo
    var hidesCorner: Bool
    var body: some View {
        GeometryReader { g in
            let u = min(g.size.height / 152, g.size.width / 340)
            let moon = 118 * u
            HStack(spacing: 16 * u) {
                MoonNumber(info: info, size: moon)
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(info.weekday)
                        Spacer(minLength: 0)
                        Text("Tháng \(info.day.ymd.month)").opacity(hidesCorner ? 0 : 1)
                    }
                    .font(serif(13 * u))
                    Spacer(minLength: 0)
                    HStack(spacing: 5 * u) {
                        Text(info.lunarDate).font(serif(16 * u, .black))
                        if !hidesCorner { RitualMark(info: info, fontSize: 14 * u) }
                    }
                    Text("Ngày \(info.canChiDay), năm \(info.canChiYear)").font(serif(11 * u, .medium)).padding(.top, 2 * u)
                    Spacer(minLength: 0)
                    NoteLine(info: info, design: .trang, isYesterday: hidesCorner, fontSize: 11.5 * u, alignment: .leading)
                }
                .minimumScaleFactor(0.7)
                .frame(width: g.size.width - moon - 52 * u)
            }
            .lineLimit(1)
            .padding(EdgeInsets(top: 17 * u, leading: 18 * u, bottom: 15 * u, trailing: 18 * u))
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

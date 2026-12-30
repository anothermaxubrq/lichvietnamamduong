import SwiftUI

// Khối: mảng mực đặc, chữ để trắng giấy, con số nén cao như chữ khắc gỗ.

extension View {
    /// Mảng mực đặc, chữ là lỗ trống nhìn xuống giấy.
    func cutOut(of ink: Color) -> some View {
        blendMode(.destinationOut).background(ink).compositingGroup()
    }
}

private func sans(_ size: CGFloat, _ weight: Font.Weight = .black) -> Font { .system(size: size, weight: weight) }

private extension DayInfo {
    var shortMonth: String { "Tháng \(day.ymd.month)" }
    var shortLunarMonth: String { "Tháng \(lunar.month)" + (lunar.isLeap ? " N" : "") }
}

struct KhoiPage: View {
    var info: DayInfo
    var compact = false
    var hidesCorner = false

    var body: some View {
        GeometryReader { g in
            let u = compact ? min(g.size.width / 300, g.size.height / 314) : g.size.width / 300
            VStack(spacing: 0) {
                HStack(spacing: 8 * u) {
                    Text(info.shortMonth.uppercased()).part(.month)
                    Spacer()
                    Group {
                        Text(info.year)
                        SealMark(hasPlate: false).frame(width: 30 * u, height: 30 * u)
                    }
                    .opacity(hidesCorner ? 0 : 1)
                }
                .font(sans(22 * u))
                .padding(EdgeInsets(top: (compact ? 14 : 20) * u, leading: 20 * u, bottom: (compact ? 8 : 12) * u, trailing: 16 * u))
                .cutOut(of: info.ink)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Text(info.weekday.uppercased()).font(sans((compact ? 25 : 30) * u)).part(.weekday)
                        Spacer(minLength: 0)
                        if !hidesCorner {
                            RitualMark(info: info, fontSize: (compact ? 9.5 : 10.5) * u, design: .khoi, showsText: true)
                                .frame(height: 0)
                        }
                    }
                    Spacer(minLength: 0)
                    if compact {
                        HStack(alignment: .top, spacing: 0) {
                            BigNumber(text: info.number, size: 172 * u, isCondensed: true)
                            Spacer(minLength: 8 * u)
                            side(u).frame(width: 78 * u, height: 124 * u)
                        }
                    } else {
                        BigNumber(text: info.number, size: (hidesCorner || info.countdown == nil ? 216 : 200) * u, isCondensed: true).part(.day)
                            .frame(maxWidth: .infinity)
                        Spacer(minLength: 0)
                        row(u)
                    }
                    Spacer(minLength: 0)
                    Rectangle().frame(height: 4 * u)
                    NoteLine(info: info, design: .khoi, isYesterday: hidesCorner, fontSize: (compact ? 12 : 13) * u, alignment: .leading, showsBoth: !compact)
                        .frame(minHeight: (compact ? 29 : 38) * u, alignment: .top)
                        .part(.note)
                        .padding(.top, (compact ? 6 : 10) * u)
                }
                .padding(EdgeInsets(top: (compact ? 9 : 16) * u, leading: 20 * u, bottom: (compact ? 8 : 16) * u, trailing: 20 * u))
            }
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }

    private func canChi(_ u: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: u) {
            Text("Ngày \(info.canChiDay)")
            Text("Tháng \(info.canChiMonth)")
            Text("Năm \(info.canChiYear)")
        }
        .font(sans(10 * u, .bold))
        .part(.canChi)
    }

    /// Hàng âm lịch dưới con số của bản đầy đủ.
    private func row(_ u: CGFloat) -> some View {
        HStack(spacing: 14 * u) {
            HStack(spacing: 9 * u) {
                BigNumber(text: String(info.lunar.day), size: 42 * u, isCondensed: true)
                VStack(alignment: .leading, spacing: 2 * u) {
                    Text("ÂM LỊCH")
                    Text(info.shortLunarMonth.uppercased())
                }
                .font(sans(11 * u))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44 * u)
            .cutOut(of: info.ink)
            .part(.lunar)
            canChi(u)
        }
        .lineLimit(1)
        .padding(.bottom, 11 * u)
    }

    private func side(_ u: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 4 * u) {
                Text("ÂM LỊCH").font(sans(9 * u))
                BigNumber(text: String(info.lunar.day), size: 50 * u, isCondensed: true)
                Text(info.shortLunarMonth.uppercased()).font(sans(9.5 * u))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7 * u)
            .cutOut(of: info.ink)
            Spacer(minLength: 0)
            canChi(u)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

struct KhoiSmall: View {
    var info: DayInfo
    var hidesCorner: Bool
    var body: some View {
        GeometryReader { g in
            let u = g.size.height / 152
            VStack(spacing: 0) {
                HStack {
                    Text((hidesCorner ? info.weekdayShort : info.weekday).uppercased())
                    Spacer(minLength: 0)
                    Text("T\(info.day.ymd.month)").opacity(hidesCorner ? 0 : 1)
                }
                .font(sans(13 * u))
                .padding(EdgeInsets(top: 15 * u, leading: 15 * u, bottom: 8 * u, trailing: 15 * u))
                .cutOut(of: info.ink)
                Spacer(minLength: 0)
                BigNumber(text: info.number, size: (!hidesCorner && SmallNote.isShown(info) ? 72 : 100) * u, isCondensed: true)
                Spacer(minLength: 0)
                HStack(spacing: 5 * u) {
                    Text("ÂM LỊCH \(info.lunarShort)").font(sans(12 * u))
                    if !hidesCorner { RitualMark(info: info, fontSize: 12 * u) }
                }
                if !hidesCorner {
                    SmallNote(info: info, design: .khoi, fontSize: 10.5 * u).padding(.top, 4 * u).padding(.horizontal, 12 * u)
                }
                Color.clear.frame(height: 11 * u)
            }
            .lineLimit(1)
            .frame(width: g.size.width, height: g.size.height)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

struct KhoiMedium: View {
    var info: DayInfo
    var hidesCorner: Bool
    var body: some View {
        GeometryReader { g in
            let u = min(g.size.height / 152, g.size.width / 340)
            let left = g.size.width * 0.42
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    BigNumber(text: info.number, size: 122 * u, isCondensed: true)
                    Spacer(minLength: 0)
                    Text(info.weekday.uppercased()).font(sans(15 * u))
                }
                .padding(EdgeInsets(top: 14 * u, leading: 0, bottom: 14 * u, trailing: 0))
                .frame(width: left, height: g.size.height)
                .cutOut(of: info.ink)
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(info.shortMonth.uppercased())
                        Spacer(minLength: 0)
                        Text(info.year).opacity(hidesCorner ? 0 : 1)
                    }
                    .font(sans(13 * u))
                    Rectangle().frame(height: 3 * u).padding(.top, 9 * u)
                    Spacer(minLength: 0)
                    HStack(spacing: 6 * u) {
                        Text("ÂM LỊCH \(info.lunarShort)").font(sans(16 * u))
                        if !hidesCorner { RitualMark(info: info, fontSize: 15 * u) }
                    }
                    Text("Ngày \(info.canChiDay), năm \(info.canChiYear)").font(sans(11 * u, .semibold)).padding(.top, 2 * u)
                    Spacer(minLength: 0)
                    NoteLine(info: info, design: .khoi, isYesterday: hidesCorner, fontSize: 11 * u, alignment: .leading, lines: 3)
                }
                .minimumScaleFactor(0.7)
                .padding(EdgeInsets(top: 17 * u, leading: 14 * u, bottom: 13 * u, trailing: 18 * u))
                .frame(width: g.size.width - left, height: g.size.height)
            }
            .lineLimit(1)
            .foregroundStyle(info.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

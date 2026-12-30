import AppIntents
import SwiftUI
import WidgetKit

@main
struct LichVietWidgets: WidgetBundle {
    var body: some Widget {
        BlocWidget()
        LunarWidget()
    }
}

struct TearIntent: AppIntent {
    static let title: LocalizedStringResource = "Giở hoặc xé lịch"
    static let description = IntentDescription("Giở tờ hôm nay lên xem ngày mai, hoặc xé tờ hôm qua.")
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        BlocStore().tap()
        return .result()
    }
}

struct SheetEntry: TimelineEntry {
    let date: Date
    let info: DayInfo
    /// Tờ hôm qua, đang chờ xé.
    let isWaiting: Bool
    let isLifted: Bool
    let design: Design
    let tearsByHand: Bool
}

struct SheetProvider: TimelineProvider {
    /// Widget màn hình khóa luôn hiện đúng hôm nay.
    var alwaysToday = false

    func placeholder(in context: Context) -> SheetEntry { entry(at: .now) }

    func getSnapshot(in context: Context, completion: @escaping (SheetEntry) -> Void) {
        completion(entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SheetEntry>) -> Void) {
        let now = Date.now
        let store = BlocStore()
        store.startIfNeeded(now: now)
        var dates = [now] + (1...4).map { (SolarDay(now) + $0).startDate }
        if !alwaysToday {
            if let end = store.liftEnd(at: now) { dates.append(end) }
            if store.tearsByHand {
                dates += (0...4).map { BlocStore.deadline(on: SolarDay(now) + $0) }.filter { $0 > now }
            }
        }
        completion(Timeline(entries: dates.sorted().map(entry), policy: .atEnd))
    }

    private func entry(at date: Date) -> SheetEntry {
        let store = BlocStore()
        return SheetEntry(date: date, info: DayInfo(alwaysToday ? SolarDay(date) : store.topSheet(at: date)),
                          isWaiting: !alwaysToday && store.isWaiting(at: date),
                          isLifted: !alwaysToday && store.liftEnd(at: date) != nil,
                          design: store.design, tearsByHand: store.tearsByHand)
    }
}

// MARK: Màn hình chính

struct BlocWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Bloc", provider: SheetProvider()) { BlocWidgetView(entry: $0) }
            .configurationDisplayName("Lốc lịch")
            .description("Sáng dậy xé tờ hôm qua. Chạm tờ hôm nay để xem ngày mai.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}

struct BlocWidgetView: View {
    var entry: SheetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        SheetPile(top: entry.info, design: entry.design, size: size, isWaiting: entry.isWaiting, isLifted: entry.isLifted,
                  tearsByHand: entry.tearsByHand, showsPaper: renderingMode == .fullColor)
            .widgetAccentable()
            // Nút trong suốt phủ lên trên, để tờ giấy không bị mờ đi lúc nhấn.
            .overlay {
                Button(intent: TearIntent()) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(action)
            }
            .containerBackground(for: .widget) { Color.paperEdge }
    }

    private var action: String {
        if entry.isWaiting { return entry.isLifted ? "Xé tờ hôm qua" : "Nhấc góc tờ hôm qua" }
        return entry.isLifted ? "Đặt tờ hôm nay xuống" : "Giở xem ngày mai"
    }

    private var size: SheetSize {
        switch family {
        case .systemLarge: .large
        case .systemMedium: .medium
        default: .small
        }
    }
}

// MARK: Màn hình khóa

struct LunarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Lunar", provider: SheetProvider(alwaysToday: true)) { LunarWidgetView(info: $0.info) }
            .configurationDisplayName("Âm lịch")
            .description("Ngày âm trên màn hình khóa.")
            .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct LunarWidgetView: View {
    var info: DayInfo
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Text("\(info.lunarDayName) \(info.lunarMonth.lowercased()) \(info.canChiYear)")
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: -2) {
                        Text("ÂM").font(.system(size: 9, weight: .heavy))
                        Text("\(info.lunar.day)").font(.system(size: 24, weight: .black))
                        Text("Th.\(info.lunar.month)" + (info.lunar.isLeap ? "N" : "")).font(.system(size: 10, weight: .bold))
                    }
                }
            default:
                HStack(spacing: 6) {
                    Text("\(info.lunar.day)").font(.system(size: 36, weight: .black)).kerning(-1).fixedSize()
                    VStack(alignment: .leading, spacing: 0) {
                        Text(info.lunarMonth).font(.system(size: 14, weight: .bold))
                        Text("Năm \(info.canChiYear)").font(.system(size: 13, weight: .medium))
                        Text(info.holidayShort ?? info.ritualText ?? info.termToday ?? info.countdownShort ?? "Ngày \(info.canChiDay)").font(.system(size: 13, weight: .medium))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .containerBackground(for: .widget) { Color.clear }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(info.spoken)
    }
}

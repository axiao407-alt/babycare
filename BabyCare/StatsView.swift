import SwiftUI
import SwiftData
import Charts

enum StatsPeriod: String, CaseIterable, Identifiable {
    case day = "日"
    case week = "周"
    case month = "月"
    var id: String { rawValue }
}

struct StatsView: View {
    @Query(sort: \FeedRecord.startTime) private var feeds: [FeedRecord]
    @Query(sort: \PoopRecord.time) private var poops: [PoopRecord]
    @Query(sort: \CareCheckin.time) private var checkins: [CareCheckin]
    @Query(sort: \VaccineRecord.date) private var vaccines: [VaccineRecord]

    @State private var period: StatsPeriod = .day
    @State private var anchor: Date = .now

    private var range: (start: Date, end: Date) {
        StatsEngine.range(period: period, anchor: anchor)
    }

    private var summary: PeriodSummary {
        StatsEngine.summarize(feeds: feeds, poops: poops, checkins: checkins,
                              vaccines: vaccines, start: range.start, end: range.end)
    }

    private var isCurrent: Bool {
        let now = Date.now
        return now >= range.start && now < range.end
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("周期", selection: $period) {
                        ForEach(StatsPeriod.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)

                    periodNav

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                        GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        StatCard(value: "\(summary.totalML)", label: "总奶量 ml",
                                 icon: "drop.fill", tint: Palette.feed)
                        StatCard(value: "\(summary.feedCount)", label: "喂奶次数",
                                 icon: "number", tint: Palette.berry)
                        StatCard(value: summary.avgInterval > 0 ? Fmt.duration(summary.avgInterval) : "—",
                                 label: "平均间隔", icon: "clock.fill", tint: Palette.sky)
                        StatCard(value: summary.avgDuration > 0 ? Fmt.duration(summary.avgDuration) : "—",
                                 label: "平均用时", icon: "timer", tint: Palette.teal)
                        StatCard(value: "\(summary.poopCount)", label: "便便次数",
                                 icon: "circle.fill", tint: Palette.cocoa)
                        StatCard(value: "\(summary.adCount)/\(summary.daysCount)", label: "AD 打卡天数",
                                 icon: "pills.fill", tint: Palette.amber)
                        StatCard(value: "\(summary.bathCount)", label: "洗澡次数",
                                 icon: "bathtub.fill", tint: Palette.teal)
                        StatCard(value: Fmt.money(summary.vaccineCost), label: "疫苗花费",
                                 icon: "syringe.fill", tint: Palette.violet)
                    }

                    mlChartCard
                    poopChartCard
                    careCard
                }
                .padding(16)
            }
            .background(Palette.bg.ignoresSafeArea())
            .navigationTitle("汇总")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var periodNav: some View {
        HStack {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(Palette.feed)
            }
            Spacer()
            VStack(spacing: 2) {
                Text(periodTitle)
                    .font(.rounded(.headline, weight: .bold))
                    .foregroundStyle(Palette.ink)
                if !isCurrent {
                    Button("回到今天") { anchor = .now }
                        .font(.rounded(.caption, weight: .semibold))
                }
            }
            Spacer()
            Button { shift(1) } label: {
                Image(systemName: "chevron.right.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(isCurrent ? Palette.inkSoft.opacity(0.4) : Palette.feed)
            }
            .disabled(isCurrent)
        }
        .card()
    }

    private var periodTitle: String {
        switch period {
        case .day:
            return Fmt.day(anchor) + (Calendar.current.isDateInToday(anchor) ? " · 今天" : "")
        case .week:
            let end = Calendar.current.date(byAdding: .day, value: -1, to: range.end) ?? range.end
            return "\(Fmt.shortDay(range.start)) – \(Fmt.shortDay(end))"
        case .month:
            return Fmt.month(anchor)
        }
    }

    private func shift(_ dir: Int) {
        let component: Calendar.Component
        switch period {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        }
        anchor = Calendar.current.date(byAdding: component, value: dir, to: anchor) ?? anchor
        haptic(.light)
    }

    private var periodFeeds: [FeedRecord] {
        feeds.filter { $0.isFinished && $0.effectiveDate >= range.start && $0.effectiveDate < range.end }
            .sorted { $0.startTime < $1.startTime }
    }

    private var mlChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: period == .day ? "每次喂奶量" : "每日奶量",
                         trailing: "单位 ml")
            if periodFeeds.isEmpty {
                EmptyState(icon: "chart.bar", text: "这个时段还没有喂奶记录")
            } else {
                Chart {
                    if period == .day {
                        ForEach(periodFeeds) { f in
                            BarMark(
                                x: .value("时间", Fmt.time(f.startTime)),
                                y: .value("奶量", f.consumedML)
                            )
                            .foregroundStyle(Palette.feed.gradient)
                            .cornerRadius(6)
                            .annotation(position: .top) {
                                Text("\(f.consumedML)")
                                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Palette.inkSoft)
                            }
                        }
                    } else {
                        ForEach(summary.dailyML) { d in
                            BarMark(
                                x: .value("日期", d.date, unit: .day),
                                y: .value("奶量", d.value)
                            )
                            .foregroundStyle(Palette.feed.gradient)
                            .cornerRadius(4)
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine().foregroundStyle(Palette.track)
                        AxisValueLabel().font(.system(size: 9, design: .rounded))
                    }
                }
                .chartXAxis {
                    if period == .day {
                        AxisMarks { _ in
                            AxisValueLabel().font(.system(size: 9, design: .rounded))
                        }
                    } else {
                        AxisMarks(values: .stride(by: .day, count: period == .month ? 5 : 1)) { _ in
                            AxisValueLabel(format: .dateTime.day(), centered: true)
                                .font(.system(size: 9, design: .rounded))
                        }
                    }
                }
                .frame(height: 190)
            }
        }
        .card()
    }

    private var poopChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "便便分布", trailing: "共 \(summary.poopCount) 次")
            if summary.poopCount == 0 {
                EmptyState(icon: "circle", text: "这个时段还没有便便记录")
            } else if period == .day {
                let items = poops.filter { $0.time >= range.start && $0.time < range.end }
                VStack(spacing: 6) {
                    ForEach(items) { p in
                        HStack(spacing: 10) {
                            Circle().fill(p.color.swatch).frame(width: 14, height: 14)
                            Text(p.color.rawValue)
                                .font(.rounded(.footnote, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                            Text(p.texture.rawValue)
                                .font(.rounded(.caption))
                                .foregroundStyle(Palette.inkSoft)
                            Spacer()
                            Text(Fmt.time(p.time))
                                .font(.rounded(.footnote))
                                .monospacedDigit()
                                .foregroundStyle(Palette.inkSoft)
                        }
                    }
                }
            } else {
                Chart(summary.dailyPoop) { d in
                    BarMark(
                        x: .value("日期", d.date, unit: .day),
                        y: .value("次数", d.value)
                    )
                    .foregroundStyle(Palette.cocoa.gradient)
                    .cornerRadius(4)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine().foregroundStyle(Palette.track)
                        AxisValueLabel().font(.system(size: 9, design: .rounded))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: period == .month ? 5 : 1)) { _ in
                        AxisValueLabel(format: .dateTime.day(), centered: true)
                            .font(.system(size: 9, design: .rounded))
                    }
                }
                .frame(height: 150)
            }
        }
        .card()
    }

    private var careCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: "护理完成情况")
            careRow("维生素 AD", count: summary.adCount, total: summary.daysCount,
                    tint: Palette.amber, icon: "pills.fill")
            careRow("洗澡", count: summary.bathCount, total: nil,
                    tint: Palette.teal, icon: "bathtub.fill")
            careRow("洗头", count: summary.hairCount, total: nil,
                    tint: Palette.sky, icon: "shower.fill")
        }
        .card()
    }

    private func careRow(_ title: String, count: Int, total: Int?, tint: Color, icon: String) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.14), in: Circle())
                Text(title)
                    .font(.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text(total.map { "\(count)/\($0) 天" } ?? "\(count) 次")
                    .font(.rounded(.footnote, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
            }
            if let total, total > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.track)
                        Capsule().fill(tint.gradient)
                            .frame(width: geo.size.width * min(1, CGFloat(count) / CGFloat(total)))
                    }
                }
                .frame(height: 6)
            }
        }
    }
}
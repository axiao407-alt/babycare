import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \FeedRecord.startTime, order: .reverse) private var feeds: [FeedRecord]
    @Query(sort: \PoopRecord.time, order: .reverse) private var poops: [PoopRecord]
    @Query(sort: \CareCheckin.time, order: .reverse) private var checkins: [CareCheckin]
    @Query private var settingsList: [AppSettings]

    @State private var sheet: RecordSheet?
    @State private var undoKind: CareKind?

    private var settings: AppSettings { settingsList.first ?? AppSettings() }
    private var activeFeed: FeedRecord? { feeds.first { !$0.isFinished } }
    private var lastFinished: FeedRecord? {
        feeds.filter { $0.isFinished }
            .max { ($0.endTime ?? .distantPast) < ($1.endTime ?? .distantPast) }
    }
    private var intervalSeconds: TimeInterval { TimeInterval(settings.feedIntervalMinutes * 60) }
    private var nextFeedDate: Date? {
        lastFinished?.endTime?.addingTimeInterval(intervalSeconds)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    countdownCard
                    feedButton
                    quickTiles
                    todayStrip
                    todayTimeline
                }
                .padding(16)
            }
            .background(background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            let f = FeedRecord(
                                startTime: .now.addingTimeInterval(-900),
                                endTime: .now,
                                preparedML: settings.defaultPreparedML,
                                consumedML: settings.defaultPreparedML
                            )
                            sheet = .feed(f, true)
                        } label: {
                            Label("补记喂奶", systemImage: "drop.fill")
                        }
                        Button {
                            sheet = .poop(PoopRecord(), true)
                        } label: {
                            Label("补记便便", systemImage: "circle.fill")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Palette.feed)
                    }
                }
            }
            .sheet(item: $sheet) { route in
                switch route {
                case .feed(let f, let isNew):
                    FeedEditor(feed: f, isNew: isNew)
                case .poop(let p, let isNew):
                    PoopEditor(poop: p, isNew: isNew)
                case .care(let c):
                    CareEditor(checkin: c)
                case .vaccine(let v, let isNew):
                    VaccineEditor(record: v, isNew: isNew)
                }
            }
            .confirmationDialog(
                "今天已记录\(undoKind?.title ?? "")，要撤销吗？",
                isPresented: Binding(get: { undoKind != nil }, set: { if !$0 { undoKind = nil } }),
                titleVisibility: .visible
            ) {
                Button("撤销今天的打卡", role: .destructive) {
                    if let kind = undoKind {
                        for c in checkins where c.kind == kind && Calendar.current.isDateInToday(c.time) {
                            context.delete(c)
                        }
                        try? context.save()
                        haptic(.light)
                    }
                    undoKind = nil
                }
            }
        }
    }

    private var background: some View {
        ZStack {
            Palette.bg
            LinearGradient(
                colors: [Palette.feed.opacity(0.10), .clear],
                startPoint: .top, endPoint: .center
            )
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(settings.babyName)
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(Palette.ink)
                Text("\(Fmt.age(settings.birthday)) · \(Fmt.day(.now))")
                    .font(.rounded(.footnote))
                    .foregroundStyle(Palette.inkSoft)
            }
            Spacer()
        }
    }

    private var countdownCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            let now = tl.date
            HStack(spacing: 18) {
                ZStack {
                    ProgressRing(progress: ringProgress(now), colors: ringColors(now))
                    ringCenter(now)
                }
                .frame(width: 132, height: 132)
                VStack(alignment: .leading, spacing: 7) {
                    ringInfo(now)
                }
                Spacer(minLength: 0)
            }
            .card()
        }
    }

    private func ringProgress(_ now: Date) -> Double {
        if let active = activeFeed {
            return min(1, now.timeIntervalSince(active.startTime) / 1800)
        }
        guard let next = nextFeedDate else { return 0 }
        return min(1, max(0, 1 - next.timeIntervalSince(now) / intervalSeconds))
    }

    private func ringColors(_ now: Date) -> [Color] {
        if activeFeed != nil { return [Palette.teal, Palette.sky, Palette.teal] }
        if let next = nextFeedDate, next <= now { return [Palette.danger, Palette.amber, Palette.danger] }
        return [Palette.feed, Palette.amber, Palette.feed]
    }

    @ViewBuilder
    private func ringCenter(_ now: Date) -> some View {
        if let active = activeFeed {
            VStack(spacing: 2) {
                Text(Fmt.elapsed(now.timeIntervalSince(active.startTime)))
                    .font(.rounded(.title2, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.teal)
                Text("喂奶中")
                    .font(.rounded(.caption2))
                    .foregroundStyle(Palette.inkSoft)
            }
        } else if let next = nextFeedDate {
            if next > now {
                VStack(spacing: 2) {
                    Text(Fmt.countdown(next.timeIntervalSince(now)))
                        .font(.rounded(.title3, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.ink)
                    Text("后喂奶")
                        .font(.rounded(.caption2))
                        .foregroundStyle(Palette.inkSoft)
                }
            } else {
                VStack(spacing: 2) {
                    Text("该喂奶啦")
                        .font(.rounded(.headline, weight: .bold))
                        .foregroundStyle(Palette.danger)
                    Text("逾期 \(Fmt.duration(now.timeIntervalSince(next) / 60))")
                        .font(.rounded(.caption2))
                        .foregroundStyle(Palette.inkSoft)
                }
            }
        } else {
            VStack(spacing: 2) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(Palette.feed)
                Text("等待第一顿")
                    .font(.rounded(.caption2))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
    }

    @ViewBuilder
    private func ringInfo(_ now: Date) -> some View {
        if let active = activeFeed {
            Text("正在喂奶")
                .font(.rounded(.headline, weight: .bold))
                .foregroundStyle(Palette.ink)
            infoLine("开始于", Fmt.time(active.startTime))
            infoLine("已冲奶", "\(active.preparedML) ml")
            Text("喂完点下方按钮结束")
                .font(.rounded(.caption))
                .foregroundStyle(Palette.teal)
        } else if let next = nextFeedDate, let last = lastFinished, let end = last.endTime {
            Text(next <= now ? "到喂奶时间了" : "下次喂奶")
                .font(.rounded(.headline, weight: .bold))
                .foregroundStyle(next <= now ? Palette.danger : Palette.ink)
            infoLine("预计时间", Fmt.time(next))
            infoLine("上次", "\(Fmt.time(end)) · \(last.consumedML) ml")
            infoLine("间隔", Fmt.duration(Double(settings.feedIntervalMinutes)))
        } else {
            Text("还没有喂奶记录")
                .font(.rounded(.headline, weight: .bold))
                .foregroundStyle(Palette.ink)
            Text("点下方大按钮开始计时，喂完再点一下，时长自动算好。")
                .font(.rounded(.caption))
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func infoLine(_ k: String, _ v: String) -> some View {
        HStack(spacing: 6) {
            Text(k)
                .font(.rounded(.caption))
                .foregroundStyle(Palette.inkSoft)
            Text(v)
                .font(.rounded(.caption, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
        }
    }

    private var feedButton: some View {
        Button {
            if let active = activeFeed {
                endFeed(active)
            } else {
                startFeed()
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: activeFeed == nil ? "drop.fill" : "stop.circle.fill")
                    .font(.system(size: 22, weight: .bold))
                Text(activeFeed == nil ? "开始喂奶" : "结束喂奶")
                    .font(.system(.title3, design: .rounded).weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background(
                LinearGradient(
                    colors: activeFeed == nil
                        ? [Palette.feed, Palette.berry]
                        : [Palette.teal, Palette.sky],
                    startPoint: .leading, endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .shadow(color: (activeFeed == nil ? Palette.feed : Palette.teal).opacity(0.35),
                    radius: 12, y: 5)
        }
        .buttonStyle(.plain)
    }

    private var quickTiles: some View {
        HStack(spacing: 10) {
            QuickTile(icon: "circle.fill", title: "便便",
                      subtitle: "今日 \(todayPoopCount) 次", tint: Palette.cocoa) {
                sheet = .poop(PoopRecord(), true)
            }
            QuickTile(icon: CareKind.ad.icon, title: "补AD",
                      subtitle: careDone(.ad) ? "已补" : "未补",
                      tint: CareKind.ad.tint, done: careDone(.ad)) {
                toggleCare(.ad)
            }
            QuickTile(icon: CareKind.bath.icon, title: "洗澡",
                      subtitle: careSubtitle(.bath),
                      tint: CareKind.bath.tint, done: careDone(.bath)) {
                toggleCare(.bath)
            }
            QuickTile(icon: CareKind.hair.icon, title: "洗头",
                      subtitle: careSubtitle(.hair),
                      tint: CareKind.hair.tint, done: careDone(.hair)) {
                toggleCare(.hair)
            }
        }
    }

    private var todayStrip: some View {
        HStack(spacing: 0) {
            stripItem("\(todayML)", "今日奶量 ml", Palette.feed)
            Divider().frame(height: 30)
            stripItem("\(todayFeedCount)", "喂奶次数", Palette.berry)
            Divider().frame(height: 30)
            stripItem("\(todayPoopCount)", "便便次数", Palette.cocoa)
        }
        .card()
    }

    private func stripItem(_ value: String, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.rounded(.title2, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .font(.rounded(.caption2))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }

    private var todayTimeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "今日记录", trailing: "\(todayItems.count) 条")
            if todayItems.isEmpty {
                EmptyState(icon: "moon.stars", text: "今天还没有记录，点上面的按钮开始吧")
                    .card()
            } else {
                VStack(spacing: 4) {
                    ForEach(todayItems) { item in
                        TimelineRow(item: item) { openItem(item) }
                        if item.id != todayItems.last?.id {
                            Divider().opacity(0.5)
                        }
                    }
                }
                .card()
            }
        }
    }

    private var todayItems: [HistoryItem] {
        let cal = Calendar.current
        var items: [HistoryItem] = []
        items += feeds.filter { cal.isDateInToday($0.startTime) }.map { .feed($0) }
        items += poops.filter { cal.isDateInToday($0.time) }.map { .poop($0) }
        items += checkins.filter { cal.isDateInToday($0.time) }.map { .care($0) }
        return items.sorted { $0.date > $1.date }
    }

    private var todayML: Int {
        feeds.filter { $0.isFinished && Calendar.current.isDateInToday($0.effectiveDate) }
            .reduce(0) { $0 + $1.consumedML }
    }
    private var todayFeedCount: Int {
        feeds.filter { $0.isFinished && Calendar.current.isDateInToday($0.effectiveDate) }.count
    }
    private var todayPoopCount: Int {
        poops.filter { Calendar.current.isDateInToday($0.time) }.count
    }

    private func careDone(_ kind: CareKind) -> Bool {
        checkins.contains { $0.kind == kind && Calendar.current.isDateInToday($0.time) }
    }

    private func careSubtitle(_ kind: CareKind) -> String {
        if careDone(kind) { return "今天已洗" }
        guard let last = checkins.first(where: { $0.kind == kind }) else { return "未记录" }
        let d = Fmt.daysSince(last.time)
        return d == 0 ? "今天已洗" : "\(d) 天前"
    }

    private func startFeed() {
        let f = FeedRecord(startTime: .now,
                           preparedML: settings.defaultPreparedML,
                           consumedML: settings.defaultPreparedML)
        context.insert(f)
        try? context.save()
        haptic(.medium)
    }

    private func endFeed(_ f: FeedRecord) {
        f.endTime = .now
        try? context.save()
        rescheduleNextFeed(context: context, settings: settings)
        haptic(.medium)
        sheet = .feed(f, false)
    }

    private func toggleCare(_ kind: CareKind) {
        if careDone(kind) {
            undoKind = kind
        } else {
            context.insert(CareCheckin(kind: kind))
            try? context.save()
            haptic(.light)
        }
    }

    private func openItem(_ item: HistoryItem) {
        switch item {
        case .feed(let f):
            if f.isFinished { sheet = .feed(f, false) } else { endFeed(f) }
        case .poop(let p):
            sheet = .poop(p, false)
        case .care(let c):
            sheet = .care(c)
        case .vaccine(let v):
            sheet = .vaccine(v, false)
        }
    }
}
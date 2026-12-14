import SwiftUI
import SwiftData

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \FeedRecord.startTime, order: .reverse) private var feeds: [FeedRecord]
    @Query(sort: \PoopRecord.time, order: .reverse) private var poops: [PoopRecord]
    @Query(sort: \CareCheckin.time, order: .reverse) private var checkins: [CareCheckin]
    @Query(sort: \VaccineRecord.date, order: .reverse) private var vaccines: [VaccineRecord]
    @Query private var settingsList: [AppSettings]

    @State private var filter = "全部"
    @State private var sheet: RecordSheet?
    @State private var pendingDelete: HistoryItem?

    private let filters = ["全部", "喂奶", "便便", "护理", "疫苗"]
    private var settings: AppSettings { settingsList.first ?? AppSettings() }

    private var allItems: [HistoryItem] {
        var items: [HistoryItem] = []
        if filter == "全部" || filter == "喂奶" { items += feeds.map { .feed($0) } }
        if filter == "全部" || filter == "便便" { items += poops.map { .poop($0) } }
        if filter == "全部" || filter == "护理" { items += checkins.map { .care($0) } }
        if filter == "全部" || filter == "疫苗" { items += vaccines.map { .vaccine($0) } }
        return items.sorted { $0.date > $1.date }
    }

    private var grouped: [(day: Date, items: [HistoryItem])] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: allItems) { cal.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { (day: $0, items: dict[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filters, id: \.self) { f in
                            Button {
                                filter = f
                                haptic(.light)
                            } label: {
                                Text(f)
                                    .font(.rounded(.footnote, weight: .semibold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(filter == f ? Palette.feed : Palette.card,
                                                in: Capsule())
                                    .foregroundStyle(filter == f ? .white : Palette.inkSoft)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }

                if grouped.isEmpty {
                    Spacer()
                    EmptyState(icon: "tray", text: "还没有记录")
                    Spacer()
                } else {
                    List {
                        ForEach(grouped, id: \.day) { group in
                            Section {
                                ForEach(group.items) { item in
                                    TimelineRow(item: item) { open(item) }
                                        .swipeActions(edge: .trailing) {
                                            Button(role: .destructive) {
                                                pendingDelete = item
                                            } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                }
                            } header: {
                                Text(Fmt.day(group.day))
                                    .font(.rounded(.footnote, weight: .bold))
                                    .foregroundStyle(Palette.inkSoft)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Palette.bg.ignoresSafeArea())
            .navigationTitle("历史记录")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $sheet) { route in
                switch route {
                case .feed(let f, let isNew): FeedEditor(feed: f, isNew: isNew)
                case .poop(let p, let isNew): PoopEditor(poop: p, isNew: isNew)
                case .care(let c): CareEditor(checkin: c)
                case .vaccine(let v, let isNew): VaccineEditor(record: v, isNew: isNew)
                }
            }
            .confirmationDialog("确定删除这条记录？",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let item = pendingDelete { delete(item) }
                    pendingDelete = nil
                }
            }
        }
    }

    private func open(_ item: HistoryItem) {
        switch item {
        case .feed(let f): sheet = .feed(f, false)
        case .poop(let p): sheet = .poop(p, false)
        case .care(let c): sheet = .care(c)
        case .vaccine(let v): sheet = .vaccine(v, false)
        }
    }

    private func delete(_ item: HistoryItem) {
        switch item {
        case .feed(let f):
            context.delete(f)
            try? context.save()
            rescheduleNextFeed(context: context, settings: settings)
        case .poop(let p):
            PhotoStore.delete(p.photoName)
            context.delete(p)
            try? context.save()
        case .care(let c):
            context.delete(c)
            try? context.save()
        case .vaccine(let v):
            context.delete(v)
            try? context.save()
        }
        haptic(.light)
    }
}
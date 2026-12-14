import SwiftUI
import SwiftData

struct FeedEditor: View {
    @Bindable var feed: FeedRecord
    let isNew: Bool

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [AppSettings]

    @State private var end: Date
    @State private var confirmDiscard = false

    private var settings: AppSettings { settingsList.first ?? AppSettings() }

    init(feed: FeedRecord, isNew: Bool) {
        self.feed = feed
        self.isNew = isNew
        _end = State(initialValue: feed.endTime ?? .now)
    }

    private var durationMinutes: Double {
        max(0, end.timeIntervalSince(feed.startTime) / 60)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        highlight("喝掉", "\(feed.consumedML) ml", Palette.feed)
                        highlight("用时", Fmt.duration(durationMinutes), Palette.teal)
                        highlight("瓶中剩余", "\(max(0, feed.preparedML - feed.consumedML)) ml",
                                  feed.preparedML - feed.consumedML > 0 ? Palette.amber : Palette.success)
                    }
                    .listRowInsets(EdgeInsets(top: 8, bottom: 8, leading: 12, trailing: 12))
                    .listRowBackground(Color.clear)
                }

                Section("时间") {
                    DatePicker("开始喝", selection: $feed.startTime)
                    DatePicker("喝完", selection: $end)
                    HStack {
                        Text("自动计算")
                            .font(.rounded(.footnote))
                            .foregroundStyle(Palette.inkSoft)
                        Spacer()
                        Text("\(Fmt.time(feed.startTime)) → \(Fmt.time(end)) · \(Fmt.duration(durationMinutes))")
                            .font(.rounded(.footnote, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.ink)
                    }
                }

                Section("奶量") {
                    AmountSelector(title: "喝掉了多少", value: $feed.consumedML,
                                   presets: settings.presetAmounts)
                    Button {
                        feed.consumedML = feed.preparedML
                        haptic(.light)
                    } label: {
                        Label("全部喝完了", systemImage: "checkmark.circle.fill")
                            .font(.rounded(.footnote, weight: .semibold))
                            .foregroundStyle(Palette.success)
                    }
                    AmountSelector(title: "一共冲了多少", value: $feed.preparedML,
                                   presets: settings.presetAmounts)
                }

                Section("快捷标签") {
                    MultiChipRow(options: feedQuickTags, selection: $feed.tags)
                        .listRowInsets(EdgeInsets(top: 8, bottom: 8, leading: 12, trailing: 12))
                }

                Section("备注") {
                    TextField("想记点什么…（可选）", text: $feed.note, axis: .vertical)
                        .lineLimit(2...4)
                }

                if !isNew {
                    Section {
                        Button("删除这条喂奶记录", role: .destructive) { confirmDiscard = true }
                    }
                }
            }
            .navigationTitle(isNew ? "补记喂奶" : "喂奶记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .fontWeight(.semibold)
                }
            }
            .confirmationDialog(
                isNew ? "放弃这次补记？" : "删除这条喂奶记录？",
                isPresented: $confirmDiscard, titleVisibility: .visible
            ) {
                Button(isNew ? "放弃" : "删除", role: .destructive) {
                    if !isNew {
                        context.delete(feed)
                        try? context.save()
                        rescheduleNextFeed(context: context, settings: settings)
                    }
                    dismiss()
                }
            }
        }
    }

    private func highlight(_ label: String, _ value: String, _ tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.rounded(.headline, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.rounded(.caption2))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func save() {
        if end < feed.startTime { end = feed.startTime }
        feed.endTime = end
        feed.consumedML = min(feed.consumedML, feed.preparedML)
        if isNew { context.insert(feed) }
        try? context.save()
        rescheduleNextFeed(context: context, settings: settings)
        haptic(.light)
        dismiss()
    }
}
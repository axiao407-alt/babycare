import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]
    @Query private var feeds: [FeedRecord]
    @Query private var poops: [PoopRecord]
    @Query private var checkins: [CareCheckin]
    @Query private var vaccines: [VaccineRecord]

    @State private var newPreset = ""
    @State private var exportURL: URL?

    private var settings: AppSettings { settingsList.first ?? AppSettings() }

    private var adTimeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(from: DateComponents(hour: settings.adHour,
                                                           minute: settings.adMinute)) ?? .now
            },
            set: { newValue in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                settings.adHour = c.hour ?? 9
                settings.adMinute = c.minute ?? 0
                NotificationManager.shared.scheduleAD(hour: settings.adHour,
                                                      minute: settings.adMinute,
                                                      enabled: settings.notifyAD)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("宝宝信息") {
                    HStack {
                        Text("小名")
                        Spacer()
                        TextField("宝宝小名", text: Bindable(settings).babyName)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(Palette.inkSoft)
                    }
                    DatePicker("出生日期", selection: Bindable(settings).birthday,
                               in: ...Date.now, displayedComponents: .date)
                }

                Section("喂奶") {
                    Stepper(value: Bindable(settings).feedIntervalMinutes, in: 60...360, step: 15) {
                        HStack {
                            Text("喂奶间隔")
                            Spacer()
                            Text(Fmt.duration(Double(settings.feedIntervalMinutes)))
                                .font(.rounded(.subheadline, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.feed)
                        }
                    }
                    .onChange(of: settings.feedIntervalMinutes) {
                        rescheduleNextFeed(context: context, settings: settings)
                    }
                    Stepper(value: Bindable(settings).defaultPreparedML, in: 30...300, step: 10) {
                        HStack {
                            Text("默认冲奶量")
                            Spacer()
                            Text("\(settings.defaultPreparedML) ml")
                                .font(.rounded(.subheadline, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.feed)
                        }
                    }
                    ForEach(settings.presetAmounts, id: \.self) { p in
                        HStack {
                            Text("\(p) ml")
                                .font(.rounded(.subheadline))
                                .monospacedDigit()
                            Spacer()
                            Button {
                                settings.presetAmounts.removeAll { $0 == p }
                                try? context.save()
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(Palette.danger.opacity(0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack {
                        TextField("添加快捷奶量，如 210", text: $newPreset)
                            .keyboardType(.numberPad)
                        Button("添加") {
                            if let v = Int(newPreset.trimmingCharacters(in: .whitespaces)),
                               v > 0, v <= 600, !settings.presetAmounts.contains(v) {
                                settings.presetAmounts.append(v)
                                settings.presetAmounts.sort()
                                try? context.save()
                            }
                            newPreset = ""
                        }
                        .disabled(Int(newPreset) == nil)
                    }
                }

                Section("本地提醒（不联网）") {
                    Toggle("到点提醒喂奶", isOn: Bindable(settings).notifyFeed)
                        .onChange(of: settings.notifyFeed) {
                            rescheduleNextFeed(context: context, settings: settings)
                        }
                    Toggle("每天提醒补 AD", isOn: Bindable(settings).notifyAD)
                        .onChange(of: settings.notifyAD) {
                            NotificationManager.shared.scheduleAD(
                                hour: settings.adHour, minute: settings.adMinute,
                                enabled: settings.notifyAD)
                        }
                    if settings.notifyAD {
                        DatePicker("AD 提醒时间", selection: adTimeBinding,
                                   displayedComponents: .hourAndMinute)
                    }
                }

                Section("外观") {
                    Picker("模式", selection: Bindable(settings).appearanceRaw) {
                        Text("跟随系统").tag("system")
                        Text("浅色").tag("light")
                        Text("深色").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }

                Section("数据备份") {
                    if let exportURL {
                        ShareLink(item: exportURL) {
                            Label("导出全部记录（CSV）", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button {
                        exportURL = CSVExporter.export(feeds: feeds, poops: poops,
                                                       care: checkins, vaccines: vaccines)
                    } label: {
                        Label("重新生成备份文件", systemImage: "arrow.clockwise")
                    }
                    Text("共 \(feeds.count) 条喂奶 · \(poops.count) 条便便 · \(checkins.count) 条打卡 · \(vaccines.count) 条疫苗。导出走系统分享面板，由你决定存到哪里，App 本身不联网。")
                        .font(.rounded(.caption))
                        .foregroundStyle(Palette.inkSoft)
                }

                Section("关于") {
                    Text("奶芽 · 纯离线婴儿护理记录")
                        .font(.rounded(.subheadline, weight: .semibold))
                    Text("本应用不含任何网络代码、第三方 SDK 或统计上报。所有记录与照片只保存在这台 iPhone 的本地沙盒中，删除 App 即全部清除。")
                        .font(.rounded(.caption))
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if exportURL == nil {
                    exportURL = CSVExporter.export(feeds: feeds, poops: poops,
                                                   care: checkins, vaccines: vaccines)
                }
            }
        }
    }
}
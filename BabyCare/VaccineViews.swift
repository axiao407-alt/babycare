import SwiftUI
import SwiftData

struct VaccineView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \VaccineRecord.date, order: .reverse) private var records: [VaccineRecord]
    @Query private var settingsList: [AppSettings]

    @State private var sheet: RecordSheet?
    @State private var pendingDelete: VaccineRecord?

    private var settings: AppSettings { settingsList.first ?? AppSettings() }

    private var totalCost: Double { records.reduce(0) { $0 + $1.cost } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryCard
                    planSection("免疫规划（免费）", plans: VaccinePlan.all.filter { !$0.isPaid })
                    planSection("自费可选", plans: VaccinePlan.all.filter { $0.isPaid })
                    recordsSection
                    Text("月龄仅供参考，具体接种时间以门诊安排为准。")
                        .font(.rounded(.caption2))
                        .foregroundStyle(Palette.inkSoft)
                        .frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .background(Palette.bg.ignoresSafeArea())
            .navigationTitle("疫苗")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $sheet) { route in
                if case .vaccine(let v, let isNew) = route {
                    VaccineEditor(record: v, isNew: isNew)
                }
            }
            .confirmationDialog("删除这条接种记录？",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let v = pendingDelete {
                        context.delete(v)
                        try? context.save()
                    }
                    pendingDelete = nil
                }
            }
        }
    }

    private var summaryCard: some View {
        HStack(spacing: 0) {
            VStack(spacing: 3) {
                Text("\(records.count)")
                    .font(.rounded(.title, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.violet)
                Text("已接种剂次")
                    .font(.rounded(.caption2))
                    .foregroundStyle(Palette.inkSoft)
            }
            .frame(maxWidth: .infinity)
            Divider().frame(height: 34)
            VStack(spacing: 3) {
                Text(Fmt.money(totalCost))
                    .font(.rounded(.title, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.amber)
                Text("累计花费")
                    .font(.rounded(.caption2))
                    .foregroundStyle(Palette.inkSoft)
            }
            .frame(maxWidth: .infinity)
        }
        .card()
    }

    private func planSection(_ title: String, plans: [VaccinePlan]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: title)
            ForEach(plans) { plan in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(plan.name)
                            .font(.rounded(.subheadline, weight: .bold))
                            .foregroundStyle(Palette.ink)
                        Spacer()
                        Text(plan.isPaid ? "自费" : "免费")
                            .font(.rounded(.caption2, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((plan.isPaid ? Palette.amber : Palette.success).opacity(0.14),
                                        in: Capsule())
                            .foregroundStyle(plan.isPaid ? Palette.amber : Palette.success)
                    }
                    ForEach(Array(plan.doses.enumerated()), id: \.offset) { _, dose in
                        doseRow(plan: plan, dose: dose)
                    }
                }
                .card()
            }
        }
    }

    private func record(for plan: VaccinePlan, dose: VaccineDose) -> VaccineRecord? {
        records.first { $0.name == plan.name && $0.dose == dose.label }
    }

    private func dueDate(_ dose: VaccineDose) -> Date {
        Calendar.current.date(byAdding: .month, value: dose.months, to: settings.birthday) ?? .now
    }

    @ViewBuilder
    private func doseRow(plan: VaccinePlan, dose: VaccineDose) -> some View {
        let rec = record(for: plan, dose: dose)
        let due = dueDate(dose)
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dose.label)
                    .font(.rounded(.footnote, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Text(dose.months == 0 ? "出生时" : "\(dose.months) 月龄")
                    .font(.rounded(.caption2))
                    .foregroundStyle(Palette.inkSoft)
            }
            Spacer()
            if let rec {
                Button {
                    sheet = .vaccine(rec, false)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("\(Fmt.shortDay(rec.date)) · \(Fmt.money(rec.cost))")
                    }
                    .font(.rounded(.caption, weight: .semibold))
                    .foregroundStyle(Palette.success)
                }
                .buttonStyle(.plain)
            } else if due <= .now {
                Button {
                    let v = VaccineRecord(name: plan.name, dose: dose.label,
                                          cost: plan.isPaid ? 200 : 0)
                    sheet = .vaccine(v, true)
                } label: {
                    Text("可接种 · 记录")
                        .font(.rounded(.caption, weight: .bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Palette.violet, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            } else {
                Text("未到月龄")
                    .font(.rounded(.caption))
                    .foregroundStyle(Palette.inkSoft.opacity(0.7))
            }
        }
        .padding(.vertical, 2)
    }

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "接种记录", trailing: "\(records.count) 条")
            if records.isEmpty {
                EmptyState(icon: "syringe", text: "还没有接种记录，点上方「可接种 · 记录」添加")
                    .card()
            } else {
                VStack(spacing: 4) {
                    ForEach(records) { v in
                        TimelineRow(item: .vaccine(v)) { sheet = .vaccine(v, false) }
                            .contextMenu {
                                Button("删除", role: .destructive) { pendingDelete = v }
                            }
                        if v.id != records.last?.id {
                            Divider().opacity(0.5)
                        }
                    }
                }
                .card()
            }
        }
    }
}

struct VaccineEditor: View {
    @Bindable var record: VaccineRecord
    let isNew: Bool

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("疫苗") {
                    TextField("疫苗名称", text: $record.name)
                    TextField("剂次（如 第1剂）", text: $record.dose)
                    DatePicker("接种日期", selection: $record.date, displayedComponents: .date)
                }
                Section("费用与地点") {
                    HStack {
                        Text("金额")
                        Spacer()
                        TextField("0", value: $record.cost, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 120)
                        Text("元")
                            .foregroundStyle(Palette.inkSoft)
                    }
                    Picker("接种部位", selection: $record.site) {
                        ForEach(vaccineSites, id: \.self) { s in
                            Text(s).tag(s)
                        }
                    }
                    TextField("接种点 / 医院（可选）", text: $record.hospital)
                }
                Section("备注") {
                    TextField("不良反应、批次号…（可选）", text: $record.note, axis: .vertical)
                        .lineLimit(2...4)
                }
                if !isNew {
                    Section {
                        Button("删除这条接种记录", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? "记录接种" : "接种记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if isNew { context.insert(record) }
                        try? context.save()
                        haptic(.light)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(record.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("删除这条接种记录？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    context.delete(record)
                    try? context.save()
                    dismiss()
                }
            }
        }
    }
}
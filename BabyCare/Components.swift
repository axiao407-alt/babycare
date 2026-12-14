import SwiftUI
import SwiftData

struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 12
    var colors: [Color] = [Palette.feed, Palette.amber, Palette.feed]

    var body: some View {
        ZStack {
            Circle().stroke(Palette.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.004, min(1, progress)))
                .stroke(
                    AngularGradient(colors: colors, center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.4), value: progress)
        }
    }
}

struct QuickTile: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    var done = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 44, height: 44)
                        .background(tint.opacity(0.16), in: Circle())
                    if done {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Palette.success)
                            .background(Circle().fill(Palette.card))
                            .offset(x: 4, y: -3)
                    }
                }
                Text(title)
                    .font(.rounded(.footnote, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Text(subtitle)
                    .font(.rounded(.caption2))
                    .foregroundStyle(done ? Palette.success : Palette.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(tint.opacity(done ? 0.16 : 0.07),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct StatCard: View {
    let value: String
    let label: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.rounded(.title2, weight: .bold))
                .foregroundStyle(Palette.ink)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.rounded(.caption))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(text)
                .font(.rounded(.headline, weight: .bold))
                .foregroundStyle(Palette.ink)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.rounded(.caption))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
    }
}

struct EmptyState: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(Palette.inkSoft.opacity(0.6))
            Text(text)
                .font(.rounded(.footnote))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

struct AmountSelector: View {
    let title: String
    @Binding var value: Int
    let presets: [Int]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(value) ml")
                    .font(.rounded(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.feed)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { p in
                        Button {
                            value = p
                            haptic(.light)
                        } label: {
                            Text("\(p)")
                                .font(.rounded(.subheadline, weight: .semibold))
                                .monospacedDigit()
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(value == p ? Palette.feed : Palette.feed.opacity(0.10),
                                            in: Capsule())
                                .foregroundStyle(value == p ? .white : Palette.feed)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Stepper(value: $value, in: 0...600, step: 10) {
                Text("微调（每步 10 ml）")
                    .font(.rounded(.footnote))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
    }
}

struct MultiChipRow: View {
    let options: [String]
    @Binding var selection: [String]
    var tint: Color = Palette.feed

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { opt in
                    let on = selection.contains(opt)
                    Button {
                        if on { selection.removeAll { $0 == opt } } else { selection.append(opt) }
                        haptic(.light)
                    } label: {
                        Text(opt)
                            .font(.rounded(.footnote, weight: .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(on ? tint : tint.opacity(0.10), in: Capsule())
                            .foregroundStyle(on ? .white : tint)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct SingleChipRow: View {
    let options: [String]
    @Binding var selection: String
    var tint: Color = Palette.cocoa

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { opt in
                    let on = selection == opt
                    Button {
                        selection = opt
                        haptic(.light)
                    } label: {
                        Text(opt)
                            .font(.rounded(.footnote, weight: .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(on ? tint : tint.opacity(0.10), in: Capsule())
                            .foregroundStyle(on ? .white : tint)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

enum HistoryItem: Identifiable {
    case feed(FeedRecord)
    case poop(PoopRecord)
    case care(CareCheckin)
    case vaccine(VaccineRecord)

    var id: String {
        switch self {
        case .feed(let f): return "f\(f.hashValue)"
        case .poop(let p): return "p\(p.hashValue)"
        case .care(let c): return "c\(c.hashValue)"
        case .vaccine(let v): return "v\(v.hashValue)"
        }
    }

    var date: Date {
        switch self {
        case .feed(let f): return f.startTime
        case .poop(let p): return p.time
        case .care(let c): return c.time
        case .vaccine(let v): return v.date
        }
    }

    var icon: String {
        switch self {
        case .feed: return "drop.fill"
        case .poop: return "circle.fill"
        case .care(let c): return c.kind.icon
        case .vaccine: return "syringe.fill"
        }
    }

    var tint: Color {
        switch self {
        case .feed: return Palette.feed
        case .poop(let p): return p.color.swatch
        case .care(let c): return c.kind.tint
        case .vaccine: return Palette.violet
        }
    }

    var title: String {
        switch self {
        case .feed(let f): return f.isFinished ? "喂奶 \(f.consumedML) ml" : "喂奶中…"
        case .poop: return "便便"
        case .care(let c): return c.kind.title
        case .vaccine(let v): return v.name
        }
    }

    var subtitle: String {
        switch self {
        case .feed(let f):
            if !f.isFinished { return "点击结束并记录奶量" }
            var s = "\(Fmt.duration(f.durationMinutes))喝完"
            if f.remainingML > 0 { s += " · 剩 \(f.remainingML) ml" }
            if !f.tags.isEmpty { s += " · " + f.tags.joined(separator: "/") }
            return s
        case .poop(let p):
            var s = "\(p.color.rawValue) · \(p.texture.rawValue)"
            if p.photoName != nil { s += " · 有照片" }
            return s
        case .care(let c):
            return c.note.isEmpty ? "打卡" : c.note
        case .vaccine(let v):
            return "\(v.dose) · \(Fmt.money(v.cost))" + (v.hospital.isEmpty ? "" : " · \(v.hospital)")
        }
    }
}

struct TimelineRow: View {
    let item: HistoryItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: item.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(item.tint)
                    .frame(width: 36, height: 36)
                    .background(item.tint.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.rounded(.subheadline, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(item.subtitle)
                        .font(.rounded(.caption))
                        .foregroundStyle(Palette.inkSoft)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(Fmt.time(item.date))
                    .font(.rounded(.footnote, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.inkSoft)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft.opacity(0.5))
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }
}

enum RecordSheet: Identifiable {
    case feed(FeedRecord, Bool)
    case poop(PoopRecord, Bool)
    case care(CareCheckin)
    case vaccine(VaccineRecord, Bool)

    var id: String {
        switch self {
        case .feed(let f, let n): return "f\(f.hashValue)\(n)"
        case .poop(let p, let n): return "p\(p.hashValue)\(n)"
        case .care(let c): return "c\(c.hashValue)"
        case .vaccine(let v, let n): return "v\(v.hashValue)\(n)"
        }
    }
}

struct CareEditor: View {
    @Bindable var checkin: CareCheckin
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("时间", selection: $checkin.time)
                    TextField("备注（可选）", text: $checkin.note)
                } header: {
                    Label(checkin.kind.title, systemImage: checkin.kind.icon)
                }
                Section {
                    Button("删除这条打卡", role: .destructive) { confirmDelete = true }
                }
            }
            .navigationTitle("编辑打卡")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        try? context.save()
                        dismiss()
                    }
                }
            }
            .confirmationDialog("确定删除这条打卡？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    context.delete(checkin)
                    try? context.save()
                    dismiss()
                }
            }
        }
    }
}
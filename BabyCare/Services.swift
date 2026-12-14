import Foundation
import SwiftData
import SwiftUI
import UIKit
import UserNotifications

enum Fmt {
    private static let hm: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()
    private static let dayFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f
    }()
    private static let shortDay: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()
    private static let monthFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    static func time(_ d: Date) -> String { hm.string(from: d) }
    static func day(_ d: Date) -> String { dayFmt.string(from: d) }
    static func shortDay(_ d: Date) -> String { shortDay.string(from: d) }
    static func month(_ d: Date) -> String { monthFmt.string(from: d) }

    static func duration(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        if m < 60 { return "\(m)分钟" }
        let r = m % 60
        return r == 0 ? "\(m / 60)小时" : "\(m / 60)小时\(r)分"
    }

    static func countdown(_ t: TimeInterval) -> String {
        let s = Int(max(0, t))
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    static func elapsed(_ t: TimeInterval) -> String {
        let s = Int(max(0, t))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    static func age(_ birthday: Date) -> String {
        let c = Calendar.current.dateComponents([.month, .day], from: birthday, to: .now)
        let months = c.month ?? 0
        let days = c.day ?? 0
        if months == 0 { return "出生 \(days) 天" }
        return "\(months)个月\(days)天"
    }

    static func money(_ v: Double) -> String {
        v == v.rounded() ? "¥\(Int(v))" : String(format: "¥%.2f", v)
    }

    static func daysSince(_ d: Date) -> Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: d),
                                        to: Calendar.current.startOfDay(for: .now)).day ?? 0
    }
}

final class NotificationManager {
    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()

    private func authorize(_ work: @escaping () -> Void) {
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                work()
            case .notDetermined:
                self.center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
                    if ok { work() }
                }
            default:
                break
            }
        }
    }

    func scheduleNextFeed(lastEnd: Date?, intervalMinutes: Int, enabled: Bool) {
        center.removePendingNotificationRequests(withIdentifiers: ["nextFeed"])
        guard enabled, let lastEnd else { return }
        let due = lastEnd.addingTimeInterval(TimeInterval(intervalMinutes * 60))
        let delay = max(60, due.timeIntervalSinceNow)
        authorize {
            let content = UNMutableNotificationContent()
            content.title = "该喂奶啦"
            content.body = "宝宝到喂奶时间了，点开一键记录本次喂奶。"
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            self.center.add(UNNotificationRequest(identifier: "nextFeed", content: content, trigger: trigger))
        }
    }

    func scheduleAD(hour: Int, minute: Int, enabled: Bool) {
        center.removePendingNotificationRequests(withIdentifiers: ["adDaily"])
        guard enabled else { return }
        authorize {
            var dc = DateComponents()
            dc.hour = hour
            dc.minute = minute
            let content = UNMutableNotificationContent()
            content.title = "补 AD 提醒"
            content.body = "记得给宝宝补充维生素 AD，打卡只需点一下。"
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
            self.center.add(UNNotificationRequest(identifier: "adDaily", content: content, trigger: trigger))
        }
    }
}

func rescheduleNextFeed(context: ModelContext, settings: AppSettings) {
    let descriptor = FetchDescriptor<FeedRecord>(sortBy: [SortDescriptor(\.startTime, order: .reverse)])
    let all = (try? context.fetch(descriptor)) ?? []
    let lastEnd = all.first(where: { $0.endTime != nil })?.endTime
    NotificationManager.shared.scheduleNextFeed(
        lastEnd: lastEnd,
        intervalMinutes: settings.feedIntervalMinutes,
        enabled: settings.notifyFeed
    )
}

enum PhotoStore {
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func save(_ image: UIImage) -> String? {
        let name = UUID().uuidString + ".jpg"
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        do {
            try data.write(to: directory.appendingPathComponent(name))
            return name
        } catch {
            return nil
        }
    }

    static func load(_ name: String?) -> UIImage? {
        guard let name else { return nil }
        return UIImage(contentsOfFile: directory.appendingPathComponent(name).path)
    }

    static func delete(_ name: String?) {
        guard let name else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
    }
}

struct DayValue: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct PeriodSummary {
    var totalML = 0
    var feedCount = 0
    var avgDuration: Double = 0
    var avgInterval: Double = 0
    var poopCount = 0
    var adCount = 0
    var bathCount = 0
    var hairCount = 0
    var vaccineCost: Double = 0
    var daysCount = 1
    var dailyML: [DayValue] = []
    var dailyPoop: [DayValue] = []
}

enum StatsEngine {
    static func range(period: StatsPeriod, anchor: Date) -> (start: Date, end: Date) {
        var cal = Calendar.current
        cal.firstWeekday = 2
        let component: Calendar.Component
        switch period {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        }
        let interval = cal.dateInterval(of: component, for: anchor)
            ?? cal.dateInterval(of: .day, for: anchor)!
        return (interval.start, interval.end)
    }

    static func summarize(feeds: [FeedRecord], poops: [PoopRecord], checkins: [CareCheckin],
                          vaccines: [VaccineRecord], start: Date, end: Date) -> PeriodSummary {
        var s = PeriodSummary()
        let cal = Calendar.current
        let inRange: (Date) -> Bool = { $0 >= start && $0 < end }

        let fs = feeds.filter { inRange($0.effectiveDate) && $0.isFinished }
        s.feedCount = fs.count
        s.totalML = fs.reduce(0) { $0 + $1.consumedML }
        if !fs.isEmpty {
            s.avgDuration = fs.reduce(0.0) { $0 + $1.durationMinutes } / Double(fs.count)
        }
        let sorted = fs.sorted { $0.startTime < $1.startTime }
        if sorted.count >= 2 {
            var gaps: [Double] = []
            for i in 1..<sorted.count {
                gaps.append(sorted[i].startTime.timeIntervalSince(sorted[i - 1].startTime) / 60)
            }
            s.avgInterval = gaps.reduce(0, +) / Double(gaps.count)
        }

        let ps = poops.filter { inRange($0.time) }
        s.poopCount = ps.count
        let cs = checkins.filter { inRange($0.time) }
        s.adCount = cs.filter { $0.kind == .ad }.count
        s.bathCount = cs.filter { $0.kind == .bath }.count
        s.hairCount = cs.filter { $0.kind == .hair }.count
        s.vaccineCost = vaccines.filter { inRange($0.date) }.reduce(0) { $0 + $1.cost }

        var day = cal.startOfDay(for: start)
        var days = 0
        while day < end {
            let next = cal.date(byAdding: .day, value: 1, to: day)!
            let ml = fs.filter { $0.effectiveDate >= day && $0.effectiveDate < next }
                .reduce(0) { $0 + $1.consumedML }
            let pc = ps.filter { $0.time >= day && $0.time < next }.count
            s.dailyML.append(DayValue(date: day, value: Double(ml)))
            s.dailyPoop.append(DayValue(date: day, value: Double(pc)))
            days += 1
            day = next
        }
        s.daysCount = max(1, days)
        return s
    }
}

enum CSVExporter {
    private static func q(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func export(feeds: [FeedRecord], poops: [PoopRecord],
                       care: [CareCheckin], vaccines: [VaccineRecord]) -> URL? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy-MM-dd HH:mm"
        var lines: [String] = ["奶芽本地备份"]

        lines.append("")
        lines.append("【喂奶】开始,结束,时长分钟,喝掉ml,冲奶ml,剩余ml,标签,备注")
        for f in feeds.sorted(by: { $0.startTime < $1.startTime }) {
            lines.append([
                df.string(from: f.startTime),
                f.endTime.map { df.string(from: $0) } ?? "",
                String(Int(f.durationMinutes.rounded())),
                String(f.consumedML), String(f.preparedML), String(f.remainingML),
                q(f.tags.joined(separator: "/")), q(f.note)
            ].joined(separator: ","))
        }

        lines.append("")
        lines.append("【便便】时间,颜色,性状,有照片,备注")
        for p in poops.sorted(by: { $0.time < $1.time }) {
            lines.append([
                df.string(from: p.time), p.colorRaw, p.textureRaw,
                p.photoName == nil ? "否" : "是", q(p.note)
            ].joined(separator: ","))
        }

        lines.append("")
        lines.append("【护理打卡】时间,项目,备注")
        for c in care.sorted(by: { $0.time < $1.time }) {
            lines.append([df.string(from: c.time), c.kind.title, q(c.note)].joined(separator: ","))
        }

        lines.append("")
        lines.append("【疫苗】日期,名称,剂次,金额,部位,接种点,备注")
        for v in vaccines.sorted(by: { $0.date < $1.date }) {
            lines.append([
                df.string(from: v.date), q(v.name), q(v.dose), String(v.cost),
                q(v.site), q(v.hospital), q(v.note)
            ].joined(separator: ","))
        }

        let stamp = DateFormatter()
        stamp.dateFormat = "yyyyMMdd_HHmm"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("奶芽备份_\(stamp.string(from: .now)).csv")
        do {
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}

func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
    UIImpactFeedbackGenerator(style: style).impactOccurred()
}
import Foundation
import SwiftData
import SwiftUI

@Model
final class FeedRecord {
    var startTime: Date = Date()
    var endTime: Date?
    var preparedML: Int = 150
    var consumedML: Int = 0
    var note: String = ""
    var tags: [String] = []

    init(startTime: Date = .now, endTime: Date? = nil, preparedML: Int = 150,
         consumedML: Int = 0, note: String = "", tags: [String] = []) {
        self.startTime = startTime
        self.endTime = endTime
        self.preparedML = preparedML
        self.consumedML = consumedML
        self.note = note
        self.tags = tags
    }

    var isFinished: Bool { endTime != nil }
    var durationMinutes: Double {
        guard let endTime else { return 0 }
        return max(0, endTime.timeIntervalSince(startTime) / 60)
    }
    var remainingML: Int { max(0, preparedML - consumedML) }
    var effectiveDate: Date { endTime ?? startTime }
}

enum PoopColor: String, CaseIterable, Identifiable {
    case golden = "金黄"
    case yellow = "黄色"
    case green = "绿色"
    case brown = "棕色"
    case black = "黑色"
    case pale = "灰白色"
    case bloody = "带血丝"

    var id: String { rawValue }

    var swatch: Color {
        switch self {
        case .golden: return Palette.dyn(0xE8B830, 0xF0C64A)
        case .yellow: return Palette.dyn(0xF2D048, 0xF7DE6A)
        case .green: return Palette.dyn(0x7BA05B, 0x93B874)
        case .brown: return Palette.dyn(0x8B5A2B, 0xA9743F)
        case .black: return Palette.dyn(0x3A3A3A, 0x5A5A5A)
        case .pale: return Palette.dyn(0xD9CFC0, 0xE8E0D2)
        case .bloody: return Palette.dyn(0xB03A2E, 0xD05A4E)
        }
    }

    var alert: String? {
        switch self {
        case .black: return "黑色便便可能与铁剂有关，也可能提示消化道出血，若持续请就医。"
        case .pale: return "灰白色便便可能提示胆道问题，建议尽快咨询医生。"
        case .bloody: return "便中带血丝可能与肛裂或过敏有关，建议咨询医生。"
        default: return nil
        }
    }
}

enum PoopTexture: String, CaseIterable, Identifiable {
    case watery = "稀水样"
    case pasty = "糊状"
    case soft = "软成形"
    case hard = "干硬"
    case curd = "奶瓣"

    var id: String { rawValue }
}

@Model
final class PoopRecord {
    var time: Date = Date()
    var colorRaw: String = PoopColor.golden.rawValue
    var textureRaw: String = PoopTexture.pasty.rawValue
    var note: String = ""
    var photoName: String?

    init(time: Date = .now, color: PoopColor = .golden, texture: PoopTexture = .pasty,
         note: String = "", photoName: String? = nil) {
        self.time = time
        self.colorRaw = color.rawValue
        self.textureRaw = texture.rawValue
        self.note = note
        self.photoName = photoName
    }

    var color: PoopColor {
        get { PoopColor(rawValue: colorRaw) ?? .golden }
        set { colorRaw = newValue.rawValue }
    }
    var texture: PoopTexture {
        get { PoopTexture(rawValue: textureRaw) ?? .pasty }
        set { textureRaw = newValue.rawValue }
    }
}

enum CareKind: String, CaseIterable, Identifiable {
    case ad
    case bath
    case hair

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ad: return "补AD"
        case .bath: return "洗澡"
        case .hair: return "洗头"
        }
    }
    var icon: String {
        switch self {
        case .ad: return "pills.fill"
        case .bath: return "bathtub.fill"
        case .hair: return "shower.fill"
        }
    }
    var tint: Color {
        switch self {
        case .ad: return Palette.amber
        case .bath: return Palette.teal
        case .hair: return Palette.sky
        }
    }
}

@Model
final class CareCheckin {
    var kindRaw: String = CareKind.ad.rawValue
    var time: Date = Date()
    var note: String = ""

    init(kind: CareKind, time: Date = .now, note: String = "") {
        self.kindRaw = kind.rawValue
        self.time = time
        self.note = note
    }

    var kind: CareKind {
        get { CareKind(rawValue: kindRaw) ?? .ad }
        set { kindRaw = newValue.rawValue }
    }
}

@Model
final class VaccineRecord {
    var name: String = ""
    var dose: String = ""
    var date: Date = Date()
    var cost: Double = 0
    var site: String = "左上臂"
    var hospital: String = ""
    var note: String = ""

    init(name: String = "", dose: String = "", date: Date = .now, cost: Double = 0,
         site: String = "左上臂", hospital: String = "", note: String = "") {
        self.name = name
        self.dose = dose
        self.date = date
        self.cost = cost
        self.site = site
        self.hospital = hospital
        self.note = note
    }
}

@Model
final class AppSettings {
    var babyName: String = "小奶芽"
    var birthday: Date = Date()
    var feedIntervalMinutes: Int = 180
    var presetAmounts: [Int] = [60, 90, 120, 150, 180]
    var defaultPreparedML: Int = 150
    var notifyFeed: Bool = true
    var notifyAD: Bool = false
    var adHour: Int = 9
    var adMinute: Int = 0
    var appearanceRaw: String = "system"

    init() {}
}

struct VaccineDose {
    let months: Int
    let label: String
}

struct VaccinePlan: Identifiable {
    let name: String
    let isPaid: Bool
    let doses: [VaccineDose]
    var id: String { name }

    static let all: [VaccinePlan] = [
        VaccinePlan(name: "乙肝疫苗", isPaid: false, doses: [
            .init(months: 0, label: "第1剂"), .init(months: 1, label: "第2剂"), .init(months: 6, label: "第3剂")]),
        VaccinePlan(name: "卡介苗", isPaid: false, doses: [.init(months: 0, label: "唯一剂")]),
        VaccinePlan(name: "脊灰疫苗", isPaid: false, doses: [
            .init(months: 2, label: "第1剂"), .init(months: 3, label: "第2剂"),
            .init(months: 4, label: "第3剂"), .init(months: 48, label: "加强剂")]),
        VaccinePlan(name: "百白破疫苗", isPaid: false, doses: [
            .init(months: 3, label: "第1剂"), .init(months: 4, label: "第2剂"),
            .init(months: 5, label: "第3剂"), .init(months: 18, label: "加强剂")]),
        VaccinePlan(name: "麻腮风疫苗", isPaid: false, doses: [
            .init(months: 8, label: "第1剂"), .init(months: 18, label: "第2剂")]),
        VaccinePlan(name: "乙脑减毒活疫苗", isPaid: false, doses: [
            .init(months: 8, label: "第1剂"), .init(months: 24, label: "第2剂")]),
        VaccinePlan(name: "A群流脑多糖疫苗", isPaid: false, doses: [
            .init(months: 6, label: "第1剂"), .init(months: 9, label: "第2剂")]),
        VaccinePlan(name: "A+C群流脑多糖疫苗", isPaid: false, doses: [
            .init(months: 36, label: "第1剂"), .init(months: 72, label: "第2剂")]),
        VaccinePlan(name: "甲肝减毒活疫苗", isPaid: false, doses: [.init(months: 18, label: "唯一剂")]),
        VaccinePlan(name: "白破疫苗", isPaid: false, doses: [.init(months: 72, label: "唯一剂")]),
        VaccinePlan(name: "13价肺炎球菌疫苗", isPaid: true, doses: [
            .init(months: 2, label: "第1剂"), .init(months: 4, label: "第2剂"),
            .init(months: 6, label: "第3剂"), .init(months: 12, label: "加强剂")]),
        VaccinePlan(name: "五价轮状病毒疫苗", isPaid: true, doses: [
            .init(months: 2, label: "第1剂"), .init(months: 3, label: "第2剂"), .init(months: 4, label: "第3剂")]),
        VaccinePlan(name: "EV71手足口疫苗", isPaid: true, doses: [
            .init(months: 6, label: "第1剂"), .init(months: 7, label: "第2剂")]),
        VaccinePlan(name: "水痘疫苗", isPaid: true, doses: [
            .init(months: 12, label: "第1剂"), .init(months: 48, label: "第2剂")]),
        VaccinePlan(name: "流感疫苗", isPaid: true, doses: [.init(months: 6, label: "每年1剂")])
    ]
}

let feedQuickTags = ["吐奶", "呛奶", "拒奶", "睡着喝", "拍嗝顺利", "剩奶多"]
let vaccineSites = ["左上臂", "右上臂", "左大腿", "右大腿", "口服"]
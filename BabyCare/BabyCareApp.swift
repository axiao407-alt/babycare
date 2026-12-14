import SwiftUI
import SwiftData

@main
struct BabyCareApp: App {
    let container: ModelContainer

    init() {
        do {
            let schema = Schema([
                FeedRecord.self,
                PoopRecord.self,
                CareCheckin.self,
                VaccineRecord.self,
                AppSettings.self
            ])
            container = try ModelContainer(for: schema)
            let ctx = ModelContext(container)
            let count = (try? ctx.fetchCount(FetchDescriptor<AppSettings>())) ?? 0
            if count == 0 {
                ctx.insert(AppSettings())
                try? ctx.save()
            }
        } catch {
            fatalError("无法初始化本地数据库：\(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
        }
    }
}

struct RootView: View {
    @Query private var settingsList: [AppSettings]
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("记录", systemImage: "house.fill") }
                .tag(0)
            StatsView()
                .tabItem { Label("汇总", systemImage: "chart.bar.fill") }
                .tag(1)
            VaccineView()
                .tabItem { Label("疫苗", systemImage: "syringe.fill") }
                .tag(2)
            HistoryView()
                .tabItem { Label("历史", systemImage: "clock.arrow.circlepath") }
                .tag(3)
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
                .tag(4)
        }
        .tint(Palette.feed)
        .preferredColorScheme(scheme)
    }

    private var scheme: ColorScheme? {
        switch settingsList.first?.appearanceRaw ?? "system" {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
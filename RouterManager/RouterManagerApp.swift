import SwiftUI

@main
struct RouterManagerApp: App {
    @StateObject private var vm = RouterViewModel()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(vm)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            HomeView().tabItem { Label("الرئيسية", systemImage: "house.fill") }.tag(0)
            ServicesView().tabItem { Label("الخدمات", systemImage: "square.grid.2x2.fill") }.tag(1)
            GuidesView().tabItem { Label("الشروحات", systemImage: "book.fill") }.tag(2)
            SettingsView().tabItem { Label("الإعدادات", systemImage: "gearshape.fill") }.tag(3)
        }
        .tint(Theme.accent)
    }
}

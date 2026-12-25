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
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case 0: HomeView()
                case 1: CellsView()
                case 2: ServicesView()
                default: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 74)
            floatingBar
        }
        .background(Color.black)
    }
    private var floatingBar: some View {
        HStack(spacing: 6) {
            tabButton(0, "الرئيسية", "house.fill", Theme.purple)
            tabButton(1, "الخلايا المجاورة", "dot.radiowaves.left.and.right", Theme.purple)
            tabButton(2, "الخدمات", "wrench.and.screwdriver.fill", Theme.orange)
            tabButton(3, "الإعدادات", "gearshape.fill", Theme.accent)
        }
        .padding(8)
        .background(Color(red: 0.09, green: 0.10, blue: 0.14).opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.10)))
        .padding(.horizontal, 18)
        .padding(.bottom, 10)
    }
    private func tabButton(_ index: Int, _ title: String, _ icon: String, _ color: Color) -> some View {
        Button { tab = index } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                if tab == index { Text(title).font(.caption.bold()).lineLimit(1) }
            }
            .foregroundStyle(tab == index ? color : .gray)
            .padding(.horizontal, tab == index ? 14 : 12)
            .padding(.vertical, 12)
            .background(tab == index ? color.opacity(0.15) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(tab == index ? color : Color.clear, lineWidth: 1.5))
        }.buttonStyle(.plain)
    }
}

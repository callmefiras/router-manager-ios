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
    @EnvironmentObject var vm: RouterViewModel
    @State private var tab = 0
    var body: some View {
        ZStack(alignment: .bottom) {
            Image("Bg\(tab)").resizable().scaledToFill().ignoresSafeArea()
                .overlay(Color.black.opacity(0.92)).ignoresSafeArea()
            Group {
                switch tab {
                case 0: HomeView()
                case 1: CellsView()
                case 2: ServicesView()
                default: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 96)
            VStack(spacing: 8) {
                if !vm.toast.isEmpty { toastView }
                floatingBar
            }
        }
        .background(Color.black)
    }
    private var toastView: some View {
        HStack(spacing: 10) {
            Image(systemName: vm.toast.contains("خطأ") ? "xmark" : "checkmark").font(.system(size: 15, weight: .bold))
                .foregroundStyle(vm.toast.contains("خطأ") ? Theme.red : Theme.green)
                .frame(width: 38, height: 38)
                .background((vm.toast.contains("خطأ") ? Theme.red : Theme.green).opacity(0.16))
                .clipShape(RoundedRectangle(cornerRadius: 11))
            Text(vm.toast).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(vm.toast.contains("خطأ") ? Theme.red : Theme.green).frame(width: 4, height: 38)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 54, maxHeight: 54)
        .background(Color(red: 0.10, green: 0.13, blue: 0.18).opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.14)))
        .padding(.horizontal, 12)
        .onTapGesture { vm.toast = "" }
    }
    private var floatingBar: some View {
        HStack(spacing: 6) {
            tabButton(0, "الرئيسية", "house.fill", Theme.cyan)
            tabButton(1, "الخلايا المجاورة", "dot.radiowaves.left.and.right", Theme.purple)
            tabButton(2, "الخدمات", "wrench.and.screwdriver.fill", Theme.orange)
            tabButton(3, "الإعدادات", "gearshape.fill", Theme.accent)
        }
        .padding(9)
        .frame(maxWidth: 270).frame(height: 70)
        .background(Color(red: 0.09, green: 0.10, blue: 0.14).opacity(0.97))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.10)))
        .padding(.bottom, 18)
    }
    private func tabButton(_ index: Int, _ title: String, _ icon: String, _ color: Color) -> some View {
        Button { tab = index } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 21))
                if tab == index { Text(title).font(.system(size: 14, weight: .bold)).lineLimit(1) }
            }
            .foregroundStyle(tab == index ? color : .gray)
            .padding(.horizontal, tab == index ? 16 : 10)
            .frame(height: 52)
            .background(tab == index ? color.opacity(0.15) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .stroke(tab == index ? color : Color.clear, lineWidth: 1.5))
        }.buttonStyle(.plain)
    }
}

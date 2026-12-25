import SwiftUI

struct ServicesView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        NavigationLink { DNSView() } label: { ServiceTile(icon: "globe", title: "تغيير DNS") }
                        NavigationLink { APNView() } label: { ServiceTile(icon: "simcard", title: "APN") }
                        NavigationLink { BandsView() } label: { ServiceTile(icon: "antenna.radiowaves.left.and.right", title: "قفل الترددات", color: Theme.orange) }
                        NavigationLink { CellLockView() } label: { ServiceTile(icon: "lock.fill", title: "قفل خلية", color: Theme.orange) }
                        NavigationLink { NetworkModeView() } label: { ServiceTile(icon: "network", title: "أوضاع الشبكة") }
                        NavigationLink { HostsView() } label: { ServiceTile(icon: "person.2.fill", title: "الأجهزة المرتبطة", color: Theme.green) }
                        NavigationLink { SMSView() } label: { ServiceTile(icon: "message.fill", title: "الرسائل SMS", color: Theme.green) }
                        NavigationLink { OptimizerView() } label: { ServiceTile(icon: "wand.and.stars", title: "تحسين ذكي", color: Theme.orange) }
                        NavigationLink { SpeedView() } label: { ServiceTile(icon: "speedometer", title: "سرعة وبنق") }
                    }.buttonStyle(.plain)
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("إجراءات الجهاز").font(.headline).foregroundStyle(.white)
                            Button(role: .destructive) {
                                Task { await vm.run("جارٍ إعادة التشغيل…") {
                                    try await vm.client.reboot(); vm.connected = false
                                    return "أُرسل أمر إعادة التشغيل، انتظر دقيقة ثم اتصل"
                                } }
                            } label: { Label("إعادة تشغيل الراوتر", systemImage: "power") }
                            .disabled(!vm.connected || vm.busy)
                            Button {
                                Task { await vm.disconnect() }
                            } label: { Label("قطع الاتصال", systemImage: "wifi.slash") }
                            .disabled(!vm.connected)
                            Text("تغيير IMEI غير موجود عمداً لأنه ممنوع قانونياً.")
                                .font(.caption).foregroundStyle(.gray)
                        }
                    }
                }.padding()
            }.background(Theme.bg).navigationTitle("الخدمات")
        }
    }
}

struct DNSView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var primary = ""; @State private var secondary = ""
    var body: some View {
        Form {
            Section("الحالي") {
                TextField("الأساسي", text: $primary).keyboardType(.decimalPad)
                TextField("الثانوي", text: $secondary).keyboardType(.decimalPad)
                Button("تطبيق DNS فعلياً") {
                    Task { await vm.run("جارٍ تغيير DNS…") {
                        try await vm.client.setDNS(primary: primary, secondary: secondary)
                        return "تم تغيير DNS إلى \(primary)"
                    } }
                }.disabled(!vm.connected || vm.busy)
            }
            Section("قوالب جاهزة") {
                ForEach(NetTools.dnsPresets, id: \.name) { preset in
                    Button("\(preset.name) — \(preset.primary)") {
                        primary = preset.primary; secondary = preset.secondary
                    }
                }
            }
            Section { Text(vm.statusMessage).font(.caption).foregroundStyle(.gray) }
        }.navigationTitle("تغيير DNS")
        .task { if let d = try? await vm.client.dnsSettings() { primary = d.primary; secondary = d.secondary } }
    }
}

struct APNView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        List {
            ForEach(vm.profiles) { profile in
                HStack {
                    VStack(alignment: .leading) {
                        Text(profile.name).bold()
                        Text(profile.apn).font(.caption).foregroundStyle(.gray)
                    }
                    Spacer()
                    if profile.isDefault { Text("افتراضي").foregroundStyle(Theme.green).font(.caption.bold()) }
                    else {
                        Button("تعيين افتراضي") {
                            Task { await vm.run("جارٍ تبديل APN…") {
                                try await vm.client.setDefaultAPN(index: profile.id)
                                return "صار \(profile.name) هو الافتراضي"
                            } }
                        }.buttonStyle(.bordered)
                    }
                }
            }
            if vm.profiles.isEmpty { Text("اتصل بالراوتر لعرض ملفات APN.").foregroundStyle(.gray) }
        }.navigationTitle("APN")
        .task { await vm.refreshAll() }
    }
}

struct BandsView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        Form {
            Section("نطاقات 4G") {
                ForEach(Bands.lte) { band in toggle(band, in: $vm.selectedLTE) }
            }
            Section("نطاقات 5G") {
                ForEach(Bands.nr) { band in toggle(band, in: $vm.selectedNR) }
            }
            Section {
                Button("تطبيق قفل الترددات") {
                    Task { await vm.run("جارٍ تطبيق النطاقات…") {
                        try await vm.client.setBands(lte: vm.selectedLTE, nr: vm.selectedNR, mode: .auto)
                        return "طُبّقت النطاقات المختارة"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Button("إلغاء القفل (الكل)") {
                    vm.selectedLTE = []; vm.selectedNR = []
                    Task { await vm.run("جارٍ إلغاء القفل…") {
                        try await vm.client.setBands(lte: [], nr: [], mode: .auto)
                        return "أُلغي قفل الترددات"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
            }
        }.navigationTitle("قفل الترددات")
    }
    private func toggle(_ band: BandOption, in set: Binding<Set<BandOption>>) -> some View {
        Toggle(band.label, isOn: Binding(
            get: { set.wrappedValue.contains(band) },
            set: { on in if on { set.wrappedValue.insert(band) } else { set.wrappedValue.remove(band) } }))
    }
}

struct CellLockView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var freq = ""; @State private var band = ""; @State private var cellId = ""
    @State private var isNR = true
    var body: some View {
        Form {
            Section("بيانات الخلية") {
                TextField("التردد EARFCN/NR-ARFCN", text: $freq).keyboardType(.numberPad)
                TextField("النطاق (رقم)", text: $band).keyboardType(.numberPad)
                TextField("Cell ID / PCI", text: $cellId).keyboardType(.numberPad)
                Toggle("خلية 5G", isOn: $isNR)
            }
            Section {
                Button("قفل على الخلية") {
                    Task { await vm.run("جارٍ قفل الخلية…") {
                        try await vm.client.lockCell(freq: freq, band: band, cellId: cellId, isNR: isNR)
                        return "قُفلت الخلية"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Button("إلغاء قفل الخلية") {
                    Task { await vm.run("جارٍ الإلغاء…") {
                        try await vm.client.unlockCell(); return "أُلغي قفل الخلية"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
            }
            Section("من الخلايا الظاهرة") {
                ForEach(vm.cells) { cell in
                    Button("PCI \(cell.pci) — \(cell.band) — \(cell.earfcn)") {
                        freq = cell.earfcn; cellId = cell.pci
                        band = cell.band.filter(\.isNumber)
                    }
                }
            }
        }.navigationTitle("قفل خلية")
    }
}

struct NetworkModeView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        List {
            ForEach(NetworkMode.allCases) { mode in
                Button(mode.title) {
                    Task { await vm.run("جارٍ تغيير وضع الشبكة…") {
                        try await vm.client.setNetworkMode(mode)
                        return "وضع الشبكة: \(mode.title)"
                    } }
                }.disabled(!vm.connected || vm.busy)
            }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("أوضاع الشبكة")
    }
}

struct HostsView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        List {
            ForEach(vm.hosts) { host in
                VStack(alignment: .leading, spacing: 2) {
                    Text(host.name).bold()
                    Text("\(host.ip) — \(host.mac)").font(.caption).foregroundStyle(.gray)
                }
            }
            if vm.hosts.isEmpty { Text("لا أجهزة ظاهرة. اتصل بالراوتر أولاً.").foregroundStyle(.gray) }
        }.navigationTitle("الأجهزة المرتبطة")
        .task { await vm.refreshAll() }
    }
}

struct SMSView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var phone = ""; @State private var text = ""
    var body: some View {
        List {
            Section("إرسال") {
                TextField("الرقم", text: $phone).keyboardType(.phonePad)
                TextField("النص", text: $text)
                Button("إرسال SMS من الشريحة") {
                    Task { await vm.run("جارٍ الإرسال…") {
                        try await vm.client.sendSMS(phone: phone, text: text)
                        return "أُرسلت الرسالة"
                    } }
                }.disabled(!vm.connected || vm.busy || phone.isEmpty || text.isEmpty)
            }
            Section("الوارد") {
                ForEach(vm.messages) { msg in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(msg.phone).bold()
                        Text(msg.content).font(.subheadline)
                        Text(msg.date).font(.caption).foregroundStyle(.gray)
                    }.swipeActions {
                        Button(role: .destructive) {
                            Task { await vm.run("جارٍ الحذف…") {
                                try await vm.client.deleteSMS(index: msg.id); return "حُذفت الرسالة"
                            } }
                        } label: { Label("حذف", systemImage: "trash") }
                    }
                }
                if vm.messages.isEmpty { Text("لا رسائل ظاهرة.").foregroundStyle(.gray) }
            }
        }.navigationTitle("الرسائل SMS")
        .task { await vm.refreshAll() }
    }
}

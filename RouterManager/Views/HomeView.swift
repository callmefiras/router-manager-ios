import SwiftUI

struct HomeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var password = ""
    @State private var showAddDevice = false
    @State private var place = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                if !vm.connected { connectCard }
                signalCard
                quickActions
                bandsCard
                cellsCard
                infoCard
            }.padding()
        }
        .background(Theme.bg)
        .sheet(isPresented: $showAddDevice) { AddDeviceView() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("مدير الراوتر").font(.title2.bold()).foregroundStyle(.white)
                Text(vm.statusMessage.isEmpty ? (vm.connected ? "متصل" : "غير متصل") : vm.statusMessage)
                    .font(.caption).foregroundStyle(vm.connected ? Theme.green : .gray)
            }
            Spacer()
            if vm.busy { ProgressView().tint(.white) }
            Button { showAddDevice = true } label: {
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.accent)
            }
        }
    }

    private var connectCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("الاتصال بالراوتر").font(.headline).foregroundStyle(.white)
                Picker("الجهاز", selection: Binding(
                    get: { vm.selected?.id ?? UUID() },
                    set: { id in vm.selected = vm.devices.first { $0.id == id } })) {
                    ForEach(vm.devices) { d in Text("\(d.name) — \(d.host)").tag(d.id) }
                }.pickerStyle(.menu).tint(Theme.accent)
                SecureField("كلمة مرور صفحة الراوتر", text: $password)
                    .textFieldStyle(.roundedBorder)
                Button {
                    Task { await vm.connect(passwordOverride: password.isEmpty ? nil : password) }
                } label: {
                    Text("اتصال").bold().frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Theme.accent).foregroundStyle(.black).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                Text("لازم جوالك على واي فاي الراوتر نفسه. كلمة المرور تنحفظ في Keychain فقط.")
                    .font(.caption).foregroundStyle(.gray)
            }
        }
    }

    private var signalCard: some View {
        Card {
            VStack(spacing: 14) {
                HStack {
                    Text("الإشارة \(vm.signal.networkType)").font(.headline).foregroundStyle(.white)
                    Spacer()
                    Text("النتيجة \(vm.signal.score)/100").font(.subheadline.bold())
                        .foregroundStyle(vm.signal.score > 60 ? Theme.green : Theme.orange)
                }
                HStack {
                    GaugeView(title: "RSRP", value: vm.signal.rsrp, unit: "dBm", minV: -120, maxV: -70)
                    Spacer()
                    GaugeView(title: "SINR", value: vm.signal.sinr, unit: "dB", minV: -5, maxV: 25)
                    Spacer()
                    GaugeView(title: "RSRQ", value: vm.signal.rsrq, unit: "dB", minV: -20, maxV: -3)
                }
                if vm.signal.nrRsrp != nil {
                    HStack {
                        GaugeView(title: "5G RSRP", value: vm.signal.nrRsrp, unit: "dBm", minV: -120, maxV: -70)
                        Spacer()
                        GaugeView(title: "5G SINR", value: vm.signal.nrSinr, unit: "dB", minV: -5, maxV: 25)
                        Spacer()
                        GaugeView(title: "5G RSRQ", value: vm.signal.nrRsrq, unit: "dB", minV: -20, maxV: -3)
                    }
                }
                HStack {
                    Label(formatRate(vm.traffic.downloadRate), systemImage: "arrow.down.circle.fill").foregroundStyle(Theme.green)
                    Spacer()
                    Label(formatRate(vm.traffic.uploadRate), systemImage: "arrow.up.circle.fill").foregroundStyle(Theme.accent)
                }.font(.subheadline)
                HStack {
                    TextField("اسم المكان لحفظ قراءة", text: $place).textFieldStyle(.roundedBorder)
                    Button("حفظ قراءة") { vm.saveReading(place: place.isEmpty ? "بدون اسم" : place); place = "" }
                        .buttonStyle(.bordered).tint(Theme.accent)
                }
            }
        }
    }

    private var quickActions: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            Button {
                Task { await vm.run("جارٍ تغيير IP…") {
                    let r = try await vm.client.changeIP()
                    return "IP: \(r.old) ← \(r.new)"
                } }
            } label: { ServiceTile(icon: "arrow.triangle.2.circlepath", title: "تغيير IP") }
            Button {
                Task { await vm.run("جارٍ تنشيط الدمج…") {
                    try await vm.client.activateAggregation(lte: vm.selectedLTE, nr: vm.selectedNR)
                    return "تم تنشيط الدمج"
                } }
            } label: { ServiceTile(icon: "bolt.fill", title: "تنشيط الدمج", color: Theme.orange) }
            Button {
                Task { await vm.refreshAll() }
            } label: { ServiceTile(icon: "arrow.clockwise", title: "تحديث", color: Theme.green) }
        }.buttonStyle(.plain).disabled(!vm.connected || vm.busy)
    }

    private var bandsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("الترددات النشطة").font(.headline).foregroundStyle(.white)
                RowItem(title: "النطاق الحالي", value: vm.signal.band)
                RowItem(title: "PCI", value: vm.signal.pci)
                RowItem(title: "EARFCN / NR-ARFCN", value: vm.signal.earfcn)
                RowItem(title: "Cell ID", value: vm.signal.cellId)
            }
        }
    }

    private var cellsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("الخلايا المجاورة والثانوية").font(.headline).foregroundStyle(.white)
                if vm.cells.isEmpty {
                    Text(vm.connected ? "لا خلايا ظاهرة من الراوتر حالياً." : "اتصل لعرض الخلايا.")
                        .font(.caption).foregroundStyle(.gray)
                }
                ForEach(vm.cells) { cell in
                    HStack {
                        Text("PCI \(cell.pci)").foregroundStyle(.white)
                        Text(cell.band).foregroundStyle(Theme.accent)
                        Spacer()
                        Text(cell.rsrp.map { String(format: "%.0f dBm", $0) } ?? "—").foregroundStyle(.gray)
                    }.font(.subheadline)
                }
            }
        }
    }

    private var infoCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("معلومات الجهاز").font(.headline).foregroundStyle(.white)
                RowItem(title: "الطراز", value: vm.info.deviceName)
                RowItem(title: "IP الخارجي", value: vm.info.wanIP)
                RowItem(title: "البرمجية", value: vm.info.softwareVersion)
                RowItem(title: "العتاد", value: vm.info.hardwareVersion)
                RowItem(title: "إجمالي التنزيل", value: formatBytes(vm.traffic.totalDownload))
                RowItem(title: "إجمالي الرفع", value: formatBytes(vm.traffic.totalUpload))
            }
        }
    }
}

struct AddDeviceView: View {
    @EnvironmentObject var vm: RouterViewModel
    @Environment(\.dismiss) var dismiss
    @State private var name = ""; @State private var host = "192.168.8.1"
    @State private var username = "admin"; @State private var password = ""
    @State private var model = "Huawei H155-381"
    var body: some View {
        NavigationStack {
            Form {
                TextField("الاسم", text: $name)
                TextField("العنوان", text: $host).keyboardType(.decimalPad)
                TextField("اسم المستخدم", text: $username)
                SecureField("كلمة المرور", text: $password)
                TextField("الطراز", text: $model)
                Button("حفظ") {
                    vm.addDevice(RouterDevice(name: name.isEmpty ? "راوتر هواوي" : name,
                                              host: host, username: username, model: model),
                                 password: password)
                    dismiss()
                }
            }.navigationTitle("إضافة جهاز هواوي")
        }
    }
}

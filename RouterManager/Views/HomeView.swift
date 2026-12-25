import SwiftUI

struct HomeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var password = ""
    @State private var showAddDevice = false
    @State private var showAntenna = false
    @State private var processing = false
    @State private var place = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    deviceBar
                    if !vm.connected { connectCard }
                    quickTiles
                    activeBands
                    bandsAndMode
                    trafficCard
                    infoCard
                }.padding()
            }
            .background(Theme.bg)
            .navigationBarHidden(true)
            .sheet(isPresented: $showAddDevice) { AddDeviceView() }
            .fullScreenCover(isPresented: $showAntenna) { AntennaView() }
            .overlay { if processing { ProcessingOverlay() } }
            .task {
                if vm.autoConnect && !vm.connected && !(vm.selected.map { vm.password(for: $0) } ?? "").isEmpty {
                    await vm.connect()
                }
            }
        }
    }

    private var deviceBar: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: "wifi.router.fill").font(.title2).foregroundStyle(Theme.orange)
                    .frame(width: 52, height: 52).background(Theme.orange.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 2) {
                    Text(vm.selected?.name ?? "Huawei").font(.headline).foregroundStyle(.white)
                    Text("IP: \(vm.selected?.host ?? "192.168.8.1")").font(.caption).foregroundStyle(.gray)
                    Text(vm.statusMessage.isEmpty ? (vm.connected ? "متصل" : "غير متصل") : vm.statusMessage)
                        .font(.caption).foregroundStyle(vm.connected ? Theme.green : Theme.orange).lineLimit(2)
                }
                Spacer()
                Circle().fill(vm.connected ? Theme.green : Theme.red).frame(width: 12, height: 12)
                Button { showAddDevice = true } label: {
                    Image(systemName: "camera.fill").foregroundStyle(.white)
                }
                if vm.connected {
                    Button(role: .destructive) { Task { await vm.disconnect() } } label: {
                        Image(systemName: "power").foregroundStyle(Theme.red)
                    }
                }
            }
        }
    }

    private var connectCard: some View {
        Card {
            VStack(spacing: 12) {
                SecureField("كلمة مرور صفحة الراوتر", text: $password)
                    .textFieldStyle(.roundedBorder)
                Button(vm.busy ? "جارٍ الاتصال…" : "اتصال بالمودم") {
                    Task { await vm.connect(passwordOverride: password.isEmpty ? nil : password) }
                }.buttonStyle(.borderedProminent).disabled(vm.busy)
                Text("كن على واي فاي المودم نفسه. كلمة المرور تُحفظ في Keychain فقط.")
                    .font(.caption).foregroundStyle(.gray)
            }
        }
    }

    private var quickTiles: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            NavigationLink { DeviceInfoView() } label: {
                ServiceTile(icon: "info.circle.fill", title: "معلومات الجهاز", color: Theme.accent)
            }
            NavigationLink { SpeedView() } label: {
                ServiceTile(icon: "speedometer", title: "قياس السرعة", color: Theme.green)
            }
            Button {
                processing = true
                Task {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    processing = false; showAntenna = true
                }
            } label: {
                ServiceTile(icon: "antenna.radiowaves.left.and.right", title: "وضع توجيه الأنتنينا", color: Theme.orange)
            }
            NavigationLink { BandsView() } label: {
                ServiceTile(icon: "slider.horizontal.3", title: "إدارة الترددات", color: Theme.purple)
            }
            NavigationLink { NetworkModeView() } label: {
                ServiceTile(icon: "network", title: "وضع الشبكة", color: Theme.accent)
            }
            NavigationLink { CellLockView() } label: {
                ServiceTile(icon: "lock.fill", title: "قفل الخلية", color: Theme.red)
            }
        }.buttonStyle(.plain)
    }

    private var activeBands: some View {
        Card(border: Theme.purple.opacity(0.45)) {
            VStack(spacing: 12) {
                HStack {
                    Text("الترددات النشطة").font(.headline).foregroundStyle(.white)
                    Spacer()
                    Text(vm.signal.nrRsrp != nil ? "5G+" : "4G+")
                        .font(.caption.bold()).foregroundStyle(Theme.green)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.green.opacity(0.15)).clipShape(Capsule())
                    Button("تنشيط الدمج") {
                        Task { await vm.run("جارٍ تنشيط الدمج…") {
                            try await vm.client.activateAggregation(lte: vm.selectedLTE, nr: vm.selectedNR)
                            return "أُعيد تطبيق الترددات لتنشيط الدمج"
                        } }
                    }.font(.caption.bold()).buttonStyle(.bordered).disabled(!vm.connected || vm.busy)
                }
                SignalDisplayView(signal: vm.signal, mode: vm.displayMode,
                                  hidden: vm.hidden(for: vm.displayMode))
                if !vm.connected {
                    Text("اتصل بالمودم لقراءة الإشارة الحية.").font(.caption).foregroundStyle(.gray)
                }
            }
        }
    }

    private var bandsAndMode: some View {
        Card {
            VStack(spacing: 12) {
                SectionTitle(ar: "إدارة الترددات ووضع الشبكة", en: "BANDS & NETWORK MODE")
                HStack(spacing: 10) {
                    NavigationLink { BandsView() } label: {
                        Text("إدارة الترددات").bold().frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Theme.purple.opacity(0.2)).foregroundStyle(Theme.purple)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    NavigationLink { NetworkModeView() } label: {
                        Text("وضع الشبكة").bold().frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Theme.accent.opacity(0.2)).foregroundStyle(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }.buttonStyle(.plain)
                HStack {
                    TextField("اسم المكان لحفظ قراءة", text: $place).textFieldStyle(.roundedBorder)
                    Button("حفظ قراءة") { vm.saveReading(place: place.isEmpty ? "قراءة" : place); place = "" }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private var trafficCard: some View {
        Card {
            VStack(spacing: 10) {
                SectionTitle(ar: "الاستهلاك والسرعة الحالية", en: "TRAFFIC")
                RowItem(title: "تنزيل الآن", value: formatRate(vm.traffic.downloadRate))
                RowItem(title: "رفع الآن", value: formatRate(vm.traffic.uploadRate))
                RowItem(title: "إجمالي التنزيل", value: formatBytes(vm.traffic.totalDownload))
                RowItem(title: "إجمالي الرفع", value: formatBytes(vm.traffic.totalUpload))
            }
        }
    }

    private var infoCard: some View {
        Card {
            VStack(spacing: 10) {
                SectionTitle(ar: "معلومات الجهاز", en: "DEVICE INFO")
                RowItem(title: "الجهاز", value: vm.info.deviceName.isEmpty ? (vm.selected?.model ?? "") : vm.info.deviceName)
                RowItem(title: "IP المودم الخارجي", value: vm.info.wanIP)
                RowItem(title: "إصدار البرنامج", value: vm.info.softwareVersion)
                NavigationLink { DeviceInfoView() } label: {
                    Text("كل المعلومات").font(.caption.bold()).foregroundStyle(Theme.accent)
                }
            }
        }
    }
}

struct DeviceInfoView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Card {
                    VStack(spacing: 12) {
                        SectionTitle(ar: "معلومات الجهاز", en: "DEVICE INFO")
                        RowItem(title: "اسم الجهاز", value: vm.info.deviceName)
                        RowItem(title: "الموديل المحفوظ", value: vm.selected?.model ?? "")
                        RowItem(title: "العنوان المحلي", value: vm.selected?.host ?? "")
                        RowItem(title: "IP الخارجي للمودم", value: vm.info.wanIP)
                        RowItem(title: "إصدار البرنامج", value: vm.info.softwareVersion)
                        RowItem(title: "إصدار العتاد", value: vm.info.hardwareVersion)
                        RowItem(title: "الرقم التسلسلي", value: masked(vm.info.serial))
                        RowItem(title: "IMEI (عرض مقنّع فقط)", value: masked(vm.info.imei))
                        RowItem(title: "MAC", value: vm.info.macAddress)
                        RowItem(title: "مدة التشغيل", value: vm.info.uptime)
                    }
                }
                Text("المعلومات تعتمد على الراوتر المتصل فعلياً، وتُقرأ منه مباشرة.")
                    .font(.caption).foregroundStyle(.gray)
            }.padding()
        }.background(Theme.bg).navigationTitle("معلومات الجهاز")
            .task { if vm.connected { await vm.refreshAll() } }
    }
    private func masked(_ v: String) -> String {
        guard v.count > 4 else { return v.isEmpty ? "—" : "••••" }
        return "••••" + String(v.suffix(4))
    }
}

struct AddDeviceView: View {
    @EnvironmentObject var vm: RouterViewModel
    @Environment(\.dismiss) var dismiss
    var editing: RouterDevice? = nil
    @State private var name = "Huawei"
    @State private var host = "192.168.8.1"
    @State private var username = "admin"
    @State private var model = "Huawei"
    @State private var password = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("اضافة Router") {
                    TextField("الاسم", text: $name)
                    TextField("العنوان IP", text: $host).keyboardType(.decimalPad)
                    TextField("اسم المستخدم", text: $username)
                    SecureField("كلمة المرور", text: $password)
                    TextField("الموديل", text: $model)
                }
                Button(editing == nil ? "حفظ واتصال" : "حفظ التعديل") {
                    if var device = editing {
                        device.name = name; device.host = host; device.username = username; device.model = model
                        vm.updateDevice(device, password: password)
                    } else {
                        vm.addDevice(RouterDevice(name: name, host: host, username: username, model: model),
                                     password: password)
                    }
                    dismiss()
                    Task { await vm.connect() }
                }.disabled(host.isEmpty)
            }.navigationTitle(editing == nil ? "اضافة Router" : "تعديل الجهاز")
            .onAppear {
                if let d = editing {
                    name = d.name; host = d.host; username = d.username; model = d.model
                }
            }
        }
    }
}

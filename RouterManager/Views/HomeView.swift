import SwiftUI

struct HomeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var password = ""
    @State private var showAddDevice = false
    @State private var showAntenna = false
    @State private var processing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    topCard
                    activeBands
                }.padding(.horizontal, 8).padding(.vertical, 6)
            }
            .background(Theme.bg)
            .navigationBarHidden(true)
            .sheet(isPresented: $showAddDevice) { AddDeviceView() }
            .fullScreenCover(isPresented: $showAntenna) { AntennaView() }
            .overlay { if processing { ProcessingOverlay() } }
            .task { await vm.autoConnectOnce() }
        }
    }

    // الشريط العلوي والأزرار السريعة في بطاقة واحدة مثل الأصلي
    private var topCard: some View {
        Card {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "wifi.router.fill")
                        .font(.system(size: 17)).foregroundStyle(.gray)
                    TextField("admin", text: .constant(vm.selected?.username ?? "admin"))
                        .font(.subheadline).foregroundStyle(.gray)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, 10).frame(height: 40)
                        .background(Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.10)))
                        .disabled(true)
                    Button {
                        if vm.connected { Task { await vm.disconnect() } }
                        else { Task { await vm.connect(passwordOverride: password.isEmpty ? nil : password) } }
                    } label: {
                        Image(systemName: vm.connected ? "burst.fill" : "power")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(vm.connected ? Theme.red : Theme.green)
                            .frame(width: 40, height: 40)
                            .background((vm.connected ? Theme.red : Theme.green).opacity(0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke((vm.connected ? Theme.red : Theme.green).opacity(0.45)))
                    }.disabled(vm.busy)
                    Button { showAddDevice = true } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 17)).foregroundStyle(Theme.cyan)
                            .frame(width: 40, height: 40)
                            .background(Theme.cyan.opacity(0.13))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cyan.opacity(0.40)))
                    }
                }
                if !vm.connected {
                    HStack(spacing: 10) {
                        SecureField("كلمة مرور صفحة الراوتر", text: $password)
                            .textContentType(.password).autocorrectionDisabled()
                            .font(.subheadline).foregroundStyle(.white)
                            .padding(.horizontal, 12).frame(height: 40)
                            .background(Theme.card2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.10)))
                        Button(vm.busy ? "جارٍ…" : "اتصال") {
                            Task { await vm.connect(passwordOverride: password.isEmpty ? nil : password) }
                        }.font(.subheadline.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 18).frame(height: 40)
                            .background(Theme.green)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .disabled(vm.busy)
                    }
                    if !vm.statusMessage.isEmpty {
                        Text(vm.statusMessage).font(.caption).foregroundStyle(Theme.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Divider().overlay(Color.white.opacity(0.15))
                HStack(spacing: 8) {
                    NavigationLink { DeviceInfoView() } label: {
                        quickButton(icon: "info.circle.fill", title: "معلومات الجهاز",
                                    top: vm.info.deviceName.isEmpty ? (vm.selected?.model ?? "") : vm.info.deviceName,
                                    color: .gray)
                    }
                    NavigationLink { SpeedView() } label: {
                        quickButton(icon: "gauge.with.needle", title: "قياس السرعة", top: "", color: .gray)
                    }
                    Button {
                        processing = true
                        Task {
                            try? await Task.sleep(nanoseconds: 900_000_000)
                            processing = false; showAntenna = true
                        }
                    } label: {
                        quickButton(icon: "waveform.path.ecg", title: "وضع توجيه الأنتنينا", top: "",
                                    color: Theme.cyan, highlighted: true)
                    }
                }.buttonStyle(.plain)
                HStack(spacing: 8) {
                    NavigationLink { BandsView() } label: {
                        quickButton(icon: "slider.horizontal.3", title: "إدارة الترددات", top: "", color: .gray)
                    }
                    NavigationLink { NetworkModeView() } label: {
                        quickButton(icon: nil, title: "وضع الشبكة", top: "5G ⇄ 4G", color: .gray)
                    }
                }.buttonStyle(.plain)
            }
        }
    }

    private func quickButton(icon: String?, title: String, top: String, color: Color,
                             highlighted: Bool = false) -> some View {
        VStack(spacing: 4) {
            if let icon {
                HStack(spacing: 5) {
                    if !top.isEmpty {
                        Text(top).font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                    }
                    Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(highlighted ? Theme.cyan : Color.gray)
                }.frame(height: 17)
            } else {
                Text(top).font(.system(size: 11, weight: .semibold)).foregroundStyle(.gray)
                    .frame(height: 17)
            }
            Text(title).font(.system(size: 11, weight: .semibold))
                .foregroundStyle(highlighted ? Theme.cyan : .white).lineLimit(1)
        }.frame(maxWidth: .infinity).frame(height: 44)
            .background(highlighted ? Theme.cyan.opacity(0.10) : Theme.card2)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(highlighted ? Theme.cyan.opacity(0.55) : Color.white.opacity(0.09)))
    }

    private var activeBands: some View {
        Card {
            VStack(spacing: 9) {
                HStack(spacing: 7) {
                    Image(systemName: "scope").font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.purple)
                        .frame(width: 30, height: 30)
                        .background(Theme.purple.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text("الترددات النشطة").font(.subheadline.bold()).foregroundStyle(.white)
                    Spacer()
                    bandBadge("4G+", Theme.green)
                    bandBadge("5G+", Theme.purple)
                    Button("تنشيط الدمج") {
                        Task { await vm.run("جارٍ تنشيط الدمج…") {
                            try await vm.client.activateAggregation(lte: vm.selectedLTE, nr: vm.selectedNR)
                            return "أُعيد تطبيق الترددات لتنشيط الدمج"
                        } }
                    }.font(.caption.bold()).foregroundStyle(Theme.cyan)
                        .padding(.horizontal, 10).frame(height: 30)
                        .background(Theme.cyan.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan.opacity(0.55)))
                        .disabled(!vm.connected || vm.busy)
                }
                Divider().overlay(Color.white.opacity(0.15))
                SignalDisplayView(signal: vm.signal, mode: vm.displayMode,
                                  hidden: vm.hidden(for: vm.displayMode),
                                  bothBands: vm.displayMode == .gauges,
                                  secondaryLTE: vm.cells.first { $0.isSecondary && $0.type == "4G" },
                                  secondaryNR: vm.cells.first { $0.isSecondary && $0.type == "5G" })
            }
        }
    }

    private func bandBadge(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Text(title).font(.caption.bold()).foregroundStyle(color)
            Circle().fill(color).frame(width: 6, height: 6)
        }.padding(.horizontal, 9).frame(height: 30)
            .background(color.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.5)))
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
                        RowItem(title: "المشغّل", value: vm.info.operatorName)
                        RowItem(title: "حالة الاتصال", value: vm.info.connectionStatus)
                        RowItem(title: "حالة الشريحة", value: vm.info.simStatus)
                        RowItem(title: "WAN IPv6", value: vm.info.wanIPv6)
                        RowItem(title: "سرعة التنزيل الحالية", value: formatRate(vm.traffic.downloadRate))
                        RowItem(title: "سرعة الرفع الحالية", value: formatRate(vm.traffic.uploadRate))
                        RowItem(title: "إجمالي التنزيل", value: formatBytes(vm.traffic.totalDownload))
                        RowItem(title: "إجمالي الرفع", value: formatBytes(vm.traffic.totalUpload))
                        RowItem(title: "زمن الاتصال", value: vm.traffic.connectTime > 0 ? "\(vm.traffic.connectTime / 60) دقيقة" : "")
                        RowItem(title: "CWMP", value: vm.info.cwmpStatus)
                        RowItem(title: "تحديث البرمجية", value: vm.info.updateStatus)
                        HStack(spacing: 8) {
                            Button("فحص التحديث") {
                                Task { vm.info.updateStatus = await vm.client.onlineUpdateStatus() }
                            }.buttonStyle(.bordered).disabled(!vm.connected)
                            Button("قراءة CWMP") {
                                Task { vm.info.cwmpStatus = await vm.client.cwmpStatus() }
                            }.buttonStyle(.bordered).disabled(!vm.connected)
                        }
                    }
                }
                Text("المعلومات تعتمد على الراوتر المتصل فعلياً، وتُقرأ منه مباشرة.")
                    .font(.caption).foregroundStyle(.gray)
            }.padding()
        }.background(Theme.bg).navigationTitle("معلومات الجهاز")
            .task { if vm.connected { await vm.refreshInfo() } }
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

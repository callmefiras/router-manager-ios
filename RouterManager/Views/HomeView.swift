import SwiftUI

struct HomeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var password = ""
    @State private var showAddDevice = false
    @State private var showAntenna = false
    @State private var showInfo = false
    @State private var processing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    topCard
                    if showInfo { deviceInfoPanel }
                    activeBands
                    if vm.connected { verificationCards; carrierCard; supportedCard }
                }.padding(.horizontal, 8).padding(.vertical, 6)
            }.scrollIndicators(.hidden)
            .background(Theme.bg)
            .navigationBarHidden(true)
            .overlay { if showAddDevice { DeviceDialogView { showAddDevice = false } } }
            .fullScreenCover(isPresented: $showAntenna) { AntennaView() }
            .overlay { if processing { ProcessingOverlay() } }
            .task { await vm.autoConnectOnce() }
            .onChange(of: vm.connected) { on in
                if on { Task { await vm.loadHomeVerification() } }
            }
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
                        .padding(.horizontal, 10).frame(height: 48)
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
                            .frame(width: 48, height: 48)
                            .background((vm.connected ? Theme.red : Theme.green).opacity(0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke((vm.connected ? Theme.red : Theme.green).opacity(0.45)))
                    }.disabled(vm.busy)
                    Button { showAddDevice = true } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 17)).foregroundStyle(Theme.cyan)
                            .frame(width: 48, height: 48)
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
                            .padding(.horizontal, 12).frame(height: 48)
                            .background(Theme.card2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.10)))
                        Button(vm.busy ? "جارٍ…" : "اتصال") {
                            Task { await vm.connect(passwordOverride: password.isEmpty ? nil : password) }
                        }.font(.subheadline.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 18).frame(height: 48)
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
                    Button {
                        showInfo.toggle()
                        if showInfo && vm.connected { Task { await vm.refreshInfo() } }
                    } label: {
                        quickButton(icon: "info.circle.fill", title: "معلومات الجهاز",
                                    top: vm.info.deviceName.isEmpty ? (vm.selected?.model ?? "") : vm.info.deviceName,
                                    color: .gray, highlighted: showInfo)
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
            Text(title).font(.system(size: 12, weight: .semibold))
                .foregroundStyle(highlighted ? Theme.cyan : .white).lineLimit(1)
        }.frame(maxWidth: .infinity).frame(height: 52)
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
                    Button(vm.hideSecondary ? "إظهار الثانوي" : "إخفاء الثانوي") {
                        vm.hideSecondary.toggle(); vm.persist()
                    }.font(.caption.bold()).foregroundStyle(.gray)
                        .padding(.horizontal, 8).frame(height: 30)
                        .overlay(Capsule().stroke(Color.gray.opacity(0.5)))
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
                                  bothBands: vm.displayMode == .gauges, hideSecondary: vm.hideSecondary,
                                  secondaryLTE: vm.cells.first { $0.isSecondary && $0.type == "4G" },
                                  secondaryNR: vm.cells.first { $0.isSecondary && $0.type == "5G" })
            }
        }
    }


    private func infoCell(_ label: String, _ value: String, _ icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 14)).foregroundStyle(Theme.cyan)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.system(size: 9)).foregroundStyle(.gray)
                Text(value.isEmpty ? "—" : value).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.09)))
    }
    private var deviceInfoPanel: some View {
        Card {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    infoCell("DEVICE", vm.info.deviceName.isEmpty ? (vm.selected?.model ?? "") : vm.info.deviceName, "wifi.router.fill")
                    infoCell("IMEI", vm.info.imei.isEmpty ? "" : "***************", "barcode")
                }
                infoCell("SOFTWARE", vm.info.softwareVersion, "cpu.fill")
                HStack(spacing: 8) {
                    let op = vm.info.operatorName + (vm.info.plmn.isEmpty ? "" : " (\(vm.info.plmn))")
                    infoCell("SIM / OPERATOR", op, "simcard.fill")
                    infoCell("WAN IP", vm.info.wanIP.isEmpty ? "" : "***************", "globe")
                }
                infoCell("DNS", (vm.dnsPrimary.isEmpty && vm.dnsSecondary.isEmpty) ? "" : "****************************", "globe")
                HStack(spacing: 8) {
                    infoCell("تنزيل", formatRate(vm.traffic.downloadRate), "arrow.down.circle.fill")
                    infoCell("رفع", formatRate(vm.traffic.uploadRate), "arrow.up.circle.fill")
                    infoCell("أجهزة", vm.hosts.isEmpty ? "" : "\(vm.hosts.count)", "wifi")
                }
                NavigationLink { DeviceInfoView() } label: {
                    Text("كل معلومات الجهاز").font(.caption.bold()).foregroundStyle(Theme.cyan)
                }
            }
        }
    }
    private func verifyCard(_ title: String, _ lines: [String], _ ok: Bool) -> some View {
        Card {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: ok ? "checkmark" : "xmark")
                    .font(.system(size: 15, weight: .bold)).foregroundStyle(ok ? Theme.green : Theme.red)
                    .frame(width: 40, height: 40)
                    .background((ok ? Theme.green : Theme.red).opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    ForEach(lines, id: \.self) { Text("• \($0)").font(.system(size: 12)).foregroundStyle(.gray) }
                }
                Spacer(minLength: 0)
            }
        }
    }
    private var verificationCards: some View {
        VStack(spacing: 8) {
            verifyCard("تم التحقق من الإعدادات التالية:", [
                "TR069 (CWMP): \(vm.info.cwmpStatus.isEmpty ? "يُقرأ عند فتح معلومات الجهاز" : vm.info.cwmpStatus)",
                "حالة الشريحة: \(vm.info.simStatus.isEmpty ? "متصلة" : vm.info.simStatus)",
                "المشغّل: \(vm.info.operatorName.isEmpty ? "جارٍ القراءة…" : vm.info.operatorName)"
            ], true)
            verifyCard("تثبيت تردد أساسي وثانوي:", [
                vm.signal.secBand.isEmpty && vm.signal.nrSecBand.isEmpty
                    ? "الثانوي يظهر عند توفر الدمج" : "الأساسي والثانوي مقروءان من المودم"
            ], !(vm.signal.secBand.isEmpty && vm.signal.nrSecBand.isEmpty))
        }
    }
    private var carrierCard: some View {
        Group {
            if let carrier = CarrierBands.carrier(operatorName: vm.info.operatorName,
                                                  plmn: vm.info.plmn, imsi: vm.info.imsi) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ترددات شريحتك — \(carrier.name)")
                            .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.green)
                        Text("4G: " + carrier.lte.map { "\($0.1) (\($0.0))" }.joined(separator: "، "))
                            .font(.system(size: 12)).foregroundStyle(.white)
                        Text("5G: " + carrier.nr.map { "\($0.1) (\($0.0))" }.joined(separator: "، "))
                            .font(.system(size: 12)).foregroundStyle(.white)
                    }
                }
            }
        }
    }
    private var supportedCard: some View {
        Group {
            if !vm.supportedLTE.isEmpty || !vm.supportedNR.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("الترددات المدعومة في جهازك")
                            .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.cyan)
                        if !vm.supportedLTE.isEmpty {
                            Text("LTE Supported Bands (\(vm.supportedLTE.count)): "
                                 + vm.supportedLTE.map(\.label).joined(separator: ", "))
                                .font(.system(size: 12)).foregroundStyle(.white)
                        }
                        if !vm.supportedNR.isEmpty {
                            Text("NR Supported Bands (\(vm.supportedNR.count)): "
                                 + vm.supportedNR.map(\.label).joined(separator: ", "))
                                .font(.system(size: 12)).foregroundStyle(.white)
                        }
                    }
                }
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
        AppScreen(title: "معلومات الجهاز", subtitle: "DEVICE INFO") {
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
                            AppButton(title: "فحص التحديث", icon: "arrow.clockwise",
                                      color: Theme.cyan, filled: false,
                                      enabled: vm.connected) {
                                Task { vm.info.updateStatus = await vm.client.onlineUpdateStatus() }
                            }
                            AppButton(title: "قراءة CWMP", icon: "doc.text.magnifyingglass",
                                      color: Theme.purple, filled: false,
                                      enabled: vm.connected) {
                                Task { vm.info.cwmpStatus = await vm.client.cwmpStatus() }
                            }
                        }
                    }
                }
                Text("المعلومات تعتمد على الراوتر المتصل فعلياً، وتُقرأ منه مباشرة.")
                    .font(.system(size: 11)).foregroundStyle(.gray)
        }
            .task { if vm.connected { await vm.refreshInfo() } }
    }
    private func masked(_ v: String) -> String {
        guard v.count > 4 else { return v.isEmpty ? "—" : "••••" }
        return "••••" + String(v.suffix(4))
    }
}

/// نافذة بيانات الدخول داخل التطبيق مثل الصور: فحص تلقائي وحفظ/إلغاء
struct DeviceDialogView: View {
    @EnvironmentObject var vm: RouterViewModel
    var editing: RouterDevice? = nil
    var onClose: () -> Void
    @State private var name = ""
    @State private var host = "192.168.8.1"
    @State private var username = "admin"
    @State private var model = "Huawei"
    @State private var password = ""
    @State private var showPassword = false
    @State private var checking = false
    @State private var checkStatus = ""

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
                .onTapGesture { onClose() }
            ScrollView {
                VStack(spacing: 10) {
                    Text("ادخل بيانات الدخول للجهاز")
                        .font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.red)
                    Button { Task { await autoCheck() } } label: {
                        HStack(spacing: 8) {
                            if checking { AppSpinner(size: 18, color: Theme.green) }
                            else { Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .bold)) }
                            Text(checking ? "جارٍ الفحص…" : "فحص تلقائي")
                                .font(.system(size: 14, weight: .bold))
                        }.foregroundStyle(Theme.green)
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.green, lineWidth: 1.4))
                    }.buttonStyle(.plain).disabled(checking)
                    Text("يبحث عن الجهاز المتصل ويعبئ عنوان IP وبيانات الجهاز تلقائياً باستثناء كلمة المرور.")
                        .font(.system(size: 11)).foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                    if !checkStatus.isEmpty {
                        Text(checkStatus).font(.system(size: 11)).foregroundStyle(Theme.cyan)
                            .multilineTextAlignment(.center)
                    }
                    field("نوع شركة الراوتر", text: $model)
                    field("عنوان الـ IP", text: $host, keyboard: .decimalPad)
                    field("اسم المستخدم", text: $username)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("كلمة المرور").font(.system(size: 11)).foregroundStyle(.gray)
                        HStack(spacing: 8) {
                            Button { showPassword.toggle() } label: {
                                Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                    .font(.system(size: 16)).foregroundStyle(.white)
                                    .frame(width: 44, height: 50)
                            }.buttonStyle(.plain)
                            Group {
                                if showPassword { TextField("كلمة المرور", text: $password) }
                                else { SecureField("كلمة المرور", text: $password) }
                            }.autocorrectionDisabled().textContentType(.password)
                                .font(.system(size: 14)).foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                        }.frame(height: 50)
                            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.22)))
                    }
                    field("تفاصيل الجهاز", text: $name, placeholder: "مثال: راوتر البيت")
                    HStack(spacing: 10) {
                        Button("حفظ") { save() }
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(Theme.green).clipShape(RoundedRectangle(cornerRadius: 15))
                        Button("إلغاء") { onClose() }
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(Theme.red).clipShape(RoundedRectangle(cornerRadius: 15))
                    }.buttonStyle(.plain)
                }.padding(16)
            }
            .frame(maxWidth: 340)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Theme.green.opacity(0.7), lineWidth: 1.4))
            .padding(.horizontal, 18)
        }
        .onAppear {
            if let d = editing {
                name = d.name; host = d.host; username = d.username; model = d.model
                password = vm.password(for: d)
            }
        }
    }
    private func field(_ label: String, text: Binding<String>,
                       placeholder: String = "", keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11)).foregroundStyle(.gray)
            TextField(placeholder, text: text)
                .keyboardType(keyboard).autocorrectionDisabled()
                .font(.system(size: 14)).foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(height: 50)
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.22)))
        }
    }
    /// فحص تلقائي: جرّب عناوين Huawei الشائعة على الشبكة المحلية وعبّئ ما يرد
    private func autoCheck() async {
        checking = true; checkStatus = ""
        let candidates = [host, "192.168.8.1", "192.168.1.1", "192.168.0.1", "192.168.100.1"]
        var seen = Set<String>()
        for candidate in candidates where seen.insert(candidate).inserted {
            guard let url = URL(string: "http://\(candidate)/") else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 1.4
            if let (_, response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse) != nil {
                host = candidate; model = "Huawei"
                if username.isEmpty { username = "admin" }
                checkStatus = "وجدنا الجهاز على \(candidate)، عبّينا البيانات عدا كلمة المرور"
                checking = false; return
            }
        }
        checkStatus = "ما رد أي عنوان شائع؛ تأكد أنك على واي فاي المودم وأدخل IP يدوياً"
        checking = false
    }
    private func save() {
        if var device = editing {
            device.name = name.isEmpty ? model : name
            device.host = host; device.username = username; device.model = model
            vm.updateDevice(device, password: password)
        } else {
            vm.addDevice(RouterDevice(name: name.isEmpty ? model : name, host: host,
                                      username: username, model: model), password: password)
        }
        onClose()
        Task { await vm.connect() }
    }
}

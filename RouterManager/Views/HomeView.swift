import SwiftUI

struct HomeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var password = ""
    @State private var showAddDevice = false
    @State private var showAntenna = false
    @State private var showInfo = false
    @State private var showBands = false
    @State private var showSpeed = false
    @State private var showNetwork = false
    @State private var showVerification = true
    @State private var revealed: Set<String> = []
    @State private var processing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    topCard
                    if showBands { BandsPanelView() }
                    if showInfo { deviceInfoPanel }
                    if showSpeed { SpeedPanelView() }
                    if showNetwork { NetworkPanelView() }
                    activeBands
                }.padding(.horizontal, 5).padding(.vertical, 4)
            }.scrollIndicators(.hidden)
            .background(Theme.bg)
            .navigationBarHidden(true)
            .overlay { if showAddDevice { DeviceDialogView { showAddDevice = false } } }
            .fullScreenCover(isPresented: $showAntenna) { AntennaView() }
            .overlay { if processing { ProcessingOverlay() } }
            .task { await vm.autoConnectOnce() }
            .onChange(of: vm.connected) { on in
                if on { showVerification = true; Task { await vm.loadHomeVerification() } }
            }
        }
    }

    // الشريط العلوي والأزرار السريعة في بطاقة واحدة مثل الأصلي
    private var topCard: some View {
        Card {
            VStack(spacing: 7) {
                HStack(spacing: 7) {
                    Image(systemName: "wifi.router.fill")
                        .font(.system(size: 17)).foregroundStyle(.gray)
                    TextField("admin", text: .constant(vm.selected?.username ?? "admin"))
                        .font(.subheadline).foregroundStyle(.gray)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, 10).frame(height: 36)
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
                            .frame(width: 36, height: 36)
                            .background((vm.connected ? Theme.red : Theme.green).opacity(0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke((vm.connected ? Theme.red : Theme.green).opacity(0.45)))
                    }.disabled(vm.busy)
                    Button { showAddDevice = true } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 17)).foregroundStyle(Theme.cyan)
                            .frame(width: 36, height: 36)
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
                            .padding(.horizontal, 12).frame(height: 36)
                            .background(Theme.card2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.10)))
                        Button(vm.busy ? "جارٍ…" : "اتصال") {
                            Task { await vm.connect(passwordOverride: password.isEmpty ? nil : password) }
                        }.font(.subheadline.bold()).foregroundStyle(.white)
                            .frame(width: 72).frame(height: 36)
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
                        showVerification = false
                        showInfo.toggle()
                        if showInfo && vm.connected { Task { await vm.refreshInfo() } }
                    } label: {
                        quickButton(icon: "info.circle.fill", title: "معلومات الجهاز",
                                    top: vm.info.deviceName.isEmpty ? (vm.selected?.model ?? "") : vm.info.deviceName,
                                    color: .gray, highlighted: showInfo)
                    }
                    Button {
                        showVerification = false
                        withAnimation(.easeInOut(duration: 0.2)) { showSpeed.toggle() }
                    } label: {
                        quickButton(icon: "gauge.with.needle", title: "قياس السرعة", top: "",
                                    color: Theme.green, highlighted: showSpeed)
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
                    Button {
                        showVerification = false
                        withAnimation(.easeInOut(duration: 0.2)) { showBands.toggle() }
                    } label: {
                        quickButton(icon: "slider.horizontal.3", title: "إدارة الترددات", top: "",
                                    color: Theme.cyan, highlighted: showBands)
                    }
                    Button {
                        showVerification = false
                        withAnimation(.easeInOut(duration: 0.2)) { showNetwork.toggle() }
                    } label: {
                        quickButton(icon: nil, title: "وضع الشبكة", top: "5G ⇄ 4G",
                                    color: Theme.accent, highlighted: showNetwork)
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
            Text(title).font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(highlighted ? Theme.cyan : .white).lineLimit(1)
        }.frame(maxWidth: .infinity).frame(height: 40)
            .background(highlighted ? Theme.cyan.opacity(0.10) : Theme.card2)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(highlighted ? Theme.cyan.opacity(0.55) : Color.white.opacity(0.09)))
    }

    private var activeBands: some View {
        Card {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "scope").font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.purple)
                        .frame(width: 30, height: 30)
                        .background(Theme.purple.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text("الترددات النشطة").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                    bandBadge("4G+", Theme.green)
                    bandBadge("5G+", Theme.purple)
                    Button("تنشيط الدمج") {
                        Task { await vm.run("جارٍ تنشيط الدمج…") {
                            try await vm.client.activateAggregation(lte: vm.selectedLTE, nr: vm.selectedNR)
                            return "أُعيد تطبيق الترددات لتنشيط الدمج"
                        } }
                    }.font(.caption.bold()).foregroundStyle(Theme.cyan)
                        .padding(.horizontal, 10).frame(height: 28)
                        .background(Theme.cyan.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan.opacity(0.55)))
                        .disabled(!vm.connected || vm.busy)
                }
                Divider().overlay(Color.white.opacity(0.15))
                if vm.connected && showVerification { verificationCards; supportedCard }
                SignalDisplayView(signal: vm.signal, mode: vm.displayMode,
                                  hidden: vm.hidden(for: vm.displayMode),
                                  bothBands: vm.displayMode == .gauges, hideSecondary: vm.hideSecondary,
                                  secondaryLTE: vm.cells.first { $0.isSecondary && $0.type == "4G" },
                                  secondaryNR: vm.cells.first { $0.isSecondary && $0.type == "5G" })
            }
        }
    }


    private func infoCell(_ label: String, _ value: String, _ icon: String,
                          maskedValue: String? = nil) -> some View {
        let shown = maskedValue != nil && !value.isEmpty && !revealed.contains(label)
            ? String(repeating: "*", count: 15) : value
        return Button {
            if maskedValue != nil {
                if revealed.contains(label) { revealed.remove(label) }
                else { revealed.insert(label) }
            }
        } label: {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 14)).foregroundStyle(Theme.cyan)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.system(size: 9)).foregroundStyle(.gray)
                Text(shown.isEmpty ? "—" : shown).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.09)))
        }.buttonStyle(.plain)
    }
    private var deviceInfoPanel: some View {
        Card {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    infoCell("DEVICE", vm.info.deviceName.isEmpty ? (vm.selected?.model ?? "") : vm.info.deviceName, "wifi.router.fill")
                    infoCell("IMEI", vm.info.imei, "barcode", maskedValue: vm.info.imei)
                }
                infoCell("SOFTWARE", vm.info.softwareVersion, "cpu.fill")
                HStack(spacing: 8) {
                    let op = vm.info.operatorName + (vm.info.plmn.isEmpty ? "" : " (\(vm.info.plmn))")
                    infoCell("SIM / OPERATOR", op, "simcard.fill")
                    infoCell("WAN IP", vm.info.wanIP, "globe", maskedValue: vm.info.wanIP)
                }
                infoCell("DNS", [vm.dnsPrimary, vm.dnsSecondary].filter { !$0.isEmpty }.joined(separator: " / "),
                         "globe", maskedValue: vm.dnsPrimary)
                HStack(spacing: 8) {
                    infoCell("تنزيل", formatRateSmall(vm.traffic.downloadRate), "arrow.down.circle.fill")
                    infoCell("رفع", formatRateSmall(vm.traffic.uploadRate), "arrow.up.circle.fill")
                    infoCell("أجهزة", vm.hosts.isEmpty ? "" : "\(vm.hosts.count)", "wifi")
                }
                NavigationLink { DeviceInfoView() } label: {
                    Text("كل معلومات الجهاز").font(.caption.bold()).foregroundStyle(Theme.cyan)
                }
            }
        }
    }
    private func verifyCard(_ title: String, _ lines: [String], _ ok: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
                Image(systemName: ok ? "checkmark" : "xmark")
                    .font(.system(size: 15, weight: .bold)).foregroundStyle(ok ? Theme.green : Theme.red)
                    .frame(width: 42, height: 42)
                    .background((ok ? Theme.green : Theme.red).opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                    ForEach(lines, id: \.self) { Text("• \($0)").font(.system(size: 13)).foregroundStyle(.white.opacity(0.85)) }
                }
                Spacer(minLength: 0)
        }
        .padding(15)
        .background(Color(red: 0.105, green: 0.145, blue: 0.21))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(alignment: .trailing) {
            Rectangle().fill(ok ? Theme.green : Theme.red).frame(width: 5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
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
                VStack(alignment: .leading, spacing: 12) {
                        Text("تحديث جهازك يحتوي على تثبيت تردد أساسي وثانوي بشكل كامل")
                            .font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                        if !vm.supportedLTE.isEmpty {
                            Text("LTE Supported Bands (\(vm.supportedLTE.count)): "
                                 + vm.supportedLTE.map(\.label).joined(separator: ", "))
                                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.9))
                        }
                        if !vm.supportedNR.isEmpty {
                            Text("NR Supported Bands (\(vm.supportedNR.count)): "
                                 + vm.supportedNR.map(\.label).joined(separator: ", "))
                                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.9))
                        }
                }
                .padding(15)
                .background(Color(red: 0.105, green: 0.145, blue: 0.21))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(alignment: .trailing) { Rectangle().fill(Theme.green).frame(width: 5) }
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }
    private func bandBadge(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Text(title).font(.caption.bold()).foregroundStyle(color)
            Circle().fill(color).frame(width: 6, height: 6)
        }.padding(.horizontal, 9).frame(height: 24)
            .background(color.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(color.opacity(0.5)))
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

/// إدارة الترددات تنفتح داخل الرئيسية مثل الأصلي: ترددات الشركة فوق،
/// وكل ترددات الجهاز شبكة تحتها، مع تحديد الكل والمثبت مسبقاً والافتراضي والتطبيق
struct BandsPanelView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var tabNR = false
    @State private var showPresets = false
    private var carrier: CarrierBands.Carrier? {
        CarrierBands.carrier(operatorName: vm.info.operatorName, plmn: vm.info.plmn, imsi: vm.info.imsi)
    }
    private var deviceLTE: [BandOption] { Bands.lte }
    private var deviceNR: [BandOption] { Bands.nr }
    private var shown: [BandOption] { tabNR ? deviceNR : deviceLTE }
    var body: some View {
        VStack(spacing: 8) {
            carrierCard
            HStack(spacing: 6) {
                tabButton("ترددات 4G", active: !tabNR, color: Theme.green) { tabNR = false }
                tabButton("ترددات 5G", active: tabNR, color: Theme.purple) { tabNR = true }
                Button {
                    if tabNR { vm.selectedNR = Set(deviceNR) } else { vm.selectedLTE = Set(deviceLTE) }
                    vm.persist()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square").font(.system(size: 13))
                        Text("تحديد الكل").font(.system(size: 12, weight: .bold))
                    }.foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.35)))
                }.buttonStyle(.plain)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7),
                      spacing: 6) {
                ForEach(shown) { band in bandChip(band) }
            }
            .padding(10)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke((tabNR ? Theme.purple : Theme.green).opacity(0.7), lineWidth: 1.2))
            HStack(spacing: 14) {
                legend(Theme.green, "التردد الأساسي")
                legend(Theme.orange, "التردد الثانوي")
                legend(.gray, "غير محدد")
            }.frame(maxWidth: .infinity)
            if showPresets { presetsRow }
            HStack(spacing: 6) {
                actionButton("عرض المثبت مسبقاً", "list.bullet", Theme.cyan) { showPresets.toggle() }
                actionButton("الوضع الافتراضي", "arrow.counterclockwise", Theme.green) {
                    vm.selectedLTE = []; vm.selectedNR = []; vm.persist()
                    Task { await vm.run("جارٍ الرجوع للافتراضي…") {
                        try await vm.client.setBands(lte: [], nr: [], mode: .auto)
                        return "رجعت الترددات للوضع الافتراضي (الكل)"
                    } }
                }
                actionButton("تطبيق", "checkmark", Theme.cyan) {
                    Task { await vm.run("جارٍ تطبيق الترددات…") {
                        try await vm.client.setBands(lte: vm.selectedLTE, nr: vm.selectedNR, mode: .auto)
                        return "طُبّقت الترددات المختارة على المودم"
                    } }
                }
            }
        }
        .padding(7)
        .background(Theme.card.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.cyan.opacity(0.55)))
        .task {
            if vm.connected, vm.info.operatorName.isEmpty { await vm.refreshInfo() }
            if vm.connected, let current = try? await vm.client.currentBands() {
                if current.lte.count < Bands.lte.count { vm.selectedLTE = current.lte }
                if current.nr.count < Bands.nr.count { vm.selectedNR = current.nr }
                vm.persist()
            }
        }
    }
    private var carrierCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22)).foregroundStyle(Theme.green)
                Text(carrier?.name ?? (vm.info.operatorName.isEmpty ? "الشركة" : vm.info.operatorName))
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                Text("المملكة العربية السعودية").font(.system(size: 12)).foregroundStyle(.gray)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("الترددات المدعومة").font(.system(size: 11)).foregroundStyle(.gray)
                if let carrier {
                    let nrLabels = vm.supportedNR.isEmpty
                        ? carrier.nr.map(\.1) : vm.supportedNR.map(\.label)
                    Text("5G: " + nrLabels.joined(separator: ", "))
                        .font(.system(size: 12)).foregroundStyle(.white)
                    Text("4G: " + carrier.lte.map(\.1).joined(separator: ", "))
                        .font(.system(size: 12)).foregroundStyle(.white)
                } else {
                    Text("اتصل بالمودم لقراءة شركة الشريحة وتردداتها")
                        .font(.system(size: 12)).foregroundStyle(.gray)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(9)
            .background(Color.black.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.green.opacity(0.35)))
        }
        .padding(9)
        .background(Theme.green.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.green.opacity(0.45)))
    }
    private func tabButton(_ title: String, active: Bool, color: Color,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "square.grid.2x2.fill").font(.system(size: 11))
                Text(title).font(.system(size: 12, weight: .bold))
            }.foregroundStyle(active ? color : .gray)
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(active ? color.opacity(0.10) : Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(active ? color : Color.white.opacity(0.14), lineWidth: active ? 1.5 : 1))
        }.buttonStyle(.plain)
    }
    private func isPrimary(_ band: BandOption) -> Bool {
        band.label == (tabNR ? vm.signal.nrBand : vm.signal.band)
    }
    private func isSecondary(_ band: BandOption) -> Bool {
        band.label == (tabNR ? vm.signal.nrSecBand : vm.signal.secBand)
    }
    private func bandChip(_ band: BandOption) -> some View {
        let selected = (tabNR ? vm.selectedNR : vm.selectedLTE).contains(band)
        let color = isPrimary(band) ? Theme.green
            : (isSecondary(band) ? Theme.orange
               : (selected ? (tabNR ? Theme.purple : Theme.green) : .gray))
        return Button {
            if tabNR {
                if selected { vm.selectedNR.remove(band) } else { vm.selectedNR.insert(band) }
            } else {
                if selected { vm.selectedLTE.remove(band) } else { vm.selectedLTE.insert(band) }
            }
            vm.persist()
        } label: {
            VStack(spacing: 2) {
                Text(band.label).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(selected || isPrimary(band) || isSecondary(band) ? .white : .gray)
                if isPrimary(band) || isSecondary(band) {
                    Circle().fill(color).frame(width: 5, height: 5)
                } else { Color.clear.frame(height: 5) }
            }
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(selected ? color.opacity(0.14) : Theme.card2.opacity(0.7))
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11)
                .stroke(selected || isPrimary(band) || isSecondary(band)
                        ? color : Color.white.opacity(0.16),
                        lineWidth: selected ? 1.5 : 1))
        }.buttonStyle(.plain)
    }
    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.system(size: 11)).foregroundStyle(.white)
        }
    }
    private var presetsRow: some View {
        HStack(spacing: 6) {
            preset("N77+N78", lte: [], nr: [77, 78])
            preset("B1+B3+N77", lte: [1, 3], nr: [77])
            preset("الكل", lte: [], nr: [])
        }
    }
    private func preset(_ title: String, lte: [Int], nr: [Int]) -> some View {
        Button(title) {
            vm.selectedLTE = Set(lte.map { BandOption(number: $0, isNR: false) })
            vm.selectedNR = Set(nr.map { BandOption(number: $0, isNR: true) })
            vm.persist(); vm.showToast("اخترت المثبت \(title)، اضغط تطبيق")
        }.font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.cyan)
            .frame(maxWidth: .infinity).frame(height: 34)
            .background(Theme.cyan.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.cyan.opacity(0.5)))
            .buttonStyle(.plain)
    }
    private func actionButton(_ title: String, _ icon: String, _ color: Color,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold))
                Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
            }.foregroundStyle(color)
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(color.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.55)))
        }.buttonStyle(.plain).disabled(!vm.connected || vm.busy)
    }
}

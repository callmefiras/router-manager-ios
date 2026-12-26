import SwiftUI
import CoreImage.CIFilterBuiltins

struct ServicesView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var confirmIP = false
    @State private var showIMEI = false
    @State private var processing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    Color.clear.frame(height: 0)
                        .task { if vm.connected { await vm.refreshInfo() } }
                    if !vm.statusMessage.isEmpty {
                        Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    section("الشبكة والاتصال", "NETWORK & CONNECTION", icon: "globe") {
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                tileButton("location.fill", "تغيير IP",
                                           vm.info.wanIP.isEmpty ? "" : "IP : \(vm.info.wanIP)", Theme.accent) { confirmIP = true }
                                navTile("square.grid.2x2.fill", "تغيير DNS",
                                        vm.dnsPrimary.isEmpty ? "" : "DNS : \(vm.dnsPrimary) || \(vm.dnsSecondary)",
                                        Theme.purple) { DNSView() }
                                tileButton("iphone.gen3", "إصلاح IMEI",
                                           "إصلاح هوية الجهاز عند فقدانه بسبب تحديث خاطئ",
                                           Color(red: 1.0, green: 0.45, blue: 0.65)) { showIMEI = true }
                            }
                            HStack(spacing: 8) {
                                navTile("doc.fill", "تغيير APN", "", Theme.green) { APNView() }
                                NavigationLink { ATView() } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "terminal.fill")
                                            .font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                                            .frame(width: 40, height: 40).background(Theme.card2)
                                            .clipShape(RoundedRectangle(cornerRadius: 11))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("AT Commands").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                            Text("التواصل مع المودم من خلال أوامر AT")
                                                .font(.system(size: 9)).foregroundStyle(.gray).lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 84)
                                        .background(Theme.card2.opacity(0.55))
                                        .clipShape(RoundedRectangle(cornerRadius: 13))
                                        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.10)))
                                }.buttonStyle(.plain).layoutPriority(1)
                            }
                        }
                    }
                    section("الفحص والقياسات", "SCAN & OPTIMIZATION", icon: "waveform.path.ecg") {
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                navTile("seal.fill", "التحسين الذكي", "أفضل بنق وسرعة", Theme.green) { OptimizerView() }
                                navTile("list.bullet.rectangle.fill", "فحص الترددات",
                                        "عرض الترددات المدعومة في منطقتك مع تفاصيلها", Theme.purple) { CellsView() }
                            }
                            HStack(spacing: 8) {
                                navTile("arrow.down.to.line", "تحسين السرعة",
                                        "تحسين وتعديل الترددات للحصول على أفضل سرعات", Theme.accent) { SpeedView() }
                                navTile("arrow.up.to.line", "تحسين الرفع",
                                        "الحصول على أفضل سرعة رفع للملفات والبث", Theme.orange) { SpeedView() }
                                navTile("gauge.with.needle", "تحسين PING",
                                        "الحصول على أفضل استجابة للألعاب", Theme.yellow) { SpeedView() }
                            }
                        }
                    }
                    section("التحكم المتقدم", "advance", icon: "globe") { grid {
                        navTile("message.fill", "إدارة رسائل SMS", "", Theme.green) { SMSView() }
                        navTile("person.2.fill", "إدارة الأجهزة المرتبطة", "", Theme.accent) { HostsView() }
                        navTile("shield.fill", "حظر المواقع", "", Theme.red) { BlockedSitesView() }
                        navTile("person.badge.shield.checkmark.fill", "التحكم الأسري", "", Theme.orange) { ParentalView() }
                        } }
                    section("تحسين الألعاب", "GAMETURBO", icon: "gamecontroller.fill") { grid {
                        navTile("gamecontroller.fill", "GameTurbo", "", Theme.purple) { GameTurboView() }
                        navTile("arrow.left.arrow.right", "UPnP / DMZ", "", Theme.accent) { UPnPView() }
                        navTile("arrow.triangle.branch", "تحويل المنافذ", "", Theme.green) { PortsView() }
                        } }
                    section("إجراءات الجهاز", "DEVICE ACTIONS", icon: "power") { grid {
                        tileButton("arrow.clockwise", "إعادة تشغيل", "", Theme.orange) {
                            processing = true
                            Task {
                                await vm.run("جارٍ إعادة التشغيل…") {
                                    try await vm.client.reboot(); vm.connected = false
                                    return "أُرسل أمر إعادة التشغيل، انتظر دقيقة ثم اتصل"
                                }
                                processing = false
                            }
                        }
                        tileButton("arrow.counterclockwise", "إعادة تعيين الإعدادات", "", Theme.red) {
                            Task { await vm.run("جارٍ إعادة تعيين الإعدادات…") {
                                try await vm.client.resetSettings()
                                return "أُرسل أمر إعادة تعيين الإعدادات"
                            } }
                        }
                        tileButton("power", "إيقاف التشغيل", "غير مدعوم عن بعد", .gray) {
                            vm.statusMessage = "هذا المودم لا يدعم الإيقاف عن بعد من واجهته؛ أوقفه من زر الجهاز."
                        }
                        } }
                    section("إدارة الجهاز المتقدمة", "ADVANCED DEVICE", icon: "gearshape.fill") { grid {
                        navTile("qrcode", "إنشاء QR ID", "", Theme.accent) { QRView() }
                        navTile("checkmark.seal.fill", "تطبيق الإعدادات", "", Theme.green) { ApplySettingsView() }
                        navTile("book.fill", "الشروحات", "", Theme.purple) { GuidesView() }
                        } }
                }.padding(.horizontal, 8).padding(.vertical, 6)
            }
            .background(Theme.bg)
            .navigationBarHidden(true)
            .overlay { if processing || vm.busy { ProcessingOverlay() } }
            .alert("هل تريد بالتأكيد اعادة تعيين IP", isPresented: $confirmIP) {
                Button("لا", role: .cancel) {}
                Button("نعم", role: .destructive) {
                    processing = true
                    Task {
                        await vm.run("جارٍ تغيير IP المودم…") {
                            let r = try await vm.client.changeIP { phase in
                                Task { @MainActor in vm.statusMessage = phase }
                            }
                            vm.info.wanIP = r.new
                            if r.changed {
                                return "تغيّر IP المودم: \(r.old.isEmpty ? "—" : r.old) ← \(r.new) (\(r.method))"
                            }
                            return "أُعيد الاتصال \(r.attempts) مرة لكن المشغّل أعطى نفس IP: \(r.new)"
                        }
                        processing = false
                    }
                }
            } message: { Text("سيتغير IP المودم الخارجي فعلياً وقد ينقطع الاتصال لحظات.") }
            .alert("إصلاح IMEI غير مفعّل", isPresented: $showIMEI) {
                Button("حسناً", role: .cancel) {}
            } message: { Text("تغيير أو إصلاح IMEI ممنوع، لذلك البلاطة موجودة بالشكل فقط وبدون أي كتابة.") }
        }
    }

    private func section<Content: View>(_ ar: String, _ en: String, icon: String = "globe",
                                        @ViewBuilder content: () -> Content) -> some View {
        Card {
            VStack(spacing: 9) {
                SectionTitle(ar: ar, en: en, icon: icon)
                content()
            }
        }
    }
    private func grid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                  spacing: 8) { content() }
    }
    private func navTile<Dest: View>(_ icon: String, _ title: String, _ sub: String,
                                     _ color: Color, @ViewBuilder dest: () -> Dest) -> some View {
        NavigationLink { dest() } label: { ServiceTile(icon: icon, title: title, subtitle: sub, color: color) }
            .buttonStyle(.plain)
    }
    private func tileButton(_ icon: String, _ title: String, _ sub: String,
                            _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) { ServiceTile(icon: icon, title: title, subtitle: sub, color: color) }
            .buttonStyle(.plain)
    }
}

struct DNSView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var manual = true
    @State private var primary = ""; @State private var secondary = ""
    @State private var loadedManual = true
    @State private var loadedPrimary = ""; @State private var loadedSecondary = ""
    @State private var pings: [String: Double] = [:]
    @State private var testing: Set<String> = []
    @State private var testingAll = false

    private var fastestName: String? { pings.min(by: { $0.value < $1.value })?.key }
    private func isValidIP(_ value: String) -> Bool {
        let parts = value.split(separator: ".")
        return parts.count == 4 && parts.allSatisfy { Int($0).map { (0...255).contains($0) } ?? false }
    }
    private var canApply: Bool {
        vm.connected && !vm.busy
            && (!manual || (isValidIP(primary) && (secondary.isEmpty || isValidIP(secondary))))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Card {
                    VStack(spacing: 8) {
                        HStack {
                            Text("إعدادات DNS").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                            Spacer()
                            Button {
                                Task { await testAll() }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.clockwise").font(.system(size: 10, weight: .bold))
                                    Text(testingAll ? "يختبر…" : "إعادة اختبار").font(.system(size: 10, weight: .bold))
                                }.foregroundStyle(Theme.green)
                                    .padding(.horizontal, 8).frame(height: 24)
                                    .background(Theme.green.opacity(0.10))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Theme.green.opacity(0.5)))
                            }.buttonStyle(.plain).disabled(testingAll)
                        }
                        Picker("الوضع", selection: $manual) {
                            Text("تلقائي").tag(false)
                            Text("يدوي").tag(true)
                        }.pickerStyle(.segmented)
                        if manual {
                            ForEach(NetTools.dnsPresets, id: \.name) { preset in
                                providerRow(preset)
                            }
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Primary").font(.system(size: 10)).foregroundStyle(.gray)
                                    TextField("1.1.1.1", text: $primary)
                                        .font(.system(size: 12)).keyboardType(.decimalPad)
                                        .autocorrectionDisabled()
                                        .padding(.horizontal, 8).frame(height: 34)
                                        .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 9))
                                        .overlay(RoundedRectangle(cornerRadius: 9)
                                            .stroke(isValidIP(primary) || primary.isEmpty
                                                    ? Color.white.opacity(0.10) : Theme.red.opacity(0.7)))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Secondary").font(.system(size: 10)).foregroundStyle(.gray)
                                    TextField("1.0.0.1", text: $secondary)
                                        .font(.system(size: 12)).keyboardType(.decimalPad)
                                        .autocorrectionDisabled()
                                        .padding(.horizontal, 8).frame(height: 34)
                                        .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 9))
                                        .overlay(RoundedRectangle(cornerRadius: 9)
                                            .stroke(isValidIP(secondary) || secondary.isEmpty
                                                    ? Color.white.opacity(0.10) : Theme.red.opacity(0.7)))
                                }
                            }
                            Text("مخصص: اكتب Primary/Secondary أو اختر مزوداً فوق")
                                .font(.system(size: 10)).foregroundStyle(.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text("تلقائي (ISP): المودم يأخذ DNS من المشغّل"
                                 + (loadedPrimary.isEmpty ? "" : " — الحالي \(loadedPrimary)"))
                                .font(.system(size: 11)).foregroundStyle(.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        HStack(spacing: 8) {
                            Button("إلغاء") {
                                manual = loadedManual; primary = loadedPrimary; secondary = loadedSecondary
                                vm.statusMessage = "أُلغي التعديل، رجعنا لقيم المودم الحالية"
                            }.font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 36)
                                .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.14)))
                            Button("تطبيق") {
                                Task {
                                    await vm.run("جارٍ تغيير DNS المودم…") {
                                        let d = try await vm.client.setDNS(
                                            primary: manual ? primary.trimmingCharacters(in: .whitespaces) : "",
                                            secondary: manual ? secondary.trimmingCharacters(in: .whitespaces) : "")
                                        vm.dnsPrimary = d.primary; vm.dnsSecondary = d.secondary
                                        loadedManual = manual; loadedPrimary = d.primary; loadedSecondary = d.secondary
                                        if manual { primary = d.primary; secondary = d.secondary }
                                        return manual ? "تم تطبيق DNS فعلياً: \(d.primary) / \(d.secondary)"
                                                      : "رجع DNS لتلقائي ISP: \(d.primary)"
                                    }
                                }
                            }.font(.system(size: 12, weight: .bold)).foregroundStyle(.black)
                                .frame(maxWidth: .infinity).frame(height: 36)
                                .background(canApply ? Theme.green : Theme.green.opacity(0.35))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .disabled(!canApply)
                        }.buttonStyle(.plain)
                        if !vm.statusMessage.isEmpty {
                            Text(vm.statusMessage).font(.system(size: 10)).foregroundStyle(.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }.padding(.horizontal, 8).padding(.vertical, 6)
        }.background(Theme.bg).navigationTitle("تغيير DNS")
        .task {
            if vm.connected, let d = try? await vm.client.dnsMode() {
                manual = d.manual; loadedManual = d.manual
                primary = d.primary; secondary = d.secondary
                loadedPrimary = d.primary; loadedSecondary = d.secondary
            }
            await testAll()
        }
    }

    private func providerRow(_ preset: (name: String, primary: String, secondary: String)) -> some View {
        let selected = primary == preset.primary && secondary == preset.secondary
        return HStack(spacing: 8) {
            Button {
                manual = true; primary = preset.primary; secondary = preset.secondary
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13)).foregroundStyle(selected ? Theme.green : .gray)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(preset.name).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                            if fastestName == preset.name {
                                Text("الأسرع").font(.system(size: 9, weight: .bold)).foregroundStyle(.black)
                                    .padding(.horizontal, 5).frame(height: 15)
                                    .background(Theme.green).clipShape(Capsule())
                            }
                        }
                        Text("\(preset.primary) / \(preset.secondary)")
                            .font(.system(size: 10)).foregroundStyle(.gray)
                    }
                    Spacer(minLength: 0)
                    if testing.contains(preset.name) {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Text(pings[preset.name].map { String(format: "%.0f ms", $0) } ?? "لا رد")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(pings[preset.name] == nil ? Theme.red : Theme.green)
                    }
                }
            }.buttonStyle(.plain)
            Button {
                Task { await test(preset) }
            } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.cyan).frame(width: 28, height: 28)
                    .background(Theme.cyan.opacity(0.10)).clipShape(Circle())
                    .overlay(Circle().stroke(Theme.cyan.opacity(0.45)))
            }.buttonStyle(.plain).disabled(testing.contains(preset.name))
        }.padding(.horizontal, 8).frame(height: 40)
            .background(selected ? Theme.green.opacity(0.08) : Theme.card2.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(selected ? Theme.green.opacity(0.7) : Color.white.opacity(0.08),
                        lineWidth: selected ? 1.4 : 1))
    }

    private func test(_ preset: (name: String, primary: String, secondary: String)) async {
        testing.insert(preset.name)
        let value = await NetTools.dnsPingAverage(ip: preset.primary, count: 2)
        if let value { pings[preset.name] = value } else { pings.removeValue(forKey: preset.name) }
        testing.remove(preset.name)
    }
    private func testAll() async {
        guard !testingAll else { return }
        testingAll = true
        testing = Set(NetTools.dnsPresets.map(\.name))
        await withTaskGroup(of: (String, Double?).self) { group in
            for preset in NetTools.dnsPresets {
                group.addTask { (preset.name, await NetTools.dnsPingAverage(ip: preset.primary, count: 2)) }
            }
            for await (name, value) in group {
                if let value { pings[name] = value } else { pings.removeValue(forKey: name) }
                testing.remove(name)
            }
        }
        testingAll = false
    }
}

struct APNView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var editing: APNProfile?
    @State private var creating = false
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
                    Button { editing = profile } label: { Image(systemName: "pencil") }
                }.swipeActions {
                    if !profile.isDefault {
                        Button(role: .destructive) {
                            Task {
                                await vm.run("جارٍ حذف APN…") {
                                    try await vm.client.deleteAPN(id: profile.id)
                                    return "حُذف \(profile.name)"
                                }
                                await vm.refreshProfiles()
                            }
                        } label: { Label("حذف", systemImage: "trash") }
                    }
                }
            }
            Button("إضافة ملف APN جديد") { creating = true }
                .disabled(!vm.connected)
            if vm.profiles.isEmpty { Text("اتصل بالمودم لعرض ملفات APN.").foregroundStyle(.gray) }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("تغيير APN")
        .task { if vm.connected { await vm.refreshProfiles() } }
        .sheet(item: $editing) { profile in APNEditView(profile: profile) }
        .sheet(isPresented: $creating) {
            APNEditView(profile: APNProfile(id: "", name: "", apn: ""), creating: true)
        }
    }
}

struct APNEditView: View {
    @EnvironmentObject var vm: RouterViewModel
    @Environment(\.dismiss) var dismiss
    var profile: APNProfile
    var creating = false
    @State private var name = ""; @State private var apn = ""; @State private var makeDefault = false
    var body: some View {
        NavigationStack {
            Form {
                TextField("الاسم", text: $name)
                TextField("APN", text: $apn)
                Toggle("تعيين افتراضي بعد الحفظ", isOn: $makeDefault)
                Button("حفظ على المودم") {
                    Task {
                        await vm.run("جارٍ حفظ APN…") {
                            if creating {
                                try await vm.client.createAPN(name: name, apn: apn,
                                                              makeDefault: makeDefault)
                            } else {
                                try await vm.client.updateAPN(id: profile.id, name: name, apn: apn,
                                                              makeDefault: makeDefault)
                            }
                            await vm.refreshProfiles()
                            return "حُفظ APN على المودم وتحققنا منه"
                        }
                        dismiss()
                    }
                }.disabled(!vm.connected || apn.isEmpty)
            }.navigationTitle(creating ? "ملف APN جديد" : "تعديل APN")
            .onAppear { name = profile.name; apn = profile.apn }
        }
    }
}

struct ATView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var output = ""
    private let commands = ["AT+CESQ", "AT+COPS?", "AT+ECELL", "AT+QENG=\"neighbourcell\"", "AT+CFUN?", "AT+QTEMP"]
    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("AT Commands").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        Text("واجهة المودم لا تفتح طرفية AT حرة؛ الأوامر المضمّنة الآمنة فقط، وتُنفذ قراءتها من بيانات المودم الحية.")
                            .font(.caption).foregroundStyle(.gray)
                        ForEach(commands, id: \.self) { cmd in
                            Button(cmd) { Task { await run(cmd) } }
                                .buttonStyle(.bordered).disabled(!vm.connected)
                        }
                        if !output.isEmpty {
                            Text(output).font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.green)
                        }
                    }
                }
            }.padding()
        }.background(Theme.bg).navigationTitle("AT Commands")
    }
    private func run(_ cmd: String) async {
        await vm.refreshSignal()
        let s = vm.signal
        switch cmd {
        case "AT+CESQ": output = "+CESQ: RSRP \(fmt(s.nrRsrp ?? s.rsrp)) RSRQ \(fmt(s.nrRsrq ?? s.rsrq)) SINR \(fmt(s.nrSinr ?? s.sinr))"
        case "AT+COPS?": output = "+COPS: \(s.networkType) \(s.nrBand.isEmpty ? s.band : s.nrBand)"
        case "AT+ECELL": output = "+ECELL: PCI \(s.nrPci.isEmpty ? s.pci : s.nrPci) ARFCN \(s.nrEarfcn.isEmpty ? s.earfcn : s.nrEarfcn)"
        case "AT+QENG=\"neighbourcell\"":
            await vm.refreshCells()
            output = vm.cells.isEmpty ? "+QENG: لا خلايا مجاورة ظاهرة"
                : vm.cells.prefix(8).map { "+QENG: \($0.type) \($0.band) PCI \($0.pci) ARFCN \($0.earfcn) RSRP \(fmt($0.rsrp))" }
                    .joined(separator: "\n")
        case "AT+CFUN?":
            output = "+CFUN: \(await vm.client.mobileDataOn() == false ? 0 : 1) (بيانات المودم)"
        default: output = "حرارة المودم غير مكشوفة في واجهة HiLink لهذا الطراز."
        }
    }
}

struct BandsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var supportedLTE: Set<BandOption>?
    @State private var supportedNR: Set<BandOption>?
    var body: some View {
        Form {
            if let carrier = CarrierBands.carrier(operatorName: vm.info.operatorName,
                                                  plmn: vm.info.plmn, imsi: vm.info.imsi) {
                Section("ترددات شريحتك — \(carrier.name)") {
                    Text("4G: " + carrier.lte.map { "\($0.1) (\($0.0))" }.joined(separator: "، "))
                        .font(.caption)
                    Text("5G: " + carrier.nr.map { "\($0.1) (\($0.0))" }.joined(separator: "، "))
                        .font(.caption)
                }
            }
            Section("نطاقات 4G") {
                ForEach(Bands.lte.filter { supportedLTE?.contains($0) ?? true }) { band in
                    toggle(band, in: $vm.selectedLTE)
                }
            }
            Section("نطاقات 5G") {
                ForEach(Bands.nr.filter { supportedNR?.contains($0) ?? true }) { band in
                    toggle(band, in: $vm.selectedNR)
                }
            }
            Section {
                Button("تطبيق قفل الترددات") {
                    Task { await vm.run("جارٍ تطبيق النطاقات…") {
                        try await vm.client.setBands(lte: vm.selectedLTE, nr: vm.selectedNR, mode: .auto)
                        return "طُبّقت النطاقات المختارة على المودم"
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
        }.navigationTitle("إدارة الترددات")
        .task {
            if vm.connected {
                if let current = try? await vm.client.currentBands() {
                    // الكل مفتوح يظهر كاختيار فارغ عندنا، لا نعلّم كل النطاقات
                    if current.lte.count < Bands.lte.count { vm.selectedLTE = current.lte }
                    if current.nr.count < Bands.nr.count { vm.selectedNR = current.nr }
                    vm.persist()
                }
                if let supported = await vm.client.supportedBands() {
                    supportedLTE = supported.lte; supportedNR = supported.nr
                }
            }
        }
    }
    private func toggle(_ band: BandOption, in set: Binding<Set<BandOption>>) -> some View {
        Toggle(band.label, isOn: Binding(
            get: { set.wrappedValue.contains(band) },
            set: { on in
                if on { set.wrappedValue.insert(band) } else { set.wrappedValue.remove(band) }
                vm.persist()
            }))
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
                        vm.saveCellLock(SavedCellLock(freq: freq, band: band, cellId: cellId, isNR: isNR))
                        return "قُفلت الخلية على المودم وحُفظت"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Button("إلغاء قفل الخلية") {
                    Task { await vm.run("جارٍ الإلغاء…") {
                        try await vm.client.unlockCell(); return "أُلغي قفل الخلية"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
            }
            Section("قفلات محفوظة (المثبت مسبقاً)") {
                ForEach(vm.savedCellLocks) { lock in
                    HStack {
                        Button(lock.title) {
                            freq = lock.freq; band = lock.band; cellId = lock.cellId; isNR = lock.isNR
                        }
                        Spacer()
                        Button("قفل") {
                            Task { await vm.run("جارٍ قفل الخلية…") {
                                try await vm.client.lockCell(freq: lock.freq, band: lock.band,
                                                             cellId: lock.cellId, isNR: lock.isNR)
                                return "قُفلت \(lock.title)"
                            } }
                        }.buttonStyle(.bordered).disabled(!vm.connected || vm.busy)
                    }
                }.onDelete { vm.savedCellLocks.remove(atOffsets: $0); vm.persist() }
                if vm.savedCellLocks.isEmpty { Text("لا قفلات محفوظة بعد.").foregroundStyle(.gray) }
                Button("حفظ البيانات الحالية كقفل") {
                    vm.saveCellLock(SavedCellLock(freq: freq, band: band, cellId: cellId, isNR: isNR))
                }.disabled(freq.isEmpty || cellId.isEmpty)
            }
            Section("من الخلايا الظاهرة") {
                ForEach(vm.cells) { cell in
                    Button("PCI \(cell.pci) — \(cell.band) — \(cell.earfcn)") {
                        freq = cell.earfcn; cellId = cell.pci
                        band = cell.band.filter(\.isNumber)
                        isNR = cell.type == "5G" || cell.band.hasPrefix("N")
                    }
                }
            }
        }.navigationTitle("قفل الخلية")
    }
}

struct NetworkModeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var current = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Card {
                    VStack(spacing: 8) {
                        SectionTitle(ar: "وضع الشبكة", en: "5G ⇄ 4G", icon: "antenna.radiowaves.left.and.right")
                        ForEach(NetworkMode.allCases) { mode in
                            Button {
                                Task {
                                    await vm.run("جارٍ تغيير وضع الشبكة…") {
                                        try await vm.client.setNetworkMode(mode)
                                        return "وضع الشبكة: \(mode.title)"
                                    }
                                    current = mode.rawValue
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: current == mode.rawValue ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 15))
                                        .foregroundStyle(current == mode.rawValue ? Theme.green : .gray)
                                    Text(mode.title).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                    Spacer()
                                    Text(mode == .only5G || mode == .prefer5G ? "5G" : mode == .only4G ? "4G" : "5G ⇄ 4G")
                                        .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.cyan)
                                }.padding(.horizontal, 12).frame(height: 48)
                                    .background(current == mode.rawValue ? Theme.green.opacity(0.10) : Theme.card2)
                                    .clipShape(RoundedRectangle(cornerRadius: 13))
                                    .overlay(RoundedRectangle(cornerRadius: 13)
                                        .stroke(current == mode.rawValue ? Theme.green.opacity(0.7) : Color.white.opacity(0.09)))
                            }.buttonStyle(.plain).disabled(!vm.connected || vm.busy)
                        }
                        if !vm.statusMessage.isEmpty {
                            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }.padding(.horizontal, 8).padding(.vertical, 6)
        }.background(Theme.bg).navigationTitle("وضع الشبكة")
        .task {
            if vm.connected, let bands = try? await vm.client.currentBands() { current = bands.mode }
        }
    }
}

struct HostsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var tab = "الكل"
    @State private var renaming: ConnectedHost?
    @State private var newName = ""
    private var filtered: [ConnectedHost] {
        switch tab {
        case "محظور": return vm.hosts.filter { vm.blockedMACs.contains($0.mac) }
        case "لاسلكي": return vm.hosts.filter { !$0.isWired }
        case "سلكي": return vm.hosts.filter { $0.isWired }
        default: return vm.hosts
        }
    }
    var body: some View {
        VStack {
            Picker("التبويب", selection: $tab) {
                ForEach(["الكل", "لاسلكي", "سلكي", "محظور"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented).padding(.horizontal)
            List {
                ForEach(filtered) { host in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(host.name).bold()
                            Text("\(host.ip) — \(host.mac)").font(.caption).foregroundStyle(.gray)
                        }
                        Spacer()
                        let blocked = vm.blockedMACs.contains(host.mac)
                        Button(blocked ? "إلغاء الحظر" : "حظر") {
                            Task {
                                if blocked { vm.blockedMACs.removeAll { $0 == host.mac } }
                                else { vm.blockedMACs.append(host.mac) }
                                vm.persist()
                                let previous = vm.blockedMACs
                                await vm.run("جارٍ تطبيق حظر الجهاز…") {
                                    do {
                                        try await vm.client.setBlockedMACs(vm.blockedMACs)
                                    } catch {
                                        vm.blockedMACs = previous; vm.persist(); throw error
                                    }
                                    return blocked ? "أُلغي حظر \(host.name)" : "حُظر \(host.name) من المودم"
                                }
                            }
                        }.buttonStyle(.bordered).tint(blocked ? Theme.green : Theme.red)
                        Button { renaming = host; newName = host.name } label: {
                            Image(systemName: "pencil")
                        }.disabled(!vm.connected)
                    }
                }
                if filtered.isEmpty { Text("لا أجهزة ظاهرة. اتصل بالمودم أولاً.").foregroundStyle(.gray) }
                Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
            }
        }.navigationTitle("الأجهزة المرتبطة")
        .task { if vm.connected { await vm.refreshHosts() } }
        .alert("تغيير اسم الجهاز", isPresented: Binding(
            get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("الاسم الجديد", text: $newName)
            Button("إلغاء", role: .cancel) { renaming = nil }
            Button("حفظ على المودم") {
                if let host = renaming {
                    Task {
                        await vm.run("جارٍ تغيير اسم الجهاز…") {
                            try await vm.client.renameHost(mac: host.mac, name: newName)
                            return "تغيّر اسم الجهاز إلى \(newName)"
                        }
                        await vm.refreshHosts()
                    }
                }
                renaming = nil
            }
        }
    }
}

struct SMSView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var phone = ""; @State private var text = ""
    @State private var tab = "الكل"
    private var filtered: [SMSMessage] {
        tab == "غير المقروءة" ? vm.messages.filter { !$0.isRead } : vm.messages
    }
    var body: some View {
        VStack {
            Picker("التبويب", selection: $tab) {
                ForEach(["الكل", "غير المقروءة"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented).padding(.horizontal)
            List {
                Section("إرسال") {
                    TextField("الرقم", text: $phone).keyboardType(.phonePad)
                    TextField("النص", text: $text)
                    Button("إرسال SMS من الشريحة") {
                        Task {
                            await vm.run("جارٍ الإرسال…") {
                                try await vm.client.sendSMS(phone: phone, text: text)
                                return "أُرسلت الرسالة من الشريحة"
                            }
                            text = ""; await vm.refreshMessages()
                        }
                    }.disabled(!vm.connected || vm.busy || phone.isEmpty || text.isEmpty)
                }
                Section("الوارد (غير المقروءة: \(vm.smsUnread))") {
                    ForEach(filtered) { msg in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(msg.phone).bold()
                            Text(msg.content).font(.subheadline)
                            Text(msg.date).font(.caption).foregroundStyle(.gray)
                        }.swipeActions {
                            if !msg.isRead {
                                Button {
                                    Task {
                                        await vm.run("جارٍ التعليم كمقروءة…") {
                                            try await vm.client.markSMSRead(index: msg.id)
                                            return "عُلّمت كمقروءة"
                                        }
                                        await vm.refreshMessages()
                                    }
                                } label: { Label("مقروءة", systemImage: "envelope.open") }
                            }
                            Button(role: .destructive) {
                                Task {
                                    await vm.run("جارٍ الحذف…") {
                                        try await vm.client.deleteSMS(index: msg.id); return "حُذفت الرسالة"
                                    }
                                    await vm.refreshMessages()
                                }
                            } label: { Label("حذف", systemImage: "trash") }
                        }
                    }
                    if filtered.isEmpty { Text("لا رسائل ظاهرة.").foregroundStyle(.gray) }
                }
            }
        }.navigationTitle("إدارة رسائل SMS")
        .task { if vm.connected { await vm.refreshMessages() } }
    }
}

struct BlockedSitesView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var domain = ""
    var body: some View {
        List {
            Section("إضافة موقع للحظر") {
                TextField("example.com", text: $domain).autocapitalization(.none)
                Button("حظر على المودم") {
                    vm.blockedSites.append(BlockedSite(domain: domain.lowercased()))
                    domain = ""; vm.persist(); apply()
                }.disabled(domain.isEmpty || !vm.connected)
            }
            Section("المواقع المحظورة") {
                ForEach(vm.blockedSites) { site in
                    HStack {
                        Text(site.domain)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { site.enabled },
                            set: { on in
                                if let i = vm.blockedSites.firstIndex(where: { $0.id == site.id }) {
                                    vm.blockedSites[i].enabled = on; vm.persist(); apply()
                                }
                            })).labelsHidden()
                    }
                }.onDelete { offsets in
                    vm.blockedSites.remove(atOffsets: offsets); vm.persist(); apply()
                }
                if vm.blockedSites.isEmpty { Text("لا مواقع محظورة.").foregroundStyle(.gray) }
            }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("حظر المواقع")
        .task {
            if vm.connected, let sites = try? await vm.client.blockedSites(), !sites.isEmpty {
                vm.blockedSites = sites; vm.persist()
            }
        }
    }
    private func apply() {
        Task { await vm.run("جارٍ تطبيق حظر المواقع…") {
            try await vm.client.setBlockedSites(vm.blockedSites)
            return "طُبّق حظر المواقع على المودم"
        } }
    }
}

struct ParentalView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var mac = ""; @State private var name = ""
    @State private var start = "22:00"; @State private var end = "07:00"
    var body: some View {
        List {
            Section("قاعدة جديدة") {
                TextField("اسم الجهاز", text: $name)
                TextField("MAC الجهاز", text: $mac).autocapitalization(.none)
                TextField("من (HH:mm)", text: $start)
                TextField("إلى (HH:mm)", text: $end)
                Button("حفظ وتطبيق على المودم") {
                    vm.parentalRules.append(ParentalRule(mac: mac, name: name, start: start, end: end))
                    vm.persist(); apply()
                }.disabled(mac.isEmpty || !vm.connected)
            }
            Section("الأجهزة المرتبطة (اضغط لاختيار MAC)") {
                ForEach(vm.hosts) { host in
                    Button("\(host.name) — \(host.mac)") { mac = host.mac; name = host.name }
                }
            }
            Section("القواعد") {
                ForEach(vm.parentalRules) { rule in
                    VStack(alignment: .leading) {
                        Text(rule.name.isEmpty ? rule.mac : rule.name).bold()
                        Text("\(rule.mac) • \(rule.start) ← \(rule.end)")
                            .font(.caption).foregroundStyle(.gray)
                    }
                }.onDelete { offsets in
                    vm.parentalRules.remove(atOffsets: offsets); vm.persist(); apply()
                }
                if vm.parentalRules.isEmpty { Text("لا قواعد بعد.").foregroundStyle(.gray) }
            }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("التحكم الأسري")
    }
    private func apply() {
        Task { await vm.run("جارٍ تطبيق التحكم الأسري…") {
            try await vm.client.setParentalRules(vm.parentalRules)
            return "طُبّق التحكم الأسري على المودم"
        } }
    }
}

struct GameTurboView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var on = false
    var body: some View {
        Form {
            Toggle("وضع تسريع الألعاب GameTurbo", isOn: $on)
            Button("تطبيق على المودم") {
                Task { await vm.run("جارٍ تطبيق GameTurbo…") {
                    try await vm.client.setGameTurbo(on)
                    return on ? "فُعّل GameTurbo" : "أُوقف GameTurbo"
                } }
            }.disabled(!vm.connected || vm.busy)
            Text("إن لم يدعم إصدار جهازك HiGame سيرجع المودم خطأً واضحاً هنا.")
                .font(.caption).foregroundStyle(.gray)
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("GameTurbo")
        .task { if vm.connected, let v = await vm.client.gameTurboStatus() { on = v } }
    }
}

struct UPnPView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var upnp = false
    @State private var dmz = false
    @State private var dmzIP = ""
    var body: some View {
        Form {
            Section("UPnP") {
                Toggle("UPnP", isOn: $upnp)
                Button("تطبيق UPnP") {
                    Task { await vm.run("جارٍ تطبيق UPnP…") {
                        try await vm.client.setUPnP(upnp)
                        return upnp ? "فُعّل UPnP" : "أُوقف UPnP"
                    } }
                }.disabled(!vm.connected || vm.busy)
            }
            Section("DMZ") {
                Toggle("DMZ", isOn: $dmz)
                TextField("IP الجهاز", text: $dmzIP).keyboardType(.decimalPad)
                Button("تطبيق DMZ") {
                    Task { await vm.run("جارٍ تطبيق DMZ…") {
                        try await vm.client.setDMZ(enabled: dmz, ip: dmzIP)
                        return dmz ? "فُعّل DMZ على \(dmzIP)" : "أُوقف DMZ"
                    } }
                }.disabled(!vm.connected || vm.busy || (dmz && dmzIP.isEmpty))
                Text("DMZ يفتح كل المنافذ لجهاز واحد؛ استخدمه بحذر.")
                    .font(.caption).foregroundStyle(.orange)
            }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("UPnP / DMZ")
        .task {
            if let v = try? await vm.client.upnpStatus() { upnp = v }
            if let d = await vm.client.dmzStatus() { dmz = d.enabled; dmzIP = d.ip }
        }
    }
}

struct PortsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var name = ""; @State private var wan = ""; @State private var lan = ""
    @State private var ip = ""; @State private var proto = "TCP/UDP"
    var body: some View {
        List {
            Section("قاعدة جديدة") {
                TextField("الاسم (مثال: لعبة)", text: $name)
                TextField("منفذ خارجي WAN", text: $wan).keyboardType(.numberPad)
                TextField("منفذ داخلي LAN (اختياري)", text: $lan).keyboardType(.numberPad)
                TextField("IP الجهاز الداخلي", text: $ip).keyboardType(.decimalPad)
                Picker("البروتوكول", selection: $proto) {
                    ForEach(["TCP/UDP", "TCP", "UDP"], id: \.self) { Text($0).tag($0) }
                }
                Button("إضافة وتطبيق على المودم") {
                    vm.portRules.append(PortRule(name: name, wanPort: wan, lanPort: lan, ip: ip, proto: proto))
                    vm.persist(); apply()
                }.disabled(wan.isEmpty || ip.isEmpty || !vm.connected)
            }
            Section("القوالب") {
                ForEach([("PlayStation", "3074"), ("Xbox", "3074"), ("Minecraft", "25565")], id: \.0) { t in
                    Button("\(t.0) — \(t.1)") { name = t.0; wan = t.1; lan = t.1 }
                }
            }
            Section("القواعد") {
                ForEach(vm.portRules) { rule in
                    VStack(alignment: .leading) {
                        Text(rule.name.isEmpty ? "منفذ \(rule.wanPort)" : rule.name).bold()
                        Text("\(rule.wanPort) ← \(rule.ip):\(rule.lanPort.isEmpty ? rule.wanPort : rule.lanPort) • \(rule.proto)")
                            .font(.caption).foregroundStyle(.gray)
                    }
                }.onDelete { offsets in
                    vm.portRules.remove(atOffsets: offsets); vm.persist(); apply()
                }
                if vm.portRules.isEmpty { Text("لا قواعد بعد.").foregroundStyle(.gray) }
            }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("تحويل المنافذ")
        .task {
            if vm.connected, let rules = try? await vm.client.portRules(), !rules.isEmpty {
                vm.portRules = rules; vm.persist()
            }
        }
    }
    private func apply() {
        Task { await vm.run("جارٍ تطبيق المنافذ…") {
            try await vm.client.setPortRules(vm.portRules)
            return "طُبّقت قواعد المنافذ على المودم"
        } }
    }
}

struct QRView: View {
    @EnvironmentObject var vm: RouterViewModel
    var body: some View {
        VStack(spacing: 16) {
            Text("QR ID للجهاز").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
            if let image = qrImage("http://\(vm.selected?.host ?? "192.168.8.1")") {
                Image(uiImage: image).interpolation(.none).resizable()
                    .frame(width: 180, height: 180).background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            Text(vm.selected?.host ?? "192.168.8.1").foregroundStyle(.gray)
            Text("امسحه لفتح صفحة المودم. لا يحتوي كلمة المرور.")
                .font(.caption).foregroundStyle(.gray)
        }.padding().frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.bg).navigationTitle("إنشاء QR ID")
    }
    private func qrImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let context = CIContext()
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct ApplySettingsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var backupText = ""
    @State private var importText = ""
    var body: some View {
        Form {
            Section("تطبيق دفعة واحدة على المودم") {
                Button("تطبيق النطاقات الحالية") {
                    Task { await vm.run("جارٍ التطبيق…") {
                        try await vm.client.setBands(lte: vm.selectedLTE, nr: vm.selectedNR, mode: .auto)
                        return "طُبّقت النطاقات"
                    } }
                }.disabled(!vm.connected || vm.busy)
                Button("تطبيق حظر المواقع والمنافذ والتحكم الأسري") {
                    Task { await vm.run("جارٍ التطبيق…") {
                        try await vm.client.setBlockedSites(vm.blockedSites)
                        try await vm.client.setPortRules(vm.portRules)
                        try await vm.client.setParentalRules(vm.parentalRules)
                        return "طُبّقت كل الإعدادات على المودم"
                    } }
                }.disabled(!vm.connected || vm.busy)
            }
            Section("نسخة احتياطية لإعدادات التطبيق") {
                Button("إنشاء نسخة (بدون كلمات مرور)") { backupText = vm.exportBackup() }
                if !backupText.isEmpty {
                    ShareLink(item: backupText) { Text("مشاركة النسخة") }
                    Text(backupText).font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled).lineLimit(6)
                }
                TextField("الصق نسخة للاستيراد", text: $importText, axis: .vertical)
                Button("استيراد النسخة") {
                    vm.statusMessage = vm.importBackup(importText)
                        ? "استُوردت الإعدادات" : "النسخة غير صالحة"
                }.disabled(importText.isEmpty)
            }
            Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
        }.navigationTitle("تطبيق الإعدادات")
    }
}

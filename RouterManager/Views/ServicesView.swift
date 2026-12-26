import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit

struct ServicesView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var confirmIP = false
    @State private var showIMEI = false
    @State private var processing = false
    @State private var gameTurboOn = false
    @State private var upnpOn = false
    @State private var portsOn = false
    @State private var togglesLoaded = false
    @State private var showDNS = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Color.clear.frame(height: 0)
                        .task {
                            if vm.connected {
                                await vm.refreshInfo()
                                if !togglesLoaded {
                                    togglesLoaded = true
                                    if let v = await vm.client.gameTurboStatus() { gameTurboOn = v }
                                    if let v = try? await vm.client.upnpStatus() { upnpOn = v }
                                    portsOn = vm.portRules.contains { $0.enabled }
                                }
                            }
                        }
                    if !vm.statusMessage.isEmpty {
                        Text(vm.statusMessage).font(.caption).foregroundStyle(.gray)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    section("الشبكة والاتصال", "NETWORK & CONNECTION", icon: "globe") {
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                tileButton("location.fill", "تغيير IP",
                                           vm.info.wanIP.isEmpty ? "" : "IP : \(vm.info.wanIP)", Theme.accent) { confirmIP = true }
                                tileButton("square.grid.2x2.fill", "تغيير DNS",
                                           vm.dnsPrimary.isEmpty ? "" : "DNS : \(vm.dnsPrimary) || \(vm.dnsSecondary)",
                                           Theme.purple) { showDNS = true }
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
                                    }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 112)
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
                    section("التحكم المتقدم", "advance", icon: "globe") { grid(columns: 2) {
                        navTile("message.fill", "إدارة رسائل SMS", "قراءة الرسائل النصية أو حذفها أو إرسال رسائل نصية بسهولة تامة", Theme.green, height: 108) { SMSView() }
                        navTile("person.2.fill", "إدارة الأجهزة المرتبطة", "إدارة الأجهزة المرتبطة مع تمكينها من الوصول للإنترنت أو إلغاء الوصول لجهاز أو عدة أجهزة", Theme.purple, height: 108) { HostsView() }
                        navTile("shield.fill", "حظر المواقع", "يمكنك حظر موقع أو عدة مواقع لجهاز أو عدة أجهزة", Theme.red, height: 108) { BlockedSitesView() }
                        navTile("person.badge.shield.checkmark.fill", "التحكم الأسري", "إدارة الأجهزة المتصلة بالجهاز وحظرها من الاستخدام", Theme.purple, height: 108) { ParentalView() }
                        } }
                    section("تحسين الألعاب", "GAMETURBO", icon: "gamecontroller.fill") { grid {
                        // مباشرة سريع بدون صفحة مثل الأصلي: لمسة تشغّل/توقف وإشعار 5 ثواني
                        tileButton("gamecontroller.fill", "وضع تسريع الألعاب",
                                   gameTurboOn ? "تفعيل وضع تسريع الألعاب للحصول على استجابة وتجربة لعب أكثر استجابة بإعطاء أولوية للألعاب" : "تفعيل وضع تسريع الألعاب للحصول على استجابة وتجربة لعب أكثر استجابة بإعطاء أولوية للألعاب", Theme.cyan, height: 140) { toggleGameTurbo() }
                        tileButton("arrow.left.arrow.right", "UPnP",
                                   upnpOn ? "تسمح خدمة التوصيل والتشغيل العامة لأجهزة (UPnP) بإنشاء اتصال تلقائي من خلال إعادة توجيه المنافذ" : "تسمح خدمة التوصيل والتشغيل العامة لأجهزة (UPnP) بإنشاء اتصال تلقائي من خلال إعادة توجيه المنافذ", Theme.purple, height: 140) { toggleUPnP() }
                        tileButton("arrow.triangle.branch", "تفعيل منافذ مخصصة",
                                   portsOn ? "تفعيل المنافذ (Port Forwarding) يفتح مساراً مباشراً في الراوتر لوصول بيانات اللعبة إلى جهازك دون أن يحظرها جدار الحماية" : "تفعيل المنافذ (Port Forwarding) يفتح مساراً مباشراً في الراوتر لوصول بيانات اللعبة إلى جهازك دون أن يحظرها جدار الحماية", Theme.red, height: 140) { togglePorts() }
                        } }
                    section("إجراءات الجهاز", "DEVICE ACTIONS", icon: "power") { grid {
                        tileButton("arrow.clockwise", "إعادة التشغيل", "", Theme.red, height: 102) {
                            processing = true
                            Task {
                                await vm.run("جارٍ إعادة التشغيل…") {
                                    try await vm.client.reboot(); vm.connected = false
                                    return "أُرسل أمر إعادة التشغيل، انتظر دقيقة ثم اتصل"
                                }
                                processing = false
                            }
                        }
                        tileButton("arrow.counterclockwise", "اعادة تعيين الإعدادات", "", Theme.accent, height: 102) {
                            Task { await vm.run("جارٍ إعادة تعيين الإعدادات…") {
                                try await vm.client.resetSettings()
                                return "أُرسل أمر إعادة تعيين الإعدادات"
                            } }
                        }
                        tileButton("power", "إيقاف التشغيل", "", Theme.orange, height: 102) {
                            vm.statusMessage = "هذا المودم لا يدعم الإيقاف عن بعد من واجهته؛ أوقفه من زر الجهاز."
                        }
                        } }
                    section("إدارة الجهاز المتقدمة", "ADVANCED DEVICE", icon: "gearshape.fill") { grid {
                        navTile("qrcode", "إنشاء QR ID", "", Theme.accent) { QRView() }
                        navTile("checkmark.seal.fill", "تطبيق الإعدادات", "", Theme.green) { ApplySettingsView() }
                        navTile("book.fill", "الشروحات", "", Theme.purple) { GuidesView() }
                        } }
                }.padding(.horizontal, 5).padding(.vertical, 6)
            }.scrollIndicators(.hidden)
            .background(Theme.bg)
            .navigationBarHidden(true)
            .overlay { if processing || vm.busy { ProcessingOverlay() } }
            .overlay { if showDNS { DNSView { showDNS = false } } }
            .overlay {
                if confirmIP {
                    AppDialog(title: "هل تريد بالتأكيد اعادة تعيين IP",
                              message: "سيتغير IP المودم الخارجي فعلياً وقد ينقطع الاتصال لحظات.",
                              icon: "location.fill", color: Theme.accent,
                              confirmTitle: "نعم", cancelTitle: "لا",
                              confirmColor: Theme.red,
                              onConfirm: {
                                  confirmIP = false
                                  processing = true
                                  Task {
                                      await vm.run("جارٍ تغيير IP المودم…") {
                                          let r = try await vm.client.changeIP { phase in
                                              Task { @MainActor in vm.statusMessage = phase }
                                          }
                                          vm.info.wanIP = r.new
                                          let pub = r.publicNew.isEmpty ? "" :
                                              "\nIP العام الحقيقي: \(r.publicOld.isEmpty ? "—" : r.publicOld) ← \(r.publicNew)"
                                          let text = r.changed
                                              ? "تغيّر IP المودم: \(r.old.isEmpty ? "—" : r.old) ← \(r.new) (\(r.method))\(pub)"
                                              : "أُعيد الاتصال \(r.attempts) مرة لكن المشغّل أعطى نفس IP: \(r.new)\(pub)"
                                          return text
                                      }
                                      processing = false
                                  }
                              },
                              onCancel: { confirmIP = false })
                }
            }
            .overlay {
                if showIMEI {
                    AppDialog(title: "إصلاح IMEI غير مفعّل",
                              message: "تغيير أو إصلاح IMEI ممنوع، لذلك البلاطة موجودة بالشكل فقط وبدون أي كتابة.",
                              icon: "iphone.gen3", color: Theme.red,
                              confirmTitle: "حسناً", confirmColor: Theme.cyan,
                              onConfirm: { showIMEI = false },
                              onCancel: { showIMEI = false })
                }
            }
        }
    }

    private func toggleGameTurbo() {
        let target = !gameTurboOn
        Task {
            await vm.run(target ? "جارٍ تشغيل HiGame…" : "جارٍ إيقاف HiGame…") {
                try await vm.client.setGameTurbo(target)
                gameTurboOn = target
                return target ? "تم تفعيل HiGame بنجاح." : "تم إيقاف HiGame بنجاح."
            }
        }
    }
    private func toggleUPnP() {
        let target = !upnpOn
        Task {
            await vm.run(target ? "جارٍ تشغيل UPnP…" : "جارٍ إيقاف UPnP…") {
                try await vm.client.setUPnP(target)
                upnpOn = target
                return target ? "تم التشغيل بنجاح." : "تم الإيقاف بنجاح."
            }
        }
    }
    private func togglePorts() {
        guard !vm.portRules.isEmpty else {
            vm.showToast("لا قواعد منافذ محفوظة بعد.")
            return
        }
        let target = !portsOn
        Task {
            await vm.run(target ? "جارٍ تفعيل المنافذ…" : "جارٍ إيقاف المنافذ…") {
                var rules = vm.portRules
                for i in rules.indices { rules[i].enabled = target }
                try await vm.client.setPortRules(rules)
                vm.portRules = rules; vm.persist(); portsOn = target
                return target ? "تم التشغيل بنجاح." : "تم الإيقاف بنجاح."
            }
        }
    }
    private func section<Content: View>(_ ar: String, _ en: String, icon: String = "globe",
                                        @ViewBuilder content: () -> Content) -> some View {
        Card {
            VStack(spacing: 10) {
                SectionTitle(ar: ar, en: en, icon: icon)
                content()
            }
        }
    }
    private func grid<Content: View>(columns: Int = 3,
                                     @ViewBuilder content: () -> Content) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns),
                  spacing: 8) { content() }
    }
    private func navTile<Dest: View>(_ icon: String, _ title: String, _ sub: String,
                                     _ color: Color, height: CGFloat = 112,
                                     @ViewBuilder dest: () -> Dest) -> some View {
        NavigationLink { dest() } label: {
            ServiceTile(icon: icon, title: title, subtitle: sub, color: color, height: height)
        }.buttonStyle(.plain)
    }
    private func tileButton(_ icon: String, _ title: String, _ sub: String,
                            _ color: Color, height: CGFloat = 112,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ServiceTile(icon: icon, title: title, subtitle: sub, color: color, height: height)
        }.buttonStyle(.plain)
    }
}

struct DNSView: View {
    var onClose: (() -> Void)? = nil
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
        Group {
            if let onClose {
                ZStack {
                    Color.black.opacity(0.72).ignoresSafeArea().onTapGesture { onClose() }
                    ScrollView { content.padding(16) }
                        .frame(maxWidth: 370, maxHeight: 760)
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.14)))
                        .padding(.horizontal, 14)
                }
            } else {
                AppScreen(title: "تغيير DNS", subtitle: "DNS SETTINGS") { Card { content } }
            }
        }
        .task {
            if vm.connected, let d = try? await vm.client.dnsMode() {
                manual = d.manual; loadedManual = d.manual
                primary = d.primary; secondary = d.secondary
                loadedPrimary = d.primary; loadedSecondary = d.secondary
            }
            await testAll()
        }
    }

    private var content: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "list.bullet").font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white).frame(width: 44, height: 44)
                    .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("إعدادات DNS").font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    HStack(spacing: 5) {
                        Circle().fill(Theme.accent).frame(width: 6, height: 6)
                        Text("DNS MANAGEMENT").font(.system(size: 10)).foregroundStyle(.gray)
                    }
                }
                Spacer()
                Text("DNS").font(.system(size: 11, weight: .bold)).foregroundStyle(.gray)
                    .padding(.horizontal, 10).frame(height: 28)
                    .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 9))
            }
            HStack(spacing: 10) {
                modeCard("تلقائي", "ISP DNS", "square.grid.2x2.fill", !manual) { manual = false }
                modeCard("يدوي", "DNS مخصص", "gearshape.fill", manual) { manual = true }
            }
            if manual {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("مزودو DNS").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                        Text("PING • ms").font(.system(size: 10)).foregroundStyle(.gray)
                    }
                    Spacer()
                    Button { Task { await testAll() } } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .bold))
                            Text(testingAll ? "جارٍ الاختبار…" : "إعادة الاختبار")
                                .font(.system(size: 11, weight: .bold))
                        }.foregroundStyle(.gray).padding(.horizontal, 10).frame(height: 30)
                            .background(Theme.card2).clipShape(Capsule())
                    }.buttonStyle(.plain).disabled(testingAll)
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(NetTools.dnsPresets, id: \.name) { preset in providerCard(preset) }
                    }
                }.scrollIndicators(.hidden)
                VStack(alignment: .leading, spacing: 8) {
                    Text("DNS مخصص").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    customField("Primary DNS", $primary)
                    customField("Secondary DNS", $secondary)
                }
            }
            Divider().overlay(Color.white.opacity(0.18))
            HStack(spacing: 10) {
                Button("إلغاء") {
                    manual = loadedManual; primary = loadedPrimary; secondary = loadedSecondary
                    onClose?()
                }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 48)
                Button("تطبيق DNS") {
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
                        onClose?()
                    }
                }.font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.green)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(Theme.green.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Theme.green.opacity(0.65)))
                    .disabled(!canApply).opacity(canApply ? 1 : 0.45)
            }.buttonStyle(.plain)
            if !vm.statusMessage.isEmpty {
                Text(vm.statusMessage).font(.system(size: 10)).foregroundStyle(.gray)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func modeCard(_ title: String, _ sub: String, _ icon: String,
                          _ selected: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: icon).font(.system(size: 22)).foregroundStyle(.gray)
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer(minLength: 0)
                    Text(title).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    Text(sub).font(.system(size: 11)).foregroundStyle(.gray)
                }
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24)).foregroundStyle(Theme.accent)
                }
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .background(selected ? Theme.accent.opacity(0.08) : Theme.card2.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(selected ? Theme.accent : Color.white.opacity(0.10), lineWidth: selected ? 1.5 : 1))
        }.buttonStyle(.plain)
    }

    private func providerCard(_ preset: (name: String, primary: String, secondary: String)) -> some View {
        let selected = primary == preset.primary && secondary == preset.secondary
        return Button {
            manual = true; primary = preset.primary; secondary = preset.secondary
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(preset.name).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                    } else if fastestName == preset.name {
                        Text("الأسرع").font(.system(size: 9, weight: .bold)).foregroundStyle(.black)
                            .padding(.horizontal, 5).frame(height: 16)
                            .background(Theme.green).clipShape(Capsule())
                    }
                }
                Text(preset.primary).font(.system(size: 11)).foregroundStyle(.gray)
                Text(preset.secondary).font(.system(size: 11)).foregroundStyle(.gray)
                Spacer(minLength: 0)
                if testing.contains(preset.name) {
                    AppSpinner(size: 18, color: Theme.cyan)
                } else {
                    Text(pings[preset.name].map { String(format: "%.0f ms", $0) } ?? "لا رد")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(pings[preset.name] == nil ? Theme.red : Theme.green)
                }
            }
            .padding(11).frame(width: 122, height: 112, alignment: .leading)
            .background(selected ? Theme.accent.opacity(0.08) : Theme.card2.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(selected ? Theme.accent : Color.white.opacity(0.10), lineWidth: selected ? 1.5 : 1))
        }.buttonStyle(.plain)
    }

    private func customField(_ label: String, _ text: Binding<String>) -> some View {
        HStack(spacing: 10) {
            Text(label).font(.system(size: 12)).foregroundStyle(.gray)
                .frame(width: 92, alignment: .leading)
            TextField("", text: text)
                .font(.system(size: 13)).foregroundStyle(.white)
                .keyboardType(.decimalPad).autocorrectionDisabled()
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 12).frame(height: 48)
                .background(Theme.card2.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11)
                    .stroke(isValidIP(text.wrappedValue) || text.wrappedValue.isEmpty
                            ? Color.white.opacity(0.12) : Theme.red.opacity(0.7)))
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
                        AppSpinner(size: 16, color: Theme.cyan)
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
        AppScreen(title: "تغيير APN", subtitle: "APN PROFILES") {
            AppSection(title: "ملفات APN على المودم", icon: "doc.fill", color: Theme.green) {
                if vm.profiles.isEmpty {
                    EmptyLine(text: "اتصل بالمودم لعرض ملفات APN.")
                }
                ForEach(vm.profiles) { profile in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name).font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white).lineLimit(1)
                            Text(profile.apn).font(.system(size: 11)).foregroundStyle(.gray)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if profile.isDefault {
                            Text("افتراضي").font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 9).frame(height: 28)
                                .background(Theme.green).clipShape(Capsule())
                        } else {
                            Button("تعيين افتراضي") {
                                Task { await vm.run("جارٍ تبديل APN…") {
                                    try await vm.client.setDefaultAPN(index: profile.id)
                                    return "صار \(profile.name) هو الافتراضي"
                                } }
                            }
                            .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.green)
                            .padding(.horizontal, 9).frame(height: 32)
                            .background(Theme.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(Theme.green.opacity(0.50)))
                            .buttonStyle(.plain)
                        }
                        AppIconButton(icon: "pencil", color: Theme.accent) { editing = profile }
                        if !profile.isDefault {
                            AppIconButton(icon: "trash", color: Theme.red) {
                                Task {
                                    await vm.run("جارٍ حذف APN…") {
                                        try await vm.client.deleteAPN(id: profile.id)
                                        return "حُذف \(profile.name)"
                                    }
                                    await vm.refreshProfiles()
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10).frame(minHeight: 52)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(profile.isDefault ? Theme.green.opacity(0.55)
                                                   : Color.white.opacity(0.08)))
                }
                AppButton(title: "إضافة ملف APN جديد", icon: "plus",
                          color: Theme.green, enabled: vm.connected) { creating = true }
                StatusLine(text: vm.statusMessage)
            }
        }
        .task { if vm.connected { await vm.refreshProfiles() } }
        .overlay {
            if let profile = editing {
                APNEditView(profile: profile) { editing = nil }
            }
        }
        .overlay {
            if creating {
                APNEditView(profile: APNProfile(id: "", name: "", apn: ""), creating: true) {
                    creating = false
                }
            }
        }
    }
}

/// تحرير APN في لوحة داخل التطبيق
struct APNEditView: View {
    @EnvironmentObject var vm: RouterViewModel
    var profile: APNProfile
    var creating = false
    var onClose: () -> Void
    @State private var name = ""; @State private var apn = ""
    @State private var makeDefault = false
    var body: some View {
        AppPanel(title: creating ? "ملف APN جديد" : "تعديل APN",
                 color: Theme.green, onClose: onClose) {
            AppField(label: "الاسم", placeholder: "مثال: Zain", text: $name)
            AppField(label: "APN", placeholder: "internet", text: $apn, neverCapitalize: true)
            AppToggleRow(title: "تعيين افتراضي بعد الحفظ", isOn: $makeDefault)
            HStack(spacing: 8) {
                AppButton(title: "حفظ على المودم", icon: "checkmark",
                          color: Theme.green,
                          enabled: vm.connected && !apn.isEmpty) {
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
                        onClose()
                    }
                }
                AppButton(title: "إلغاء", color: .gray, filled: false) { onClose() }
            }
            StatusLine(text: vm.statusMessage)
        }
        .onAppear { name = profile.name; apn = profile.apn }
    }
}

struct ATView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var output = ""
    private let commands = ["AT+CESQ", "AT+COPS?", "AT+ECELL", "AT+QENG=\"neighbourcell\"", "AT+CFUN?", "AT+QTEMP"]
    var body: some View {
        AppScreen(title: "AT Commands", subtitle: "MODEM COMMANDS") {
            AppSection(title: "أوامر آمنة مضمّنة", icon: "terminal.fill", color: Theme.cyan) {
                Text("واجهة المودم لا تفتح طرفية AT حرة؛ الأوامر المضمّنة الآمنة فقط، وتُنفذ قراءتها من بيانات المودم الحية.")
                    .font(.system(size: 11)).foregroundStyle(.gray)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(commands, id: \.self) { cmd in
                        AppButton(title: cmd, color: Theme.cyan, filled: false,
                                  enabled: vm.connected) {
                            Task { await run(cmd) }
                        }
                    }
                }
                if !output.isEmpty {
                    Text(output).font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.green)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.green.opacity(0.40)))
                }
                StatusLine(text: vm.statusMessage)
            }
        }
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
        AppScreen(title: "إدارة الترددات", subtitle: "BAND LOCK") {
            if let carrier = CarrierBands.carrier(operatorName: vm.info.operatorName,
                                                  plmn: vm.info.plmn, imsi: vm.info.imsi) {
                AppSection(title: "ترددات شريحتك — \(carrier.name)", icon: "simcard.fill",
                           color: Theme.green) {
                    Text("4G: " + carrier.lte.map { "\($0.1) (\($0.0))" }.joined(separator: "، "))
                        .font(.system(size: 12)).foregroundStyle(.white)
                    Text("5G: " + carrier.nr.map { "\($0.1) (\($0.0))" }.joined(separator: "، "))
                        .font(.system(size: 12)).foregroundStyle(.white)
                }
            }
            AppSection(title: "نطاقات 4G", icon: "antenna.radiowaves.left.and.right",
                       color: Theme.green) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(Bands.lte.filter { supportedLTE?.contains($0) ?? true }) { band in
                        bandToggle(band, in: $vm.selectedLTE, color: Theme.green)
                    }
                }
            }
            AppSection(title: "نطاقات 5G", icon: "antenna.radiowaves.left.and.right",
                       color: Theme.purple) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(Bands.nr.filter { supportedNR?.contains($0) ?? true }) { band in
                        bandToggle(band, in: $vm.selectedNR, color: Theme.purple)
                    }
                }
            }
            AppSection(title: "", color: Theme.cyan) {
                AppButton(title: "تطبيق قفل الترددات", icon: "lock.fill",
                          color: Theme.green, enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ تطبيق النطاقات…") {
                        try await vm.client.setBands(lte: vm.selectedLTE, nr: vm.selectedNR, mode: .auto)
                        return "طُبّقت النطاقات المختارة على المودم"
                    } }
                }
                AppButton(title: "إلغاء القفل (الكل)", icon: "lock.open.fill",
                          color: Theme.red, filled: false,
                          enabled: vm.connected && !vm.busy) {
                    vm.selectedLTE = []; vm.selectedNR = []
                    Task { await vm.run("جارٍ إلغاء القفل…") {
                        try await vm.client.setBands(lte: [], nr: [], mode: .auto)
                        return "أُلغي قفل الترددات"
                    } }
                }
                StatusLine(text: vm.statusMessage)
            }
        }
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
    private func bandToggle(_ band: BandOption, in set: Binding<Set<BandOption>>,
                            color: Color) -> some View {
        AppToggleRow(title: band.label, isOn: Binding(
            get: { set.wrappedValue.contains(band) },
            set: { on in
                if on { set.wrappedValue.insert(band) } else { set.wrappedValue.remove(band) }
                vm.persist()
            }), color: color)
    }
}

struct CellLockView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var freq = ""; @State private var band = ""; @State private var cellId = ""
    @State private var isNR = true
    var body: some View {
        AppScreen(title: "قفل الخلية", subtitle: "CELL LOCK") {
            AppSection(title: "بيانات الخلية", icon: "lock.fill", color: Theme.purple) {
                AppField(label: "التردد EARFCN/NR-ARFCN", placeholder: "647424",
                         text: $freq, keyboard: .numberPad)
                AppField(label: "النطاق (رقم)", placeholder: "78",
                         text: $band, keyboard: .numberPad)
                AppField(label: "Cell ID / PCI", placeholder: "93",
                         text: $cellId, keyboard: .numberPad)
                AppToggleRow(title: "خلية 5G", isOn: $isNR, color: Theme.purple)
                AppButton(title: "قفل على الخلية", icon: "lock.fill",
                          color: Theme.purple, filledText: .white,
                          enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ قفل الخلية…") {
                        try await vm.client.lockCell(freq: freq, band: band, cellId: cellId, isNR: isNR)
                        vm.saveCellLock(SavedCellLock(freq: freq, band: band, cellId: cellId, isNR: isNR))
                        return "قُفلت الخلية على المودم وحُفظت"
                    } }
                }
                AppButton(title: "إلغاء قفل الخلية", icon: "lock.open.fill",
                          color: Theme.red, filled: false,
                          enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ الإلغاء…") {
                        try await vm.client.unlockCell(); return "أُلغي قفل الخلية"
                    } }
                }
                StatusLine(text: vm.statusMessage)
            }
            AppSection(title: "قفلات محفوظة (المثبت مسبقاً)", icon: "bookmark.fill",
                       color: Theme.cyan) {
                if vm.savedCellLocks.isEmpty { EmptyLine(text: "لا قفلات محفوظة بعد.") }
                ForEach(vm.savedCellLocks) { lock in
                    HStack(spacing: 8) {
                        Button {
                            freq = lock.freq; band = lock.band; cellId = lock.cellId; isNR = lock.isNR
                        } label: {
                            Text(lock.title).font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.plain)
                        Button("قفل") {
                            Task { await vm.run("جارٍ قفل الخلية…") {
                                try await vm.client.lockCell(freq: lock.freq, band: lock.band,
                                                             cellId: lock.cellId, isNR: lock.isNR)
                                return "قُفلت \(lock.title)"
                            } }
                        }
                        .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.purple)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(Theme.purple.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke(Theme.purple.opacity(0.50)))
                        .buttonStyle(.plain)
                        .disabled(!vm.connected || vm.busy)
                        AppIconButton(icon: "trash", color: Theme.red) {
                            vm.savedCellLocks.removeAll { $0.id == lock.id }; vm.persist()
                        }
                    }
                    .padding(.horizontal, 10).frame(minHeight: 48)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
                }
                AppButton(title: "حفظ البيانات الحالية كقفل", icon: "bookmark.fill",
                          color: Theme.cyan, filled: false,
                          enabled: !freq.isEmpty && !cellId.isEmpty) {
                    vm.saveCellLock(SavedCellLock(freq: freq, band: band, cellId: cellId, isNR: isNR))
                }
            }
            AppSection(title: "من الخلايا الظاهرة", icon: "dot.radiowaves.left.and.right",
                       color: Theme.green) {
                if vm.cells.isEmpty { EmptyLine(text: "لا خلايا ظاهرة بعد.") }
                ForEach(vm.cells) { cell in
                    Button {
                        freq = cell.earfcn; cellId = cell.pci
                        band = cell.band.filter(\.isNumber)
                        isNR = cell.type == "5G" || cell.band.hasPrefix("N")
                    } label: {
                        HStack(spacing: 8) {
                            Text("PCI \(cell.pci) — \(cell.band) — \(cell.earfcn)")
                                .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .bold)).foregroundStyle(.gray)
                        }
                        .padding(.horizontal, 10).frame(minHeight: 42)
                        .background(Theme.card2.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11)
                            .stroke(Color.white.opacity(0.08)))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}


/// وضع الشبكة ينفتح داخل الرئيسية مثل الأصلي
struct NetworkPanelView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var selected: NetworkMode = .auto
    @State private var showPresets = false
    private let modes: [(NetworkMode, String)] = [
        (.auto, "5G (SA/NSA)"), (.only5G, "5G SA"), (.prefer5G, "5G NSA"), (.only4G, "4G only")
    ]
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(modes, id: \.0) { mode, label in
                    Button { selected = mode } label: {
                        Text(label).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .foregroundStyle(selected == mode ? Theme.accent : .gray)
                            .frame(maxWidth: .infinity).frame(height: 42)
                            .background(selected == mode ? Color.white.opacity(0.92) : Theme.card2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .stroke(selected == mode ? Theme.accent : Color.white.opacity(0.18)))
                    }.buttonStyle(.plain)
                }
            }
            if showPresets {
                HStack(spacing: 8) {
                    preset("5G (SA/NSA)", .auto)
                    preset("5G SA", .only5G)
                    preset("4G only", .only4G)
                }
            }
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showPresets.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "list.bullet").font(.system(size: 12, weight: .bold))
                        Text("عرض المثبت مسبقاً").font(.system(size: 12, weight: .bold))
                    }.foregroundStyle(Theme.cyan)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(Theme.cyan.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan.opacity(0.55)))
                }.buttonStyle(.plain)
                Button {
                    Task {
                        await vm.run("جارٍ تغيير وضع الشبكة…") {
                            try await vm.client.setNetworkMode(selected)
                            return "وضع الشبكة: \(selected.title)"
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 14, weight: .bold))
                        Text("تطبيق").font(.system(size: 12, weight: .bold))
                    }.foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .background(Theme.accent.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.accent.opacity(0.65)))
                }.buttonStyle(.plain).disabled(!vm.connected || vm.busy)
            }
        }
        .padding(10)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Theme.accent.opacity(0.55)))
        .task {
            if vm.connected, let bands = try? await vm.client.currentBands(),
               let mode = NetworkMode(rawValue: bands.mode) { selected = mode }
        }
    }
    private func preset(_ title: String, _ mode: NetworkMode) -> some View {
        Button(title) { selected = mode; showPresets = false }
            .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.cyan)
            .frame(maxWidth: .infinity).frame(height: 34)
            .background(Theme.cyan.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.cyan.opacity(0.5)))
            .buttonStyle(.plain)
    }
}

struct NetworkModeView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var current = ""
    var body: some View {
        AppScreen(title: "وضع الشبكة", subtitle: "5G ⇄ 4G") {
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
                    StatusLine(text: vm.statusMessage)
                }
            }
        }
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
        AppScreen(title: "الأجهزة المرتبطة", subtitle: "CONNECTED DEVICES") {
            AppSegmented(options: [("الكل", "الكل"), ("لاسلكي", "لاسلكي"),
                                   ("سلكي", "سلكي"), ("محظور", "محظور")],
                         selection: $tab, color: Theme.accent)
            AppSection(title: "الأجهزة (\(filtered.count))", icon: "person.2.fill",
                       color: Theme.accent) {
                if filtered.isEmpty { EmptyLine(text: "لا أجهزة ظاهرة. اتصل بالمودم أولاً.") }
                ForEach(filtered) { host in
                    let blocked = vm.blockedMACs.contains(host.mac)
                    HStack(spacing: 8) {
                        Image(systemName: host.isWired ? "cable.connector" : "wifi")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(blocked ? Theme.red : Theme.accent)
                            .frame(width: 38, height: 38)
                            .background((blocked ? Theme.red : Theme.accent).opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(host.name).font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white).lineLimit(1)
                            Text("\(host.ip) — \(host.mac)")
                                .font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        Spacer(minLength: 0)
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
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(blocked ? Theme.green : Theme.red)
                        .padding(.horizontal, 10).frame(height: 34)
                        .background((blocked ? Theme.green : Theme.red).opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke((blocked ? Theme.green : Theme.red).opacity(0.50)))
                        .buttonStyle(.plain)
                        AppIconButton(icon: "pencil", color: Theme.cyan,
                                      enabled: vm.connected) {
                            renaming = host; newName = host.name
                        }
                    }
                    .padding(.horizontal, 10).frame(minHeight: 56)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(blocked ? Theme.red.opacity(0.45) : Color.white.opacity(0.08)))
                }
                StatusLine(text: vm.statusMessage)
            }
        }
        .task { if vm.connected { await vm.refreshHosts() } }
        .overlay {
            if renaming != nil {
                AppPanel(title: "تغيير اسم الجهاز", color: Theme.cyan,
                         onClose: { renaming = nil }) {
                    AppField(label: "الاسم الجديد", placeholder: "اسم الجهاز", text: $newName)
                    HStack(spacing: 8) {
                        AppButton(title: "حفظ على المودم", icon: "checkmark",
                                  color: Theme.green, enabled: !newName.isEmpty) {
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
                        AppButton(title: "إلغاء", color: .gray, filled: false) {
                            renaming = nil
                        }
                    }
                }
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
        AppScreen(title: "إدارة رسائل SMS", subtitle: "SMS MESSAGES") {
            AppSegmented(options: [("الكل", "الكل"), ("غير المقروءة", "غير المقروءة")],
                         selection: $tab, color: Theme.green)
            AppSection(title: "إرسال", icon: "paperplane.fill", color: Theme.green) {
                AppField(label: "الرقم", placeholder: "05xxxxxxxx",
                         text: $phone, keyboard: .phonePad)
                AppField(label: "النص", placeholder: "اكتب الرسالة", text: $text)
                AppButton(title: "إرسال SMS من الشريحة", icon: "paperplane.fill",
                          color: Theme.green,
                          enabled: vm.connected && !vm.busy && !phone.isEmpty && !text.isEmpty) {
                    Task {
                        await vm.run("جارٍ الإرسال…") {
                            try await vm.client.sendSMS(phone: phone, text: text)
                            return "أُرسلت الرسالة من الشريحة"
                        }
                        text = ""; await vm.refreshMessages()
                    }
                }
            }
            AppSection(title: "الوارد (غير المقروءة: \(vm.smsUnread))",
                       icon: "envelope.fill", color: Theme.cyan) {
                if filtered.isEmpty { EmptyLine(text: "لا رسائل ظاهرة.") }
                ForEach(filtered) { msg in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            Circle().fill(msg.isRead ? Color.gray : Theme.green)
                                .frame(width: 8, height: 8)
                            Text(msg.phone).font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white).lineLimit(1)
                            Spacer(minLength: 0)
                            Text(msg.date).font(.system(size: 10)).foregroundStyle(.gray)
                                .lineLimit(1)
                        }
                        Text(msg.content).font(.system(size: 12)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 8) {
                            if !msg.isRead {
                                Button {
                                    Task {
                                        await vm.run("جارٍ التعليم كمقروءة…") {
                                            try await vm.client.markSMSRead(index: msg.id)
                                            return "عُلّمت كمقروءة"
                                        }
                                        await vm.refreshMessages()
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "envelope.open")
                                            .font(.system(size: 11, weight: .bold))
                                        Text("مقروءة").font(.system(size: 11, weight: .bold))
                                    }
                                    .foregroundStyle(Theme.cyan)
                                    .padding(.horizontal, 10).frame(height: 32)
                                    .background(Theme.cyan.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10)
                                        .stroke(Theme.cyan.opacity(0.50)))
                                }.buttonStyle(.plain)
                            }
                            Spacer(minLength: 0)
                            AppIconButton(icon: "trash", color: Theme.red) {
                                Task {
                                    await vm.run("جارٍ الحذف…") {
                                        try await vm.client.deleteSMS(index: msg.id)
                                        return "حُذفت الرسالة"
                                    }
                                    await vm.refreshMessages()
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(msg.isRead ? Color.white.opacity(0.08)
                                           : Theme.green.opacity(0.45)))
                }
                StatusLine(text: vm.statusMessage)
            }
        }
        .task { if vm.connected { await vm.refreshMessages() } }
    }
}

struct BlockedSitesView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var domain = ""
    var body: some View {
        AppScreen(title: "حظر المواقع", subtitle: "BLOCKED SITES") {
            AppSection(title: "إضافة موقع للحظر", icon: "shield.fill", color: Theme.red) {
                AppField(label: "الموقع", placeholder: "example.com", text: $domain, neverCapitalize: true)
                AppButton(title: "حظر على المودم", icon: "shield.fill",
                          color: Theme.red, filledText: .white,
                          enabled: !domain.isEmpty && vm.connected) {
                    vm.blockedSites.append(BlockedSite(domain: domain.lowercased()))
                    domain = ""; vm.persist(); apply()
                }
            }
            AppSection(title: "المواقع المحظورة", icon: "list.bullet", color: Theme.red) {
                if vm.blockedSites.isEmpty { EmptyLine(text: "لا مواقع محظورة.") }
                ForEach(vm.blockedSites) { site in
                    HStack(spacing: 8) {
                        Text(site.domain).font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white).lineLimit(1)
                        Spacer(minLength: 0)
                        AppToggle(isOn: Binding(
                            get: { site.enabled },
                            set: { on in
                                if let i = vm.blockedSites.firstIndex(where: { $0.id == site.id }) {
                                    vm.blockedSites[i].enabled = on; vm.persist(); apply()
                                }
                            }), color: Theme.red)
                        AppIconButton(icon: "trash", color: Theme.red) {
                            vm.blockedSites.removeAll { $0.id == site.id }
                            vm.persist(); apply()
                        }
                    }
                    .padding(.horizontal, 10).frame(minHeight: 50)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(site.enabled ? Theme.red.opacity(0.45)
                                             : Color.white.opacity(0.08)))
                }
                StatusLine(text: vm.statusMessage)
            }
        }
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
        AppScreen(title: "التحكم الأسري", subtitle: "PARENTAL CONTROL") {
            AppSection(title: "قاعدة جديدة", icon: "person.badge.shield.checkmark.fill",
                       color: Theme.orange) {
                AppField(label: "اسم الجهاز", placeholder: "مثال: جوال الولد", text: $name)
                AppField(label: "MAC الجهاز", placeholder: "AA:BB:CC:DD:EE:FF", text: $mac, neverCapitalize: true)
                HStack(spacing: 8) {
                    AppField(label: "من (HH:mm)", placeholder: "22:00", text: $start)
                    AppField(label: "إلى (HH:mm)", placeholder: "07:00", text: $end)
                }
                AppButton(title: "حفظ وتطبيق على المودم", icon: "checkmark",
                          color: Theme.orange,
                          enabled: !mac.isEmpty && vm.connected) {
                    vm.parentalRules.append(ParentalRule(mac: mac, name: name, start: start, end: end))
                    vm.persist(); apply()
                }
            }
            AppSection(title: "الأجهزة المرتبطة (اضغط لاختيار MAC)", icon: "person.2.fill",
                       color: Theme.accent) {
                if vm.hosts.isEmpty { EmptyLine(text: "لا أجهزة ظاهرة بعد.") }
                ForEach(vm.hosts) { host in
                    Button { mac = host.mac; name = host.name } label: {
                        HStack(spacing: 8) {
                            Text("\(host.name) — \(host.mac)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .bold)).foregroundStyle(.gray)
                        }
                        .padding(.horizontal, 10).frame(minHeight: 42)
                        .background(Theme.card2.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11)
                            .stroke(Color.white.opacity(0.08)))
                    }.buttonStyle(.plain)
                }
            }
            AppSection(title: "القواعد", icon: "list.bullet", color: Theme.orange) {
                if vm.parentalRules.isEmpty { EmptyLine(text: "لا قواعد بعد.") }
                ForEach(vm.parentalRules) { rule in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name.isEmpty ? rule.mac : rule.name)
                                .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(rule.mac) • \(rule.start) ← \(rule.end)")
                                .font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        AppIconButton(icon: "trash", color: Theme.red) {
                            vm.parentalRules.removeAll { $0.id == rule.id }
                            vm.persist(); apply()
                        }
                    }
                    .padding(.horizontal, 10).frame(minHeight: 52)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
                }
                StatusLine(text: vm.statusMessage)
            }
        }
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
        AppScreen(title: "GameTurbo", subtitle: "GAMING BOOST") {
            AppSection(title: "تسريع الألعاب", icon: "gamecontroller.fill",
                       color: Theme.purple) {
                AppToggleRow(title: "وضع تسريع الألعاب GameTurbo", isOn: $on,
                             color: Theme.purple)
                AppButton(title: "تطبيق على المودم", icon: "checkmark",
                          color: Theme.purple, filledText: .white,
                          enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ تطبيق GameTurbo…") {
                        try await vm.client.setGameTurbo(on)
                        return on ? "فُعّل GameTurbo" : "أُوقف GameTurbo"
                    } }
                }
                Text("إن لم يدعم إصدار جهازك HiGame سيرجع المودم خطأً واضحاً هنا.")
                    .font(.system(size: 11)).foregroundStyle(.gray)
                StatusLine(text: vm.statusMessage)
            }
        }
        .task { if vm.connected, let v = await vm.client.gameTurboStatus() { on = v } }
    }
}

struct UPnPView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var upnp = false
    @State private var dmz = false
    @State private var dmzIP = ""
    var body: some View {
        AppScreen(title: "UPnP / DMZ", subtitle: "PORT ACCESS") {
            AppSection(title: "UPnP", icon: "arrow.left.arrow.right", color: Theme.accent) {
                AppToggleRow(title: "UPnP", subtitle: "فتح المنافذ تلقائياً للألعاب والتطبيقات",
                             isOn: $upnp, color: Theme.accent)
                AppButton(title: "تطبيق UPnP", icon: "checkmark", color: Theme.accent,
                          enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ تطبيق UPnP…") {
                        try await vm.client.setUPnP(upnp)
                        return upnp ? "فُعّل UPnP" : "أُوقف UPnP"
                    } }
                }
            }
            AppSection(title: "DMZ", icon: "shield.lefthalf.filled", color: Theme.orange) {
                AppToggleRow(title: "DMZ", subtitle: "كل المنافذ مفتوحة لجهاز واحد",
                             isOn: $dmz, color: Theme.orange)
                AppField(label: "IP الجهاز", placeholder: "192.168.8.100",
                         text: $dmzIP, keyboard: .decimalPad)
                AppButton(title: "تطبيق DMZ", icon: "checkmark", color: Theme.orange,
                          enabled: vm.connected && !vm.busy && !(dmz && dmzIP.isEmpty)) {
                    Task { await vm.run("جارٍ تطبيق DMZ…") {
                        try await vm.client.setDMZ(enabled: dmz, ip: dmzIP)
                        return dmz ? "فُعّل DMZ على \(dmzIP)" : "أُوقف DMZ"
                    } }
                }
                Text("DMZ يفتح كل المنافذ لجهاز واحد؛ استخدمه بحذر.")
                    .font(.system(size: 11)).foregroundStyle(Theme.orange)
                StatusLine(text: vm.statusMessage)
            }
        }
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
        AppScreen(title: "تحويل المنافذ", subtitle: "PORT FORWARDING") {
            AppSection(title: "قاعدة جديدة", icon: "arrow.triangle.branch",
                       color: Theme.green) {
                AppField(label: "الاسم (مثال: لعبة)", placeholder: "PlayStation", text: $name)
                HStack(spacing: 8) {
                    AppField(label: "منفذ خارجي WAN", placeholder: "3074",
                             text: $wan, keyboard: .numberPad)
                    AppField(label: "منفذ داخلي LAN (اختياري)", placeholder: "3074",
                             text: $lan, keyboard: .numberPad)
                }
                AppField(label: "IP الجهاز الداخلي", placeholder: "192.168.8.100",
                         text: $ip, keyboard: .decimalPad)
                VStack(alignment: .leading, spacing: 4) {
                    Text("البروتوكول").font(.system(size: 11)).foregroundStyle(.gray)
                    AppSegmented(options: [("TCP/UDP", "TCP/UDP"), ("TCP", "TCP"),
                                           ("UDP", "UDP")],
                                 selection: $proto, color: Theme.green)
                }
                AppButton(title: "إضافة وتطبيق على المودم", icon: "plus",
                          color: Theme.green,
                          enabled: !wan.isEmpty && !ip.isEmpty && vm.connected) {
                    vm.portRules.append(PortRule(name: name, wanPort: wan, lanPort: lan, ip: ip, proto: proto))
                    vm.persist(); apply()
                }
            }
            AppSection(title: "القوالب", icon: "square.grid.2x2.fill", color: Theme.cyan) {
                HStack(spacing: 8) {
                    ForEach([("PlayStation", "3074"), ("Xbox", "3074"),
                             ("Minecraft", "25565")], id: \.0) { t in
                        AppButton(title: "\(t.0) — \(t.1)", color: Theme.cyan,
                                  filled: false) {
                            name = t.0; wan = t.1; lan = t.1
                        }
                    }
                }
            }
            AppSection(title: "القواعد", icon: "list.bullet", color: Theme.green) {
                if vm.portRules.isEmpty { EmptyLine(text: "لا قواعد بعد.") }
                ForEach(vm.portRules) { rule in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name.isEmpty ? "منفذ \(rule.wanPort)" : rule.name)
                                .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(rule.wanPort) ← \(rule.ip):\(rule.lanPort.isEmpty ? rule.wanPort : rule.lanPort) • \(rule.proto)")
                                .font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        AppIconButton(icon: "trash", color: Theme.red) {
                            vm.portRules.removeAll { $0.id == rule.id }
                            vm.persist(); apply()
                        }
                    }
                    .padding(.horizontal, 10).frame(minHeight: 52)
                    .background(Theme.card2.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
                }
                StatusLine(text: vm.statusMessage)
            }
        }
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
        AppScreen(title: "إنشاء QR ID", subtitle: "DEVICE QR") {
            AppSection(title: "QR ID للجهاز", icon: "qrcode", color: Theme.accent) {
                VStack(spacing: 12) {
                    if let image = qrImage("http://\(vm.selected?.host ?? "192.168.8.1")") {
                        Image(uiImage: image).interpolation(.none).resizable()
                            .frame(width: 180, height: 180).background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    Text(vm.selected?.host ?? "192.168.8.1")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    Text("امسحه لفتح صفحة المودم. لا يحتوي كلمة المرور.")
                        .font(.system(size: 11)).foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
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
    @State private var copied = false
    var body: some View {
        AppScreen(title: "تطبيق الإعدادات", subtitle: "APPLY & BACKUP") {
            AppSection(title: "تطبيق دفعة واحدة على المودم", icon: "checkmark.seal.fill",
                       color: Theme.green) {
                AppButton(title: "تطبيق النطاقات الحالية", icon: "antenna.radiowaves.left.and.right",
                          color: Theme.green, enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ التطبيق…") {
                        try await vm.client.setBands(lte: vm.selectedLTE, nr: vm.selectedNR, mode: .auto)
                        return "طُبّقت النطاقات"
                    } }
                }
                AppButton(title: "تطبيق حظر المواقع والمنافذ والتحكم الأسري",
                          icon: "shield.fill", color: Theme.cyan,
                          enabled: vm.connected && !vm.busy) {
                    Task { await vm.run("جارٍ التطبيق…") {
                        try await vm.client.setBlockedSites(vm.blockedSites)
                        try await vm.client.setPortRules(vm.portRules)
                        try await vm.client.setParentalRules(vm.parentalRules)
                        return "طُبّقت كل الإعدادات على المودم"
                    } }
                }
            }
            AppSection(title: "نسخة احتياطية لإعدادات التطبيق", icon: "doc.on.doc.fill",
                       color: Theme.purple) {
                AppButton(title: "إنشاء نسخة (بدون كلمات مرور)", icon: "plus",
                          color: Theme.purple, filledText: .white) {
                    backupText = vm.exportBackup(); copied = false
                }
                if !backupText.isEmpty {
                    AppButton(title: copied ? "نُسخت النسخة ✓" : "نسخ النسخة",
                              icon: "doc.on.clipboard.fill", color: Theme.green,
                              filled: false) {
                        UIPasteboard.general.string = backupText
                        copied = true
                    }
                    Text(backupText).font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.gray)
                        .lineLimit(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.10)))
                }
                AppField(label: "استيراد", placeholder: "الصق نسخة للاستيراد",
                         text: $importText, multiline: true)
                AppButton(title: "استيراد النسخة", icon: "square.and.arrow.down.fill",
                          color: Theme.orange, enabled: !importText.isEmpty) {
                    vm.statusMessage = vm.importBackup(importText)
                        ? "استُوردت الإعدادات" : "النسخة غير صالحة"
                }
                StatusLine(text: vm.statusMessage)
            }
        }
    }
}

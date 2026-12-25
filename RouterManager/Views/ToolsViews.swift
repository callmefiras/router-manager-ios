import SwiftUI

struct SpeedView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var ping: Double?; @State private var down = 0.0; @State private var up = 0.0
    @State private var running = false
    @State private var serverPings: [(String, Double?)] = []
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Card {
                    VStack(spacing: 12) {
                        HStack {
                            VStack { Text(ping.map { String(format: "%.0f", $0) } ?? "—").font(.title.bold()).foregroundStyle(.white)
                                Text("بنق ms").font(.caption).foregroundStyle(.gray) }
                            Spacer()
                            VStack { Text(String(format: "%.1f", down)).font(.title.bold()).foregroundStyle(Theme.green)
                                Text("تنزيل Mbps").font(.caption).foregroundStyle(.gray) }
                            Spacer()
                            VStack { Text(String(format: "%.1f", up)).font(.title.bold()).foregroundStyle(Theme.accent)
                                Text("رفع Mbps").font(.caption).foregroundStyle(.gray) }
                        }
                        Button(running ? "جارٍ القياس…" : "ابدأ القياس الحقيقي") { Task { await measure() } }
                            .buttonStyle(.borderedProminent).disabled(running)
                        if let ping {
                            Text(ping < 40 ? "ممتاز للألعاب" : ping < 80 ? "جيد للألعاب" : "ثقيل على الألعاب")
                                .foregroundStyle(ping < 80 ? Theme.green : Theme.orange).bold()
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("بنق الخوادم").font(.headline).foregroundStyle(.white)
                        ForEach(serverPings, id: \.0) { item in
                            RowItem(title: item.0, value: item.1.map { String(format: "%.0f ms", $0) } ?? "لا رد")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("السجل").font(.headline).foregroundStyle(.white)
                        ForEach(vm.speedHistory.prefix(10)) { r in
                            RowItem(title: r.date.formatted(date: .abbreviated, time: .shortened),
                                    value: String(format: "%.0fms • %.1f/%.1f", r.pingMs, r.downloadMbps, r.uploadMbps))
                        }
                    }
                }
            }.padding()
        }.background(Theme.bg).navigationTitle("سرعة وبنق")
    }
    private func measure() async {
        running = true
        ping = await NetTools.pingAverage(url: "https://www.cloudflare.com")
        down = await NetTools.downloadSpeed()
        up = await NetTools.uploadSpeed()
        serverPings = []
        for server in NetTools.gameServers {
            serverPings.append((server.name, await NetTools.pingAverage(url: server.url, count: 2)))
        }
        vm.speedHistory.insert(SpeedResult(pingMs: ping ?? 0, downloadMbps: down, uploadMbps: up), at: 0)
        vm.persist(); running = false
    }
}

struct OptimizerView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var log: [String] = []
    @State private var running = false
    private let combos: [(String, Set<BandOption>, Set<BandOption>)] = [
        ("N78 وحده", [], [BandOption(number: 78, isNR: true)]),
        ("N77+N78", [], [BandOption(number: 77, isNR: true), BandOption(number: 78, isNR: true)]),
        ("B3+N78", [BandOption(number: 3, isNR: false)], [BandOption(number: 78, isNR: true)]),
        ("B1+B3+N78", [BandOption(number: 1, isNR: false), BandOption(number: 3, isNR: false)], [BandOption(number: 78, isNR: true)]),
        ("الكل (تلقائي)", [], [])
    ]
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("التحسين الذكي").font(.headline).foregroundStyle(.white)
                        Text("يجرب تركيبات نطاقات، يقيس البنق فعلياً بعد كل تركيبة، ويبقي الأفضل. يرجع للتلقائي عند الفشل.")
                            .font(.caption).foregroundStyle(.gray)
                        Button(running ? "جارٍ التحسين…" : "ابدأ التحسين") { Task { await optimize() } }
                            .buttonStyle(.borderedProminent).disabled(running || !vm.connected)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(log, id: \.self) { line in Text(line).font(.caption).foregroundStyle(.white) }
                        if log.isEmpty { Text("لا نتائج بعد.").font(.caption).foregroundStyle(.gray) }
                    }
                }
            }.padding()
        }.background(Theme.bg).navigationTitle("تحسين ذكي")
    }
    private func optimize() async {
        running = true; log = []
        var best: (String, Double, Set<BandOption>, Set<BandOption>)? 
        for combo in combos {
            log.append("تجربة: \(combo.0)…")
            do {
                try await vm.client.setBands(lte: combo.1, nr: combo.2, mode: .auto)
                try await Task.sleep(nanoseconds: 6_000_000_000)
                let p = await NetTools.pingAverage(url: "https://www.cloudflare.com", count: 3) ?? 9999
                let s = (try? await vm.client.signal())?.score ?? 0
                log.append("• \(combo.0): بنق \(String(format: "%.0f", p))ms، إشارة \(s)/100")
                if best == nil || p < best!.1 { best = (combo.0, p, combo.1, combo.2) }
            } catch {
                log.append("• \(combo.0): فشلت (\(error.localizedDescription))")
            }
        }
        if let best {
            try? await vm.client.setBands(lte: best.2, nr: best.3, mode: .auto)
            vm.selectedLTE = best.2; vm.selectedNR = best.3
            log.append("الأفضل: \(best.0) — طُبّق وثُبّت.")
        } else {
            try? await vm.client.setBands(lte: [], nr: [], mode: .auto)
            log.append("فشلت كل التركيبات، رجعنا للتلقائي.")
        }
        running = false
        await vm.refreshAll()
    }
}

struct GuidesView: View {
    @State private var query = ""
    private let guides: [(String, String)] = [
        ("الاتصال بالراوتر", "كن على واي فاي الراوتر نفسه، أضف الجهاز بعنوانه (غالباً 192.168.8.1) وكلمة مرور صفحة الراوتر، ثم اضغط اتصال. أول مرة بيطلب iOS إذن الشبكة المحلية، اسمح له."),
        ("قراءة الإشارة", "RSRP قوة الإشارة: أعلى من -80 ممتاز، -90 جيد، تحت -110 ضعيف. SINR نقاوة الإشارة: فوق 15 ممتاز. RSRQ جودة: أقرب للصفر أفضل."),
        ("تغيير IP", "من الرئيسية اضغط تغيير IP. التطبيق يبدل APN الافتراضي ويرجع، أو يطفي ويشغل البيانات، ويتحقق من IP الجديد. انتظر حتى ينتهي ولا تقطع الواي فاي."),
        ("تغيير DNS", "الخدمات ثم تغيير DNS، اختر قالباً جاهزاً أو اكتب يدوياً ثم تطبيق. قد تحتاج إعادة اتصال الأجهزة بالواي فاي لتأخذ DNS الجديد."),
        ("قفل الترددات", "اختر نطاقات 4G و5G المطلوبة ثم تطبيق. للألعاب جرّب N78 وحده أو N77+N78، وللتغطية أضف B20/B28. إلغاء القفل يرجع الكل."),
        ("قفل خلية", "ادخل التردد والنطاق وCell ID من الخلايا الظاهرة ثم قفل. إذا اختفت الخلية قد ينقطع الاتصال، فألغِ القفل عند الحاجة."),
        ("تنشيط الدمج", "إذا خمل الاتصال وتوقف الدمج، اضغط تنشيط الدمج لإعادة تطبيق النطاقات وإيقاظ الخلايا الثانوية."),
        ("توجيه الأنتينا", "حرّك الأنتينا ببطء وراقب SINR وRSRP في الرئيسية، ثبّت عند أعلى SINR، واحفظ قراءة لكل مكان للمقارنة."),
        ("الرسائل SMS", "الخدمات ثم الرسائل: اقرأ وارد الشريحة، أرسل من رقمها، واحذف بالسحب. مفيدة لأكواد التحقق على شريحة الراوتر."),
        ("التحسين الذكي", "يجرب تركيبات نطاقات ويقيس البنق فعلياً ويبقي الأفضل مع تراجع تلقائي. شغّله وأنت قريب من الراوتر ولا تستخدم الشبكة أثناءه."),
        ("إعادة التشغيل", "الخدمات ثم إعادة تشغيل الراوتر. ينقطع الاتصال دقيقة تقريباً ثم اتصل من جديد.")
    ]
    var filtered: [(String, String)] {
        query.isEmpty ? guides : guides.filter { $0.0.contains(query) || $0.1.contains(query) }
    }
    var body: some View {
        NavigationStack {
            List(filtered, id: \.0) { guide in
                DisclosureGroup(guide.0) { Text(guide.1).font(.subheadline).foregroundStyle(.gray) }
            }
            .searchable(text: $query, prompt: "ابحث في الشروحات")
            .navigationTitle("الشروحات")
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @AppStorage("pollSeconds") private var pollSeconds = 3
    @AppStorage("darkMode") private var darkMode = true
    var body: some View {
        NavigationStack {
            Form {
                Section("أجهزتي") {
                    ForEach(vm.devices) { device in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(device.name).bold()
                                Text("\(device.model) — \(device.host)").font(.caption).foregroundStyle(.gray)
                            }
                            Spacer()
                            if vm.selected?.id == device.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.green) }
                        }.contentShape(Rectangle())
                        .onTapGesture { vm.selected = device }
                    }.onDelete { offsets in
                        for i in offsets { vm.removeDevice(vm.devices[i]) }
                    }
                }
                Section("المظهر والتحديث") {
                    Toggle("الوضع الداكن", isOn: $darkMode)
                    Stepper("تحديث الإشارة كل \(pollSeconds) ثوانٍ", value: $pollSeconds, in: 2...15)
                }
                Section("قراءات محفوظة") {
                    ForEach(vm.readings.prefix(20)) { r in
                        RowItem(title: r.place, value: "\(r.score)/100")
                    }
                    if vm.readings.isEmpty { Text("لا قراءات محفوظة.").foregroundStyle(.gray) }
                }
                Section("حول") {
                    RowItem(title: "الإصدار", value: "1.0")
                    Text("مدير راوتر هواوي شخصي. يعمل فقط على شبكة الراوتر المحلية، وكلمات المرور في Keychain، وبدون تغيير IMEI.")
                        .font(.caption).foregroundStyle(.gray)
                }
            }.navigationTitle("الإعدادات")
        }
    }
}

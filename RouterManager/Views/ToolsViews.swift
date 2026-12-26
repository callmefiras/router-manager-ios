import SwiftUI
import AudioToolbox

struct CellsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var tab = "الخلايا المجاورة"
    @State private var filter = "الكل"
    @State private var selectedCell: CellInfo?
    private var source: [CellInfo] { tab == "سجل الخلايا" ? vm.cellLog : vm.cells }
    private var filtered: [CellInfo] {
        switch filter {
        case "5G": return source.filter { $0.type == "5G" || $0.band.hasPrefix("N") }
        case "4G": return source.filter { $0.type != "5G" && !$0.band.hasPrefix("N") }
        case "أفضل تغطية": return source.sorted { ($0.rsrp ?? -999) > ($1.rsrp ?? -999) }
        case "اقل تشويش": return source.sorted { ($0.sinr ?? -999) > ($1.sinr ?? -999) }
        default: return source
        }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Card {
                        HStack(spacing: 6) {
                            ForEach(["الخلايا المجاورة", "الخلايا الخلوية", "سجل الخلايا"], id: \.self) { t in
                                Button(t) { tab = t }
                                    .font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity).frame(height: 30)
                                    .background(tab == t ? Theme.green.opacity(0.10) : Theme.card2)
                                    .foregroundStyle(tab == t ? .white : .gray)
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9)
                                        .stroke(tab == t ? Theme.green : Color.white.opacity(0.18),
                                                lineWidth: tab == t ? 1.4 : 1))
                            }
                        }
                    }
                    Card {
                        HStack(spacing: 6) {
                            ForEach(["الكل", "5G", "4G", "أفضل تغطية", "اقل تشويش"], id: \.self) { f in
                                Button(f) { filter = f }
                                    .font(.system(size: 11, weight: .bold)).lineLimit(1)
                                    .padding(.horizontal, 10).frame(height: 26)
                                    .background(filter == f ? Theme.green.opacity(0.10) : Theme.card2)
                                    .foregroundStyle(filter == f ? Theme.green : .white)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(filter == f ? Theme.green : Color.white.opacity(0.18)))
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    Card {
                        VStack(spacing: 6) {
                            headerRow
                            ForEach(filtered) { cell in
                                Button { selectedCell = cell } label: { row(cell) }.buttonStyle(.plain)
                            }
                            if filtered.isEmpty {
                                Text(vm.connected ? "لا خلايا ظاهرة بعد، حدّث بعد قليل." : "اتصل بالمودم لقراءة الخلايا المجاورة فعلياً.")
                                    .font(.caption).foregroundStyle(.gray).padding(.vertical, 8)
                            }
                        }
                    }
                    cellLockPanel
                }.padding(.horizontal, 8).padding(.vertical, 6)
            }
            .background(Theme.bg)
            .navigationBarHidden(true)
            .task { if vm.connected && vm.cells.isEmpty { await vm.refreshCells() } }
            .refreshable { if vm.connected { await vm.refreshCells() } }
        }
    }
    private var headerRow: some View {
        HStack(spacing: 2) {
            ForEach([("Type","النوع"),("Band","التردد"),("Arfcn","القناة"),("Pci","الخلية"),
                     ("Rsrp","قوة الإشارة"),("Sinr","التشويش"),("Rsrq","الجودة"),("Rssi","الاستقبال")], id: \.0) { h in
                VStack(spacing: 1) {
                    Text(h.0).font(.system(size: 9))
                    Text(h.1).font(.system(size: 9))
                }.foregroundStyle(.gray).lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
        }.padding(.horizontal, 4)
    }
    private func row(_ cell: CellInfo) -> some View {
        let is5G = cell.type == "5G" || cell.band.hasPrefix("N")
        return HStack(spacing: 2) {
            Text(is5G ? "5G" : "4G").frame(maxWidth: .infinity)
            Text(cell.band.isEmpty ? "—" : cell.band).foregroundStyle(Theme.purple).frame(maxWidth: .infinity)
            Text(cell.earfcn.isEmpty ? "—" : cell.earfcn).frame(maxWidth: .infinity)
            Text(cell.pci.isEmpty ? "—" : cell.pci).frame(maxWidth: .infinity)
            Text(fmt(cell.rsrp)).foregroundStyle(Theme.metricColor("rsrp", cell.rsrp)).frame(maxWidth: .infinity)
            Text(cell.sinr == nil ? "" : fmt(cell.sinr)).foregroundStyle(Theme.metricColor("sinr", cell.sinr)).frame(maxWidth: .infinity)
            Text(fmt(cell.rsrq)).foregroundStyle(Theme.metricColor("rsrq", cell.rsrq)).frame(maxWidth: .infinity)
            Text(fmt(cell.rssi)).foregroundStyle(Theme.metricColor("rssi", cell.rssi)).frame(maxWidth: .infinity)
        }.font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
            .frame(height: 38).padding(.horizontal, 4)
            .background(Theme.card2.opacity(0.55)).clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(selectedCell?.id == cell.id ? Theme.green : Color.white.opacity(0.08),
                        lineWidth: selectedCell?.id == cell.id ? 1.6 : 1))
    }
    private func lockButton(_ icon: String, _ title: String, _ color: Color,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 15, weight: .bold))
                Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
            }.foregroundStyle(color).frame(maxWidth: .infinity).frame(height: 46)
                .background(color.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.45)))
        }.buttonStyle(.plain)
    }
    private var cellLockPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.purple)
                    .frame(width: 38, height: 38).background(Theme.purple.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 1) {
                    Text("قفل الخلية").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.purple)
                    Text("CELL LOCK").font(.system(size: 9)).foregroundStyle(.gray)
                }
                if let c = selectedCell {
                    Text("PCI \(c.pci) • \(c.band)").font(.caption2).foregroundStyle(.white)
                }
                Spacer()
                Button {
                    guard let c = selectedCell else { vm.statusMessage = "اختر خلية أولاً"; return }
                    Task { await vm.run("جارٍ قفل الخلية…") {
                        try await vm.client.lockCell(freq: c.earfcn,
                                                     band: c.band.filter(\.isNumber),
                                                     cellId: c.pci,
                                                     isNR: c.type == "5G" || c.band.hasPrefix("N"))
                        return "قُفلت الخلية PCI \(c.pci)"
                    } }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold))
                        Text("تطبيق").font(.system(size: 12, weight: .bold))
                    }.foregroundStyle(Theme.purple).padding(.horizontal, 14).frame(height: 34)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.purple.opacity(0.7)))
                }.buttonStyle(.plain)
            }.padding(8)
                .background(Theme.purple.opacity(0.10))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.purple.opacity(0.55)))
            HStack(spacing: 8) {
                lockButton("plus", "اضافة", Theme.green) {
                    guard let c = selectedCell else { vm.statusMessage = "اختر خلية أولاً"; return }
                    Task { await vm.run("جارٍ قفل الخلية…") {
                        try await vm.client.lockCell(freq: c.earfcn,
                                                     band: c.band.filter(\.isNumber),
                                                     cellId: c.pci,
                                                     isNR: c.type == "5G" || c.band.hasPrefix("N"))
                        vm.saveCellLock(SavedCellLock(freq: c.earfcn, band: c.band.filter(\.isNumber),
                                                      cellId: c.pci,
                                                      isNR: c.type == "5G" || c.band.hasPrefix("N")))
                        return "قُفلت الخلية PCI \(c.pci) وحُفظت"
                    } }
                }
                NavigationLink { CellLockView() } label: {
                    VStack(spacing: 3) {
                        Image(systemName: "list.bullet").font(.system(size: 15, weight: .bold))
                        Text("عرض المثبت مسبقاً").font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                    }.foregroundStyle(Theme.cyan).frame(maxWidth: .infinity).frame(height: 46)
                        .background(Theme.cyan.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan.opacity(0.45)))
                }.buttonStyle(.plain)
                lockButton("lock.open.fill", "إلغاء قفل الخلية", Theme.red) {
                    Task { await vm.run("جارٍ إلغاء القفل…") {
                        try await vm.client.unlockCell(); return "أُلغي قفل الخلية"
                    } }
                }
            }.padding(8)
        }.background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08)))
    }
}

struct AntennaView: View {
    @EnvironmentObject var vm: RouterViewModel
    @Environment(\.dismiss) var dismiss
    @State private var hideSecondary = false
    @State private var duration = 30
    @State private var soundOn = true
    @State private var lastBest: Double?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Button(hideSecondary ? "إظهار الثانوي" : "إخفاء الثانوي") { hideSecondary.toggle() }
                            .buttonStyle(.bordered)
                        Button("آخر \(duration) ثانية") { duration = duration == 10 ? 30 : (duration == 30 ? 60 : 10) }
                            .buttonStyle(.bordered)
                        Button(soundOn ? "الصوت: يعمل" : "الصوت: صامت") { soundOn.toggle() }
                            .buttonStyle(.bordered)
                        NavigationLink { SettingsView() } label: { Text("طريقة عرض الترددات") }
                            .buttonStyle(.bordered)
                    }
                    antennaCard(title: "PRIMARY 5G", band: vm.signal.nrBand,
                                rsrp: vm.signal.nrRsrp, sinr: vm.signal.nrSinr,
                                rssi: vm.signal.nrRssi ?? vm.signal.rssi, rsrq: vm.signal.nrRsrq)
                    antennaCard(title: "PRIMARY 4G", band: vm.signal.band,
                                rsrp: vm.signal.rsrp, sinr: vm.signal.sinr,
                                rssi: vm.signal.rssi, rsrq: vm.signal.rsrq)
                    if !hideSecondary {
                        antennaCard(title: "SECONDARY", band: vm.cells.first?.band ?? "",
                                    rsrp: vm.cells.first?.rsrp, sinr: vm.cells.first?.sinr,
                                    rssi: vm.cells.first?.rssi, rsrq: vm.cells.first?.rsrq)
                        if vm.cells.isEmpty {
                            Text("بانتظار البيانات...").foregroundStyle(.gray)
                        }
                    }
                    footerStrip
                }.padding(.horizontal, 8).padding(.vertical, 6)
            }
            .background(Theme.bg)
            .navigationTitle("توجيه الأنتنينا — مراقبة جميع الترددات لحظيا")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill") }
                }
            }
            .task {
                while !Task.isCancelled {
                    if vm.connected {
                        await vm.refreshSignal()
                        // تنبيه صوتي عند تحسّن واضح أثناء التوجيه
                        if let current = vm.signal.nrRsrp ?? vm.signal.rsrp {
                            if soundOn, let last = lastBest, current >= last + 3 {
                                AudioServicesPlaySystemSound(1057)
                            }
                            lastBest = max(lastBest ?? current, current)
                        }
                    }
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                }
            }
        }
    }
    private func antennaCard(title: String, band: String, rsrp: Double?, sinr: Double?,
                             rssi: Double?, rsrq: Double?) -> some View {
        Card {
            VStack(spacing: 12) {
                HStack {
                    Text(title).font(.caption.bold()).foregroundStyle(Theme.purple)
                    Spacer()
                    Text(band.isEmpty ? "—" : band).bold().foregroundStyle(.white)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    metric("قوة الإشارة Rsrp", rsrp, "rsrp")
                    metric("التشويش Sinr", sinr, "sinr")
                    metric("الاستقبال Rssi", rssi, "rssi")
                    metric("الجودة Rsrq", rsrq, "rsrq")
                }
            }
        }
    }
    private func metric(_ label: String, _ v: Double?, _ field: String) -> some View {
        let window = vm.samples(lastSeconds: duration).compactMap { sample -> Double? in
            switch field {
            case "rsrp": return sample.signal.nrRsrp ?? sample.signal.rsrp
            case "sinr": return sample.signal.nrSinr ?? sample.signal.sinr
            case "rsrq": return sample.signal.nrRsrq ?? sample.signal.rsrq
            default: return sample.signal.nrRssi ?? sample.signal.rssi
            }
        }
        return VStack(spacing: 5) {
            Text(label).font(.caption).foregroundStyle(.gray)
            Text(fmt(v)).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.metricColor(field, v))
            Sparkline(values: window, color: Theme.metricColor(field, v))
                .frame(height: 34)
        }.frame(maxWidth: .infinity).padding(9)
            .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.metricColor(field, v).opacity(0.6)))
    }
    private var footerStrip: some View {
        let window = vm.samples(lastSeconds: duration).compactMap { $0.signal.nrRsrp ?? $0.signal.rsrp }
        let best = window.max()
        let trend = (window.last ?? 0) - (window.first ?? 0)
        return Card {
            HStack(spacing: 8) {
                VStack { Text("قوة الإشارة").font(.caption2).foregroundStyle(.gray)
                    Text(fmt(vm.signal.nrRsrp ?? vm.signal.rsrp)).bold().foregroundStyle(.white) }
                Spacer()
                VStack { Text("الاتجاه").font(.caption2).foregroundStyle(.gray)
                    Text(trend >= 0 ? "يتحسن ↑" : "يضعف ↓").bold()
                        .foregroundStyle(trend >= 0 ? Theme.green : Theme.red) }
                Spacer()
                VStack { Text("أفضل قوة إشارة").font(.caption2).foregroundStyle(.gray)
                    Text(fmt(best)).bold().foregroundStyle(Theme.green) }
                Spacer()
                VStack { Text("التغير").font(.caption2).foregroundStyle(.gray)
                    Text(String(format: "%+.0f", trend)).bold().foregroundStyle(.white) }
            }
        }
    }
}

struct Sparkline: View {
    var values: [Double]; var color: Color
    var body: some View {
        GeometryReader { geo in
            let vals = values.isEmpty ? [0.0] : values
            let minV = vals.min() ?? 0; let maxV = vals.max() ?? 1
            let range = max(1, maxV - minV)
            Path { path in
                for (i, v) in vals.enumerated() {
                    let x = vals.count == 1 ? geo.size.width / 2
                        : geo.size.width * CGFloat(i) / CGFloat(vals.count - 1)
                    let y = geo.size.height - geo.size.height * CGFloat((v - minV) / range)
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }.stroke(color, lineWidth: 2)
        }
    }
}

struct SpeedView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var ping: Double?; @State private var down = 0.0; @State private var up = 0.0
    @State private var running = false
    @State private var serverPings: [(String, Double?)] = []
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Card {
                    VStack(spacing: 10) {
                        HStack {
                            VStack { Text(ping.map { String(format: "%.0f", $0) } ?? "—").font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                                Text("بنق ms").font(.caption).foregroundStyle(.gray) }
                            Spacer()
                            VStack { Text(String(format: "%.1f", down)).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.green)
                                Text("تنزيل Mbps").font(.caption).foregroundStyle(.gray) }
                            Spacer()
                            VStack { Text(String(format: "%.1f", up)).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.accent)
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
                        Text("بنق الخوادم").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        ForEach(serverPings, id: \.0) { item in
                            RowItem(title: item.0, value: item.1.map { String(format: "%.0f ms", $0) } ?? "لا رد")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("السجل").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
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
    @State private var auto = true
    @State private var depth = "متوسط"
    @State private var server = "عالمي"
    @State private var customServer = ""
    @State private var manualCombo: String?
    @AppStorage("optimizerBestCombo") private var rememberedBest = ""
    private let combos: [(String, Set<BandOption>, Set<BandOption>)] = [
        ("N78P(5G)", [], [BandOption(number: 78, isNR: true)]),
        ("N77P+N78S(5G)", [], [BandOption(number: 77, isNR: true), BandOption(number: 78, isNR: true)]),
        ("B3P+N78S", [BandOption(number: 3, isNR: false)], [BandOption(number: 78, isNR: true)]),
        ("B1P+B3S+N78S", [BandOption(number: 1, isNR: false), BandOption(number: 3, isNR: false)], [BandOption(number: 78, isNR: true)]),
        ("الكل (تلقائي)", [], [])
    ]
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("محسّن الشبكة").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        Picker("الوضع", selection: $auto) {
                            Text("تلقائي").tag(true); Text("يدوي").tag(false)
                        }.pickerStyle(.segmented)
                        Picker("العمق", selection: $depth) {
                            ForEach(["سريع", "متوسط", "عميق"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.segmented)
                        Picker("اختر السيرفر", selection: $server) {
                            ForEach(["عالمي", "ألعاب", "مخصص"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.segmented)
                        if server == "مخصص" {
                            TextField("https://example.com", text: $customServer)
                                .font(.caption).autocorrectionDisabled()
                                .textFieldStyle(.roundedBorder)
                        }
                        ForEach(Array(combos.enumerated()), id: \.offset) { _, combo in
                            Button {
                                if !auto { manualCombo = combo.0 }
                            } label: {
                                HStack {
                                    Text(combo.0).font(.caption.bold()).foregroundStyle(.white)
                                    if rememberedBest == combo.0 {
                                        Text("الأفضل سابقاً").font(.caption2.bold())
                                            .foregroundStyle(Theme.green)
                                    }
                                    Spacer()
                                    Text(!auto && manualCombo == combo.0 ? "مختار" : "سيناريو")
                                        .font(.caption2).foregroundStyle(.gray)
                                }.padding(10)
                                    .background(!auto && manualCombo == combo.0
                                                ? Theme.green.opacity(0.12) : Theme.card2)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12)
                                        .stroke(!auto && manualCombo == combo.0
                                                ? Theme.green.opacity(0.7) : Color.clear))
                            }.buttonStyle(.plain)
                        }
                        HStack {
                            Button(running ? "جارٍ الاختبار…" : "Start Test") { Task { await optimize() } }
                                .buttonStyle(.borderedProminent).tint(Theme.green)
                                .disabled(running || !vm.connected)
                            Button("Stop Test") { running = false }
                                .buttonStyle(.bordered).tint(Theme.red).disabled(!running)
                            Spacer()
                            Text(running ? "Running" : "Ready").font(.caption.bold())
                                .foregroundStyle(running ? Theme.orange : Theme.green)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(log, id: \.self) { line in Text(line).font(.caption).foregroundStyle(.white) }
                        if log.isEmpty { Text("لا نتائج بعد.").font(.caption).foregroundStyle(.gray) }
                    }
                }
            }.padding()
        }.background(Theme.bg).navigationTitle("التحسين الذكي")
    }
    private func optimize() async {
        running = true; log = []
        let originalLTE = vm.selectedLTE, originalNR = vm.selectedNR
        let pingURL: String
        switch server {
        case "ألعاب": pingURL = NetTools.gameServers.last?.url ?? "https://www.cloudflare.com"
        case "مخصص": pingURL = customServer.hasPrefix("http") ? customServer : "https://\(customServer)"
        default: pingURL = "https://www.cloudflare.com"
        }
        var ordered = combos
        if auto, let i = ordered.firstIndex(where: { $0.0 == rememberedBest }), i > 0 {
            ordered.insert(ordered.remove(at: i), at: 0) // ذاكرة الأفضل على هذا البرج أولاً
        }
        let limit = auto ? (depth == "سريع" ? 3 : depth == "عميق" ? ordered.count : 4) : ordered.count
        let waitSeconds: UInt64 = depth == "سريع" ? 4 : depth == "عميق" ? 10 : 6
        var best: (String, Double, Set<BandOption>, Set<BandOption>)?
        for combo in ordered.prefix(limit) {
            if !running { break }
            if !auto && manualCombo != nil && manualCombo != combo.0 { continue }
            log.append("تجربة: \(combo.0)…")
            do {
                try await vm.client.setBands(lte: combo.1, nr: combo.2, mode: .auto)
                try await Task.sleep(nanoseconds: waitSeconds * 1_000_000_000)
                if !running { break }
                let p = await NetTools.pingAverage(url: pingURL, count: 3) ?? 9999
                let down = depth == "سريع" ? 0 : await NetTools.downloadSpeed()
                let s = (try? await vm.client.signal())?.score ?? 0
                // الدرجة: بنق أقل وسرعة وإشارة أعلى
                let score = p - down * 0.5 - Double(s) * 0.3
                log.append("• \(combo.0): بنق \(String(format: "%.0f", p))ms، تنزيل \(String(format: "%.1f", down))Mbps، إشارة \(s)/100")
                if best == nil || score < best!.1 { best = (combo.0, score, combo.1, combo.2) }
            } catch {
                log.append("• \(combo.0): فشلت (\(error.localizedDescription))")
            }
        }
        if !running {
            // إيقاف المستخدم: تراجع كامل للنطاقات الأصلية، لا تثبيت جزئي
            try? await vm.client.setBands(lte: originalLTE, nr: originalNR, mode: .auto)
            log.append("أُوقف الاختبار ورجعنا للنطاقات الأصلية.")
        } else if let best {
            try? await vm.client.setBands(lte: best.2, nr: best.3, mode: .auto)
            vm.selectedLTE = best.2; vm.selectedNR = best.3; vm.persist()
            rememberedBest = best.0
            log.append("الأفضل: \(best.0) — طُبّق وثُبّت وحُفظ للمرة القادمة.")
        } else {
            try? await vm.client.setBands(lte: originalLTE, nr: originalNR, mode: .auto)
            log.append("فشلت كل التركيبات، رجعنا للنطاقات الأصلية.")
        }
        running = false
        await vm.refreshSignal()
    }
}
struct GuidesView: View {
    @State private var query = ""
    private let guides: [(String, String)] = [
        ("الاتصال بالراوتر", "كن على واي فاي الراوتر نفسه، أضف الجهاز بعنوانه (غالباً 192.168.8.1) وكلمة مرور صفحة الراوتر، ثم اضغط اتصال. أول مرة بيطلب iOS إذن الشبكة المحلية، اسمح له."),
        ("قراءة الإشارة", "RSRP قوة الإشارة: أعلى من -80 ممتاز، -90 جيد، تحت -110 ضعيف. SINR نقاوة الإشارة: فوق 15 ممتاز. RSRQ جودة: أقرب للصفر أفضل."),
        ("تغيير IP", "الخدمات ثم تغيير IP ووافق. التطبيق يبدل APN الافتراضي ويرجع، أو يطفي ويشغل البيانات، ويتحقق من IP المودم الجديد."),
        ("تغيير DNS", "الخدمات ثم تغيير DNS، اختر تلقائي أو يدوياً بمزود وبنقه ثم تطبيق DNS."),
        ("قفل الترددات", "اختر نطاقات 4G و5G ثم تطبيق. للألعاب جرّب N78 وحده أو N77+N78."),
        ("قفل خلية", "من الخلايا المجاورة اختر خلية ثم اضافة، أو أدخل بياناتها يدوياً."),
        ("تنشيط الدمج", "إذا خمل الاتصال اضغط تنشيط الدمج في الرئيسية."),
        ("توجيه الأنتنينا", "حرّك الأنتنينا ببطء وراقب الرسم اللحظي وأفضل قوة إشارة."),
        ("الرسائل SMS", "اقرأ وارد الشريحة وأرسل منها واحذف بالسحب."),
        ("التحسين الذكي", "يجرب سيناريوهات ترددات ويقيس فعلياً ويبقي الأفضل مع تراجع."),
        ("حظر المواقع والتحكم الأسري", "تُطبق على المودم نفسه من قسم التحكم المتقدم."),
        ("إعادة التشغيل", "الخدمات ثم إعادة تشغيل. ينقطع الاتصال دقيقة تقريباً.")
    ]
    var filtered: [(String, String)] {
        query.isEmpty ? guides : guides.filter { $0.0.contains(query) || $0.1.contains(query) }
    }
    var body: some View {
        List(filtered, id: \.0) { guide in
            DisclosureGroup(guide.0) { Text(guide.1).font(.subheadline).foregroundStyle(.gray) }
        }
        .searchable(text: $query, prompt: "ابحث في الشروحات")
        .navigationTitle("الشروحات")
    }
}

struct SettingsView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var showAdd = false
    @State private var editing: RouterDevice?
    @State private var showSupport = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    displayModes
                    savedDevices
                    generalCard
                    supportCard
                    aboutCard
                }.padding()
            }
            .background(Theme.bg)
            .navigationTitle("الإعدادات")
            .overlay { if showAdd { DeviceDialogView { showAdd = false } } }
            .overlay {
                if let device = editing {
                    DeviceDialogView(editing: device) { editing = nil }
                }
            }
            .alert("الدعم الفني عبر واتساب", isPresented: $showSupport) {
                Button("حسناً", role: .cancel) {}
            } message: { Text("لا يوجد رقم دعم مضبوط في نسختك الشخصية.") }
        }
    }

    private var displayModes: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("طريقة عرض الترددات").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.purple)
                Text("هذه الترددات غير صحيحة فقط لمعرفة طريقة عرض الوضع المتقدم لاختيار طريقة العرض المناسبة لمستخدم التطبيق. اضغط أي خانة لإخفائها فتصير شفافة وتختفي من الرئيسية، واضغطها مرة ثانية لترجع.")
                    .font(.caption).foregroundStyle(Theme.red)
            }.frame(maxWidth: .infinity, alignment: .leading)
            ForEach(DisplayMode.allCases) { mode in
                Card(border: vm.displayMode == mode ? Theme.green : Color.white.opacity(0.08)) {
                    VStack(spacing: 12) {
                        HStack {
                            Button(vm.displayMode == mode ? "✓ تم التحديد" : "اختيار") {
                                vm.displayMode = mode; vm.persist()
                            }.font(.caption.bold())
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(vm.displayMode == mode ? Theme.green : Theme.card2)
                                .foregroundStyle(vm.displayMode == mode ? .black : .white)
                                .clipShape(Capsule())
                            Spacer()
                            Text(mode.title).font(.subheadline.bold()).foregroundStyle(.white)
                        }
                        SignalDisplayView(signal: previewSignal, mode: mode,
                                          hidden: vm.hidden(for: mode), editing: true,
                                          onToggle: { field in vm.toggleHidden(field, mode: mode) })
                    }
                }
            }
        }
    }
    private var previewSignal: SignalInfo {
        var s = vm.signal
        if s.rsrp == nil && s.nrRsrp == nil {
            s.rsrp = -101; s.rsrq = -19; s.sinr = 11; s.rssi = -84
            s.nrRsrp = -113; s.nrRsrq = -16; s.nrSinr = 24; s.nrRssi = -72
            s.band = "B3"; s.pci = "184"; s.earfcn = "1650"; s.lteBw = "20"
            s.nrBand = "N78"; s.nrPci = "93"; s.nrEarfcn = "647424"; s.nrBw = "100"
        }
        return s
    }

    private var savedDevices: some View {
        Card(border: Theme.green.opacity(0.45)) {
            VStack(spacing: 9) {
                HStack {
                    Text("\(vm.devices.count)").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.green)
                        .frame(width: 40, height: 40)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.green.opacity(0.5)))
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("الاجهزة المحفوظة").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.green)
                        Text("SAVED DEVICES").font(.caption2).foregroundStyle(.gray)
                    }
                }
                ForEach(vm.devices) { device in
                    VStack(spacing: 8) {
                        HStack(spacing: 9) {
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.system(size: 16)).foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(Theme.orange.opacity(0.25))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(device.name).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.orange)
                                Text("IP  \(device.host)").font(.caption).foregroundStyle(.gray)
                            }
                            Spacer()
                            Circle().fill(vm.selected?.id == device.id && vm.connected ? Theme.green : Color.gray)
                                .frame(width: 12, height: 12)
                        }
                        HStack {
                            VStack(alignment: .leading) {
                                Text("USER").font(.caption2).foregroundStyle(.gray)
                                Text(device.username).foregroundStyle(.white)
                            }
                            Spacer()
                            VStack(alignment: .leading) {
                                Text("PASS").font(.caption2).foregroundStyle(.gray)
                                Text(vm.password(for: device).isEmpty ? "—" : "••••••••").foregroundStyle(.white)
                            }
                            Spacer()
                        }
                        HStack(spacing: 10) {
                            Button {
                                vm.selected = device
                                Task { await vm.connect() }
                            } label: {
                                Image(systemName: "arrow.right.to.line").frame(maxWidth: .infinity)
                            }.buttonStyle(.bordered).tint(Theme.green)
                            Button { editing = device } label: {
                                Image(systemName: "pencil").frame(maxWidth: .infinity)
                            }.buttonStyle(.bordered).tint(Theme.accent)
                            Button(role: .destructive) { vm.removeDevice(device) } label: {
                                Image(systemName: "trash").frame(maxWidth: .infinity)
                            }.buttonStyle(.bordered).tint(Theme.red)
                        }
                    }.padding(10).background(Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                }
                Button { showAdd = true } label: {
                    HStack {
                        Image(systemName: "chevron.left").foregroundStyle(Theme.green)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("اضافة").bold().foregroundStyle(Theme.green)
                            Text("Router").font(.caption).foregroundStyle(.gray)
                        }
                        Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.green)
                            .frame(width: 40, height: 40)
                            .background(Theme.green.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }.padding(12)
                }.buttonStyle(.plain)
                    .background(Theme.green.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            }
        }
    }

    private var generalCard: some View {
        Card {
            VStack(spacing: 0) {
                HStack {
                    Toggle("", isOn: Binding(get: { vm.autoConnect },
                                              set: { vm.autoConnect = $0; vm.persist() }))
                        .labelsHidden().tint(Theme.green)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("الاتصال بالجهاز الافتراضي تلقائياً").foregroundStyle(.white).bold()
                        Text("AUTO CONNECT").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "laptopcomputer.and.iphone").foregroundStyle(Theme.green)
                }.padding(.vertical, 8)
                Divider().background(Color.white.opacity(0.2))
                HStack {
                    Text("ثانية").foregroundStyle(.gray)
                    Stepper("\(vm.refreshSeconds)", value: Binding(
                        get: { vm.refreshSeconds },
                        set: { vm.refreshSeconds = $0; vm.persist(); if vm.connected { vm.startPolling() } }),
                        in: 1...15).labelsHidden()
                    Text("\(vm.refreshSeconds)").bold().foregroundStyle(.white)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("مدة التحديث").foregroundStyle(.white).bold()
                        Text("REFRESH INTERVAL").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "arrow.clockwise").foregroundStyle(Theme.accent)
                }.padding(.vertical, 8)
                Divider().background(Color.white.opacity(0.2))
                HStack {
                    Picker("", selection: Binding(get: { vm.language },
                                                   set: { vm.language = $0; vm.persist() })) {
                        ForEach(["العربية", "English"], id: \.self) { Text($0).tag($0) }
                    }.labelsHidden()
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("اللغة").foregroundStyle(.white).bold()
                        Text("LANGUAGE").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "globe").foregroundStyle(Theme.accent)
                }.padding(.vertical, 8)
                Divider().background(Color.white.opacity(0.2))
                HStack {
                    Picker("", selection: Binding(get: { vm.themeName },
                                                   set: { vm.themeName = $0; vm.persist() })) {
                        ForEach(["غامق", "فاتح"], id: \.self) { Text($0).tag($0) }
                    }.labelsHidden()
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("الثيم").foregroundStyle(.white).bold()
                        Text("APPEARANCE").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "paintpalette.fill").foregroundStyle(Theme.purple)
                }.padding(.vertical, 8)
            }
        }
    }

    private var supportCard: some View {
        Button { showSupport = true } label: {
            HStack {
                Spacer()
                Text("الدعم الفني عبر واتساب").bold().foregroundStyle(Theme.green)
                Image(systemName: "message.fill").font(.system(size: 16)).foregroundStyle(Theme.green)
                    .frame(width: 42, height: 42)
                    .background(Theme.green.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }.padding(10)
        }.buttonStyle(.plain)
            .background(Theme.green.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.green.opacity(0.4)))
    }

    private var aboutCard: some View {
        Card {
            HStack {
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("حول التطبيق").bold().foregroundStyle(.white)
                    Text("مدير الراوتر - الإصدار 2.2").font(.caption).foregroundStyle(.gray)
                    Text("كل الميزات مفتوحة بدون اشتراك").font(.caption).foregroundStyle(Theme.green)
                }
                Image(systemName: "info.circle.fill").font(.system(size: 20)).foregroundStyle(.gray)
            }
        }
    }
}

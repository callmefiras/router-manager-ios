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
                                    .font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(tab == t ? Theme.green.opacity(0.10) : Theme.card2)
                                    .foregroundStyle(tab == t ? .white : .gray)
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9)
                                        .stroke(tab == t ? Theme.green : Color.white.opacity(0.18),
                                                lineWidth: tab == t ? 1.4 : 1))
                            }
                            AppIconButton(icon: "arrow.clockwise", color: Theme.cyan) {
                                Task { if vm.connected { await vm.refreshCells() } }
                            }
                        }
                    }
                    Card {
                        HStack(spacing: 6) {
                            ForEach(["الكل", "5G", "4G", "أفضل تغطية", "اقل تشويش"], id: \.self) { f in
                                Button(f) { filter = f }
                                    .font(.system(size: 11, weight: .bold)).lineLimit(1)
                                    .padding(.horizontal, 12).frame(height: 28)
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
                }.padding(.horizontal, 5).padding(.vertical, 6)
            }.scrollIndicators(.hidden)
            .background(Theme.bg)
            .navigationBarHidden(true)
            .task { if vm.connected && vm.cells.isEmpty { await vm.refreshCells() } }
        }
    }
    private var headerRow: some View {
        HStack(spacing: 2) {
            ForEach([("Type","النوع"),("Band","التردد"),("Arfcn","القناة"),("Pci","الخلية"),
                     ("Rsrp","قوة الإشارة"),("Sinr","التشويش"),("Rsrq","الجودة"),("Rssi","الاستقبال")], id: \.0) { h in
                VStack(spacing: 1) {
                    Text(h.0).font(.system(size: 10))
                    Text(h.1).font(.system(size: 10))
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
        }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
            .frame(height: 48).padding(.horizontal, 4)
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
            }.foregroundStyle(color).frame(maxWidth: .infinity).frame(height: 62)
                .background(color.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.45)))
        }.buttonStyle(.plain)
    }
    private var cellLockPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.purple)
                    .frame(width: 44, height: 44).background(Theme.purple.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 1) {
                    Text("قفل الخلية").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.purple)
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
                    }.foregroundStyle(Theme.purple).padding(.horizontal, 16).frame(height: 38)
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
                    }.foregroundStyle(Theme.cyan).frame(maxWidth: .infinity).frame(height: 62)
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
    @State private var duration = 60
    @State private var soundOn = true
    @State private var lastBest: Double?
    var body: some View {
        NavigationStack {
            AppScreen(title: "توجيه الأنتنينا",
                      subtitle: "مراقبة جميع الترددات لحظياً",
                      onClose: { dismiss() }) {
                HStack(spacing: 6) {
                    antennaChip(hideSecondary ? "إظهار الثانوي" : "إخفاء الثانوي",
                                icon: "square.stack.3d.up", selected: hideSecondary) { hideSecondary.toggle() }
                        .frame(width: 112)
                    antennaChip("\(duration) ث", icon: "timer", selected: false) {
                        duration = duration == 10 ? 30 : (duration == 30 ? 60 : 10)
                    }.frame(width: 86)
                    NavigationLink { SettingsView(showBack: true) } label: {
                        antennaChipLabel("طريقة عرض الترددات", icon: "square.grid.2x2.fill", selected: true)
                    }.buttonStyle(.plain)
                }
                antennaCard(type: "5G", band: vm.signal.nrBand, cell: vm.signal.nrPci,
                            channel: vm.signal.nrEarfcn, bw: vm.signal.nrBw,
                            rsrp: vm.signal.nrRsrp, sinr: vm.signal.nrSinr,
                            rssi: vm.signal.nrRssi ?? vm.signal.rssi, rsrq: vm.signal.nrRsrq,
                            isNR: true)
                antennaCard(type: "4G", band: vm.signal.band, cell: vm.signal.pci,
                            channel: vm.signal.earfcn, bw: vm.signal.lteBw,
                            rsrp: vm.signal.rsrp, sinr: vm.signal.sinr,
                            rssi: vm.signal.rssi, rsrq: vm.signal.rsrq,
                            isNR: false)
                if !hideSecondary {
                    if !vm.signal.nrSecBand.isEmpty {
                        antennaCard(type: "5G", band: vm.signal.nrSecBand, cell: vm.signal.nrSecPci,
                                    channel: vm.signal.nrSecEarfcn, bw: vm.signal.nrSecBw,
                                    rsrp: vm.signal.nrSecRsrp, sinr: vm.signal.nrSecSinr,
                                    rssi: vm.signal.nrSecRssi, rsrq: vm.signal.nrSecRsrq,
                                    isNR: true, secondary: true)
                    }
                    if !vm.signal.secBand.isEmpty {
                        antennaCard(type: "4G", band: vm.signal.secBand, cell: vm.signal.secPci,
                                    channel: vm.signal.secEarfcn, bw: vm.signal.secBw,
                                    rsrp: vm.signal.secRsrp, sinr: vm.signal.secSinr,
                                    rssi: vm.signal.secRssi, rsrq: vm.signal.secRsrq,
                                    isNR: false, secondary: true)
                    }
                }
                Button(soundOn ? "الصوت: يعمل" : "الصوت: صامت") { soundOn.toggle() }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(soundOn ? .black : Theme.cyan)
                    .frame(maxWidth: .infinity).frame(height: 32)
                    .background(soundOn ? Theme.cyan : Theme.cyan.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .buttonStyle(.plain)
            }
            .task {
                while !Task.isCancelled {
                    if vm.connected {
                        await vm.refreshSignal()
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
    private func antennaChip(_ title: String, icon: String, selected: Bool,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) { antennaChipLabel(title, icon: icon, selected: selected) }
            .buttonStyle(.plain)
    }
    private func antennaChipLabel(_ title: String, icon: String, selected: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold))
            Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(selected ? Theme.green : .white)
        .frame(maxWidth: .infinity).frame(height: 42).padding(.horizontal, 4)
        .background(selected ? Theme.green.opacity(0.16) : Theme.card2)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11)
            .stroke(selected ? Theme.green.opacity(0.7) : Color.white.opacity(0.16)))
    }
    private func headChip(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 1) {
            Text(label).font(.system(size: 9)).foregroundStyle(.gray).lineLimit(1)
            Text(value.isEmpty ? "—" : value).font(.system(size: 14, weight: .bold))
                .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.65)
        }.frame(maxWidth: .infinity).frame(height: 44)
            .background(Theme.card2.opacity(0.7)).clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(color.opacity(0.45)))
    }
    private func antennaCard(type: String, band: String, cell: String, channel: String,
                             bw: String, rsrp: Double?, sinr: Double?,
                             rssi: Double?, rsrq: Double?,
                             isNR: Bool, secondary: Bool = false) -> some View {
        let tint = isNR ? Theme.purple : Theme.green
        let window = vm.samples(lastSeconds: duration)
            .compactMap { isNR ? $0.signal.nrRsrp : $0.signal.rsrp }
        let best = window.max()
        let trend = (window.last ?? 0) - (window.first ?? 0)
        return VStack(spacing: 7) {
            HStack(spacing: 5) {
                headChip("النوع", type, tint)
                headChip("التردد", band, tint)
                headChip("الخلية", cell, .white)
                headChip("القناة", channel, .white)
                headChip("عرض الموجة", bw.isEmpty ? "" : "\(bw)MHz", Theme.accent)
            }
            Divider().overlay(Color.white.opacity(0.14))
            HStack {
                Text(secondary ? "SECONDARY" : "PRIMARY")
                    .font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.green)
                    .padding(.horizontal, 8).frame(height: 18)
                    .overlay(Capsule().stroke(Theme.green.opacity(0.7)))
                Spacer(minLength: 0)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)],
                      spacing: 7) {
                metric("قوة الإشارة", rsrp, "rsrp", "dBm", isNR)
                metric("التشويش", sinr, "sinr", "dB", isNR)
                metric("الاستقبال", rssi, "rssi", "dBm", isNR)
                metric("الجودة", rsrq, "rsrq", "dB", isNR)
            }
            Group {
                HStack(spacing: 6) {
                    footerCell("قوة الإشارة", quality(rsrp), Theme.orange)
                    footerCell("الاتجاه", "\(trend >= 0 ? "يتحسن" : "تضعف") \(String(format: "%+.0f", trend)) dB",
                               trend >= 0 ? Theme.green : Theme.orange)
                    footerCell("أفضل قوة الإشارة", best.map { "\(fmt($0)) dBm" } ?? "—", Theme.orange)
                    footerCell("التغير", "\(String(format: "%.0f", trend)) dB", .white)
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(Theme.card2.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.10)))
            }
        }
        .padding(8)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(tint.opacity(0.55), lineWidth: 1.2))
    }
    private func quality(_ v: Double?) -> String {
        guard let v else { return "—" }
        return v > -85 ? "ممتازة" : (v > -95 ? "جيدة" : (v > -105 ? "ضعيفة" : "سيئة"))
    }
    private func footerCell(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 1) {
            Text(label).font(.system(size: 9)).foregroundStyle(.gray).lineLimit(1).minimumScaleFactor(0.7)
            Text(value).font(.system(size: 11, weight: .bold)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity)
    }
    private func metric(_ label: String, _ v: Double?, _ field: String,
                        _ unit: String, _ isNR: Bool) -> some View {
        let window = vm.samples(lastSeconds: duration).compactMap { sample -> Double? in
            switch (field, isNR) {
            case ("rsrp", true): return sample.signal.nrRsrp
            case ("rsrp", false): return sample.signal.rsrp
            case ("sinr", true): return sample.signal.nrSinr
            case ("sinr", false): return sample.signal.sinr
            case ("rsrq", true): return sample.signal.nrRsrq
            case ("rsrq", false): return sample.signal.rsrq
            case (_, true): return sample.signal.nrRssi ?? sample.signal.rssi
            default: return sample.signal.rssi
            }
        }
        let color = Theme.metricColor(field, v)
        return VStack(spacing: 2) {
            HStack(alignment: .top) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(fmt(v)).font(.system(size: 34, weight: .bold)).foregroundStyle(color)
                    Text(unit).font(.system(size: 9)).foregroundStyle(.gray)
                }
                Spacer(minLength: 0)
                Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(color)
            }
            Sparkline(values: window, color: color).frame(height: 52)
            HStack {
                Text("الآن").font(.system(size: 9)).foregroundStyle(.gray)
                Spacer()
                Text("-\(duration)s").font(.system(size: 9)).foregroundStyle(.gray)
            }
        }
        .padding(10)
        .background(Theme.card2.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.75), lineWidth: 1.3))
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


/// قياس السرعة ينفتح داخل الرئيسية مثل الأصلي
struct SpeedPanelView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var ping: Double?; @State private var down = 0.0; @State private var up = 0.0
    @State private var running = false
    @State private var server = "الألعاب"
    @State private var automatic = true
    var body: some View {
        Card {
            VStack(spacing: 8) {
                HStack(spacing: 0) {
                    metric("PING", ping.map { String(format: "%.0f", $0) } ?? "0", Theme.yellow)
                    Divider().frame(height: 44)
                    metric("DOWNLOAD", String(format: "%.0f", down), Theme.cyan)
                    Divider().frame(height: 44)
                    metric("UPLOAD", String(format: "%.0f", up), Theme.purple)
                }
                .padding(.vertical, 10)
                .background(Color(red: 0.055, green: 0.09, blue: 0.16))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                HStack(spacing: 8) {
                    Image(systemName: "square.grid.2x2.fill").foregroundStyle(Theme.accent)
                    Text("اختر السيرفر").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11))
                        Text("Games loaded").font(.system(size: 11, weight: .bold))
                    }.foregroundStyle(Theme.yellow)
                        .padding(.horizontal, 10).frame(height: 26)
                        .background(Theme.yellow.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.yellow.opacity(0.55)))
                }
                HStack(spacing: 7) {
                    Button { Task { await measure() } } label: {
                        Image(systemName: "play.fill").font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Theme.green).frame(width: 52, height: 44)
                            .background(Theme.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.green.opacity(0.6)))
                    }.buttonStyle(.plain).disabled(running)
                    Button { running = false } label: {
                        Image(systemName: "stop.fill").font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.red).frame(width: 52, height: 44)
                            .background(Theme.red.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.red.opacity(0.6)))
                    }.buttonStyle(.plain)
                    choice("مخصص", server == "مخصص") { server = "مخصص" }
                    choice("الألعاب", server == "الألعاب") { server = "الألعاب" }
                    choice("عالمي", server == "عالمي") { server = "عالمي" }
                }
                HStack(spacing: 7) {
                    choice("مخصص", !automatic) { automatic = false }
                    choice("تلقائي", automatic) { automatic = true }
                }
                HStack(spacing: 7) {
                    action("بنق", "gauge.with.needle") { Task { await measure() } }
                    action("تحميل", "arrow.down.to.line") { Task { await measure() } }
                    action("تحديث", "arrow.up.to.line") { Task { await measure() } }
                }
            }
        }
    }
    private func metric(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 5) {
            Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(color)
            Text(value).font(.system(size: 17)).foregroundStyle(.white)
        }.frame(maxWidth: .infinity)
    }
    private func choice(_ title: String, _ selected: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title).font(.system(size: 12, weight: .semibold))
                .foregroundStyle(selected ? .white : .gray)
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(selected ? Theme.accent.opacity(0.10) : Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Theme.accent : Color.white.opacity(0.10)))
        }.buttonStyle(.plain)
    }
    private func action(_ title: String, _ icon: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 16, weight: .bold))
                Text(title).font(.system(size: 11, weight: .semibold))
            }.foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 58)
                .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 13))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.10)))
        }.buttonStyle(.plain).disabled(running)
    }
    private func measure() async {
        running = true
        ping = await NetTools.pingAverage(url: "https://www.cloudflare.com")
        down = await NetTools.downloadSpeed()
        up = await NetTools.uploadSpeed()
        vm.speedHistory.insert(SpeedResult(pingMs: ping ?? 0, downloadMbps: down, uploadMbps: up), at: 0)
        vm.persist(); running = false
    }
}

struct SpeedView: View {
    @EnvironmentObject var vm: RouterViewModel
    @State private var ping: Double?; @State private var down = 0.0; @State private var up = 0.0
    @State private var running = false
    @State private var serverPings: [(String, Double?)] = []
    var body: some View {
        AppScreen(title: "سرعة وبنق", subtitle: "SPEED TEST") {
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
                        AppButton(title: running ? "جارٍ القياس…" : "ابدأ القياس الحقيقي",
                                  icon: "gauge.with.needle", color: Theme.green,
                                  enabled: !running) { Task { await measure() } }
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
        }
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

// MARK: - تحسين بضغطة وحدة
private struct OneClickSnapshot: Codable {
    var lte: [Int] = []; var nr: [Int] = []; var mode: String = "00"
    var dnsManual: Bool = false; var dnsPrimary: String = ""; var dnsSecondary: String = ""
    var cellKnown: Bool = false; var cellLocked: Bool = false
    var cellFreq: String = ""; var cellBand: String = ""; var cellId: String = ""; var cellIsNR: Bool = false
    var touchedDNS: Bool = false; var touchedBands: Bool = false; var touchedCell: Bool = false
    var savedAt: Date = Date()
}
private struct OneClickMeasurement {
    var ping: Double; var down: Double; var up: Double; var signal: Int
    var summary: String {
        "بنق \(String(format: "%.0f", ping))ms • تنزيل \(String(format: "%.1f", down)) • رفع \(String(format: "%.1f", up)) Mbps • إشارة \(signal)/100"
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
    // تحسين بضغطة وحدة: أهداف يحددها فراس وتُحفظ
    @AppStorage("oneClickTargetDown") private var targetDownText = "100"
    @AppStorage("oneClickTargetUp") private var targetUpText = "20"
    @AppStorage("oneClickTargetPing") private var targetPingText = "50"
    @AppStorage("oneClickMaxIPAttempts") private var maxIPAttempts = 3
    @AppStorage("oneClickIncludeIP") private var includeIP = true
    @AppStorage("oneClickIncludeDNS") private var includeDNS = true
    @AppStorage("oneClickIncludeBands") private var includeBands = true
    @AppStorage("oneClickIncludeCell") private var includeCell = true
    @AppStorage("oneClickSnapshot") private var snapshotText = ""
    @State private var oneClickRunning = false
    @State private var stopOneClick = false
    @State private var oneClickLog: [String] = []
    @State private var oneClickStatus = "جاهز"
    private var savedSnapshot: OneClickSnapshot? {
        guard let data = snapshotText.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(OneClickSnapshot.self, from: data)
    }
    private let combos: [(String, Set<BandOption>, Set<BandOption>)] = [
        ("N78P(5G)", [], [BandOption(number: 78, isNR: true)]),
        ("N77P+N78S(5G)", [], [BandOption(number: 77, isNR: true), BandOption(number: 78, isNR: true)]),
        ("B3P+N78S", [BandOption(number: 3, isNR: false)], [BandOption(number: 78, isNR: true)]),
        ("B1P+B3S+N78S", [BandOption(number: 1, isNR: false), BandOption(number: 3, isNR: false)], [BandOption(number: 78, isNR: true)]),
        ("الكل (تلقائي)", [], [])
    ]
    var body: some View {
        AppScreen(title: "التحسين الذكي", subtitle: "NETWORK OPTIMIZER") {
                oneClickCard
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("محسّن الشبكة").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        Text("الوضع").font(.system(size: 11)).foregroundStyle(.gray)
                        AppSegmented(options: [("تلقائي", true), ("يدوي", false)],
                                     selection: $auto)
                        Text("العمق").font(.system(size: 11)).foregroundStyle(.gray)
                        AppSegmented(options: [("سريع", "سريع"), ("متوسط", "متوسط"),
                                               ("عميق", "عميق")],
                                     selection: $depth, color: Theme.cyan)
                        Text("اختر السيرفر").font(.system(size: 11)).foregroundStyle(.gray)
                        AppSegmented(options: [("عالمي", "عالمي"), ("ألعاب", "ألعاب"),
                                               ("مخصص", "مخصص")],
                                     selection: $server, color: Theme.purple)
                        if server == "مخصص" {
                            AppField(label: "رابط السيرفر المخصص",
                                     placeholder: "https://example.com",
                                     text: $customServer, neverCapitalize: true)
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
                        HStack(spacing: 8) {
                            AppButton(title: running ? "جارٍ الاختبار…" : "Start Test",
                                      icon: "play.fill", color: Theme.green,
                                      enabled: !running && !oneClickRunning && vm.connected) {
                                Task { await optimize() }
                            }
                            AppButton(title: "Stop Test", icon: "stop.fill",
                                      color: Theme.red, filled: false,
                                      enabled: running) { running = false }
                        }
                        HStack(spacing: 6) {
                            Circle().fill(running ? Theme.orange : Theme.green)
                                .frame(width: 8, height: 8)
                            Text(running ? "Running" : "Ready")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(running ? Theme.orange : Theme.green)
                            Spacer(minLength: 0)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(log, id: \.self) { line in Text(line).font(.caption).foregroundStyle(.white) }
                        if log.isEmpty { Text("لا نتائج بعد.").font(.caption).foregroundStyle(.gray) }
                    }
                }
        }
    }
    // MARK: واجهة الضغطة الوحدة
    private var oneClickCard: some View {
        Card(border: Theme.green.opacity(0.45)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("تحسين بضغطة وحدة").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                        Text("IP + DNS + ترددات + خلية حتى هدفك").font(.system(size: 11)).foregroundStyle(.gray)
                    }
                    Spacer(minLength: 0)
                    Text(oneClickRunning ? "يعمل" : oneClickStatus)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(oneClickRunning ? Theme.orange : Theme.green)
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    AppField(label: "هدف التنزيل Mbps", placeholder: "100", text: $targetDownText, keyboard: .decimalPad)
                    AppField(label: "هدف الرفع Mbps", placeholder: "20", text: $targetUpText, keyboard: .decimalPad)
                    AppField(label: "أعلى بنق ms", placeholder: "50", text: $targetPingText, keyboard: .decimalPad)
                }
                Text("أقصى محاولات تغيير IP").font(.system(size: 11)).foregroundStyle(.gray)
                AppSegmented(options: [("1", 1), ("2", 2), ("3", 3), ("4", 4), ("5", 5)],
                             selection: $maxIPAttempts, color: Theme.green)
                AppToggleRow(title: "تغيير IP", subtitle: "يعيد اتصال المودم ويتحقق من العنوان الجديد", isOn: $includeIP)
                AppToggleRow(title: "اختيار DNS", subtitle: "يقيس المزودين ويطبق الأسرع فعلياً", isOn: $includeDNS, color: Theme.purple)
                AppToggleRow(title: "ضبط الترددات", subtitle: "يجرب تركيبات 4G/5G ويبقي الأفضل", isOn: $includeBands, color: Theme.cyan)
                AppToggleRow(title: "ضبط الخلية", subtitle: "يجرب أقوى الخلايا المجاورة ويقفل الأفضل", isOn: $includeCell, color: Theme.orange)
                if savedSnapshot != nil && !oneClickRunning {
                    Text("عندك إعدادات أصلية محفوظة من آخر تشغيل. ارجع لها أو اعتمد الحالي قبل تشغيل جديد.")
                        .font(.caption).foregroundStyle(Theme.orange)
                }
                HStack(spacing: 8) {
                    AppButton(title: oneClickRunning ? "جارٍ التحسين…" : "ابدأ بضغطة وحدة",
                              icon: "bolt.fill", color: Theme.green,
                              enabled: !oneClickRunning && !running && vm.connected && savedSnapshot == nil) {
                        Task { await runOneClick() }
                    }
                    AppButton(title: "إيقاف ورجوع", icon: "stop.fill", color: Theme.red,
                              filled: false, enabled: oneClickRunning && !stopOneClick) {
                        stopOneClick = true
                        oneClickStatus = "يوقف بأمان…"
                        oneClickLog.append("طلبت الإيقاف: أكمل الخطوة الحالية بأمان ثم أرجع للأصلي.")
                    }
                }
                HStack(spacing: 8) {
                    AppButton(title: "رجوع للإعدادات الأصلية", icon: "arrow.uturn.backward",
                              color: Theme.cyan, filled: false,
                              enabled: !oneClickRunning && vm.connected && savedSnapshot != nil) {
                        Task { await rollbackOneClick() }
                    }
                    AppButton(title: "اعتماد الحالي", icon: "checkmark",
                              color: Theme.purple, filled: false,
                              enabled: !oneClickRunning && savedSnapshot != nil) {
                        snapshotText = ""; oneClickStatus = "اعتُمد الحالي"
                        oneClickLog.append("اعتُمدت الإعدادات الحالية ومُسحت نسخة الرجوع.")
                    }
                }
                Text("قد ينقطع النت لحظات مع كل تغيير IP أو خلية. صفر في أي هدف يعني تجاهله.")
                    .font(.caption2).foregroundStyle(.gray)
                if !oneClickLog.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(oneClickLog.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.caption).foregroundStyle(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }.padding(10).background(Theme.card2.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private func targetValue(_ text: String) -> Double {
        Double(text.replacingOccurrences(of: "٫", with: ".")
            .replacingOccurrences(of: ",", with: ".")) ?? 0
    }
    private var targets: (down: Double, up: Double, ping: Double) {
        (max(0, targetValue(targetDownText)), max(0, targetValue(targetUpText)),
         max(0, targetValue(targetPingText)))
    }
    private func meets(_ m: OneClickMeasurement) -> Bool {
        let t = targets
        return (t.down == 0 || m.down >= t.down)
            && (t.up == 0 || m.up >= t.up)
            && (t.ping == 0 || m.ping <= t.ping)
    }
    private func score(_ m: OneClickMeasurement) -> Double {
        let t = targets
        var value = Double(m.signal) / 100 * 0.2
        if t.down > 0 { value += min(1.2, m.down / t.down) }
        if t.up > 0 { value += min(1.2, m.up / t.up) }
        if t.ping > 0 { value += min(1.2, t.ping / max(m.ping, 1)) }
        return value
    }
    private func waitOneClick(_ seconds: Int) async -> Bool {
        for _ in 0..<seconds {
            if stopOneClick { return false }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return !stopOneClick
    }
    private func measureOneClick(_ label: String) async -> OneClickMeasurement {
        oneClickLog.append("\(label): أقيس البنق والسرعة…")
        let ping = await NetTools.pingAverage(url: "https://www.cloudflare.com", count: 3) ?? 9999
        let down = await NetTools.downloadSpeed(bytes: 5_000_000)
        let up = await NetTools.uploadSpeed(bytes: 1_000_000)
        var signalScore = vm.signal.score
        if let signal = try? await vm.client.signal() {
            vm.signal = signal; signalScore = signal.score
        }
        let result = OneClickMeasurement(ping: ping, down: down, up: up, signal: signalScore)
        oneClickLog.append("• \(result.summary)\(meets(result) ? " ✓ وصلت لهدفك" : "")")
        return result
    }
    private func restoreDNS(_ state: DNSState) async throws {
        let applied = try await vm.client.setDNS(primary: state.manual ? state.primary : "",
                                                 secondary: state.manual ? state.secondary : "")
        vm.dnsPrimary = applied.primary; vm.dnsSecondary = applied.secondary
    }
    private func restoreCell(_ snapshot: OneClickSnapshot) async throws {
        if snapshot.cellKnown && snapshot.cellLocked {
            try await vm.client.lockCell(freq: snapshot.cellFreq, band: snapshot.cellBand,
                                         cellId: snapshot.cellId, isNR: snapshot.cellIsNR)
        } else {
            try await vm.client.unlockCell()
        }
    }
    private func restoreSnapshot(_ snapshot: OneClickSnapshot) async throws {
        if snapshot.touchedCell { try await restoreCell(snapshot) }
        if snapshot.touchedBands {
            let lte = Set(snapshot.lte.map { BandOption(number: $0, isNR: false) })
            let nr = Set(snapshot.nr.map { BandOption(number: $0, isNR: true) })
            try await vm.client.setBands(lte: lte, nr: nr, mode: .auto)
            if let mode = NetworkMode(rawValue: snapshot.mode) {
                try await vm.client.setNetworkMode(mode)
            }
            vm.selectedLTE = lte; vm.selectedNR = nr; vm.persist()
        }
        if snapshot.touchedDNS {
            try await restoreDNS(DNSState(manual: snapshot.dnsManual,
                                          primary: snapshot.dnsPrimary,
                                          secondary: snapshot.dnsSecondary))
        }
    }
    private func tuneDNS(current: OneClickMeasurement) async throws -> OneClickMeasurement {
        oneClickLog.append("أقيس مزودي DNS وأختار الأسرع…")
        var fastest: (name: String, primary: String, secondary: String, ping: Double)?
        for preset in NetTools.dnsPresets {
            if stopOneClick { return current }
            if let ping = await NetTools.dnsPingAverage(ip: preset.primary, count: 2),
               fastest == nil || ping < fastest!.ping {
                fastest = (preset.name, preset.primary, preset.secondary, ping)
            }
        }
        guard let fastest else {
            oneClickLog.append("• ما رد أي مزود DNS، أبقي الحالي.")
            return current
        }
        let previous = try await vm.client.dnsState()
        if previous.manual && previous.primary == fastest.primary {
            oneClickLog.append("• DNS الحالي \(fastest.name) وهو الأسرع (\(String(format: "%.0f", fastest.ping))ms).")
            return current
        }
        oneClickLog.append("أطبق DNS \(fastest.name) (\(String(format: "%.0f", fastest.ping))ms)…")
        let applied = try await vm.client.setDNS(primary: fastest.primary, secondary: fastest.secondary)
        vm.dnsPrimary = applied.primary; vm.dnsSecondary = applied.secondary
        guard await waitOneClick(3) else { return current }
        let measured = await measureOneClick("بعد DNS")
        if score(measured) + 0.03 >= score(current) {
            oneClickLog.append("• ثبتّ DNS \(fastest.name).")
            return measured
        }
        oneClickLog.append("• DNS الجديد ما حسّن، أرجع للسابق.")
        try await restoreDNS(previous)
        return current
    }
    private func tuneBands(current: OneClickMeasurement,
                           snapshot: OneClickSnapshot) async throws -> OneClickMeasurement {
        oneClickLog.append("أجرب تركيبات الترددات…")
        var best = current
        var bestCombo: (String, Set<BandOption>, Set<BandOption>)?
        var lastComboName = ""
        for combo in combos where combo.0 != "الكل (تلقائي)" {
            if stopOneClick { break }
            if !vm.supportedLTE.isEmpty && !combo.1.isSubset(of: Set(vm.supportedLTE)) { continue }
            if !vm.supportedNR.isEmpty && !combo.2.isSubset(of: Set(vm.supportedNR)) { continue }
            oneClickLog.append("تجربة ترددات: \(combo.0)…")
            do {
                try await vm.client.setBands(lte: combo.1, nr: combo.2, mode: .auto)
                lastComboName = combo.0
            } catch {
                oneClickLog.append("• \(combo.0) فشلت: \(error.localizedDescription)")
                continue
            }
            guard await waitOneClick(6) else { break }
            let measured = await measureOneClick(combo.0)
            if score(measured) > score(best) { best = measured; bestCombo = combo }
            if meets(measured) { break }
        }
        if stopOneClick {
            try? await restoreSnapshot(OneClickSnapshot(
                lte: snapshot.lte, nr: snapshot.nr, mode: snapshot.mode, touchedBands: true))
            return current
        }
        if let bestCombo, score(best) > score(current) + 0.03 {
            if lastComboName != bestCombo.0 {
                try await vm.client.setBands(lte: bestCombo.1, nr: bestCombo.2, mode: .auto)
                _ = await waitOneClick(4)
            }
            vm.selectedLTE = bestCombo.1; vm.selectedNR = bestCombo.2; vm.persist()
            rememberedBest = bestCombo.0
            oneClickLog.append("• ثبتّ أفضل ترددات: \(bestCombo.0).")
            return best
        }
        oneClickLog.append("• الترددات ما حسّنت، أرجع للأصلية.")
        try await restoreSnapshot(OneClickSnapshot(
            lte: snapshot.lte, nr: snapshot.nr, mode: snapshot.mode, touchedBands: true))
        return current
    }
    private func tuneCell(current: OneClickMeasurement,
                          snapshot: OneClickSnapshot) async throws -> OneClickMeasurement {
        oneClickLog.append("أفحص الخلايا المجاورة وأجرب الأقوى…")
        let cells = (try? await vm.client.neighborCells()) ?? []
        var seen = Set<String>()
        let candidates = cells.sorted {
            (($0.rsrp ?? -140) + ($0.sinr ?? -10) * 2) > (($1.rsrp ?? -140) + ($1.sinr ?? -10) * 2)
        }.filter { cell in
            let key = "\(cell.earfcn)-\(cell.pci)-\(cell.type)"
            return !cell.earfcn.isEmpty && !cell.pci.isEmpty
                && !cell.band.filter(\.isNumber).isEmpty && seen.insert(key).inserted
        }.prefix(3)
        if candidates.isEmpty {
            oneClickLog.append("• ما ظهرت خلايا صالحة للقفل، أبقي الحالية.")
            return current
        }
        var best = current
        var bestCell: CellInfo?
        var lastKey = ""
        for cell in candidates {
            if stopOneClick { break }
            let isNR = cell.type == "5G"
            oneClickLog.append("تجربة خلية \(cell.band) • PCI \(cell.pci)…")
            do {
                try await vm.client.lockCell(freq: cell.earfcn,
                                             band: cell.band.filter(\.isNumber),
                                             cellId: cell.pci, isNR: isNR)
                lastKey = "\(cell.earfcn)-\(cell.pci)-\(cell.type)"
            } catch {
                oneClickLog.append("• قفل الخلية فشل: \(error.localizedDescription)")
                continue
            }
            guard await waitOneClick(6) else { break }
            let measured = await measureOneClick("خلية \(cell.band) PCI \(cell.pci)")
            if score(measured) > score(best) { best = measured; bestCell = cell }
            if meets(measured) { break }
        }
        if stopOneClick {
            try? await restoreCell(snapshot)
            return current
        }
        if let bestCell, score(best) > score(current) + 0.03 {
            let key = "\(bestCell.earfcn)-\(bestCell.pci)-\(bestCell.type)"
            if lastKey != key {
                try await vm.client.lockCell(freq: bestCell.earfcn,
                                             band: bestCell.band.filter(\.isNumber),
                                             cellId: bestCell.pci, isNR: bestCell.type == "5G")
                _ = await waitOneClick(4)
            }
            vm.saveCellLock(SavedCellLock(freq: bestCell.earfcn,
                                          band: bestCell.band.filter(\.isNumber),
                                          cellId: bestCell.pci, isNR: bestCell.type == "5G"))
            oneClickLog.append("• ثبتّ أفضل خلية: \(bestCell.band) • PCI \(bestCell.pci).")
            return best
        }
        oneClickLog.append("• قفل الخلية ما حسّن، أرجع لوضعها الأصلي.")
        try await restoreCell(snapshot)
        return current
    }
    @MainActor
    private func runOneClick() async {
        let t = targets
        guard vm.connected, !oneClickRunning, savedSnapshot == nil else { return }
        guard t.down > 0 || t.up > 0 || t.ping > 0 else {
            oneClickStatus = "حدد هدفاً"
            oneClickLog = ["حدد هدف تنزيل أو رفع أو بنق واحداً على الأقل."]
            return
        }
        oneClickRunning = true; stopOneClick = false; oneClickLog = []
        oneClickStatus = "يعمل"
        vm.suspendPolling()
        defer {
            oneClickRunning = false
            vm.resumePolling()
        }
        var snapshot = OneClickSnapshot(touchedDNS: includeDNS,
                                       touchedBands: includeBands,
                                       touchedCell: includeCell)
        do {
            let bands = try await vm.client.currentBands()
            snapshot.lte = bands.lte.map(\.number); snapshot.nr = bands.nr.map(\.number)
            snapshot.mode = bands.mode
            if includeDNS {
                let dns = try await vm.client.dnsState()
                snapshot.dnsManual = dns.manual
                snapshot.dnsPrimary = dns.primary; snapshot.dnsSecondary = dns.secondary
            }
            if includeCell, let cell = await vm.client.cellLockState() {
                snapshot.cellKnown = true; snapshot.cellLocked = cell.locked
                snapshot.cellFreq = cell.freq; snapshot.cellBand = cell.band
                snapshot.cellId = cell.cellId; snapshot.cellIsNR = cell.isNR
            }
            if let data = try? JSONEncoder().encode(snapshot),
               let text = String(data: data, encoding: .utf8) { snapshotText = text }
            oneClickLog.append("حفظت إعداداتك الأصلية للرجوع لها أي وقت.")
            var current = await measureOneClick("القياس الحالي")
            if meets(current) {
                snapshotText = ""
                oneClickStatus = "هدفك محقق"
                oneClickLog.append("هدفك محقق أصلاً، ما غيّرت شي.")
                vm.showToast("هدفك محقق أصلاً")
                return
            }
            if includeDNS && !stopOneClick { current = try await tuneDNS(current: current) }
            if !meets(current) && includeBands && !stopOneClick {
                current = try await tuneBands(current: current, snapshot: snapshot)
            }
            if !meets(current) && includeCell && !stopOneClick {
                current = try await tuneCell(current: current, snapshot: snapshot)
            }
            var bestAttempt = current
            if !meets(current) && includeIP {
                for attempt in 1...max(1, maxIPAttempts) {
                    if stopOneClick { break }
                    oneClickLog.append("محاولة تغيير IP \(attempt) من \(maxIPAttempts)…")
                    let result = try await vm.client.changeIP { phase in
                        Task { @MainActor in vm.statusMessage = phase }
                    }
                    vm.info.wanIP = result.new
                    oneClickLog.append(result.changed
                        ? "• تغيّر IP المودم إلى \(result.new)."
                        : "• رجع نفس IP: \(result.new).")
                    guard await waitOneClick(8) else { break }
                    current = await measureOneClick("بعد IP \(attempt)")
                    if score(current) > score(bestAttempt) { bestAttempt = current }
                    if meets(current) { break }
                    if includeDNS && attempt < maxIPAttempts && !stopOneClick {
                        current = try await tuneDNS(current: current)
                        if score(current) > score(bestAttempt) { bestAttempt = current }
                        if meets(current) { break }
                    }
                }
            }
            if stopOneClick {
                oneClickLog.append("أرجع DNS والترددات والخلية للأصلية…")
                try await restoreSnapshot(snapshot)
                snapshotText = ""
                oneClickStatus = "أُوقف ورجع"
                oneClickLog.append("تم الإيقاف والرجوع. IP الجديد إن تغيّر يبقى، لأنه ما يرجع بالضبط.")
                vm.showToast("أُوقف التحسين ورجعنا للأصلي")
                return
            }
            if meets(current) {
                oneClickStatus = "وصلت لهدفك"
                oneClickLog.append("وصلت لهدفك وثبتّ الإعدادات. زر الرجوع باقي إن بغيت الأصلية.")
                vm.showToast("وصلت لهدفك")
            } else {
                oneClickStatus = "انتهت المحاولات"
                oneClickLog.append("انتهت المحاولات بدون الوصول الكامل للهدف. أفضل قياس: \(bestAttempt.summary)")
                oneClickLog.append("أبقيت أفضل إعدادات وجدتها، وزر الرجوع للأصلية باقي.")
                vm.showToast("انتهت المحاولات، أبقيت الأفضل")
            }
            await vm.refreshSignal()
        } catch {
            oneClickLog.append("صار خطأ: \(error.localizedDescription)")
            do {
                try await restoreSnapshot(snapshot)
                snapshotText = ""
                oneClickStatus = "رجعنا للأصلي"
                oneClickLog.append("رجعت للإعدادات الأصلية بعد الخطأ.")
            } catch {
                oneClickStatus = "الرجوع يحتاج محاولة"
                oneClickLog.append("ما اكتمل الرجوع التلقائي: \(error.localizedDescription) — نسخة الأصلية محفوظة، جرّب زر الرجوع.")
            }
            vm.showToast(oneClickStatus)
        }
    }
    @MainActor
    private func rollbackOneClick() async {
        guard let snapshot = savedSnapshot, vm.connected, !oneClickRunning else { return }
        oneClickRunning = true; stopOneClick = false; oneClickStatus = "يرجع"
        vm.suspendPolling()
        defer {
            oneClickRunning = false
            vm.resumePolling()
        }
        do {
            try await restoreSnapshot(snapshot)
            snapshotText = ""
            oneClickStatus = "رجعنا للأصلي"
            oneClickLog.append("رجعت DNS والترددات والخلية للإعدادات الأصلية.")
            vm.showToast("رجعنا للإعدادات الأصلية")
            await vm.refreshSignal()
        } catch {
            oneClickStatus = "فشل الرجوع"
            oneClickLog.append("فشل الرجوع: \(error.localizedDescription) — النسخة باقية للمحاولة مرة ثانية.")
            vm.showToast(oneClickStatus)
        }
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
        ("الرسائل SMS", "اقرأ وارد الشريحة وأرسل منها واحذف بزر سلة المهملات."),
        ("التحسين الذكي", "ضغطة وحدة: حدد سرعة التنزيل والرفع وأعلى بنق وعدد محاولات IP، وسيجرب DNS والترددات والخلية وتغيير IP حتى يصل لهدفك أو تنتهي المحاولات. الإيقاف يرجع للإعدادات الأصلية، وزر الرجوع يبقى متاحاً بعد الانتهاء."),
        ("حظر المواقع والتحكم الأسري", "تُطبق على المودم نفسه من قسم التحكم المتقدم."),
        ("إعادة التشغيل", "الخدمات ثم إعادة تشغيل. ينقطع الاتصال دقيقة تقريباً.")
    ]
    var filtered: [(String, String)] {
        query.isEmpty ? guides : guides.filter { $0.0.contains(query) || $0.1.contains(query) }
    }
    var body: some View {
        AppScreen(title: "الشروحات", subtitle: "GUIDES") {
            AppSearchField(text: $query, placeholder: "ابحث في الشروحات")
            AppSection(title: "شروحات الاستخدام", icon: "book.fill", color: Theme.purple) {
                if filtered.isEmpty {
                    EmptyLine(text: "لا نتائج مطابقة لبحثك.")
                }
                ForEach(filtered, id: \.0) { guide in
                    AppDisclosure(title: guide.0) {
                        Text(guide.1).font(.system(size: 12)).foregroundStyle(.gray)
                    }
                }
            }
        }
    }
}

struct SettingsView: View {
    var showBack: Bool = false
    @EnvironmentObject var vm: RouterViewModel
    @State private var showAdd = false
    @State private var editing: RouterDevice?
    @State private var showSupport = false
    var body: some View {
        NavigationStack {
            AppScreen(title: "الإعدادات", subtitle: "SETTINGS", showBack: showBack) {
                    displayModes
                    savedDevices
                    generalCard
                    supportCard
                    aboutCard
            }
            .overlay { if showAdd { DeviceDialogView { showAdd = false } } }
            .overlay {
                if let device = editing {
                    DeviceDialogView(editing: device) { editing = nil }
                }
            }
            .overlay {
                if showSupport {
                    AppDialog(title: "الدعم الفني عبر واتساب",
                              message: "لا يوجد رقم دعم مضبوط في نسختك الشخصية.",
                              icon: "message.fill", color: Theme.green,
                              confirmTitle: "حسناً", confirmColor: Theme.green,
                              onConfirm: { showSupport = false },
                              onCancel: { showSupport = false })
                }
            }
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
                        HStack(spacing: 8) {
                            deviceAction("arrow.right.to.line", Theme.green) {
                                vm.selected = device
                                Task { await vm.connect() }
                            }
                            deviceAction("pencil", Theme.accent) { editing = device }
                            deviceAction("trash", Theme.red) { vm.removeDevice(device) }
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

    private func deviceAction(_ icon: String, _ color: Color,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity).frame(height: 38)
                .background(color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(color.opacity(0.42)))
        }.buttonStyle(.plain)
    }

    private var generalCard: some View {
        Card {
            VStack(spacing: 0) {
                HStack {
                    AppToggle(isOn: Binding(get: { vm.autoConnect },
                                            set: { vm.autoConnect = $0; vm.persist() }),
                              color: Theme.green)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("الاتصال بالجهاز الافتراضي تلقائياً").foregroundStyle(.white).bold()
                        Text("AUTO CONNECT").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "laptopcomputer.and.iphone").foregroundStyle(Theme.green)
                }.frame(minHeight: 62)
                Divider().background(Color.white.opacity(0.2))
                HStack {
                    Text("ثانية").font(.system(size: 11)).foregroundStyle(.gray)
                    AppStepper(value: Binding(
                        get: { vm.refreshSeconds },
                        set: { vm.refreshSeconds = $0; vm.persist(); if vm.connected { vm.startPolling() } }),
                        range: 1...15)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("مدة التحديث").foregroundStyle(.white).bold()
                        Text("REFRESH INTERVAL").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "arrow.clockwise").foregroundStyle(Theme.accent)
                }.frame(minHeight: 62)
                Divider().background(Color.white.opacity(0.2))
                HStack {
                    AppSegmented(options: [("العربية", "العربية"), ("English", "English")],
                                 selection: Binding(get: { vm.language },
                                                    set: { vm.language = $0; vm.persist() }),
                                 color: Theme.accent)
                        .frame(width: 180)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("اللغة").foregroundStyle(.white).bold()
                        Text("LANGUAGE").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "globe").foregroundStyle(Theme.accent)
                }.frame(minHeight: 62)
                Divider().background(Color.white.opacity(0.2))
                HStack {
                    AppSegmented(options: [("غامق", "غامق"), ("فاتح", "فاتح")],
                                 selection: Binding(get: { vm.themeName },
                                                    set: { vm.themeName = $0; vm.persist() }),
                                 color: Theme.purple)
                        .frame(width: 180)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("الثيم").foregroundStyle(.white).bold()
                        Text("APPEARANCE").font(.caption2).foregroundStyle(.gray)
                    }
                    Image(systemName: "paintpalette.fill").foregroundStyle(Theme.purple)
                }.frame(minHeight: 62)
            }
        }
    }

    private var supportCard: some View {
        Button { showSupport = true } label: {
            HStack {
                Spacer()
                Text("الدعم الفني عبر واتساب").bold().foregroundStyle(Theme.green)
                Image(systemName: "message.fill").font(.system(size: 20)).foregroundStyle(Theme.green)
                    .frame(width: 48, height: 48)
                    .background(Theme.green.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }.padding(14)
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
                    Text("مدير الراوتر - الإصدار 3.4").font(.caption).foregroundStyle(.gray)
                    Text("كل الميزات مفتوحة بدون اشتراك").font(.caption).foregroundStyle(Theme.green)
                }
                Image(systemName: "info.circle.fill").font(.system(size: 20)).foregroundStyle(.gray)
            }
        }
    }
}

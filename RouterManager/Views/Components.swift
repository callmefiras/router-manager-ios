import SwiftUI

enum Theme {
    static let bg = Color.black
    static let card = Color(red: 0.040, green: 0.063, blue: 0.094)
    static let card2 = Color(red: 0.071, green: 0.102, blue: 0.153)
    static let accent = Color(red: 0.35, green: 0.75, blue: 1.0)
    static let cyan = Color(red: 0.15, green: 0.85, blue: 0.90)
    static let purple = Color(red: 0.62, green: 0.45, blue: 1.0)
    static let green = Color(red: 0.25, green: 0.9, blue: 0.45)
    static let orange = Color(red: 1.0, green: 0.62, blue: 0.2)
    static let red = Color(red: 1.0, green: 0.35, blue: 0.4)
    static let yellow = Color(red: 1.0, green: 0.85, blue: 0.25)
    static func metricColor(_ field: String, _ v: Double?) -> Color {
        guard let v else { return .gray }
        switch field {
        case "rsrp": return v > -85 ? green : (v > -95 ? yellow : (v > -105 ? orange : red))
        case "sinr": return v >= 15 ? green : (v >= 10 ? yellow : (v >= 0 ? orange : red))
        case "rsrq": return v >= -10 ? green : (v >= -14 ? yellow : orange)
        default: return v >= -65 ? green : (v >= -85 ? orange : red)
        }
    }
}

struct Card<Content: View>: View {
    var border: Color = Color.white.opacity(0.08)
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(border, lineWidth: 1))
    }
}

struct GaugeView: View {
    var title: String; var value: Double?; var unit: String
    var minV: Double; var maxV: Double; var color: Color = Theme.green
    var body: some View {
        let fraction = value.map { min(1, max(0, ($0 - minV) / (maxV - minV))) } ?? 0
        VStack(spacing: 2) {
            Text(title).font(.system(size: 9)).foregroundStyle(.gray)
                .multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            ZStack {
                Circle().trim(from: 0, to: 0.75)
                    .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(135))
                Circle().trim(from: 0, to: 0.75 * fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(135))
                VStack(spacing: 0) {
                    Text(value.map { String(format: "%.0f", $0) } ?? "—")
                        .font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(color)
                    Text(unit).font(.system(size: 9)).foregroundStyle(.gray)
                }.offset(y: 3)
            }.frame(width: 54, height: 54)
        }
    }
}

struct RowItem: View {
    var title: String; var value: String
    var body: some View {
        HStack {
            Text(title).foregroundStyle(.gray)
            Spacer()
            Text(value.isEmpty ? "—" : value).foregroundStyle(.white).multilineTextAlignment(.trailing)
        }.font(.subheadline)
    }
}

struct ServiceTile: View {
    var icon: String; var title: String; var subtitle: String = ""
    var color: Color = Theme.accent
    var height: CGFloat = 112
    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 30, weight: .semibold)).foregroundStyle(color)
                .frame(height: 36)
            Text(title).font(.system(size: 13, weight: .bold)).foregroundStyle(color)
                .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.8)
            if !subtitle.isEmpty {
                Text(subtitle).font(.system(size: 9.5)).foregroundStyle(.gray)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
            }
        }.frame(maxWidth: .infinity, minHeight: height).padding(.horizontal, 6).padding(.vertical, 7)
            .background(color.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.42)))
    }
}

struct SectionTitle: View {
    var ar: String; var en: String; var icon: String = "globe"
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 19)).foregroundStyle(Theme.cyan)
                .frame(width: 42, height: 42).background(Theme.cyan.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 1) {
                Text(ar).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                Text(en).font(.system(size: 9.5)).foregroundStyle(.gray)
            }
            Spacer()
        }
    }
}

func formatRateSmall(_ bytesPerSecond: Double) -> String {
    let kbps = bytesPerSecond * 8 / 1000
    return kbps >= 1000 ? String(format: "%.1fMbps", kbps / 1000)
                        : String(format: "%.1fKbps", kbps)
}
func formatRate(_ bytesPerSecond: Double) -> String {
    String(format: "%.1f Mbps", bytesPerSecond * 8 / 1_000_000)
}
func formatBytes(_ bytes: Double) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
}
func fmt(_ v: Double?) -> String { v.map { String(format: "%.0f", $0) } ?? "—" }

/// خانة قابلة للإخفاء الشفاف في معاينة الإعدادات
struct Hideable<Content: View>: View {
    var field: String; var hidden: Set<String>; var editing: Bool
    var onTap: (String) -> Void
    @ViewBuilder var content: Content
    var body: some View {
        content
            .opacity(hidden.contains(field) ? 0.18 : 1)
            .onTapGesture { if editing { onTap(field) } }
    }
}

/// عرض الترددات النشطة بالطريقة المختارة (5 طرق) مع إخفاء الخانات
struct SignalDisplayView: View {
    var signal: SignalInfo
    var mode: DisplayMode
    var hidden: Set<String> = []
    var editing: Bool = false
    var onToggle: (String) -> Void = { _ in }
    var bothBands: Bool = false
    var hideSecondary: Bool = false
    var secondaryLTE: CellInfo? = nil
    var secondaryNR: CellInfo? = nil

    private var is5G: Bool { signal.nrRsrp != nil || !signal.nrBand.isEmpty }
    private var mainBand: String { is5G ? (signal.nrBand.isEmpty ? "N78" : signal.nrBand) : (signal.band.isEmpty ? "B3" : signal.band) }
    private var mainType: String { is5G ? "5G" : "4G" }
    private var mainBw: String { is5G ? signal.nrBw : signal.lteBw }
    private var mainChannel: String { is5G ? signal.nrEarfcn : signal.earfcn }
    private var mainCell: String { is5G ? signal.nrPci : signal.pci }
    private var rsrp: Double? { is5G ? (signal.nrRsrp ?? signal.rsrp) : signal.rsrp }
    private var sinr: Double? { is5G ? (signal.nrSinr ?? signal.sinr) : signal.sinr }
    private var rsrq: Double? { is5G ? (signal.nrRsrq ?? signal.rsrq) : signal.rsrq }
    private var rssi: Double? { is5G ? (signal.nrRssi ?? signal.rssi) : signal.rssi }

    var body: some View {
        switch mode {
        case .gauges: gauges
        case .coloredCards: colored
        case .primary: primary
        case .sideBySide: sideBySide
        case .table: table
        }
    }

    private func chip(_ field: String, _ label: String, _ value: String, _ color: Color) -> some View {
        Hideable(field: field, hidden: hidden, editing: editing, onTap: onToggle) {
            VStack(spacing: 2) {
                Text(label).font(.system(size: 9)).foregroundStyle(.gray).lineLimit(1)
                Text(value.isEmpty ? "—" : value).font(.system(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(color)
            }.frame(maxWidth: field == "type" ? 48 : .infinity).frame(height: 36)
                .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(0.5)))
        }
    }
    private var headerChips: some View {
        HStack(spacing: 6) {
            chip("type", "النوع", mainType, is5G ? Theme.purple : Theme.green)
            chip("band", "التردد", mainBand, is5G ? Theme.purple : Theme.green)
            chip("cell", "الخلية", mainCell, .white)
            chip("channel", "القناة", mainChannel, .white)
            chip("bw", "عرض الموجة", mainBw.isEmpty ? "—" : "\(mainBw)MHz", Theme.accent)
        }
    }
    private func metricTile(_ field: String, _ label: String, _ v: Double?) -> some View {
        Hideable(field: field, hidden: hidden, editing: editing, onTap: onToggle) {
            VStack(spacing: 2) {
                Text(label).font(.caption2).foregroundStyle(.gray)
                Text(fmt(v)).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.metricColor(field, v))
            }.frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.metricColor(field, v), lineWidth: 1.5))
        }
    }
    private var metricTiles: some View {
        HStack(spacing: 8) {
            metricTile("rsrp", "Rsrp قوة الإشارة", rsrp)
            metricTile("sinr", "Sinr التشويش", sinr)
            metricTile("rsrq", "Rsrq الجودة", rsrq)
            metricTile("rssi", "Rssi الاستقبال", rssi)
        }
    }
    private var secondaryRow: some View {
        Hideable(field: "secondary", hidden: hidden, editing: editing, onTap: onToggle) {
            HStack {
                Text("ثانوي").font(.caption.bold()).foregroundStyle(.gray)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .overlay(Capsule().stroke(Color.gray.opacity(0.5)))
                Spacer()
                Text(signal.secEarfcn.isEmpty ? "—" : signal.secEarfcn).foregroundStyle(.white)
                Spacer()
                Text(signal.secPci.isEmpty ? "—" : signal.secPci).foregroundStyle(.white)
                Spacer()
                Text(signal.secBand.isEmpty ? "—" : signal.secBand).foregroundStyle(Theme.green).bold()
            }.font(.subheadline).padding(10)
                .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
    private func bandCard(isNR: Bool) -> some View {
        let type = isNR ? "5G" : "4G"
        let band = isNR ? signal.nrBand : signal.band
        let bw = isNR ? signal.nrBw : signal.lteBw
        let cell = isNR ? signal.nrPci : signal.pci
        let channel = isNR ? signal.nrEarfcn : signal.earfcn
        let r1 = isNR ? signal.nrRsrp : signal.rsrp
        let r2 = isNR ? signal.nrSinr : signal.sinr
        let r3 = isNR ? signal.nrRsrq : signal.rsrq
        let r4 = isNR ? (signal.nrRssi ?? signal.rssi) : signal.rssi
        let fromSignal = isNR
            ? CellInfo(pci: signal.nrSecPci, earfcn: signal.nrSecEarfcn, band: signal.nrSecBand, bw: signal.nrSecBw, type: "5G", isSecondary: true)
            : CellInfo(pci: signal.secPci, earfcn: signal.secEarfcn, band: signal.secBand, bw: signal.secBw, type: "4G", isSecondary: true)
        let sec: CellInfo? = fromSignal.band.isEmpty ? (isNR ? secondaryNR : secondaryLTE) : fromSignal
        let tint = isNR ? Theme.purple : Theme.green
        return VStack(spacing: 7) {
            HStack(spacing: 6) {
                chip("type", "النوع", type, tint)
                chip("band", "التردد", band, tint)
                chip("cell", "الخلية", cell, .white)
                chip("channel", "القناة", channel, .white)
                chip("bw", "عرض الموجة", bw.isEmpty ? "—" : "\(bw)MHz", Theme.accent)
            }
            Divider().overlay(Color.white.opacity(0.15))
            HStack(spacing: 4) {
                Hideable(field: "rsrp", hidden: hidden, editing: editing, onTap: onToggle) {
                    GaugeView(title: "Rsrp\nقوة الإشارة", value: r1, unit: "dBm", minV: -120, maxV: -70, color: Theme.metricColor("rsrp", r1))
                }
                Hideable(field: "sinr", hidden: hidden, editing: editing, onTap: onToggle) {
                    GaugeView(title: "Sinr\nالتشويش", value: r2, unit: "dB", minV: -10, maxV: 25, color: Theme.metricColor("sinr", r2))
                }
                Hideable(field: "rsrq", hidden: hidden, editing: editing, onTap: onToggle) {
                    GaugeView(title: "Rsrq\nالجودة", value: r3, unit: "dB", minV: -22, maxV: -5, color: Theme.metricColor("rsrq", r3))
                }
                Hideable(field: "rssi", hidden: hidden, editing: editing, onTap: onToggle) {
                    GaugeView(title: "Rssi\nالاستقبال", value: r4, unit: "dBm", minV: -100, maxV: -40, color: Theme.metricColor("rssi", r4))
                }
            }
            if !hideSecondary {
            Hideable(field: "secondary", hidden: hidden, editing: editing, onTap: onToggle) {
                HStack {
                    Text(sec?.band.isEmpty == false ? sec!.band : "—")
                        .foregroundStyle(tint).bold()
                    Spacer()
                    Text(sec?.pci.isEmpty == false ? sec!.pci : "—").foregroundStyle(.white)
                    Spacer()
                    Text(sec?.earfcn.isEmpty == false ? sec!.earfcn : "—").foregroundStyle(.white)
                    Spacer()
                    Text("ثانوي").font(.caption.bold()).foregroundStyle(.gray)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .overlay(Capsule().stroke(Color.gray.opacity(0.5)))
                }.font(.footnote).padding(.horizontal, 10).frame(height: 28)
                    .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
            }
            }
        }.padding(9)
            .background(Theme.card.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(tint.opacity(0.55), lineWidth: 1.2))
    }
    private var gauges: some View {
        Group {
            if bothBands {
                VStack(spacing: 7) {
                    bandCard(isNR: false)
                    bandCard(isNR: true)
                }
            } else {
                VStack(spacing: 12) {
                    headerChips
                    HStack(spacing: 6) {
                        Hideable(field: "rsrp", hidden: hidden, editing: editing, onTap: onToggle) {
                            GaugeView(title: "Rsrp\nقوة الإشارة", value: rsrp, unit: "dBm", minV: -120, maxV: -70, color: Theme.metricColor("rsrp", rsrp))
                        }
                        Hideable(field: "sinr", hidden: hidden, editing: editing, onTap: onToggle) {
                            GaugeView(title: "Sinr\nالتشويش", value: sinr, unit: "dB", minV: -10, maxV: 25, color: Theme.metricColor("sinr", sinr))
                        }
                        Hideable(field: "rsrq", hidden: hidden, editing: editing, onTap: onToggle) {
                            GaugeView(title: "Rsrq\nالجودة", value: rsrq, unit: "dB", minV: -22, maxV: -5, color: Theme.metricColor("rsrq", rsrq))
                        }
                        Hideable(field: "rssi", hidden: hidden, editing: editing, onTap: onToggle) {
                            GaugeView(title: "Rssi\nالاستقبال", value: rssi, unit: "dBm", minV: -100, maxV: -40, color: Theme.metricColor("rssi", rssi))
                        }
                    }
                    if !hideSecondary { secondaryRow }
                }
            }
        }
    }
    private var colored: some View {
        VStack(spacing: 10) { headerChips; metricTiles; if !hideSecondary { secondaryRow } }
    }
    private var primary: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                chip("primary", "أساسي", "أساسي", Theme.green)
                chip("type", "النوع", mainType, Theme.purple)
                Spacer()
                chip("band", "التردد", mainBand, Theme.purple)
                chip("bw", "عرض الموجة", mainBw.isEmpty ? "—" : "\(mainBw)MHz", Theme.accent)
            }
            HStack(spacing: 8) {
                chip("cell", "الخلية", mainCell, .white)
                chip("channel", "القناة", mainChannel, .white)
            }
            metricTiles
            if !hideSecondary { secondaryRow }
        }
    }
    private func miniCard(type: String, band: String, bw: String, cell: String, channel: String,
                          r1: Double?, r2: Double?, r3: Double?, r4: Double?) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Text(type).font(.caption.bold()).foregroundStyle(type == "5G" ? Theme.purple : Theme.green)
                Text(band.isEmpty ? "—" : band).font(.subheadline.bold()).foregroundStyle(type == "5G" ? Theme.purple : Theme.green)
                Text(bw.isEmpty ? "" : "\(bw) MHz").font(.caption2).foregroundStyle(Theme.accent)
            }
            HStack(spacing: 6) {
                chip("cell", "الخلية", cell, .white)
                chip("channel", "القناة", channel, .white)
            }
            HStack(spacing: 4) {
                VStack { Text("Rsrp").font(.caption2).foregroundStyle(.gray); Text(fmt(r1)).bold().foregroundStyle(Theme.metricColor("rsrp", r1)) }
                VStack { Text("Sinr").font(.caption2).foregroundStyle(.gray); Text(fmt(r2)).bold().foregroundStyle(Theme.metricColor("sinr", r2)) }
                VStack { Text("Rsrq").font(.caption2).foregroundStyle(.gray); Text(fmt(r3)).bold().foregroundStyle(Theme.metricColor("rsrq", r3)) }
                VStack { Text("Rssi").font(.caption2).foregroundStyle(.gray); Text(fmt(r4)).bold().foregroundStyle(Theme.metricColor("rssi", r4)) }
            }.font(.caption)
        }.frame(maxWidth: .infinity).padding(10)
            .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private var sideBySide: some View {
        VStack(spacing: 10) {
        HStack(spacing: 10) {
            miniCard(type: "5G", band: signal.nrBand, bw: signal.nrBw, cell: signal.nrPci, channel: signal.nrEarfcn,
                     r1: signal.nrRsrp, r2: signal.nrSinr, r3: signal.nrRsrq, r4: signal.nrRssi ?? signal.rssi)
            miniCard(type: "4G", band: signal.band, bw: signal.lteBw, cell: signal.pci, channel: signal.earfcn,
                     r1: signal.rsrp, r2: signal.sinr, r3: signal.rsrq, r4: signal.rssi)
        }
        if !hideSecondary { secondaryRow }
        }
    }
    private var table: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(["Type النوع", "Band التردد", "ARFCN القناة", "PCI الخلية", "RSRP", "SINR", "RSRQ", "RSSI"], id: \.self) { h in
                    Text(h).font(.caption2).foregroundStyle(.gray).frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 4) {
                Text(mainType).frame(maxWidth: .infinity)
                Text(mainBand).foregroundStyle(Theme.purple).frame(maxWidth: .infinity)
                Text(mainChannel.isEmpty ? "—" : mainChannel).frame(maxWidth: .infinity)
                Text(mainCell.isEmpty ? "—" : mainCell).frame(maxWidth: .infinity)
                Text(fmt(rsrp)).foregroundStyle(Theme.metricColor("rsrp", rsrp)).frame(maxWidth: .infinity)
                Text(fmt(sinr)).foregroundStyle(Theme.metricColor("sinr", sinr)).frame(maxWidth: .infinity)
                Text(fmt(rsrq)).foregroundStyle(Theme.metricColor("rsrq", rsrq)).frame(maxWidth: .infinity)
                Text(fmt(rssi)).foregroundStyle(Theme.metricColor("rssi", rssi)).frame(maxWidth: .infinity)
            }.font(.caption.bold()).foregroundStyle(.white).padding(.vertical, 12)
                .background(Theme.green.opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.green, lineWidth: 1.5))
            if !hideSecondary { secondaryRow }
            Text("التردد الأساسي محدد بالإطار الأخضر").font(.caption).foregroundStyle(Theme.green)
        }
    }
}

struct ProcessingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "wifi.router.fill").font(.system(size: 24)).foregroundStyle(Theme.accent)
                Text("جاري المعالجة، الرجاء الانتظار...").foregroundStyle(.white).bold()
                AppSpinner(color: Theme.accent)
            }.padding(18).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }
}

// MARK: - مكوّنات مخصصة داخل التطبيق (بديل عناصر آبل الظاهرة)

/// مؤشر تحميل مرسوم داخل التطبيق
struct AppSpinner: View {
    var size: CGFloat = 22
    var color: Color = Theme.accent
    @State private var rotating = false
    var body: some View {
        Circle().trim(from: 0.15, to: 0.85)
            .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(rotating ? 360 : 0))
            .onAppear {
                withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) {
                    rotating = true
                }
            }
    }
}

/// شريط علوي مخصص للشاشات الفرعية بدل شريط تنقّل آبل
struct AppHeader: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var subtitle: String = ""
    var showBack: Bool = true
    var onClose: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: 8) {
            if showBack {
                Button { if let onClose { onClose() } else { dismiss() } } label: {
                    Image(systemName: onClose == nil ? "chevron.right" : "xmark")
                        .font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.cyan)
                        .frame(width: 42, height: 42)
                        .background(Theme.cyan.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan.opacity(0.40)))
                }.buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "wifi.router.fill")
                .font(.system(size: 15)).foregroundStyle(Theme.cyan)
                .frame(width: 42, height: 42)
                .background(Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.09)))
        }
        .padding(.horizontal, 8).padding(.vertical, 7)
        .background(Theme.bg)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)
        }
    }
}

/// هيكل شاشة فرعية: ترويسة مخصصة + تمرير بدون مؤشر نظام
struct AppScreen<Content: View>: View {
    var title: String
    var subtitle: String = ""
    var showBack: Bool = true
    var onClose: (() -> Void)? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) {
            AppHeader(title: title, subtitle: subtitle, showBack: showBack, onClose: onClose)
            ScrollView {
                VStack(spacing: 8) { content }
                    .padding(.horizontal, 5).padding(.vertical, 6)
            }.scrollIndicators(.hidden)
        }
        .background(Theme.bg)
        .navigationBarHidden(true)
    }
}

/// قسم داخل بطاقة داكنة
struct AppSection<Content: View>: View {
    var title: String
    var icon: String? = nil
    var color: Color = Theme.cyan
    @ViewBuilder var content: Content
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                if !title.isEmpty {
                    HStack(spacing: 6) {
                        if let icon {
                            Image(systemName: icon).font(.system(size: 12, weight: .bold))
                                .foregroundStyle(color)
                        }
                        Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                        Spacer(minLength: 0)
                    }
                }
                content
            }
        }
    }
}

/// زر رئيسي مخصص بدل أنماط أزرار النظام
struct AppButton: View {
    var title: String
    var icon: String? = nil
    var color: Color = Theme.green
    var filled: Bool = true
    var filledText: Color = .black
    var enabled: Bool = true
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 13, weight: .bold)) }
                Text(title).font(.system(size: 13, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(filled ? filledText : color)
            .frame(maxWidth: .infinity).frame(height: 46)
            .background(filled ? color : color.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(filled ? Color.clear : color.opacity(0.50)))
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.45)
    }
}

/// زر أيقونة صغير مخصص (حذف/تعديل/تحديث...)
struct AppIconButton: View {
    var icon: String
    var color: Color = Theme.accent
    var enabled: Bool = true
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(color.opacity(0.42)))
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.45)
    }
}

/// مفتاح تشغيل مرسوم داخل التطبيق
struct AppToggle: View {
    @Binding var isOn: Bool
    var color: Color = Theme.green
    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) { isOn.toggle() }
        } label: {
            ZStack {
                Capsule().fill(isOn ? color.opacity(0.85) : Color.white.opacity(0.14))
                    .frame(width: 58, height: 32)
                    .overlay(Capsule().stroke(isOn ? color : Color.white.opacity(0.22)))
                Circle().fill(Color.white).frame(width: 26, height: 26)
                    .offset(x: isOn ? -13 : 13)
            }
        }.buttonStyle(.plain)
    }
}

/// صف فيه عنوان ومفتاح مخصص
struct AppToggleRow: View {
    var title: String
    var subtitle: String = ""
    @Binding var isOn: Bool
    var color: Color = Theme.green
    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            AppToggle(isOn: $isOn, color: color)
        }
        .padding(.horizontal, 10).frame(minHeight: 46)
        .background(Theme.card2.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(isOn ? color.opacity(0.55) : Color.white.opacity(0.08)))
    }
}

/// اختيار مقسّم مخصص
struct AppSegmented<T: Hashable>: View {
    var options: [(String, T)]
    @Binding var selection: T
    var color: Color = Theme.green
    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let selected = selection == option.1
                Button { selection = option.1 } label: {
                    Text(option.0).font(.system(size: 12, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(selected ? .black : .gray)
                        .frame(maxWidth: .infinity).frame(height: 38)
                        .background(selected ? color : Theme.card2)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke(selected ? color : Color.white.opacity(0.10)))
                }.buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Theme.card2.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.08)))
    }
}

/// خانة إدخال مخصصة الشكل (الكيبورد نفسه من النظام بطبيعته)
struct AppField: View {
    var label: String = ""
    var placeholder: String = ""
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var secure: Bool = false
    var multiline: Bool = false
    var neverCapitalize: Bool = false
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !label.isEmpty {
                Text(label).font(.system(size: 11)).foregroundStyle(.gray)
            }
            Group {
                if secure {
                    SecureField(placeholder, text: $text)
                } else if multiline {
                    TextField(placeholder, text: $text, axis: .vertical).lineLimit(3...6)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .keyboardType(keyboard).autocorrectionDisabled()
            .textInputAutocapitalization(neverCapitalize ? .never : .sentences)
            .font(.system(size: 13)).foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, multiline ? 8 : 0)
            .frame(minHeight: 46, alignment: .leading)
            .background(Theme.card2)
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.white.opacity(0.12)))
        }
    }
}

/// خانة بحث مخصصة
struct AppSearchField: View {
    @Binding var text: String
    var placeholder: String = "ابحث"
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.gray)
            TextField(placeholder, text: $text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(.system(size: 13)).foregroundStyle(.white)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 15))
                        .foregroundStyle(.gray)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10).frame(height: 42)
        .background(Theme.card2)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12)))
    }
}

/// عدّاد +/- مخصص
struct AppStepper: View {
    @Binding var value: Int
    var range: ClosedRange<Int>
    var onChange: (Int) -> Void = { _ in }
    var body: some View {
        HStack(spacing: 6) {
            stepperButton("plus", enabled: value < range.upperBound) {
                value = min(range.upperBound, value + 1); onChange(value)
            }
            Text("\(value)").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .frame(minWidth: 30)
            stepperButton("minus", enabled: value > range.lowerBound) {
                value = max(range.lowerBound, value - 1); onChange(value)
            }
        }
        .padding(4)
        .background(Theme.card2)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12)))
    }
    private func stepperButton(_ icon: String, enabled: Bool,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 12, weight: .bold))
                .foregroundStyle(enabled ? Theme.cyan : .gray)
                .frame(width: 32, height: 32)
                .background(Theme.cyan.opacity(enabled ? 0.14 : 0.05))
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain).disabled(!enabled)
    }
}

/// قسم قابل للطي مخصص
struct AppDisclosure<Content: View>: View {
    var title: String
    @State private var expanded = false
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.cyan)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .frame(width: 28, height: 28)
                        .background(Theme.cyan.opacity(0.12)).clipShape(Circle())
                }
                .padding(.horizontal, 10).frame(minHeight: 46)
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            if expanded {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10).padding(.bottom, 10)
            }
        }
        .background(Theme.card2.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(expanded ? Theme.cyan.opacity(0.45) : Color.white.opacity(0.08)))
    }
}

/// نافذة تأكيد/تنبيه داخل التطبيق
struct AppDialog: View {
    var title: String
    var message: String = ""
    var icon: String = "exclamationmark.triangle.fill"
    var color: Color = Theme.orange
    var confirmTitle: String
    var cancelTitle: String? = nil
    var confirmColor: Color = Theme.green
    var onConfirm: () -> Void
    var onCancel: () -> Void = {}
    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
                .onTapGesture { onCancel() }
            VStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold))
                    .foregroundStyle(color)
                    .frame(width: 52, height: 52)
                    .background(color.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(0.45)))
                Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                if !message.isEmpty {
                    Text(message).font(.system(size: 12)).foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                HStack(spacing: 8) {
                    AppButton(title: confirmTitle, color: confirmColor,
                              filledText: confirmColor == Theme.red ? .white : .black) {
                        onConfirm()
                    }
                    if let cancelTitle {
                        AppButton(title: cancelTitle, color: .gray, filled: false) { onCancel() }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 362)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(0.50)))
            .padding(.horizontal, 20)
        }
    }
}

/// لوحة تحرير داخل التطبيق
struct AppPanel<Content: View>: View {
    var title: String
    var color: Color = Theme.green
    var onClose: () -> Void
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
                .onTapGesture { onClose() }
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    Spacer(minLength: 0)
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.gray)
                            .frame(width: 32, height: 32)
                            .background(Theme.card2).clipShape(Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.14)))
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)
                VStack(spacing: 10) { content }.padding(14)
            }
            .frame(maxWidth: 370)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(0.55)))
            .padding(.horizontal, 18)
            .padding(.vertical, 40)
        }
    }
}

/// سطر حالة صغير أسفل الشاشات
struct StatusLine: View {
    var text: String
    var body: some View {
        if !text.isEmpty {
            Text(text).font(.system(size: 11)).foregroundStyle(.gray)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// نص فارغ موحّد
struct EmptyLine: View {
    var text: String
    var body: some View {
        Text(text).font(.system(size: 12)).foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
    }
}

import SwiftUI

enum Theme {
    static let bg = Color.black
    static let card = Color(red: 0.043, green: 0.063, blue: 0.106)
    static let card2 = Color(red: 0.063, green: 0.086, blue: 0.141)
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
        content.padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(border, lineWidth: 1))
    }
}

struct GaugeView: View {
    var title: String; var value: Double?; var unit: String
    var minV: Double; var maxV: Double; var color: Color = Theme.green
    var body: some View {
        let fraction = value.map { min(1, max(0, ($0 - minV) / (maxV - minV))) } ?? 0
        VStack(spacing: 4) {
            Text(title).font(.system(size: 9)).foregroundStyle(.gray)
                .multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 5.5)
                Circle().trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(value.map { String(format: "%.0f", $0) } ?? "—")
                        .font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(color)
                    Text(unit).font(.caption2).foregroundStyle(.gray)
                }
            }.frame(width: 58, height: 58)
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
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(color)
                .frame(height: 24)
            Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.8)
            if !subtitle.isEmpty {
                Text(subtitle).font(.system(size: 9)).foregroundStyle(.gray)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
            }
        }.frame(maxWidth: .infinity, minHeight: 84).padding(.horizontal, 4).padding(.vertical, 7)
            .background(color.opacity(0.10)).clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(color.opacity(0.42)))
    }
}

struct SectionTitle: View {
    var ar: String; var en: String; var icon: String = "globe"
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(Theme.cyan)
                .frame(width: 34, height: 34).background(Theme.cyan.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 1) {
                Text(ar).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                Text(en).font(.system(size: 9)).foregroundStyle(.gray)
            }
            Spacer()
        }
    }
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
                Text(label).font(.system(size: 10)).foregroundStyle(.gray).lineLimit(1)
                Text(value.isEmpty ? "—" : value).font(.system(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(color)
            }.frame(maxWidth: .infinity, minHeight: 46).padding(.vertical, 4)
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
        return VStack(spacing: 9) {
            HStack(spacing: 8) {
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
                }.font(.footnote).padding(.horizontal, 12).frame(minHeight: 34)
                    .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08)))
            }
            }
        }.padding(8)
            .background(Theme.card2.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(tint.opacity(0.55), lineWidth: 1.2))
    }
    private var gauges: some View {
        Group {
            if bothBands {
                VStack(spacing: 10) {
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
                ProgressView().tint(Theme.accent)
            }.padding(18).background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }
}

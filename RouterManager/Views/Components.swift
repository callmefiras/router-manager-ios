import SwiftUI

enum Theme {
    static let bg = Color(red: 0.05, green: 0.06, blue: 0.09)
    static let card = Color(red: 0.10, green: 0.12, blue: 0.17)
    static let accent = Color(red: 0.25, green: 0.75, blue: 1.0)
    static let green = Color(red: 0.25, green: 0.9, blue: 0.55)
    static let orange = Color(red: 1.0, green: 0.65, blue: 0.25)
    static let red = Color(red: 1.0, green: 0.35, blue: 0.4)
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct GaugeView: View {
    var title: String; var value: Double?; var unit: String
    var minV: Double; var maxV: Double
    var body: some View {
        let fraction = value.map { min(1, max(0, ($0 - minV) / (maxV - minV))) } ?? 0
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 8)
                Circle().trim(from: 0, to: fraction)
                    .stroke(fraction > 0.6 ? Theme.green : (fraction > 0.35 ? Theme.orange : Theme.red),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(value.map { String(format: "%.0f", $0) } ?? "—")
                        .font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(unit).font(.caption2).foregroundStyle(.gray)
                }
            }.frame(width: 86, height: 86)
            Text(title).font(.caption).foregroundStyle(.gray)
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
    var icon: String; var title: String; var color: Color = Theme.accent
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.title2).foregroundStyle(color)
                .frame(width: 52, height: 52)
                .background(color.opacity(0.15)).clipShape(RoundedRectangle(cornerRadius: 14))
            Text(title).font(.caption).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(2)
        }.frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(Theme.card).clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

func formatRate(_ bytesPerSecond: Double) -> String {
    let mbps = bytesPerSecond * 8 / 1_000_000
    return String(format: "%.1f Mbps", mbps)
}
func formatBytes(_ bytes: Double) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
}

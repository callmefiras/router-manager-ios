import Foundation

enum NetTools {
    /// بنق HTTP حقيقي: زمن أول رد من الخادم (تقريب عملي داخل iOS بدون ICMP خام)
    static func ping(url: String) async -> Double? {
        guard let u = URL(string: url) else { return nil }
        var req = URLRequest(url: u); req.httpMethod = "HEAD"
        req.timeoutInterval = 5; req.cachePolicy = .reloadIgnoringLocalCacheData
        let start = Date()
        do {
            _ = try await URLSession.shared.data(for: req)
            return Date().timeIntervalSince(start) * 1000
        } catch { return nil }
    }
    static func pingAverage(url: String, count: Int = 4) async -> Double? {
        var values: [Double] = []
        for _ in 0..<count { if let v = await ping(url: url) { values.append(v) } }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
    /// سرعة تنزيل عبر Cloudflare (ملف ~10MB) ورفع عبر POST
    static func downloadSpeed() async -> Double {
        guard let u = URL(string: "https://speed.cloudflare.com/__down?bytes=10000000") else { return 0 }
        let start = Date()
        do {
            let (data, _) = try await URLSession.shared.data(from: u)
            let seconds = max(Date().timeIntervalSince(start), 0.01)
            return Double(data.count) * 8 / seconds / 1_000_000
        } catch { return 0 }
    }
    static func uploadSpeed() async -> Double {
        guard let u = URL(string: "https://speed.cloudflare.com/__up") else { return 0 }
        var req = URLRequest(url: u); req.httpMethod = "POST"
        req.httpBody = Data(count: 2_000_000)
        let start = Date()
        do {
            _ = try await URLSession.shared.data(for: req)
            let seconds = max(Date().timeIntervalSince(start), 0.01)
            return 2_000_000 * 8 / seconds / 1_000_000
        } catch { return 0 }
    }
    static let gameServers: [(name: String, url: String)] = [
        ("Cloudflare", "https://www.cloudflare.com"),
        ("Google", "https://www.google.com"),
        ("Microsoft", "https://www.microsoft.com"),
        ("Amazon AWS البحرين", "https://dynamodb.me-south-1.amazonaws.com"),
        ("Amazon AWS الإمارات", "https://dynamodb.me-central-1.amazonaws.com")
    ]
    static let dnsPresets: [(name: String, primary: String, secondary: String)] = [
        ("Cloudflare", "1.1.1.1", "1.0.0.1"),
        ("Google", "8.8.8.8", "8.8.4.4"),
        ("AdGuard", "94.140.14.14", "94.140.15.15"),
        ("OpenDNS", "208.67.222.222", "208.67.220.220"),
        ("Quad9", "9.9.9.9", "149.112.112.112"),
        ("Control D", "76.76.2.0", "76.76.10.0"),
        ("CleanBrowsing", "185.228.168.9", "185.228.169.9")
    ]
}

import Foundation
import Network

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
    static func downloadSpeed(bytes: Int = 10_000_000) async -> Double {
        guard let u = URL(string: "https://speed.cloudflare.com/__down?bytes=\(bytes)") else { return 0 }
        let start = Date()
        do {
            let (data, _) = try await URLSession.shared.data(from: u)
            let seconds = max(Date().timeIntervalSince(start), 0.01)
            return Double(data.count) * 8 / seconds / 1_000_000
        } catch { return 0 }
    }
    static func uploadSpeed(bytes: Int = 2_000_000) async -> Double {
        guard let u = URL(string: "https://speed.cloudflare.com/__up") else { return 0 }
        var req = URLRequest(url: u); req.httpMethod = "POST"
        req.httpBody = Data(count: bytes)
        let start = Date()
        do {
            _ = try await URLSession.shared.data(for: req)
            let seconds = max(Date().timeIntervalSince(start), 0.01)
            return Double(bytes) * 8 / seconds / 1_000_000
        } catch { return 0 }
    }
    static let gameServers: [(name: String, url: String)] = [
        ("Cloudflare", "https://www.cloudflare.com"),
        ("Google", "https://www.google.com"),
        ("Microsoft", "https://www.microsoft.com"),
        ("Amazon AWS البحرين", "https://dynamodb.me-south-1.amazonaws.com"),
        ("Amazon AWS الإمارات", "https://dynamodb.me-central-1.amazonaws.com")
    ]
    // نفس مزودي وترتيب صور فراس
    static let dnsPresets: [(name: String, primary: String, secondary: String)] = [
        ("Quad9", "9.9.9.9", "149.112.112.112"),
        ("OpenDNS", "208.67.222.222", "208.67.220.220"),
        ("Google", "8.8.8.8", "8.8.4.4"),
        ("Cloudflare", "1.1.1.1", "1.0.0.1"),
        ("CleanBrowsing", "185.228.168.9", "185.228.169.9"),
        ("ControlD", "76.76.2.0", "76.76.10.0"),
        ("AdGuard", "94.140.14.14", "94.140.15.15")
    ]
    /// بنق DNS حقيقي: استعلام DNS فعلي عبر UDP/53 وقياس زمن الرد،
    /// لا طلب HTTPS لعنوان IP (كان يفشل بالشهادة ويعطي أرقاماً وهمية)
    static func dnsPing(ip: String) async -> Double? {
        let id = UInt16.random(in: 0...UInt16.max)
        var query = Data()
        query.append(UInt8(id >> 8)); query.append(UInt8(id & 0xFF))
        query.append(contentsOf: [0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
        for label in "example.com".split(separator: ".") {
            query.append(UInt8(label.count)); query.append(Data(label.utf8))
        }
        query.append(contentsOf: [0x00, 0x00, 0x01, 0x00, 0x01])
        let connection = NWConnection(host: NWEndpoint.Host(ip), port: 53, using: .udp)
        let start = Date()
        return await withCheckedContinuation { continuation in
            let box = ResumeOnce()
            func finish(_ value: Double?) {
                box.run {
                    connection.cancel()
                    continuation.resume(returning: value)
                }
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: query, completion: .contentProcessed { error in
                        if error != nil { finish(nil); return }
                        connection.receiveMessage { data, _, _, error in
                            guard error == nil, let data, data.count >= 2,
                                  data[0] == UInt8(id >> 8), data[1] == UInt8(id & 0xFF)
                            else { finish(nil); return }
                            finish(Date().timeIntervalSince(start) * 1000)
                        }
                    })
                case .failed, .cancelled:
                    finish(nil)
                default:
                    break
                }
            }
            connection.start(queue: .global(qos: .userInitiated))
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) { finish(nil) }
        }
    }
    static func dnsPingAverage(ip: String, count: Int = 2) async -> Double? {
        var values: [Double] = []
        for _ in 0..<count { if let v = await dnsPing(ip: ip) { values.append(v) } }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}

private final class ResumeOnce {
    private let lock = NSLock(); private var done = false
    func run(_ work: () -> Void) {
        lock.lock(); let should = !done; done = true; lock.unlock()
        if should { work() }
    }
}

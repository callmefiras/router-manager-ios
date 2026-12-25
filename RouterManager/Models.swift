import Foundation

struct RouterDevice: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var host: String = "192.168.8.1"
    var username: String = "admin"
    var model: String = "Huawei CPE"
    // كلمة المرور لا تُحفظ هنا أبداً؛ تُحفظ في Keychain بمفتاح id
}

struct SignalInfo: Equatable {
    var rsrp: Double?; var rsrq: Double?; var sinr: Double?; var rssi: Double?
    var nrRsrp: Double?; var nrRsrq: Double?; var nrSinr: Double?; var nrRssi: Double?
    var nrBand: String = ""; var nrPci: String = ""; var nrEarfcn: String = ""
    var lteBw: String = ""; var nrBw: String = ""
    var band: String = ""; var pci: String = ""; var earfcn: String = ""
    // الثانوي مستخرج من نص band المركّب ومن seccellinfo
    var secBand: String = ""; var secPci: String = ""; var secEarfcn: String = ""; var secBw: String = ""
    var nrSecBand: String = ""; var nrSecPci: String = ""; var nrSecEarfcn: String = ""; var nrSecBw: String = ""
    var cellId: String = ""; var networkType: String = ""
    var score: Int {
        var s = 0.0; var n = 0.0
        if let v = rsrp { s += min(100, max(0, (v + 120) / 50 * 100)); n += 1 }
        if let v = sinr { s += min(100, max(0, (v + 5) / 30 * 100)); n += 1 }
        if let v = rsrq { s += min(100, max(0, (v + 20) / 17 * 100)); n += 1 }
        return n == 0 ? 0 : Int(s / n)
    }
}

struct CellInfo: Identifiable, Equatable {
    var id = UUID()
    var pci: String = ""; var earfcn: String = ""; var band: String = ""
    var rsrp: Double?; var rsrq: Double?; var sinr: Double?; var rssi: Double?
    var bw: String = ""; var type: String = "4G"
    var isPrimary: Bool = false
    var isSecondary: Bool = false
}

struct DeviceInfo: Equatable {
    var deviceName = ""; var serial = ""; var imei = ""; var imsi = ""
    var hardwareVersion = ""; var softwareVersion = ""; var wanIP = ""
    var macAddress = ""; var uptime = ""
}

struct TrafficInfo: Equatable {
    var downloadRate: Double = 0; var uploadRate: Double = 0
    var totalDownload: Double = 0; var totalUpload: Double = 0
    var connectTime: Int = 0
}

struct APNProfile: Identifiable, Equatable {
    var id: String; var name: String; var apn: String
    var username: String = ""; var isDefault: Bool = false
}

struct ConnectedHost: Identifiable, Equatable {
    var id = UUID()
    var name: String = ""; var ip: String = ""; var mac: String = ""
    var isActive: Bool = true
}

struct SMSMessage: Identifiable, Equatable {
    var id: String; var phone: String; var content: String
    var date: String; var isRead: Bool
}

enum NetworkMode: String, CaseIterable, Identifiable {
    case auto = "00", only4G = "03", only5G = "08", prefer5G = "0302"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "تلقائي"
        case .only4G: return "4G فقط"
        case .only5G: return "5G فقط"
        case .prefer5G: return "تفضيل 5G"
        }
    }
}

struct BandOption: Identifiable, Hashable {
    var id: String { "\(isNR ? "N" : "B")\(number)" }
    var number: Int; var isNR: Bool
    var label: String { isNR ? "N\(number)" : "B\(number)" }
    // بت القناع في واجهة HiLink الكلاسيكية: النطاق n يقابل البت (n-1)
    var maskBit: UInt64 { number >= 1 && number <= 64 ? (UInt64(1) << UInt64(number - 1)) : 0 }
}

enum Bands {
    static let lte: [BandOption] = [1, 3, 5, 7, 8, 20, 28, 32, 38, 40, 41, 42, 43].map { BandOption(number: $0, isNR: false) }
    static let nr: [BandOption] = [1, 3, 5, 7, 8, 20, 28, 38, 40, 41, 77, 78, 79].map { BandOption(number: $0, isNR: true) }
    static func mask(_ selected: Set<BandOption>) -> String {
        var m: UInt64 = 0
        for b in selected { m |= b.maskBit }
        return String(format: "%llX", m)
    }
}

struct Reading: Codable, Identifiable {
    var id = UUID(); var date = Date(); var place: String
    var rsrp: Double?; var sinr: Double?; var score: Int
}

struct SpeedResult: Codable, Identifiable {
    var id = UUID(); var date = Date()
    var pingMs: Double; var downloadMbps: Double; var uploadMbps: Double
}

enum RouterError: LocalizedError {
    case notConnected, badHost, http(Int), api(String), loginFailed, sessionExpired(String), timeout, invalidResponse, emptyPassword
    var errorDescription: String? {
        switch self {
        case .notConnected: return "غير متصل بالراوتر. تأكد أنك على واي فاي الراوتر نفسه."
        case .badHost: return "عنوان الراوتر غير صحيح."
        case .http(let c): return "رد الراوتر برمز \(c)."
        case .api(let m):
            switch m {
            case "108006": return "كلمة مرور الراوتر غير صحيحة (108006). تأكد منها من صفحة الراوتر، ولا تكرر المحاولة كثيراً حتى لا تُقفل."
            case "108007", "108009": return "تسجيل الدخول مقفل مؤقتاً من كثرة المحاولات (\(m)). انتظر قليلاً ثم حاول مرة واحدة."
            case "108002": return "اسم المستخدم غير صحيح (108002)، غالباً admin."
            case "100003": return "الراوتر رفض الجلسة: لم يتم تسجيل الدخول فعلياً (100003). تأكد أنك على واي فاي المودم، وأغلق صفحة الراوتر المفتوحة في المتصفح، ثم حاول مرة واحدة."
            case "125001", "125002", "125003": return "انتهت جلسة الراوتر أو رُفضت (\(m)). أعد الاتصال مرة واحدة، ولا تكرر بسرعة حتى لا تُقفل المحاولات."
            case "DNS": return "المودم لم يثبّت DNS الجديد عند إعادة القراءة؛ لم يُعلن نجاح وهمي."
            case "APN": return "المودم لم يبدّل ملف APN الافتراضي عند التحقق."
            case "BAND": return "المودم لم يثبّت النطاقات عند إعادة القراءة."
            default: return "خطأ من الراوتر: \(m)"
            }
        case .emptyPassword: return "أدخل كلمة مرور صفحة الراوتر أولاً ثم اضغط اتصال."
        case .loginFailed: return "فشل تسجيل الدخول ولم يرجع الراوتر رمزاً. تحقق من اسم المستخدم (غالباً admin) وكلمة مرور صفحة الراوتر، وانتبه لقفل المحاولات."
        case .sessionExpired(let c): return "انتهت جلسة الراوتر أو رُفض الدخول (\(c)). أغلق صفحة الراوتر في المتصفح إن كانت مفتوحة، ثم حاول مرة واحدة."
        case .timeout: return "انتهت مهلة الاتصال بالراوتر."
        case .invalidResponse: return "رد غير مفهوم من الراوتر."
        }
    }
}

// MARK: - الشكل النهائي: طرق العرض والإعدادات والميزات المتقدمة
enum DisplayMode: Int, CaseIterable, Codable, Identifiable {
    case gauges, coloredCards, primary, sideBySide, table
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .gauges: return "عدادات دائرية"
        case .coloredCards: return "بطاقات ملونة"
        case .primary: return "أساسي"
        case .sideBySide: return "ترددان جنباً إلى جنب"
        case .table: return "جدول"
        }
    }
}
struct PortRule: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String = ""; var wanPort: String = ""; var lanPort: String = ""
    var ip: String = ""; var proto: String = "TCP/UDP"; var enabled: Bool = true
}
struct BlockedSite: Codable, Identifiable, Equatable {
    var id = UUID(); var domain: String; var enabled: Bool = true
}
struct ParentalRule: Codable, Identifiable, Equatable {
    var id = UUID(); var mac: String = ""; var name: String = ""
    var start: String = "22:00"; var end: String = "07:00"; var enabled: Bool = true
}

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
    var secRsrp: Double?; var secRsrq: Double?; var secSinr: Double?; var secRssi: Double?
    var nrSecRsrp: Double?; var nrSecRsrq: Double?; var nrSecSinr: Double?; var nrSecRssi: Double?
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
    var operatorName = ""; var plmn = ""; var wanIPv6 = ""; var simStatus = ""
    var connectionStatus = ""; var cwmpStatus = ""; var updateStatus = ""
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
    var isActive: Bool = true; var isWired: Bool = false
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
    // بت القناع: النطاق n يقابل البت (n-1). نطاقات NR مثل N77/N78 تتجاوز
    // 64 بت، لذلك القناع يُبنى كنص hex كبير لا كـ UInt64 (كان يصير صفراً).
    var maskBitIndex: Int { max(0, number - 1) }
}

enum Bands {
    static let lte: [BandOption] = [1, 3, 5, 7, 8, 18, 19, 20, 26, 28, 34, 38, 39, 40, 41, 42, 43].map { BandOption(number: $0, isNR: false) }
    static let nr: [BandOption] = [1, 3, 5, 7, 8, 20, 28, 38, 40, 41, 71, 77, 78, 79].map { BandOption(number: $0, isNR: true) }
    static func mask(_ selected: Set<BandOption>) -> String {
        if selected.isEmpty { return "0" }
        var digits: [Int] = [] // خانات hex من الأقل أهمية
        for b in selected {
            let digit = b.maskBitIndex / 4, bit = b.maskBitIndex % 4
            while digits.count <= digit { digits.append(0) }
            digits[digit] |= (1 << bit)
        }
        return digits.reversed().map { String($0, radix: 16, uppercase: true) }.joined()
    }
    static func normalizedMask(_ raw: String) -> String {
        let t = raw.uppercased().trimmingCharacters(in: .whitespaces)
            .drop(while: { $0 == "0" })
        return t.isEmpty ? "0" : String(t)
    }
    static func decodeMask(_ raw: String, options: [BandOption]) -> Set<BandOption> {
        let hex = Array(raw.uppercased().trimmingCharacters(in: .whitespaces))
        guard !hex.isEmpty else { return [] }
        var out: Set<BandOption> = []
        for option in options {
            let digitFromRight = option.maskBitIndex / 4
            let bit = option.maskBitIndex % 4
            let idx = hex.count - 1 - digitFromRight
            guard idx >= 0, let value = Int(String(hex[idx]), radix: 16) else { continue }
            if value & (1 << bit) != 0 { out.insert(option) }
        }
        return out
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
            case "108006": return "رفض الراوتر الدخول (108006): كلمة المرور غير صحيحة أو الدخول جاء بعد جلسة سابقة مباشرة. تأكد من كلمة المرور، انتظر قليلاً، ثم حاول مرة واحدة."
            case "108003", "108005", "108009": return "فيه جلسة مدير ثانية فعالة (\(m)). أغلق صفحة الراوتر أو التطبيق الأصلي، انتظر قليلاً، ثم حاول مرة واحدة."
            case "108007": return "تسجيل الدخول مقفل مؤقتاً من كثرة المحاولات (108007). انتظر قليلاً ثم حاول مرة واحدة."
            case "108002": return "اسم المستخدم غير صحيح (108002)، غالباً admin."
            case "100003": return "الراوتر رفض الجلسة: لم يتم تسجيل الدخول فعلياً (100003). تأكد أنك على واي فاي المودم، وأغلق صفحة الراوتر المفتوحة في المتصفح، ثم حاول مرة واحدة."
            case "100006": return "المودم رفض باراميتر الطلب (100006): الخدمة غير مدعومة بهذه الصيغة في إصدار جهازك، ولم يتغير شيء."
            case "125001", "125002", "125003": return "انتهت جلسة الراوتر أو رُفضت (\(m)). أعد الاتصال مرة واحدة، ولا تكرر بسرعة حتى لا تُقفل المحاولات."
            case "DNS": return "المودم لم يثبّت DNS الجديد عند إعادة القراءة؛ لم يُعلن نجاح وهمي."
            case "APN": return "المودم لم يبدّل ملف APN الافتراضي عند التحقق."
            case "BAND": return "المودم لم يثبّت النطاقات عند إعادة القراءة، ورجعنا للإعداد السابق إن أمكن."
            case "MODE": return "المودم لم يثبّت وضع الشبكة عند إعادة القراءة، ورجعنا للوضع السابق إن أمكن."
            case "CELLLOCK": return "المودم لم يثبّت قفل الخلية عند إعادة القراءة."
            case "IP": return "أُعيد اتصال المودم لكن IP لم يظهر بعد؛ انتظر قليلاً ثم حدّث."
            case "DATA": return "تعذّر التأكد من إعادة تشغيل بيانات المودم؛ تحقق من صفحة الراوتر."
            case "DATAOFF": return "المودم لم يطفئ البيانات عند التحقق، فلم تنفك جلسة الاتصال ولم يتغير IP."
            case "APNRESTORE": return "تغيّر الاتصال لكن تعذّرت إعادة ملف APN الأصلي؛ راجعه من تغيير APN."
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

struct IPChangeResult: Equatable {
    var old: String; var new: String; var changed: Bool
    var attempts: Int; var method: String
    var publicOld: String = ""; var publicNew: String = ""
}
struct DNSState: Equatable {
    var manual: Bool; var primary: String; var secondary: String
}
struct CellLockState: Equatable {
    var locked: Bool; var freq: String = ""; var band: String = ""
    var cellId: String = ""; var isNR: Bool = false
}
struct SavedCellLock: Codable, Identifiable, Equatable {
    var id = UUID(); var freq: String; var band: String; var cellId: String; var isNR: Bool
    var title: String { "\(isNR ? "N" : "B")\(band) • PCI \(cellId) • \(freq)" }
}
/// نسخة احتياطية لإعدادات التطبيق فقط: لا كلمات مرور أبداً (تبقى في Keychain)
struct AppSettingsBackup: Codable {
    var devices: [RouterDevice] = []
    var blockedSites: [BlockedSite] = []
    var parentalRules: [ParentalRule] = []
    var portRules: [PortRule] = []
    var blockedMACs: [String] = []
    var savedCellLocks: [SavedCellLock] = []
    var selectedLTE: [Int] = []; var selectedNR: [Int] = []
    var displayMode: Int = 0; var autoConnect: Bool = true; var refreshSeconds: Int = 10
}

struct SignalSample: Identifiable {
    var id = UUID(); var date = Date(); var signal: SignalInfo
}
/// ترددات شركات السعودية كما أعطاها فراس، تُعرض حسب شريحة المودم
enum CarrierBands {
    struct Carrier { var name: String; var lte: [(String,String)]; var nr: [(String,String)] }
    static let nr5G: [(String,String)] = [("3500TDD","N78"),("3700TDD","N77"),("2300TDD","N40"),("2500TDD","N41")]
    static func carrier(operatorName: String, plmn: String, imsi: String) -> Carrier? {
        let op = operatorName.lowercased()
        let code = plmn.isEmpty ? String(imsi.prefix(5)) : plmn
        if op.contains("stc") || op.contains("الاتصالات") || code == "42001" {
            return Carrier(name: "STC", lte: [("700FDD","B28"),("900FDD","B8"),("1800FDD","B3"),("2100FDD","B1"),("2300TDD","B40")], nr: nr5G)
        }
        if op.contains("mobily") || op.contains("موبايلي") || code == "42003" {
            return Carrier(name: "Mobily", lte: [("800FDD","B20"),("1800FDD","B3"),("2100FDD","B1"),("2500TDD","B41"),("2600TDD","B38")], nr: nr5G)
        }
        if op.contains("zain") || op.contains("زين") || code == "42004" {
            return Carrier(name: "Zain", lte: [("800FDD","B20"),("900FDD","B8"),("1800FDD","B3"),("2100FDD","B1"),("2600TDD","B38")], nr: nr5G)
        }
        return nil
    }
}

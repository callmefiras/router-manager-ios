import Foundation
import SwiftUI

@MainActor
final class RouterViewModel: ObservableObject {
    @Published var devices: [RouterDevice] = []
    @Published var selected: RouterDevice?
    @Published var connected = false
    @Published var busy = false
    @Published var statusMessage = ""
    @Published var signal = SignalInfo()
    @Published var info = DeviceInfo()
    @Published var traffic = TrafficInfo()
    @Published var cells: [CellInfo] = []
    @Published var cellLog: [CellInfo] = []
    @Published var hosts: [ConnectedHost] = []
    @Published var profiles: [APNProfile] = []
    @Published var messages: [SMSMessage] = []
    @Published var selectedLTE: Set<BandOption> = []
    @Published var selectedNR: Set<BandOption> = []
    @Published var readings: [Reading] = []
    @Published var speedHistory: [SpeedResult] = []
    @Published var signalHistory: [Double] = []
    // إعدادات الشكل النهائي
    @Published var displayMode: DisplayMode = .gauges
    @Published var hiddenFields: [String: [String]] = [:] // لكل طريقة عرض
    @Published var autoConnect = true
    @Published var refreshSeconds = 1
    @Published var language = "العربية"
    @Published var themeName = "غامق"
    @Published var blockedSites: [BlockedSite] = []
    @Published var parentalRules: [ParentalRule] = []
    @Published var portRules: [PortRule] = []
    @Published var blockedMACs: [String] = []
    @Published var dnsPrimary = ""
    @Published var dnsSecondary = ""
    @Published var savedCellLocks: [SavedCellLock] = []
    @Published var smsUnread = 0
    @Published var hideSecondary = false
    @Published var signalSamples: [SignalSample] = []
    @Published var supportedLTE: [BandOption] = []
    @Published var supportedNR: [BandOption] = []
    @Published var homeVerified = false
    @Published var toast = ""
    private var toastTask: Task<Void, Never>?
    /// إشعار داخل التطبيق يقعد 5 ثواني ويروح مثل الأصلي
    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !Task.isCancelled { self?.toast = "" }
        }
    }

    let client = HuaweiClient()
    private var pollTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var manualDisconnect = false
    private var connecting = false
    private var refreshing = false
    private(set) var didAutoConnect = false
    private let defaults = UserDefaults.standard

    init() { load() }

    func hidden(for mode: DisplayMode) -> Set<String> { Set(hiddenFields[String(mode.rawValue)] ?? []) }
    func toggleHidden(_ field: String, mode: DisplayMode) {
        var set = hidden(for: mode)
        if set.contains(field) { set.remove(field) } else { set.insert(field) }
        hiddenFields[String(mode.rawValue)] = Array(set); persist()
    }

    func load() {
        if let data = defaults.data(forKey: "devices"),
           let decoded = try? JSONDecoder().decode([RouterDevice].self, from: data) { devices = decoded }
        if devices.isEmpty {
            devices = [RouterDevice(name: "Huawei", host: "192.168.8.1", username: "admin", model: "Huawei")]
        }
        selected = devices.first
        if let data = defaults.data(forKey: "readings"),
           let decoded = try? JSONDecoder().decode([Reading].self, from: data) { readings = decoded }
        if let data = defaults.data(forKey: "speed"),
           let decoded = try? JSONDecoder().decode([SpeedResult].self, from: data) { speedHistory = decoded }
        displayMode = DisplayMode(rawValue: defaults.integer(forKey: "displayMode")) ?? .gauges
        if let data = defaults.data(forKey: "hiddenFields"),
           let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) { hiddenFields = decoded }
        autoConnect = defaults.object(forKey: "autoConnect") as? Bool ?? true
        refreshSeconds = max(1, defaults.integer(forKey: "refreshSeconds"))
        if refreshSeconds == 0 { refreshSeconds = 1 }
        language = defaults.string(forKey: "language") ?? "العربية"
        themeName = defaults.string(forKey: "themeName") ?? "غامق"
        hideSecondary = defaults.bool(forKey: "hideSecondary")
        if let data = defaults.data(forKey: "blockedSites"),
           let v = try? JSONDecoder().decode([BlockedSite].self, from: data) { blockedSites = v }
        if let data = defaults.data(forKey: "parentalRules"),
           let v = try? JSONDecoder().decode([ParentalRule].self, from: data) { parentalRules = v }
        if let data = defaults.data(forKey: "portRules"),
           let v = try? JSONDecoder().decode([PortRule].self, from: data) { portRules = v }
        blockedMACs = defaults.stringArray(forKey: "blockedMACs") ?? []
        if let data = defaults.data(forKey: "savedCellLocks"),
           let v = try? JSONDecoder().decode([SavedCellLock].self, from: data) { savedCellLocks = v }
        if let data = defaults.data(forKey: "selectedBands"),
           let v = try? JSONDecoder().decode([String: [Int]].self, from: data) {
            selectedLTE = Set((v["lte"] ?? []).map { BandOption(number: $0, isNR: false) })
            selectedNR = Set((v["nr"] ?? []).map { BandOption(number: $0, isNR: true) })
        }
    }
    func persist() {
        if let data = try? JSONEncoder().encode(devices) { defaults.set(data, forKey: "devices") }
        if let data = try? JSONEncoder().encode(readings) { defaults.set(data, forKey: "readings") }
        if let data = try? JSONEncoder().encode(speedHistory) { defaults.set(data, forKey: "speed") }
        defaults.set(displayMode.rawValue, forKey: "displayMode")
        if let data = try? JSONEncoder().encode(hiddenFields) { defaults.set(data, forKey: "hiddenFields") }
        defaults.set(autoConnect, forKey: "autoConnect")
        defaults.set(refreshSeconds, forKey: "refreshSeconds")
        defaults.set(language, forKey: "language")
        defaults.set(themeName, forKey: "themeName")
        defaults.set(hideSecondary, forKey: "hideSecondary")
        if let data = try? JSONEncoder().encode(blockedSites) { defaults.set(data, forKey: "blockedSites") }
        if let data = try? JSONEncoder().encode(parentalRules) { defaults.set(data, forKey: "parentalRules") }
        if let data = try? JSONEncoder().encode(portRules) { defaults.set(data, forKey: "portRules") }
        defaults.set(blockedMACs, forKey: "blockedMACs")
        if let data = try? JSONEncoder().encode(savedCellLocks) { defaults.set(data, forKey: "savedCellLocks") }
        let bands = ["lte": selectedLTE.map(\.number), "nr": selectedNR.map(\.number)]
        if let data = try? JSONEncoder().encode(bands) { defaults.set(data, forKey: "selectedBands") }
    }
    func addDevice(_ device: RouterDevice, password: String) {
        devices.append(device); selected = device
        Keychain.save(password: password, for: device.id); persist()
    }
    func updateDevice(_ device: RouterDevice, password: String) {
        if let i = devices.firstIndex(where: { $0.id == device.id }) { devices[i] = device }
        selected = device
        if !password.isEmpty { Keychain.save(password: password, for: device.id) }
        persist()
    }
    func removeDevice(_ device: RouterDevice) {
        devices.removeAll { $0.id == device.id }
        Keychain.delete(for: device.id)
        if selected?.id == device.id { selected = devices.first }
        persist()
    }
    func password(for device: RouterDevice) -> String { Keychain.password(for: device.id) ?? "" }

    func connect(passwordOverride: String? = nil) async {
        guard !busy, !connecting, let device = selected else { return }
        manualDisconnect = false
        if connected, passwordOverride == nil {
            await refreshSignal(); return // جلسة حية: تحديث فقط، لا دخول جديد يطردها
        }
        connecting = true; defer { connecting = false }
        let password = passwordOverride ?? Keychain.password(for: device.id) ?? ""
        pollTask?.cancel(); pollTask = nil // لا استطلاع ينافس الدخول على الجلسة
        busy = true; connected = false; statusMessage = "جارٍ الاتصال بـ \(device.host)…"
        do {
            try await client.connect(host: device.host, username: device.username, password: password)
            // قراءة إشارة واحدة فقط بعد الدخول: لا سيل طلبات يقطع الجلسة،
            // ولا «متصل» وهمي إن فشلت القراءة (يخرج خطؤها برمزه).
            signal = try await client.signal(); appendSample(signal)
            if let passwordOverride { Keychain.save(password: passwordOverride, for: device.id) }
            connected = true; statusMessage = "متصل"
            startPolling()
        } catch {
            // لا نجاح وهمي: أي فشل (منه انتهاء/رفض الجلسة) يعني غير متصل، والخطأ برمزه يظهر
            pollTask?.cancel(); pollTask = nil
            connected = false; statusMessage = error.localizedDescription
        }
        busy = false
    }
    func autoConnectOnce() async {
        guard autoConnect, !didAutoConnect, !connected,
              let device = selected, !password(for: device).isEmpty else { return }
        didAutoConnect = true
        await connect()
    }
    func disconnect() async {
        manualDisconnect = true
        reconnectTask?.cancel(); reconnectTask = nil
        pollTask?.cancel(); pollTask = nil
        await client.disconnect()
        connected = false; homeVerified = false; statusMessage = "غير متصل"
    }
    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                let secs = max(3, self?.refreshSeconds ?? 3) // تحديث حي كل 3 ثوانٍ بطلب إشارة واحد متسلسل
                try? await Task.sleep(nanoseconds: UInt64(secs) * 1_000_000_000)
                guard let self, self.connected else { return }
                await self.refreshSignal()
            }
        }
    }
    /// إيقاف الاستطلاع أثناء عملية طويلة متعددة الخطوات حتى لا تنافس الجلسة،
    /// بدون busy حتى يبقى زر الإيقاف ظاهراً وقابلاً للضغط.
    func suspendPolling() { pollTask?.cancel(); pollTask = nil }
    func resumePolling() { if connected { startPolling() } }
    func refreshSignal() async {
        guard !refreshing, !busy else { return }
        refreshing = true
        await refreshSignalInternal()
        refreshing = false
    }
    private func refreshSignalInternal() async {
        do {
            let s = try await client.signal()
            signal = s; appendSample(s)
            if let v = s.nrRsrp ?? s.rsrp {
                signalHistory.append(v)
                if signalHistory.count > 120 { signalHistory.removeFirst(signalHistory.count - 120) }
            }
        } catch let e as RouterError {
            // العميل حاول إعادة الدخول صامتاً وفشل؛ نعرض الخطأ برمزه ولا ندّعي الاتصال
            if case .sessionExpired = e, !manualDisconnect {
                // لا طرد فوري من الواجهة: إعادة اتصال واحدة بعد مهلة آمنة
                scheduleReconnect()
            }
            statusMessage = e.localizedDescription
            return
        } catch { }
        // لا طلب حركة مع كل استطلاع؛ الإشارة طلب واحد فقط
    }
    private func scheduleReconnect() {
        guard reconnectTask == nil, !manualDisconnect else { return }
        // أوقف الاستطلاع فوراً حتى لا يكرر طلبات على جلسة ميتة ويحرق
        // محاولات الدخول أثناء الانتظار، ثم أعد الاتصال مرة واحدة.
        pollTask?.cancel(); pollTask = nil
        statusMessage = "انقطعت الجلسة، أعيد الاتصال تلقائياً…"
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard let self, !Task.isCancelled, !self.manualDisconnect else { return }
            self.reconnectTask = nil
            self.connected = false
            await self.connect()
        }
    }
    func appendSample(_ s: SignalInfo) {
        signalSamples.append(SignalSample(signal: s))
        let cutoff = Date().addingTimeInterval(-90)
        signalSamples.removeAll { $0.date < cutoff }
    }
    func samples(lastSeconds: Int) -> [SignalSample] {
        let cutoff = Date().addingTimeInterval(-TimeInterval(lastSeconds))
        return signalSamples.filter { $0.date >= cutoff }
    }
    /// تحقق الرئيسية بعد الدخول: قراءات متباعدة هادئة، مرة واحدة لكل اتصال
    func loadHomeVerification() async {
        guard connected, !homeVerified, !busy else { return }
        homeVerified = true
        // لا دفعة تحقق فور الدخول تنافس أول قراءة إشارة؛ انتظر ثانيتين.
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        guard connected else { return }
        if let i = try? await client.deviceInfo() { info = i }
        guard connected else { return }
        if let sup = await client.supportedBands() {
            supportedLTE = sup.lte.sorted { $0.number < $1.number }
            supportedNR = sup.nr.sorted { $0.number < $1.number }
        }
    }
    /// تحديث الرئيسية: طلب إشارة واحد فقط، لا دفعة طلبات بعد الدخول تقطع الجلسة
    func refreshAll() async {
        guard connected else { return }
        await refreshSignal()
    }
    /// معلومات الجهاز وDNS تُقرأ عند فتح شاشتيهما فقط، لا مع كل تحديث
    private var lastInfoAt: Date?
    func refreshInfo(force: Bool = false) async {
        guard connected, !refreshing, !busy else { return }
        // لا دفعة قراءات مع كل فتح شاشة: تجهد الجلسة وتستفز الطرد
        if !force, let lastInfoAt, Date().timeIntervalSince(lastInfoAt) < 60,
           !info.deviceName.isEmpty { return }
        lastInfoAt = Date()
        refreshing = true
        if let i = try? await client.deviceInfo() { info = i }
        if let t = try? await client.traffic() { traffic = t }
        if let d = try? await client.dnsSettings() { dnsPrimary = d.primary; dnsSecondary = d.secondary }
        refreshing = false
    }
    private func refreshCellsInternal() async {
        if let c = try? await client.neighborCells(), !c.isEmpty {
            cells = c
            if let sec = c.first(where: { $0.isSecondary && $0.type == "4G" }) {
                signal.secPci = sec.pci; signal.secRsrp = sec.rsrp; signal.secRsrq = sec.rsrq
                signal.secSinr = sec.sinr; signal.secRssi = sec.rssi
            }
            if let sec = c.first(where: { $0.isSecondary && $0.type == "5G" }) {
                signal.nrSecPci = sec.pci; signal.nrSecRsrp = sec.rsrp; signal.nrSecRsrq = sec.rsrq
                signal.nrSecSinr = sec.sinr; signal.nrSecRssi = sec.rssi
            }
            for cell in c where !cellLog.contains(where: { $0.pci == cell.pci && $0.earfcn == cell.earfcn }) {
                cellLog.insert(cell, at: 0)
            }
            if cellLog.count > 100 { cellLog = Array(cellLog.prefix(100)) }
        }
    }
    /// تحديث خفيف لشاشة واحدة فقط، بدل سيل طلبات يجهد الجلسة
    func refreshCells() async {
        guard connected, !refreshing, !busy else { return }
        refreshing = true; await refreshCellsInternal(); refreshing = false
    }
    func refreshProfiles() async { if let p = try? await client.apnProfiles() { profiles = p } }
    func refreshHosts() async { if let h = try? await client.connectedHosts() { hosts = h } }
    func refreshMessages() async {
        if let m = try? await client.smsList() {
            messages = m
            smsUnread = await client.smsUnreadCount() ?? m.filter { !$0.isRead }.count
        }
    }
    func saveCellLock(_ lock: SavedCellLock) {
        if !savedCellLocks.contains(where: { $0.freq == lock.freq && $0.cellId == lock.cellId && $0.isNR == lock.isNR }) {
            savedCellLocks.insert(lock, at: 0); persist()
        }
    }
    // نسخة احتياطية/استيراد إعدادات التطبيق (بدون كلمات مرور)
    func exportBackup() -> String {
        let backup = AppSettingsBackup(devices: devices, blockedSites: blockedSites,
            parentalRules: parentalRules, portRules: portRules, blockedMACs: blockedMACs,
            savedCellLocks: savedCellLocks, selectedLTE: selectedLTE.map(\.number),
            selectedNR: selectedNR.map(\.number), displayMode: displayMode.rawValue,
            autoConnect: autoConnect, refreshSeconds: refreshSeconds)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(backup)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
    func importBackup(_ text: String) -> Bool {
        guard let data = text.data(using: .utf8),
              let backup = try? JSONDecoder().decode(AppSettingsBackup.self, from: data) else { return false }
        if !backup.devices.isEmpty { devices = backup.devices; selected = devices.first }
        blockedSites = backup.blockedSites; parentalRules = backup.parentalRules
        portRules = backup.portRules; blockedMACs = backup.blockedMACs
        savedCellLocks = backup.savedCellLocks
        selectedLTE = Set(backup.selectedLTE.map { BandOption(number: $0, isNR: false) })
        selectedNR = Set(backup.selectedNR.map { BandOption(number: $0, isNR: true) })
        displayMode = DisplayMode(rawValue: backup.displayMode) ?? .gauges
        autoConnect = backup.autoConnect; refreshSeconds = max(3, backup.refreshSeconds)
        persist(); return true
    }
    func run(_ label: String, _ work: @escaping () async throws -> String) async {
        pollTask?.cancel(); pollTask = nil // لا استطلاع ينافس الخدمة على الجلسة
        busy = true; statusMessage = label
        var failure: Error?
        do { statusMessage = try await work(); showToast(statusMessage) }
        catch { failure = error }
        busy = false
        if let failure {
            if let e = failure as? RouterError, case .sessionExpired = e {
                // لا طرد نهائي: إعادة اتصال واحدة تلقائية، وإن نجحت نبقى داخل
                connected = false
                await connect()
                statusMessage = connected
                    ? "انتهت الجلسة وأعدت الاتصال تلقائياً. \(e.localizedDescription)"
                    : e.localizedDescription
            } else if let e = failure as? RouterError {
                statusMessage = e.localizedDescription
            } else {
                statusMessage = failure.localizedDescription
            }
            showToast(statusMessage)
        }
        if connected { startPolling() }
    }
    func saveReading(place: String) {
        readings.insert(Reading(place: place, rsrp: signal.rsrp, sinr: signal.sinr, score: signal.score), at: 0)
        persist()
    }
}

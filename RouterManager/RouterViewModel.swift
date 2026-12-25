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
    @Published var hosts: [ConnectedHost] = []
    @Published var profiles: [APNProfile] = []
    @Published var messages: [SMSMessage] = []
    @Published var selectedLTE: Set<BandOption> = []
    @Published var selectedNR: Set<BandOption> = []
    @Published var readings: [Reading] = []
    @Published var speedHistory: [SpeedResult] = []

    let client = HuaweiClient()
    private var pollTask: Task<Void, Never>?
    private let defaults = UserDefaults.standard

    init() { load() }

    func load() {
        if let data = defaults.data(forKey: "devices"),
           let decoded = try? JSONDecoder().decode([RouterDevice].self, from: data) { devices = decoded }
        if devices.isEmpty {
            devices = [RouterDevice(name: "راوتري", host: "192.168.8.1", username: "admin", model: "Huawei H155-381")]
        }
        selected = devices.first
        if let data = defaults.data(forKey: "readings"),
           let decoded = try? JSONDecoder().decode([Reading].self, from: data) { readings = decoded }
        if let data = defaults.data(forKey: "speed"),
           let decoded = try? JSONDecoder().decode([SpeedResult].self, from: data) { speedHistory = decoded }
    }
    func persist() {
        if let data = try? JSONEncoder().encode(devices) { defaults.set(data, forKey: "devices") }
        if let data = try? JSONEncoder().encode(readings) { defaults.set(data, forKey: "readings") }
        if let data = try? JSONEncoder().encode(speedHistory) { defaults.set(data, forKey: "speed") }
    }
    func addDevice(_ device: RouterDevice, password: String) {
        devices.append(device); selected = device
        Keychain.save(password: password, for: device.id); persist()
    }
    func removeDevice(_ device: RouterDevice) {
        devices.removeAll { $0.id == device.id }
        Keychain.delete(for: device.id)
        if selected?.id == device.id { selected = devices.first }
        persist()
    }

    func connect(passwordOverride: String? = nil) async {
        guard let device = selected else { return }
        let password = passwordOverride ?? Keychain.password(for: device.id) ?? ""
        busy = true; statusMessage = "جارٍ الاتصال بـ \(device.host)…"
        do {
            try await client.connect(host: device.host, username: device.username, password: password)
            if let passwordOverride { Keychain.save(password: passwordOverride, for: device.id) }
            connected = true; statusMessage = "متصل"
            await refreshAll(); startPolling()
        } catch {
            connected = false; statusMessage = error.localizedDescription
        }
        busy = false
    }
    func disconnect() async {
        pollTask?.cancel(); pollTask = nil
        await client.disconnect()
        connected = false; statusMessage = "غير متصل"
    }
    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard let self, self.connected else { return }
                await self.refreshSignal()
            }
        }
    }
    func refreshSignal() async {
        if let s = try? await client.signal() { signal = s }
        if let t = try? await client.traffic() { traffic = t }
    }
    func refreshAll() async {
        await refreshSignal()
        if let i = try? await client.deviceInfo() { info = i }
        if let c = try? await client.neighborCells() { cells = c }
        if let h = try? await client.connectedHosts() { hosts = h }
        if let p = try? await client.apnProfiles() { profiles = p }
        if let m = try? await client.smsList() { messages = m }
    }
    func run(_ label: String, _ work: @escaping () async throws -> String) async {
        busy = true; statusMessage = label
        do { statusMessage = try await work() }
        catch { statusMessage = error.localizedDescription }
        busy = false
        await refreshAll()
    }
    func saveReading(place: String) {
        readings.insert(Reading(place: place, rsrp: signal.rsrp, sinr: signal.sinr, score: signal.score), at: 0)
        persist()
    }
}

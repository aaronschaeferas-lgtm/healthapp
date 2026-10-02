import CoreBluetooth
import Foundation

/// Ein Pulswert aus dem Live-Monitor.
struct HeartRatePoint: Equatable {
    let date: Date
    let bpm: Int
}

/// Liest einen Messwert der Bluetooth-Charakteristik "Heart Rate Measurement" (0x2A37).
enum HeartRateMeasurement {
    /// Byte 0 = Flags: Bit 0 → Wert als UInt16 statt UInt8, Bit 2 → Hautkontakt wird gemeldet,
    /// Bit 1 → Hautkontakt erkannt. Ohne Kontakt (oder bei unplausiblen Werten) `nil`.
    static func bpm(from data: Data) -> Int? {
        let bytes = [UInt8](data)
        guard let flags = bytes.first else { return nil }
        let value: Int
        if flags & 0x01 == 0 {
            guard bytes.count >= 2 else { return nil }
            value = Int(bytes[1])
        } else {
            guard bytes.count >= 3 else { return nil }
            value = Int(bytes[1]) | (Int(bytes[2]) << 8)
        }
        if flags & 0x04 != 0 && flags & 0x02 == 0 { return nil }
        return (25...250).contains(value) ? value : nil
    }
}

/// Live-Puls über den Bluetooth-Standarddienst für Herzfrequenz (0x180D) – nur für Trainings in der App
/// (`ActiveWorkoutController`). Funktioniert mit allem, was den Puls so sendet: Fitbit Air/Charge 6 mit
/// "Herzfrequenz teilen", Brustgurte (Polar, Garmin, Wahoo), Garmin-Uhren mit "HF senden".
///
/// Bluetooth wird erst beim ersten "Verbinden" angefragt (kein Berechtigungsdialog beim App-Start). Das
/// zuletzt genutzte Gerät wird gemerkt und beim nächsten Mal direkt verbunden – meldet es sich nicht
/// (z.B. neue Bluetooth-Adresse), wird nach 8 s ein anderes gefundenes Gerät genommen. Bricht die Verbindung ab,
/// wird automatisch neu verbunden, solange die Einheit läuft. Dank Hintergrundmodus "bluetooth-central"
/// kommen die Werte auch bei gesperrtem Bildschirm weiter an.
@MainActor
final class HeartRateMonitor: NSObject, ObservableObject {
    static let shared = HeartRateMonitor()

    enum State: Equatable {
        case idle, searching, connecting, connected, notFound, poweredOff, unauthorized, unsupported
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var deviceName: String?
    /// Werte der letzten 30 Min. (ca. einer pro Sekunde).
    @Published private(set) var samples: [HeartRatePoint] = []
    /// Jeder neue Wert (auch im Hintergrund) – für die Trainingsaufzeichnung.
    var onSample: ((HeartRatePoint) -> Void)?

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var wantsConnection = false
    private var searchTimeout: Task<Void, Never>?
    /// Ausweich-Suche, solange das gemerkte Gerät nicht antwortet.
    private var fallbackTask: Task<Void, Never>?
    private var fallbackArmed = false
    private var fallbackCandidate: CBPeripheral?

    private static let serviceID = CBUUID(string: "180D")
    private static let measurementID = CBUUID(string: "2A37")
    private static let savedDeviceKey = "hm.hr.deviceID"
    private static let savedNameKey = "hm.hr.deviceName"

    private override init() {
        super.init()
        deviceName = UserDefaults.standard.string(forKey: Self.savedNameKey)
    }

    /// Wurde schon einmal ein Gerät verbunden?
    var hasSavedDevice: Bool { savedDeviceID != nil }

    private var savedDeviceID: UUID? {
        UserDefaults.standard.string(forKey: Self.savedDeviceKey).flatMap(UUID.init(uuidString:))
    }

    /// Aktueller Wert, sofern er frisch ist (letzter Wert höchstens 6 s alt).
    func currentBPM(now: Date = Date()) -> Int? {
        guard state == .connected, let last = samples.last, now.timeIntervalSince(last.date) <= 6 else { return nil }
        return last.bpm
    }

    func resetSamples() {
        samples = []
    }

    /// Werte ab `start` (für Ø/Max beim Sichern).
    func samples(since start: Date) -> [HeartRatePoint] {
        samples.filter { $0.date >= start }
    }

    func connect() {
        wantsConnection = true
        guard let central else {
            // Erst hier entsteht der Manager – iOS fragt dann einmalig nach Bluetooth.
            central = CBCentralManager(delegate: self, queue: .main)
            state = .connecting
            return
        }
        handleState(central.state)
    }

    func disconnect() {
        wantsConnection = false
        searchTimeout?.cancel()
        endFallback()
        central?.stopScan()
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        state = .idle
    }

    /// Gemerktes Gerät vergessen und neu suchen (z.B. anderer Gurt).
    func forgetDevice() {
        disconnect()
        UserDefaults.standard.removeObject(forKey: Self.savedDeviceKey)
        UserDefaults.standard.removeObject(forKey: Self.savedNameKey)
        deviceName = nil
        connect()
    }

    // MARK: Ablauf

    private func handleState(_ managerState: CBManagerState) {
        switch managerState {
        case .poweredOn:
            if wantsConnection { startConnecting() }
        case .poweredOff:
            state = .poweredOff
        case .unauthorized:
            state = .unauthorized
        case .unsupported:
            state = .unsupported
        default:
            break
        }
    }

    private func startConnecting() {
        guard let central, peripheral == nil else { return }
        // 1. Gemerktes Gerät direkt verbinden (wartet, bis es in Reichweite ist und sendet).
        if let id = savedDeviceID, let known = central.retrievePeripherals(withIdentifiers: [id]).first {
            attach(known)
            // Parallel suchen – meldet sich das gemerkte Gerät nicht, nach 8 s ein gefundenes nehmen.
            central.scanForPeripherals(withServices: [Self.serviceID])
            fallbackTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled, let self else { return }
                self.fallbackArmed = true
                self.switchToFallback()
            }
            return
        }
        // 2. Schon mit dem iPhone verbunden (z.B. über eine andere App)?
        if let connected = central.retrieveConnectedPeripherals(withServices: [Self.serviceID]).first {
            attach(connected)
            return
        }
        // 3. Suchen.
        state = .searching
        central.scanForPeripherals(withServices: [Self.serviceID])
        searchTimeout?.cancel()
        searchTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, let self, self.state == .searching else { return }
            self.central?.stopScan()
            self.state = .notFound
        }
    }

    private func attach(_ found: CBPeripheral) {
        searchTimeout?.cancel()
        central?.stopScan()
        peripheral = found
        found.delegate = self
        if let name = found.name, !name.isEmpty { deviceName = name }
        state = .connecting
        central?.connect(found)
    }

    private func discovered(_ found: CBPeripheral) {
        guard let current = peripheral else {
            attach(found)
            return
        }
        guard found.identifier != current.identifier else { return }
        fallbackCandidate = found
        if fallbackArmed { switchToFallback() }
    }

    private func switchToFallback() {
        guard state == .connecting, let candidate = fallbackCandidate else { return }
        if let pending = peripheral { central?.cancelPeripheralConnection(pending) }
        peripheral = nil
        endFallback()
        attach(candidate)
    }

    private func endFallback() {
        fallbackTask?.cancel()
        fallbackTask = nil
        fallbackArmed = false
        fallbackCandidate = nil
    }

    private func didConnect(_ connected: CBPeripheral) {
        guard connected.identifier == peripheral?.identifier else {
            // Verspätet verbundenes, bereits verworfenes Gerät wieder trennen.
            central?.cancelPeripheralConnection(connected)
            return
        }
        central?.stopScan()
        endFallback()
        remember(connected)
        connected.discoverServices([Self.serviceID])
    }

    private func remember(_ connected: CBPeripheral) {
        UserDefaults.standard.set(connected.identifier.uuidString, forKey: Self.savedDeviceKey)
        if let name = connected.name, !name.isEmpty {
            deviceName = name
            UserDefaults.standard.set(name, forKey: Self.savedNameKey)
        }
    }

    private func receive(_ data: Data) {
        guard let value = HeartRateMeasurement.bpm(from: data) else { return }
        let point = HeartRatePoint(date: Date(), bpm: value)
        // Nur die letzten 30 Min. behalten – die Aufzeichnung selbst führt `ActiveWorkoutController`.
        if let first = samples.first, point.date.timeIntervalSince(first.date) > 1800 {
            samples.removeFirst(min(samples.count, 300))
        }
        samples.append(point)
        onSample?(point)
        if state != .connected { state = .connected }
    }

    private func lostConnection(_ lost: CBPeripheral) {
        guard lost.identifier == peripheral?.identifier else { return }
        guard wantsConnection else {
            peripheral = nil
            state = .idle
            return
        }
        // Läuft die Einheit noch, sofort wieder verbinden (iOS wartet, bis das Gerät zurück ist).
        state = .connecting
        central?.connect(lost)
    }
}

// Der Manager liefert auf der Main-Queue (siehe `connect()`), daher direkt auf dem MainActor weiter.
extension HeartRateMonitor: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let managerState = central.state
        MainActor.assumeIsolated { self.handleState(managerState) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        MainActor.assumeIsolated { self.discovered(peripheral) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated { self.didConnect(peripheral) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated { self.lostConnection(peripheral) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated { self.lostConnection(peripheral) }
    }
}

extension HeartRateMonitor: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            guard let service = peripheral.services?.first(where: { $0.uuid == Self.serviceID }) else { return }
            peripheral.discoverCharacteristics([Self.measurementID], for: service)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        MainActor.assumeIsolated {
            guard let characteristic = service.characteristics?.first(where: { $0.uuid == Self.measurementID }) else { return }
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value else { return }
        MainActor.assumeIsolated { self.receive(data) }
    }
}

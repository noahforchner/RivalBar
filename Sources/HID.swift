// USB-Zugriff ueber Apples IOKit. Spricht nur mit den Hersteller-Schnittstellen des
// Empfaengers, nicht mit Zeiger oder Tasten.
import Foundation
import IOKit
import IOKit.hid

enum MouseError: LocalizedError {
    case noReceiver, gen2, asleep, noAnswer
    case io(String, IOReturn)

    var errorDescription: String? {
        switch self {
        case .noReceiver:
            return tr("USB-Empfänger nicht gefunden. Die Maus muss im 2,4-GHz-Modus laufen, über Bluetooth lässt sie sich nicht einstellen.",
                      "USB receiver not found. The mouse must be in 2.4 GHz mode. It can’t be configured over Bluetooth.")
        case .gen2:
            return tr("Das ist eine Rival 3 Wireless Gen 2. Diese App unterstützt nur die erste Generation.",
                      "This is a Rival 3 Wireless Gen 2. This app only supports the first generation.")
        case .asleep: return tr("Maus schläft oder ist aus. Kurz bewegen und noch mal versuchen.",
                                "The mouse is asleep or off. Move it briefly and try again.")
        case .noAnswer: return tr("Die Maus antwortet nicht.", "The mouse is not responding.")
        case .io(let what, let code):
            let hex = String(UInt32(bitPattern: code), radix: 16)
            return tr("\(what) fehlgeschlagen (Code 0x\(hex)).", "\(what) failed (code 0x\(hex)).")
        }
    }
}

struct MouseState: Equatable {
    var battery: Int?
    var polling: Int?
    var cpi: CPITable?
    var power: PowerSettings
}

/// Eine kurze Sitzung mit der Maus. Muss komplett auf einem Thread ablaufen.
final class Mouse {
    private let device: IOHIDDevice
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: Proto.reportLength)
    private let mode: CFRunLoopMode = .defaultMode
    private let runLoop: CFRunLoop = CFRunLoopGetCurrent()
    private var inbox: [Bytes] = []
    private var lastWrite = Date.distantPast
    /// Bis dahin kann noch die Antwort auf eine abgelaufene Abfrage eintreffen. Gilt
    /// sitzungsuebergreifend, weil sie auch in die naechste Sitzung fallen kann.
    private static var lateReplyUntil = Date.distantPast

    static func find(product: Int, usagePage: Int) -> IOHIDDevice? {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(manager, matching(product: product, usagePage: usagePage) as CFDictionary)
        guard let found = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, let first = found.first
        else { return nil }
        // Eigene Instanz, unabhaengig vom Manager
        return IOHIDDeviceCreate(kCFAllocatorDefault, IOHIDDeviceGetService(first))
    }

    static func matching(product: Int, usagePage: Int) -> [String: Any] {
        [kIOHIDVendorIDKey: Proto.vendorID, kIOHIDProductIDKey: product,
         kIOHIDDeviceUsagePageKey: usagePage, kIOHIDDeviceUsageKey: 1]
    }

    init() throws {
        guard let device = Mouse.find(product: Proto.productID, usagePage: Proto.commandUsagePage) else {
            buffer.deallocate()
            let gen2 = Mouse.find(product: Proto.productIDGen2, usagePage: Proto.commandUsagePage) != nil
            throw gen2 ? MouseError.gen2 : MouseError.noReceiver
        }
        self.device = device
        let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            buffer.deallocate()
            throw MouseError.io(tr("Öffnen des Empfängers", "Opening the receiver"), result)
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, buffer, Proto.reportLength, { ctx, _, _, _, _, report, length in
            guard let ctx = ctx else { return }
            var bytes = Bytes(UnsafeBufferPointer(start: report, count: length))
            if bytes.count < Proto.reportLength {
                bytes += Bytes(repeating: 0, count: Proto.reportLength - bytes.count)
            }
            Unmanaged<Mouse>.fromOpaque(ctx).takeUnretainedValue().inbox.append(bytes)
        }, context)
        IOHIDDeviceScheduleWithRunLoop(device, runLoop, mode.rawValue)
    }

    func close() {
        IOHIDDeviceUnscheduleFromRunLoop(device, runLoop, mode.rawValue)
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        buffer.deallocate()
    }

    static func session<T>(_ body: (Mouse) throws -> T) throws -> T {
        let mouse = try Mouse()
        defer { mouse.close() }
        return try body(mouse)
    }

    // MARK: Senden und Abfragen

    private func pump(_ seconds: Double) {
        if CFRunLoopRunInMode(mode, seconds, true) == .finished { usleep(5_000) }
    }

    func send(_ report: Bytes) throws {
        // Zwischen zwei Befehlen braucht die Maus mindestens 30 ms
        let wait = 0.03 - Date().timeIntervalSince(lastWrite)
        if wait > 0 { usleep(useconds_t(wait * 1_000_000)) }
        let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0, report, report.count)
        lastWrite = Date()
        guard result == kIOReturnSuccess else { throw MouseError.io(tr("Senden", "Sending"), result) }
    }

    func query(_ report: Bytes) throws -> Bytes {
        // Antworten nennen ihren Befehl nicht. Nach einer Zeitueberschreitung deshalb erst
        // abwarten und verwerfen, sonst gilt eine verspaetete Antwort als Antwort auf diese Abfrage.
        pump(0.002)
        while Date() < Mouse.lateReplyUntil { pump(0.05) }
        inbox.removeAll()
        try send(report)
        let deadline = Date().addingTimeInterval(1)
        while inbox.isEmpty && Date() < deadline { pump(0.05) }
        guard let answer = inbox.first else {
            Mouse.lateReplyUntil = Date().addingTimeInterval(1)
            throw MouseError.noAnswer
        }
        return answer
    }

    func isLinked() throws -> Bool { try query(Proto.queryRadio)[0] == Proto.radioLinked }

    func requireLink() throws {
        guard try isLinked() else { throw MouseError.asleep }
    }

    // MARK: Einstellungen

    func readState() throws -> MouseState {
        try requireLink()
        let battery = Proto.le16(try query(Proto.queryBattery), 0)
        let polling = Int(try query(Proto.queryPolling)[0])
        return MouseState(
            battery: battery <= 100 ? battery : nil,
            polling: Proto.pollingRates.indices.contains(polling) ? Proto.pollingRates[polling] : nil,
            cpi: CPITable(response: try query(Proto.queryCPI)),
            power: PowerSettings(response: try query(Proto.queryPower)))
    }

    func setLighting(_ lighting: Lighting, save: Bool) throws {
        try requireLink()
        for command in lighting.commands { try send(command) }
        if save { try send(Proto.saveToFlash) }
    }

    /// Setzt das gemerkte Licht nach dem Verbinden erneut, aber nicht im Energiesparmodus:
    /// dort soll es aus bleiben.
    func restoreLighting(_ lighting: Lighting) throws {
        try requireLink()
        guard !PowerSettings(response: try query(Proto.queryPower)).highEfficiency else { return }
        try setLighting(lighting, save: false)
    }

    func setPolling(_ hz: Int) throws {
        try requireLink()
        try send(Proto.setPolling(hz))
        usleep(3_000_000)  // die Maus stellt sich kurz um
        try send(Proto.saveToFlash)
    }

    func setCPI(_ table: CPITable) throws {
        try requireLink()
        try send(table.command)
        try send(Proto.saveToFlash)
    }

    func changePower(_ change: (inout PowerSettings) -> Void) throws {
        try requireLink()
        let current = PowerSettings(response: try query(Proto.queryPower))
        var wanted = current
        change(&wanted)
        guard wanted != current else { return }
        try send(wanted.command)
        // Danach trennt die Maus kurz die Funkverbindung: Abbruch und Rueckkehr abwarten
        _ = waitForLink(false, seconds: 3)
        guard waitForLink(true, seconds: 15) else { throw MouseError.asleep }
        try send(Proto.saveToFlash)
    }

    private func waitForLink(_ wanted: Bool, seconds: Double) -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        repeat {
            if ((try? isLinked()) ?? false) == wanted { return true }
            usleep(200_000)
        } while Date() < deadline
        return false
    }
}

/// Meldet, wenn der Empfaenger ein-/ausgesteckt wird, die Maus aufwacht oder die DPI-Taste
/// gedrueckt wird. Laeuft auf dem Haupt-Thread.
final class MouseMonitor {
    /// true = Maus hat sich gerade verbunden
    var onChange: ((Bool) -> Void)?

    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private var events: IOHIDDevice?
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: Proto.reportLength)

    func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerSetDeviceMatching(manager, Mouse.matching(
            product: Proto.productID, usagePage: Proto.eventUsagePage) as CFDictionary)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, _, _, _ in
            guard let ctx = ctx else { return }
            Unmanaged<MouseMonitor>.fromOpaque(ctx).takeUnretainedValue().attach()
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, _, _, _ in
            guard let ctx = ctx else { return }
            Unmanaged<MouseMonitor>.fromOpaque(ctx).takeUnretainedValue().detach()
        }, context)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    }

    private func attach() {
        guard events == nil,
              let device = Mouse.find(product: Proto.productID, usagePage: Proto.eventUsagePage) else { return }
        if IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess {
            events = device
            let context = Unmanaged.passUnretained(self).toOpaque()
            IOHIDDeviceRegisterInputReportCallback(device, buffer, Proto.reportLength, { ctx, _, _, _, _, report, length in
                guard let ctx = ctx, length >= 2 else { return }
                Unmanaged<MouseMonitor>.fromOpaque(ctx).takeUnretainedValue().handle(report[0], report[1])
            }, context)
            IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        }
        onChange?(true)
    }

    private func detach() {
        if let device = events {
            IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
            events = nil
        }
        onChange?(false)
    }

    private func handle(_ code: UInt8, _ value: UInt8) {
        switch code {
        case Proto.eventLink: onChange?(value == Proto.radioLinked)
        case Proto.eventCPI, Proto.eventBattery: onChange?(false)
        default: break
        }
    }
}

// Befehle der SteelSeries Rival 3 Wireless (USB 1038:1830). Reine Byte-Logik, kein USB-Zugriff.
// Protokollwissen aus mousework (MIT, (c) 2026 Marlon Konrad), siehe LICENSE-mousework.txt.
import Foundation

typealias Bytes = [UInt8]

enum Proto {
    static let vendorID = 0x1038
    static let productID = 0x1830
    static let productIDGen2 = 0x1872
    static let reportLength = 64

    static let commandUsagePage = 0xFFC0
    static let eventUsagePage = 0xFF00

    static let read: UInt8 = 0x80
    static let receiver: UInt8 = 0x40

    static let eventCPI: UInt8 = 0x16
    static let eventLink: UInt8 = 0x28
    static let eventBattery: UInt8 = 0x2A
    static let radioLinked: UInt8 = 4

    static func command(_ bytes: Bytes) -> Bytes {
        precondition(bytes.count <= reportLength)
        return bytes + Bytes(repeating: 0, count: reportLength - bytes.count)
    }

    static func u16(_ v: Int) -> Bytes { [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)] }
    static func le16(_ d: Bytes, _ i: Int) -> Int { Int(d[i]) | Int(d[i + 1]) << 8 }

    // Abfragen
    static let queryRadio = command([read | receiver | 0x28])
    static let queryBattery = command([0xAA, 0x01])
    static let queryPolling = command([read | 0x17])
    static let queryCPI = command([read | 0x20])
    static let queryPower = command([read | 0x2B])
    /// Uebernimmt die aktuellen Einstellungen in den Speicher der Maus.
    static let saveToFlash = command([0x09])

    // Polling-Rate
    static let pollingRates = [1000, 500, 250, 125]  // Index = Wert im Protokoll
    static func setPolling(_ hz: Int) -> Bytes {
        command([0x17, UInt8(pollingRates.firstIndex(of: hz)!)])
    }
}

// MARK: - DPI

struct CPITable: Equatable {
    var presets: [Int]
    var active: Int  // ab 1

    static let maxPresets = 5
    static let codes: Bytes = [
        0x00, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x09, 0x0A, 0x0B, 0x0C, 0x0D,
        0x0E, 0x10, 0x11, 0x12, 0x13, 0x14, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x1B,
        0x1D, 0x1E, 0x1F, 0x20, 0x21, 0x23, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2A,
        0x2C, 0x2D, 0x2E, 0x2F, 0x30, 0x32, 0x33, 0x34, 0x35, 0x36, 0x38, 0x39,
        0x3A, 0x3B, 0x3C, 0x3E, 0x3F, 0x40, 0x41, 0x42, 0x44, 0x45, 0x46, 0x47,
        0x48, 0x4A, 0x4B, 0x4C, 0x4D, 0x4E, 0x50, 0x51, 0x52, 0x53, 0x54, 0x56,
        0x57, 0x58, 0x59, 0x5A, 0x5C, 0x5D, 0x5E, 0x5F, 0x60, 0x62, 0x63, 0x64,
        0x65, 0x66, 0x68, 0x69, 0x6A, 0x6B, 0x6C, 0x6E, 0x6F, 0x70, 0x71, 0x72,
        0x74, 0x75, 0x76, 0x77, 0x78, 0x7A, 0x7B, 0x7C, 0x7D, 0x7E, 0x80, 0x81,
        0x82, 0x83, 0x84, 0x86, 0x87, 0x88, 0x89, 0x8A, 0x8C, 0x8D, 0x8E, 0x8F,
        0x90, 0x92, 0x93, 0x94, 0x95, 0x96, 0x98, 0x99, 0x9A, 0x9B, 0x9C, 0x9E,
        0x9F, 0xA0, 0xA1, 0xA2, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xAA, 0xAB, 0xAC,
        0xAD, 0xAE, 0xB0, 0xB1, 0xB2, 0xB3, 0xB4, 0xB5, 0xB6, 0xB7, 0xB8, 0xB9,
        0xBA, 0xBB, 0xBC, 0xBD, 0xBF, 0xC0, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7,
        0xC9, 0xCA, 0xCB, 0xCC, 0xCD, 0xCF, 0xD0, 0xD1, 0xD2, 0xD3, 0xD5, 0xD6,
    ]

    static func isValid(_ cpi: Int) -> Bool { cpi % 100 == 0 && (100...18000).contains(cpi) }

    init(presets: [Int], active: Int) {
        self.presets = presets
        self.active = active
    }

    init?(response r: Bytes) {
        let count = min(Int(r[0]), Self.maxPresets)
        guard count > 0, r[1] > 0 else { return nil }
        presets = (0..<count).map { i in
            let code = Proto.le16(r, 2 + 2 * i)
            if let index = Self.codes.firstIndex(where: { Int($0) == code }) { return (index + 1) * 100 }
            return max(100, 100 * Int(Double(code) * 0.8))
        }
        active = min(Int(r[1]), count)
    }

    var command: Bytes {
        var data: Bytes = [0x20, UInt8(presets.count), UInt8(active)]
        for cpi in presets { data += Proto.u16(Int(Self.codes[cpi / 100 - 1])) }
        return Proto.command(data)
    }
}

// MARK: - Energie

struct PowerSettings: Equatable {
    var highEfficiency: Bool
    var movementSaving: UInt8  // 0 = Licht bleibt bei Bewegung an, 100 = Licht aus bei Bewegung
    var idleLightingSeconds: Int
    var idleSleepSeconds: Int

    init(highEfficiency: Bool, movementSaving: UInt8, idleLightingSeconds: Int, idleSleepSeconds: Int) {
        self.highEfficiency = highEfficiency
        self.movementSaving = movementSaving
        self.idleLightingSeconds = idleLightingSeconds
        self.idleSleepSeconds = idleSleepSeconds
    }

    init(response r: Bytes) {
        self.init(highEfficiency: r[0] != 0, movementSaving: r[1],
                  idleLightingSeconds: Proto.le16(r, 2), idleSleepSeconds: Proto.le16(r, 4))
    }

    var command: Bytes {
        Proto.command([0x2B, highEfficiency ? 1 : 0, movementSaving]
            + Proto.u16(idleLightingSeconds) + Proto.u16(idleSleepSeconds))
    }
}

// MARK: - Beleuchtung

enum Lighting: Equatable {
    case off
    case steady(UInt8, UInt8, UInt8)
    case factory  // oranges Pulsieren

    /// Zum Merken in den App-Einstellungen; die Maus kann ihr Licht nicht zurueckmelden.
    var stored: String {
        switch self {
        case .off: return "off"
        case .factory: return "factory"
        case .steady(let r, let g, let b): return String(format: "%02x%02x%02x", r, g, b)
        }
    }

    init?(stored: String?) {
        guard let stored = stored else { return nil }
        switch stored {
        case "off": self = .off
        case "factory": self = .factory
        default:
            guard stored.count == 6, let v = UInt32(stored, radix: 16) else { return nil }
            self = .steady(UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF))
        }
    }

    private var record: Bytes {
        let sections: [Bytes]  // Rot, Gruen, Blau, Dauer
        var hold: UInt8 = 1
        switch self {
        case .off: sections = [[0, 0, 0, 0]]
        case .steady(let r, let g, let b): sections = [[r, g, b, 0]]
        case .factory:
            sections = [[255, 55, 0, 0], [0, 0, 0, 127], [255, 55, 0, 124], [255, 55, 0, 2]]
            hold = 0
        }
        var rec = Bytes(repeating: 0, count: 92)
        rec.replaceSubrange(0..<2, with: Proto.u16(10_000))  // Dauer
        rec[16] = hold
        rec[24] = UInt8(sections.count)
        rec.replaceSubrange(25..<28, with: sections[0][0..<3])
        for (i, section) in sections.enumerated() {
            rec.replaceSubrange((28 + 4 * i)..<(32 + 4 * i), with: section)
        }
        return rec
    }

    /// Effekt in zwei Teilen hochladen, uebernehmen, dem Mausrad zuweisen.
    var commands: [Bytes] {
        let rec = record
        var out: [Bytes] = []
        for offset in stride(from: 0, to: rec.count, by: 48) {
            let chunk = Bytes(rec[offset..<min(offset + 48, rec.count)])
            out.append(Proto.command([0x03, 0] + Proto.u16(offset) + Proto.u16(chunk.count) + chunk))
        }
        out.append(Proto.command([0x05, 0, 0x10, 0xFF, 0, 0, 0, 0] + Proto.u16(rec.count)))
        out.append(Proto.command([0x1C, 0] + Proto.u16(85) + Proto.u16(270) + [1]))
        return out
    }
}

// MARK: - Selbsttest

enum SelfTest {
    /// Vergleicht die erzeugten Befehle mit Referenzbytes aus mousework.
    static func failures() -> [String] {
        func hex(_ commands: [Bytes]) -> String {
            commands.map { $0.map { String(format: "%02x", $0) }.joined() }.joined(separator: " ")
        }
        let table = CPITable(presets: [400, 800, 1600], active: 2)
        let power = PowerSettings(highEfficiency: true, movementSaving: 100,
                                  idleLightingSeconds: 300, idleSleepSeconds: 1200)
        let checks: [(String, String, String)] = [
            ("Licht aus", hex(Lighting.off.commands),
             "03000000300010270000000000000000000000000000010000000000000001000000000000000000000000000000000000000000000000000000000000000000 030030002c0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 050010ff000000005c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 1c0055000e0101000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
            ("Licht fest", hex(Lighting.steady(1, 2, 255).commands),
             "030000003000102700000000000000000000000000000100000000000000010102ff0102ff000000000000000000000000000000000000000000000000000000 030030002c0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 050010ff000000005c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 1c0055000e0101000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
            ("Licht Werk", hex(Lighting.factory.commands),
             "03000000300010270000000000000000000000000000000000000000000004ff3700ff3700000000007fff37007cff3700020000000000000000000000000000 030030002c0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 050010ff000000005c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 1c0055000e0101000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
            ("DPI", hex([table.command]),
             "20030204000900120000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
            ("Energie", hex([power.command]),
             "2b01642c01b004000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
            ("Polling", hex([1000, 500, 250, 125].map(Proto.setPolling)),
             "17000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 17010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 17020000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 17030000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
            ("Abfragen", hex([Proto.queryRadio, Proto.queryBattery, Proto.queryPolling, Proto.queryCPI, Proto.queryPower, Proto.saveToFlash]),
             "e8000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 aa010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 97000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 a0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 ab000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 09000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"),
        ]
        var failed = checks.filter { $0.1 != $0.2 }.map { $0.0 }
        if CPITable.codes.count != 180 { failed.append("DPI-Tabelle") }
        if CPITable(response: Bytes(table.command.dropFirst())) != table { failed.append("DPI lesen") }
        if PowerSettings(response: Bytes(power.command.dropFirst())) != power { failed.append("Energie lesen") }
        for light in [Lighting.off, .factory, .steady(1, 2, 255)] where Lighting(stored: light.stored) != light {
            failed.append("Licht merken")
        }
        return failed
    }
}

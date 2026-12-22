// Das Fenster, das sich ueber das Symbol in der Menueleiste oeffnet.
import SwiftUI

struct PanelView: View {
    @ObservedObject var model: AppModel
    let editCPI: () -> Void
    let openSetup: () -> Void

    static let colors: [(name: String, light: Lighting, color: Color)] = [
        (tr("Weiß", "White"), .steady(255, 255, 255), .white),
        (tr("Rot", "Red"), .steady(255, 0, 0), Color(red: 1, green: 0.22, blue: 0.2)),
        ("Orange", .steady(255, 55, 0), Color(red: 1, green: 0.5, blue: 0.1)),
        (tr("Gelb", "Yellow"), .steady(255, 180, 0), Color(red: 1, green: 0.82, blue: 0.1)),
        (tr("Grün", "Green"), .steady(0, 255, 0), Color(red: 0.2, green: 0.82, blue: 0.3)),
        (tr("Türkis", "Turquoise"), .steady(0, 255, 200), Color(red: 0.15, green: 0.83, blue: 0.75)),
        (tr("Blau", "Blue"), .steady(0, 0, 255), Color(red: 0.2, green: 0.4, blue: 1)),
        (tr("Violett", "Purple"), .steady(160, 0, 255), Color(red: 0.65, green: 0.3, blue: 1)),
    ]
    private static let minutes = [1, 2, 3, 5, 10, 15, 20]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let mouse = model.mouse {
                Group {
                    light(mouse.power)
                    if let table = mouse.cpi { sensitivity(table) }
                    polling(mouse)
                    energy(mouse.power)
                }
                .disabled(model.busy)
            } else {
                hint
            }
            footer
        }
        .padding(14)
        .frame(width: 320)
    }

    // MARK: Kopf und Fuss

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 40, height: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Rival 3 Wireless").font(.headline)
                HStack(spacing: 5) {
                    if model.busy {
                        ProgressView().controlSize(.mini)
                    } else {
                        Circle().fill(model.mouse == nil ? Color.orange : .green).frame(width: 7, height: 7)
                    }
                    Text(status).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let level = model.mouse?.battery { BatteryView(level: level) }
        }
    }

    private var status: String {
        if model.busy { return tr("Wird übertragen …", "Sending…") }
        switch model.connection {
        case .ready: return tr("Verbunden", "Connected")
        case .searching: return tr("Wird gesucht …", "Searching…")
        case .asleep: return tr("Schläft oder ist aus", "Asleep or off")
        case .noReceiver: return tr("Empfänger nicht gefunden", "Receiver not found")
        case .gen2: return tr("Nicht unterstützt", "Not supported")
        case .failed: return tr("Fehler", "Error")
        }
    }

    private var hint: some View {
        Card {
            Text(hintText).font(.callout).fixedSize(horizontal: false, vertical: true)
            Button(tr("Verbindung prüfen …", "Check connection…"), action: openSetup)
        }
    }

    private var hintText: String {
        switch model.connection {
        case .searching, .ready: return tr("Die Maus wird gesucht.", "Searching for the mouse.")
        case .asleep: return tr("Beweg die Maus kurz, dann erscheinen hier ihre Einstellungen.",
                                "Move the mouse briefly and its settings will appear here.")
        case .noReceiver: return tr("Steck den USB-Empfänger ein und stell die Maus auf 2,4 GHz.",
                                    "Plug in the USB receiver and set the mouse to 2.4 GHz.")
        case .gen2: return tr("Das ist eine Rival 3 Wireless Gen 2. RivalBar unterstützt nur die erste Generation.",
                              "This is a Rival 3 Wireless Gen 2. RivalBar only supports the first generation.")
        case .failed(let text): return text
        }
    }

    private var footer: some View {
        HStack {
            Menu {
                Toggle(tr("Akkustand in der Menüleiste", "Battery level in menu bar"), isOn: $model.showBattery)
                Toggle(tr("Bei Anmeldung starten", "Start at login"), isOn: Binding(get: { model.startsAtLogin },
                                                             set: { _ in model.toggleLogin() }))
                Divider()
                Button(tr("Verbindung prüfen …", "Check connection…"), action: openSetup)
            } label: {
                Label(tr("Optionen", "Options"), systemImage: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            Spacer()
            Button(tr("Beenden", "Quit")) { NSApp.terminate(nil) }.buttonStyle(.borderless)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    // MARK: Einstellungen

    private func light(_ power: PowerSettings) -> some View {
        Card(tr("Licht", "Light"), "lightbulb") {
            HStack(spacing: 0) {
                swatch(tr("Aus", "Off"), .off) {
                    Circle().fill(Color.primary.opacity(0.08))
                        .overlay(Image(systemName: "power").font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary))
                }
                ForEach(Self.colors, id: \.name) { item in
                    Spacer(minLength: 0)
                    swatch(item.name, item.light) { Circle().fill(item.color) }
                }
                Spacer(minLength: 0)
                swatch(tr("Orange pulsierend (Werkseinstellung)", "Pulsing orange (factory default)"), .factory) {
                    Circle().fill(RadialGradient(colors: [.orange, .orange.opacity(0.15)], center: .center,
                                                 startRadius: 1, endRadius: 11))
                }
            }
            SwitchRow(tr("Bei Bewegung ausschalten", "Turn off while moving"), isOn: power.movementSaving != 0) { on in
                model.setPower { $0.movementSaving = on ? 100 : 0 }
            }
            timeRow(tr("Bei Inaktivität aus nach", "Turn off when idle after"),
                    seconds: power.idleLightingSeconds) { seconds in
                model.setPower { $0.idleLightingSeconds = seconds }
            }
        }
    }

    private func swatch<S: View>(_ name: String, _ light: Lighting, @ViewBuilder _ shape: () -> S) -> some View {
        let selected = model.lighting == light
        return Button { model.setLight(light) } label: {
            shape()
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 1))
                .frame(width: 20, height: 20)
                .padding(3)
                .overlay(Circle().strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func sensitivity(_ table: CPITable) -> some View {
        Card(tr("Empfindlichkeit (DPI)", "Sensitivity (DPI)"), "scope", action: (tr("Bearbeiten", "Edit"), editCPI)) {
            ChoiceBar(options: Array(table.presets.indices), selected: table.active - 1,
                      title: { "\(table.presets[$0])" }) { index in
                model.setCPI(CPITable(presets: table.presets, active: index + 1))
            }
        }
    }

    private func polling(_ mouse: MouseState) -> some View {
        Card(tr("Polling-Rate (Hz)", "Polling rate (Hz)"), "waveform.path") {
            ChoiceBar(options: Array(Proto.pollingRates.reversed()), selected: mouse.polling,
                      title: { "\($0)" }) { model.setPolling($0) }
                .disabled(mouse.power.highEfficiency)
            if mouse.power.highEfficiency {
                Text(tr("Im Energiesparmodus fest auf 125 Hz",
                        "Fixed at 125 Hz while power saving is on")).font(.caption).foregroundStyle(.secondary)
            } else if mouse.polling == 1000 {
                // Gemessen am 22.12.2026: bei 1000 Hz 23 %, bei 500 Hz 27 %, bei 125/250 Hz 29 %.
                // Der Wert kommt so von der Maus, welcher stimmt, ist unbekannt. Daher kein Umrechnen.
                Text(tr("Bei 1000 Hz meldet die Maus einen niedrigeren Akkustand.",
                        "At 1000 Hz, the mouse reports a lower battery level."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func energy(_ power: PowerSettings) -> some View {
        Card(tr("Energie", "Power"), "leaf") {
            SwitchRow(tr("Energiesparmodus", "Power saving"),
                      detail: tr("Licht aus, 125 Hz, sparsamerer Sensor", "Light off, 125 Hz, sensor uses less power"),
                      isOn: power.highEfficiency) { on in
                model.setPower { $0.highEfficiency = on }
            }
            timeRow(tr("Ruhezustand nach", "Sleep after"), seconds: power.idleSleepSeconds) { seconds in
                model.setPower { $0.idleSleepSeconds = seconds }
            }
        }
    }

    /// Verglichen wird in Sekunden. Ein krummer Wert der Maus (z. B. 90 s) steht zusaetzlich in der Liste.
    private func timeRow(_ title: String, seconds: Int, set: @escaping (Int) -> Void) -> some View {
        var options = Self.minutes.map { $0 * 60 }
        if !options.contains(seconds) { options.insert(seconds, at: 0) }
        return HStack {
            Text(title)
            Spacer()
            Picker(title, selection: Binding(get: { seconds }, set: { if $0 != seconds { set($0) } })) {
                ForEach(options, id: \.self) { Text($0 % 60 == 0 ? "\($0 / 60) min" : "\($0) s").tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
        .font(.callout)
    }
}

// MARK: - Bausteine

struct Card<Content: View>: View {
    private let title: String?
    private let symbol: String
    private let action: (String, () -> Void)?
    private let content: Content

    init(_ title: String? = nil, _ symbol: String = "", action: (String, () -> Void)? = nil,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.action = action
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let title = title {
                HStack {
                    Label(title, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if let action = action {
                        Button(action.0, action: action.1).buttonStyle(.link).font(.caption)
                    }
                }
            }
            content
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.055)))
    }
}

struct SwitchRow: View {
    let title: String
    let detail: String?
    let isOn: Bool
    let set: (Bool) -> Void

    init(_ title: String, detail: String? = nil, isOn: Bool, set: @escaping (Bool) -> Void) {
        self.title = title
        self.detail = detail
        self.isOn = isOn
        self.set = set
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout)
                if let detail = detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            Toggle(title, isOn: Binding(get: { isOn }, set: set))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

/// Eine Reihe gleich breiter Knoepfe, von denen einer gewaehlt ist.
struct ChoiceBar<Value: Hashable>: View {
    let options: [Value]
    let selected: Value?
    let title: (Value) -> String
    let choose: (Value) -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 5) {
            ForEach(options, id: \.self) { option in
                let active = option == selected
                Button { choose(option) } label: {
                    Text(title(option))
                        .font(.callout.weight(active ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(active ? Color.white : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(active ? Color.accentColor : Color.primary.opacity(0.07)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .opacity(isEnabled ? 1 : 0.5)
    }
}

struct BatteryView: View {
    let level: Int

    var body: some View {
        HStack(spacing: 6) {
            Text(tr("\(level) %", "\(level)%")).font(.callout.weight(.semibold).monospacedDigit())
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3.5).strokeBorder(Color.primary.opacity(0.35), lineWidth: 1)
                RoundedRectangle(cornerRadius: 2).fill(color)
                    .frame(width: max(2, 22 * CGFloat(level) / 100)).padding(2)
            }
            .frame(width: 26, height: 13)
        }
        .help(tr("Schätzung der Maus. Sie schwankt mit der Polling-Rate.",
                 "Estimated by the mouse. It varies with the polling rate."))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Akku \(level) Prozent", "Battery \(level) percent"))
    }

    private var color: Color { level <= 10 ? .red : level <= 25 ? .orange : .green }
}

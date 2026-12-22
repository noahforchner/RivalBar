// Einrichtungsfenster: zeigt live, ob Empfaenger und Maus erkannt werden.
import AppKit
import SwiftUI

struct SetupView: View {
    enum Mark { case ok, waiting, problem, open }

    @ObservedObject var model: AppModel
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 60, height: 60)
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("Willkommen bei RivalBar", "Welcome to RivalBar")).font(.title2.bold())
                    Text(tr("Für die SteelSeries Rival 3 Wireless (erste Generation)",
                            "For the SteelSeries Rival 3 Wireless (first generation)")).foregroundStyle(.secondary)
                }
            }
            if !model.isInstalled {
                Label(tr("RivalBar läuft noch nicht aus dem Ordner „Programme“. Zieh die App dorthin und öffne sie von dort.",
                         "RivalBar isn’t running from the Applications folder yet. Drag the app there and open it from there."),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 14) {
                row(receiver.0, tr("USB-Empfänger", "USB receiver"), receiver.1)
                row(mouse.0, tr("Maus", "Mouse"), mouse.1)
                row(settings.0, tr("Einstellungen", "Settings"), settings.1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

            Label(tr("Akkustand, Licht und DPI findest du danach oben in der Menüleiste.",
                     "You’ll find battery, light and DPI in the menu bar."), systemImage: "computermouse")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Toggle(tr("Bei Anmeldung starten", "Start at login"),
                       isOn: Binding(get: { model.startsAtLogin }, set: { _ in model.toggleLogin() }))
                    .disabled(!model.isInstalled)
                Spacer()
                Button(model.connection == .ready ? tr("Fertig", "Done") : tr("Später", "Later"), action: close)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 460)
    }

    private var receiver: (Mark, String) {
        switch model.connection {
        case .searching: return (.waiting, tr("Wird gesucht …", "Searching…"))
        case .noReceiver:
            return (.waiting, tr("Nicht gefunden. Steck den USB-Empfänger ein und stell die Maus unten auf 2,4 GHz. Über Bluetooth lässt sie sich nicht einstellen.",
                                 "Not found. Plug in the USB receiver and set the switch under the mouse to 2.4 GHz. It can’t be configured over Bluetooth."))
        case .gen2: return (.problem, tr("Das ist eine Rival 3 Wireless Gen 2. RivalBar unterstützt nur die erste Generation.",
                                         "This is a Rival 3 Wireless Gen 2. RivalBar only supports the first generation."))
        case .failed(let text): return (.problem, text)
        case .asleep, .ready: return (.ok, tr("Erkannt", "Detected"))
        }
    }

    private var mouse: (Mark, String) {
        switch model.connection {
        case .asleep:
            return (.waiting, tr("Noch keine Verbindung. Schalte die Maus ein, stell sie auf 2,4 GHz und beweg sie kurz.",
                                 "Not connected yet. Turn the mouse on, set it to 2.4 GHz and move it briefly."))
        case .ready: return (.ok, tr("Verbunden", "Connected"))
        default: return (.open, tr("Wartet auf den Empfänger", "Waiting for the receiver"))
        }
    }

    private var settings: (Mark, String) {
        guard let state = model.mouse else { return (.open, tr("Wartet auf die Maus", "Waiting for the mouse")) }
        let parts = [state.battery.map { tr("Akku \($0) %", "Battery \($0)%") },
                     state.cpi.map { "\($0.presets[$0.active - 1]) DPI" },
                     state.polling.map { "\($0) Hz" }].compactMap { $0 }
        return (.ok, parts.isEmpty ? tr("Gelesen", "Read") : parts.joined(separator: "  ·  "))
    }

    private func row(_ mark: Mark, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Group {
                switch mark {
                case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                case .problem: Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                case .open: Image(systemName: "circle").foregroundStyle(.tertiary)
                case .waiting: ProgressView().controlSize(.small)
                }
            }
            .frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

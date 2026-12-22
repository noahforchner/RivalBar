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
                    Text("Willkommen bei RivalBar").font(.title2.bold())
                    Text("Für die SteelSeries Rival 3 Wireless (erste Generation)").foregroundStyle(.secondary)
                }
            }
            if !model.isInstalled {
                Label("RivalBar läuft noch nicht aus dem Ordner „Programme“. Zieh die App dorthin und öffne sie von dort.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 14) {
                row(receiver.0, "USB-Empfänger", receiver.1)
                row(mouse.0, "Maus", mouse.1)
                row(settings.0, "Einstellungen", settings.1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

            Label("Akkustand, Licht und DPI findest du danach oben in der Menüleiste.", systemImage: "computermouse")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Toggle("Bei Anmeldung starten", isOn: Binding(get: { model.startsAtLogin }, set: { _ in model.toggleLogin() }))
                    .disabled(!model.isInstalled)
                Spacer()
                Button(model.connection == .ready ? "Fertig" : "Später", action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 460)
    }

    private var receiver: (Mark, String) {
        switch model.connection {
        case .searching: return (.waiting, "Wird gesucht …")
        case .noReceiver:
            return (.waiting, "Nicht gefunden. Steck den USB-Empfänger ein und stell die Maus unten auf 2,4 GHz. Über Bluetooth lässt sie sich nicht einstellen.")
        case .gen2: return (.problem, "Das ist eine Rival 3 Wireless Gen 2. RivalBar unterstützt nur die erste Generation.")
        case .failed(let text): return (.problem, text)
        case .asleep, .ready: return (.ok, "Erkannt")
        }
    }

    private var mouse: (Mark, String) {
        switch model.connection {
        case .asleep:
            return (.waiting, "Noch keine Verbindung. Schalte die Maus ein, stell sie auf 2,4 GHz und beweg sie kurz.")
        case .ready: return (.ok, "Verbunden")
        default: return (.open, "Wartet auf den Empfänger")
        }
    }

    private var settings: (Mark, String) {
        guard let state = model.mouse else { return (.open, "Wartet auf die Maus") }
        let parts = [state.battery.map { "Akku \($0) %" },
                     state.cpi.map { "\($0.presets[$0.active - 1]) DPI" },
                     state.polling.map { "\($0) Hz" }].compactMap { $0 }
        return (.ok, parts.isEmpty ? "Gelesen" : parts.joined(separator: "  ·  "))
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

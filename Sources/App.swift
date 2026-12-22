import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let model = AppModel()
    private var changes: AnyCancellable?
    private var setupWindow: NSWindow?
    private var setupTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        quitOtherCopies()

        statusItem.button?.image = NSImage(systemSymbolName: "computermouse", accessibilityDescription: "RivalBar")
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)

        let panel = NSHostingController(rootView: PanelView(
            model: model,
            editCPI: { [weak self] in self?.editCPI() },
            openSetup: { [weak self] in self?.showSetup() }))
        panel.sizingOptions = .preferredContentSize
        popover.contentViewController = panel
        popover.behavior = .transient

        model.onError = { [weak self] title, text in self?.showAlert(title, text) }
        // objectWillChange kommt vor der Aenderung, deshalb erst im naechsten Durchlauf zeichnen
        changes = model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in
            self?.updateStatusItem()
        }
        updateStatusItem()
        model.start()
        if !UserDefaults.standard.bool(forKey: "setupDone") { showSetup() }
    }

    /// Nach einem Update kann die alte Version noch laufen. Zwei Kopien wuerden sich an der Maus stoeren.
    private func quitOtherCopies() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: id) where app != .current {
            app.terminate()
        }
    }

    // MARK: Menueleiste

    private func updateStatusItem() {
        let level = model.showBattery ? model.mouse?.battery : nil
        statusItem.button?.title = level.map { tr(" \($0) %", " \($0)%") } ?? ""
    }

    @objc private func togglePanel() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        model.updateLogin()
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    // MARK: Einrichtung

    private func showSetup() {
        popover.performClose(nil)
        if setupWindow == nil {
            let view = SetupView(model: model, close: { [weak self] in self?.setupWindow?.close() })
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = tr("RivalBar einrichten", "Set up RivalBar")
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            setupWindow = window
        }
        setupTimer?.invalidate()
        setupTimer = Timer.scheduledTimer(timeInterval: 2, target: model, selector: #selector(AppModel.refresh),
                                          userInfo: nil, repeats: true)
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        setupWindow?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        setupTimer?.invalidate()
        setupTimer = nil
        UserDefaults.standard.set(true, forKey: "setupDone")
    }

    // MARK: Dialoge

    private func editCPI() {
        popover.performClose(nil)
        let table = model.mouse?.cpi
        let alert = NSAlert()
        alert.messageText = tr("DPI-Stufen", "DPI levels")
        alert.informativeText = tr("1 bis 5 Werte mit Komma getrennt, je 100 bis 18000 in Hunderterschritten. Die Taste hinter dem Mausrad schaltet sie durch.",
                                   "1 to 5 values separated by commas, each from 100 to 18000 in steps of 100. The button behind the scroll wheel cycles through them.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = (table?.presets ?? [800, 1600]).map(String.init).joined(separator: ", ")
        alert.accessoryView = field
        alert.addButton(withTitle: tr("Übernehmen", "Apply"))
        alert.addButton(withTitle: tr("Abbrechen", "Cancel"))
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let parts = field.stringValue.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let values = parts.compactMap { Int($0) }
        let presets = Array(Set(values)).sorted()
        guard values.count == parts.count, (1...CPITable.maxPresets).contains(presets.count),
              presets.allSatisfy(CPITable.isValid) else {
            showAlert(tr("Ungültige Werte", "Invalid values"), tr("Beispiel: 400, 800, 1600", "Example: 400, 800, 1600"))
            return
        }
        let current = table.map { $0.presets[$0.active - 1] }
        let active = (current.flatMap { presets.firstIndex(of: $0) } ?? 0) + 1
        model.setCPI(CPITable(presets: presets, active: active))
    }

    private func showAlert(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

@main
@MainActor
enum Main {
    static let delegate = AppDelegate()

    static func main() {
        if CommandLine.arguments.contains("--selftest") {
            let failed = SelfTest.failures()
            let names = failed.joined(separator: ", ")
            print(failed.isEmpty ? tr("Selbsttest: OK", "Self-test: OK")
                : tr("Selbsttest fehlgeschlagen: \(names)", "Self-test failed: \(names)"))
            exit(failed.isEmpty ? 0 : 1)
        }
        if CommandLine.arguments.contains("--status") {
            do {
                print(try Mouse.session { try $0.readState() })
                exit(0)
            } catch {
                print(error.localizedDescription)
                exit(1)
            }
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        app.run()
    }
}

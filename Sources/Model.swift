// Zustand der App und alle Aktionen an der Maus. Die Ansichten zeigen nur an, was hier steht.
import AppKit
import ServiceManagement

enum Connection: Equatable {
    case searching, noReceiver, gen2, asleep
    case ready
    case failed(String)

    init(_ error: Error) {
        switch error as? MouseError {
        case .noReceiver: self = .noReceiver
        case .gen2: self = .gen2
        case .asleep, .noAnswer: self = .asleep
        default: self = .failed(error.localizedDescription)
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var connection = Connection.searching
    @Published var mouse: MouseState?
    @Published var busy = false
    @Published var startsAtLogin = false
    @Published var lighting: Lighting? {
        didSet { defaults.set(lighting?.stored, forKey: "lighting") }
    }
    @Published var showBattery: Bool {
        didSet { defaults.set(showBattery, forKey: "showBattery") }
    }

    /// Zeigt eine Fehlermeldung (Titel, Text)
    var onError: (String, String) -> Void = { _, _ in }

    /// false, solange die App noch aus dem DMG oder einem temporaeren Ordner laeuft
    let isInstalled: Bool = {
        let path = Bundle.main.bundlePath
        return !path.hasPrefix("/Volumes/") && !path.contains("/AppTranslocation/")
    }()

    private let monitor = MouseMonitor()
    private let worker = DispatchQueue(label: "RivalBar.maus", qos: .userInitiated)
    private let defaults: UserDefaults
    private var pending = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lighting = Lighting(stored: defaults.string(forKey: "lighting"))
        showBattery = defaults.object(forKey: "showBattery") as? Bool ?? true
    }

    func start() {
        updateLogin()
        monitor.onChange = { [weak self] connected in
            MainActor.assumeIsolated { self?.mouseChanged(connected: connected) }
        }
        monitor.start()
        refresh()
        Timer.scheduledTimer(timeInterval: 600, target: self, selector: #selector(refresh),
                             userInfo: nil, repeats: true)
    }

    // MARK: Aktionen

    /// Fragt nur, wenn nichts anderes laeuft, damit sich keine Abfragen anstauen.
    @objc func refresh() {
        guard pending == 0 else { return }
        run(userInitiated: false) { _ in }
    }

    func setLight(_ light: Lighting) {
        run(userInitiated: true, { try $0.setLighting(light, save: true) }, onSuccess: { [weak self] in
            self?.lighting = light
        })
    }

    func setPolling(_ hz: Int) {
        guard hz != mouse?.polling else { return }
        run(userInitiated: true, { try $0.setPolling(hz) })
    }

    func setCPI(_ table: CPITable) {
        guard table != mouse?.cpi else { return }
        run(userInitiated: true, { try $0.setCPI(table) })
    }

    func setPower(_ change: @escaping @Sendable (inout PowerSettings) -> Void) {
        run(userInitiated: true, { try $0.changePower(change) })
    }

    func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            onError(tr("Autostart konnte nicht geändert werden", "Couldn’t change the login setting"),
                    error.localizedDescription)
        }
        updateLogin()
    }

    func updateLogin() { startsAtLogin = SMAppService.mainApp.status == .enabled }

    // MARK: Maus

    private func mouseChanged(connected: Bool) {
        // Beim Verbinden das gewaehlte Licht erneut setzen (ohne den Speicher zu beschreiben),
        // falls die Maus es nach dem Aus- und Einschalten vergessen hat.
        let light = connected ? lighting : nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.run(userInitiated: false) { mouse in
                if let light = light { try mouse.restoreLighting(light) }
            }
        }
    }

    private func run(userInitiated: Bool, _ work: @escaping @Sendable (Mouse) throws -> Void,
                     onSuccess: @escaping () -> Void = {}) {
        if userInitiated { busy = true }
        pending += 1
        worker.async {
            let result = Result<MouseState, Error> {
                try Mouse.session { mouse in
                    try work(mouse)
                    return try mouse.readState()
                }
            }
            DispatchQueue.main.async { self.finish(result, userInitiated, onSuccess) }
        }
    }

    private func finish(_ result: Result<MouseState, Error>, _ userInitiated: Bool, _ onSuccess: () -> Void) {
        pending -= 1
        if userInitiated { busy = false }
        switch result {
        case .success(let state):
            if mouse != state { mouse = state }
            if connection != .ready { connection = .ready }
            onSuccess()
        case .failure(let error):
            if mouse != nil { mouse = nil }
            let now = Connection(error)
            if connection != now { connection = now }
            if userInitiated { onError(tr("Das hat nicht geklappt", "That didn’t work"), error.localizedDescription) }
        }
    }
}

import ArgumentParser
import CoreGraphics
import Foundation

struct RunCommand: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "run",
        abstract: "Remap input until stopped.",
        discussion: """
        Reloads the config when the file changes or on SIGHUP. A config with errors
        on reload is ignored and the last good one stays in force. Events no rule
        matches always pass through unchanged.
        """
    )

    @OptionGroup var globals: GlobalOptions
    @OptionGroup var config: ConfigOption

    mutating func run() throws {
        globals.apply()
        // Check everything before touching input: on any failure, no tap exists
        // and input works as normal.
        let rules: [Rule] = try config.load()
        guard Permissions.accessibility else {
            throw RebindError.permissionMissing("Accessibility")
        }
        if !Permissions.inputMonitoring, rules.contains(where: { if case .key = $0.trigger { true } else { false } }) {
            Printer.warning("Without Input Monitoring access, key rules won't match. Run `rebind permissions --open`.")
        }

        let daemon: Daemon = try .init(path: config.path, rules: rules)
        Printer.ohai("rebind is running with \(Printer.count(rules.count, "rule")) from \(config.path.path)")
        withExtendedLifetime(daemon) {
            RunLoop.main.run()
        }
    }
}

/// The running remapper: the tap, the matcher, config reloads and the permission watchdog.
final class Daemon {
    /// How often to check the config file and the permission.
    private static let pollInterval: TimeInterval = 1

    /// The config file.
    private let path: URL
    /// The rules and held triggers.
    private var matcher: Matcher
    /// The front app.
    private let front: FrontApp = .init()
    /// The event tap, once created.
    private var tap: EventTap?
    /// Signal sources, kept alive.
    private var signals: [DispatchSourceSignal] = []
    /// The config file's last modification date.
    private var configDate: Date?
    /// The poll timer.
    private var timer: Timer?

    /// Start remapping.
    init(path: URL, rules: [Rule]) throws {
        self.path = path
        matcher = Matcher(rules: rules)
        configDate = Self.modificationDate(of: path)
        tap = try EventTap(types: [.otherMouseDown, .otherMouseUp, .keyDown, .keyUp], listenOnly: false) { [unowned self] type, event in
            handle(type: type, event: event)
        }
        watchSignals()
        timer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [unowned self] _ in
            poll()
        }
    }

    /// Decide on one event. Anything unexpected lets the event through.
    private func handle(type: CGEventType, event: CGEvent) -> CGEvent? {
        guard let input = InputEvent(type: type, event: event) else {
            return event
        }
        switch matcher.decide(input, frontApp: front.bundleID) {
        case .pass:
            return event
        case let .replace(spec, down):
            guard let replacement = Poster.keyEvent(spec, down: down) else {
                return event
            }
            Printer.debug("\(input) -> \(spec.description) \(down ? "down" : "up")")
            replacement.post(tap: .cgSessionEventTap)
            return nil
        }
    }

    /// Reload the config if it changed, and stop if the permission went away.
    private func poll() {
        guard Permissions.accessibility else {
            Printer.error(RebindError.permissionMissing("Accessibility").description)
            shutdown(status: EXIT_FAILURE)
            return
        }
        let date: Date? = Self.modificationDate(of: path)
        if date != configDate {
            configDate = date
            reload()
        }
    }

    /// Load the config again. On any error the current rules stay.
    private func reload() {
        do {
            matcher.rules = try ConfigFile.load(at: path)
            Printer.ohai("Reloaded \(Printer.count(matcher.rules.count, "rule")) from \(path.path)")
        } catch {
            Printer.warning("\(path.path): \(error). Keeping the rules already loaded.")
        }
    }

    /// SIGHUP reloads; SIGINT and SIGTERM remove the tap and exit.
    private func watchSignals() {
        for (number, action) in [(SIGHUP, reload), (SIGINT, { self.shutdown(status: EXIT_SUCCESS) }), (SIGTERM, { self.shutdown(status: EXIT_SUCCESS) })] {
            signal(number, SIG_IGN)
            let source: DispatchSourceSignal = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler(handler: action)
            source.resume()
            signals.append(source)
        }
    }

    /// Remove the tap, then exit.
    private func shutdown(status: Int32) {
        timer?.invalidate()
        tap?.stop()
        tap = nil
        exit(status)
    }

    /// A file's modification date, or nil if it doesn't exist.
    private static func modificationDate(of url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}

import ArgumentParser
import Foundation

struct PermissionsCommand: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "permissions",
        abstract: "Show whether rebind has the access it needs, and help grant it.",
        discussion: """
        rebind needs Accessibility (to replace events) and Input Monitoring (to see keys).
        macOS grants these to the program that runs rebind: your terminal app when you run
        it by hand, rebind itself when it runs as a LaunchAgent. Grant both for the agent.
        """
    )

    @OptionGroup var globals: GlobalOptions

    @Flag(name: .shortAndLong, help: "Ask macOS for access and open System Settings where it's missing.")
    var open: Bool = false

    mutating func run() throws {
        globals.apply()
        let checks: [(String, Bool, URL?)] = [
            ("Accessibility", Permissions.accessibility, Permissions.accessibilityPane),
            ("Input Monitoring", Permissions.inputMonitoring, Permissions.inputMonitoringPane)
        ]
        Printer.ohai("Permissions for \(Self.executablePath)")
        for (name, granted, _) in checks {
            Printer.log("    \(name): \(granted ? "granted" : "not granted")")
        }
        let missing: [(String, Bool, URL?)] = checks.filter { !$0.1 }
        guard !missing.isEmpty else {
            return
        }
        guard open else {
            Printer.log("Run `rebind permissions --open` to grant access.")
            throw ExitCode.failure
        }
        Permissions.request()
        for (name, _, pane) in missing {
            Printer.log("Opening System Settings > Privacy & Security > \(name). Turn rebind on there.")
            Permissions.open(pane)
        }
        Printer.log("If rebind isn't listed, press + and choose \(Self.executablePath).")
    }

    /// This binary's path, with symlinks resolved.
    static var executablePath: String {
        Bundle.main.executableURL?.resolvingSymlinksInPath().path ?? CommandLine.arguments[0]
    }
}

import ArgumentParser
import Foundation

struct InstallAgentCommand: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "install-agent",
        abstract: "Run rebind at login, as a user LaunchAgent.",
        discussion: """
        Writes ~/Library/LaunchAgents/com.maximlevey.rebind.plist, which runs
        `rebind run` from a path that stays the same across Homebrew upgrades, and
        loads it. Output goes to ~/Library/Logs/rebind/rebind.log.
        """
    )

    @OptionGroup var globals: GlobalOptions
    @OptionGroup var config: ConfigOption

    @Option(help: "The binary the agent runs. Default: this one, through Homebrew's opt link.")
    var binary: String?

    mutating func run() throws {
        globals.apply()
        _ = try config.load()
        let path: String = binary ?? LaunchAgent.stablePath(for: PermissionsCommand.executablePath)
        let plist: [String: Any] = LaunchAgent.plist(binary: path, config: config.config.map { _ in config.path.path })

        Printer.oh1("Installing the LaunchAgent")
        Printer.log("    \(LaunchAgent.plistURL.path)")
        Printer.log("    runs \(path) run")
        try FileManager.default.createDirectory(at: LaunchAgent.plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: LaunchAgent.logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data: Data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: LaunchAgent.plistURL, options: .atomic)

        try LaunchAgent.launchctl(["bootout", "\(LaunchAgent.domain)/\(LaunchAgent.label)"], allowing: [0, 3, 5, 36, 113])
        try LaunchAgent.launchctl(["bootstrap", LaunchAgent.domain, LaunchAgent.plistURL.path])
        Printer.success("The agent is loaded.")
        if !Permissions.accessibility || !Permissions.inputMonitoring {
            Printer.warning("Grant access to \(path) itself: run `rebind permissions --open`.")
        }
    }
}

struct UninstallAgentCommand: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "uninstall-agent",
        abstract: "Stop the LaunchAgent and remove its property list."
    )

    @OptionGroup var globals: GlobalOptions

    mutating func run() throws {
        globals.apply()
        Printer.oh1("Removing the LaunchAgent")
        try LaunchAgent.launchctl(["bootout", "\(LaunchAgent.domain)/\(LaunchAgent.label)"], allowing: [0, 3, 5, 36, 113])
        if FileManager.default.fileExists(atPath: LaunchAgent.plistURL.path) {
            try FileManager.default.removeItem(at: LaunchAgent.plistURL)
            Printer.log("    removed \(LaunchAgent.plistURL.path)")
        }
        Printer.success("The agent is removed.")
    }
}

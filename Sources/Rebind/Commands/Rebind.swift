import ArgumentParser
import Foundation

@main
struct Rebind: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "rebind",
        abstract: "Customise your keyboard and mouse on macOS from a config file.",
        discussion: """
        Common usage:
            rebind listen                Show key names and button numbers as you press them
            rebind check                 Validate the config file
            rebind permissions --open    Grant the access rebind needs
            rebind run                   Remap input until stopped
            rebind install-agent         Run rebind at login
        """,
        version: "0.1.0",
        subcommands: [
            RunCommand.self,
            ListenCommand.self,
            CheckCommand.self,
            PermissionsCommand.self,
            InstallAgentCommand.self,
            UninstallAgentCommand.self
        ]
    )

    /// Parse, run, and show rebind's own errors with a red `Error:` label and no usage text.
    static func main() {
        do {
            var command: ParsableCommand = try parseAsRoot()
            try command.run()
        } catch let error as RebindError {
            Printer.error(error.description)
            exit(withError: ExitCode.failure)
        } catch {
            exit(withError: error)
        }
    }
}

struct GlobalOptions: ParsableArguments {
    @Flag(name: .shortAndLong, help: "Enable verbose output.")
    var verbose: Bool = false

    @Flag(name: .shortAndLong, help: "Enable debug output (or set REBIND_DEBUG=1).")
    var debug: Bool = false

    /// Apply these options to the global Printer state.
    func apply() {
        Printer.isVerbose = verbose || debug
        Printer.isDebug = debug || ProcessInfo.processInfo.environment["REBIND_DEBUG"] == "1"
    }
}

struct ConfigOption: ParsableArguments {
    @Option(name: .shortAndLong, help: "Config file (or set REBIND_CONFIG). Default: $XDG_CONFIG_HOME/rebind/config.")
    var config: String?

    /// The config file's path.
    var path: URL {
        ConfigFile.resolvePath(flagValue: config)
    }

    /// Load the rules, or throw a ``RebindError``.
    func load() throws -> [Rule] {
        do {
            return try ConfigFile.load(at: path)
        } catch let error as ConfigError {
            throw RebindError.config(path: path.path, error)
        }
    }
}

import ArgumentParser
import Foundation

struct CheckCommand: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "check",
        abstract: "Validate the config file."
    )

    @OptionGroup var globals: GlobalOptions
    @OptionGroup var config: ConfigOption

    mutating func run() throws {
        globals.apply()
        let path: URL = config.path
        guard FileManager.default.fileExists(atPath: path.path) else {
            Printer.error("No config found at \(path.path).")
            Printer.log("Create it with rules like these:\n")
            Printer.log(ConfigFile.example)
            throw ExitCode.failure
        }
        let text: String = try String(contentsOf: path, encoding: .utf8)
        let result: (rules: [Rule], errors: [ConfigError]) = ConfigFile.parse(text)
        guard result.errors.isEmpty else {
            for error in result.errors {
                Printer.error("\(path.path): \(error)")
            }
            throw ExitCode.failure
        }
        Printer.ohai("\(path.path) is valid", result.rules.map { "    \(describe($0))" })
        if result.rules.isEmpty {
            Printer.warning("The config has no rules, so rebind will change nothing.")
        }
    }

    /// A rule as one line of text.
    private func describe(_ rule: Rule) -> String {
        let trigger: String = switch rule.trigger {
        case let .button(number): "button \(number)"
        case let .key(spec): "key \(spec.description)"
        }
        let action: String = switch rule.action {
        case let .key(spec): "key \(spec.description)"
        }
        let scope: String = rule.app.map { " in \($0)" } ?? ""
        return "\(trigger) -> \(action)\(scope)"
    }
}

import Foundation

/// Finds, reads and parses the config file.
///
/// One rule per line: `<trigger> <action> [app=<bundle id>]`, with `#` comments.
///
///     key f5         key cmd+r
///     button 3       key cmd+up     app=com.apple.finder
enum ConfigFile {
    /// The config path: `$XDG_CONFIG_HOME/rebind/config`, else `~/.config/rebind/config`.
    static func defaultPath(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        let base: URL = if let xdg = environment["XDG_CONFIG_HOME"], xdg.hasPrefix("/") {
            URL(fileURLWithPath: xdg)
        } else {
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config")
        }
        return base.appendingPathComponent("rebind").appendingPathComponent("config")
    }

    /// The path from a flag, `REBIND_CONFIG`, or the default.
    static func resolvePath(flagValue: String?, environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        if let value = flagValue ?? environment["REBIND_CONFIG"], !value.isEmpty {
            return URL(fileURLWithPath: (value as NSString).expandingTildeInPath)
        }
        return defaultPath(environment: environment)
    }

    /// Read and parse a config file. Throws every problem found, one per line.
    static func load(at path: URL) throws -> [Rule] {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw ConfigError.notFound(path: path.path)
        }
        let text: String = try String(contentsOf: path, encoding: .utf8)
        let result: (rules: [Rule], errors: [ConfigError]) = parse(text)
        if let first = result.errors.first {
            throw result.errors.count == 1 ? first : ConfigError.message(result.errors.map(\.description).joined(separator: "\n"))
        }
        return result.rules
    }

    /// Parse config text into rules, collecting every error rather than stopping at the first.
    static func parse(_ text: String) -> (rules: [Rule], errors: [ConfigError]) {
        var rules: [Rule] = []
        var errors: [ConfigError] = []
        var seen: [String: Int] = [:]
        for (index, raw) in text.components(separatedBy: .newlines).enumerated() {
            let number: Int = index + 1
            let content: String = raw.components(separatedBy: "#").first ?? ""
            let words: [String] = content.split(whereSeparator: \.isWhitespace).map(String.init)
            guard !words.isEmpty else {
                continue
            }
            do {
                let rule: Rule = try parseRule(words, line: number)
                let key: String = "\(rule.trigger) \(rule.app ?? "*")"
                if let earlier = seen[key] {
                    throw ConfigError.message("same trigger and app as line \(earlier)")
                }
                seen[key] = number
                rules.append(rule)
            } catch let ConfigError.message(text) {
                errors.append(.line(number, text))
            } catch {
                errors.append(.line(number, "\(error)"))
            }
        }
        return (rules, errors)
    }

    /// The example config shown when there is none.
    static let example: String = """
    # rebind config: one rule per line.
    #   <trigger>      <action>        [app=<bundle id>]
    # Find key names and button numbers with `rebind listen`. Rules without app= work in every app.
    key f5             key cmd+r
    key cmd+shift+d    key cmd+opt+d   app=com.apple.finder
    button 3           key cmd+up
    """

    /// One rule from the words of a line.
    private static func parseRule(_ words: [String], line: Int) throws -> Rule {
        guard words.count >= 4 else {
            throw ConfigError.message("expected `<trigger> <value> <action> <value>`, such as `button 3 key cmd+up`")
        }
        let trigger: Trigger = try parseTrigger(kind: words[0], value: words[1])
        let action: Action = try parseAction(kind: words[2], value: words[3])
        var app: String?
        for option in words.dropFirst(4) {
            let pair: [Substring] = option.split(separator: "=", maxSplits: 1)
            guard pair.count == 2, !pair[1].isEmpty else {
                throw ConfigError.message("expected `name=value`, got \"\(option)\"")
            }
            switch pair[0] {
            case "app":
                app = String(pair[1])
            default:
                throw ConfigError.message("unknown option \"\(pair[0])\" (known: app)")
            }
        }
        return Rule(trigger: trigger, action: action, app: app, line: line)
    }

    /// A trigger from its kind and value.
    private static func parseTrigger(kind: String, value: String) throws -> Trigger {
        switch kind {
        case "button":
            guard let number = Int(value), number >= 0, number < 32 else {
                throw ConfigError.message("button number must be 0-31, got \"\(value)\"")
            }
            guard number > 1 else {
                throw ConfigError.message("buttons 0 (left) and 1 (right) can't be remapped, so the mouse always keeps working")
            }
            return .button(number)
        case "key":
            return try .key(KeySpec.parse(value))
        default:
            throw ConfigError.message("unknown trigger \"\(kind)\" (known: button, key)")
        }
    }

    /// An action from its kind and value.
    private static func parseAction(kind: String, value: String) throws -> Action {
        switch kind {
        case "key":
            return try .key(KeySpec.parse(value))
        default:
            throw ConfigError.message("unknown action \"\(kind)\" (known: key)")
        }
    }
}

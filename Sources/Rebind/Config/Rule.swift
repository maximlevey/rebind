import CoreGraphics
import Foundation

/// What a rule matches.
enum Trigger: Hashable {
    /// A mouse button, by number (0 is left, 1 right, 2 middle, 3 and up the extra buttons).
    case button(Int)
    /// A key with exactly these modifiers.
    case key(KeySpec)
}

/// What a rule does. New kinds (such as running a command) are new cases.
enum Action: Hashable {
    /// Press a key or shortcut. Held for as long as the trigger is held.
    case key(KeySpec)
}

/// One line of the config: a trigger, an action and optional scopes.
struct Rule: Equatable {
    /// What it matches.
    let trigger: Trigger
    /// What it does.
    let action: Action
    /// Only in this app (bundle ID), if set.
    let app: String?
    /// The config line it came from.
    let line: Int
}

/// A problem with the config file.
enum ConfigError: Error, Equatable, CustomStringConvertible {
    /// A problem without a line.
    case message(String)
    /// A problem on a line.
    case line(Int, String)
    /// No config file.
    case notFound(path: String)

    var description: String {
        switch self {
        case let .message(text):
            text
        case let .line(number, text):
            "line \(number): \(text)"
        case let .notFound(path):
            "No config found at \(path). Run `rebind check` for an example."
        }
    }
}

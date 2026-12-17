import Foundation

/// Errors shown to the user with a red `Error:` label.
enum RebindError: Error, Equatable, CustomStringConvertible {
    /// The event tap couldn't be created (almost always a missing permission).
    case tapFailed
    /// A permission is missing.
    case permissionMissing(String)
    /// The config is invalid.
    case config(path: String, ConfigError)
    /// launchctl failed.
    case launchd(String)
    /// Anything else.
    case general(String)

    var description: String {
        switch self {
        case .tapFailed:
            "Cannot watch input events. Run `rebind permissions` to check access."
        case let .permissionMissing(name):
            "rebind doesn't have \(name) access. Run `rebind permissions --open` to grant it."
        case let .config(path, error):
            "\(path): \(error)"
        case let .launchd(message):
            "launchctl: \(message)"
        case let .general(message):
            message
        }
    }
}

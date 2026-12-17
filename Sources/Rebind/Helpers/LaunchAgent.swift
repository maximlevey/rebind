import Foundation

/// The user LaunchAgent that runs `rebind run` at login.
enum LaunchAgent {
    /// The job's label.
    static let label: String = "com.maximlevey.rebind"

    /// Where the property list goes.
    static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    /// Where the agent writes its output.
    static var logURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/rebind/rebind.log")
    }

    /// A path to the binary that stays the same across upgrades.
    ///
    /// Homebrew installs into a versioned Cellar folder, which changes on every upgrade;
    /// `<prefix>/opt/rebind` always points at the current version.
    static func stablePath(for executable: String) -> String {
        let parts: [String] = executable.components(separatedBy: "/Cellar/rebind/")
        guard parts.count == 2, let slash = parts[1].firstIndex(of: "/") else {
            return executable
        }
        return "\(parts[0])/opt/rebind\(parts[1][slash...])"
    }

    /// The property list for a binary and an optional config path.
    static func plist(binary: String, config: String?) -> [String: Any] {
        var arguments: [String] = [binary, "run"]
        if let config {
            arguments += ["--config", config]
        }
        return [
            "Label": label,
            "ProgramArguments": arguments,
            "RunAtLoad": true,
            // Restart after a crash, but not after a clean exit (such as a config error).
            "KeepAlive": ["SuccessfulExit": false],
            "ThrottleInterval": 10,
            "ProcessType": "Interactive",
            "StandardOutPath": logURL.path,
            "StandardErrorPath": logURL.path
        ]
    }

    /// The current user's GUI domain, for example `gui/501`.
    static var domain: String {
        "gui/\(getuid())"
    }

    /// Run launchctl; throw on a non-zero status unless it's allowed.
    @discardableResult
    static func launchctl(_ arguments: [String], allowing allowed: Set<Int32> = [0]) throws -> Int32 {
        let result: Subprocess.Result = try Subprocess.run("/bin/launchctl", arguments)
        guard allowed.contains(result.status) else {
            throw RebindError.launchd(result.output.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return result.status
    }
}

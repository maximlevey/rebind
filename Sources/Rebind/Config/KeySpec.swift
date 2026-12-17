import CoreGraphics
import Foundation

/// Modifier keys in a shortcut.
struct Modifiers: OptionSet, Hashable {
    /// The raw bits.
    let rawValue: Int

    /// Command.
    static let command: Modifiers = .init(rawValue: 1 << 0)
    /// Shift.
    static let shift: Modifiers = .init(rawValue: 1 << 1)
    /// Option.
    static let option: Modifiers = .init(rawValue: 1 << 2)
    /// Control.
    static let control: Modifiers = .init(rawValue: 1 << 3)

    /// Names accepted in a config file, and the modifier each means.
    static let names: [String: Modifiers] = [
        "cmd": .command, "command": .command,
        "shift": .shift,
        "opt": .option, "option": .option, "alt": .option,
        "ctrl": .control, "control": .control
    ]

    /// The modifiers set in an event's flags. Caps Lock, Fn and keypad flags are ignored.
    init(flags: CGEventFlags) {
        var mods: Modifiers = []
        if flags.contains(.maskCommand) { mods.insert(.command) }
        if flags.contains(.maskShift) { mods.insert(.shift) }
        if flags.contains(.maskAlternate) { mods.insert(.option) }
        if flags.contains(.maskControl) { mods.insert(.control) }
        self = mods
    }

    /// Build from raw bits.
    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The event flags for these modifiers.
    var flags: CGEventFlags {
        var flags: CGEventFlags = []
        if contains(.command) { flags.insert(.maskCommand) }
        if contains(.shift) { flags.insert(.maskShift) }
        if contains(.option) { flags.insert(.maskAlternate) }
        if contains(.control) { flags.insert(.maskControl) }
        return flags
    }

    /// The modifiers as written in a config file, such as `cmd+shift`.
    var description: String {
        [(Modifiers.control, "ctrl"), (.option, "opt"), (.shift, "shift"), (.command, "cmd")]
            .filter { contains($0.0) }
            .map(\.1)
            .joined(separator: "+")
    }
}

/// A key and its modifiers, such as `cmd+up`.
struct KeySpec: Hashable {
    /// The virtual key code.
    let code: CGKeyCode
    /// The modifiers held with it.
    let modifiers: Modifiers

    /// Parse `mod+mod+key`. The key is a name from ``KeyCodes`` or a number, such as `0x7E` or `126`.
    static func parse(_ text: String) throws -> KeySpec {
        let parts: [String] = text.lowercased().split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        guard let keyName = parts.last, !keyName.isEmpty else {
            throw ConfigError.message("missing key in \"\(text)\"")
        }
        var mods: Modifiers = []
        for name in parts.dropLast() {
            guard let mod = Modifiers.names[name] else {
                throw ConfigError.message("unknown modifier \"\(name)\" in \"\(text)\"")
            }
            mods.insert(mod)
        }
        guard let code = KeyCodes.code(for: keyName) else {
            throw ConfigError.message("unknown key name \"\(keyName)\"")
        }
        return KeySpec(code: code, modifiers: mods)
    }

    /// As written in a config file, such as `cmd+up`.
    var description: String {
        let key: String = KeyCodes.name(for: code) ?? String(code)
        return modifiers.isEmpty ? key : "\(modifiers.description)+\(key)"
    }
}

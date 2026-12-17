import CoreGraphics
import Foundation

/// Names for virtual key codes (ANSI layout).
enum KeyCodes {
    /// Every name and its key code.
    static let table: [String: CGKeyCode] = {
        var table: [String: CGKeyCode] = [
            "a": 0x00, "s": 0x01, "d": 0x02, "f": 0x03, "h": 0x04, "g": 0x05, "z": 0x06, "x": 0x07,
            "c": 0x08, "v": 0x09, "b": 0x0B, "q": 0x0C, "w": 0x0D, "e": 0x0E, "r": 0x0F, "y": 0x10,
            "t": 0x11, "1": 0x12, "2": 0x13, "3": 0x14, "4": 0x15, "6": 0x16, "5": 0x17, "=": 0x18,
            "9": 0x19, "7": 0x1A, "-": 0x1B, "8": 0x1C, "0": 0x1D, "]": 0x1E, "o": 0x1F, "u": 0x20,
            "[": 0x21, "i": 0x22, "p": 0x23, "l": 0x25, "j": 0x26, "'": 0x27, "k": 0x28, ";": 0x29,
            "\\": 0x2A, ",": 0x2B, "/": 0x2C, "n": 0x2D, "m": 0x2E, ".": 0x2F, "`": 0x32,
            "return": 0x24, "tab": 0x30, "space": 0x31, "delete": 0x33, "escape": 0x35,
            "forwarddelete": 0x75, "home": 0x73, "end": 0x77, "pageup": 0x74, "pagedown": 0x79,
            "left": 0x7B, "right": 0x7C, "down": 0x7D, "up": 0x7E, "help": 0x72
        ]
        let functionKeys: [CGKeyCode] = [
            0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65, 0x6D,
            0x67, 0x6F, 0x69, 0x6B, 0x71, 0x6A, 0x40, 0x4F, 0x50, 0x5A
        ]
        for (index, code) in functionKeys.enumerated() {
            table["f\(index + 1)"] = code
        }
        table["esc"] = 0x35
        table["enter"] = 0x24
        table["backspace"] = 0x33
        return table
    }()

    /// The preferred name for each key code.
    private static let names: [CGKeyCode: String] = {
        var names: [CGKeyCode: String] = [:]
        for (name, code) in table.sorted(by: { $0.key < $1.key }) where names[code] == nil {
            names[code] = name
        }
        names[0x35] = "escape"
        names[0x24] = "return"
        names[0x33] = "delete"
        return names
    }()

    /// The key code for a name, or for a number such as `126` or `0x7E`.
    static func code(for name: String) -> CGKeyCode? {
        if let code = table[name] {
            return code
        }
        if name.hasPrefix("0x") {
            return CGKeyCode(name.dropFirst(2), radix: 16)
        }
        return CGKeyCode(name)
    }

    /// The name of a key code, if it has one.
    static func name(for code: CGKeyCode) -> String? {
        names[code]
    }
}

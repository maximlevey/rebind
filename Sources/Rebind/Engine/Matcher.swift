import CoreGraphics
import Foundation

/// An input event, reduced to what rules match on.
enum InputEvent: Equatable {
    /// A mouse button went down.
    case buttonDown(Int)
    /// A mouse button went up.
    case buttonUp(Int)
    /// A key went down (or repeated).
    case keyDown(KeySpec)
    /// A key went up.
    case keyUp(KeySpec)
}

/// What to do with an event.
enum Decision: Equatable {
    /// Let it through unchanged.
    case pass
    /// Drop it and post this key event instead.
    case replace(KeySpec, down: Bool)
}

/// Decides what happens to each event. Pure apart from remembering held triggers.
///
/// A trigger that went down replaced is always replaced on the way up too, with the
/// same action, even if the rules or the front app changed in between. So no key is
/// left held down and no stray "up" reaches an app.
struct Matcher {
    /// The rules in force.
    var rules: [Rule]
    /// Buttons held down whose press was replaced, and the action used.
    private var heldButtons: [Int: KeySpec] = [:]
    /// Key codes held down whose press was replaced, and the action used.
    private var heldKeys: [CGKeyCode: KeySpec] = [:]

    /// A matcher for these rules.
    init(rules: [Rule]) {
        self.rules = rules
    }

    /// Decide what to do with an event, given the front app's bundle ID.
    mutating func decide(_ event: InputEvent, frontApp: String?) -> Decision {
        switch event {
        case let .buttonDown(number):
            guard let spec = match(.button(number), frontApp: frontApp) else {
                return .pass
            }
            heldButtons[number] = spec
            return .replace(spec, down: true)
        case let .buttonUp(number):
            guard let spec = heldButtons.removeValue(forKey: number) else {
                return .pass
            }
            return .replace(spec, down: false)
        case let .keyDown(key):
            if let spec = heldKeys[key.code] {
                return .replace(spec, down: true)
            }
            guard let spec = match(.key(key), frontApp: frontApp) else {
                return .pass
            }
            heldKeys[key.code] = spec
            return .replace(spec, down: true)
        case let .keyUp(key):
            guard let spec = heldKeys.removeValue(forKey: key.code) else {
                return .pass
            }
            return .replace(spec, down: false)
        }
    }

    /// The action for a trigger: a rule for the front app wins over one for every app.
    private func match(_ trigger: Trigger, frontApp: String?) -> KeySpec? {
        let candidates: [Rule] = rules.filter { $0.trigger == trigger && ($0.app == nil || $0.app == frontApp) }
        guard let rule = candidates.first(where: { $0.app != nil }) ?? candidates.first else {
            return nil
        }
        switch rule.action {
        case let .key(spec):
            return spec
        }
    }
}

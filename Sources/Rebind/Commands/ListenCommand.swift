import AppKit
import ArgumentParser
import CoreGraphics
import Foundation

struct ListenCommand: ParsableCommand {
    static let configuration: CommandConfiguration = .init(
        commandName: "listen",
        abstract: "Print the key names and button numbers of input events, to find what to map.",
        discussion: "Changes nothing. Press Control-C to stop."
    )

    @OptionGroup var globals: GlobalOptions

    mutating func run() throws {
        globals.apply()
        if !Permissions.inputMonitoring {
            Printer.warning("Without Input Monitoring access only mouse buttons are shown. Run `rebind permissions --open`.")
        }
        let front: FrontApp = .init()
        let tap: EventTap = try .init(types: [.otherMouseDown, .keyDown], listenOnly: true) { type, event in
            if let input = InputEvent(type: type, event: event) {
                Printer.log(Self.line(for: input, app: front.bundleID))
            }
            return event
        }
        Printer.ohai("Listening: press keys or buttons, Control-C to stop")
        withExtendedLifetime(tap) {
            RunLoop.main.run()
        }
    }

    /// One line for an event, written the way the config file wants it.
    static func line(for event: InputEvent, app: String?) -> String {
        let trigger: String = switch event {
        case let .buttonDown(number), let .buttonUp(number):
            "button \(number)"
        case let .keyDown(spec), let .keyUp(spec):
            "key \(spec.description)    (code \(spec.code))"
        }
        return "\(trigger)    app=\(app ?? "?")"
    }
}

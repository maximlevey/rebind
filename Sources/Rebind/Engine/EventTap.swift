import AppKit
import CoreGraphics
import Foundation

/// A session event tap on the main run loop.
///
/// The callback hands each event to a handler and never blocks. If macOS turns
/// the tap off (it was too slow, or secure input), it is turned straight back on.
final class EventTap {
    /// Marks events rebind posts, so its own tap lets them through.
    static let marker: Int64 = 0x72656269 // "rebi"

    /// Returns the event to deliver, or nil to drop it.
    typealias Handler = (CGEventType, CGEvent) -> CGEvent?

    /// The handler for every event.
    private let handler: Handler
    /// The tap's mach port.
    private var port: CFMachPort?
    /// Its run loop source.
    private var source: CFRunLoopSource?

    /// A tap for these event types. `listenOnly` can't drop or change events.
    init(types: [CGEventType], listenOnly: Bool, handler: @escaping Handler) throws {
        self.handler = handler
        let mask: CGEventMask = types.reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) }
        let refcon: UnsafeMutableRawPointer = Unmanaged.passUnretained(self).toOpaque()
        guard
            let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: listenOnly ? .listenOnly : .defaultTap,
                eventsOfInterest: mask,
                callback: eventTapCallback,
                userInfo: refcon
            ) else {
            throw RebindError.tapFailed
        }
        self.port = port
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    deinit {
        stop()
    }

    /// Remove the tap. Input goes straight to apps again.
    func stop() {
        if let port {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        port = nil
        source = nil
    }

    /// Handle one event from the callback.
    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port {
                Printer.debug("Event tap was turned off (\(type.rawValue)); turning it back on")
                CGEvent.tapEnable(tap: port, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.marker {
            return Unmanaged.passUnretained(event)
        }
        guard let result = handler(type, event) else {
            return nil
        }
        return Unmanaged.passUnretained(result)
    }
}

/// The C callback: forwards to the ``EventTap`` in `refcon`.
private func eventTapCallback(
    proxy _: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else {
        return Unmanaged.passUnretained(event)
    }
    let tap: EventTap = Unmanaged<EventTap>.fromOpaque(refcon).takeUnretainedValue()
    return tap.handle(type: type, event: event)
}

extension InputEvent {
    /// The input event for a CGEvent, or nil for one rules never match.
    init?(type: CGEventType, event: CGEvent) {
        switch type {
        case .otherMouseDown:
            self = .buttonDown(Int(event.getIntegerValueField(.mouseEventButtonNumber)))
        case .otherMouseUp:
            self = .buttonUp(Int(event.getIntegerValueField(.mouseEventButtonNumber)))
        case .keyDown, .keyUp:
            let spec: KeySpec = .init(
                code: CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode)),
                modifiers: Modifiers(flags: event.flags)
            )
            self = type == .keyDown ? .keyDown(spec) : .keyUp(spec)
        default:
            return nil
        }
    }
}

/// Posts replacement key events.
enum Poster {
    /// A key event for a spec, marked as rebind's own.
    static func keyEvent(_ spec: KeySpec, down: Bool) -> CGEvent? {
        let source: CGEventSource? = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: spec.code, keyDown: down) else {
            return nil
        }
        // Modifiers go on the event as flags, never as separate modifier presses,
        // so a modifier can't be left held down.
        event.flags = spec.modifiers.flags
        event.setIntegerValueField(.eventSourceUserData, value: EventTap.marker)
        return event
    }
}

/// The front app's bundle ID, kept up to date from workspace notifications.
final class FrontApp {
    /// The bundle ID, or nil if unknown.
    private(set) var bundleID: String?
    /// The notification observer.
    private var observer: NSObjectProtocol?

    /// Start watching.
    init() {
        bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let app: NSRunningApplication? = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.bundleID = app?.bundleIdentifier
        }
    }

    deinit {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }
}

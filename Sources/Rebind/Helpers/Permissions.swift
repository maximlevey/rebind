import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// The privacy permissions rebind needs, and the System Settings panes for them.
enum Permissions {
    /// Accessibility: needed to change and drop events and to post new ones.
    static var accessibility: Bool {
        AXIsProcessTrusted()
    }

    /// Input Monitoring: needed to see key events.
    static var inputMonitoring: Bool {
        CGPreflightListenEventAccess()
    }

    /// The Accessibility pane.
    static let accessibilityPane: URL? = .init(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")

    /// The Input Monitoring pane.
    static let inputMonitoringPane: URL? = .init(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")

    /// Ask macOS to add rebind to both lists (shows its prompts once per binary).
    static func request() {
        let options: CFDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        _ = CGRequestListenEventAccess()
    }

    /// Open a pane in System Settings.
    static func open(_ pane: URL?) {
        guard let pane else {
            return
        }
        NSWorkspace.shared.open(pane)
    }
}

@testable import Rebind
import XCTest

final class ConfigFileTests: XCTestCase {
    func testParsesButtonAndKeyRules() {
        let result = ConfigFile.parse("""
        # comment
        button 3   key cmd+up
        key shift+f5   key cmd+r   app=com.google.Chrome   # trailing comment
        """)
        XCTAssertEqual(result.errors, [])
        XCTAssertEqual(result.rules.count, 2)
        XCTAssertEqual(result.rules[0].trigger, .button(3))
        XCTAssertEqual(result.rules[0].action, .key(KeySpec(code: 0x7E, modifiers: .command)))
        XCTAssertEqual(result.rules[0].line, 2)
        XCTAssertEqual(result.rules[1].app, "com.google.Chrome")
    }

    func testReportsEveryErrorWithItsLine() {
        let result = ConfigFile.parse("""
        button 3 key cmd+nope
        button 1 key a
        key a shell ls
        button 4 key a colour=red
        """)
        XCTAssertEqual(result.rules, [])
        XCTAssertEqual(result.errors.count, 4)
        XCTAssertEqual(result.errors[0], .line(1, "unknown key name \"nope\""))
        XCTAssertTrue(result.errors[1].description.hasPrefix("line 2: buttons 0 (left) and 1 (right)"))
        XCTAssertTrue(result.errors[2].description.contains("unknown action \"shell\""))
        XCTAssertTrue(result.errors[3].description.contains("unknown option \"colour\""))
    }

    func testRejectsDuplicateTriggerForSameApp() {
        let result = ConfigFile.parse("button 3 key a\nbutton 3 key b\nbutton 3 key c app=x")
        XCTAssertEqual(result.rules.count, 2)
        XCTAssertEqual(result.errors, [.line(2, "same trigger and app as line 1")])
    }

    func testExampleIsValid() {
        XCTAssertEqual(ConfigFile.parse(ConfigFile.example).errors, [])
    }

    func testPathRespectsXDGAndOverrides() {
        XCTAssertEqual(ConfigFile.defaultPath(environment: ["XDG_CONFIG_HOME": "/x"]).path, "/x/rebind/config")
        XCTAssertTrue(ConfigFile.defaultPath(environment: [:]).path.hasSuffix("/.config/rebind/config"))
        XCTAssertTrue(ConfigFile.defaultPath(environment: ["XDG_CONFIG_HOME": "relative"]).path.hasSuffix("/.config/rebind/config"))
        XCTAssertEqual(ConfigFile.resolvePath(flagValue: nil, environment: ["REBIND_CONFIG": "/c"]).path, "/c")
        XCTAssertEqual(ConfigFile.resolvePath(flagValue: "/f", environment: ["REBIND_CONFIG": "/c"]).path, "/f")
    }
}

final class KeySpecTests: XCTestCase {
    func testParsesNamesNumbersAndModifiers() throws {
        XCTAssertEqual(try KeySpec.parse("CMD+Shift+A"), KeySpec(code: 0x00, modifiers: [.command, .shift]))
        XCTAssertEqual(try KeySpec.parse("f12").code, 0x6F)
        XCTAssertEqual(try KeySpec.parse("0x7e").code, 0x7E)
        XCTAssertEqual(try KeySpec.parse("ctrl+126").code, 0x7E)
        XCTAssertThrowsError(try KeySpec.parse("hyper+a"))
        XCTAssertThrowsError(try KeySpec.parse("cmd+"))
    }

    func testDescriptionRoundTrips() throws {
        for text in ["cmd+up", "ctrl+opt+shift+cmd+escape", "f5", "return"] {
            XCTAssertEqual(try KeySpec.parse(text).description, text)
        }
    }

    func testModifiersIgnoreFnAndCapsLock() {
        XCTAssertEqual(Modifiers(flags: [.maskCommand, .maskSecondaryFn, .maskAlphaShift]), .command)
    }
}

final class MatcherTests: XCTestCase {
    let up: KeySpec = .init(code: 0x7E, modifiers: .command)
    let down: KeySpec = .init(code: 0x7D, modifiers: .command)

    func rules() -> [Rule] {
        [
            Rule(trigger: .button(3), action: .key(up), app: nil, line: 1),
            Rule(trigger: .button(3), action: .key(down), app: "com.apple.finder", line: 2)
        ]
    }

    func testUnmatchedEventsPass() {
        var matcher = Matcher(rules: rules())
        XCTAssertEqual(matcher.decide(.buttonDown(4), frontApp: nil), .pass)
        XCTAssertEqual(matcher.decide(.buttonUp(4), frontApp: nil), .pass)
        XCTAssertEqual(matcher.decide(.keyDown(up), frontApp: nil), .pass)
        XCTAssertEqual(matcher.decide(.buttonUp(3), frontApp: nil), .pass)
    }

    func testButtonDownAndUpArePaired() {
        var matcher = Matcher(rules: rules())
        XCTAssertEqual(matcher.decide(.buttonDown(3), frontApp: "x"), .replace(up, down: true))
        XCTAssertEqual(matcher.decide(.buttonUp(3), frontApp: "x"), .replace(up, down: false))
    }

    func testAppRuleWinsOverGlobalRule() {
        var matcher = Matcher(rules: rules())
        XCTAssertEqual(matcher.decide(.buttonDown(3), frontApp: "com.apple.finder"), .replace(down, down: true))
    }

    func testUpUsesTheSameActionAfterAppOrRulesChange() {
        var matcher = Matcher(rules: rules())
        _ = matcher.decide(.buttonDown(3), frontApp: "com.apple.finder")
        matcher.rules = []
        XCTAssertEqual(matcher.decide(.buttonUp(3), frontApp: "other"), .replace(down, down: false))
        XCTAssertEqual(matcher.decide(.buttonUp(3), frontApp: "other"), .pass)
    }

    func testKeyRuleNeedsExactModifiersAndRepeats() {
        let trigger: KeySpec = .init(code: 0x60, modifiers: .shift)
        var matcher = Matcher(rules: [Rule(trigger: .key(trigger), action: .key(up), app: nil, line: 1)])
        XCTAssertEqual(matcher.decide(.keyDown(KeySpec(code: 0x60, modifiers: [])), frontApp: nil), .pass)
        XCTAssertEqual(matcher.decide(.keyDown(trigger), frontApp: nil), .replace(up, down: true))
        // Repeats and the release still match after Shift is let go.
        XCTAssertEqual(matcher.decide(.keyDown(KeySpec(code: 0x60, modifiers: [])), frontApp: nil), .replace(up, down: true))
        XCTAssertEqual(matcher.decide(.keyUp(KeySpec(code: 0x60, modifiers: [])), frontApp: nil), .replace(up, down: false))
    }
}

final class LaunchAgentTests: XCTestCase {
    func testStablePathUsesHomebrewOptLink() {
        XCTAssertEqual(LaunchAgent.stablePath(for: "/opt/homebrew/Cellar/rebind/0.1.0/bin/rebind"), "/opt/homebrew/opt/rebind/bin/rebind")
        XCTAssertEqual(LaunchAgent.stablePath(for: "/usr/local/Cellar/rebind/1.2.3_1/bin/rebind"), "/usr/local/opt/rebind/bin/rebind")
        XCTAssertEqual(LaunchAgent.stablePath(for: "/Users/x/.local/bin/rebind"), "/Users/x/.local/bin/rebind")
    }

    func testPlistRunsTheDaemonAndThrottlesRestarts() {
        let plist = LaunchAgent.plist(binary: "/b/rebind", config: "/c")
        XCTAssertEqual(plist["ProgramArguments"] as? [String], ["/b/rebind", "run", "--config", "/c"])
        XCTAssertEqual(plist["ThrottleInterval"] as? Int, 10)
        XCTAssertEqual(plist["KeepAlive"] as? [String: Bool], ["SuccessfulExit": false])
    }
}

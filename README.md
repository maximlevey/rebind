# rebind

[![Latest GitHub release](https://img.shields.io/github/release/maximlevey/rebind.svg)](https://github.com/maximlevey/rebind/releases)
[![MIT License](https://img.shields.io/github/license/maximlevey/rebind)](LICENSE)
![macOS 12+](https://img.shields.io/badge/macOS-12%2B-blue)

Customise your keyboard and mouse on macOS from a config file.

```sh
brew install maximlevey/tap/rebind
```

`rebind` runs in the background with no menu-bar icon, no window and no driver or kernel extension. It needs macOS 12 or later.

### What does rebind do?

`rebind` remaps keys and shortcuts to other keys and shortcuts, and does the same for extra mouse buttons. Each rule works in every app, unless you limit it to one app. For example:

- make a key such as F5 send a shortcut such as ⌘R
- give a shortcut a different meaning in one app
- make a mouse's side buttons send keyboard shortcuts

Anything your config doesn't name passes through untouched.

## Set it up

1. **Find what to map.** Run `rebind listen` and press the keys and buttons you want to change. It prints each one the way the config file writes it:

   ```console
   $ rebind listen
   ==> Listening: press keys or buttons, Control-C to stop
   key shift+f5    (code 96)    app=com.google.Chrome
   button 3    app=com.apple.finder
   ```

2. **Write the config** at `~/.config/rebind/config`. If you set `$XDG_CONFIG_HOME`, it goes in that folder instead:

   ```
   # <trigger>      <action>        [app=<bundle id>]
   key f5           key cmd+r                              # every app
   key ctrl+left    key opt+left                           # every app
   key cmd+shift+d  key cmd+opt+d   app=com.apple.finder   # Finder only
   button 3         key cmd+up                             # every app
   ```

   A rule without `app=` works in every app.

   Check it with `rebind check`.

3. **Run it at login:**

   ```sh
   rebind install-agent
   rebind permissions --open
   ```

   The second command opens System Settings at the two settings rebind needs: **Accessibility** and **Input Monitoring**. Turn `rebind` on in both, then run `rebind permissions` to confirm.

To stop running it at login, run `rebind uninstall-agent`.

## Config file

One rule per line. A `#` starts a comment.

| Part        | Written as                     | Notes                                                                                       |
| ----------- | ------------------------------ | ------------------------------------------------------------------------------------------- |
| Key          | `key <mods>+<key>`            | Matches only with exactly those modifiers.                                                  |
| Mouse button | `button <n>`                  | 2 is the middle button, 3 and up are side buttons. 0 and 1 (left, right) can't be remapped. |
| Action       | `key <mods>+<key>`            | Held down for as long as the trigger is held.                                               |
| App scope    | `app=<bundle id>`             | Optional. Only when that app is in front, overriding an all-apps rule for the same trigger. |

Modifiers are `cmd`, `shift`, `opt` (or `alt`) and `ctrl`. Keys are letters, digits, punctuation, `f1` to `f20`, `up`, `down`, `left`, `right`, `return`, `tab`, `space`, `delete`, `forwarddelete`, `escape`, `home`, `end`, `pageup` and `pagedown`. You can also use any key code as a number, such as `0x7E`.

`rebind run` reloads the config when you save it, or when it gets `SIGHUP`. If the new config has an error, rebind keeps using the last working one and logs a warning. The LaunchAgent's log is in `~/Library/Logs/rebind/rebind.log`.

## Permissions

macOS asks you to allow two things before any app can change your input:

- **Accessibility** lets rebind replace events and send new ones.
- **Input Monitoring** lets rebind see keys.

macOS gives these permissions to whatever starts rebind. When you run `rebind run` in Terminal, Terminal is what needs them. When rebind runs at login, rebind itself needs them. `rebind permissions` shows which binary it is checking.

**Upgrades keep your permissions.** macOS links the permissions to the binary's code signature. Every rebind release is signed with the same certificate, and the LaunchAgent runs the binary from `$(brew --prefix)/opt/rebind`, a path that doesn't change between versions. So `brew upgrade` keeps them. If you build rebind yourself, each new build has a new signature, so macOS asks again.

**Failing safe.** If the config has an error at startup, or a permission is missing, rebind exits before it touches any input. If you remove a permission while rebind is running, it stops within a second. If macOS turns off rebind's event tap (for example, because the system was too slow), rebind turns it straight back on.

## Contributing

Bug reports and pull requests are welcome.

- Fork the repo and create a branch from `main`.
- Make your change, with tests where it makes sense. Matching and config parsing are plain Swift with no event tap, so they're easy to test.
- Run `make test` and `make lint` (needs [SwiftLint](https://github.com/realm/SwiftLint) and [SwiftFormat](https://github.com/nicklockwood/SwiftFormat)).
- [Open a pull request](https://github.com/maximlevey/rebind/compare) and fill in the template.

To add a new kind of action, such as running a shell command, add a case to `Action` in `Sources/Rebind/Config/Rule.swift`, then handle it in the parser and the matcher. Per-device rules (by vendor and product ID) are planned. macOS input events don't record which device they came from, so this needs IOHID.

For anything larger than a bug fix, [open an issue](https://github.com/maximlevey/rebind/issues) first.

## License

rebind is under the [MIT License](LICENSE).

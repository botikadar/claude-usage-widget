# Claude Usage Widget

![Version](https://img.shields.io/badge/version-1.0.0-blue) ![License: MIT](https://img.shields.io/badge/license-MIT-green) ![macOS 12+](https://img.shields.io/badge/macOS-12%2B-lightgrey)

A small macOS widget that shows how much of your Claude plan limits you have used. It is a floating card that stays above your other windows, so you can check your usage at a glance without opening `/usage` in Claude Code.

```
✳ Claude usage                  MAX
Session · 5h                    42%
███████████░░░░░░░░░░░░░░░░░░░░░░░
resets in 2h 17m
Week · all models               18%
████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░
resets Mon 09:00
                       updated 14:32
```

## Features

- **Live plan limits.** Shows the 5-hour session window and the weekly windows (all models, Opus, Sonnet, and apps, whichever your plan reports) as a percentage used.
- **Reset countdowns.** Each bar shows when its window resets, such as "resets in 2h 17m" or "resets Mon 09:00". The countdown updates every minute.
- **Colour-coded bars.** Green under 50%, amber from 50%, red from 80%.
- **Always on top.** The card floats above all windows, on every desktop (Space), and over full-screen apps.
- **Movable and resizable.** Drag the card anywhere and drag its bottom-right corner to resize it. Its position and size are kept between launches.
- **Click-through lock.** Locking the card pins it in place and lets clicks pass through to the windows underneath.
- **Menu bar control.** A ✳ item in the menu bar lets you refresh, hide or show the card, lock it, reset its position and size, switch "Open at login" on or off, and quit.
- **Open at login.** Turned on automatically the first time the app runs (macOS 13 or later).
- **Multi-monitor aware.** If the screen the card was on is disconnected, the card moves back to the main screen.
- **Plan badge.** Shows your subscription type, such as Pro or Max, in the card's header.
- **Clear status messages.** The card tells you when you are not logged in, your login has expired, the endpoint is rate-limiting you, or there is no connection.
- **No Dock icon.** The app runs as a background accessory with only the menu bar item.
- **No dependencies.** One Swift file and a build script. No Xcode project, package manager or third-party libraries.

## Requirements

- macOS 12 or later (macOS 13 or later for "Open at login")
- Apple's command-line tools, which provide `swiftc`: `xcode-select --install`
- [Claude Code](https://docs.anthropic.com/en/docs/claude-code), installed and logged in with a Claude subscription (Pro or Max)

## Install

```sh
git clone https://github.com/botikadar/claude-usage-widget.git
cd claude-usage-widget
./build.sh
```

`build.sh` does the following:

1. Quits any running copy of the app.
2. Compiles `claude-usage.swift` into `~/Applications/Claude Usage.app`.
3. Writes the app's `Info.plist` and signs the app locally (ad hoc).
4. Starts the app.

Look for ✳ in the menu bar. The card appears in the top-left corner of the screen.

Run `./build.sh` again after you change any settings or update the code.

### First run

The first time the app reads the Keychain, macOS may ask whether it can use the "Claude Code-credentials" item. Choose **Always Allow** so the prompt does not come back on every refresh.

## Usage

| Action | How |
| --- | --- |
| Move the card | Drag it |
| Resize the card | Drag the grip in its bottom-right corner (70% to 250%) |
| Refresh now | ✳ → Refresh now (⌘R) |
| Hide or show the card | ✳ → Hide card / Show card (⌘H) |
| Lock in place (click-through) | ✳ → Lock position (⌘L) |
| Put the card back in the top-left corner at default size | ✳ → Reset position & size |
| Start with macOS | ✳ → Open at login |
| See the installed version | ✳ → the grey "Claude Usage 1.0.0" line above Quit |
| Quit | ✳ → Quit Claude Usage (⌘Q) |

While the card is locked, the resize grip is hidden and the card ignores the mouse. Unlock it from the menu bar to move it again.

## How it works

1. **Reads your login.** Claude Code stores its OAuth login in the macOS Keychain under the service name `Claude Code-credentials`. The app reads that item with the built-in `security` tool and takes the access token and your subscription type from it.
2. **Asks for your usage.** It sends the token to `https://api.anthropic.com/api/oauth/usage`, the same endpoint Claude Code's `/usage` screen uses.
3. **Shows the result.** Each usage window in the response becomes a row with its percentage used and its reset time. The 5-hour session is shown first and the weekly windows follow.
4. **Repeats.** It refreshes every 5 minutes and updates the "resets in …" text every minute in between.

The app never refreshes or changes your login. When the token expires, the card says so. Run any command in Claude Code to renew the token, and the card picks it up on its next refresh.

### Where settings are stored

The card's position, size, and lock state are stored in the app's user defaults (`local.claude-usage`). To clear them:

```sh
defaults delete local.claude-usage
```

## Configuration

The settings are constants at the top of `claude-usage.swift`. Edit them and run `./build.sh` again.

| Setting | Default | Meaning |
| --- | --- | --- |
| `refreshMinutes` | `5` | Minutes between refreshes. Don't go much lower: the endpoint is rate-limited. |
| `marginLeft` | `24` | Starting distance from the left edge of the screen, in points |
| `marginTop` | `40` | Starting distance from the top of the screen, in points (clears the menu bar) |
| `cardWidth` | `260` | Card width at 100% size, in points |
| `cardOpacity` | `0.80` | Background darkness, from 0 to 1 |

## Privacy

- Your token is only sent to `api.anthropic.com`.
- The app does not store the token, write it to disk or log it. It reads the token from the Keychain on every refresh.
- The app collects no analytics and has no other network traffic.

## Troubleshooting

| Card says | What to do |
| --- | --- |
| **Not logged in** | Install Claude Code and run `claude` once to log in. |
| **No token** | The Keychain item exists but holds no token. Log in to Claude Code again. |
| **Login expired** | Run any command in Claude Code to renew the token. The card picks it up on its next refresh. |
| **Rate limited** | The endpoint asked the app to slow down. It retries on the next refresh. |
| **Request failed** | Check your internet connection. The message includes the error or HTTP status. |
| **No usage windows reported** | The endpoint answered but returned no limits for your account. |

If the card is off screen, choose ✳ → Reset position & size.

## Uninstall

1. Choose ✳ → Quit Claude Usage.
2. Run these commands:

```sh
rm -rf ~/Applications/Claude\ Usage.app
defaults delete local.claude-usage
```

If "Open at login" was on, also remove the app from System Settings → General → Login Items.

## Versioning

The current version is in the [`VERSION`](VERSION) file. `build.sh` writes it into the app's `Info.plist`, and the app shows it in the menu bar menu. Releases are tagged in git as `vX.Y.Z` and follow [Semantic Versioning](https://semver.org). See [`CHANGELOG.md`](CHANGELOG.md) for what changed in each version.

To release a new version:

1. Update `VERSION` and add an entry to `CHANGELOG.md`.
2. Commit, then tag the commit: `git tag vX.Y.Z && git push --tags`.

## License

Released under the [MIT License](LICENSE).

## Disclaimer

This is an unofficial tool and is not affiliated with or endorsed by Anthropic. It relies on an undocumented endpoint that may change or stop working without notice.

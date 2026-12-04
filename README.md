# Claude Usage Widget

![Version](https://img.shields.io/badge/version-1.2.0-blue) ![License: MIT](https://img.shields.io/badge/license-MIT-green) ![macOS 12+](https://img.shields.io/badge/macOS-12%2B-lightgrey)

A small macOS widget that shows how much of your Claude plan limits you have used. It is a floating card that stays above your other windows, so you can check your usage at a glance without opening `/usage` in Claude Code.

<p align="center">
  <img src="docs/screenshot.png" alt="The Claude Usage card floating over the desktop, showing 5% of the 5-hour session and 28% of the weekly limit used, with reset times" width="420">
</p>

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
- **Renewal date.** The bottom-left corner shows when the subscription is expected to renew, for example "renews ~Dec 13". If a Claude Code trial is running, or the subscription is not active (past due, canceled), that shows instead. See [Renewal date](#renewal-date) for how it is worked out.
- **Multiple accounts.** Finds every account you are logged in to with Claude Code, for example a personal Max plan and a work Team plan. Pick which one the card shows from the menu bar, or turn on **Show all accounts** to stack them on one card. Stacking is off by default.
- **Clear status messages.** The card tells you when you are not logged in, your login has expired, the endpoint is rate-limiting you, or there is no connection.
- **No Dock icon.** The app runs as a background accessory with only the menu bar item.
- **No dependencies.** One Swift file and a build script. No Xcode project, package manager or third-party libraries.

## Requirements

- macOS 13 or later for the download; macOS 12 or later when you build it yourself ("Open at login" needs macOS 13)
- To build it yourself: Apple's command-line tools, which provide `swiftc`: `xcode-select --install`
- [Claude Code](https://docs.anthropic.com/en/docs/claude-code), installed and logged in with a Claude subscription (Pro or Max)

## Install

### Homebrew

```sh
brew tap botikadar/tap
brew trust --cask botikadar/tap/claude-usage
brew install --cask claude-usage
```

Recent versions of Homebrew only load casks from taps you have trusted, hence the `brew trust` step. The first launch is blocked the same way as a download; see step 3 below. Update with `brew upgrade --cask claude-usage`.

### Download

1. Download `ClaudeUsage-<version>-macOS.zip` from the [latest release](https://github.com/botikadar/claude-usage-widget/releases/latest). It runs on both Apple silicon and Intel Macs.
2. Unzip it and move **Claude Usage.app** to your Applications folder.
3. Open it. The app isn't notarized by Apple, so macOS blocks it the first time. Go to **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the message about Claude Usage.

   Or, in Terminal, clear the download flag and open it:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/Claude Usage.app"
   open "/Applications/Claude Usage.app"
   ```

Each release lists the zip's SHA-256 checksum. To check your download: `shasum -a 256 ClaudeUsage-<version>-macOS.zip`.

### Build from source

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

To build the downloadable zip instead, run `./build.sh --package`. It builds a universal app for Apple silicon and Intel (macOS 13 or later) into `dist/`, zips it, and writes the zip's SHA-256 checksum next to it. Nothing is installed.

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
| Switch account | ✳ → Account → pick an account |
| Show every account at once | ✳ → Account → Show all accounts |
| Add an account | ✳ → Account → How to add an account… (see [Multiple accounts](#multiple-accounts)) |
| Start with macOS | ✳ → Open at login |
| See the installed version | ✳ → the grey "Claude Usage 1.2.0" line above Quit |
| Open this page for help | ✳ → Help on GitHub… |
| Quit | ✳ → Quit Claude Usage (⌘Q) |

While the card is locked, the resize grip is hidden and the card ignores the mouse. Unlock it from the menu bar to move it again.

## Multiple accounts

Claude Code keeps one login per **config folder**. The default folder is `~/.claude`; you choose another by setting `CLAUDE_CONFIG_DIR` when you start Claude Code. Each folder's login is saved in its own Keychain item, and the widget lists all of them.

To add a second account, for example your work account:

```sh
CLAUDE_CONFIG_DIR=~/.claude-work claude
```

Then run `/login` inside it and sign in with the other account. Open ✳ → Account and the new account is listed. Use that same command whenever you want to work as that account; your usual `claude` keeps using `~/.claude`.

**The Account submenu**

<p align="center">
  <img src="docs/account-menu.png" alt="The ✳ menu bar menu with the Account submenu open, listing a Team account in ~/.claude and a Pro account in ~/.claude-personal, plus Show all accounts and How to add an account…" width="620">
</p>

- Each account is listed by email address and plan, for example `you@company.com · Team · ~/.claude-work`. A new account shows its folder name until its email has been looked up.
- Picking an account makes the card show it. Your choice is remembered.
- **Show all accounts** stacks every account on the card, each with its email and plan above its bars. It is off by default; picking a single account turns it off again.
- When more than one account exists, the card shows the email of the account it is displaying under its title.

**Things to know**

- Name extra folders `~/.claude-something` so the menu can show the folder name. Accounts in other folders are labelled `Login <code>` until their email is known.
- Claude Code renews an account's login only while you use that account. An account you have not used for a while shows **Login expired** until you run a command in its folder again. The widget never renews logins itself: a renewed login replaces the old one, and doing that behind Claude Code's back could log you out there.
- Running `/login` with a different account in the same folder replaces that folder's account. The widget notices and updates the name.
- With **Show all accounts** on, each account is refreshed separately every 5 minutes.

## How it works

1. **Finds your logins.** Claude Code stores its OAuth login in the macOS Keychain under the service name `Claude Code-credentials`, or `Claude Code-credentials-<8 characters>` for a folder set with `CLAUDE_CONFIG_DIR` (the characters come from a SHA-256 hash of the folder's path). The app lists those items by name only, which needs no Keychain access, and matches the hashes back to `~/.claude*` folders in your home folder.
1. **Reads a login.** For the account it is showing, the app reads that item with the built-in `security` tool and takes the access token and your subscription type from it. The first time it sees an account, it also asks `https://api.anthropic.com/api/oauth/profile` for the account's email and organization name, and saves them for the menu.
1. **Asks for your usage.** It sends the token to `https://api.anthropic.com/api/oauth/usage`, the same endpoint Claude Code's `/usage` screen uses.
1. **Shows the result.** Each usage window in the response becomes a row with its percentage used and its reset time. The 5-hour session is shown first and the weekly windows follow.
1. **Repeats.** It refreshes every 5 minutes and updates the "resets in …" text every minute in between.

The app never refreshes or changes your login. When the token expires, the card says so. Run any command in Claude Code to renew the token, and the card picks it up on its next refresh.

### Renewal date

The API doesn't give a subscription end or renewal date. It gives the date the subscription started, its status, and the end of a Claude Code trial if there is one. The card shows, in this order of priority:

1. **trial ends Dec 20** when a Claude Code trial is running.
2. **The status** when it isn't "active", for example **past due** or **canceled**.
3. **renews ~Dec 13** otherwise: the next monthly anniversary of the start date. The `~` marks it as an estimate. It is wrong for yearly billing, and Team or Enterprise plans can bill on a different day.

These details are read once per account and again every 6 hours. With **Show all accounts** on, each account's line appears under its bars.

### Where settings are stored

The card's position, size, lock state, chosen account, the **Show all accounts** setting, and each account's email, organization, plan and subscription details are stored in the app's user defaults (`local.claude-usage`). To clear them:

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
| `profileRefreshHours` | `6` | Hours between re-reading each account's email and subscription details |

## Privacy

- Your tokens are only sent to `api.anthropic.com`.
- The app does not store tokens, write them to disk or log them. It reads them from the Keychain on every refresh.
- It saves each account's email address, organization name, plan and subscription dates in its user defaults, so the menu can name accounts without asking again.
- The app collects no analytics and has no other network traffic.

## Troubleshooting

| Card says | What to do |
| --- | --- |
| **Not logged in** | Install Claude Code and run `claude` once to log in. |
| **No token** | The Keychain item exists but holds no token. Log in to Claude Code again. |
| **Login expired** | Run any command in Claude Code with that account (in its config folder) to renew the token. The card picks it up on its next refresh. |
| **Rate limited** | The endpoint asked the app to slow down. It retries on the next refresh. |
| **Request failed** | Check your internet connection. The message includes the error or HTTP status. |
| **No usage windows reported** | The endpoint answered but returned no limits for your account. |

If the card is off screen, choose ✳ → Reset position & size.

## Uninstall

If you installed with Homebrew: `brew uninstall --cask --zap claude-usage`. Otherwise:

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

1. Set the new version in `VERSION` and add a `## [X.Y.Z] - date` entry to `CHANGELOG.md`. Commit and push.
2. Run `./release.sh --dry-run` to check everything is ready and preview the release notes and cask change.
3. Run `./release.sh`.

`release.sh` builds the universal zip, tags `vX.Y.Z`, and creates the GitHub release with the zip, its checksum and the changelog entry as notes. Then it checks the uploaded zip's checksum. Finally it updates the cask in [botikadar/homebrew-tap](https://github.com/botikadar/homebrew-tap), raises the tap's patch version, and tags and releases the tap. It needs the GitHub CLI logged in with push access to both repos, and the tap cloned next to this repo (or `TAP_DIR` set to it).

## License

Released under the [MIT License](LICENSE).

## Disclaimer

This is an unofficial tool and is not affiliated with or endorsed by Anthropic. It relies on an undocumented endpoint that may change or stop working without notice.

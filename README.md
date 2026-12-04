<h1 align="center">✳ Claude Usage</h1>

<p align="center">
  <b>Your Claude plan limits, always in view.</b><br>
  A tiny floating card for macOS that shows how much of your session and weekly limits you've used, when they reset, and when your plan renews.
</p>

<p align="center">
  <a href="https://github.com/botikadar/claude-usage-widget/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/botikadar/claude-usage-widget?color=d97757&label=release"></a>
  <a href="https://github.com/botikadar/homebrew-tap"><img alt="Homebrew" src="https://img.shields.io/badge/homebrew-botikadar%2Ftap-fbb040?logo=homebrew&logoColor=white"></a>
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-555?logo=apple&logoColor=white">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-single%20file-F05138?logo=swift&logoColor=white">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-2ea44f"></a>
</p>

<p align="center">
  <a href="#-install">Install</a> ·
  <a href="#-features">Features</a> ·
  <a href="#-usage">Usage</a> ·
  <a href="#-multiple-accounts">Accounts</a> ·
  <a href="#-how-it-works">How it works</a> ·
  <a href="#-troubleshooting">Troubleshooting</a>
</p>

<p align="center">
  <img src="docs/screenshot.png" alt="The Claude Usage card floating over the desktop, showing 5% of the 5-hour session and 28% of the weekly limit used, with reset times" width="420">
</p>

---

## 🚀 Install

```sh
brew tap botikadar/tap
brew trust --cask botikadar/tap/claude-usage
brew install --cask claude-usage
```

Then look for **✳** in the menu bar. Update later with `brew upgrade --cask claude-usage`.

> [!IMPORTANT]
> The app isn't notarized by Apple, so macOS blocks its first launch. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. Or run:
>
> ```sh
> xattr -dr com.apple.quarantine "/Applications/Claude Usage.app"
> ```

> [!NOTE]
> Recent versions of Homebrew only load casks from third-party taps you have trusted, hence the `brew trust` step.

**You'll need** macOS 13 or later, and [Claude Code](https://docs.anthropic.com/en/docs/claude-code) installed and logged in with a Claude subscription (Pro, Max, Team or Enterprise).

<details>
<summary><b>Download the app instead</b></summary>

1. Download `ClaudeUsage-<version>-macOS.zip` from the [latest release](https://github.com/botikadar/claude-usage-widget/releases/latest). It runs on Apple silicon and Intel Macs.
2. Unzip it and move **Claude Usage.app** to your Applications folder.
3. Open it, and allow it as described in the box above.

Each release lists the zip's SHA-256 checksum. To check your download: `shasum -a 256 ClaudeUsage-<version>-macOS.zip`.

</details>

<details>
<summary><b>Build from source</b> (works on macOS 12 too)</summary>

You need Apple's command-line tools, which provide `swiftc`: `xcode-select --install`.

```sh
git clone https://github.com/botikadar/claude-usage-widget.git
cd claude-usage-widget
./build.sh
```

`build.sh` quits any running copy, compiles `claude-usage.swift` into `~/Applications/Claude Usage.app`, signs it locally (ad hoc) and starts it. Run it again after you change a setting or update the code.

`./build.sh --package` builds the downloadable zip instead: a universal app for Apple silicon and Intel (macOS 13 or later) in `dist/`, with its SHA-256 checksum. Nothing is installed.

</details>

> [!TIP]
> The first time the app reads the Keychain, macOS may ask whether it can use the "Claude Code-credentials" item. Choose **Always Allow** so the prompt doesn't come back on every refresh.

## ✨ Features

|  |  |
| --- | --- |
| 📊 **Live plan limits** | The 5-hour session and the weekly windows (all models, Opus, Sonnet, apps, whichever your plan reports) as % used |
| ⏳ **Reset countdowns** | "resets in 2h 17m" or "resets Mon 09:00" under each bar, updated every minute |
| 🚦 **Colour-coded bars** | Green under 50%, amber from 50%, red from 80% |
| 📅 **Renewal date** | "renews ~Dec 13" in the corner, or the trial end or an inactive status (past due, canceled) when there is one. [How it's worked out](#renewal-date) |
| 👥 **Multiple accounts** | Every Claude Code login you have, such as personal Max and work Team. Switch from the menu bar, or stack them all on one card |
| 📌 **Always on top** | Floats above every window, on every desktop and over full-screen apps |
| ↔️ **Move and resize** | Drag it anywhere; drag the corner to resize. Remembered between launches |
| 🔒 **Click-through lock** | Pin it in place and let clicks pass through to the windows underneath |
| 🖥️ **Multi-monitor aware** | Moves back to the main screen if its screen is disconnected |
| 🏷️ **Plan badge** | Your plan (Pro, Max, Team) in the card's header |
| 💬 **Clear status messages** | Says when you're not logged in, your login has expired, you're rate-limited or offline |
| 🪶 **Lightweight** | Menu bar only, no Dock icon. One Swift file, no dependencies |

## 🧭 Usage

Everything is in the **✳** menu bar item.

| To | Do this |
| --- | --- |
| Move the card | Drag it |
| Resize the card | Drag the grip in its bottom-right corner (70% to 250%) |
| Refresh now | ✳ → Refresh now <kbd>⌘</kbd><kbd>R</kbd> |
| Hide or show the card | ✳ → Hide card / Show card <kbd>⌘</kbd><kbd>H</kbd> |
| Lock in place (click-through) | ✳ → Lock position <kbd>⌘</kbd><kbd>L</kbd> |
| Put it back in the top-left corner at default size | ✳ → Reset position & size |
| Switch account | ✳ → Account → pick one |
| Show every account at once | ✳ → Account → Show all accounts |
| Add an account | ✳ → Account → How to add an account… |
| Start with macOS | ✳ → Open at login (on by default, macOS 13+) |
| See the installed version | ✳ → the grey "Claude Usage x.y.z" line |
| Get help | ✳ → Help on GitHub… |
| Quit | ✳ → Quit Claude Usage <kbd>⌘</kbd><kbd>Q</kbd> |

While the card is locked, the resize grip is hidden and the card ignores the mouse. Unlock it from the menu bar to move it again.

## 👥 Multiple accounts

<p align="center">
  <img src="docs/account-menu.png" alt="The ✳ menu bar menu with the Account submenu open, listing a Team account in ~/.claude and a Pro account in ~/.claude-personal, plus Show all accounts and How to add an account…" width="620">
</p>

Claude Code keeps one login per **config folder**: `~/.claude` by default, or whatever `CLAUDE_CONFIG_DIR` points to. Each folder's login has its own Keychain item, and the widget lists them all.

**To add a second account**, for example your work account, start Claude Code with its own folder and run `/login` inside it:

```sh
CLAUDE_CONFIG_DIR=~/.claude-work claude
```

Open ✳ → Account and it's listed. Use that same command whenever you want to work as that account; plain `claude` keeps using `~/.claude`.

**In the Account submenu**

- Accounts are listed by email and plan, such as `you@company.com · Team · ~/.claude-work`. A new account shows its folder name until its email has been looked up.
- Picking an account makes the card show it, and your choice is remembered.
- **Show all accounts** stacks every account on the card, each with its email and plan above its bars. It's off by default; picking a single account turns it off again.
- With more than one account, the card shows the current account's email under its title.

> [!NOTE]
> - Name extra folders `~/.claude-something` so the menu can show the folder name. Accounts in other folders are labelled `Login <code>` until their email is known.
> - Claude Code renews an account's login only while you use it. An account you haven't used for a while shows **Login expired** until you run a command in its folder again. The widget never renews logins itself: a renewed login replaces the old one, and doing that behind Claude Code's back could log you out there.
> - Running `/login` with a different account in the same folder replaces that folder's account. The widget notices and updates the name.
> - With **Show all accounts** on, each account is refreshed separately every 5 minutes.

## 🔍 How it works

1. **Finds your logins.** Claude Code stores its OAuth login in the Keychain as `Claude Code-credentials`, or `Claude Code-credentials-<8 characters>` for a `CLAUDE_CONFIG_DIR` folder (the characters come from a SHA-256 hash of the folder's path). The app lists those items by name only, which needs no Keychain access, and matches the hashes back to `~/.claude*` folders in your home folder.
2. **Reads a login.** For each account it shows, it reads the item with the built-in `security` tool and takes the access token and plan from it. It also asks `api.anthropic.com/api/oauth/profile` for the account's email, organization and subscription details: when it first sees the account, then every 6 hours.
3. **Asks for your usage** at `api.anthropic.com/api/oauth/usage`, the same endpoint Claude Code's `/usage` screen uses.
4. **Shows the result.** Each usage window becomes a bar with its percentage and reset time, the 5-hour session first.
5. **Repeats** every 5 minutes, and updates the "resets in …" text every minute in between.

The app never refreshes or changes your login. When a token expires, the card says so; run any command in Claude Code to renew it, and the card picks it up on its next refresh.

### Renewal date

The API doesn't give a subscription end or renewal date. It gives the subscription's start date, its status, and the end of a Claude Code trial if there is one. So the card shows the first of these that applies:

1. **trial ends Dec 20** while a Claude Code trial is running.
2. **The status** when it isn't "active", for example **past due** or **canceled**.
3. **renews ~Dec 13**: the next monthly anniversary of the start date. The `~` marks it as an estimate. It's wrong for yearly billing, and Team or Enterprise plans can bill on a different day.

With **Show all accounts** on, each account's line appears under its bars.

## 🔐 Privacy

- 🔑 Your tokens are only ever sent to `api.anthropic.com`.
- 🚫 Tokens are never stored, written to disk or logged; they're read from the Keychain on each refresh.
- 💾 Each account's email, organization, plan and subscription dates are saved in the app's settings, so the menu can name accounts without asking again.
- 📵 No analytics and no other network traffic.

## 🛠️ Configuration

Settings are constants at the top of `claude-usage.swift`. Edit them, then run `./build.sh` again.

| Setting | Default | Meaning |
| --- | --- | --- |
| `refreshMinutes` | `5` | Minutes between refreshes. Don't go much lower: the endpoint is rate-limited |
| `marginLeft` | `24` | Starting distance from the screen's left edge, in points |
| `marginTop` | `40` | Starting distance from the top, in points (clears the menu bar) |
| `cardWidth` | `260` | Card width at 100% size, in points |
| `cardOpacity` | `0.80` | Background darkness, from 0 to 1 |
| `profileRefreshHours` | `6` | Hours between re-reading each account's email and subscription details |

The card's position, size, lock state, chosen account, **Show all accounts** setting and saved account details live in the app's user defaults (`local.claude-usage`). Clear them with `defaults delete local.claude-usage`.

## 🩺 Troubleshooting

| Card says | What to do |
| --- | --- |
| **Not logged in** | Install Claude Code and run `claude` once to log in |
| **No token** | The Keychain item exists but holds no token. Log in to Claude Code again |
| **Login expired** | Run any command in Claude Code with that account (in its config folder). The card picks it up on its next refresh |
| **Rate limited** | The endpoint asked the app to slow down. It retries on the next refresh |
| **Request failed** | Check your connection. The message includes the error or HTTP status |
| **No usage windows reported** | The endpoint answered but returned no limits for your account |

Card off screen? Choose ✳ → Reset position & size.

## 🗑️ Uninstall

**Homebrew:** `brew uninstall --cask --zap claude-usage`

**Otherwise:** choose ✳ → Quit Claude Usage, then run:

```sh
rm -rf "/Applications/Claude Usage.app" ~/Applications/Claude\ Usage.app
defaults delete local.claude-usage
```

If "Open at login" was on, also remove the app from **System Settings → General → Login Items**.

## 📦 Releasing

<details>
<summary>How versions and releases work</summary>

The version is in [`VERSION`](VERSION); `build.sh` writes it into the app, which shows it in the menu. Releases are tagged `vX.Y.Z` and follow [Semantic Versioning](https://semver.org). See [`CHANGELOG.md`](CHANGELOG.md) for what changed.

To release:

1. Set the new version in `VERSION` and add a `## [X.Y.Z] - date` entry to `CHANGELOG.md`. Commit and push.
2. Run `./release.sh --dry-run` to check everything is ready and preview the notes and cask change.
3. Run `./release.sh`.

`release.sh` builds the universal zip, tags the version, creates the GitHub release with the zip, checksum and changelog entry, and checks the uploaded zip. Then it updates the cask in [botikadar/homebrew-tap](https://github.com/botikadar/homebrew-tap) and tags and releases the tap. It needs the GitHub CLI logged in with push access to both repos, and the tap cloned next to this repo (or `TAP_DIR` set to it).

</details>

## 📄 License

Released under the [MIT License](LICENSE).

<sub>Claude Usage is an unofficial tool, not affiliated with or endorsed by Anthropic. It relies on an undocumented endpoint that may change or stop working without notice.</sub>

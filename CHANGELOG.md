# Changelog

All notable changes to this project are listed here. Versions follow [Semantic Versioning](https://semver.org).

## [Unreleased]

- `release.sh` publishes a version in one step: GitHub release with the zip, then the Homebrew cask and tap release

## [1.2.0] - 2026-12-04

- "Help on GitHub…" menu item that opens this project's page

## [1.1.0] - 2026-12-04

- Account submenu: lists every Claude Code login (one per config folder) by email and plan, and lets you pick which one the card shows
- "Show all accounts" option to stack every account on the card (off by default)
- Card shows the account's email under its title when you have more than one account
- "How to add an account…" help with a command to copy
- Estimated renewal date ("renews ~Dec 13") at the bottom left of the card; shows the trial end or a non-active status (past due, canceled) instead when there is one
- Downloadable universal app (Apple silicon + Intel, macOS 13+); `./build.sh --package` builds the release zip
- `build.sh` is now executable after cloning

## [1.0.0] - 2026-12-04

First release.

- Floating card showing the 5-hour session and weekly plan limits as % used, with reset times
- Colour-coded bars (green, amber from 50%, red from 80%)
- Card stays on top on every desktop and over full-screen apps
- Drag to move, drag the corner to resize; position and size are remembered
- Click-through lock
- Menu bar item to refresh, hide/show, lock, reset position & size, toggle "Open at login" and quit
- Version shown in the menu bar menu
- One-step build and install with `build.sh`

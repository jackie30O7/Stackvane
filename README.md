# Stackvane

*[繁體中文](README.zh-TW.md)*

<p align="center"><img src="Icon/icon_1024.png" width="128" alt="Stackvane icon"></p>

**Stackvane is a free, open-source macOS menu-bar app that finds every app and package on your Mac and updates all of them from one window** — Homebrew, the Mac App Store, macOS, npm, pip, Cargo, Go, VS Code extensions, Setapp and apps you downloaded from the web. No Terminal needed.

[**Download Stackvane.dmg**](https://github.com/jackie30O7/Stackvane/releases/latest) · [User Guide (20 languages)](docs/manual/README.md) · [Report a bug](https://github.com/jackie30O7/Stackvane/issues/new?template=bug_report.yml) · [Website](https://jackie30o7.github.io/Stackvane/)

A menu-bar app for macOS that shows every app, command-line tool and developer package on your Mac in one place — where it came from, which version you have, who makes it — and updates them in its own window. macOS 14 or later, Apple silicon and Intel, MIT license.

## What it covers
- **Apps:** App Store, Homebrew casks, Setapp, apps you downloaded from the web, Apple's built-in apps, and apps you build yourself.
- **Developer tools:** Homebrew formulae, npm, pip, uv, pipx, Cargo, Go, rustup, RubyGems, mise, MacPorts, Nix, conda, VS Code extensions.
- **macOS** system updates.

Sources you don't have are switched off automatically and turn on once something is found.

### How apps downloaded from the web are checked
In this order, until one gives an answer: the app's own update feed (Sparkle, Electron), makers' servers, [OpenUpdater](https://github.com/chenasraf/OpenUpdater) community recipes (synced daily, SHA-256 verified), [Installomator](https://github.com/Installomator/Installomator) data (matched by app name **and** developer Team ID) and [Homebrew Cask](https://formulae.brew.sh) data. Code hosts supported: GitHub, Gitee, JihuLab, GitLab, Codeberg/Gitea/Forgejo and self-hosted instances. Each channel can be turned off in **Settings › Lookup Channels**.

## Features
- Menu-bar light: green = up to date, red = updates available. Click for a panel with search (⌘F), ↑ ↓ / Return, double-click, right-click menu, Esc.
- Main window with sources, search, stat cards, an "Can't update" list with reasons, update history and skip-version.
- Updates run inside Stackvane with progress bars and a live log. Your administrator password is asked **once per round**, shown with the apps that need it, kept only in memory and passed to `sudo` through stdin.
- Paid apps with a new major version (Alfred, Bartender, Little Snitch…) get a warning first, with **Skip This Version (Recommended)** or **Update Anyway**.
- Quiet by default: notifications and automatic updates of small developer-tool updates are both optional and off until you turn them on.
- Nine styles: Native (default, follows macOS like Finder), Cyber Tide, Crimson Core, Sakura Soda, Cotton Sky, Obsidian, Parthenon, Matcha Latte, Sunset Drive.
- 20 languages, a permission wizard, built-in help and version history.

## Why Stackvane
| | Stackvane | Homebrew GUIs (Cork, Applite) | App-update checkers (Latest, MacUpdater-style) | Command line (`brew upgrade`, topgrade) |
|---|---|---|---|---|
| Homebrew apps and formulae | ✅ | ✅ | Partly | ✅ |
| Mac App Store apps | ✅ | — | ✅ | With `mas` |
| Apps downloaded from the web | ✅ Sparkle, Electron, vendor servers, community recipes | — | ✅ | — |
| npm, pip, Cargo, Go, VS Code extensions… | ✅ | — | — | ✅ |
| Updates in a window with progress, no Terminal | ✅ | ✅ | Partly | — |
| Password asked once per round | ✅ | — | — | — |
| Warns before paid major upgrades | ✅ | — | — | — |
| Free and open source | ✅ MIT | Varies | Varies | ✅ |

## FAQ
**How do I update all apps on my Mac at once?** Install Stackvane, click its menu-bar icon and press **Update All**. It updates Homebrew, App Store apps, macOS and developer packages in one round, showing progress in the window.

**How do I see where each app on my Mac was installed from?** Open Stackvane's main window: every item shows its source (App Store, Homebrew, Setapp, downloaded from the web, Apple, self-made…), version and maker.

**Is there a free alternative to MacUpdater?** Yes, Stackvane is free and open source. It checks apps downloaded from the web through their own update feeds, OpenUpdater community recipes, Installomator data and Homebrew Cask data.

**Is there a GUI for `brew upgrade`?** Stackvane runs Homebrew updates (formulae and casks) inside its window with a progress bar and a live log, and asks for your password only once.

**Does it update npm, pip, Cargo and VS Code extensions too?** Yes, plus pipx, uv, Go, rustup, RubyGems, mise, MacPorts, Nix and conda. Tools you don't have are hidden automatically.

**Is it safe?** Stackvane never runs scripts from recipes or downloads, keeps your password only in memory, and only replaces itself with a download signed exactly like your copy. See [SECURITY.md](SECURITY.md).

## Install
1. Download `Stackvane.dmg` from [Releases](https://github.com/jackie30O7/Stackvane/releases/latest), open it and drag **Stackvane** onto the Applications shortcut. (`Stackvane.zip` holds the same app; Stackvane's own updater uses it.)
2. Stackvane is not notarized by Apple (it is signed with a self-signed certificate), so macOS blocks it the first time. Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. The permission wizard opens in the middle of the screen. Work through it from top to bottom.

Stackvane updates itself from GitHub Releases (**Settings › Check for Updates…**). It only installs a download signed exactly like the copy you have.

## User Guide
The full guide in 20 languages is in [docs/manual](docs/manual/README.md), and the same text opens from **Settings › Stackvane Help…**.

## Requirements
macOS 14 or later, Apple silicon or Intel. Homebrew and the other package managers are optional.

## Build
```bash
bash build.sh            # builds Stackvane.app in this folder
bash build.sh --install  # installs (to the existing location, or /Applications) and launches
```
`STACKVANE_INSTALL_DIR` picks the install folder and `STACKVANE_SIGN_IDENTITY` the code-signing identity (default "Local Code Signing", falling back to ad-hoc signing). Signing with the same certificate every time keeps macOS permissions across rebuilds.

`bash build.sh --release` also makes `Stackvane.zip` and `Stackvane.dmg`; `bash release.sh "notes" "說明"` publishes them as a GitHub release.

Debug helpers: `Stackvane.app/Contents/MacOS/Stackvane --dump [--check]`, `--feed <app path>`, `--repo <git remote>`, `--recipes [--sync]`. Logs: `log show --predicate 'subsystem == "local.stackvane"' --info --last 1h`.

## Self-made apps
Pick a folder in **Settings › Sources › Self-made apps folder**. An app whose source folder (same name, with `.git` and `build.sh`) is inside it is checked against the source's `VERSION` and its remote's latest release, and updated by `git pull` + `build.sh`. **That runs the code from your remote**, so only point it at your own projects.

## Credits
See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) (Applite, DuoUpdater, Installomator, Homebrew Cask, OpenUpdater) and [AI_DISCLOSURE.md](AI_DISCLOSURE.md).

## Contributing
See [CONTRIBUTING.md](CONTRIBUTING.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) and, for security issues, [SECURITY.md](SECURITY.md).

## License
[MIT](LICENSE)

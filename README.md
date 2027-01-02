# Stackvane

English | [繁體中文](README.zh-TW.md)

[![Build](https://github.com/jackie30O7/Stackvane/actions/workflows/build.yml/badge.svg)](https://github.com/jackie30O7/Stackvane/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/jackie30O7/Stackvane)](https://github.com/jackie30O7/Stackvane/releases/latest)
[![License](https://img.shields.io/github/license/jackie30O7/Stackvane)](LICENSE)

Stackvane is a macOS menu bar app that lists installed apps and packages with their source and version, checks them for updates, and runs the updates through each package manager.

## Features

- Single inventory of apps, command-line tools and developer packages
- Update status in the menu bar, with a searchable panel
- Updates run in the app with progress and a live log
- One administrator password prompt per update session, or save the password in the Keychain
- Update everything, a selection, or a single item
- Skipped versions or items, update history, and a warning before major upgrades of paid apps
- Links to release notes before updating
- Software search and install: Homebrew by name, description or GitHub address (including the author's own tap), and optionally the App Store
- Guided installation of Homebrew on Macs that don't have it
- `stackvane` command for use in Terminal
- Uninstalling apps together with their leftover files, after a review of what will be moved to the Trash, with the option to put them back
- Export of the list as CSV
- Update checks for apps installed outside a package manager
- Localized in 20 languages

Update notifications and automatic updates are available but disabled by default.

## Supported sources

| Source | Lists | Checks for updates | Installs updates |
|---|:---:|:---:|---|
| Homebrew formulae and casks | Yes | Yes | Yes |
| Mac App Store | Yes | Yes | Yes, requires [`mas`](https://github.com/mas-cli/mas) |
| npm (global), uv tools, pipx, Cargo, Go, RubyGems | Yes | Yes | Yes |
| rustup, mise, MacPorts | Yes | Yes | Yes |
| VS Code extensions | Yes | Yes | Yes |
| Apps installed manually | Yes | Yes, when a feed is known | Opens the download page or the app |
| Apps built from local source | Yes | Yes | Yes, rebuilds from source |
| macOS | Yes | Yes | Opens Software Update |
| Setapp, pip, Nix, conda | Yes | No | No |

Package managers that are not installed are ignored.

## Requirements

- macOS 14 or later
- Apple silicon or Intel

## Installation

With [Homebrew](https://brew.sh):

```bash
brew install --cask jackie30O7/tap/stackvane
```

Or without Homebrew:

1. Download `Stackvane.dmg` from the [latest release](https://github.com/jackie30O7/Stackvane/releases/latest).
2. Open the disk image and drag Stackvane to Applications.
3. Open Stackvane.

macOS blocks the first launch because the app is signed with a self-signed certificate and is not notarized. To allow it, go to **System Settings > Privacy & Security** and click **Open Anyway**.

On first launch, a setup wizard takes you through the permissions Stackvane uses. App Management is required to update Homebrew casks, and Full Disk Access to uninstall apps completely; the others are optional.

### Terminal

Turn on **Settings > General > Use the "stackvane" command in Terminal**, then:

```bash
stackvane search video player    # add --app-store to search the App Store too
stackvane install iina
stackvane updates
stackvane update --all
stackvane uninstall iina
```

Installing, updating and uninstalling list what will change and ask for confirmation. Run `stackvane help` for all commands.

### Updating

To update Stackvane, go to **Settings > Check for Updates**. This also works for Homebrew installations.

## Building from source

Requires the Xcode Command Line Tools.

```bash
git clone https://github.com/jackie30O7/Stackvane.git
cd Stackvane
bash build.sh             # build Stackvane.app
bash build.sh --install   # build, install and launch
bash Tests/run.sh         # run the tests
```

See the [development guide](docs/development.md) for build options, architecture notes and debugging.

## Documentation

- [User guide](docs/manual/README.md) (20 languages)
- [Development guide](docs/development.md)
- [Changelog](CHANGELOG.md)
- [Security policy](SECURITY.md)

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

This project is developed with Claude Code. See the [AI disclosure](AI_DISCLOSURE.md).

## License

[MIT](LICENSE). Third-party code and data are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

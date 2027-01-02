# Development guide

English | [繁體中文](development.zh-TW.md)

Stackvane is written in Swift with AppKit and SwiftUI. It is compiled directly with `swiftc`; there is no Xcode project and there are no third-party dependencies.

## Build

| Command | Result |
|---|---|
| `bash build.sh` | Builds a universal `Stackvane.app` in the project folder |
| `bash build.sh --install` | Builds, installs and launches the app |
| `bash build.sh --release` | Also creates `Stackvane.zip` and `Stackvane.dmg` |

`--install` replaces an existing copy in place, or installs to `/Applications`.

| Variable | Description |
|---|---|
| `STACKVANE_INSTALL_DIR` | Installation folder |
| `STACKVANE_SIGN_IDENTITY` | Code signing identity. Defaults to `Local Code Signing`, with ad-hoc signing as a fallback |

macOS ties privacy permissions to the code signature. Use the same certificate for every build to keep them.

## Test

```bash
bash Tests/run.sh
```

The tests run against stub package managers in `Tests/fake-bin` with a temporary home folder, and do not change installed software. The same tests run in CI on Apple silicon and Intel.

## Project structure

| Path | Contents |
|---|---|
| `Sources/Inventory.swift`, `MoreManagers.swift` | Lists installed items |
| `Sources/UpdateCheck.swift` | Checks each source for updates |
| `Sources/AppFeeds.swift`, `RecipeSync.swift`, `CaskIndex.swift` | Update lookup for manually installed apps |
| `Sources/CodeHost.swift` | Release lookup on code hosting services |
| `Sources/BrewCatalog.swift`, `InstallView.swift` | Homebrew search, author taps, installation and removal |
| `Sources/Uninstaller.swift`, `UninstallView.swift` | Leftover file search, review window and uninstallation |
| `Sources/Runner.swift`, `Shell.swift` | Update, install and removal queue; process execution |
| `Sources/Store.swift` | Application state |
| `Sources/MainView.swift`, `MenuPanel.swift`, `SettingsView.swift` | User interface |
| `Sources/Theme.swift` | Color palettes for the interface styles |
| `tools/` | Translation, recipe and icon scripts |

## Update lookup for manually installed apps

Stackvane uses the first match in this order:

1. Vendor recipes in `Resources/vendor-recipes.json`, matched by bundle ID
2. OpenUpdater recipes, matched by bundle ID
3. The Sparkle feed declared in the app (`SUFeedURL`)
4. Sparkle feeds and GitHub repositories listed in the vendor recipes
5. The Electron `app-update.yml` file in the app bundle
6. Installomator rules, matched by app name and developer Team ID
7. Homebrew Cask data, matched by app name and, where available, bundle ID

Each channel can be turned off in **Settings > Lookup Channels**. Recipes are declarative: Stackvane reads a URL and extracts a version, and does not run commands from them.

OpenUpdater recipes and Cask data are refreshed at most once a day. Recipes are verified with the SHA-256 hashes in the OpenUpdater manifest.

## Apps built from local source

Set the folder in **Settings > Sources > Self-made apps folder**. For an app named `Example.app`, Stackvane looks for a folder named `Example` that contains `.git` and `build.sh`. It compares the installed version with `VERSION` in the committed `build.sh` and with the latest release on the `origin` remote. GitHub, Gitee, GitLab, Gitea and Forgejo are supported, including self-hosted instances.

To update, Stackvane fetches the latest commit, exports it to a temporary folder and runs `build.sh` there. This executes code from the remote, so only add repositories you trust.

## GitHub API

If the GitHub CLI (`gh`) is installed and signed in, Stackvane calls `gh api` to use its higher rate limit. It does not read or store the token. To always use anonymous requests:

```bash
defaults write local.stackvane githubAnonymousOnly -bool true
```

## Debugging

Run the executable in `Stackvane.app/Contents/MacOS/Stackvane` with one of these options:

| Option | Description |
|---|---|
| `--dump [--check]` | Prints the inventory, optionally with available updates |
| `--dump --check --auto` | Also shows which updates automatic updating would select |
| `--feed <app path>` | Shows the update feed and latest version for an app |
| `--leftovers <app> [cask]` | Lists the files an app leaves behind (read only) |
| `--repo <git remote>` | Shows the latest release of a repository |
| `--recipes [--sync]` | Checks every OpenUpdater recipe |
| `--diagnose < output.txt` | Shows how a failed update is classified |
| `--login on\|off\|status` | Controls launch at login |

To view the log:

```bash
log show --predicate 'subsystem == "local.stackvane"' --last 1d
```

## Data files

Stored in `~/Library/Application Support/Stackvane`:

| File | Contents |
|---|---|
| `history.json` | The last 300 updates |
| `cask-index.json` | Index of Homebrew Cask data |
| `OpenUpdaterRecipes/` | Synced recipes |

Preferences are stored under `local.stackvane`.

## Translations

Interface strings use the English text as the key. Translations are in `tools/translations/<language>.json` and help pages in `tools/help/<language>.md`. After editing them, run:

```bash
python3 tools/make_strings.py tools/translations
```

The script reports missing strings and regenerates `Resources/<language>.lproj` and `docs/manual`. Do not edit the generated files.

## Updating recipe data

```bash
# DuoUpdater
git clone --depth 1 https://github.com/jizhi0v0/duo-updater /tmp/duo
python3 -I tools/extract_duo_recipes.py /tmp/duo/DuoUpdaterCore/Sources/DuoUpdaterCore/Recipes /tmp/recipes.json
python3 -I tools/probe_vendor_recipes.py /tmp/recipes.json

# Installomator
git clone --depth 1 https://github.com/Installomator/Installomator /tmp/inst
python3 -I tools/extract_installomator.py /tmp/inst/fragments/labels /tmp/raw.json
python3 -I tools/probe_installomator.py /tmp/raw.json Resources/installomator-recipes.json
```

Refresh the bundled OpenUpdater recipes before each release, so new users have little to download:

```bash
python3 tools/update_recipes.py
```

## Release

1. Update `VERSION` in `build.sh` and add an entry to `CHANGELOG.md`.
2. Push to `main` and wait for CI to pass.
3. Run `bash release.sh "English notes" "Traditional Chinese notes"`.
4. If `../homebrew-tap` exists, the script updates `Casks/stackvane.rb` there. Review it, then commit and push the tap.

Releases must be signed with the same certificate as earlier ones. The built-in updater rejects a download whose signature does not match the installed copy.

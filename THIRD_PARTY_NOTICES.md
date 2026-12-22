# Third-party notices

Stackvane includes or uses code and data from the following projects. The full license texts are in [`licenses`](licenses).

| Project | License | Use |
|---|---|---|
| [Applite](https://github.com/milanvarady/Applite) | [MIT](licenses/Applite-LICENSE.txt) | Code |
| [DuoUpdater](https://github.com/jizhi0v0/duo-updater) | [MIT](licenses/DuoUpdater-LICENSE.txt) | Data |
| [OpenUpdater](https://github.com/chenasraf/OpenUpdater) | [MIT](licenses/OpenUpdater-LICENSE.txt) | Data and code |
| [Installomator](https://github.com/Installomator/Installomator) | [Apache-2.0](licenses/Installomator-LICENSE.txt) | Data |
| [Homebrew Cask](https://github.com/Homebrew/homebrew-cask) | [BSD-2-Clause](licenses/homebrew-cask-LICENSE.txt) | Data, downloaded at run time |

## Applite

Copyright (c) 2023-2026 Milán Várady

Process execution in `Sources/Shell.swift` is adapted from Applite's `Shell.swift`: programs are started with an argument array instead of a shell, and a timed-out process receives SIGTERM followed by SIGKILL.

## DuoUpdater

Copyright (c) 2026 jizhi0v0

`Resources/vendor-recipes.json` contains vendor version endpoints, version patterns and download pages from DuoUpdater's recipes, extracted with `tools/extract_duo_recipes.py`.

## OpenUpdater

Developed by Chen Asraf.

- `Resources/OpenUpdaterRecipes` contains a snapshot of the community recipes (135 recipes, 2026-12-22). Newer recipes are downloaded from the OpenUpdater repository at run time.
- The synchronization in `Sources/RecipeSync.swift` follows the approach of OpenUpdater's `RemoteRecipes.swift`.
- Changes: Stackvane uses its own recipe reader and only the version lookup. Recipes that need to run a command are not used.

## Installomator

`Resources/installomator-recipes.json` is derived from the labels in `fragments/labels` (commit 2b2b93d, 2026-12-21).

Changes: app names, Team IDs, repositories, URLs and JSON keys were converted to declarative rules with `tools/extract_installomator.py`. Rules that did not return a version were removed with `tools/probe_installomator.py`. No Installomator shell code is included.

## Homebrew Cask

Stackvane downloads https://formulae.brew.sh/api/cask.json and builds a local index of cask names, versions, homepages, app names and bundle IDs. The data is not included in the app.

## Projects reviewed

Latest (GPL-3.0), topgrade (GPL-3.0) and meta-package-manager (GPL-2.0) were reviewed for ideas. No code or data from them is included.

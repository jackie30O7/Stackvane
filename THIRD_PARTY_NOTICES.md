# 第三方程式碼說明

## Applite（MIT）
`Sources/Shell.swift` 的做法改寫自 Applite 的 `Shell.swift`：用參數陣列直接啟動程式、不經過 shell，以及逾時先送 SIGTERM、1 秒後再 SIGKILL。

- 專案：https://github.com/milanvarady/Applite
- 授權：MIT License，Copyright (c) 2023-2026 Milán Várady

## 只參考想法、沒有使用程式碼
- Latest（GPL-3.0）、topgrade（GPL-3.0）、meta-package-manager（GPL-2.0）：只參考「把多個安裝管理工具整合在一起」的想法。
- Cork（不允許做相似產品的授權）：沒有參考程式碼。

## DuoUpdater

`Resources/vendor-recipes.json` holds data taken from the recipes of DuoUpdater
(https://github.com/jizhi0v0/duo-updater): each vendor's version endpoint, the
pattern that reads the version from it, and the download page. It was extracted
with `tools/extract_duo_recipes.py`; Stackvane's own code reads it.

MIT License

Copyright (c) 2026 jizhi0v0

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Installomator

- 專案：https://github.com/Installomator/Installomator（commit 2b2b93d，2026-12-21）
- 授權：Apache License 2.0（全文：`licenses/Installomator-LICENSE.txt`）
- 用到的部分：`Resources/installomator-recipes.json` 由 `fragments/labels/` 的 label 轉換而來，
  只取 App 名稱、開發者 Team ID、GitHub 專案、Sparkle／JSON／跳轉網址與 JSON 欄位名稱等資料。
- 修改：Stackvane 不執行 Installomator 的 shell 指令，而是用 `tools/extract_installomator.py`
  把能轉的 label 改寫成宣告式的版本檢查規則，再用 `tools/probe_installomator.py` 實際查詢，
  只保留查得到版本號的規則（2026-12-22：410 / 437 條）。

## Homebrew Cask

- 資料來源：https://formulae.brew.sh/api/cask.json（由 https://github.com/Homebrew/homebrew-cask 產生）
- 授權：BSD 2-Clause（全文：`licenses/homebrew-cask-LICENSE.txt`）
- 用到的部分：每個 cask 的名稱、版本、首頁、App 檔名和 uninstall 裡的 bundle ID。
  Stackvane 一天最多下載一次，壓成 `~/Library/Application Support/Stackvane/cask-index.json`，
  用來檢查「不是用 Homebrew 安裝」的 App 有沒有新版；不內含在 App 裡，也不改動原始資料。

## OpenUpdater

- 專案：https://github.com/chenasraf/OpenUpdater（Chen Asraf）
- 授權：MIT（全文：`licenses/OpenUpdater-LICENSE.txt`）
- 用到的部分：
  - 社群食譜（`OpenUpdater/Recipes/*.yml`）：App 內附一份（`Resources/OpenUpdaterRecipes`，2026-12-22 的 135 份），
    執行時再從 GitHub 同步到 `~/Library/Application Support/Stackvane/OpenUpdaterRecipes`。
  - 同步做法參考 `OpenUpdater/Updating/RemoteRecipes.swift`：比對 `RecipeManifest.json` 的 hash，
    只下載 SHA-256 有變動的食譜，並用 manifest 裡的 SHA-256 驗證。
- 修改：Stackvane 用自己的程式（`Sources/RecipeSync.swift`）讀食譜，只支援查版本，不使用下載與安裝的部分；
  需要執行 App 內程式（`installed_version.command`）或 `resolve` 的食譜不採用。

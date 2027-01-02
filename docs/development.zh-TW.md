# 開發指南

[English](development.md) | 繁體中文

Stackvane 以 Swift 撰寫，使用 AppKit 與 SwiftUI，直接用 `swiftc` 編譯。沒有 Xcode 專案，也沒有第三方相依套件。

## 建置

| 指令 | 結果 |
|---|---|
| `bash build.sh` | 在專案資料夾建置通用版 `Stackvane.app` |
| `bash build.sh --install` | 建置、安裝並啟動 |
| `bash build.sh --release` | 另外產生 `Stackvane.zip` 與 `Stackvane.dmg` |

`--install` 會取代原位置的既有版本；若未安裝過，則安裝到 `/Applications`。

| 環境變數 | 說明 |
|---|---|
| `STACKVANE_INSTALL_DIR` | 安裝資料夾 |
| `STACKVANE_SIGN_IDENTITY` | 程式碼簽章身分。預設為 `Local Code Signing`，找不到時改用臨時簽章 |

macOS 的隱私權權限與程式碼簽章綁定，每次建置請使用同一張憑證，以保留已授予的權限。

## 測試

```bash
bash Tests/run.sh
```

測試使用 `Tests/fake-bin` 中的模擬套件管理工具與暫時的家目錄，不會更動已安裝的軟體。CI 會在 Apple 晶片與 Intel 上執行相同的測試。

## 專案結構

| 路徑 | 內容 |
|---|---|
| `Sources/Inventory.swift`、`MoreManagers.swift` | 列出已安裝的項目 |
| `Sources/UpdateCheck.swift` | 檢查各來源的更新 |
| `Sources/AppFeeds.swift`、`RecipeSync.swift`、`CaskIndex.swift` | 查詢手動安裝 App 的更新 |
| `Sources/CodeHost.swift` | 查詢程式碼託管平台的 Release |
| `Sources/BrewCatalog.swift`、`InstallView.swift` | Homebrew 搜尋、作者的 tap、安裝與移除 |
| `Sources/Uninstaller.swift`、`UninstallView.swift` | 殘留檔案搜尋、確認視窗與解除安裝 |
| `Sources/Runner.swift`、`Shell.swift` | 更新、安裝與移除的佇列；程序執行 |
| `Sources/Store.swift` | 應用程式狀態 |
| `Sources/MainView.swift`、`MenuPanel.swift`、`SettingsView.swift` | 使用者介面 |
| `Sources/Theme.swift` | 介面風格的色彩定義 |
| `tools/` | 翻譯、食譜與圖示的腳本 |

## 手動安裝 App 的更新查詢

Stackvane 依下列順序採用第一個符合的來源：

1. `Resources/vendor-recipes.json` 中的廠商食譜，以 bundle ID 比對
2. OpenUpdater 食譜，以 bundle ID 比對
3. App 宣告的 Sparkle 更新來源（`SUFeedURL`）
4. 廠商食譜中列出的 Sparkle 更新來源與 GitHub 專案
5. App 內的 Electron `app-update.yml`
6. Installomator 規則，以 App 名稱與開發者 Team ID 比對
7. Homebrew Cask 資料，以 App 名稱比對，有 bundle ID 時一併比對

各管道可在 **設定 > 查詢管道** 個別關閉。食譜為宣告式資料：Stackvane 只讀取網址並擷取版本號，不執行其中的指令。

OpenUpdater 食譜與 Cask 資料每天最多更新一次。食譜會以 OpenUpdater manifest 中的 SHA-256 雜湊值驗證。

## 從本機原始碼建置的 App

在 **設定 > 來源 > 自製 App 資料夾** 指定資料夾。以 `Example.app` 為例，Stackvane 會尋找名為 `Example`、且包含 `.git` 與 `build.sh` 的資料夾，並將已安裝的版本與已 commit 的 `build.sh` 中的 `VERSION`，以及 `origin` 遠端的最新 Release 比較。支援 GitHub、Gitee、GitLab、Gitea 與 Forgejo，包括自架站台。

更新時，Stackvane 會取得最新的 commit、匯出到暫存資料夾並執行其中的 `build.sh`。此動作會執行遠端的程式碼，請只加入可信任的專案。

## GitHub API

若已安裝並登入 GitHub CLI（`gh`），Stackvane 會呼叫 `gh api` 以使用較高的查詢額度，不會讀取或儲存 token。若要一律使用匿名查詢：

```bash
defaults write local.stackvane githubAnonymousOnly -bool true
```

## 除錯

以下列選項執行 `Stackvane.app/Contents/MacOS/Stackvane`：

| 選項 | 說明 |
|---|---|
| `--dump [--check]` | 印出項目清單，可一併檢查更新 |
| `--dump --check --auto` | 另外列出自動更新會選取的項目 |
| `--feed <App 路徑>` | 顯示 App 的更新來源與最新版本 |
| `--leftovers <app> [cask]` | 列出 App 留下的檔案（只讀取） |
| `--repo <git remote>` | 顯示專案的最新 Release |
| `--recipes [--sync]` | 檢查所有 OpenUpdater 食譜 |
| `--diagnose < output.txt` | 顯示更新失敗原因的判斷結果 |
| `--login on\|off\|status` | 控制登入時自動啟動 |

檢視紀錄：

```bash
log show --predicate 'subsystem == "local.stackvane"' --last 1d
```

## 資料檔案

存放於 `~/Library/Application Support/Stackvane`：

| 檔案 | 內容 |
|---|---|
| `history.json` | 最近 300 筆更新紀錄 |
| `cask-index.json` | Homebrew Cask 資料的索引 |
| `OpenUpdaterRecipes/` | 已同步的食譜 |

偏好設定存放於 `local.stackvane`。

## 翻譯

介面字串以英文原文作為索引鍵。譯文位於 `tools/translations/<語言>.json`，使用說明位於 `tools/help/<語言>.md`。修改後執行：

```bash
python3 tools/make_strings.py tools/translations
```

此腳本會回報缺漏的字串，並重新產生 `Resources/<語言>.lproj` 與 `docs/manual`。請勿直接修改產生的檔案。

## 更新食譜資料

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

每次發佈前更新內附的 OpenUpdater 食譜，新使用者就不用下載太多檔案：

```bash
python3 tools/update_recipes.py
```

## 發布

1. 更新 `build.sh` 中的 `VERSION`，並在 `CHANGELOG.md` 新增內容。
2. 推送到 `main`，等待 CI 通過。
3. 執行 `bash release.sh "英文說明" "繁體中文說明"`。
4. 若有 `../homebrew-tap`，指令碼會更新其中的 `Casks/stackvane.rb`。確認後再 commit 並推送該 tap。

新版本必須使用與先前版本相同的憑證簽章。若下載檔案的簽章與已安裝的版本不符，內建更新程式會拒絕安裝。

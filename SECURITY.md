# Security policy

[繁體中文](#安全性政策)

## Supported versions

Security fixes are released for the latest version only.

## Reporting a vulnerability

Report vulnerabilities through [GitHub private vulnerability reporting](https://github.com/jackie30O7/Stackvane/security/advisories/new). Include the impact and the steps to reproduce. Do not open a public issue.

## Data handling

- **Administrator password:** kept in memory for one update session and passed to `sudo` through standard input or a local socket restricted to processes that Stackvane itself started. By default it is not written to disk or logs. If you choose to save it, it is stored in the login Keychain of this Mac, readable only by Stackvane, and never synced. Choose **Ask every time** to delete it.
- **Remote data:** recipes, feeds and release data are parsed as data and never executed. Only HTTP and HTTPS URLs are accepted. OpenUpdater recipes are verified with SHA-256.
- **GitHub credentials:** if the GitHub CLI is signed in, Stackvane calls `gh api`. It does not read or store the token.
- **Search text**: the Homebrew catalog is searched on the Mac. Search text is sent to Apple only when "Also search the App Store" is on. Pasting a GitHub address queries GitHub.
- **Homebrew installer**: downloaded only from Homebrew's GitHub releases. It must match the published SHA-256 and be notarized by Apple before it is opened in the macOS Installer.
- **Self-updates:** a downloaded version is installed only if its code signature matches the installed copy.
- **Apps built from local source:** updating one runs `build.sh` from its Git remote. Only add repositories you trust.

---

# 安全性政策

## 支援的版本

僅針對最新版本提供安全性修正。

## 回報漏洞

請透過 [GitHub 私下回報漏洞](https://github.com/jackie30O7/Stackvane/security/advisories/new)回報，並說明影響範圍與重現步驟。請勿建立公開的 issue。

## 資料處理

- **管理員密碼**：僅在單輪更新期間保留於記憶體，透過標準輸入或只接受 Stackvane 自己啟動的程式連線的本機 socket 傳給 `sudo`。預設不寫入磁碟或紀錄。選擇儲存時，會存在這台 Mac 的登入鑰匙圈，只有 Stackvane 讀得到，也不會同步；選「每次都詢問」即可刪除。
- **遠端資料**：食譜、更新來源與 Release 資料僅作為資料解析，不會執行。只接受 HTTP 與 HTTPS 網址。OpenUpdater 食譜以 SHA-256 驗證。
- **GitHub 憑證**：若已登入 GitHub CLI，Stackvane 會呼叫 `gh api`，不讀取或儲存 token。
- **搜尋文字**：Homebrew 目錄在本機搜尋。只有開啟「也搜尋 App Store」時，搜尋文字才會傳給 Apple。貼上 GitHub 網址時會查詢 GitHub。
- **Homebrew 安裝程式**：僅從 Homebrew 的 GitHub Release 下載，須符合公布的 SHA-256 並通過 Apple 公證，才會以 macOS 安裝程式開啟。
- **自我更新**：下載的版本須與已安裝版本的程式碼簽章相符才會安裝。
- **從本機原始碼建置的 App**：更新時會執行其 Git 遠端的 `build.sh`，請只加入可信任的專案。

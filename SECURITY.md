# Security policy

Stackvane runs package managers and can run `sudo` on your behalf, so security problems matter.

*[繁體中文版在下方](#安全性政策)*

## Reporting a vulnerability
Please **don't open a public issue**. Use GitHub's private reporting: [Report a vulnerability](https://github.com/jackie30O7/Stackvane/security/advisories/new). Describe what an attacker could do and how to reproduce it.

## How Stackvane handles sensitive things
- **Your password** is asked once per round of updates, kept only in memory, passed to `sudo -S` through stdin, never written to disk or logs, and forgotten when the round ends.
- **Network data** (recipes, feeds, release data) is only read and compared. Stackvane never runs commands from it. Synced OpenUpdater recipes are verified with SHA-256; recipes that would run commands are rejected. URLs must be http/https.
- **GitHub**: when the GitHub CLI is logged in, Stackvane calls `gh api`; it never reads or stores your token.
- **Self-made apps** are updated with `git pull` and the project's own `build.sh`, which means trusting that project's remote.
- Test-only `stackvane://` URLs are off unless `testHooks` is turned on.

---

# 安全性政策

Stackvane 會執行套件管理工具，也可能代替你執行 `sudo`，所以安全性問題很重要。

## 回報漏洞
請**不要開公開的 issue**，改用 GitHub 的私下回報：[回報漏洞](https://github.com/jackie30O7/Stackvane/security/advisories/new)。請說明攻擊者能做到什麼，以及如何重現。

## Stackvane 怎麼處理敏感資料
- **密碼**：一輪更新只問一次，只放在記憶體，透過 stdin 交給 `sudo -S`，不會寫進檔案或紀錄，這一輪結束就清掉。
- **網路資料**（食譜、更新來源、Release 資料）只會被讀取和比對，Stackvane 不會執行裡面的指令。同步的 OpenUpdater 食譜會用 SHA-256 驗證，會執行指令的食譜一律不用；網址只接受 http/https。
- **GitHub**：GitHub CLI 已登入時改用 `gh api`，Stackvane 不讀取也不保存你的 token。
- **自製 App** 用 `git pull` 和專案自己的 `build.sh` 更新，等於信任那個專案的遠端。
- 測試用的 `stackvane://` 網址預設關閉，要打開 `testHooks` 才有效。

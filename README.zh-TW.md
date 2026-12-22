# Stackvane

*[English](README.md)*

<p align="center"><img src="Icon/icon_1024.png" width="128" alt="Stackvane 圖示"></p>

**Stackvane 是免費、開源的 macOS 選單列工具，找出你 Mac 上所有的 App 和套件，在同一個視窗裡全部更新**：Homebrew、Mac App Store、macOS、npm、pip、Cargo、Go、VS Code 擴充套件、Setapp，以及從網頁下載的 App，不用開終端機。

[**下載 Stackvane.dmg**](https://github.com/jackie30O7/Stackvane/releases/latest) · [使用手冊（20 種語言）](docs/manual/README.md) · [回報問題](https://github.com/jackie30O7/Stackvane/issues/new?template=bug_report.yml) · [網站](https://jackie30o7.github.io/Stackvane/)

常駐在選單列的 App 管理工具：一次看到這台 Mac 上所有 App、命令列工具和開發套件的來源、版本與提供商，並檢查、執行更新。需要 macOS 14 以上，支援 Apple 晶片和 Intel，MIT 授權。

## 常見問題
**怎麼一次更新 Mac 上所有的 App？** 安裝 Stackvane，點選單列圖示，按「全部更新」。Homebrew、App Store 和開發套件會在同一輪更新完，視窗裡會顯示進度。

**怎麼知道 Mac 上每個 App 是從哪裡裝的？** 打開 Stackvane 主視窗，每一項都會顯示來源（App Store、Homebrew、Setapp、從網頁下載、Apple 內建、自製…）、版本和提供者。

**有沒有免費的 MacUpdater 替代品？** 有，Stackvane 免費又開源。從網頁下載的 App 會透過它自己的更新來源、OpenUpdater 社群食譜、Installomator 和 Homebrew Cask 資料查新版。

**有沒有 brew upgrade 的圖形介面？** Stackvane 會在視窗裡執行 Homebrew 更新（命令列工具和 App），有進度條和即時紀錄，密碼只問一次。

**也能更新 npm、pip、Cargo 和 VS Code 擴充套件嗎？** 可以，還有 pipx、uv、Go、rustup、RubyGems、mise、MacPorts、Nix 和 conda。沒裝的工具會自動隱藏。

**安全嗎？** Stackvane 從不執行食譜或下載內容裡的指令，密碼只放在記憶體，而且只會換上簽章跟你現在這份一模一樣的新版。請見 [SECURITY.md](SECURITY.md)。

## 安裝
1. 從 [Releases](https://github.com/jackie30O7/Stackvane/releases/latest) 下載 `Stackvane.dmg`，打開後把 **Stackvane** 拖到「應用程式」捷徑上。（`Stackvane.zip` 是同一個 App，給 Stackvane 自己更新時用。）
2. Stackvane 沒有經過 Apple 公證（用自簽憑證簽章），所以第一次打開時 macOS 會擋下來。先打開一次，再到 **系統設定 → 隱私權與安全性** 按 **強制打開**。
3. 螢幕中央會出現權限精靈，從上到下依序完成。

Stackvane 會從 GitHub Releases 更新自己（**設定 › 檢查更新…**），而且只安裝簽章跟你現在這份一模一樣的新版。

## 使用手冊
20 種語言的完整使用手冊在 [docs/manual](docs/manual/README.md)，內容跟 **設定 › 使用說明…** 相同。

## 支援的來源
App Store（mas）、Homebrew App 與命令列（brew）、手動安裝的 App、Apple 內建 App、自製 App、Setapp、npm 全域套件、pip、pipx、uv 工具、Cargo、Go（go install）、Rust 工具鏈（rustup）、RubyGems、MacPorts、Nix、conda、mise、VS Code 擴充套件、macOS 系統更新。沒有安裝的工具會自動略過。

## 使用
- 選單列圖示右上角的燈：綠燈 = 全部最新、紅燈 = 有更新、空心 = 檢查中或還沒檢查。點開是科技風面板：可更新清單、單項更新、全部更新、立即檢查；更新時也會顯示進度。面板可直接打字搜尋（⌘F 跳回搜尋框），↑ ↓ 選擇項目、Return 或點兩下更新選到的項目，右鍵有選單（更新、在 Finder 中顯示、打開網頁、拷貝名稱）（從面板更新時進度留在面板，不會打開主視窗）；Esc 有選取時先取消選取，再按一次關閉。
- 「設定…」（⌘,）：語言（20 種，可不跟隨系統）、開機自動啟動、自動檢查間隔、啟動時檢查、顯示相依套件、要顯示哪些來源。
- 打開視窗時 Stackvane 會出現在 Dock 和 ⌘Tab，視窗全部關掉後回到只在選單列。
- 「打開 Stackvane…」：可依來源瀏覽、搜尋、排序，右鍵會先選取那一列，再顯示選單：更新、在 Finder 中顯示、打開網頁、拷貝名稱。主視窗裡 ⌘F 跳到搜尋框、Esc 先取消選取、再按一次清除搜尋，↑ ↓ 選擇項目、Return 或點兩下更新選到的項目。
- 更新直接在 Stackvane 視窗裡執行：上方有整體進度條和即時紀錄，每一列有自己的進度條，可以隨時停止。需要密碼時 Stackvane 會跳出自己的密碼視窗，一輪更新只問一次，並列出需要密碼的 App 和圖示（密碼只放在記憶體交給 sudo，不會儲存）。
- 大版本更新（例如 5.x → 6.x）會標 ⚠️。已知要付費升級的軟體（例如 Alfred、Bartender），更新前會先跳出警示，可以選「略過這個版本（建議）」或「繼續更新」。
- 預設每 6 小時自動檢查一次（可在設定調整）；開機自動啟動可在設定打開，或在終端機執行 `Stackvane.app/Contents/MacOS/Stackvane --login on`（off 關閉、status 查看）。

## 建置
    bash build.sh            # 在專案資料夾產生 Stackvane.app
    bash build.sh --install  # 安裝並啟動（已安裝過就裝回原位置，否則裝到 /Applications；可用 STACKVANE_INSTALL_DIR 指定）

測試用：`Stackvane.app/Contents/MacOS/Stackvane --dump [--check]` 印出清單與更新結果。

紀錄：`/usr/bin/log show --predicate 'subsystem == "local.stackvane"' --info --last 1h`

## App 圖示
`tools/make_icon.swift` 畫出圖示（淺藍底、三層玻璃堆疊加向上箭頭），做成 `Icon/AppIcon.icns`：
    swift tools/make_icon.swift /tmp/sv-icon && iconutil -c icns /tmp/sv-icon/AppIcon.iconset -o Icon/AppIcon.icns

## 翻譯
介面文字用英文原文當索引鍵（`L("...")`）。譯文放在 `tools/translations/<語言>.json`，改完執行
    python3 tools/make_strings.py tools/translations
會檢查缺漏與 `%@` 數量，並產生 `Resources/<語言>.lproj/Localizable.strings`。

## 權限精靈

第一次啟動時會自動在螢幕正中央打開，之後可以從選單列面板的盾牌按鈕、設定視窗，或 App 選單的「權限…」再打開。
權限依 Stackvane 的依賴程度由上到下排列。還沒打開的權限旁邊是「打開系統設定…」按鈕，直接跳到系統設定的對應頁面並顯示步驟；打開之後按鈕換成綠色的「已啟用」，按下去一樣會跳到系統設定的那一頁。

1. **App 管理（必要）**：更新 Homebrew App 時要替換「應用程式」資料夾裡的 App，macOS 只允許有這個權限的 App 這麼做。精靈用 macOS 權限系統（TCC）的 `TCCAccessPreflight` 直接查 Stackvane 自己的權限，只讀不寫，跟系統設定的開關一致（這是沒有公開文件的系統函式，找不到時退回看最近的更新結果）。不用「試著寫進某個 App」來測：成功一次後 macOS 會把 Stackvane 記進那個 App 的允許清單（com.apple.macl），之後關掉權限也照樣寫得進去。
2. **自動化（建議開啟）**：有些 Homebrew App 更新前要先被結束（cask 的 `uninstall quit`），Homebrew 用 AppleScript 透過 Stackvane 叫它結束。權限是一個 App 一個，只能查正在執行的 App。精靈分成「已允許／被拒絕／還沒問過」：還沒問過時按「允許…」，macOS 會為每個 App 各跳出一次詢問；被拒絕時按「打開系統設定…」去打開；全部允許才顯示綠色「已啟用」。
3. **開機時自動啟動（選用）**：按鈕會先登記開機啟動，再打開「登入項目」頁面。

管理員密碼不是系統權限，只有更新需要時才詢問，不會儲存。視窗開著時每 2 秒重新檢查一次。

## 更新失敗時

更新失敗會在進度區列出失敗的項目和看得懂的原因，Stackvane 會從輸出認出這些常見情況：

- macOS 擋下替換 App（缺「App 管理」權限）、擋下結束 App（缺「自動化」權限）：會多一個「權限…」按鈕打開權限精靈
- 管理員密碼沒輸入或打錯、連不到下載伺服器、磁碟空間不足、下載檔案損壞

認不出來時顯示最後一行錯誤訊息。測試用：`Stackvane --diagnose < 輸出.txt` 會印出判斷結果，`stackvane://test-failures` 會放兩個假的失敗結果看畫面（不會執行任何更新）。

選單列圖示在更新進行中會變成青燈，滑鼠移上去會顯示進度。

## 略過版本與更新紀錄

- **略過這個版本**：在主視窗或選單列面板的可更新項目上按右鍵，選「略過 X 版」。略過的版本不算進可更新數量，也不會讓選單列亮紅燈；之後出了更新的版本會再出現。主視窗會把略過的版本畫上刪除線，狀態欄顯示「已略過」，按一下就取消略過；也可以在「設定 › 略過的版本」取消。
- **更新紀錄**：每用 Stackvane 更新一項（成功或失敗）就記一筆，存在 `~/Library/Application Support/Stackvane/history.json`，最多 300 筆。「設定 › 更新紀錄」顯示最近 30 筆，可以清除。

## 新更新通知

- 檢查完發現**新的**更新時（上一次檢查還沒有的），跳出 macOS 通知；同一個版本只通知一次，略過的版本和隱藏的來源不算。第一次啟動只記下現有的更新，不通知。
- 點通知會打開選單列面板。
- 「設定 › 更新檢查 › 發現新的更新時通知我」**預設關閉**，想收到通知再自己打開；在權限精靈按「允許…」也會一起打開。
- 權限精靈第 4 項「通知（選用）」：還沒問過時按「允許…」讓 macOS 詢問；被關掉時按「打開系統設定…」；允許後顯示綠色「已啟用」。

## 自動更新開發工具的小更新（預設關閉）

「設定 › 更新檢查 › 自動安裝開發工具的小更新」打開後，每次檢查完會在背景自動更新：
- 只包含開發工具類的來源：Homebrew 命令列、npm、pip、uv、Cargo、Go、Rust 工具鏈、VS Code 擴充套件。
- App（App Store、Homebrew App…）、大版本更新、需要管理員密碼的項目一律不自動更新。
- 自動更新的項目不另外通知「有新的更新」，做完後發一則總結通知（成功幾個、哪些失敗）。
- 失敗的項目這次執行期間不再自動重試。
- 想先看會挑哪些：`Stackvane.app/Contents/MacOS/Stackvane --dump --check --auto`（只列出、不更新）。

## 自製 App 的程式碼平台更新

「設定 › 來源 › 自製 App 資料夾」裡的「<App 名稱>」資料夾有 `.git`、`build.sh`，而且 origin 指向程式碼託管平台時，Stackvane 會查那個專案最新的 Release。支援 GitHub、Gitee、Gitea/Forgejo（Codeberg、gitea.com 等）和 GitLab（gitlab.com、Framagit、極狐 JihuLab 等）；不在清單上的自架平台會自動試 Gitea 和 GitLab 的 API。測試：`Stackvane --repo <git remote 網址>`。版本比較新就列進可更新清單；更新時會 `git pull`、執行專案的 `build.sh`，再換掉已安裝的 App，沿用本機簽章，權限不會跑掉。

## 無法更新

左側「無法更新」和統計卡列出 Stackvane 沒辦法更新的項目，狀態欄寫出原因（找不到更新來源、由 App 自己更新、由 Homebrew 管理等）。沒偵測到任何項目的來源在設定裡預設關閉，偵測到後會自動打開。

## 從網頁下載的 App

Setapp 的 App（放在 `/Applications/Setapp`）歸在「Setapp」來源，標示「由 Setapp 管理」，右鍵可以打開 Setapp。

「手動安裝」的 App 會依序找它自己的更新來源：各家公司伺服器的食譜（`Resources/vendor-recipes.json`，取自 MIT 授權的 DuoUpdater，涵蓋微信、QQ、百度網盤、抖音、Claude 等 130 個 App）、Sparkle 更新網址、GitHub Release、Electron（含 GitLab） 的 `app-update.yml`。有新版時顯示「下載頁面」或「打開 App 更新」。

更新食譜：

```bash
git clone --depth 1 https://github.com/jizhi0v0/duo-updater /tmp/duo
python3 -I tools/extract_duo_recipes.py /tmp/duo/DuoUpdaterCore/Sources/DuoUpdaterCore/Recipes /tmp/recipes.json
python3 -I tools/probe_vendor_recipes.py /tmp/recipes.json   # 看哪些還能用
```

## 更多套件管理工具

RubyGems、pipx、mise、MacPorts、Nix、conda：有裝才會出現。

- **RubyGems**：macOS 內建的 Ruby（`/usr/bin/gem`）的套件是系統的一部分，不列出也不更新；只列你自己裝的（`~/.gem`），或 Homebrew、rbenv 等其他 Ruby 的套件。
- **pipx**：版本直接問 PyPI。
- **mise**：用 `mise outdated` 檢查，沒在使用的舊版本算相依項目、預設隱藏。
- **MacPorts**：只列你要求安裝、正在使用的版本；更新要管理員密碼。
- **Nix、conda**：先只列出，還不會檢查新版本。

測試解析可以用假的工具：`STACKVANE_TEST_PATH=<假工具資料夾> Stackvane --dump --check`。

### Installomator 的資料

`Resources/installomator-recipes.json` 取自 Installomator（Apache-2.0，見 THIRD_PARTY_NOTICES.md），約 410 個 App 的版本檢查規則（GitHub Release、Sparkle、JSON 欄位、下載網址跳轉）。用「App 檔名 + 開發者 Team ID」對應，兩個都相符才採用。只在 App 自己沒有更新來源時才用。

更新資料：
```
git clone --depth 1 https://github.com/Installomator/Installomator.git /tmp/inst
python3 -I tools/extract_installomator.py /tmp/inst/fragments/labels /tmp/raw.json
python3 -I tools/probe_installomator.py /tmp/raw.json Resources/installomator-recipes.json
```
測試單一 App：`Stackvane --feed /Applications/某個.app`；測試 JSON 規則：`Stackvane --feed 'json:<網址>#<欄位>'`。

### Homebrew Cask 的資料

不是用 Homebrew 安裝的 App，如果自己、食譜和 Installomator 都找不到更新來源，會再查 Homebrew Cask 的公開資料（BSD-2，約 3,500 個 App）。App 檔名要相同；cask 有寫 bundle ID 時也要相同。資料一天最多下載一次（約 20 MB），壓成約 0.5 MB 的索引存在 `~/Library/Application Support/Stackvane/cask-index.json`。

### 社群食譜同步（OpenUpdater）

Stackvane 會讀 OpenUpdater（MIT）的社群食譜，用 bundle ID 對應「手動安裝」的 App，支援 GitHub Release、Sparkle、HTML、XML、JSON、YAML、跳轉網址七種查法。食譜一天最多同步一次：先比對 manifest 的 hash，只下載有變動的檔案，每個檔案都用 SHA-256 驗證。沒有網路時用 App 內附的那一份。「設定 › 更新檢查 › 社群食譜」可以看同步狀態、立即同步。

食譜只會讓 Stackvane 讀網址、比對文字，不會執行任何指令。測試：`Stackvane --recipes [--sync]`。

### GitHub 查詢

查 GitHub Release 時，如果電腦上有 GitHub CLI（`gh`）而且已經登入，Stackvane 會改用 `gh api`，額度從每小時 60 次變成 5,000 次；Stackvane 不讀取也不保存 token，由 gh 自己處理。沒裝、沒登入或 gh 失敗時，照舊匿名查。想一律匿名查：`defaults write local.stackvane githubAnonymousOnly -bool true`。

### 說明與支援、關於

「設定」最下面有「說明與支援」（使用說明、版本紀錄、回報問題、檢查更新）和「關於 Stackvane」（版本、作者、GitHub、授權、用到的專案，網址都可以點）。

- 使用說明：`tools/help/<語言>.md`，20 種語言。介面上的字寫成 `{{英文鍵}}`，`tools/make_strings.py` 會換成該語言的翻譯，輸出到 `Resources/<語言>.lproj/Help.md`，所以說明裡的按鈕名稱一定跟畫面一致。
- 版本紀錄：`CHANGELOG.md`，上半英文、`---` 以下中文；中文介面顯示中文，其他語言顯示英文。
- 測試：`open stackvane://help`、`open stackvane://changelog`。

### 查詢管道

「設定 › 查詢管道」列出自製 App 和從網頁下載的 App 用來查新版本的管道：程式碼平台（GitHub、Gitee、極狐 GitLab、GitLab、Codeberg/Gitea/Forgejo、自架平台）和網頁 App 的版本資料（App 內建更新來源、開發公司伺服器、OpenUpdater、Installomator、Homebrew Cask）。它們不是獨立的來源，項目仍算在「自製」和「手動安裝」底下；每個管道會顯示有幾個項目在用，也可以個別關掉，關掉後會改用下一個管道（存在 `disabledChannels`）。

### 介面風格

「設定 › 介面風格」有九種：原生（預設，像 Finder 一樣跟著系統的淺色／深色模式和強調色）、電光藍潮（原本的科技風）、赤紅核心、櫻花汽水、棉花糖天空、黑曜石、帕德嫩、抹茶拿鐵、夕陽公路。顏色都定義在 `Sources/Theme.swift` 的 `Palette`，介面元件一律用 `Theme.xxx` 取色，換風格時 `.themed()` 會讓視窗整個重畫（存在 `uiStyle`）。測試：`open stackvane://style/obsidian`。

### 安全說明
- 管理員密碼只放在記憶體、一輪更新只問一次，透過 stdin 交給 `sudo -S`，不寫入任何檔案；更新結束就清掉。
- 從網路取得的網址只接受 http/https（curl 加上 `--proto`），網站連結也只開 http/https。
- 自製 App 的更新會 `git pull` 並執行該專案的 `build.sh`：等於信任那個專案 origin 上的程式碼，只把自己的專案放進自製 App 資料夾。
- 測試用的 `stackvane://` 網址（截圖、換風格、直接更新）預設關閉，要 `defaults write local.stackvane testHooks -bool true` 才有效。

## 參與貢獻
請見 [CONTRIBUTING.md](CONTRIBUTING.md)、[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)；安全性問題請見 [SECURITY.md](SECURITY.md)。

## 發佈新版
`bash build.sh --release` 會另外做出 `Stackvane.zip` 和 `Stackvane.dmg`；`bash release.sh "英文說明" "中文說明"` 會把它們發佈成 GitHub Release（要在有「Local Code Signing」憑證的 Mac 上執行）。

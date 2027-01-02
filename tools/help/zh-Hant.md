# Stackvane 使用說明

Stackvane 常駐在選單列，列出你 Mac 上所有的 App 和套件，以及它們的來源、版本和提供者，幫你檢查並安裝更新。

## 選單列的燈號
- **綠燈**：全部都是最新版。**紅燈**：有更新可以裝。**青燈**：正在更新。**空心**：正在檢查，或還沒檢查過。
- 按一下燈號就會打開面板。

## 選單列面板
- 列出所有有更新的項目，直接打字就能搜尋。
- **↑ ↓** 選擇項目，**Return** 或**點兩下**更新，**右鍵**有更多動作，**⌘F** 跳到搜尋框。
- **Esc** 先取消選取，再按一次關閉面板。
- 從面板開始的更新，進度直接顯示在面板裡，不會打開主視窗。

## 主視窗
- 左邊的側欄可以依分類或來源篩選。上方的統計卡（可更新、大版本更新等）按一下就會列出對應項目。
- **⌘F**、**↑ ↓**、**Return**、**點兩下**和**右鍵**的用法跟面板一樣。**Esc** 先取消選取，再按一次清除搜尋。
- 按住 **⌘** 或 **⇧** 再點，可以選取好幾個項目；按 **Return** 或右上角的按鈕，就只更新選取的這幾個。
- 「**{{Can't update}}**」列出 Stackvane 沒辦法更新的項目，原因寫在「**{{Status}}**」欄。
- 點欄位標題（**{{Name}}**、**{{Source}}**、**{{Version}}**、**{{Status}}**）就會照那一欄排序，再點一次會反過來排。
- 「**{{Sort and filter}}**」選單裡的「**{{Export List…}}**」會把目前看到的清單存成 CSV 檔，Numbers 和 Excel 都能打開。

## 更新
- 更新在 Stackvane 裡進行，並顯示進度條。
- 需要密碼時，Stackvane 會用自己的視窗詢問。只有選擇「**{{Save in Keychain}}**」時才會儲存密碼。
- 有些 App 要先結束才能更新，Stackvane 會先問你。
- 在項目上按右鍵，選「**{{Skip Version %@}}**」，就不會再提醒這個版本。
- 選「**{{Never Show Updates}}**」會隱藏這個項目的所有更新，之後可以到 {{Settings}} ›「**{{Skipped Versions}}**」取消。
- 在可更新的項目上按右鍵，選「**{{What's New}}**」，可以在更新前先看改了什麼。找不到說明頁的項目不會顯示這個選項。

## 安裝與移除
- 按主視窗上方的 **+**（或 **⌘N**）打開「**{{Install Software}}**」，輸入名稱或貼上 GitHub 網址，就能用 Homebrew 安裝。
- Homebrew 沒有收錄時，可以按「**{{Look for the author's own tap}}**」。安裝前會先顯示來源讓你確認，而且只信任那一項。
- 打開「**{{Also search the App Store}}**」就會一起顯示 App Store 的結果，搜尋文字會傳給 Apple。免費 App 可以直接安裝，付費 App 會在 App Store 中打開。這個功能需要免費工具 mas。
- 側欄的「**{{More from the author of Stackvane}}**」列出作者的其他 App。Mac 上沒有 Homebrew 時，Stackvane 會提供下載它的官方安裝程式。
- 想在終端機使用 Stackvane，請到 {{Settings}} › {{General}} 打開「**{{Use the “stackvane” command in Terminal}}**」，再輸入 `stackvane help`。
- 按清單最後面的垃圾桶圖示（或按右鍵選「**{{Uninstall…}}**」）就能解除安裝。App 會連同它留下的檔案一起列出，勾選的會移到垃圾桶；可能和別的 App 共用的不會預先勾選。iCloud 裡的資料和你的文件不會動到。還有其他套件在用的 Homebrew 項目不能移除。
- 每個檔案都會說明為什麼認為它屬於這個 App。可能只存在這台 Mac 上的資料（例如訊息、書籤或虛擬機）會列出來，但不預先勾選。解除安裝後，在清空垃圾桶之前，可以在原視窗或「**{{Update History}}**」按「**{{Put Back}}**」還原檔案。由 Homebrew 移除的 App 要重新安裝。

## 更新來源
- **套件管理工具**：Homebrew、App Store、npm、uv、pipx、Cargo、Go、Rust（rustup）、RubyGems、mise、MacPorts、VS Code 擴充套件。Setapp、pip、Nix、conda 的項目只列出，交給它們自己的工具更新。
- **從網頁下載的 App**：App 自己的更新來源（Sparkle 或 Electron）、開發公司的伺服器、OpenUpdater 社群食譜（每天同步一次）、Installomator 規則，以及 Homebrew Cask 的資料。
- **自製 App**（放在 {{Settings}} › {{Sources}} › {{Self-made apps folder}} 指定的資料夾）：比對本機原始碼資料夾，以及 GitHub、Gitee、Codeberg、GitLab 等網站上的 Release，再從原始碼重新編譯。
- 沒偵測到任何項目的來源會先關閉，有了之後自動打開。

## 設定
- **{{Style}}**：Stackvane 視窗的九種外觀。預設的「**{{Native}}**」跟 Finder 一樣，顏色跟著 Mac 的淺色／深色模式和強調色。
- **{{General}}**：語言、開機時自動啟動、權限精靈。
- **{{Update Checks}}**：多久檢查一次、啟動時檢查、通知、自動安裝開發工具的小更新（預設關閉）、Homebrew 相依套件、社群食譜同步。
- **{{Sources}}**：關掉某個來源，它就不會出現在清單、更新數量和選單列燈號裡。
- **{{Update History}}**：更新過什麼、什麼時候更新的。

## 權限
- 第一次打開 Stackvane 時會跳出權限精靈，之後可以從「**{{Settings}} › {{General}} › {{Permissions…}}**」打開。
- **{{App Management}}**讓 Stackvane 更新時能替換 App；**{{Automation}}**讓它能在更新前結束 App；**{{Notifications}}**用來告訴你有新的更新。
- **{{Full Disk Access}}**：{{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- 每個按鈕都會跳到系統設定的對應頁面，權限打開後會顯示綠色的「**{{Enabled}}**」。

## 小提示
- 如果你已經用 GitHub CLI（`gh`）登入，Stackvane 查 GitHub 時會用你的登入，每小時能查的次數多很多。
- 遇到問題？到「**{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**」。

# 主控

常駐在選單列的 App 管理工具：一次看到這台 Mac 上所有 App、命令列工具和開發套件的來源、版本與提供商，並檢查、執行更新。

## 支援的來源
App Store（mas）、Homebrew App 與命令列（brew）、手動安裝的 App、Apple 內建 App、自製 App、npm 全域套件、pip、uv 工具、Cargo、Go（go install）、Rust 工具鏈（rustup）、VS Code 擴充套件、macOS 系統更新。沒有安裝的工具會自動略過。

## 使用
- 選單列圖示右上角的燈：綠燈 = 全部最新、紅燈 = 有更新、空心 = 檢查中或還沒檢查。點開可以直接更新單一項目、全部更新或立即檢查。
- 「設定…」（⌘,）：語言（20 種，可不跟隨系統）、開機自動啟動、自動檢查間隔、啟動時檢查、顯示相依套件、要顯示哪些來源。
- 「打開主控…」：可依來源瀏覽、搜尋、排序，右鍵可更新、在 Finder 中顯示或打開網頁。
- 更新直接在主控視窗裡執行：上方有整體進度條和即時紀錄，每一列有自己的進度條，可以隨時停止。需要密碼時主控會跳出自己的密碼視窗（密碼只交給 sudo，不會儲存）。
- 大版本更新（例如 5.x → 6.x）會標 ⚠️，付費軟體可能要重新購買授權。
- 預設每 6 小時自動檢查一次（可在設定調整）；開機自動啟動可在設定打開，或在終端機執行 `主控.app/Contents/MacOS/ZhuKong --login on`（off 關閉、status 查看）。

## 建置
    bash build.sh            # 在專案資料夾產生 主控.app
    bash build.sh --install  # 安裝到 /Applications/自製小工具/主控.app 並啟動

測試用：`主控.app/Contents/MacOS/ZhuKong --dump [--check]` 印出清單與更新結果。

紀錄：`/usr/bin/log show --predicate 'subsystem == "local.zhukong"' --info --last 1h`

## App 圖示
`tools/make_icon.swift` 畫出圖示（跟選單列圖示同一套：2×2 方塊 + 右上綠燈），做成 `Icon/AppIcon.icns`：
    swift tools/make_icon.swift /tmp/zk-icon && iconutil -c icns /tmp/zk-icon/AppIcon.iconset -o Icon/AppIcon.icns

## 翻譯
介面文字用英文原文當索引鍵（`L("...")`）。譯文放在 `tools/translations/<語言>.json`，改完執行
    python3 tools/make_strings.py tools/translations
會檢查缺漏與 `%@` 數量，並產生 `Resources/<語言>.lproj/Localizable.strings`。

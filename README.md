# 主控

常駐在選單列的 App 管理工具：一次看到這台 Mac 上所有 App、命令列工具和開發套件的來源、版本與提供商，並檢查、執行更新。

## 支援的來源
App Store（mas）、Homebrew App 與命令列（brew）、手動安裝的 App、Apple 內建 App、自製 App、npm 全域套件、pip、uv 工具、Cargo、Go（go install）、Rust 工具鏈（rustup）、VS Code 擴充套件、macOS 系統更新。沒有安裝的工具會自動略過。

## 使用
- 選單列圖示旁的數字是可更新的數量；點開可以直接更新單一項目、全部更新或立即檢查。
- 「打開主控…」：可依來源瀏覽、搜尋、排序，右鍵可更新、在 Finder 中顯示或打開網頁。
- 更新會在「終端機」執行，看得到每一步；App Store 項目需要輸入一次開機密碼。
- 大版本更新（例如 5.x → 6.x）會標 ⚠️，付費軟體可能要重新購買授權。
- 每 6 小時自動檢查一次；選單裡可以打開「開機時自動啟動」，或在終端機執行 `主控.app/Contents/MacOS/ZhuKong --login on`（off 關閉、status 查看）。

## 建置
    bash build.sh            # 在專案資料夾產生 主控.app
    bash build.sh --install  # 安裝到 /Applications/自製小工具/主控.app 並啟動

測試用：`主控.app/Contents/MacOS/ZhuKong --dump [--check]` 印出清單與更新結果。

紀錄：`/usr/bin/log show --predicate 'subsystem == "local.zhukong"' --info --last 1h`

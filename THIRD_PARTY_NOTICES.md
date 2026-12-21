# 第三方程式碼說明

## Applite（MIT）
`Sources/Shell.swift` 的做法改寫自 Applite 的 `Shell.swift`：用參數陣列直接啟動程式、不經過 shell，以及逾時先送 SIGTERM、1 秒後再 SIGKILL。

- 專案：https://github.com/milanvarady/Applite
- 授權：MIT License，Copyright (c) 2023-2026 Milán Várady

## 只參考想法、沒有使用程式碼
- Latest（GPL-3.0）、topgrade（GPL-3.0）、meta-package-manager（GPL-2.0）：只參考「把多個安裝管理工具整合在一起」的想法。
- Cork（不允許做相似產品的授權）：沒有參考程式碼。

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

# Stackvane

[English](README.md) | 繁體中文

[![Build](https://github.com/jackie30O7/Stackvane/actions/workflows/build.yml/badge.svg)](https://github.com/jackie30O7/Stackvane/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/jackie30O7/Stackvane)](https://github.com/jackie30O7/Stackvane/releases/latest)
[![License](https://img.shields.io/github/license/jackie30O7/Stackvane)](LICENSE)

Stackvane 是 macOS 選單列 App，列出已安裝的 App 與套件及其來源和版本，檢查更新，並透過各套件管理工具執行更新。

## 功能

- 集中列出 App、命令列工具與開發套件
- 在選單列顯示更新狀態，並提供可搜尋的面板
- 在 App 內執行更新，顯示進度與即時紀錄
- 每輪更新只需輸入一次管理員密碼，也可以儲存在鑰匙圈
- 一次更新全部、選取的幾個或單一項目
- 略過版本或隱藏項目的所有更新、更新紀錄，以及付費 App 大版本升級前的警示
- 更新前開啟版本說明頁
- 搜尋並安裝軟體：以名稱、說明或 GitHub 網址搜尋 Homebrew（包含作者自己的 tap），也可選擇一併搜尋 App Store
- Mac 上沒有 Homebrew 時，引導安裝
- 可在終端機使用的 `stackvane` 指令
- 解除安裝 App 並清理殘留檔案，移到垃圾桶前可逐項確認，之後也能放回去
- 將清單匯出為 CSV
- 檢查非套件管理工具安裝的 App 是否有新版本
- 支援 20 種語言

更新通知與自動更新為選用功能，預設關閉。

## 支援的來源

| 來源 | 列出 | 檢查更新 | 安裝更新 |
|---|:---:|:---:|---|
| Homebrew formula 與 cask | 是 | 是 | 是 |
| Mac App Store | 是 | 是 | 是，需要 [`mas`](https://github.com/mas-cli/mas) |
| npm（全域）、uv 工具、pipx、Cargo、Go、RubyGems | 是 | 是 | 是 |
| rustup、mise、MacPorts | 是 | 是 | 是 |
| VS Code 擴充套件 | 是 | 是 | 是 |
| 手動安裝的 App | 是 | 是，需有已知的更新來源 | 開啟下載頁面或該 App |
| 從本機原始碼建置的 App | 是 | 是 | 是，從原始碼重新建置 |
| macOS | 是 | 是 | 開啟「軟體更新」 |
| Setapp、pip、Nix、conda | 是 | 否 | 否 |

未安裝的套件管理工具會自動略過。

## 系統需求

- macOS 14 以上
- Apple 晶片或 Intel

## 安裝

使用 [Homebrew](https://brew.sh/zh-tw/)：

```bash
brew install --cask jackie30O7/tap/stackvane
```

不使用 Homebrew：

1. 從[最新版本](https://github.com/jackie30O7/Stackvane/releases/latest)下載 `Stackvane.dmg`。
2. 開啟磁碟映像檔，將 Stackvane 拖曳到「應用程式」。
3. 開啟 Stackvane。

本程式使用自簽憑證且未經 Apple 公證，因此 macOS 會阻擋首次開啟。請到 **系統設定 > 隱私權與安全性**，按 **強制打開**。

首次啟動時，權限精靈會依序帶你打開 Stackvane 使用的權限。更新 Homebrew cask 需要「App 管理」，完整解除安裝 App 需要「完全取用磁碟」，其餘為選用。

### 終端機

到 **設定 > 一般** 打開「在終端機使用『stackvane』指令」，之後即可使用：

```bash
stackvane search video player    # 加上 --app-store 會一併搜尋 App Store
stackvane install iina
stackvane updates
stackvane update --all
stackvane uninstall iina
```

安裝、更新與解除安裝前，會先列出變更內容並要求確認。所有指令請見 `stackvane help`。

### 更新

若要更新 Stackvane，請到 **設定 > 檢查更新**。以 Homebrew 安裝的版本也適用。

## 從原始碼建置

需要 Xcode Command Line Tools。

```bash
git clone https://github.com/jackie30O7/Stackvane.git
cd Stackvane
bash build.sh             # 建置 Stackvane.app
bash build.sh --install   # 建置、安裝並啟動
bash Tests/run.sh         # 執行測試
```

建置選項、架構說明與除錯方式請見[開發指南](docs/development.zh-TW.md)。

## 文件

- [使用手冊](docs/manual/zh-Hant.md)（[其他語言](docs/manual/README.md)）
- [開發指南](docs/development.zh-TW.md)
- [更新紀錄](CHANGELOG.md)
- [安全性政策](SECURITY.md)

## 參與貢獻

歡迎回報問題與提交 pull request，詳見 [CONTRIBUTING.md](CONTRIBUTING.md)。

本專案使用 Claude Code 開發，詳見 [AI 使用聲明](AI_DISCLOSURE.md)。

## 授權

[MIT](LICENSE)。使用的第三方程式碼與資料列於 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

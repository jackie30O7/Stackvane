# Contributing

[繁體中文](#參與貢獻)

## Issues

- **Bugs:** use the [bug report form](https://github.com/jackie30O7/Stackvane/issues/new?template=bug_report.yml). Include the affected item, its source, and the output from **Show Log** if an update failed. Remove private information from the log first.
- **Features and new update sources:** use the [feature request form](https://github.com/jackie30O7/Stackvane/issues/new?template=feature_request.yml).
- **Security issues:** follow the [security policy](SECURITY.md). Do not open a public issue.

## Pull requests

1. Build with `bash build.sh` and run `bash Tests/run.sh`.
2. Keep each pull request to one change, and describe how it was tested.
3. Add a test for bug fixes.
4. For interface text, update the translations as described in the [development guide](docs/development.md#translations).

## Project rules

- Do not add third-party dependencies.
- Do not run commands or scripts obtained from recipes or downloads.
- Do not copy code from GPL-licensed or unlicensed projects. Code or data under a permissive license must be credited in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Contributions are licensed under the [MIT License](LICENSE). Participants are expected to follow the [code of conduct](CODE_OF_CONDUCT.md).

---

# 參與貢獻

## 回報問題

- **錯誤**：使用[錯誤回報表單](https://github.com/jackie30O7/Stackvane/issues/new?template=bug_report.yml)，並附上受影響的項目及其來源。若更新失敗，請附上「顯示紀錄」的內容，並先移除私人資訊。
- **功能與新的更新來源**：使用[功能建議表單](https://github.com/jackie30O7/Stackvane/issues/new?template=feature_request.yml)。
- **安全性問題**：請依照[安全性政策](SECURITY.md)回報，不要建立公開的 issue。

## Pull request

1. 以 `bash build.sh` 建置，並執行 `bash Tests/run.sh`。
2. 每個 pull request 只包含一項修改，並說明測試方式。
3. 修正錯誤時請加上測試。
4. 修改介面文字時，請依照[開發指南](docs/development.zh-TW.md#翻譯)更新翻譯。

## 專案規範

- 不加入第三方相依套件。
- 不執行從食譜或下載內容取得的指令或腳本。
- 不複製 GPL 授權或未授權專案的程式碼。採用寬鬆授權的程式碼或資料時，須在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 註明出處。

貢獻內容採用 [MIT 授權](LICENSE)。參與者須遵守[行為準則](CODE_OF_CONDUCT.md)。

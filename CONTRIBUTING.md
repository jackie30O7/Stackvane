# Contributing to Stackvane

Thanks for helping! Stackvane is written by Claude Code and maintained by [Jackie30O7](https://github.com/jackie30O7) (see [AI_DISCLOSURE.md](AI_DISCLOSURE.md)).

*[繁體中文版在下方](#參與貢獻)*

## Reporting bugs
Use the [bug report form](https://github.com/jackie30O7/Stackvane/issues/new?template=bug_report.yml). Say which item and source it is about (for example "Docker, Homebrew App"), and if an update failed, paste the text from **Show Log** in the update bar. Check the log for anything private before you paste it.

## Suggesting features
Use the [feature request form](https://github.com/jackie30O7/Stackvane/issues/new?template=feature_request.yml). Say what you are trying to do, not only the button you want. New update sources are welcome: say where the app comes from and how its newest version can be found.

## Translations
Translations live in `tools/translations/<code>.json` (one line per text, English on the left) and the help text in `tools/help/<code>.md`. After editing, run `python3 tools/make_strings.py tools/translations`: it rebuilds `Resources/<code>.lproj/` and `docs/manual/`, and tells you if a line is missing.

## Code
1. `bash build.sh` builds `Stackvane.app`. It checks what it needs first and offers to install anything missing.
2. `bash Tests/run.sh` runs the automatic tests (under a minute, with fake tools; nothing on your Mac is changed). Add a test when you fix a bug.
3. Keep changes small and focused, with a short description of what you tested.
4. Don't add dependencies. Stackvane never runs scripts that come from recipes or downloads; keep it that way.
5. Don't copy code from GPL-licensed or unlicensed projects; code or data from permissive licenses (MIT, BSD, Apache) needs a credit in `THIRD_PARTY_NOTICES.md`.
6. By contributing you agree your work is released under the [MIT License](LICENSE).

Please be kind; see [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

---

# 參與貢獻

感謝你的幫忙！Stackvane 由 Claude Code 撰寫，由 [Jackie30O7](https://github.com/jackie30O7) 維護（見 [AI_DISCLOSURE.md](AI_DISCLOSURE.md)）。

## 回報問題
請使用[回報表單](https://github.com/jackie30O7/Stackvane/issues/new?template=bug_report.yml)。說明是哪個項目、哪個來源（例如「Docker，Homebrew App」）；如果是更新失敗，請貼上更新列「顯示紀錄」裡的文字。貼上前請先看一下有沒有私人資料。

## 建議新功能
請使用[建議表單](https://github.com/jackie30O7/Stackvane/issues/new?template=feature_request.yml)。請描述你想做到的事，而不只是想要的按鈕。歡迎建議新的更新來源：請說明那個 App 從哪裡下載、在哪裡可以查到最新版本。

## 翻譯
翻譯放在 `tools/translations/<語言代碼>.json`（每行一句，左邊是英文），使用說明放在 `tools/help/<語言代碼>.md`。改完後執行 `python3 tools/make_strings.py tools/translations`，它會重新產生 `Resources/<語言代碼>.lproj/` 和 `docs/manual/`，缺翻譯時也會告訴你。

## 程式碼
1. `bash build.sh` 會編譯出 `Stackvane.app`。它會先檢查需要的工具，缺少的話會引導安裝。
2. `bash Tests/run.sh` 會執行自動測試（不到一分鐘，用假的指令，不會動到你的 Mac）。修 Bug 時請加上一個測試。
3. 每次修改盡量小而集中，並簡短說明你測了什麼。
4. 不要加入相依套件。Stackvane 從不執行食譜或下載內容裡的指令，請維持這個原則。
5. 不要複製 GPL 授權或沒有授權的專案程式碼；寬鬆授權（MIT、BSD、Apache）的程式碼或資料要在 `THIRD_PARTY_NOTICES.md` 註明出處。
6. 提交貢獻即表示你同意以 [MIT 授權](LICENSE)釋出。

請友善待人，見 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。

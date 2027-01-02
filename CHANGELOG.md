# Changelog

What changed in each version of Stackvane. Stackvane was called 主控 before 2.1.0.

## 2.39.0
- New: an uninstall that was interrupted continues after Stackvane is reopened, for example when macOS asks to reopen it after you turn on Full Disk Access. Files moved before and after can be put back together.
- New: the uninstall window says when Full Disk Access is needed before you start, not after the app is already gone.
- New: on first launch, the permission wizard takes you through every permission Stackvane uses, one after another, and continues where it left off if Stackvane has to reopen. You can skip any step.
- New: the administrator password can be saved in the Keychain, or asked every time (the default). Change it in the permission wizard or in Settings › General.
- Fixed: when uninstalling, folders that Stackvane can't look into, or that have too many files to check, are no longer selected as if they held nothing important. Each one says why it wasn't checked.
- Improved: all current community recipes come with the app, so a new installation finds updates for manually installed apps sooner.
- Fixed: Stop and timeouts react right away while lookup data is downloading in the background. Before, on Macs with few processor cores, they could wait until the download finished.

## 2.38.0
- New: after uninstalling an app, Put Back restores its files from the Trash, in the same window or later in Settings › Update History. An app that Homebrew removed has to be installed again.
- New: uninstalling lists data that may exist only on this Mac, such as messages, bookmarks, password vaults and virtual machines, without selecting it.
- New: each file says why it was matched to the app.
- Improved: when the App Store fails without giving a reason, Stackvane says what to try next and offers to open the app in the App Store.
- Fixed: while installing from the App Store, Stackvane no longer covers Apple's Touch ID or password window.
- Improved: uninstalling also finds the installer Homebrew downloaded, help caches and crash reports from an app's helpers.

## 2.37.0
- New: Install Software can also search the App Store. Free apps are installed from the window; paid apps open in the App Store. It is off until you turn it on, because the search text is sent to Apple.
- New: when a Mac has no Homebrew, Stackvane offers to download its official installer, checks it and opens it. You confirm each step in the macOS installer.
- New: the `stackvane` command searches, installs, updates and uninstalls from Terminal. Turn it on in Settings › General.
- New: the author's other apps are listed in Install Software and can be installed from there.
- Improved: search matches several words in any order, understands common Chinese words, puts popular software first and can be limited to apps or command-line tools. Click a result for details.

## 2.36.0
- New: every app has an uninstall button at the end of its row. Stackvane lists the app together with the files it leaves behind, with their sizes, and moves what you select to the Trash.
- New: files that other installed apps or command-line tools may also use are listed but not selected. iCloud data, passwords and your documents are never touched.
- New: npm, uv, pipx, Cargo and VS Code extension items can be uninstalled too.
- New: click a column title in the main window to sort by it. Click again to reverse the order.
- Fixed: installing no longer uses an outdated Homebrew catalog, which could miss new software or download a version that is gone.
- Fixed: Install Software accepts full names such as `homebrew/core/wget` and `author/homebrew-tap/name`.
- Fixed: conda packages installed from a named channel or with a version range are listed, and a pipx check that gets an error page from PyPI is reported as failed.
- Fixed: the Settings window opens in the middle of the screen instead of near the top edge.

## 2.35.0
- New: Install Software (the + button in the main window) installs apps and command-line tools with Homebrew. Type a name or paste a GitHub address.
- New: when Homebrew doesn't have a GitHub project, Stackvane can look for the author's own tap. It shows where the software comes from before installing, and only that item is trusted.
- New: right-click a Homebrew item and choose Remove. Settings and data are kept, and items that other packages still use are not removed.
- New: Stackvane itself can be installed with Homebrew: `brew install --cask jackie30O7/tap/stackvane`.
- Fixed: ⌘-click and ⇧-click work when the key is released quickly.

## 2.34.0
- New: ⌘-click or ⇧-click selects several items in the main window, so you can update just those.
- New: Never Show Updates hides every update of an item. Undo it in Settings › Skipped Versions.
- Improved: a server that doesn't respond no longer holds up the whole update check.
- Fixed: the help now says where the reason an item can't be updated is shown.

## 2.33.0
- New: right-click an update and choose What's New to open its release notes before updating.
- New: Export List in the sort and filter menu saves the list you are viewing as a CSV file.

## 2.32.25
- If the network drops during a check, Stackvane checks again once it is back, instead of waiting for the next scheduled check.
- An item whose version changes during a check is checked again instead of being shown as up to date.
- Changing the language while the list is loading no longer leaves some notes in the old language.

## 2.32.24
- The update button comes back in the main window after an update fails or is cancelled, and when a newer version comes out after an item was updated. Before, the old result stayed until it was cleared.
- The menu bar light no longer turns green before macOS updates have been checked, or when that check fails.
- No "updated 0 developer tools" notification when an automatic update is cancelled.

## 2.32.23
- After pressing Stop, cancelled items are no longer counted as updated; the summary lists them separately.
- Items whose source has not been checked yet, or could not be checked, say "Not checked yet" instead of "Up to date".

## 2.32.22
- Names in the source and lookup channel lists in Settings line up.
- VoiceOver: buttons in the permissions window say which permission they belong to, the search fields have a name, and the update history says whether each update succeeded or failed.

## 2.32.21
- Starting another round of updates while the previous one is still handling a password no longer makes the password request fail at random.
- "Last checked" shows the date when the last check was not today.

## 2.32.20
- After notifications are allowed in the permissions window, the switch in Settings shows as on.
- Stackvane's entries in the system log are now kept by macOS, so a problem can still be looked up hours later.

## 2.32.19
- A check that finishes while the list is being read again no longer loses its results, which could wrongly show everything as up to date.
- Pressing Stop while a self-made app (or Stackvane itself) is being replaced finishes that app first.
- If copying a new version fails, for example because the disk is full, no half-copied app is left behind.

## 2.32.18
- Pressing Stop while Homebrew is replacing an app no longer risks losing the app: that app is finished first, and the rest are cancelled.
- Stop now also works on updates that run as administrator, such as App Store updates.
- An error such as "please try again later" is no longer mistaken for a wrong password.

## 2.32.17
- Files opened while running commands are closed right away, so they no longer pile up during long busy periods.
- If the GitHub channel is turned off, checking for a new Stackvane version in Settings really looks, instead of saying it is up to date.
- After changing the language, the notes in the list change too.
- Hiding the source you are looking at brings you back to the full list instead of an empty one.

## 2.32.16
- After an app is updated, its new version is shown right away. Before, Stackvane kept showing the old version, and sometimes the same update, until it was reopened.
- Apps pinned with brew pin are no longer offered updates.
- When Homebrew can't be read for a moment, its apps and packages stay in the list.

## 2.32.15
- After you install a macOS update and restart, Stackvane no longer keeps showing that update.
- Scheduled checks keep working when the Mac's clock is set back.
- The permissions window asks again about apps that were busy the last time, instead of leaving them out.

## 2.32.14
- Stackvane no longer checks for updates over and over, using the processor and network all the time, after it has been open for more than a day.

## 2.32.13
- Updates are found again for apps whose version page lists every release, such as VLC, 1Password, Opera, LibreOffice and pgAdmin. Stackvane used to read an old entry.
- Apps whose source only gives a build number, such as Gemini 2, Foxmail and Yuanbao, no longer always show an update.
- A build number at the end of a version, as in 6.1.0-20117, no longer counts as a newer version.

## 2.32.12
- Apps installed by hand are no longer offered an alpha or beta version from Homebrew's data when a stable version exists.
- Apps that Homebrew installs under a different name are no longer mixed up with another app of the original name.
- After an update, the check of dependent packages no longer treats apps as broken packages.
- mise: when the check fails, Stackvane now says so.

## 2.32.11
- Apps whose update feed lists only a build number are no longer always shown as having an update.
- Beta versions written like 2.0b3 are no longer offered to people using the stable version.
- Version tags such as v1.2.3b1 and x264-1.2.3 are read correctly.
- An unusual community recipe can no longer make Stackvane quit unexpectedly.
- When a self-hosted Git server can't be reached, Stackvane now says so.

## 2.32.10
- Rust: an available update is no longer reported as a failed check.
- If you cancel the password window and then start another update that needs the password, you are asked again instead of it failing right away.
- RubyGems and pipx: when the check fails, Stackvane now says so instead of showing everything as up to date.
- Nix versions are shown correctly, and download progress no longer jumps ahead with some tools.
- A damaged update history file is set aside instead of being overwritten.

## 2.32.9
- npm, Cargo and Go programs installed as a pre-release are no longer offered an older version as an update.
- Homebrew packages from third-party taps now show their updates.
- Several Go programs from one module, or two copies of one app, no longer get mixed up in the list. Go programs you built yourself are no longer shown as needing an update.
- When the VS Code Marketplace is very slow, the other results no longer wait for up to a minute.

## 2.32.8
- An item that finished updating while a check was running is no longer shown as needing an update.
- Pressing Stop at the very moment an update starts now really stops it.
- Permission errors from developer tools such as npm are no longer reported as a missing App Management permission.

## 2.32.7
- Colored text is easier to read in Sakura Soda, Cotton Sky, Parthenon and Matcha Latte, and in Native when your Mac is in light mode.
- White text on the green Update All button is easier to read in Native.

## 2.32.6
- Long languages such as German, Russian and French fit better: buttons no longer break words, and the number of updates in the panel is never cut off.
- In Arabic, Hebrew and Persian, the arrow between versions points the right way.

## 2.32.5
- Updating a self-made app only quits that copy, not other programs with the same name.
- If you open Stackvane straight from the disk image, it explains how to install it instead of failing to update later.

## 2.32.4
- Opening Stackvane again while it is running now shows its window, even if the menu bar icon is hidden behind the notch.
- The Help and Version History windows now appear in Command-Tab and the Dock.
- Settings shows the current launch-at-login and recipe sync state each time you open it.
- For contributors: tests with broken data and for a Mac without any package manager.

## 2.32.3
- Fixed a crash: Stackvane could quit in the middle of an update if an installer stopped while the password window was open.
- On Intel Macs, community recipes now look up the Intel version of an app.
- "Report a Problem" opens the page where you can pick the right form.

## 2.32.2
- The panel no longer says "up to date" while offline or when some sources couldn't be checked.
- VoiceOver now reads each row as a whole and names every icon button.
- Animations follow the Reduce Motion setting and use less power.

## 2.32.1
- Quiet by default: notifications about new updates are now off until you turn them on in Settings or the permission wizard. Automatic updates were already off by default.

## 2.32.0
- Fewer false updates: build numbers (1.2.3+45), platform names (1.4.0-macos-14) and short beta names (1.0b2) no longer count as newer. Versions written like "8.2 (1234)" no longer hide a real update.
- Versions that need a newer macOS than yours are no longer offered for apps that publish a Sparkle feed.
- Quitting while updates are running asks first, so an app isn't left half installed.
- RubyGems, pipx and mise keep known updates when a check fails.
- For contributors: automatic tests (bash Tests/run.sh), also run on every push.

## 2.31.1
- First-launch lookup data is ready in about 6 seconds instead of 30: the download is compressed (about 2 MB instead of 20) and bundled recipes are reused.
- A command that leaves a background process behind can no longer freeze update checks.
- Replacing a self-made app is safer: the old version is put back if the new one can't be moved into place. When Stackvane updates itself, it lets Homebrew finish its clean-up first.
- Formulae you pinned with brew pin are no longer offered, Cargo programs installed from Git are no longer matched to crates.io, and VS Code extensions update even without the "code" command installed.

## 2.31.0
- When you're offline or a source can't be reached, known updates stay in the list and the menu bar light no longer turns green by mistake. Stackvane checks again by itself once you're back online.
- The app list appears within seconds on first launch: lookup data (about 20 MB) now downloads in the background instead of blocking the list for half a minute.
- Automatic checks count time spent asleep, so a MacBook that sleeps a lot is no longer checked late.
- Fixes: updates added while Homebrew is cleaning up no longer get stuck waiting, and an update that finishes just as you press Cancel is recorded as done.
- npm and Cargo checks that fail now say so.

## 2.30.0
- The administrator password is asked once per round of updates, including Homebrew installers that ask on their own, and the window lists every app that needs it, with its icon.
- Paid apps with a new major version (Alfred, Bartender…) get a warning first: Skip This Version (Recommended) or Update Anyway.
- Installed from the .dmg: Stackvane updates itself from GitHub Releases, only with a download signed exactly like the installed copy.
- New setting: Self-made apps folder (Settings › Sources), instead of a fixed folder.
- Safer: web addresses from recipes must be http/https, test-only links are off by default, odd release tags can no longer freeze update checks.
- Fixes: 1.0-rc now ranks above 1.0-beta, apps with an unknown version no longer show a false update, Homebrew clean-up no longer overlaps the next check.

## 2.29.0
- Two more styles: Matcha Latte (cream and matcha green) and Sunset Drive (80s retro synthwave).

## 2.28.1
- Clicking the menu bar icon again now closes the panel.

## 2.28.0
- Seven styles in Settings: Native (the default, follows your Mac's light or dark mode and accent color like Finder), Cyber Tide (the earlier tech look), Crimson Core, Sakura Soda, Cotton Sky, Obsidian and Parthenon.

## 2.27.0
- New in Settings: Lookup Channels lists the code hosts (GitHub, Gitee, JihuLab, GitLab, Codeberg, self-hosted) and web sources (the app's own feed, makers' servers, OpenUpdater, Installomator, Homebrew Cask) used for self-made and downloaded apps, with how many items use each. Each can be turned off.

## 2.26.0
- New in Settings: Stackvane Help, Version History, Report a Problem, Check for Updates and About Stackvane.

## 2.25.0
- Update checks show results in about 3 seconds instead of 16. macOS system updates are checked separately and reused for 3 hours during automatic checks.

## 2.24.0
- If you're signed in to the GitHub CLI (gh), GitHub checks use your sign-in, which allows 5,000 checks an hour instead of 60.

## 2.23.0
- Community recipes from OpenUpdater are synced once a day and checked with SHA-256. Settings shows the sync status and has Sync Now.

## 2.22.0
- Apps not installed with Homebrew are also checked against Homebrew Cask's public data.

## 2.21.0
- Added 410 version-check rules from Installomator, matched by app name and developer Team ID.

## 2.20.0
- Self-made apps, Stackvane included, are upgraded from their local source folders.

## 2.19.0
- Self-made and downloaded apps can be checked on Gitee, Codeberg, GitLab, JihuLab and self-hosted code hosts.

## 2.18.0
- New sources: RubyGems, pipx, mise, MacPorts, Nix and conda.

## 2.17.0
- New source: Setapp. Setapp apps are marked as managed by Setapp.

## 2.16.0
- Apps downloaded from the web are tracked through their makers' servers, Sparkle, GitHub and Electron.

## 2.15.0 – 2.15.1
- New "Can't Update" section explains why. The summary cards can be clicked to show their items.

## 2.14.0
- Self-made apps are checked against GitHub Releases. Sources with nothing installed are turned off. Broken Homebrew dependencies are repaired after updates.

## 2.13.0 – 2.13.1
- Optional automatic updates for minor developer-tool updates (off by default).

## 2.12.0
- macOS notifications when new updates are found.

## 2.11.0
- Skip a version, and update history.

## 2.6.0 – 2.10.3
- Permission wizard: opens on first launch, lists every permission in order of importance, and takes you to the right page in System Settings. Shows green "Enabled" once a permission is on.

## 2.2.0 – 2.5.2
- Search, arrow keys, Return, double-click, Esc, ⌘F and right-click menus in the menu bar panel and the main window.

## 2.1.0 – 2.1.1
- Renamed to Stackvane. New menu bar panel, light-blue icon, and ⌘Tab support.

## 2.0.0
- New tech-style look. Updates run inside the window with a progress bar.

## 1.0.0 – 1.2.0
- First version: a menu bar app that lists every app and package with its source and version, and updates them. Settings, 20 languages and the app icon.

---

# 版本紀錄

Stackvane 每個版本改了什麼。2.1.0 以前叫「主控」。

## 2.39.0
- 新增：解除安裝中斷後，重新打開 Stackvane 會接著做完，例如打開「完全取用磁碟」後 macOS 要求重新打開時。中斷前後移走的檔案可以一起放回去。
- 新增：需要「完全取用磁碟」時，解除安裝視窗會在開始前就提醒，不會等 App 已經移除才說。
- 新增：第一次啟動時，權限精靈會依序帶你打開 Stackvane 用得到的所有權限；需要重新打開時，會從中斷的那一步繼續。每一步都可以略過。
- 新增：管理員密碼可以儲存在鑰匙圈，或每次都詢問（預設）。可以在權限精靈或「設定」›「一般」更改。
- 修正：解除安裝時，Stackvane 無法查看內容或檔案太多而檢查不完的資料夾，不再當成沒有重要資料而預先勾選，並會說明沒有檢查的原因。
- 改善：App 內附目前所有的社群食譜，新安裝後能更快查到手動安裝的 App 有沒有更新。
- 修正：背景正在下載對照資料時，「停止」和逾時會馬上有反應。以前在處理器核心較少的 Mac 上，可能要等下載完才會停。

## 2.38.0
- 新增：解除安裝後可以按「放回去」，把檔案從垃圾桶還原；在原視窗，或之後到「設定」›「更新紀錄」都能操作。由 Homebrew 移除的 App 要重新安裝。
- 新增：解除安裝時，可能只存在這台 Mac 上的資料（例如訊息、書籤、密碼庫和虛擬機）會列出來，但不預先勾選。
- 新增：每個檔案都會說明為什麼認為它屬於這個 App。
- 改善：App Store 安裝失敗卻沒說明原因時，會告訴你接下來可以怎麼做，並提供「在 App Store 中打開」。
- 修正：從 App Store 安裝時，Stackvane 的視窗不會再蓋住 Apple 的 Touch ID 或密碼視窗。
- 改善：解除安裝也會找出 Homebrew 下載的安裝檔、說明文件快取，以及 App 小工具的當機報告。

## 2.37.0
- 新增：「安裝軟體」可以一起搜尋 App Store。免費 App 直接在視窗裡安裝，付費 App 會在 App Store 中打開。搜尋文字會傳給 Apple，所以預設關閉。
- 新增：Mac 上沒有 Homebrew 時，可以由 Stackvane 下載官方安裝程式，核對後打開。每個步驟都由你在 macOS 的安裝程式裡確認。
- 新增：可以在終端機用 `stackvane` 指令搜尋、安裝、更新和解除安裝。請到「設定」›「一般」打開。
- 新增：「安裝軟體」會列出作者的其他 App，可以直接安裝。
- 改善：搜尋可以輸入好幾個字、不分先後順序，看得懂常用的中文詞，熱門軟體排在前面，也能只看 App 或命令列工具。點一下結果會顯示詳細資料。

## 2.36.0
- 新增：每個 App 那一列的最後面有解除安裝按鈕。Stackvane 會列出 App 和它留下的檔案與大小，勾選的會移到垃圾桶。
- 新增：其他已安裝的 App 或命令列工具可能也在用的檔案會列出來，但不會預先勾選。iCloud 資料、密碼和你的文件不會動到。
- 新增：npm、uv、pipx、Cargo 和 VS Code 擴充套件也能解除安裝。
- 新增：點主視窗的欄位標題可以照那一欄排序，再點一次反過來排。
- 修正：安裝軟體時不再使用過舊的 Homebrew 目錄，避免找不到新軟體，或下載到已經下架的版本。
- 修正：「安裝軟體」可以輸入完整名稱，例如 `homebrew/core/wget` 和 `作者/homebrew-tap/名稱`。
- 修正：指定頻道或版本範圍安裝的 conda 套件會列在清單裡；PyPI 回傳錯誤網頁時，pipx 會顯示檢查失敗，不會誤以為已是最新。
- 修正：設定視窗會開在螢幕中央，不再偏到螢幕上緣。

## 2.35.0
- 新增：「安裝軟體」（主視窗的 + 按鈕），輸入名稱或貼上 GitHub 網址，就能用 Homebrew 安裝 App 和命令列工具。
- 新增：Homebrew 沒有收錄的 GitHub 專案，可以找作者自己的 tap。安裝前會先顯示來源，而且只信任那一項。
- 新增：在 Homebrew 項目上按右鍵可以移除。設定和資料會保留，其他套件還在用的項目不會移除。
- 新增：Stackvane 本身也能用 Homebrew 安裝：`brew install --cask jackie30O7/tap/stackvane`。
- 修正：很快放開 ⌘ 或 ⇧ 時，多選也能正常作用。

## 2.34.0
- 新增：在主視窗按住 ⌘ 或 ⇧ 再點，可以選取好幾個項目，只更新這幾個。
- 新增：「永遠不顯示更新」，隱藏某個項目的所有更新；到「設定 › 略過的版本」可以取消。
- 改善：某個伺服器連不上時，不會再拖慢整輪檢查。
- 修正：使用說明改為正確寫出「無法更新」的原因顯示在哪裡。

## 2.33.0
- 新增：在可更新的項目上按右鍵選「更新內容」，更新前先看改了什麼。
- 新增：「排序與篩選」選單裡的「匯出清單」，把目前看到的清單存成 CSV 檔。

## 2.32.25
- 檢查途中斷網時，連上後會自動再查一次，不用等到下次定時檢查。
- 檢查途中剛好換了版本的項目會再查一次，不會直接顯示「已是最新」。
- 正在讀取清單時更換語言，部分說明不會再停在舊的語言。

## 2.32.24
- 更新失敗、取消，或更新完之後又出了新版本時，主視窗會重新顯示更新按鈕。以前會一直停在舊的結果，要先清除。
- 還沒查完 macOS 更新，或查詢失敗時，選單列不會先亮綠燈。
- 自動更新被取消時，不再發出「已自動更新 0 個」的通知。

## 2.32.23
- 按下「停止」後，取消的項目不再算成已更新，摘要會另外列出。
- 還沒檢查或檢查失敗的來源，項目會顯示「尚未檢查」，不再顯示「已是最新」。

## 2.32.22
- 設定裡的來源和查詢管道，名稱現在會對齊。
- 旁白：權限精靈的按鈕會說明屬於哪個權限，搜尋框有了名稱，更新紀錄會唸出每次更新成功或失敗。

## 2.32.21
- 上一輪更新還在處理密碼時就開始下一輪，要求密碼不會再隨機失敗。
- 最後一次檢查不是今天時，「上次檢查」會顯示日期。

## 2.32.20
- 在權限精靈允許通知後，設定裡的開關會正確顯示為開啟。
- Stackvane 寫到系統紀錄的內容現在會被 macOS 保留，出問題時幾小時後仍然查得到。

## 2.32.19
- 重新讀取清單的途中剛好檢查完，結果不會再消失，也不會因此誤顯示全部都是最新。
- 正在換掉自製 App（或 Stackvane 自己）時按「停止」，會先把它換完。
- 複製新版本失敗時（例如磁碟滿了），不會留下複製到一半的 App。

## 2.32.18
- Homebrew 正在換掉 App 時按「停止」，不會再讓 App 不見：會先把這個 App 裝完，其餘的取消。
- 需要管理員權限的更新（例如 App Store）現在也能用「停止」停下來。
- 「請稍後再試」之類的錯誤不會再被當成密碼錯誤。

## 2.32.17
- 執行指令時開啟的檔案會立刻關閉，長時間忙碌時不會越積越多。
- 關閉 GitHub 查詢管道後，在設定裡檢查 Stackvane 的新版本會真的去查，不會直接顯示已是最新。
- 更換介面語言後，清單裡的說明文字也會跟著換。
- 隱藏正在看的來源時，會回到完整清單，不會停在空白畫面。

## 2.32.16
- App 更新後會立刻顯示新的版本。以前要重新打開 Stackvane，否則會一直顯示舊版本，有時還會一直顯示同一個更新。
- 用 brew pin 固定版本的 App，不再顯示有更新。
- Homebrew 一時讀不到時，App 和套件會留在清單裡，不會突然消失。

## 2.32.15
- 安裝 macOS 更新並重新開機後，不會再顯示那個已經裝好的更新。
- 電腦的時鐘往回調之後，定時檢查仍會照常進行。
- 權限精靈會重新詢問上次剛好忙碌的 App，不會一直漏掉它們。

## 2.32.14
- 修正 Stackvane 連續開著超過一天後，會不停重複檢查更新，一直占用處理器和網路的問題。

## 2.32.13
- 版本頁會列出所有版本的 App（例如 VLC、1Password、Opera、LibreOffice、pgAdmin），現在找得到更新了。以前讀到的是很舊的那一筆。
- 來源只提供建置編號的 App（例如 Gemini 2、Foxmail、元寶），不會再一直顯示有更新。
- 版本號最後的建置編號（例如 6.1.0-20117）不再被當成新版。

## 2.32.12
- 手動安裝的 App，有正式版時不會再依 Homebrew 的資料推薦 alpha 或 beta 版。
- Homebrew 安裝時會改名的 App，不會再跟原名相同的另一個 App 搞混。
- 更新後檢查相依套件時，不會再把 App 誤當成壞掉的套件。
- mise 檢查失敗時，現在會說明。

## 2.32.11
- 更新來源只寫建置編號的 App，不會再一直顯示有更新。
- 寫成 2.0b3 這種縮寫的測試版，不會再推薦給使用正式版的人。
- v1.2.3b1、x264-1.2.3 這類版本標籤，現在會正確讀取。
- 格式特殊的社群食譜，不會再讓 Stackvane 意外結束。
- 連不上自架的 Git 伺服器時，現在會說明。

## 2.32.10
- Rust 有更新時，不會再同時顯示「檢查失敗」。
- 密碼視窗按了取消之後，再更新另一個需要密碼的項目時會重新詢問，不會直接失敗。
- RubyGems 和 pipx 檢查失敗時會說明，不會再顯示成全部都是最新。
- Nix 套件的版本號顯示正確；部分工具的下載進度不會再突然跳前面。
- 更新紀錄檔損壞時會另外保留，不會被直接蓋掉。

## 2.32.9
- 用 npm、Cargo、Go 安裝了測試版的程式，不會再被建議「更新」成比較舊的版本。
- 從第三方 tap 安裝的 Homebrew 套件，現在會正確顯示更新。
- 同一個 Go 模組的多支程式，或同一個 App 放了兩份，在清單裡不會再互相混淆。自己在本機編譯的 Go 程式，也不會再誤報有更新。
- VS Code 市集回應很慢時，其他結果不用再跟著等上將近一分鐘。

## 2.32.8
- 檢查更新的途中剛好更新完的項目，不會再被顯示成「可更新」。
- 更新剛開始的那一瞬間按停止，現在會真的停下來。
- npm 等開發工具的權限錯誤，不會再被誤認成缺少「App 管理」權限。

## 2.32.7
- 櫻花汽水、棉花糖天空、帕德嫩、抹茶拿鐵，以及淺色模式下的「原生」，彩色文字更清楚好讀。
- 「原生」的綠色「全部更新」按鈕，白色文字更清楚。

## 2.32.6
- 德文、俄文、法文等文字較長的語言排版更整齊：按鈕不再把字拆開，面板上的更新數量不會被切掉。
- 阿拉伯文、希伯來文和波斯文的版本箭頭方向改正了。

## 2.32.5
- 更新自製 App 時只會結束要更新的那一份，不會關掉其他同名的程式。
- 直接從磁碟映像檔打開 Stackvane 時，會說明怎麼安裝，不會等到更新時才失敗。

## 2.32.4
- Stackvane 執行中再打開一次時，會顯示主視窗；選單列圖示被瀏海擋住時也打得開。
- 「使用說明」和「版本紀錄」視窗會出現在 ⌘Tab 和 Dock。
- 每次打開設定都會顯示最新的開機啟動和食譜同步狀態。
- 給貢獻者：新增異常資料，以及沒有安裝任何套件工具的 Mac 的測試。

## 2.32.3
- 修正當機：密碼視窗開著時，如果安裝程式先結束了，Stackvane 可能會在更新途中整個關掉。
- 在 Intel Mac 上，社群食譜改查 Intel 版的 App。
- 「回報問題」改為打開可以選擇表單的頁面。

## 2.32.2
- 沒有網路或有來源查不到時，面板不再誤顯示「已是最新」。
- 旁白（VoiceOver）會把每一列整列唸出來，只有圖示的按鈕也都有名稱。
- 動畫會遵守「減少動態效果」設定，也比較省電。

## 2.32.1
- 預設不打擾：新更新的通知改成預設關閉，想要時再到設定或權限精靈打開。自動更新原本就是預設關閉。

## 2.32.0
- 減少誤報：建置編號（1.2.3+45）、平台名稱（1.4.0-macos-14）和測試版縮寫（1.0b2）不再被當成新版；「8.2 (1234)」這種寫法也不會再漏掉真正的更新。
- 使用 Sparkle 更新的 App，不再推薦你的 macOS 裝不了的版本。
- 更新進行中要結束 Stackvane 時會先提醒，避免留下裝到一半的 App。
- RubyGems、pipx、mise 檢查失敗時，會保留已知的更新。
- 給貢獻者：新增自動測試（bash Tests/run.sh），每次推送也會自動執行。

## 2.31.1
- 第一次打開時，對照資料約 6 秒就準備好（原本約 30 秒）：下載改成壓縮（約 2 MB，原本 20 MB），App 內附的食譜直接沿用。
- 外部指令留下背景程式時，不會再讓檢查更新卡住。
- 替換自製 App 更安全：新版放不進去時會把舊版放回來。Stackvane 更新自己時，會先等 Homebrew 收尾做完。
- 用 brew pin 固定版本的套件不再提示更新；從 Git 安裝的 Cargo 程式不再誤對到 crates.io；沒裝「code」指令也能更新 VS Code 擴充套件。

## 2.31.0
- 沒有網路或某個來源連不上時，已知的更新會留在清單裡，選單列也不會再誤亮綠燈；連上網路後會自動重新檢查。
- 第一次打開時幾秒內就會顯示清單：對照資料（約 20 MB）改在背景下載，不再讓清單空白半分鐘。
- 自動檢查會把睡眠的時間算進去，常常闔上的 MacBook 不會再拖很久才檢查。
- 修正：Homebrew 清理時再加入的更新不會再卡在等待中；按下取消的瞬間剛好更新完，會正確記成完成。
- npm 和 Cargo 檢查失敗時會顯示原因。

## 2.30.0
- 一輪更新只問一次管理員密碼（包含 Homebrew 安裝程式自己要的），密碼視窗會列出需要密碼的 App 和它們的圖示。
- 要付費升級的大版本（Alfred、Bartender 等）更新前會先警示：「略過這個版本（建議）」或「繼續更新」。
- 從 .dmg 安裝的 Stackvane 會從 GitHub Releases 更新自己，而且只安裝簽章跟已安裝那份一模一樣的下載檔。
- 新設定：自製 App 資料夾（設定 › 來源），不再寫死資料夾位置。
- 更安全：食譜裡的網址只接受 http/https、測試用的網址預設關閉、奇怪的版本標籤不會再讓檢查更新卡住。
- 修正：1.0-rc 會被判斷為比 1.0-beta 新、版本不明的 App 不會誤報有更新、Homebrew 收尾不會跟下一次檢查同時跑。

## 2.29.0
- 再加兩種介面風格：抹茶拿鐵（奶油白配抹茶綠）、夕陽公路（80 年代復古合成波）。

## 2.28.1
- 再點一次選單列圖示會關掉面板。

## 2.28.0
- 設定新增七種介面風格：原生（預設，跟 Finder 一樣顏色隨系統）、電光藍潮（原本的科技風）、赤紅核心、櫻花汽水、棉花糖天空、黑曜石、帕德嫩。

## 2.27.0
- 設定新增「查詢管道」：列出自製 App 和網頁下載 App 用到的程式碼平台（GitHub、Gitee、極狐 GitLab、GitLab、Codeberg、自架平台）和版本資料來源（App 內建、開發公司伺服器、OpenUpdater、Installomator、Homebrew Cask），顯示各有幾個項目在用，每一個都可以關掉。

## 2.26.0
- 設定新增：使用說明、版本紀錄、回報問題、檢查更新、關於 Stackvane。

## 2.25.0
- 檢查更新約 3 秒就有結果（原本 16 秒）。macOS 系統更新改成另外查，自動檢查時沿用 3 小時內的結果。

## 2.24.0
- 已用 GitHub CLI（gh）登入時，查 GitHub 改用你的登入，額度從每小時 60 次變成 5,000 次。

## 2.23.0
- 每天同步一次 OpenUpdater 的社群食譜，並用 SHA-256 驗證。設定裡可以看同步狀態、按「立即同步」。

## 2.22.0
- 不是用 Homebrew 安裝的 App，也會用 Homebrew Cask 的公開資料檢查更新。

## 2.21.0
- 加入 Installomator 的 410 條版本檢查規則，依 App 名稱和開發者 Team ID 對應。

## 2.20.0
- 自製 App（包括 Stackvane 自己）改從本機原始碼資料夾升級。

## 2.19.0
- 自製 App 和網頁下載的 App 支援 Gitee、Codeberg、GitLab、極狐 GitLab 與自架平台。

## 2.18.0
- 新增來源：RubyGems、pipx、mise、MacPorts、Nix、conda。

## 2.17.0
- 新增 Setapp 來源，標示由 Setapp 管理。

## 2.16.0
- 從網頁下載的 App 可以追蹤更新：各家公司伺服器、Sparkle、GitHub、Electron。

## 2.15.0 – 2.15.1
- 新增「無法更新」區並說明原因。統計卡可以點，點了列出對應項目。

## 2.14.0
- 自製 App 從 GitHub Release 檢查更新。沒有偵測到項目的來源自動關閉。更新 Homebrew 後自動修復相依套件。

## 2.13.0 – 2.13.1
- 可選的「自動安裝開發工具小更新」（預設關閉）。

## 2.12.0
- 發現新的更新時跳出 macOS 通知。

## 2.11.0
- 略過這個版本、更新紀錄。

## 2.6.0 – 2.10.3
- 權限精靈：第一次打開時跳出，依重要程度列出所有權限，按一下就跳到系統設定的對應頁面；開啟後顯示綠色「已啟用」。

## 2.2.0 – 2.5.2
- 選單列面板和主視窗支援搜尋、上下鍵、Return、點兩下、Esc、⌘F 和右鍵選單。

## 2.1.0 – 2.1.1
- 改名 Stackvane。新的選單列面板、淺藍色圖示、可以用 ⌘Tab 切換。

## 2.0.0
- 科技風介面。更新在視窗裡進行，並顯示進度條。

## 1.0.0 – 1.2.0
- 第一版：常駐選單列，列出所有 App 和套件的來源與版本並更新。設定視窗、20 種語言、App 圖示。

# Stackvane User Guide

*[All languages · 所有語言](README.md)*

## Install

1. Download `Stackvane.dmg` from [Releases](https://github.com/jackie30O7/Stackvane/releases/latest), open it and drag **Stackvane** onto the Applications shortcut.
2. Stackvane is not notarized by Apple (it is signed with a self-signed certificate), so macOS blocks it the first time. Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. The permission wizard opens in the middle of the screen. Work through it from top to bottom.

Stackvane lives in the menu bar. It lists every app and package on your Mac with its source, version and maker, checks for updates and installs them for you.

## The menu bar light
- **Green**: everything is up to date. **Red**: updates are available. **Cyan**: updating. **Hollow**: checking, or not checked yet.
- Click the light to open the panel.

## The menu bar panel
- Lists everything that has an update. Type to search.
- **↑ ↓** select an item, **Return** or a **double-click** updates it, **right-click** shows more actions, **⌘F** jumps to the search field.
- **Esc** clears the selection; press it again to close the panel.
- Updates started here show their progress right in the panel, without opening the main window.

## The main window
- The sidebar filters by group or source. The cards at the top (updates, major updates and so on) can be clicked to show their items.
- **⌘F**, **↑ ↓**, **Return**, **double-click** and **right-click** work as in the panel. **Esc** clears the selection, then the search.
- **⌘-click** or **⇧-click** selects several items; **Return** or the button at the top right then updates just those.
- **Can't update** lists items Stackvane can't update, with the reason in the **Status** column.
- Click a column title (**Name**, **Source**, **Version** or **Status**) to sort by it. Click again to reverse the order.
- **Export List…** in the **Sort and filter** menu saves the list you are viewing as a CSV file for Numbers or Excel.

## Updating
- Updates run inside Stackvane with a progress bar.
- When an update needs your password, Stackvane asks in its own window. It is saved only if you choose **Save in Keychain**.
- Some apps have to be quit before they can be updated. Stackvane asks you first.
- Right-click an item and choose **Skip Version …** to stop being told about that version.
- Choose **Never Show Updates** to hide every update of an item. Undo it under Settings › **Skipped Versions**.
- Right-click an update and choose **What's New** to see what changed before you update. It is only shown when Stackvane knows the page.

## Installing and removing
- Click **+** at the top of the main window (or press **⌘N**) to open **Install Software**, then type a name or paste a GitHub address to install with Homebrew.
- If Homebrew doesn't have it, use **Look for the author's own tap**. Stackvane shows where it comes from before installing, and only that item is trusted.
- Turn on **Also search the App Store** to include App Store results. Your search text is then sent to Apple. Free apps can be installed here; paid apps open in the App Store. This needs the free tool mas.
- **More from the author of Stackvane** in the sidebar lists the author's other apps. If your Mac has no Homebrew, Stackvane offers to download its official installer.
- To use Stackvane from Terminal, turn on **Use the “stackvane” command in Terminal** in Settings › General, then type `stackvane help`.
- Click the trash icon at the end of a row (or right-click and choose **Uninstall…**) to uninstall. An app is shown with the files it leaves behind, and what you select goes to the Trash. Items other apps may use are not selected at first. iCloud data and your documents are not touched. Homebrew items that other packages still use can't be removed.
- Each file shows why it was matched to the app. Data that may exist only on this Mac, such as messages, bookmarks or virtual machines, is listed but not selected. After uninstalling, click **Put Back** there or in **Update History** to restore the files until you empty the Trash. An app removed by Homebrew has to be installed again.

## Where updates come from
- **Package managers**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts and VS Code extensions. Setapp, pip, Nix and conda items are listed only and are updated with their own tools.
- **Apps downloaded from the web**: the app's own update feed (Sparkle or Electron), its maker's server, community recipes from OpenUpdater (synced once a day), Installomator rules and Homebrew Cask data.
- **Self-made apps** in the folder you set in Settings › Sources › Self-made apps folder: checked against their source folder and their releases on GitHub, Gitee, Codeberg, GitLab and similar sites, then rebuilt from source.
- A source with nothing installed stays off and turns itself on when something appears.

## Settings
- **Style**: nine looks for Stackvane's windows. **Native** (the default) follows your Mac's light or dark mode and accent color, like Finder.
- **General**: language, launch at login, and the permission wizard.
- **Update Checks**: how often to check, check at launch, notifications, automatic minor updates for developer tools (off by default), Homebrew dependencies, and community recipe sync.
- **Sources**: turn off a source to hide it from the list, the update count and the menu bar light.
- **Update History**: what was updated, and when.

## Permissions
- The permission wizard opens the first time you start Stackvane. Open it later from **Settings › General › Permissions…**.
- **App Management** lets Stackvane replace apps when updating. **Automation** lets it quit apps before updating them. **Notifications** tell you about new updates.
- **Full Disk Access**: Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.
- Each button opens the right page in System Settings. Once a permission is on, it shows a green **Enabled**.

## Tips
- If you're signed in to the GitHub CLI (`gh`), Stackvane uses your sign-in for GitHub checks, which allows many more checks an hour.
- Found a problem? Use **Settings › Help & Support › Report a Problem…**.

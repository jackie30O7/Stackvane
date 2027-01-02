# Stackvane 使用说明

Stackvane 常驻在菜单栏，列出你 Mac 上所有的 App 和软件包，以及它们的来源、版本和提供者，帮你检查并安装更新。

## 菜单栏的指示灯
- **绿灯**：全部都是最新版。**红灯**：有可用的更新。**青灯**：正在更新。**空心**：正在检查，或还没检查过。
- 点一下指示灯就会打开面板。

## 菜单栏面板
- 列出所有有更新的项目，直接打字即可搜索。
- **↑ ↓** 选择项目，**Return** 或**双击**更新，**右键**有更多操作，**⌘F** 跳到搜索框。
- **Esc** 先取消选择，再按一次关闭面板。
- 从面板开始的更新，进度直接显示在面板里，不会打开主窗口。

## 主窗口
- 左侧边栏可以按分类或来源筛选。顶部的统计卡（可更新、大版本更新等）点一下就会列出对应项目。
- **⌘F**、**↑ ↓**、**Return**、**双击**和**右键**的用法与面板相同。**Esc** 先取消选择，再按一次清除搜索。
- 按住 **⌘** 或 **⇧** 再点按，可以选择多个项目；按 **Return** 或右上角的按钮，就只更新所选的这几个。
- “**{{Can't update}}**”列出 Stackvane 无法更新的项目，原因写在“**{{Status}}**”栏。
- 点按栏标题（**{{Name}}**、**{{Source}}**、**{{Version}}**、**{{Status}}**）即按该栏排序，再点按一次则反向排序。
- “**{{Sort and filter}}**”菜单里的“**{{Export List…}}**”会把当前看到的列表存为 CSV 文件，Numbers 和 Excel 都能打开。

## 更新
- 更新在 Stackvane 内进行，并显示进度条。
- 需要密码时，Stackvane 会用自己的窗口询问。只有选择“**{{Save in Keychain}}**”时才会存储密码。
- 有些 App 要先退出才能更新，Stackvane 会先询问你。
- 在项目上点右键，选择“**{{Skip Version %@}}**”，就不会再提醒这个版本。
- 选择“**{{Never Show Updates}}**”会隐藏该项目的所有更新，之后可以到 {{Settings}} ›“**{{Skipped Versions}}**”取消。
- 在可更新的项目上点按右键，选择“**{{What's New}}**”，可以在更新前先看改了什么。找不到说明页面的项目不会显示此选项。

## 安装与移除
- 点按主窗口上方的 **+**（或 **⌘N**）打开“**{{Install Software}}**”，输入名称或粘贴 GitHub 网址，即可用 Homebrew 安装。
- Homebrew 没有收录时，可以点按“**{{Look for the author's own tap}}**”。安装前会先显示来源供你确认，并且只信任那一项。
- 打开“**{{Also search the App Store}}**”就会一起显示 App Store 的结果，搜索文字会发送给 Apple。免费 App 可以直接安装，付费 App 会在 App Store 中打开。此功能需要免费工具 mas。
- 边栏的“**{{More from the author of Stackvane}}**”列出作者的其他 App。Mac 上没有 Homebrew 时，Stackvane 会提供下载它的官方安装程序。
- 想在终端使用 Stackvane，请到 {{Settings}} › {{General}} 打开“**{{Use the “stackvane” command in Terminal}}**”，再输入 `stackvane help`。
- 点按列表最后面的废纸篓图标（或右键选“**{{Uninstall…}}**”）即可卸载。App 会连同它留下的文件一起列出，勾选的会移到废纸篓；可能与其他 App 共用的不会预先勾选。iCloud 中的数据和你的文稿不会受影响。仍被其他软件包使用的 Homebrew 项目无法移除。
- 每个文件都会说明为什么认为它属于这个 App。可能只存在于这台 Mac 上的数据（例如消息、书签或虚拟机）会列出来，但不预先勾选。卸载后，在清空废纸篓之前，可以在原窗口或“**{{Update History}}**”点按“**{{Put Back}}**”恢复文件。由 Homebrew 移除的 App 需要重新安装。

## 更新来源
- **软件包管理工具**：Homebrew、App Store、npm、uv、pipx、Cargo、Go、Rust（rustup）、RubyGems、mise、MacPorts、VS Code 扩展。Setapp、pip、Nix、conda 的项目只列出，交给它们自己的工具更新。
- **从网页下载的 App**：App 自带的更新源（Sparkle 或 Electron）、开发商的服务器、OpenUpdater 社区配方（每天同步一次）、Installomator 规则，以及 Homebrew Cask 的数据。
- **自制 App**（放在 {{Settings}} › {{Sources}} › {{Self-made apps folder}} 指定的文件夹）：对比本机源代码文件夹，以及 GitHub、Gitee、Codeberg、GitLab 等网站上的 Release，再从源代码重新编译。
- 没检测到任何项目的来源会先关闭，有了之后自动打开。

## 设置
- **{{Style}}**：Stackvane 窗口的九种外观。默认的“**{{Native}}**”与访达一样，颜色跟随 Mac 的浅色／深色模式和强调色。
- **{{General}}**：语言、登录时启动、权限向导。
- **{{Update Checks}}**：检查频率、启动时检查、通知、自动安装开发工具的小更新（默认关闭）、Homebrew 依赖包、社区配方同步。
- **{{Sources}}**：关闭某个来源后，它不会出现在列表、更新数量和菜单栏指示灯里。
- **{{Update History}}**：更新过什么、什么时候更新的。

## 权限
- 第一次打开 Stackvane 时会弹出权限向导，之后可以从“**{{Settings}} › {{General}} › {{Permissions…}}**”打开。
- **{{App Management}}**让 Stackvane 更新时可以替换 App；**{{Automation}}**让它可以在更新前退出 App；**{{Notifications}}**用来告诉你有新的更新。
- **{{Full Disk Access}}**：{{Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach.}}
- 每个按钮都会跳到系统设置的对应页面，权限打开后会显示绿色的“**{{Enabled}}**”。

## 小提示
- 如果你已经用 GitHub CLI（`gh`）登录，Stackvane 查询 GitHub 时会使用你的登录，每小时可查询的次数会多很多。
- 遇到问题？前往“**{{Settings}} › {{Help & Support}} › {{Report a Problem…}}**”。

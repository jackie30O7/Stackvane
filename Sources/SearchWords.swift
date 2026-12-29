import Foundation

/// 把使用者輸入的字拆成要找的詞。Homebrew 的說明都是英文，所以常用的中文詞換成對應的英文。
enum SearchWords {
    /// 「-」「_」「.」和空格當成一樣
    static func plain(_ s: String) -> String {
        String(s.lowercased().map { "-_.".contains($0) ? " " : $0 }).trimmingCharacters(in: .whitespaces)
    }

    /// 每一組都要符合；同一組裡符合一個就好
    static func groups(_ query: String) -> [[String]] {
        let q = plain(query)
        if let full = nicknames[q] { return full.split(separator: " ").map { [String($0)] } }
        var out: [[String]] = [], fillers: [[String]] = []
        for token in q.split(whereSeparator: \.isWhitespace).map(String.init) {
            guard token.contains(where: isHan) else { out.append([token]); continue }
            var rest = Substring(token), unknown = ""
            func flush() { if !unknown.isEmpty { out.append([unknown]); unknown = "" } }
            while !rest.isEmpty {
                // 從最長的詞開始比對：「影片播放器」是「影片」加「播放器」
                if let n = (1...min(longest, rest.count)).reversed().first(where: { chinese[String(rest.prefix($0))] != nil || filler.contains(String(rest.prefix($0))) }) {
                    flush()
                    let w = String(rest.prefix(n))
                    if let e = chinese[w] { out.append(e + [w]) } else { fillers.append([w]) }
                    rest = rest.dropFirst(n)
                } else { unknown.append(rest.removeFirst()) }
            }
            flush()
        }
        return out.isEmpty ? fillers : out
    }

    private static func isHan(_ c: Character) -> Bool { c.unicodeScalars.contains { $0.properties.isIdeographic } }

    private static let nicknames = ["vscode": "visual studio code", "vs code": "visual studio code", "ps": "photoshop", "word": "microsoft word"]
    /// 只是在說「軟體」，不影響要找什麼
    private static let filler: Set<String> = ["軟體", "软件", "軟件", "程式", "程序", "應用", "应用", "應用程式", "应用程序", "工具", "的", "器"]
    private static let longest = max(chinese.keys.map(\.count).max() ?? 1, filler.map(\.count).max() ?? 1)

    /// 中文（繁體、簡體）→ 英文
    private static let chinese: [String: [String]] = {
        let rows: [(String, [String])] = [
            ("瀏覽器 浏览器", ["browser"]), ("筆記 笔记 記事 记事 筆記本 笔记本", ["note"]), ("影片 视频 視頻 影音", ["video", "movie"]),
            ("播放器 播放", ["player", "play"]), ("音樂 音乐", ["music"]), ("音訊 音频 音頻 聲音 声音", ["audio", "sound"]),
            ("剪輯 剪辑", ["editor", "editing"]), ("編輯器 编辑器 編輯 编辑", ["edit"]), ("圖片 图片 圖像 图像 影像", ["image", "picture"]),
            ("照片 相片 相簿 相册", ["photo"]), ("繪圖 绘图 畫圖 画图 繪畫 绘画", ["draw", "paint"]), ("看圖 看图", ["image viewer"]),
            ("截圖 截图 截屏 螢幕截圖 屏幕截图", ["screenshot"]), ("錄影 录像 錄屏 录屏 螢幕錄影 螢幕錄製 屏幕录制", ["screen record", "recorder"]),
            ("錄音 录音", ["audio record", "recorder", "recording"]), ("壓縮 压缩 解壓縮 解压 解壓 解压缩", ["archive", "compress", "zip"]),
            ("密碼 密码", ["password"]), ("日曆 日历 行事曆", ["calendar"]), ("待辦 待办 待辦事項 待办事项 任務 任务", ["todo", "to do", "task"]),
            ("郵件 邮件 電子郵件 电子邮件 信箱 郵箱 邮箱", ["email", "mail"]), ("翻譯 翻译", ["translat"]), ("字典 詞典 词典 辭典", ["dictionary"]),
            ("輸入法 输入法", ["input method", "ime"]), ("心智圖 思维导图 思維導圖", ["mind map", "mindmap"]), ("流程圖 流程图", ["diagram", "flowchart"]),
            ("剪貼簿 剪贴板 剪貼板", ["clipboard"]), ("下載 下载", ["download"]), ("遠端桌面 远程桌面 遠端 远程", ["remote"]),
            ("聊天 通訊 通讯 即時通訊 即时通讯", ["chat", "messag"]), ("視訊會議 视频会议 會議 会议", ["meeting", "conferenc"]),
            ("辦公室 办公 辦公", ["office"]), ("試算表 表格 电子表格", ["spreadsheet"]), ("簡報 演示 幻燈片 幻灯片", ["presentation"]),
            ("字體 字体 字型", ["font"]), ("資料庫 数据库 數據庫", ["database"]), ("終端機 终端 終端", ["terminal"]), ("虛擬機 虚拟机 虛擬機器", ["virtual machine", "virtualiz"]),
            ("掃毒 防毒 杀毒 殺毒 病毒", ["antivirus", "malware", "virus"]), ("防火牆 防火墙", ["firewall"]), ("清理 清除", ["clean"]), ("解除安裝 卸载 卸載", ["uninstall"]),
            ("備份 备份", ["backup", "back up"]), ("同步", ["sync"]), ("雲端 云端 雲端硬碟 云盘 網盤 网盘", ["cloud"]), ("電子書 电子书", ["ebook", "e book"]),
            ("閱讀器 阅读器 閱讀 阅读", ["reader", "read"]), ("漫畫 漫画", ["comic", "manga"]), ("遊戲 游戏", ["game"]), ("模擬器 模拟器", ["emulator", "simulator"]),
            ("股票", ["stock"]), ("記帳 记账 財務 财务", ["finance", "budget", "accounting"]), ("天氣 天气", ["weather"]), ("地圖 地图", ["map"]),
            ("時鐘 时钟", ["clock"]), ("計時器 计时器 計時 计时 番茄鐘 番茄钟", ["timer", "pomodoro"]), ("計算機 计算器 計算器", ["calculator"]),
            ("視窗管理 窗口管理", ["window manage"]), ("視窗 窗口", ["window"]), ("選單列 菜单栏 選單 菜单", ["menu bar", "menu"]), ("滑鼠 鼠标 鼠標", ["mouse"]), ("鍵盤 键盘", ["keyboard"]),
            ("快捷鍵 快捷键", ["shortcut", "hotkey"]), ("藍牙 蓝牙", ["bluetooth"]), ("電池 电池", ["battery"]), ("監控 监控 系統監控 系统监控", ["monitor"]),
            ("檔案管理 文件管理", ["file manage"]), ("檔案 文件", ["file"]), ("傳輸 传输", ["transfer"]), ("字幕", ["subtitle"]), ("直播", ["stream"]),
            ("人工智慧 人工智能", ["ai"]), ("程式碼 代码 代碼", ["code"]), ("開發 开发", ["develop"]), ("搜尋 搜索", ["search"]), ("啟動器 启动器", ["launcher"]),
            ("桌布 壁纸 壁紙", ["wallpaper"]), ("掃描 扫描", ["scan"]), ("印表機 打印机 列印 打印", ["print"]), ("燒錄 刻录", ["burn"]), ("轉檔 转换 轉換", ["convert"]),
            ("微信", ["wechat"]), ("企業微信 企业微信", ["wecom"]), ("釘釘 钉钉", ["dingtalk"]), ("飛書 飞书", ["feishu"]), ("騰訊會議 腾讯会议", ["tencent meeting", "tencent-meeting"]),
            ("網易雲音樂 网易云音乐", ["neteasemusic", "netease"]), ("百度網盤 百度网盘", ["baidunetdisk"]), ("迅雷", ["thunder"]), ("搜狗", ["sogou"]), ("鼠鬚管 鼠须管", ["squirrel"]),
        ]
        var d: [String: [String]] = [:]
        for (keys, words) in rows { for k in keys.split(separator: " ") { d[String(k)] = words } }
        return d
    }()
}

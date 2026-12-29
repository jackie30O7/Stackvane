import Foundation

/// App Store 裡的一個 App
struct StoreApp: Identifiable, Hashable {
    var id: Int
    var name: String
    var seller: String
    var version: String
    var price: Double
    var priceText: String
    var desc: String
    var page: String
    var icon: String?
    var bundleID: String
    var minimumMacOS: String?       // 只有 Mac 專用的 App 才確定這是 macOS 的版本

    var itemID: String { Source.appStore.rawValue + ":\(id)" }
    var isFree: Bool { price == 0 }
    /// 在 App Store 裡打開
    var storeURL: URL? { URL(string: page.replacingOccurrences(of: "https://", with: "macappstore://")) }

    /// 「mas get」取得並安裝免費 App；付費的一定要使用者自己到 App Store 買
    var installItem: Item? {
        guard isFree else { return nil }
        var it = Item(name: name, source: .appStore, key: String(id), version: "")
        it.latest = version.isEmpty ? nil : version
        it.vendor = seller
        it.homepage = page
        it.detail = bundleID
        it.action = .install
        it.update = Command(program: "mas", args: ["get", String(id)], sudo: true)
        return it
    }
}

/// 用 mas 搜尋 App Store。搜尋文字會傳給 Apple，所以只有使用者打開這個選項時才查
enum AppStoreSearch {
    enum Found: Equatable { case apps([StoreApp]), noMas, failed }

    /// 會連網路，要在背景執行緒呼叫
    static func find(_ text: String, limit: Int = 30) -> Found {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 1 else { return .apps([]) }
        guard Shell.which("mas") != nil else { return .noMas }
        let r = Shell.run("mas", ["search", "--json", "--price", "--", t], timeout: 30)
        let apps = parse(r.out)
        // 找不到時 mas 也會回報失敗，跟連不上網路分開
        if apps.isEmpty, !r.ok, !r.err.lowercased().contains("no apps found") { return .failed }
        return .apps(Array(apps.prefix(limit)))
    }

    /// 一行一個 App 的 JSON
    static func parse(_ out: String) -> [StoreApp] {
        var seen = Set<Int>()
        return out.split(separator: "\n").compactMap { line in
            guard let m = Inventory.json(String(line)) as? [String: Any], let id = (m["adamID"] as? NSNumber)?.intValue, id > 0,
                  let name = m["name"] as? String, let page = m["appStorePageURL"] as? String, page.hasPrefix("https://apps.apple.com/"),
                  let price = (m["price"] as? NSNumber)?.doubleValue, seen.insert(id).inserted else { return nil }     // 不知道價格的不列，免得把付費的當成免費
            // 只能在 iPhone、iPad 上用的不列
            let devices = m["supportedDevices"] as? [String] ?? []
            guard devices.isEmpty || devices.contains(where: { $0.hasPrefix("MacDesktop") }) else { return nil }
            let icon = (m["icon100URL"] as? String).flatMap { $0.hasPrefix("https://") && URL(string: $0)?.host?.hasSuffix(".mzstatic.com") == true ? $0 : nil }
            return StoreApp(id: id, name: name, seller: m["sellerName"] as? String ?? "", version: m["version"] as? String ?? "", price: price,
                            priceText: m["formattedPrice"] as? String ?? "", desc: (m["description"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            page: page, icon: icon, bundleID: m["bundleID"] as? String ?? "",
                            minimumMacOS: m["kind"] as? String == "mac-software" ? m["minimumOSVersion"] as? String : nil)
        }
    }

    enum Row: Identifiable, Hashable {
        case brew(BrewPackage), store(StoreApp)
        var id: String { switch self { case .brew(let p): p.id; case .store(let a): a.itemID } }
    }

    /// 兩邊的結果合在一起：同一個軟體排在一起讓使用者選，其餘輪流排（兩邊都是最相關的在前面）
    static func mix(_ brew: [BrewPackage], _ store: [StoreApp]) -> [Row] {
        guard !store.isEmpty else { return brew.map(Row.brew) }
        /// 「Keynote：設計簡報」「Slack for Desktop」只比冒號、橫線前面的名稱
        func key(_ s: String) -> String { String(s.lowercased().prefix { !":：-–—|(（".contains($0) }).trimmingCharacters(in: .whitespaces) }
        var rest = store, out: [Row] = []
        for p in brew {
            out.append(.brew(p))
            if p.isApp, let i = rest.firstIndex(where: { key($0.name) == key(p.title) }) { out.append(.store(rest.remove(at: i))) }
            else if !rest.isEmpty, !brew.contains(where: { $0.isApp && key($0.title) == key(rest[0].name) }) { out.append(.store(rest.removeFirst())) }
        }
        return out + rest.map(Row.store)
    }
}

#!/usr/bin/env python3
"""把 <語言>.json 翻譯（英文鍵 → 譯文）轉成 Resources/<語言>.lproj/Localizable.strings，並檢查缺漏與 %@ 數量。

用法：python3 tools/make_strings.py tools/translations
"""
import json, os, re, sys

src = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
keys = json.load(open(os.path.join(src, "keys.json"), encoding="utf-8"))
langs = ["en", "zh-Hant", "zh-Hans", "ja", "ko", "th", "fil", "vi", "id", "de", "fr", "it",
         "es", "pt", "ru", "hi", "ar", "he", "fa", "tr"]

def esc(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")

ok = True
for lang in langs:
    tr = {k: k for k in keys} if lang == "en" else json.load(open(os.path.join(src, lang + ".json"), encoding="utf-8"))
    missing = [k for k in keys if k not in tr or not str(tr[k]).strip()]
    bad = [k for k in keys if k in tr and tr[k].count("%@") != k.count("%@")]
    bad += [k for k in keys if k in tr and re.search(r"%(?!@)[a-z0-9]", tr[k])]
    if missing or bad:
        ok = False
        print(f"{lang}: 缺 {len(missing)}，參數不符 {len(bad)}", missing[:3], bad[:3])
    d = os.path.join(root, "Resources", lang + ".lproj")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "Localizable.strings"), "w", encoding="utf-8") as f:
        f.write(f"/* Stackvane — {lang} */\n\n")
        for k in keys:
            f.write(f'"{esc(k)}" = "{esc(tr.get(k, k))}";\n')
# InfoPlist.strings：macOS 跳出「Stackvane 想要控制…」詢問時顯示的說明
ip = json.load(open(os.path.join(src, "infoplist.json"), encoding="utf-8"))
for lang in langs:
    if lang not in ip:
        ok = False; print(f"{lang}: infoplist.json 缺翻譯")
        continue
    with open(os.path.join(root, "Resources", lang + ".lproj", "InfoPlist.strings"), "w", encoding="utf-8") as f:
        f.write(f'"NSAppleEventsUsageDescription" = "{esc(ip[lang])}";\n')

# 使用說明：tools/help/<語言>.md 裡的 {{英文鍵}} 換成該語言的介面文字，確保說明跟按鈕上的字一致
helpdir = os.path.join(root, "tools", "help")
for lang in langs:
    hp = os.path.join(helpdir, lang + ".md")
    if not os.path.exists(hp):
        ok = False; print(f"{lang}: 缺使用說明 tools/help/{lang}.md"); continue
    tr = {k: k for k in keys} if lang == "en" else json.load(open(os.path.join(src, lang + ".json"), encoding="utf-8"))
    def sub(m):
        k = m.group(1)
        if k not in keys:
            global ok; ok = False; print(f"{lang}: 使用說明用到不存在的鍵 {k!r}"); return k
        return tr.get(k, k).replace("%@", "…")
    text = re.sub(r"\{\{(.+?)\}\}", sub, open(hp, encoding="utf-8").read())
    with open(os.path.join(root, "Resources", lang + ".lproj", "Help.md"), "w", encoding="utf-8") as f:
        f.write(text)

# 完整使用手冊（給 GitHub）：docs/manual/<語言>.md = 「安裝」段落 + App 裡同一份使用說明
man = json.load(open(os.path.join(root, "tools", "manual", "install.json"), encoding="utf-8"))
mdir = os.path.join(root, "docs", "manual")
os.makedirs(mdir, exist_ok=True)
index = ["# Stackvane User Guide · 使用手冊", "",
         "The same guide that opens from Settings › Stackvane Help…, plus how to install, in every language Stackvane supports.", "",
         "和「設定 › 使用說明…」相同的內容，再加上安裝方法，提供 Stackvane 支援的所有語言。", ""]
order = ["en", "zh-Hant"] + sorted(l for l in langs if l not in ("en", "zh-Hant"))
for lang in order:
    if lang not in man:
        ok = False; print(f"{lang}: 缺手冊的安裝段落 tools/manual/install.json"); continue
    title, inst_h, inst = man[lang]
    help_text = open(os.path.join(root, "Resources", lang + ".lproj", "Help.md"), encoding="utf-8").read()
    body = help_text.split("\n", 1)[1] if help_text.startswith("# ") else help_text
    with open(os.path.join(mdir, lang + ".md"), "w", encoding="utf-8") as f:
        f.write(f"# {title}\n\n*[All languages · 所有語言](README.md)*\n\n## {inst_h}\n\n{inst}\n" + body)
    index.append(f"- [{title}]({lang}.md) — `{lang}`")
with open(os.path.join(mdir, "README.md"), "w", encoding="utf-8") as f:
    f.write("\n".join(index) + "\n")

print("OK" if ok else "有問題，請看上面")
sys.exit(0 if ok else 1)

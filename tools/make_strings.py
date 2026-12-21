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

print("OK" if ok else "有問題，請看上面")
sys.exit(0 if ok else 1)

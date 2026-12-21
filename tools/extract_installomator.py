#!/usr/bin/env python3
"""把 Installomator（Apache-2.0）的 label 轉成 Stackvane 的版本檢查規則。

只讀資料，不執行任何 shell。轉得動的四種：
  repo    ：versionFromGit / downloadURLFromGit 擁有者 專案 → GitHub Release
  sparkle ：curl "固定網址" | xpath …sparkle… → Sparkle 更新網址
  json    ：變數=$(curl "固定網址") + getJSONValue "$變數" "簡單路徑" → JSON 欄位
  redirect：downloadURL="固定網址" + curl -fsIL "${downloadURL}" | grep location → 跳轉後的檔名
用法：extract_installomator.py <Installomator 的 fragments/labels 資料夾> <輸出 json>
"""
import json, os, re, sys

labels_dir, out = sys.argv[1], sys.argv[2]
FIXED_URL = r'"(https://[^"$`\s]+)"'          # 不含變數的網址
rules = {}
rank = {"repo": 0, "json": 1, "sparkle": 2, "redirect": 3}

def var(body, key):
    m = re.search(r'^\s*' + key + r'="([^"$`]+)"\s*$', body, re.M)
    return m.group(1) if m else None

for fn in sorted(os.listdir(labels_dir)):
    if not fn.endswith(".sh"): continue
    body = open(os.path.join(labels_dir, fn), encoding="utf-8", errors="replace").read()
    label = fn[:-3]
    name, team = var(body, "name"), var(body, "expectedTeamID")
    if not name or not team or not re.fullmatch(r"[A-Z0-9]{10}", team): continue
    # 同一個 label 依 CPU 架構分支時，只看第一個分支，避免拿到另一個架構的網址
    rule = None
    if (m := re.search(r'(?:versionFromGit|downloadURLFromGit)\s+"?([A-Za-z0-9_.-]+)"?\s+"?([A-Za-z0-9_.-]+)"?', body)):
        rule = {"kind": "repo", "repo": m.group(1) + "/" + m.group(2)}
    elif (m := re.search(r'appNewVersion=\$\(\s*curl [^|]*?' + FIXED_URL + r'[^|]*\|\s*xpath[^\n]*sparkle:(shortVersionString|version)', body)):
        rule = {"kind": "sparkle", "url": m.group(1)}
    elif re.search(r'(xpath|xmllint)', body) and re.search(r'(sparkle|enclosure)', body) and \
            (m := re.search(r'curl [^\n|)]*?' + FIXED_URL, body)):
        # 先把 appcast 存進變數再用 xmllint 讀的寫法
        rule = {"kind": "sparkle", "url": m.group(1)}
    else:
        for jm in re.finditer(r'appNewVersion=\$?\(?\s*"?\$\(getJSONValue "\$\{?(\w+)\}?" "([A-Za-z0-9_.]+)"\)|appNewVersion=\$\(getJSONValue "\$\{?(\w+)\}?" "([A-Za-z0-9_.]+)"\)', body):
            v, key = (jm.group(1), jm.group(2)) if jm.group(1) else (jm.group(3), jm.group(4))
            cm = re.search(r'^\s*' + v + r'="?\$\(\s*curl [^)|]*?' + FIXED_URL + r'[^)|]*\)"?\s*$', body, re.M)
            if cm:
                rule = {"kind": "json", "url": cm.group(1), "key": key.lstrip(".")}
                break
        if not rule:
            dl = var(body, "downloadURL")
            if dl and dl.startswith("https://") and re.search(r'curl -fsIL "?\$\{?downloadURL\}?"? \| grep -i "?\^location', body):
                rule = {"kind": "redirect", "url": dl}
    if not rule: continue
    rule.update({"name": name, "teamID": team, "label": label})
    k = (name, team)
    if k not in rules or rank[rule["kind"]] < rank[rules[k]["kind"]]:
        rules[k] = rule

res = sorted(rules.values(), key=lambda r: r["name"].lower())
json.dump(res, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
from collections import Counter
print(len(res), dict(Counter(r["kind"] for r in res)))

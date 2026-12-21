#!/usr/bin/env python3
"""實際查一次每條 Installomator 規則，只留下查得到版本號的。
用法：probe_installomator.py <extract 的輸出> <Resources/installomator-recipes.json>
GitHub 規則用 `gh api` 查（有登入額度比較高）；其他用 curl。"""
import json, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

src, out = sys.argv[1], sys.argv[2]
rules = json.load(open(src, encoding="utf-8"))
VER = re.compile(r"^[0-9]+(?:[._][0-9A-Za-z]+)*(?:[-+ ][0-9A-Za-z.]+)?$")

def curl(*args):
    try:
        return subprocess.run(["curl", "-sS", "-m", "20", "-A", "Stackvane", *args],
                              capture_output=True, text=True, timeout=30).stdout
    except Exception:
        return ""

def sparkle(xml):
    for pat in (r'sparkle:shortVersionString="([^"]+)"', r'<sparkle:shortVersionString>([^<]+)<',
                r'sparkle:version="([^"]+)"', r'<sparkle:version>([^<]+)<'):
        m = re.search(pat, xml)
        if m: return m.group(1).strip()

def jpath(obj, key):
    for k in key.split("."):
        if isinstance(obj, dict) and k in obj: obj = obj[k]
        elif isinstance(obj, list) and k.isdigit() and int(k) < len(obj): obj = obj[int(k)]
        else: return None
    return obj if isinstance(obj, (str, int, float)) else None

def probe(r):
    k = r["kind"]
    try:
        if k == "repo":
            t = subprocess.run(["gh", "api", f"repos/{r['repo']}/releases/latest", "--jq", ".tag_name"],
                               capture_output=True, text=True, timeout=30).stdout.strip()
            v = re.search(r"[0-9]+(?:[._][0-9]+)*(?:[-+.][0-9A-Za-z.]+)?$", t)
            return v.group(0).replace("_", ".") if v else None
        if k == "sparkle":
            return sparkle(curl("-L", "--max-filesize", "5000000", r["url"]))
        if k == "json":
            v = jpath(json.loads(curl("-L", r["url"])), r["key"])
            return str(v) if v is not None else None
        if k == "redirect":
            final = curl("-IL", "-o", "/dev/null", "-w", "%{url_effective}", r["url"])
            m = re.search(r"([0-9]+(?:\.[0-9]+){1,3})[^/]*$", final.split("?")[0])
            return m.group(1) if m else None
    except Exception:
        return None

with ThreadPoolExecutor(16) as ex:
    found = list(ex.map(probe, rules))
keep = []
for r, v in zip(rules, found):
    if v and VER.match(v.strip()) and len(v) <= 40:
        keep.append(r)
    else:
        print("drop", r["kind"], r["name"], repr(v)[:40], file=sys.stderr)
json.dump(keep, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
from collections import Counter
print(f"{len(keep)}/{len(rules)}", dict(Counter(r["kind"] for r in keep)))

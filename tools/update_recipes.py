#!/usr/bin/env python3
"""更新 App 內附的 OpenUpdater 食譜（Resources/OpenUpdaterRecipes），每次發佈前執行。

附的越新，新使用者第一次啟動要下載的就越少。每個檔案都以清單裡的 SHA-256 核對，全部成功才寫入。
Stackvane 已經同步到這台 Mac 的檔案會直接拿來用，不重複下載。

用法：python3 tools/update_recipes.py
"""
import hashlib, json, os, re, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

BASE = "https://raw.githubusercontent.com/chenasraf/OpenUpdater/master/OpenUpdater"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEST = os.path.join(ROOT, "Resources", "OpenUpdaterRecipes")
SYNCED = os.path.expanduser("~/Library/Application Support/Stackvane/OpenUpdaterRecipes")

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Stackvane"}), timeout=30) as r:
        return r.read()

def fetch(e):
    name, sha = e["file"], e["sha"]
    for d in (DEST, SYNCED):
        try:
            data = open(os.path.join(d, name), "rb").read()
        except OSError:
            continue
        if hashlib.sha256(data).hexdigest() == sha:
            return name, data
    data = get(f"{BASE}/Recipes/{name}")
    if hashlib.sha256(data).hexdigest() != sha:
        raise ValueError(f"{name}: SHA-256 不符")
    return name, data

recipes = json.loads(get(BASE + "/RecipeManifest.json"))["recipes"]
# 檔名只能是單純的檔名（規則同 RecipeSync.swift）
recipes = [e for e in recipes if re.fullmatch(r"[^./][^/]*\.yml", e["file"])]
if not recipes:
    sys.exit("清單是空的，沒有更新")
with ThreadPoolExecutor(8) as pool:
    files = dict(pool.map(fetch, recipes))
for f in os.listdir(DEST):
    if f.endswith(".yml") and f not in files:
        os.remove(os.path.join(DEST, f))
for name, data in files.items():
    with open(os.path.join(DEST, name), "wb") as f:
        f.write(data)
print(f"OK：{len(files)} 份食譜。請更新 THIRD_PARTY_NOTICES.md 裡的數量和日期")

"""Fetches the Store's app pictures while building, so the Store itself never has to ask anyone for them."""
import concurrent.futures, json, pathlib, sys, urllib.parse, urllib.request
root = pathlib.Path(sys.argv[1]) / "usr/share/orion"; out = root / "app-art"; out.mkdir(exist_ok=True)
def get(a):
    urls = [f"https://dl.flathub.org/repo/appstream/x86_64/icons/128x128/{a['art']}.png"] if "art" in a else []
    for u in 3 * (urls + ["https://www.google.com/s2/favicons?sz=128&domain=" + urllib.parse.quote(a["site"])]):   # a hiccup on their side shouldn't cost an app its picture
        try:
            with urllib.request.urlopen(u, timeout=20) as r: b = r.read()
            if b[:4] == b"\x89PNG" and int.from_bytes(b[16:20], "big") >= 48: (out / (a["id"].lower() + ".png")).write_bytes(b); return None
        except OSError: pass
    return a["name"]
with concurrent.futures.ThreadPoolExecutor(12) as p: miss = [m for m in p.map(get, json.loads((root / "windows-apps.json").read_text(encoding="utf-8"))["apps"]) if m]
print("app art: no good picture for", miss)

#!/usr/bin/env python3
"""Takes the pictures of every screen again.

  tools/pictures.py mac       <Mustard.app>  [set ...]   a debug build of the Mac app
  tools/pictures.py android   <device id>    [set ...]   a debug build already installed there, for example emulator-5554
  tools/pictures.py overview                             the sheets in pictures/1-overview (needs ImageMagick)

Pictures land in pictures/mac and pictures/android. Only the overview sheets are kept in git.
Android sets "large-text", "tablet" and "sideways" change the device's size or font and put it back afterwards.
"""
import json, os, pathlib, subprocess, sys, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent / "pictures"
R = "home chat history voice memory projects search tools activity notifications models settings privacy transfer backup welcome problems goals".split()
P = "loading empty success failure".split()
SEASONS = "winter spring summer autumn christmas".split()
N = {r: f"{i:02d}-{r}" for i, r in enumerate(R, 1)}
swap = lambda i: "light" if i % 2 else "dark"

both = [dict(name=f"{N[r]}-{t}", route=r, theme=t) for r in R for t in ("dark", "light")]
states = [dict(name=f"{N[r]}-{p}", route=r, phase=p, theme=swap(i + j), season=SEASONS[i % 4]) for i, r in enumerate(R) for j, p in enumerate(P)]
seasons = [dict(name=f"{r}-{s}-{t}", route=r, season=s, theme=t, phase="success") for r in ("home", "chat", "voice") for s in SEASONS for t in ("dark", "light")]
steps = [dict(name=f"welcome-{i + 1}", route="welcome", theme=swap(i), step=i) for i in range(4)]
real_and_sample = lambda **x: [dict(name=f"{N[r]}-{w}", route=r, theme=swap(i), phase=p, **x) for i, r in enumerate(R) for w, p in (("now", None), ("sample", "success"))]

MAC = {
    "as-it-is-now": both, "with-sample-content": states, "seasons": seasons, "welcome": steps,
    "quick-bar": [dict(name=f"{q}-{w}-{t}", route="chat", quick=q, theme=t, phase=p) for q in ("bar", "chat") for w, p in (("now", None), ("sample", "success")) for t in ("dark", "light")]
        + [dict(name=f"{q}-large-text", route="chat", quick=q, theme="dark", scale=2.0, width=760, height=h) for q, h in (("bar", 420), ("chat", 940))],
    "large-text": real_and_sample(scale=2.0, width=1240, height=1300),
    "small-window": [dict(name=N[r], route=r, theme=swap(i), phase="success", season="autumn", width=720, height=900) for i, r in enumerate(R)],
}
ANDROID = {
    "as-it-is-now": both, "with-sample-content": states, "seasons": seasons, "large-text": real_and_sample(),
    "panels": [dict(name="more", route="home", theme="dark", sheet="more"), dict(name="what-it-may-use", route="chat", theme="light", sheet="context")] + steps,
    "tablet": real_and_sample(), "sideways": real_and_sample(),
}

def clean(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for f in folder.glob("*.png"): f.unlink()

def mac(app, only):
    for name in only or MAC:
        out = ROOT / "mac" / name; clean(out)
        with tempfile.TemporaryDirectory() as d:
            (pathlib.Path(d) / "shots.json").write_text(json.dumps([{k: v for k, v in s.items() if v is not None} for s in MAC[name]]))
            subprocess.run([f"{app}/Contents/MacOS/Mustard", "--snapshots", d, "-ApplePersistenceIgnoreState", "YES"], check=True, capture_output=True)
            for f in pathlib.Path(d).glob("*.png"): f.replace(out / f.name)
            labels = pathlib.Path(d) / "labels.txt"
            if labels.exists(): (out / "labels.txt").write_text(labels.read_text())
        print(name, len(list(out.glob("*.png"))))

def android(device, only):
    tool = os.path.expanduser("~/Library/Android/sdk/platform-tools/adb")
    adb = lambda *a: subprocess.run([tool, "-s", device, *a], capture_output=True, check=True).stdout
    before = {"large-text": [("settings", "put", "system", "font_scale", "2.0")], "tablet": [("wm", "size", "1600x2560"), ("wm", "density", "320")], "sideways": [("wm", "size", "2400x1080"), ("wm", "density", "420")]}
    after = [("settings", "put", "system", "font_scale", "1.0"), ("wm", "size", "reset"), ("wm", "density", "reset")]
    for name in only or ANDROID:
        out = ROOT / "android" / name; clean(out)
        try:
            for c in before.get(name, []): adb("shell", *c)
            if name in before: time.sleep(2)
            for s in ANDROID[name]:
                extras = ["--ez", "still", "true"]
                for k, v in s.items():
                    if v is not None and k != "name": extras += ["--ei" if isinstance(v, int) else "--es", k, str(v)]
                adb("shell", "am", "start", "-W", "-n", "com.kiqa.mustard.dev/com.kiqa.mustard.MainActivity", *extras); time.sleep(0.9)
                (out / f"{s['name']}.png").write_bytes(adb("exec-out", "screencap", "-p"))
        finally:
            if name in before:
                for c in after: adb("shell", *c)
        print(name, len(list(out.glob("*.png"))))

def overview():
    out = ROOT / "1-overview"; out.mkdir(parents=True, exist_ok=True)
    def sheet(name, files, across, width):
        files = [ROOT / f for f in files]; missing = [str(f) for f in files if not f.exists()]
        if missing: sys.exit(f"{name}: missing {missing[:3]}")
        subprocess.run(["magick", "montage", *map(str, files), "-resize", f"{width}x", "-tile", f"{across}x", "-geometry", "+8+8", "-background", "#6b6b6b", "-quality", "88", str(out / f"{name}.jpg")], check=True)
        print(name, (out / f"{name}.jpg").stat().st_size // 1024, "KB")
    three = ("home", "chat", "voice")
    sheet("01-home-chat-voice-mac", [f"mac/as-it-is-now/{N[r]}-dark.png" for r in three] + [f"mac/as-it-is-now/{N[r]}-light.png" for r in three] + [f"mac/seasons/{r}-winter-dark.png" for r in three], 3, 1100)
    sheet("02-home-chat-voice-android", [f"android/as-it-is-now/{N[r]}-{t}.png" for t in ("dark", "light") for r in three] + [f"android/seasons/{r}-winter-dark.png" for r in three], 9, 480)
    for i, (app, across, width) in enumerate((("mac", 4, 900), ("android", 9, 420))):
        for j, t in enumerate(("dark", "light")): sheet(f"0{3 + i * 2 + j}-all-18-{app}-{t}", [f"{app}/as-it-is-now/{N[r]}-{t}.png" for r in R], across, width)
    for i, (app, across, width) in enumerate((("mac", 4, 900), ("android", 8, 420))): sheet(f"0{7 + i}-every-state-{app}", [f"{app}/with-sample-content/{N[r]}-{p}.png" for r in R for p in P], across, width)
    sheet("09-seasons-mac", [f"mac/seasons/{r}-{s}-{t}.png" for t in ("light", "dark") for r in ("home", "voice") for s in SEASONS], 5, 760)
    sheet("10-seasons-android", [f"android/seasons/{r}-{s}-{t}.png" for t in ("light", "dark") for r in ("home", "voice") for s in SEASONS], 10, 400)
    sheet("11-large-text-mac", [f"mac/large-text/{N[r]}-now.png" for r in R], 6, 620)
    sheet("12-large-text-android", [f"android/large-text/{N[r]}-now.png" for r in R], 9, 420)

if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["mac"] and len(a) > 1: mac(a[1], a[2:])
    elif a[:1] == ["android"] and len(a) > 1: android(a[1], a[2:])
    elif a[:1] == ["overview"]: overview()
    else: sys.exit(__doc__)

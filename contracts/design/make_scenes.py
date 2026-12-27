#!/usr/bin/env python3
"""Draws the seasonal landscapes as pixel art. Day scenes for light mode, night scenes for dark mode.

Every pixel is either drawn or see-through, so the page colour shows between them (ordered dithering).
Pure Python, no packages, same output every time.
"""
import json, math, struct, sys, zlib
from pathlib import Path

W, H = 960, 180
TOP = 60   # extra rows of open sky above, at negative y
HERE = Path(__file__).parent
BAYER = [[0]]
while len(BAYER) < 8:
    n = len(BAYER)
    BAYER = [[4 * BAYER[y % n][x % n] + [[0, 2], [3, 1]][y // n][x // n] for x in range(2 * n)] for y in range(2 * n)]


def rnd(n, seed=0):
    v = math.sin(n * 127.1 + seed * 311.7) * 43758.5453
    return v - math.floor(v)


def noise(x, seed):
    i = math.floor(x); f = x - i; f = f * f * (3 - 2 * f)
    return rnd(i, seed) * (1 - f) + rnd(i + 1, seed) * f


def fbm(x, seed, octaves=4):
    s = a = 0.0; g = 0.5
    for o in range(octaves):
        s += g * noise(x * 2 ** o, seed + o); a += g; g *= 0.5
    return s / a


class Scene:
    def __init__(self, season, night):
        self.season, self.night = season, night
        self.tone = [[0.0 if night else 1.0] * W for _ in range(H + TOP)]   # 1 = light, 0 = dark
        self.solid = {}                                                 # (x, y) -> colour key, drawn as is

    def put(self, x, y, tone):
        if 0 <= x < W and -TOP <= y < H:
            self.tone[y + TOP][x] = tone; self.solid.pop((x, y), None)

    def dot(self, x, y, key):
        if 0 <= x < W and -TOP <= y < H: self.solid[(x, y)] = key

    # Sky: a soft band of light above the horizon, stars at night, thin clouds by day.
    def sky(self, horizon, strength):
        for y in range(-TOP, horizon + 12):
            k = max(0.0, 1 - (horizon - y) / 80)
            for x in range(W):
                if self.night: self.put(x, y, strength * k * k)
                else:
                    c = fbm(x * 0.012 + y * 0.03, 90) * max(0, 1 - abs(y - horizon + 78) / 34)
                    self.put(x, y, 1 - 0.16 * k * k - (0.30 * c if c > 0.42 else 0))
        if self.night:
            for i in range(210):
                x, y = int(rnd(i, 5) * W), int(rnd(i, 6) ** 1.3 * (horizon - 40 + TOP)) - TOP
                self.put(x, y, 1.0)
                if i % 19 == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): self.put(x + dx, y + dy, 0.55)

    def ridge(self, base, amp, scale, seed):
        return [base - amp * fbm(x * scale, seed) for x in range(W)]

    # Mountains with a lit side and a shaded side; snow above a ragged line.
    def mountains(self, top, snowline, lit, shade, rock):
        for x in range(W):
            for y in range(max(0, int(top[x])), H):
                d = y - top[x]; sx = int(x - d * 0.55) % W
                rising = top[(sx + 3) % W] < top[(sx - 3) % W]
                snow = d < snowline * (0.55 + 0.9 * noise(x * 0.16, 44)) if snowline else False
                if snow: t = lit if rising else shade
                else: t = rock * (1.15 if rising else 0.75)
                self.put(x, y, t)

    def ground(self, top, near, far, lines=0.0):
        for x in range(W):
            for y in range(max(0, int(top[x])), H):
                d = (y - top[x]) / max(1, H - top[x])
                t = near + (far - near) * d + 0.10 * (fbm(x * 0.03 + d * 3, 71) - 0.5)
                if d < 0.05: t += 0.12
                if lines:
                    k = (x - W / 2) / (0.25 + d) * 0.05
                    if abs(k - round(k)) < 0.16: t -= lines * (0.3 + d)
                self.put(x, y, t)

    def conifer(self, x, y, h, body, lights=False):
        for j in range(h):
            tier = (j % max(3, h // 5)) / max(3, h // 5)
            half = int((j / h) * h * 0.30 * (0.62 + 0.38 * tier)) + (1 if j > 1 else 0)
            for i in range(-half, half + 1):
                edge = tier < 0.34 and i < half * 0.4 and j > 2
                self.put(x + i, y - h + j, 0.95 if edge and self.season in ("winter", "christmas") else body)
                if lights and (i * 3 + j * 5) % 11 == 0 and abs(i) < half: self.dot(x + i, y - h + j, "accent" if (i + j) % 2 else "accent2")
        for j in range(max(2, h // 9)):
            for i in (-1, 0, 1): self.put(x + i, y + j, body)
        if lights:
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)): self.dot(x + dx, y - h - 1 + dy, "accent")

    def tree(self, x, y, h, body, leaf, fill, seed=0):
        trunk = int(h * 0.42)
        for j in range(trunk + 4):
            lean = int(2 * math.sin(j * 0.13 + seed))
            for i in range(-1, 1 + (h > 34)): self.put(x + i + lean, y - j, body)
        for b in range(5):
            r = h * (0.20 + 0.08 * rnd(b, seed)); bx = x + (b - 2) * h * 0.13; by = y - trunk - h * 0.20 * (1 - abs(b - 2) * 0.35) - 2
            for j in range(int(-r), int(r) + 1):
                for i in range(int(-r * 1.15), int(r * 1.15) + 1):
                    q = (i / 1.15) ** 2 + j ** 2
                    if q > r * r * (0.80 + 0.35 * rnd(int(bx + i) * 7 + int(by + j) * 13, seed)): continue
                    px, py = int(bx + i), int(by + j); lit = (i + j) < -r * 0.25
                    self.put(px, py, (0.72 if lit else body + 0.12))
                    if rnd(px * 3.7 + py * 9.1, seed + 3) < fill * (1.0 if lit else 0.6): self.dot(px, py, leaf if rnd(px + py * 5.3, seed) > 0.3 else leaf + "2")

    def pine(self, x, y, h, body, seed):
        lean = 3 if rnd(seed, 4) > 0.5 else -3
        for j in range(h):
            cx = x + int(lean * (j / h) ** 2 * 2)
            for i in range(-1, 1 if h < 44 else 2): self.put(cx + i, y - j, body)
        top = y - h; cx = x + lean * 2
        for lump, (dx, dy, r) in enumerate(((0, 0, 0.44), (-0.30, 0.06, 0.28), (0.32, 0.05, 0.30), (0.06, -0.09, 0.30))):
            rx = h * r; ry = h * 0.13; bx = cx + dx * h; by = top + dy * h
            for j in range(int(-ry), int(ry * 0.6) + 1):
                for i in range(int(-rx), int(rx) + 1):
                    if (i / rx) ** 2 + (j / ry) ** 2 > 0.86 + 0.24 * rnd(int(bx + i) * 5 + j * 11, seed): continue
                    rim = j < -ry * 0.45
                    self.put(int(bx + i), int(by + j), (0.92 if self.night else 0.52) if rim else (0.0 if self.night else body + 0.06))
        for k in (0.72, 0.84):
            for i in range(int(h * 0.12)): self.put(cx + i, int(y - h * k - i * 0.8), body); self.put(cx - i, int(y - h * k - i * 0.7), body)

    def house(self, x, y, w, h):
        for j in range(h):
            for i in range(w): self.put(x + i, y - j, 0.22 if self.night else 0.35)
        for j in range(w // 2 + 2):
            for i in range(-2 + j, w + 2 - j): self.put(x + i, y - h - j, 0.96)
        for i in range(w // 8 + 1):
            wx = x + 3 + i * 7
            if wx + 3 < x + w:
                for a in range(3):
                    for b in range(4): self.dot(wx + a, y - h + 4 + b, "accent")
        for j in range(5): self.put(x + w - 5, y - h - w // 4 - j, 0.3); self.put(x + w - 4, y - h - w // 4 - j, 0.3)
        for j in range(16):
            sx = x + w - 4 + int(3 * math.sin(j * 0.5)) + j // 4
            if j % 2 == 0: self.put(sx, y - h - w // 4 - 7 - j, 0.8 if self.night else 0.45)


def build(season, night):
    s = Scene(season, night); dark = 0.03 if night else 0.10
    side = [-452, -405, -372, -330, -296, -262, -214, -176, -148, -112, -88, 84, 104, 138, 170, 205, 248, 290, 322, 366, 398, 440]
    if season in ("winter", "christmas"):
        s.sky(104, 0.30)
        s.mountains(s.ridge(112, 78, 0.011, 3), 30, 0.92 if night else 1.0, 0.34 if night else 0.66, 0.16 if night else 0.42)
        hill = s.ridge(138, 26, 0.007, 11); s.ground(hill, 0.56 if night else 0.98, 0.10 if night else 0.92)
        near = s.ridge(162, 20, 0.006, 21)
        if season == "christmas":
            for hx, w, h in ((-232, 26, 13), (-196, 20, 11), (-84, 22, 12), (118, 24, 13), (152, 18, 10), (262, 30, 14), (300, 20, 11), (-352, 24, 12), (384, 22, 12)):
                s.house(W // 2 + hx, int(hill[W // 2 + hx]) + 8, w, h)
        for i, dx in enumerate(side):
            if season == "christmas" and i % 3 == 1: continue
            x = W // 2 + dx + int(8 * rnd(i, 2)); s.conifer(x, int(hill[x]) + 5, 15 + int(16 * rnd(i, 8)), dark + 0.03)
        s.ground(near, 0.86 if night else 1.0, 0.0 if night else 1.0)
        for i, dx in enumerate(side[::2]):
            x = W // 2 + int(dx * 1.04) + int(10 * rnd(i, 12)); s.conifer(x, int(near[x]) + 5, 34 + int(26 * rnd(i, 18)), dark, lights=season == "christmas" and i in (4, 6))
    elif season == "spring":
        s.sky(108, 0.26); s.mountains(s.ridge(116, 36, 0.008, 7), 0, 1, 1, 0.30 if night else 0.66)
        hill = s.ridge(134, 24, 0.009, 13); s.ground(hill, 0.34 if night else 0.80, 0.16 if night else 0.90)
        for i, dx in enumerate(side):
            x = W // 2 + dx + int(9 * rnd(i, 2)); s.tree(x, int(hill[x]) + 4, 18 + int(8 * rnd(i, 8)), dark + 0.05, "accent", 0.34, seed=i)
        near = s.ridge(160, 16, 0.007, 23); s.ground(near, 0.46 if night else 0.88, 0.0 if night else 1.0)
        for i, dx in enumerate(side[1::3]):
            x = W // 2 + dx; s.tree(x, int(near[x]) + 5, 40 + int(16 * rnd(i, 18)), dark, "accent", 0.42, seed=i + 40)
        for i in range(260):
            x = int(rnd(i, 31) * W); y = int(near[x]) + 2 + int(rnd(i, 32) * 14); s.dot(x, y, "accent" if i % 3 else "accent2"); s.put(x, y + 1, dark)
    elif season == "summer":
        s.sky(112, 0.40)
        for x in range(W):
            for y in range(112, H):
                d = (y - 112) / 50; wave = math.sin(y * 2.1 + 6 * fbm(x * 0.02 + y, 3)) * 0.5 + 0.5
                s.put(x, y, (0.16 + 0.30 * wave * d) if night else (0.60 + 0.28 * wave * d))
        for y in range(113, 156, 2):
            for x in range(W):
                k = abs(x - W / 2) / (16 + (y - 112) * 1.7)
                if k < 1 and rnd(x // 5 + y * 91, 4) > 0.22 + 0.6 * k: s.dot(x, y, "accent" if rnd(x // 5 + y, 9) > 0.25 else "accent2")
        head = [122 - 34 * max(0, 1 - abs(x - 90) / 250) * (0.7 + 0.5 * fbm(x * 0.03, 8)) if x < 345 else 999 for x in range(W)]
        s.mountains([min(h, H) for h in head], 0, 1, 1, 0.26 if night else 0.44)
        head2 = [120 - 22 * max(0, 1 - abs(x - 900) / 190) * (0.7 + 0.5 * fbm(x * 0.04, 18)) if x > 705 else 999 for x in range(W)]
        s.mountains([min(h, H) for h in head2], 0, 1, 1, 0.22 if night else 0.52)
        near = [172 - 22 * min(1, (abs(x - W / 2) / 260) ** 1.6) - 7 * fbm(x * 0.012, 27) for x in range(W)]
        s.ground(near, 0.50 if night else 0.92, 0.0 if night else 1.0)
        for i, dx in enumerate((-442, -372, -318, -226, -164, -92, 98, 176, 236, 318, 372, 440)):
            x = W // 2 + dx; s.pine(x, int(near[x]) + 4, 46 + int(34 * rnd(i, 19)), dark, i + 3)
    else:
        s.sky(106, 0.28); s.mountains(s.ridge(114, 44, 0.007, 9), 0, 1, 1, 0.26 if night else 0.58)
        hill = s.ridge(132, 24, 0.008, 15); s.ground(hill, 0.36 if night else 0.78, 0.18 if night else 0.90, lines=0.30)
        for i, dx in enumerate(side):
            x = W // 2 + dx + int(9 * rnd(i, 3)); s.tree(x, int(hill[x]) + 4, 18 + int(10 * rnd(i, 8)), dark + 0.04, "accent", 0.40, seed=i + 9)
        near = s.ridge(161, 16, 0.007, 25); s.ground(near, 0.48 if night else 0.88, 0.0 if night else 1.0)
        for i, dx in enumerate(side[::3]):
            x = W // 2 + dx; s.tree(x, int(near[x]) + 5, 42 + int(18 * rnd(i, 18)), dark, "accent", 0.50, seed=i + 60)
        for i in range(210):
            x = int(rnd(i, 31) * W); y = int(near[x]) + 1 + int(rnd(i, 32) * 13); s.dot(x, y, "accent" if i % 4 else "accent2"); s.dot(x + 1, y, "accent")
        for i in range(9):
            x, y = W // 2 + 120 + i * 9 + int(6 * rnd(i, 3)), 26 + abs(i - 4) * 3
            for dx, dy in ((0, 0), (1, 1), (2, 0), (-1, 0)): s.put(x + dx, y + dy, 1.0 if night else 0.0)
    return s


def png(path, scene, tokens):
    rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    a = tokens["season"][scene.season]
    ink = rgb(tokens["scene"]["night" if scene.night else "day"])
    key = "night" if scene.night else "day"
    pal = [(0, 0, 0, 0), ink + (255,), rgb(a[key][0]) + (255,), rgb(a[key][1]) + (255,)]
    rows = bytearray()
    for y in range(-TOP, H):
        rows.append(0); fade = min(1.0, (H - 1 - y) / 12)
        for x in range(W):
            th = (BAYER[y % 8][x % 8] + 0.5) / 64; t = scene.tone[y + TOP][x]
            on = (t * fade > th) if scene.night else ((1 - t) * fade > th)
            key = scene.solid.get((x, y)); k = 1 if on else 0
            if key in ("accent", "accent2") and fade > th: k = 2 if key == "accent" else 3
            rows.append(k)
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H + TOP, 8, 3, 0, 0, 0))
        + chunk(b"PLTE", bytes(v for p in pal for v in p[:3])) + chunk(b"tRNS", bytes(p[3] for p in pal))
        + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    tokens = json.loads((HERE / "tokens.json").read_text()); out = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "scenes"
    out.mkdir(parents=True, exist_ok=True)
    for season in tokens["season"]:
        for night in (False, True): png(out / f"scene_{season}_{'night' if night else 'day'}.png", build(season, night), tokens)

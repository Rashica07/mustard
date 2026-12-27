#!/usr/bin/env python3
"""Draws the small pixel illustrations for empty screens, and the optional season sounds. Pure Python."""
import math, struct, sys, wave, zlib
from pathlib import Path

W, H = 64, 40
HERE = Path(__file__).parent
B = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


class Art:
    def __init__(self): self.p = {}
    def dot(self, x, y, k="i"):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H:
            if k is None: self.p.pop((x, y), None)
            else: self.p[(x, y)] = k
    def fill(self, inside, tone, k="i"):
        """tone 0 = empty, 1 = solid; dithered in between. Clears what is behind it."""
        for y in range(H):
            for x in range(W):
                if inside(x, y): self.dot(x, y, k if tone > (B[y % 4][x % 4] + 0.5) / 16 else None)
    def line(self, x0, y0, x1, y1, k="i"):
        n = 2 * int(max(abs(x1 - x0), abs(y1 - y0), 1) + 1)
        for i in range(n + 1): self.dot(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, k)
    def poly(self, pts, tone, k="i", outline=True):
        def inside(x, y):
            c = False; j = len(pts) - 1
            for i in range(len(pts)):
                (xi, yi), (xj, yj) = pts[i], pts[j]
                if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi: c = not c
                j = i
            return c
        self.fill(inside, tone, k)
        if outline:
            for a, b in zip(pts, pts[1:] + pts[:1]): self.line(*a, *b)
    def box(self, x, y, w, h, tone=0.0, k="i", outline=True): self.poly([(x, y), (x + w - 1, y), (x + w - 1, y + h - 1), (x, y + h - 1)], tone, k, outline)
    def ground(self, y0, tone=0.5):
        for x in range(W):
            top = y0 + 1.6 * math.sin(x * 0.11 + 0.6)
            for y in range(int(top), H):
                t = tone * (1 - (y - top) / (H - top)) * max(0, 1 - (abs(x - W / 2) / (W / 2)) ** 3)
                if (x, y) not in self.p and t > (B[y % 4][x % 4] + 0.5) / 16: self.dot(x, y)
    def crystal(self, cx, base, w, h, lean=0, glow=True):
        tip, cap, s = base - h, h * 0.28, w / 2
        P = lambda dx, y: (cx + dx + lean * (base - y) / h, y)
        l, m, r = -s, s * 0.35, s
        self.poly([P(l, tip + cap), P(l * 0.2, tip), P(m, tip + cap * 1.25), P(m, base), P(l, base)], 0.0)
        self.poly([P(l * 0.2, tip), P(r, tip + cap), P(m, tip + cap * 1.25)], 0.35)
        self.poly([P(m, tip + cap * 1.25), P(r, tip + cap), P(r, base), P(m, base)], 0.95 if glow else 0.5, "a" if glow else "i")


def history(a):
    for i, (x, y) in enumerate(((20, 5), (16, 11), (12, 17))):
        a.box(x, y, 34, 17, 0.0)
        for j, w in enumerate((18, 25, 12)): a.line(x + 4, y + 5 + j * 4, x + 4 + w, y + 5 + j * 4)
    a.box(16, 21, 3, 3, 1, "a", False); a.ground(33)
def search(a):
    for y in range(8, 34, 5):
        for x in range(4, 60):
            if (B[y % 4][x % 4] + 0.5) / 16 < 0.5 * (1 - abs(x - 32) / 30): a.dot(x, y); a.dot(x, y + 1)
    a.fill(lambda x, y: (x - 28) ** 2 + (y - 18) ** 2 < 132, 0.0)
    for t in range(360):
        for r in (11, 12): a.dot(28 + r * math.cos(math.radians(t)), 18 + r * math.sin(math.radians(t)))
    for i in range(10):
        for d in range(3): a.dot(37 + i + d, 27 + i); a.dot(37 + i, 27 + i + d)
    a.crystal(28, 25, 9, 14)
def projects(a):
    a.poly([(12, 9), (25, 9), (28, 13), (51, 13), (51, 33), (12, 33)], 0.45); a.crystal(26, 26, 8, 18, -2); a.crystal(37, 26, 9, 22, 2)
    a.poly([(8, 18), (47, 18), (51, 33), (12, 33)], 0.0); a.box(15, 22, 10, 2, 1, "i", False); a.ground(33)
def memory(a):
    a.crystal(20, 33, 9, 17, -4); a.crystal(44, 33, 9, 19, 5); a.crystal(32, 34, 14, 30); a.crystal(25, 35, 7, 11, -2, False); a.crystal(40, 35, 7, 10, 2, False); a.ground(33, 0.7)
def goals(a):
    a.poly([(8, 34), (26, 12), (44, 34)], 0.0); a.poly([(26, 12), (44, 34), (30, 34)], 0.45); a.poly([(36, 34), (48, 19), (60, 34)], 0.0); a.poly([(48, 19), (60, 34), (51, 34)], 0.45)
    a.box(25, 2, 2, 11, 1); a.poly([(27, 2), (38, 5), (27, 8)], 1, "a"); a.ground(33)
def tools(a):
    a.box(8, 13, 16, 14, 0.4); a.box(24, 16, 4, 3, 1); a.box(24, 21, 4, 3, 1); a.line(0, 20, 7, 20); a.line(0, 19, 7, 19)
    a.box(38, 10, 17, 20, 0.0); a.box(41, 16, 4, 3, 1); a.box(41, 21, 4, 3, 1); a.line(56, 19, 63, 19); a.line(56, 20, 63, 20)
    for x, y in ((31, 20), (33, 16), (35, 24), (33, 20)): a.box(x, y, 1, 1, 1, "a", False)
    a.box(48, 13, 3, 3, 1, "a", False); a.ground(35)
def activity(a):
    a.ground(14, 0.28)
    for i in range(9):
        k = i / 8; x = 8 + 40 * k + 7 * math.sin(k * 5.2); y = 35 - 24 * k; s = 3.4 - 2.2 * k; off = (2.6 - 1.6 * k) * (1 if i % 2 else -1)
        a.fill(lambda px, py: abs(px - x - off) <= s * 0.62 and abs(py - y) <= s * 0.8, 1, "a" if i == 8 else "i")
    a.crystal(53, 13, 7, 12)
def notifications(a):
    a.fill(lambda x, y: (x - 45) ** 2 + (y - 11) ** 2 < 60 and (x - 49) ** 2 + (y - 8) ** 2 > 48, 1, "a")
    for x, y in ((10, 6), (17, 12), (56, 22), (7, 19), (33, 4), (58, 5)): a.dot(x, y)
    a.poly([(17, 30), (20, 26), (20, 18), (23, 14), (27, 13), (31, 14), (34, 18), (34, 26), (37, 30)], 0.0); a.box(26, 10, 3, 3, 1); a.box(25, 32, 5, 2, 1)
    a.poly([(30, 15), (34, 19), (34, 26), (37, 30), (31, 30)], 0.45, outline=False); a.ground(35)
def models(a):
    a.crystal(14, 33, 10, 16); a.crystal(32, 33, 13, 27, 0, True); a.crystal(50, 33, 9, 11, 0, False)
    for x in (14, 32, 50): a.box(x - 7, 34, 15, 2, 1)
    a.ground(36)
def privacy(a):
    a.box(16, 16, 32, 21, 0.0); a.box(36, 17, 11, 19, 0.45, outline=False)
    for r in (9, 10):
        for t in range(180, 361): a.dot(31.5 + r * math.cos(math.radians(t)), 14 + r * math.sin(math.radians(t)))
    for x in (21.5, 22.5, 40.5, 41.5): a.line(x, 13, x, 15)
    a.box(30, 22, 4, 4, 1, "a", False); a.box(31, 26, 2, 5, 1, "a", False); a.ground(36)
def transfer(a):
    a.poly([(15, 21), (32, 26), (32, 38), (15, 32)], 0.0); a.poly([(32, 26), (49, 21), (49, 32), (32, 38)], 0.5); a.poly([(15, 21), (32, 17), (49, 21), (32, 26)], 0.9)
    a.poly([(15, 21), (32, 26), (27, 30), (9, 25)], 0.0); a.poly([(49, 21), (32, 26), (37, 30), (55, 25)], 0.2)
    a.box(30, 2, 4, 11, 1, "a", False); a.poly([(25, 12), (39, 12), (32, 19)], 1, "a", False)
def backup(a):
    a.box(12, 6, 40, 29, 0.0); a.box(15, 9, 34, 23, 0.25); a.box(12, 35, 6, 3, 1); a.box(46, 35, 6, 3, 1)
    a.fill(lambda x, y: (x - 31.5) ** 2 + (y - 20) ** 2 < 66, 0.0)
    for t in range(360): a.dot(31.5 + 8 * math.cos(math.radians(t)), 20 + 8 * math.sin(math.radians(t)))
    for t in (45, 135, 225, 315): a.line(31.5, 20, 31.5 + 7 * math.cos(math.radians(t)), 20 + 7 * math.sin(math.radians(t)))
    a.box(30, 18, 4, 4, 1, "a", False); a.box(44, 14, 2, 4, 1); a.box(44, 23, 2, 4, 1)
def problems(a):
    a.fill(lambda x, y: (x - 32) ** 2 + (y - 18) ** 2 < 250, 0.0)
    a.fill(lambda x, y: (x - 32) ** 2 + (y - 18) ** 2 < 250 and (x - 28) ** 2 + (y - 14) ** 2 > 190, 0.45)
    for t in range(720): a.dot(32 + 15.6 * math.cos(math.radians(t / 2)), 18 + 15.6 * math.sin(math.radians(t / 2)))
    for x, y in ((25, 18), (26, 19), (27, 20), (28, 21), (29, 22), (30, 21), (31, 20), (32, 19), (33, 18), (34, 17), (35, 16), (36, 15), (37, 14), (38, 13)): a.box(x, y, 2, 3, 1, "a", False)
    a.box(20, 34, 25, 3, 1); a.box(21, 9, 3, 3, 1); a.ground(36, 0.6)


def mask(path, art, key):
    raw = b"".join(b"\0" + bytes(v for x in range(W) for v in (255, 255 if art.p.get((x, y)) == key else 0)) for y in range(H))
    c = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 4, 0, 0, 0)) + c(b"IDAT", zlib.compress(raw, 9)) + c(b"IEND", b""))


# Short, quiet tones. Each note: start, frequency, length, overtone.
NOTES = {
    "winter": [(0, 1318.5, 0.9, 2.76), (0.12, 1975.5, 0.8, 2.76)], "spring": [(0, 1568, 0.25, 2), (0.11, 1760, 0.25, 2), (0.22, 2093, 0.4, 2)],
    "summer": [(0, 523.3, 0.8, 3), (0.10, 784, 0.8, 3)], "autumn": [(0, 392, 0.9, 2), (0.16, 329.6, 1.0, 2)],
    "christmas": [(0, 1568, 0.7, 2.76), (0.14, 1318.5, 0.7, 2.76), (0.28, 1568, 0.9, 2.76)],
}


def sound(path, notes, rate=22050):
    n = int(rate * 1.4); out = [0.0] * n
    for start, f, length, over in notes:
        for i in range(int(rate * length)):
            t = i / rate; k = int(start * rate) + i
            if k < n: out[k] += 0.16 * min(1, t / 0.006) * math.exp(-5.5 * t / length) * (math.sin(2 * math.pi * f * t) + 0.35 * math.exp(-6 * t) * math.sin(2 * math.pi * f * over * t))
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * min(1, (n - i) / 800))) * 32000)) for i, v in enumerate(out)))


ARTS = dict(goals=goals, history=history, search=search, projects=projects, memory=memory, tools=tools, activity=activity, notifications=notifications, models=models, privacy=privacy, transfer=transfer, backup=backup, problems=problems)
if __name__ == "__main__":
    base = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE
    (base / "art").mkdir(parents=True, exist_ok=True); (base / "sounds").mkdir(parents=True, exist_ok=True)
    for name, draw in ARTS.items():
        art = Art(); draw(art); mask(base / "art" / f"art_{name}_ink.png", art, "i"); mask(base / "art" / f"art_{name}_accent.png", art, "a")
    for name, notes in NOTES.items(): sound(base / "sounds" / f"sound_{name}.wav", notes)

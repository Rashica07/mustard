#!/usr/bin/env python3
"""Fails when a finished app still carries invented sample content.

usage: check_release.py <Mustard.app or app-release.apk>
Looks for samples.json and for every longer sample sentence inside every file, because
wording can also be typed into the code by mistake.
"""
import json, pathlib, sys, zipfile

here = pathlib.Path(__file__).parent / "design"
real = " ".join(json.dumps(json.loads((here / f).read_text()), ensure_ascii=False) for f in ("screens.json", "routes.json", "seasons.json"))

def words(x):
    if isinstance(x, dict): return [w for v in x.values() for w in words(v)]
    if isinstance(x, list): return [w for v in x for w in words(v)]
    return [x] if isinstance(x, str) else []

samples = json.loads((here / "samples.json").read_text())
# Short words such as "Gemini Flash" may be real one day. Whole sentences and names of invented things may not.
wanted = sorted({w for w in words(samples) if len(w) >= 14 and w not in real} | {samples["marker"], samples["chatProject"]})
target = pathlib.Path(sys.argv[1])
if target.is_dir(): files = [(str(p.relative_to(target)), p.read_bytes()) for p in target.rglob("*") if p.is_file() and not p.is_symlink()]
else:
    z = zipfile.ZipFile(target); files = [(n, z.read(n)) for n in z.namelist()]
bad = [f"{n}: the sample file itself" for n, _ in files if n.endswith("samples.json")]
for w in wanted:
    for n, data in files:
        if w.encode() in data or w.encode("utf-16-le") in data: bad.append(f"{n}: {w!r}")
print("\n".join(bad) or f"clean: {len(files)} files, {len(wanted)} sample texts looked for")
sys.exit(bool(bad))

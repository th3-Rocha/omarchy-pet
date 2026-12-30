#!/usr/bin/env python3
"""Trace drawing/original.png into flat vector shapes: drawing/pet.svg and tools/shapes.json.

Colors are flat, so each one becomes a stack of closed Bezier paths: the black
silhouette at the bottom, then the greens, the face, the eyes and the spots.
Needs numpy and Pillow, nothing else.
"""
import json, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GREEN, YELLOW, INK = "#91b48a", "#ede852", "#0c0f0c"
MAX_SEGMENT = 70  # px: short segments bend well when the rig moves their points
ERROR = 0.9

im = np.asarray(Image.open(f"{ROOT}/drawing/original.png").convert("RGB")).astype(float)
H, W, _ = im.shape
R, G, B = im[..., 0], im[..., 1], im[..., 2]


def label(mask):
    """Connected components (4-neighbour), by union of horizontal runs."""
    parent, runs, prev = [], [], []
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for y in range(H):
        row = np.flatnonzero(np.diff(np.concatenate(([0], mask[y].view(np.int8), [0]))))
        cur = []
        for a, b in zip(row[::2], row[1::2]):
            i = len(parent); parent.append(i); cur.append((a, b, i)); runs.append((y, a, b, i))
            for pa, pb, pi in prev:
                if pa < b and a < pb:
                    parent[find(i)] = find(pi)
        prev = cur
    out = np.zeros((H, W), int); ids = {}
    for y, a, b, i in runs:
        out[y, a:b] = ids.setdefault(find(i), len(ids) + 1)
    return out, len(ids)


def grow(mask, n):
    for _ in range(n):
        m = mask.copy()
        m[1:] |= mask[:-1]; m[:-1] |= mask[1:]; m[:, 1:] |= mask[:, :-1]; m[:, :-1] |= mask[:, 1:]
        mask = m
    return mask


def contours(field, level=0.5):
    """Marching squares with linear interpolation; closed loops."""
    f = np.pad(field, 1) - level
    inside = f > 0
    code = inside[:-1, :-1] * 1 + inside[:-1, 1:] * 2 + inside[1:, 1:] * 4 + inside[1:, :-1] * 8
    table = {1: [(3, 0)], 2: [(0, 1)], 3: [(3, 1)], 4: [(1, 2)], 5: [(3, 2), (1, 0)], 6: [(0, 2)], 7: [(3, 2)],
             8: [(2, 3)], 9: [(2, 0)], 10: [(0, 3), (2, 1)], 11: [(2, 1)], 12: [(1, 3)], 13: [(1, 0)], 14: [(0, 3)]}
    nxt, pos = {}, {}
    def edge(y, x, e):
        if e == 0: k, a, b = ("h", y, x), (y, x), (y, x + 1)
        elif e == 1: k, a, b = ("v", y, x + 1), (y, x + 1), (y + 1, x + 1)
        elif e == 2: k, a, b = ("h", y + 1, x), (y + 1, x), (y + 1, x + 1)
        else: k, a, b = ("v", y, x), (y, x), (y + 1, x)
        if k not in pos:
            t = f[a] / (f[a] - f[b])
            pos[k] = (a[1] + t * (b[1] - a[1]) - 1, a[0] + t * (b[0] - a[0]) - 1)
        return k
    for y, x in zip(*np.nonzero((code > 0) & (code < 15))):
        for a, b in table[code[y, x]]:
            nxt[edge(y, x, a)] = edge(y, x, b)
    loops = []
    while nxt:
        k0, k = next(iter(nxt.items())); del nxt[k0]
        loop = [pos[k0]]
        while k != k0:
            loop.append(pos[k]); k = nxt.pop(k)
        loops.append(np.array(loop))
    return loops


def area(p):
    x, y = p[:, 0], p[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


def smooth(p, n=2):
    for _ in range(n):
        p = (np.roll(p, 1, 0) + 2 * p + np.roll(p, -1, 0)) / 4
    return p


def corners(p, reach=7, limit=0.35):
    """Indexes where the outline really turns, so the fit keeps them sharp."""
    a, b = p - np.roll(p, reach, 0), np.roll(p, -reach, 0) - p
    cos = np.sum(a * b, 1) / (np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1) + 1e-9)
    found = []
    for i in np.argsort(cos):
        if cos[i] > limit: break
        if all(min(abs(i - j), len(p) - abs(i - j)) > reach * 2 for j in found): found.append(int(i))
    return sorted(found)


def unit(v):
    return v / (np.linalg.norm(v) + 1e-12)


def fit(p, t1, t2, out):
    """Schneider's cubic fit, one segment or a split."""
    length = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))))
    u = length / length[-1]
    third = length[-1] / 3
    split = len(p) // 2
    if length[-1] <= MAX_SEGMENT or len(p) < 6:
        for _ in range(4):
            b0, b1, b2, b3 = (1-u)**3, 3*u*(1-u)**2, 3*u*u*(1-u), u**3
            a1, a2 = b1[:, None] * t1, b2[:, None] * t2
            rest = p - (b0 + b1)[:, None] * p[0] - (b2 + b3)[:, None] * p[-1]
            c = np.array([[np.sum(a1*a1), np.sum(a1*a2)], [np.sum(a1*a2), np.sum(a2*a2)]])
            x = np.array([np.sum(a1*rest), np.sum(a2*rest)])
            det = np.linalg.det(c)
            k1, k2 = np.linalg.solve(c, x) if abs(det) > 1e-9 else (third, third)
            if not (0.05 * third < k1 < 4 * third and 0.05 * third < k2 < 4 * third): k1 = k2 = third
            q = np.array([p[0], p[0] + k1 * t1, p[-1] + k2 * t2, p[-1]])
            curve = b0[:, None]*q[0] + b1[:, None]*q[1] + b2[:, None]*q[2] + b3[:, None]*q[3]
            err = np.linalg.norm(curve - p, axis=1)
            if err.max() < ERROR or len(p) < 6:
                out.append(q); return
            d1 = 3*((1-u)**2)[:, None]*(q[1]-q[0]) + 6*(u*(1-u))[:, None]*(q[2]-q[1]) + 3*(u*u)[:, None]*(q[3]-q[2])
            u = np.clip(u - np.sum((curve - p) * d1, 1) / (np.sum(d1 * d1, 1) + 1e-9), 0, 1)
            u[0], u[-1] = 0, 1; u = np.maximum.accumulate(u)
        split = int(np.clip(err.argmax(), 2, len(p) - 3))
    k = min(4, split, len(p) - 1 - split)
    t = unit(p[split + k] - p[split - k])
    fit(p[:split + 1], t1, -t, out)
    fit(p[split:], t, t2, out)


def bezier(loop):
    p = smooth(loop)
    cut = corners(p)
    sharp = bool(cut)
    if not cut: cut = [0]
    out = []
    for i, a in enumerate(cut):
        b = cut[(i + 1) % len(cut)]
        piece = np.concatenate((p[a:], p[:b + 1])) if b <= a else p[a:b + 1]
        if len(piece) < 2: continue
        k = min(4, len(piece) - 1)
        t1, t2 = unit(piece[k] - piece[0]), unit(piece[-1 - k] - piece[-1])
        if not sharp:
            t = unit(p[4] - p[-4]); t1, t2 = t, -t
        fit(piece, t1, t2, out)
    pts = [out[0][0]] + [q for s in out for q in s[1:]]
    return [[round(float(x), 1), round(float(y), 1)] for x, y in pts]


light = im.min(axis=2)
labels, count = label(light > 150)
sizes = np.bincount(labels.ravel())
background, eyes, spots = np.zeros((H, W), bool), [], []
EYES = [(447, 442), (680, 520), (533, 622)]
for i in range(1, count + 1):
    if sizes[i] < 12: continue
    ys, xs = np.nonzero(labels == i)
    cx, cy = xs.mean(), ys.mean()
    if any(abs(cx - x) < 50 and abs(cy - y) < 32 for x, y in EYES): continue
    # A spot's light centre is small and sits inside a dark ring on the green.
    ring = grow(labels == i, 14) & ~grow(labels == i, 12)
    greenish = (abs(R - 145) < 14) & (abs(G - 180) < 14) & (abs(B - 137) < 16)
    if sizes[i] < 900 and greenish[ring].mean() > 0.75: continue
    background |= labels == i

near = grow(background, 3)
silhouette = np.where(near, 1 - light / 255, 1.0)
shapes = {"silhouette": [bezier(c) for c in contours(silhouette) if abs(area(c)) > 30]}

green = (abs(R - 145) < 25) & (abs(G - 180) < 25) & (abs(B - 137) < 25)
yellow = (R > 200) & (G > 200) & (B < 120)
face = np.where(grow(yellow, 2), np.clip(R / 237, 0, 1), 0.0)
body = np.where(grow(green, 2) & ~grow(yellow, 2) & (light < 160), np.clip(G / 180, 0, 1), 0.0)

fills, dark = [], []
for c in contours(body):
    if abs(area(c)) < 40: continue
    fills.append(c)
sign = np.sign(area(max(fills, key=lambda c: abs(area(c)))))
outer = [c for c in fills if np.sign(area(c)) == sign]
holes = [c for c in fills if np.sign(area(c)) != sign]
shapes["green"] = [bezier(c) for c in outer]

facec = sorted((c for c in contours(face) if abs(area(c)) > 20), key=lambda c: -abs(area(c)))
shapes["face"] = [bezier(facec[0])]
shapes["faceInk"] = [bezier(c) for c in facec[1:]]

for c in holes:
    x, y = c.mean(0)
    target = next((e for e in EYES if abs(x - e[0]) < 50 and abs(y - e[1]) < 32), None)
    a = abs(area(c))
    if a < 200 or a > 8000:
        print("hole kept", c.mean(0).round(), round(a)); shapes["green"].append(bezier(c)); continue
    x0, y0, x1, y1 = [int(v) for v in (*c.min(0) - 2, *c.max(0) + 3)]
    inner = np.zeros((H, W)); inner[y0:y1, x0:x1] = light[y0:y1, x0:x1]
    m, n = label(inner > 90)
    # Green leaking in from the box's corners is not part of the eye.
    keep = np.zeros((H, W), bool)
    for i in range(1, n + 1):
        ys, xs = np.nonzero(m == i)
        if len(xs) > 8 and not (xs.min() <= x0 or xs.max() >= x1 - 1 or ys.min() <= y0 or ys.max() >= y1 - 1):
            keep |= m == i
    whites = contours(np.where(grow(keep, 2), np.clip(inner / 225, 0, 1), 0))
    item = {"center": [round(float(x), 1), round(float(y), 1)], "ring": bezier(c),
            "light": [bezier(w) for w in whites if abs(area(w)) > 8]}
    (eyes if target else spots).append(item)

shapes["eyes"], shapes["spots"] = eyes, spots
# The light middle of a spot also shows up as a hole in the body: the spot draws it.
middle = lambda p: (np.min(p, 0) + np.max(p, 0)) / 2
for kind in ("silhouette", "green"):
    shapes[kind] = [p for p in shapes[kind] if all(np.linalg.norm(middle(p) - s["center"]) > 18 for s in spots)]
json.dump(shapes, open(f"{ROOT}/tools/shapes.json", "w"), separators=(",", ":"))


def d(p):
    s = f"M{p[0][0]} {p[0][1]}"
    for i in range(1, len(p) - 1, 3):
        s += "C" + " ".join(f"{x} {y}" for x, y in p[i:i + 3])
    return s + "Z"


def group(name, color, paths):
    return f'<path id="{name}" fill="{color}" fill-rule="evenodd" d="{"".join(map(d, paths))}"/>'


svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}">',
       group("outline", INK, shapes["silhouette"]), group("body", GREEN, shapes["green"]),
       group("face", YELLOW, shapes["face"]), group("smile", INK, shapes["faceInk"])]
for kind, items in (("eye", eyes), ("spot", spots)):
    for i, e in enumerate(items):
        svg.append(f'<g id="{kind}{i}">' + group(f"{kind}{i}-ring", INK, [e["ring"]]) +
                   (group(f"{kind}{i}-light", "#f4f4f4" if kind == "eye" else "#cfcfcf", e["light"]) if e["light"] else "") + "</g>")
open(f"{ROOT}/drawing/pet.svg", "w").write("\n".join(svg) + "\n</svg>\n")
print({k: len(v) for k, v in shapes.items()}, "points", sum(len(p) for k in ("silhouette", "green", "face", "faceInk") for p in shapes[k]))
print([(e["center"], len(e["light"])) for e in eyes], [s["center"] for s in spots])

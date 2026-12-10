#!/usr/bin/env python3
"""Cut a glowing glass icon tile out of a dark picture: the tile stays solid, its coloured glow
is kept as light (so it glows on any background), labels underneath are left out.
The jobs at the bottom are the tiles in assets/brand/icon-tiles/*-original.png; outputs go to /tmp/tiles."""
import sys, json
from PIL import Image
import numpy as np
from scipy import ndimage as nd

def cut(path, box, out, margin_frac=0.09):
    a = np.asarray(Image.open(path).convert('RGB')).astype(np.float32)
    H, W = a.shape[:2]
    x0, x1, y0, y1 = box
    mg = int(max(x1 - x0, y1 - y0) * margin_frac)
    X0, X1, Y0, Y1 = max(0, x0 - mg), min(W, x1 + mg), max(0, y0 - mg), min(H, y1 + mg)
    src = a[Y0:Y1, X0:X1]; m = src.max(axis=2); mn = src.min(axis=2)
    sat = (m - mn) / np.maximum(m, 1)
    seed = nd.binary_closing(m > 90, np.ones((7, 7)), iterations=2)
    filled = nd.binary_fill_holes(seed)
    lab, n = nd.label(filled)
    sizes = nd.sum(filled, lab, range(1, n + 1))
    obj = lab == (1 + int(np.argmax(sizes)))
    obj = nd.binary_fill_holes(obj)
    dist_out = nd.distance_transform_edt(~obj); dist_in = nd.distance_transform_edt(obj)
    light_a = np.clip(1.6 * (m - 6) / 250.0, 0, 1)
    light_a = np.where((sat < 0.3) & (m > 120), 0, light_a)      # leave out the white label text
    near = np.clip(1 - dist_out / (mg * 0.95), 0, 1)
    edge = obj & (dist_in <= 2)
    alpha = np.where(obj, 1.0, light_a * near)
    alpha = np.where(edge, np.maximum(light_a, np.clip(dist_in / 2.5, 0, 1)), alpha)
    alpha = np.clip(alpha, 0, 1)
    solid = obj & ~edge
    div = np.maximum(np.maximum(light_a, m / 255.0), 1e-3)
    rgb = np.where(solid[..., None], src, np.clip(src / div[..., None], 0, 255))
    img = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), 'RGBA')
    w, h = img.size; side = max(w, h)
    sq = Image.new('RGBA', (side, side), (0, 0, 0, 0)); sq.paste(img, ((side - w) // 2, (side - h) // 2))
    sq.save(out)
    return side

A = '/mnt/user-data/uploads/e860ad6a-image.png'; B = '/mnt/user-data/uploads/a1c53869-image.png'
jobs = {
    'appstore':   (A, (183, 838, 154, 794)),
    'user':       (B, (120, 337, 53, 271)),
    'pictures':   (B, (461, 676, 46, 261)),
    'media':      (B, (111, 321, 341, 553)),
    'console':    (B, (468, 678, 362, 573)),
    'calculator': (B, (84, 296, 653, 864)),
    'prefs':      (B, (475, 689, 699, 915)),
    'settings':   (B, (86, 296, 949, 1158)),
    'texteditor': (B, (473, 686, 1013, 1224)),
}
for name, (p, b) in jobs.items():
    print(name, cut(p, b, f'/tmp/tiles/{name}.png'))

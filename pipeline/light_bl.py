"""How much open space every skin point sees (nostrils, ears, lids, under the chin): blender -b --python light_bl.py -- in.npz out.npy
in.npz: v (mm), f triangles, n normals, i points wanted. Rays end after 45 mm: only near things darken."""
import bpy, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a = sys.argv[sys.argv.index("--") + 1:]
z = np.load(a[0])
v, n = z["v"].astype(float), z["n"].astype(float)
tree = BVHTree.FromPolygons([tuple(p) for p in v], [tuple(int(k) for k in t) for t in z["f"]])
r = np.random.default_rng(1)
m = 144
k = np.arange(m) + 0.5
c = np.sqrt(1 - k / m)
s = np.sqrt(k / m)
h = k * 2.399963
D = np.stack([np.cos(h) * s, np.sin(h) * s, c], 1)
o = np.zeros(len(z["i"]), np.float32)
for q, i in enumerate(z["i"]):
    w = n[i] / np.linalg.norm(n[i])
    x = np.cross(w, [0.0, 1.0, 0.1] if abs(w[1]) < 0.9 else [1.0, 0, 0])
    x /= np.linalg.norm(x)
    y = np.cross(w, x)
    P = Vector(v[i] + w * 0.25)
    s = 0.0
    for d in D @ np.stack([x, y, w]):
        t = tree.ray_cast(P, Vector(d), 45.0)[3]
        s += 1.0 if t is None else (t / 45.0) ** 2
    o[q] = s / m
np.save(a[1], o)
print("light", o.min(), np.percentile(o, [1, 10, 50]))

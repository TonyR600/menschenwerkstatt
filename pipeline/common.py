"""Shared helpers for the data pipeline: where raw data lives, OBJ and MakeHuman readers.

Raw sources are not part of the repository. Point MW_CACHE at a folder that holds
raw/ict (ICT-FaceKit checkout) and raw/mh (MakeHuman data), see pipeline/README.md.
"""
import json
import os
import numpy as np

CACHE = os.environ.get("MW_CACHE", os.path.join(os.path.expanduser("~"), ".cache", "menschenwerkstatt"))
RAW = os.path.join(CACHE, "roh")
WORK = os.path.join(CACHE, "work")
ICT = os.path.join(RAW, "ict", "FaceXModel")
MH = os.path.join(RAW, "mh", "makehuman-master", "makehuman", "data")
MHSYS = os.path.join(RAW, "mh", "sys")
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(REPO, "app", "data")
os.makedirs(WORK, exist_ok=True)


def read_obj(path, faces=True):
    """Vertices, uvs, polygons as ragged lists (vertex and uv index), group name and material per polygon."""
    v, vt, f, ft, grp, mat = [], [], [], [], [], []
    g = m = ""
    with open(path, encoding="utf8", errors="replace") as fh:
        for line in fh:
            if line.startswith("v "):
                v.append(line.split()[1:4])
            elif not faces:
                continue
            elif line.startswith("vt "):
                vt.append(line.split()[1:3])
            elif line.startswith("g "):
                g = line.split()[1] if len(line.split()) > 1 else ""
            elif line.startswith("usemtl"):
                m = line.split()[1]
            elif line.startswith("f "):
                c = [t.split("/") for t in line.split()[1:]]
                f.append([int(x[0]) - 1 for x in c])
                ft.append([int(x[1]) - 1 if len(x) > 1 and x[1] else -1 for x in c])
                grp.append(g)
                mat.append(m)
    v = np.array(v, float)
    if not faces:
        return v
    return v, np.array(vt, float).reshape(-1, 2), f, ft, np.array(grp), np.array(mat)


def triangulate(polys, *extra):
    """Fan triangulation; returns triangles, the source polygon of each, and the same for parallel index lists."""
    out = [[] for _ in range(1 + len(extra))]
    src = []
    for i, p in enumerate(polys):
        for k in range(1, len(p) - 1):
            out[0].append((p[0], p[k], p[k + 1]))
            for e, ex in enumerate(extra):
                out[1 + e].append((ex[i][0], ex[i][k], ex[i][k + 1]))
            src.append(i)
    return [np.array(o, int).reshape(-1, 3) for o in out] + [np.array(src, int)]


def read_target(path):
    """MakeHuman .target: sparse vertex offsets in decimetres."""
    rows = [l.split() for l in open(path, encoding="utf8", errors="replace") if l.strip() and l[0] != "#"]
    a = np.array(rows, float).reshape(-1, 4)
    return a[:, 0].astype(int), a[:, 1:4]


def vertex_normals(v, t):
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    vn = np.zeros_like(v)
    for k in range(3):
        np.add.at(vn, t[:, k], n)
    return vn / np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)


def write_obj(path, v, polys):
    with open(path, "w") as fh:
        fh.writelines("v %.5f %.5f %.5f\n" % tuple(x) for x in v)
        fh.writelines("f " + " ".join(str(i + 1) for i in p) + "\n" for p in polys)

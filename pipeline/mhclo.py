"""Reads MakeHuman clothes files (.mhclo): every vertex hangs on three body points with weights and an offset."""
from common import *


def read(path):
    ref, wt, off, scale, meta = [], [], [], {}, {}
    mode = None
    for l in open(path, encoding="utf8", errors="ignore"):
        w = l.split()
        if not w:
            continue
        if w[0] == "#":
            meta.setdefault("head", []).append(l.strip())
            continue
        if w[0] == "verts":
            mode = "v"
            continue
        if mode == "v" and (w[0].lstrip("-").isdigit()):
            if len(w) == 1:
                ref.append([int(w[0])] * 3); wt.append([1, 0, 0]); off.append([0, 0, 0])
            else:
                ref.append([int(x) for x in w[:3]]); wt.append([float(x) for x in w[3:6]]); off.append([float(x) for x in w[6:9]])
            continue
        mode = None if w[0] in ("delete_verts", "faces", "weights") else mode
        if w[0] in ("x_scale", "y_scale", "z_scale"):
            scale["xyz".index(w[0][0])] = (int(w[1]), int(w[2]), float(w[3]))
        elif w[0] in ("obj_file", "material", "name"):
            meta[w[0]] = " ".join(w[1:])
    return np.array(ref), np.array(wt, float), np.array(off, float), scale, meta


def fit(c, cage):
    """cage: the 19158 MakeHuman points in decimetres or any unit of the target size."""
    ref, wt, off, scale, meta = c
    s = np.array([abs(cage[scale[k][0]][k] - cage[scale[k][1]][k]) / scale[k][2] if k in scale else 1.0 for k in range(3)])
    return (cage[ref] * wt[..., None]).sum(1) + off * s


def obj(path):
    v, vt, f, ft = [], [], [], []
    for l in open(path, encoding="utf8", errors="ignore"):
        w = l.split()
        if not w:
            continue
        if w[0] == "v":
            v.append([float(x) for x in w[1:4]])
        elif w[0] == "vt":
            vt.append([float(x) for x in w[1:3]])
        elif w[0] == "f":
            q = [x.split("/") for x in w[1:]]
            f.append([int(a[0]) - 1 for a in q])
            ft.append([int(a[1]) - 1 if len(a) > 1 and a[1] else 0 for a in q])
    return np.array(v), np.array(vt) if vt else np.zeros((1, 2)), f, ft

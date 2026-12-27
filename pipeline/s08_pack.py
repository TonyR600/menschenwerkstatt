"""Clothes for the program: seams, pockets, zips and buttons are drawn into one map per garment (normal x, normal y,
occlusion, trim), everything goes to app/data/cloth.mwd.

python s08_pack.py maps [garment ...] | data
"""
from s04_data import Writer
from s08_cloth import *
from raster import *
from s05_skin import save, TEX, noise3
from scipy.ndimage import gaussian_filter
import mhclo
import shutil
from PIL import Image
import scipy.sparse as sp
from scipy.sparse.csgraph import connected_components

NI = M.h["count"][1]
SIZE = {"jacket": 2048, "trousers": 2048, "jeans": 2048, "sweater": 1024, "tshirt": 1024, "longsleeve": 1024, "shorts": 1024, "tanktop": 1024, "bra": 512, "briefs": 512, "gloves": 1024, "shaft": 1024, "shirt": 2048, "blouson": 2048, "vest": 2048, "chinos": 1024}
TOPS = ("tshirt", "longsleeve", "sweater", "jacket", "tanktop", "shirt", "blouson", "vest")
LEGS = ("trousers", "jeans", "shorts", "chinos")
SHOES = {"shoes": ("shoes01", 1.0), "boots": ("shoes02", 1.0)}


CUT = [g for g in GARMENTS if g not in ("gloves", "bra")]


def load(name):
    """Pattern pieces where the garment is cut, otherwise the layout of the body."""
    z = dict(np.load(WORK + "/cloth_%s%s.npz" % (name, "_cut" if name in CUT else "")))
    if os.path.exists(WORK + "/folds_%s.npz" % name):
        wrinkle(z, name)
    calm_places(z)
    if name not in CUT:
        z["uv"], k = fit_uv(z["uv"], z["tri"])
        z["metres"] = None
    return z


def calm_places(z, k=28):
    """Where a point lies on the body is read off the nearest skin and jitters. On the flat pattern piece it has to run
    evenly, otherwise every seam and pocket drawn from it turns out shaky: straight-line fit over the neighbours."""
    uv, tri, a = z["uv"].astype(float), z["tri"], z["attr"]
    n = len(uv)
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]]])
    _, piece = connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)
    cols = [0, 1, 2, 5, 6]
    for c in range(piece.max() + 1):
        i = np.where((piece == c) & (a[:, 4] < 1.5))[0]
        if len(i) < k * 2:
            continue
        t = cKDTree(uv[i])
        d, j = t.query(uv[i], k=k)
        w = np.sqrt(np.exp(-(d / (d[:, -1:] * 0.55 + 1e-12)) ** 2))
        q = (uv[i][j] - uv[i][:, None]) / (d[:, -1][:, None, None] + 1e-12)
        A = np.concatenate([np.ones(q.shape[:2] + (1,)), q], 2) * w[..., None]
        H = A.transpose(0, 2, 1) @ A + 1e-6 * np.eye(3)
        for _ in range(2):
            y = a[i][:, cols][j] * w[..., None]
            a[np.ix_(i, cols)] = np.linalg.solve(H, A.transpose(0, 2, 1) @ y)[:, 0]


def wrinkle(z, name):
    """Moves the garment by the folds of the fine simulation; what its points are too coarse for stays as z["fine"] (mm)."""
    q = np.load(WORK + "/folds_%s.npz" % name)
    v, nc, ue, f = q["v"], int(q["nc"]), q["ue"], q["f"]
    n0 = vertex_normals(v, f)
    e, _ = edges_of(f)
    L = lap(len(v), e)
    d = (q["s"] - v)
    h = (d * n0).sum(1)
    side = d - n0 * h[:, None]
    # single points that went astray
    m = h.copy()
    for _ in range(6):
        m = L @ m
    h = np.where(np.abs(h - m) > 9, m, h).clip(-30, 24)
    h = np.where(h < 0, -4 * (1 - np.exp(h / 6)), h)         # never deep towards the body: other clothes lie there
    side *= np.minimum(1, 14 / np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-6))
    # the points of the garment take the smooth part
    for _ in range(4):          # no ripples as small as the triangles
        h = h + 0.5 * (L @ h - h)
    s = h.copy()
    for _ in range(12):
        s = s + 0.6 * (L @ s - s)
    f_ = z["attr"][q["first"]][:, 3]
    # where all the cloth of the arm hole meets, the simulation bundles its folds into a star that everybody would wear
    at, J = z["attr"][q["first"]][:, :3].astype(float), C["j"]
    star = np.zeros(nc)
    if name in TOPS:
        p = J["LeftUpperArm"]
        star = np.exp(-(((np.abs(at[:, 0]) - (p[0] - 25)) / 75) ** 2 + ((at[:, 1] - (p[1] - 75)) / 80) ** 2)) * 0.85
    elif name in LEGS:
        p = J["LeftUpperLeg"]
        star = np.exp(-((at[:, 0] / 130) ** 2 + ((at[:, 1] - (p[1] + 25)) / 65) ** 2)) * SS(p[2], p[2] - 50, at[:, 2]) * 0.7
    star = np.concatenate([star, (star[ue[:, 0]] + star[ue[:, 1]]) / 2])
    h, s = h * (1 - star), s * (1 - star)
    c = s[:nc] * SS(0, 40, f_)                 # hems stay in line
    calm = np.concatenate([SS(4, 34, f_), np.zeros(len(h) - nc)])
    calm[nc:] = (calm[ue[:, 0]] + calm[ue[:, 1]]) / 2
    s[:nc] = c
    for _ in range(14):         # sideways only as a whole: stripes and pockets stay straight
        side = side + 0.6 * (L @ side - side)
    side *= calm[:, None] * 0.6
    fine = (h - s) * calm
    num, first, a = q["num"].copy(), q["first"], z["attr"]
    edge = np.where(num < 0)[0]
    lay = np.where(num >= 0)[0]
    num[edge] = num[lay[cKDTree(z["x_male"][lay]).query(z["x_male"][edge])[1]]]      # hems and collars go along
    # what hangs in the air is held together by the real garment: collars keep their form
    k = np.where(a[:, 4] > 1.5, 0.0, 1.0)
    for sex in ("male", "female"):
        x = z["x_" + sex][first]
        t = q["num"][z["tri"][(q["num"][z["tri"]] >= 0).all(1)]]
        nr = vertex_normals(x, t)
        o = nr * c[:, None] + side[:nc] * 0.8
        z[sex] = z[sex] + o[num] * k[:, None]
        z["x_" + sex] = z["x_" + sex] + o[num] * k[:, None]
    z["folds"] = (v, f, fine, ue, nc, q["num"])


def fit_uv(uv, tri):
    """Uses the whole picture: the used part of the body layout is enlarged."""
    lo, hi = uv.min(0), uv.max(0)
    k = 0.97 / (hi - lo).max()
    return (uv - lo) * k + 0.015, k


class Draw:
    """Heights in mm and masks as functions of where a texel lies on the body."""

    def __init__(s, z, size):
        s.uv = z["uv"]
        ti, ba = rasterize(s.uv.astype(float), z["tri"], size)
        s.m = ti >= 0
        a = spread(z["tri"], ba, ti, z["attr"].astype(np.float32))
        s.x, s.y, s.z, s.f, s.part, s.arm, s.leg, s.isarm, s.depth = [a[..., i] for i in range(9)]
        xm = spread(z["tri"], ba, ti, ((z["x_male"] + z["x_female"]) / 2).astype(np.float32))
        s.h = np.zeros((size, size), np.float32)
        s.ao = np.ones((size, size), np.float32)
        s.trim = np.zeros((size, size), np.float32)
        # millimetres per texel
        s.ao *= np.clip(1.0 + np.minimum(s.depth, 0) * 0.04 + np.maximum(s.depth, 0) * 0.01, 0.55, 1.05)
        g = np.linalg.norm(np.diff(xm, axis=1, append=xm[:, -1:]), axis=2)
        s.mm = float(np.median(g[s.m & (g > 0) & (g < 20)]))
        s.metres = s.mm * size / 1000 if z["metres"] is None else float(z["metres"])
        s.mm = s.metres * 1000 / size
        s.s = s.x * 0.61 + s.y * 0.66 + s.z * 0.44      # runs along most seams
        s.size = size
        s.n = np.random.default_rng(1).random((size, size)).astype(np.float32)

    def folds(s, z):
        """Height of the fine folds: laid out with the triangles of the garment, each split in four."""
        if "folds" not in z:
            return
        v, f, fine, ue, nc, num = z["folds"]
        key = {(int(a), int(b)): i + nc for i, (a, b) in enumerate(ue)}
        t = z["tri"][(num[z["tri"]] >= 0).all(1)]
        uv, val, tri = [], [], []
        for i, j, k in t:
            a, b, c = num[i], num[j], num[k]
            q = [a, b, c] + [key.get((min(p, r), max(p, r)), -1) for p, r in ((a, b), (b, c), (c, a))]
            if min(q) < 0:
                continue
            n = len(uv)
            U = s.uv[[i, j, k]]
            uv += [U[0], U[1], U[2], (U[0] + U[1]) / 2, (U[1] + U[2]) / 2, (U[2] + U[0]) / 2]
            val += [fine[x] for x in q]
            tri += [(n, n + 3, n + 5), (n + 3, n + 1, n + 4), (n + 5, n + 4, n + 2), (n + 3, n + 4, n + 5)]
        tri = np.array(tri)
        ti, ba = rasterize(np.array(uv, float), tri, s.size)
        h = spread(tri, ba, ti, np.array(val, np.float32))
        m = ti >= 0
        # rounder than flat triangles, across the borders of the pieces nothing bleeds in
        w = 2.6 / s.mm
        h = pad(h, m)
        h = gaussian_filter(h, w)
        # the pile in the hollow of the back was spread out (ease_waist), its relief goes as well
        hip, chest = C["j"]["LeftUpperLeg"][1], C["j"]["Chest"][1]
        calm = SS(hip + 5, hip + 55, s.y) * SS(chest + 70, chest, s.y) * SS(10, -40, s.z - C["j"]["Chest"][2]) * SS(210, 170, np.abs(s.x))
        if z["top"]:
            h = h * (1 - 0.8 * calm)
            s.ao = s.ao * (1 - calm) + np.clip(s.ao, 0.9, 1) * calm
        s.h += h
        lo = gaussian_filter(h, 14 / s.mm)
        s.ao *= np.clip(1 + np.minimum(h - lo, 0) * 0.05, 0.72, 1)

    def ridges(s, P, seed, sharp=0.55):
        """Soft valleys between narrow ridges, -1..1, from a field of places that is stretched along the folds."""
        a = noise3(P.astype(np.float32), seed)
        b = noise3((P * 1.9 + 7.3).astype(np.float32), seed + 5)
        r = 1 - np.sqrt(a * a + 0.02) * 1.5
        return r * sharp + b * (1 - sharp) * 0.7

    def raise_(s, h):
        """Adds folds with the shade that gathers in them."""
        h = np.nan_to_num(h.astype(np.float32)) * (s.part < 1.5)
        s.h += h
        s.ao *= np.clip(1 + np.minimum(h - gaussian_filter(pad(h, s.m), 9 / s.mm), 0) * 0.07, 0.7, 1)

    def crumple(s, name):
        """Folds from wear that the hanging cloth does not show: squeezed at elbow and knee, pulled at armpit and crotch,
        stacked above cuffs and shoes."""
        amp, wide = {"longsleeve": (0.95, 1.0), "tshirt": (0.95, 1.0), "sweater": (0.9, 1.7), "jacket": (1.25, 1.35), "trousers": (1.2, 1.2), "jeans": (1.0, 1.0), "shorts": (1.1, 1.1), "shirt": (1.0, 1.0), "blouson": (1.3, 1.3), "chinos": (0.9, 1.1)}[name]
        j, pt = C["j"], np.stack([s.x, s.y, s.z], -1)
        bump = lambda v, c, w: np.exp(-((v - c) / w) ** 2)
        calm = SS(6, 34, s.f)
        if name in TOPS:
            an = s.about("Arm")
            on = SS(0.35, 0.75, s.isarm)
            mm = s.arm * 265
            slant = mm + 26 * np.cos(an - 0.7 * np.sign(s.x))
            P = np.stack([slant / (15 * wide), np.cos(an) * 0.9, np.sin(an) * 0.9], -1)
            inner = 0.55 + 0.45 * np.cos(an)                      # the inside of the elbow is the front
            s.raise_(s.ridges(P, 41) * on * calm * amp * (3.0 * bump(s.arm, 1.02, 0.20) * inner + 2.2 * SS(1.45, 1.85, s.arm) + 0.9 * SS(0.05, 0.3, s.arm)))
            pit = np.array([j["LeftUpperArm"][0] - 22, j["LeftUpperArm"][1] - 62, j["LeftUpperArm"][2]])
            q = np.stack([np.abs(s.x) - pit[0], s.y - pit[1]], -1)
            r = np.hypot(q[..., 0], q[..., 1])
            th = np.arctan2(q[..., 1], q[..., 0])
            P = np.stack([np.cos(th) * 5.5 / wide, np.sin(th) * 5.5 / wide, r / 130 + np.sign(s.x) * 9 + np.sign(s.z) * 4], -1)
            s.raise_(s.ridges(P, 43 + len(name)) * amp * 0.8 * SS(8, 40, r) * np.exp(-r / 60) * calm * SS(pit[1] + 60, pit[1] - 10, s.y) * (0.6 if name == "jacket" else 1.0))
            side = np.abs(np.arctan2(s.x, s.z)) / np.pi             # 0 front .. 1 back
            low = SS(HIP + 230, HIP + 60, s.y) * (1 - on)
            sl = s.y + 0.42 * np.abs(s.x) + 14 * np.sin(s.x / 60)
            P = np.stack([sl / (21 * wide), s.x / 95, s.z / 95], -1)
            s.raise_(s.ridges(P, 45) * amp * low * calm * 2.0 * (0.45 + 0.55 * bump(side, 0.5, 0.22)))
        else:
            an = s.about("Leg")
            mm = s.leg * 420
            slant = mm + 22 * np.cos(an + 0.6 * np.sign(s.x))
            P = np.stack([slant / (18 * wide), np.cos(an) * 0.9 + np.sign(s.x) * 3, np.sin(an) * 0.9], -1)
            back = 0.55 - 0.45 * np.cos(an)
            s.raise_(s.ridges(P, 51) * calm * amp * (2.8 * bump(s.leg, 1.03, 0.13) * back + 2.8 * SS(1.62, 1.9, s.leg) + 0.4 * SS(0.1, 0.4, s.leg)))
            pit = np.array([14.0, HIP - 62])
            q = np.stack([np.abs(s.x) - pit[0], s.y - pit[1]], -1)
            r = np.hypot(q[..., 0], q[..., 1])
            th = np.arctan2(q[..., 1], q[..., 0])
            P = np.stack([np.cos(th) * 5.0 / wide, np.sin(th) * 5.0 / wide, r / 140 + np.sign(s.x) * 9 + np.sign(s.z) * 4], -1)
            s.raise_(s.ridges(P, 53 + len(name)) * amp * np.where(s.z > j["LeftUpperLeg"][2], 1.7, 0.6) * SS(8, 40, r) * np.exp(-r / 70) * calm)

    def dist(s, v):
        """Turns any field into a distance in mm from its zero line."""
        gx, gy = np.gradient(gaussian_filter(v, 1.5), axis=1), np.gradient(gaussian_filter(v, 1.5), axis=0)
        return v / np.maximum(np.hypot(gx, gy) / s.mm, 1e-4)

    def about(s, part):
        """Angle around the limb."""
        o = np.zeros_like(s.x)
        for sd, sg in (("Left", 1), ("Right", -1)):
            a, m, b = [C["j"][sd + q] for q in (("UpperArm", "LowerArm", "Hand") if part == "Arm" else ("UpperLeg", "LowerLeg", "Foot"))]
            t = s.arm if part == "Arm" else s.leg
            for lo, hi, p, q in ((-9, 1, a, m), (1, 99, m, b)):
                u = (q - p) / np.linalg.norm(q - p)
                f = np.array([0, 0, 1.0]) - u * u[2]
                f /= np.linalg.norm(f)
                r = np.cross(u, f)
                X = np.stack([s.x, s.y, s.z], -1) - p
                k = (np.sign(s.x) == sg) & (t >= lo) & (t < hi)
                o[k] = np.arctan2(X @ r, X @ f)[k]
        return o

    def groove(s, d, w=1.6, depth=0.7, where=1.0):
        g = np.exp(-(d / max(w * 0.75, s.mm * 0.8)) ** 2) * where
        s.h -= g * depth * 0.5
        s.ao *= 1 - 0.28 * g
        puck = np.exp(-(d / 7.0) ** 2) * where          # the seam gathers the cloth a little
        s.h += puck * 0.05 * np.sin(s.s / 5.1 * 2 * np.pi + 3 * np.sin(s.s / 23.0)) * 0.6

    def stitch(s, d, at, where=1.0, tone=0.22):
        w = max(0.55, s.mm * 0.6)
        line = np.exp(-((np.abs(d) - at) / w) ** 2) * where
        dash = 0.5 + 0.5 * np.clip(np.sin(s.s / 3.4 * 2 * np.pi) * 2.2 + 0.7, -1, 1) if s.mm < 0.75 else 0.6
        s.h += line * dash * 0.20 - line * 0.14
        s.trim = np.maximum(s.trim, line * dash * tone)

    def fold(s, d, height=0.8, where=1.0):
        """Doubled cloth where d > 0."""
        s.h += height / (1 + np.exp(-np.clip(d / max(1.1, s.mm * 0.9), -30, 30))) * where
        s.ao *= 1 - 0.24 * np.exp(-(np.minimum(d, 0) / 3.6) ** 2) * (1 / (1 + np.exp(np.clip(d / 0.8, -30, 30)))) * where

    def hem(s, wide=18, where=1.0):
        s.fold(wide - s.f, 0.5, where * (s.part < 1.5))
        s.stitch(s.f, wide - 2.0, where * (s.part < 1.5))

    def ribs(s, d, period=4.2, depth=0.9, where=1.0):
        s.h += np.sin(d / period * 2 * np.pi) * depth * 0.5 * where
        s.ao *= 1 - 0.22 * where * (0.5 - 0.5 * np.sin(d / period * 2 * np.pi))

    def box(s, u, v, w, h, r=4.0):
        """Signed distance to a rounded rectangle, positive inside."""
        a, b = np.abs(u) - w / 2 + r, np.abs(v) - h / 2 + r
        return r - np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - np.minimum(np.maximum(a, b), 0)

    def pocket(s, u, v, w, h, where, flap=0, deep=1.5, button=True):
        d = s.box(u, v, w, h)
        s.fold(d, deep, where)
        s.stitch(d, 2.5, where * (d > 0))
        if flap:
            f = s.box(u, v - h / 2 + flap / 2 - 4, w + 5, flap)
            s.fold(f, deep * 0.9, where)
            s.stitch(f, 3.0, where * (f > 0))
            if button:
                s.button(u, v - h / 2 + flap - 6, where, 6.0)

    def button(s, u, v, where, r=5.5):
        q = np.hypot(u, v)
        e = np.clip((r - q) / max(0.6, s.mm * 0.6) + 0.5, 0, 1) * where
        s.h += e * (1.8 + 0.6 * np.clip((q - r * 0.6) / 1.2, 0, 1))
        s.ao *= 1 - 0.5 * np.exp(-((q - r - 1) / 1.6) ** 2) * where
        s.trim = np.maximum(s.trim, e)

    def zip(s, u, where, run):
        s.fold(11 - np.abs(u), 0.6, where)
        s.stitch(u, 9.0, where)
        t = (np.abs(u) < 3.2) * where
        s.h += t * (0.9 + 0.5 * np.sin(run / 4.4 * 2 * np.pi) * np.sign(u))
        s.trim = np.maximum(s.trim, t)
        s.groove(np.abs(u) - 4.2, 1.0, 0.7, where)

    def out(s, name):
        h = gaussian_filter(pad(s.h, s.m), 0.7)
        s.ao = gaussian_filter(pad(s.ao, s.m), 0.7)
        gx, gy = np.gradient(h, axis=1), np.gradient(h, axis=0)
        k = 1 / s.mm / 1.6
        q = np.stack([0.5 - gx * k, 0.5 + gy * k, np.clip(s.ao, 0, 1), np.clip(s.trim, 0, 1)], -1).clip(0, 1)
        q = pad(q, s.m)
        save("cloth_%s.png" % name, q)


def seams_top(d, zipper=False, wide=18):
    j = C["j"]
    arm = d.isarm > 0.5
    y0 = j["LeftUpperArm"][1]
    tr = (~arm).astype(np.float32)
    cz = j["Chest"][2] - 8
    d.groove(d.z - cz, 1.4, 0.6, tr * (d.y < y0 - 60) * (d.part < 0.5) * (np.abs(d.x) > 95))        # side seams
    q = (d.isarm - 0.5) * 40.0
    d.groove(q, 1.5, 0.9, (d.part < 0.5) * 1.0)              # sleeve set in
    d.stitch(q - 4, 3.0, (d.part < 0.5) * 1.0)
    d.groove(d.z - (j["LeftUpperArm"][2] - 4), 1.4, 0.6, (d.y > y0 + 10) * tr * (d.part < 0.5))   # shoulder seam
    d.hem(wide)


def draw(name):
    z = load(name)
    d = Draw(z, SIZE[name])
    z["top"] = name in TOPS
    d.folds(z)
    if name not in ("tanktop", "vest", "bra", "briefs", "gloves", "shaft"):
        d.crumple(name)
    j = C["j"]
    side = np.sign(d.x)
    hip = HIP
    if name in ("tshirt", "longsleeve"):
        seams_top(d)
        neck = (d.y > j["LeftUpperArm"][1] + 20) & (np.abs(d.x) < 120)
        d.fold(19 - d.f, 0.6, neck * 1.0)
        d.ribs(np.arctan2(d.x, d.z - j["Neck"][2]) * 75, 4.4, 0.35, neck * (d.f < 18))
    elif name in ("tanktop", "bra", "briefs"):
        d.hem(12)
        if name == "briefs":
            d.fold(30 - d.f, 0.8, (d.y > hip + 25) * 1.0)
            d.ribs(d.y, 2.6, 0.5, (d.y > hip + 25) * (d.f < 28))
            d.groove(np.abs(d.x) - 34 - (d.y - hip) * 0.3, 1.2, 0.5, (d.z > 0) * (d.y < hip + 44) * 1.0)
    elif name == "sweater":
        seams_top(d, wide=6)
        band = np.where((d.y > j["LeftUpperArm"][1] - 40) & (np.abs(d.x) < 130), 26, 58)
        w = (d.f < band) * (d.part < 1.5)
        around = np.where(d.isarm > 0.5, d.about("Arm") * 34, np.arctan2(d.x, d.z) * 150)
        d.ribs(around, 8.0, 1.0, w)
        d.groove(d.f - band, 2.0, 1.2)
    elif name == "shirt":
        seams_top(d, wide=8)
        body = (d.isarm < 0.5) * (d.part < 0.5) * (d.z > 0) * 1.0
        d.fold(17 - np.abs(d.x), 0.9, body)                                       # button band
        d.stitch(d.x, 13.0, body)
        for k in range(9):
            d.button(d.x, d.y - (j["Neck"][1] - 18 - 82 * k), body, 5.2)
        u, v = d.x - 92, d.y - (j["Chest"][1] + 118)
        d.pocket(u, v, 98, 112, body * (d.x > 0), 0, 0.9)
        d.fold(56 - d.f, 0.8, (d.isarm > .5) * (d.part < .5))
        d.stitch(d.f, 52, (d.isarm > .5) * 1.0)
        d.groove(d.y - (j["UpperChest"][1] + 70), 1.4, 0.7, (d.z < 10) * (d.isarm < 0.5) * (d.part < 0.5))
        c = d.part > 1.5
        d.stitch(d.f, 5, c * 1.0)
    elif name in ("blouson", "vest"):
        seams_top(d, True, 6)
        front = (d.z > j["Neck"][2] - 20) * (np.abs(d.x) < 40) * 1.0
        c = d.part > 1.5
        trunk = (d.isarm < 0.5) * (d.part < 0.5) * 1.0
        if name == "blouson":
            low = trunk * (d.y < hip + 90)
            w = np.maximum(low * (d.f < 58), (d.isarm > 0.5) * (d.part < 1.5) * (d.f < 50)) * (np.abs(d.x) > 22)
            around = np.where(d.isarm > 0.5, d.about("Arm") * 34, np.arctan2(d.x, d.z) * 150)
            d.ribs(around, 5.6, 1.1, w)
            d.ribs(np.arctan2(d.x, d.z - j["Neck"][2]) * 75, 5.0, 1.0, c * 1.0)
            d.groove(d.f - np.where(d.isarm > 0.5, 50, 58), 2.0, 1.6, np.maximum(low, d.isarm > 0.5))
            side_ = d.x * side
            cv = (side_ - 118) * 0.86 - (d.y - (hip + 128)) * 0.5                 # slanted pocket with a band
            q = d.box((side_ - 118) * 0.86 + (d.y - (hip + 128)) * 0.5, (d.y - (hip + 128)) * 0.86 - (side_ - 118) * 0.5, 22, 150, 3)
            d.fold(q, 1.5, trunk * (d.z > 0))
            d.stitch(q, 2.4, trunk * (d.z > 0) * (q > 0))
            d.groove(d.y - (j["UpperChest"][1] + 40), 1.6, 0.9, trunk)
        else:
            step = 68.0                                                            # quilted rows, filled with down
            v = (d.y - hip) / step
            q = np.abs((v % 1.0) - 0.5) * 2
            puff = np.clip(1 - q ** 4, 0, 1) ** 0.8
            tuck = np.sin(d.s / 9.0) * 0.5 + np.sin(d.s / 5.3 + 2) * 0.5
            d.h += trunk * (puff * 4.6 + tuck * np.exp(-((1 - q) / 0.34) ** 2) * 0.7)
            d.ao *= 1 - trunk * 0.16 * np.exp(-((1 - q) / 0.14) ** 2)
            d.fold(14 - d.f, 1.2, (d.part < 1.5) * 1.0)
            q = d.box(d.x * side - 112, d.y - (hip + 78), 16, 140, 3)
            d.fold(q, 1.3, trunk * (d.z > 0))
        d.zip(d.x, front * (d.isarm < 0.5), d.y + np.where(d.part > 1.5, d.f, 0))
    elif name == "jacket":
        seams_top(d, True, 26)
        front = (d.z > j["Neck"][2] - 20) * (np.abs(d.x) < 40) * 1.0
        d.zip(d.x, front * (d.isarm < 0.5), d.y + np.where(d.part > 1.5, d.f, 0))
        yc = j["Chest"][1] + 128
        u, v = d.x * side - 92, d.y - yc
        d.pocket(u, v, 104, 128, (d.z > 0) * (d.isarm < 0.5) * (d.part < 0.5), 44)
        yh = hip + 62
        d.pocket(d.x * side - 104, d.y - yh, 132, 150, (np.abs(np.arctan2(d.x, d.z - 5)) < 1.95) * (d.isarm < 0.5) * (d.part < 0.5), 52, 1.7)
        d.pocket(d.z - j["LeftLowerArm"][2] + 8, (d.arm - 0.45) * 270, 92, 118, (d.isarm > 0.8) * (np.abs(d.x) > 200) * (d.y > j["LeftLowerArm"][1]) * (d.part < 0.5) * outward(d), 34, 1.4, False)
        d.fold(62 - d.f, 1.0, (d.isarm > .5) * (d.part < .5))                    # cuffs
        d.stitch(d.f, 58, (d.isarm > .5) * 1.0)
        d.groove(d.y - (j["UpperChest"][1] + 62), 1.6, 0.9, (d.z < 10) * (d.isarm < 0.5) * (d.part < 0.5))    # back yoke
        c = d.part > 1.5
        d.stitch(d.f, 5, c * 1.0)
        d.stitch(d.f, 38, c * 1.0)
        d.groove(d.f * 1.0, 1.6, 0.9, c * 1.0)
    elif name in LEGS:
        out_ = np.abs(d.x) - np.abs(np.interp(d.y, [j["LeftFoot"][1], j["LeftLowerLeg"][1], hip], [j["LeftFoot"][0], j["LeftLowerLeg"][0], j["LeftUpperLeg"][0]]))
        cz = np.interp(d.y, [j["LeftFoot"][1], j["LeftLowerLeg"][1], hip, hip + 70], [j["LeftFoot"][2] - 6, j["LeftLowerLeg"][2] - 8, j["LeftUpperLeg"][2] - 14, j["LeftUpperLeg"][2] - 14])
        d.groove(d.z - cz, 1.5, 0.9, (out_ > 0) * 1.0)
        d.groove(d.z - cz, 1.5, 0.7, (out_ < 0) * (d.y < hip - 20) * 1.0)
        d.stitch(d.z - cz + 4, 3.0, (out_ > 0) * 1.0, 0.8 if name == "jeans" else 0.22)
        d.groove(d.x, 1.5, 0.9, (d.y < hip + 60) * (np.abs(d.x) < 30) * 1.0)
        d.hem(22 if name != "jeans" else 14, (d.y < hip) * 1.0)
        band = (d.y > hip) * 1.0
        d.fold(40 - d.f, 1.4, band)
        d.stitch(d.f, 36, band, 0.8 if name == "jeans" else 0.22)
        d.stitch(d.f, 3.5, band, 0.8 if name == "jeans" else 0.22)
        d.button(d.x, d.f - 20, (d.z > 0) * band, 8.0)
        fly = (d.z > 0) * (d.y > hip - 70) * (d.f > 40) * (d.y > 0)
        d.stitch(d.x - 34 + np.clip((hip - 20 - d.y) / 34, 0, 1) ** 2 * 30, 0.0, fly * (d.y < hip + 60) * (d.x > 2), 0.9 if name == "jeans" else 0.22)
        ang = np.arctan2(d.x, d.z)
        for a in (0.55, 1.45, 2.45, -0.55, -1.45, -2.45, 3.1):                    # belt loops
            d.pocket((ang - a) * 135, d.f - 20, 11, 48, band * 1.0, 0, 1.6)
        fr = (d.z > cz) * (d.y > hip - 170)
        cv = (np.abs(d.x) - 62) * 0.86 - (hip + 34 - d.y) * 0.62
        s_ = (d.f > 40) * (cv > -60) * fr * (d.y > hip - 95) * (out_ > -30)
        d.fold(-cv, 0.8, s_ * 1.0)                                                # slanted front pocket
        d.stitch(cv + 4, 1.0, s_ * 1.0, 0.8 if name == "jeans" else 0.22)
        bk = (d.z < cz) * 1.0
        d.pocket(np.abs(d.x) - 82, d.y - (hip - 22), 118 if name == "jeans" else 126, 128 if name != "chinos" else 9, bk, 46 if name in ("trousers", "shorts") else 0, 1.5, True) 
        if name == "trousers":
            yk = j["LeftLowerLeg"][1] + 165
            ab = d.about("Leg")
            ab = np.where(d.x > 0, ab, -ab)
            ab = (ab - np.pi / 2 * np.sign(np.median(ab[(out_ > 40) & d.m]))) * 88
            d.pocket(ab, d.y - yk, 160, 180, (out_ > 8) * 1.0, 56, 1.8)
            for t in (-56, 56):
                d.stitch(ab - t, 0.6, (out_ > 8) * (np.abs(d.y - yk + 20) < 70) * 1.0)
            kn = d.y - j["LeftLowerLeg"][1]
            k_ = (d.z > cz + 10) * 1.0
            q = d.box(np.abs(d.x) - np.interp(d.y, [j["LeftLowerLeg"][1] - 200, j["LeftUpperLeg"][1]], [j["LeftLowerLeg"][0] + 14, j["LeftUpperLeg"][0]]), kn, 130, 210, 12)
            d.fold(q, 1.0, k_)
            d.stitch(q, 3.0, k_ * (q > 0))
        if name == "chinos":
            d.groove(np.abs(d.about("Leg")) * 80, 2.2, -0.8, (d.z > cz) * (d.y < hip - 40) * 1.0)      # pressed crease
        if name == "jeans":
            fade = np.exp(-((np.abs(d.x) - 105) / 42) ** 2) * (d.z > cz) * SS(j["LeftLowerLeg"][1] - 160, j["LeftLowerLeg"][1] + 20, d.y) * SS(hip + 10, hip - 90, d.y)
            d.trim = np.maximum(d.trim, 0.0)
            d.ao = d.ao * (1 - 0.0) + 0
            d.h += fade * 0.0
    elif name == "gloves":
        d.hem(9)
        d.groove((d.arm - 1.96) * 260, 2.0, 1.0)
        d.fold(26 - d.f, 0.8)
    elif name == "shaft":
        sl = d.z > C["j"]["LeftFoot"][2] - 5
        u = np.abs(d.x) - np.interp(d.y, [C["j"]["LeftFoot"][1], C["j"]["LeftLowerLeg"][1]], [C["j"]["LeftFoot"][0], C["j"]["LeftLowerLeg"][0]])
        d.fold(np.abs(u) - 20, 1.6, sl * 1.0)
        zig = np.abs(((d.y / 17.0) % 2) - 1) * 40 - 20
        for q in (zig, -zig):
            l_ = np.exp(-((u - q) / 3.0) ** 2) * sl * (np.abs(u) < 24)
            d.h += l_ * 2.2
            d.trim = np.maximum(d.trim, np.clip(l_ * 1.6 - 0.3, 0, 1))
        for sgn in (-1, 1):
            d.button(u - sgn * 26, ((d.y + 8.5) % 17) - 8.5, sl * 1.0, 3.2)
        d.hem(14)
        d.fold(34 - d.f, 1.8)
    d.out(name)


def shoe(w, name):
    asset, _ = SHOES[name]
    base = RAW + "/mh/sys/clothes/%s/%s" % (asset, asset)
    c = mhclo.read(base + ".mhclo")
    v, vt, f, ft = mhclo.obj(base + ".obj")
    x = {s: mhclo.fit(c, BODY[s][NI:] / 100) * 100 for s in BODY}
    # the sock belongs to the model but is not needed
    tri = np.array([(p[0], p[k], p[k + 1]) for p in f for k in range(1, len(p) - 1)])
    tuv = np.array([(p[0], p[k], p[k + 1]) for p in ft for k in range(1, len(p) - 1)])
    u = vt[tuv].mean(1)
    sock = (u[:, 0] > 0.74) & (u[:, 1] < 0.17) & (name == "boots")
    tri, tuv = tri[~sock], tuv[~sock]
    k, inv = np.unique(np.stack([tri.ravel(), tuv.ravel()], 1), axis=0, return_inverse=True)
    tri = inv.reshape(-1, 3)
    ids, uv = k[:, 0], vt[k[:, 1]].copy()
    uv[:, 1] = 1 - uv[:, 1]
    i3, w3 = c[0][ids] + NI, c[1][ids]
    P = BODY["male"]
    # weights may be negative in the source: hang the point on its nearest skin points instead
    t = cKDTree(P[NI:])
    foot = np.zeros(len(P), bool); foot[NI:] = P[NI:, 1] < 400
    fi = np.where(foot)[0]
    dd, nn = cKDTree(P[fi]).query(x["male"][ids], k=3)
    w3 = 1 / (dd + 2.0); w3 /= w3.sum(1, keepdims=True); i3 = fi[nn]
    off = {s: x[s][ids] - (BODY[s][i3] * w3[..., None]).sum(1) for s in BODY}
    _, weld = np.unique(np.round(x["male"][ids], 2), axis=0, return_inverse=True)
    skin = np.unique(F)
    sole = {s: float(BODY[s][skin, 1].min() - x[s][:, 1].min()) / 1000 for s in BODY}
    hide = np.zeros(len(P), bool)
    top = x["male"][tri.ravel()[np.arange(tri.size)] * 0 + ids[tri.ravel()]][:, 1].max()
    y0 = np.percentile(x["male"][ids][:, 1], 99) - 18
    hide |= P[:, 1] < y0
    im = Image.open(base + "_diffuse.png").convert("RGB")
    a = np.asarray(im).astype(np.float32) / 255
    lum = a.mean(2)
    hh = gaussian_filter(lum, 1.0) - gaussian_filter(lum, 9.0)
    if os.path.exists(base + "_normal.png"):
        q = np.asarray(Image.open(base + "_normal.png").convert("RGB")).astype(np.float32) / 255
        nx, ny = q[..., 0] - 0.5, q[..., 1] - 0.5
        nx, ny = 0.5 + nx * 1.4, 0.5 + ny * 1.4
    else:
        nx, ny = 0.5 - np.gradient(hh, axis=1) * 5, 0.5 + np.gradient(hh, axis=0) * 5
    ao = np.clip(0.95 + hh * 2.2, 0.35, 1)
    save("cloth_%s.png" % name, np.stack([nx, ny, ao, np.zeros_like(ao)], -1).clip(0, 1))
    g = gaussian_filter(lum, 1.2)
    save("cloth_%s_color.png" % name, a)
    print(name, "tri", len(tri), "sole mm", sole, "hide below", y0)
    return dict(i3=i3, w3=w3, uv=uv, tri=tri, weld=weld.ravel(), hide=hide, male=off["male"], female=off["female"]), sole


def outward(d):
    """Outer side of the upper arm."""
    a, b = C["j"]["LeftUpperArm"], C["j"]["LeftHand"]
    v = (b - a) / np.linalg.norm(b - a)
    px, py = np.abs(d.x) - a[0], d.y - a[1]
    return (px * -v[1] + py * v[0]) > 0


def ease_waist(z, sex):
    """In the hollow of the back the simulated cloth piles up over the seat and folds over itself: spread that out."""
    pos = (BODY[sex][z["i3"]] * z["w3"][..., None]).sum(1)
    w = np.asarray(z["weld"]).ravel()
    n = w.max() + 1
    cnt = np.bincount(w, minlength=n).astype(float)
    mean = lambda a: np.stack([np.bincount(w, a[:, k], n) for k in range(3)], 1) / cnt[:, None]
    p, o = mean(pos), mean(z[sex])
    hip, chest = C["j"]["LeftUpperLeg"][1], C["j"]["Chest"][1]
    SS_ = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    trunk = SS_(210, 170, np.abs(p[:, 0]))
    zc = np.median(p[(np.abs(p[:, 0]) < 60) & (np.abs(p[:, 1] - chest) < 60)][:, 2])
    m = trunk * SS_(hip - 60, hip + 5, p[:, 1]) * SS_(chest + 70, chest, p[:, 1]) * SS_(zc + 25, zc - 25, p[:, 2])
    t = w[z["tri"]]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    deg = np.maximum(np.bincount(e[:, 0], minlength=n), 1)[:, None]
    for _ in range(260):
        s = np.stack([np.bincount(e[:, 0], o[e[:, 1], k], n) for k in range(3)], 1) / deg
        o += (s - o) * (m * 0.7)[:, None]
    y = p[:, 1] + o[:, 1]                     # the skin points below pile up as well: even heights leave no lap
    for _ in range(300):
        y += (np.bincount(e[:, 0], y[e[:, 1]], n) / deg[:, 0] - y) * m * 0.7
    o[:, 1] = y - p[:, 1]
    q = o[w]
    k = m[w][:, None]
    return z[sex] * (1 - np.minimum(k * 2, 1)) + q * np.minimum(k * 2, 1)


STEP = 0.02


def data():
    w = Writer()
    w.head["step"] = STEP / 1000
    items = {}
    for name in list(GARMENTS) + list(SHOES):
        sole = None
        if name in SHOES:
            z, sole = shoe(w, name)
            uv = z["uv"]
        else:
            z = load(name)
            uv = z["uv"]
            if name in TOPS:
                z = dict(z)
                for s in ("male", "female"):
                    z[s] = ease_waist(z, s)
        n = len(uv)
        items[name] = {"n": n, "ids": w.add(z["i3"].astype("<u2")), "w": w.add(np.round(np.clip(z["w3"], 0, 1) * 65535).astype("<u2")), "uv": w.add(uv.astype("<f4")), "tri": w.add(z["tri"].astype("<i4")),
                       "weld": w.add(z["weld"].astype("<u2")), "welded": int(z["weld"].max()) + 1, "hide": w.add(np.packbits(z["hide"], bitorder="little")), "cover": w.add(np.packbits(z.get("cover", z["hide"]), bitorder="little")),
                       "male": w.add(np.round(z["male"] / STEP).clip(-32767, 32767).astype("<i2")), "female": w.add(np.round(z["female"] / STEP).clip(-32767, 32767).astype("<i2"))}
        rest = z["attr"][:, :3] if "attr" in z else (z["w3"][..., None] * ((BODY["male"] + BODY["female"]) / 2)[z["i3"]]).sum(1)
        items[name]["rest"] = w.add(np.round(rest / 0.1).clip(-32767, 32767).astype("<i2"))
        ring = np.zeros(n, np.uint8)      # 1..3: the turned in hem, row by row
        if "attr" in z:
            at = z["attr"]
            hem = at[:, 4] == 1
            ring[hem] = np.select([at[hem, 3] < 1, at[hem, 3] < 3], [1, 2], 3)
        items[name]["rim"] = w.add(ring)
        items[name]["metres"] = {"gloves": 0.35, "bra": 0.8}.get(name, 0.42) if z.get("metres") is None else float(z["metres"])
        if sole:
            items[name]["sole"] = sole
    w.head["items"] = items
    w.save(OUT + "/cloth.mwd")


if __name__ == "__main__":
    if sys.argv[1] == "maps":
        for n in sys.argv[2:] or list(GARMENTS):
            draw(n)
    else:
        data()

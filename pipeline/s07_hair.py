"""Step 7: hair. Every style is grown strand by strand on the base head: roots on the scalp, a combing direction,
gravity, pushing out of the skin, clumps, curls. Also brows, lashes and beard, and hair cards for games.

python s07_hair.py all | <style> ...     writes work/hair_<style>.npz
python s07_hair.py pack                  collects everything in app/data/hair.mwd
"""
from mwd import *
from scipy.spatial import cKDTree
import sys

M = Mwd()
B = M.base * 1000.0                       # mm
rng0 = np.random.default_rng(1)
CZ = 55.0                                 # axis of the head


def skin_mesh():
    f = np.concatenate([M.surf[n]["point"][M.surf[n]["lods"][0]] for n in ("head", "body")])[:, [0, 2, 1]]
    return f


F = skin_mesh()
N = vertex_normals(B, F)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(p, scale, seed):
    from s05_skin import noise3
    return noise3(np.asarray(p) / scale, seed)


HL_A = [0, 14, 24, 33, 43, 52, 58, 62, 64, 66, 79, 81.5, 84, 90, 100, 108, 112, 116, 124, 135, 150, 165, 180]
HL_Y = [820, 821, 826, 829, 814, 794, 780, 762, 734, 720, 719, 730, 750, 753, 753, 749, 733, 706, 676, 660, 653, 655, 652]

# young hairline: rounder and lower at the temples; what lies between the two lines goes first with age
HL_YOUNG = [802, 801, 800, 796, 786, 769, 748, 729, 718, 713, 713, 722, 739, 741, 742, 741, 730, 706, 676, 660, 653, 655, 652]


def angle(p):
    return np.degrees(np.arctan2(np.abs(p[..., 0]), p[..., 2] - CZ))


def scalp(p, recede=0.0):
    """0..1, how much hair grows at a skin point."""
    a = angle(p)
    y = np.interp(a, HL_A, HL_YOUNG)
    y = y + recede * np.interp(a, [0, 20, 36, 60, 80], [10, 16, 34, 6, 0])
    front = smoothstep(84, 66, a)      # towards the face the hair begins gradually, with single fine hairs
    d = p[..., 1] - y + (2.2 + 2.6 * front) * noise(p, 7.0, 3) + (1.6 + 1.8 * front) * noise(p, 2.6, 4)
    s = smoothstep(-3.0 - 3.0 * front, 10.0 + 13.0 * front, d) ** 1.3
    ear = (p[..., 1] < 736) & (p[..., 2] > 23) & (p[..., 2] < 64) & (a > 81)
    return np.where(ear | (p[..., 1] < 600), 0.0, s)


def sample(weight, n, seed, faces=None):
    """n random skin points by area times weight(point)."""
    r = np.random.default_rng(seed)
    f = F if faces is None else faces
    tri = B[f]
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
    w = area * weight(tri.mean(1))
    k = r.choice(len(f), int(n * 1.0), p=w / w.sum())
    u = r.random((len(k), 2))
    s = np.sqrt(u[:, :1])
    b = np.concatenate([1 - s, s * (1 - u[:, 1:]), s * u[:, 1:]], 1)
    p = (tri[k] * b[..., None]).sum(1)
    nn = (N[f[k]] * b[..., None]).sum(1)
    ok = r.random(len(k)) < weight(p) + 1e-3
    return p[ok], nn[ok] / np.linalg.norm(nn[ok], axis=1, keepdims=True), np.where(ok)[0]


# collision body: skin without the ears, face centres added so nothing slips between the points
_c = B[F].mean(1)
_q = np.concatenate([B[np.unique(F)], _c])
_n = np.concatenate([N[np.unique(F)], vertex_face(B, F) if "vertex_face" in globals() else np.cross(B[F[:, 1]] - B[F[:, 0]], B[F[:, 2]] - B[F[:, 0]])])
_n /= np.maximum(np.linalg.norm(_n, axis=1, keepdims=True), 1e-9)
_ear = (np.abs(_q[:, 0]) > 77) & (_q[:, 1] > 690) & (_q[:, 1] < 785) & (_q[:, 2] > 20) & (_q[:, 2] < 92)
_keep = (~_ear) & (_q[:, 1] > 250)
SK, SN = _q[_keep], _n[_keep]
TREE = cKDTree(SK)


def height(p):
    d, i = TREE.query(p, k=4, workers=4)
    w = 1 / (d + 0.5) ** 2
    w /= w.sum(1, keepdims=True)
    n = (SN[i] * w[..., None]).sum(1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    h = (((p[:, None] - SK[i]) * SN[i]).sum(2) * w).sum(1)
    return h, n


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def tangent(v, n):
    return unit(v - n * (v * n).sum(1, keepdims=True))


WHORL = np.array([8.0, 852.0, 8.0])


def grow(root, nrm, st, seed):
    """Strands as (n, k, 3); st holds the style."""
    r = np.random.default_rng(seed)
    n = len(root)
    L = st["length"](root) * r.uniform(1 - st.get("uneven", 0.15), 1 + st.get("uneven", 0.15) * 0.4, n)
    steps = st.get("steps", 30)
    ds = L / steps
    rise = st.get("rise", 0.9)
    d = unit(nrm * rise + st["comb"](root, nrm) * 0.6)
    if "cut" in st:                        # at the hairline long hair stands up a little before it falls
        d = unit(d + (nrm * 0.8 + np.array([0, 0.5, -0.5])) * (smoothstep(70, 95, root[:, 2]) * smoothstep(800, 825, root[:, 1]))[:, None])
    # each lock leans a little its own way
    lock = st.get("lock", 9.0)
    lean = np.stack([noise(root + 100, lock, 5 + k) for k in range(3)], 1) * st.get("mess", 0.25)
    p = root + nrm * 0.1
    out = [p.copy()]
    stiff = st.get("stiff", 0.75)
    lift = st.get("lift", lambda q, s: 2.0)(root, 0) * np.ones(n)
    hang = 1.0 if "cut" in st else 0.0
    side = np.where(root[:, 0] > st.get("part", 0), 1.0, -1.0)
    front = angle(root) < 62
    layer = r.random(n)                    # hair lies in layers: some strands near the skin, others outside
    for k in range(steps):
        s = (k + 1) / steps
        h, nn = height(p)
        c = st["comb"](p, nn)
        g = np.array([0, -1.0, 0]) * (st.get("gravity", 0.3) * np.minimum(1, s * L / 60.0))[:, None]
        want = unit(tangent(c + lean, nn) * st.get("hold", 1.0) + g + lean * 0.3)
        free = smoothstep(735, 690, p[:, 1])[:, None] * hang
        want = unit(want * (1 - free) + free * (np.array([0, -1.0, 0]) + lean * 0.12))
        d = unit(d * stiff + want * (1 - stiff))
        q = p + d * ds[:, None]
        h, nn = height(q)
        target = (0.35 + lift * layer) * np.minimum(1, s * L / 14.0) + 0.15
        low = h < target
        q[low] += (nn * (target - h)[:, None])[low]
        if "ceiling" in st:                # combed hair lies down again
            top = st["ceiling"](q, s) * (0.4 + 0.6 * layer)
            hi = (h > top) & ((q[:, 1] > 725) | (hang == 0))
            q[hi] -= (nn * ((h - top) * 0.35)[:, None])[hi]
        if hang:
            # hair keeps clear of the face and falls in front of or behind the shoulder
            f = smoothstep(835, 790, q[:, 1]) * smoothstep(62, 84, q[:, 2]) * smoothstep(560, 640, q[:, 1])
            lim = 66 + 14 * smoothstep(800, 740, q[:, 1]) + 10 * layer
            x = q[:, 0] * side
            q[:, 0] = side * np.where((x < lim) & (f > 0), x + (lim - x) * 0.4 * f, x)
            # neck stays free below the ears, the hair hangs together
            nk = smoothstep(690, 650, q[:, 1]) * smoothstep(520, 600, q[:, 1])
            x = q[:, 0] * side
            want_x = np.where(front, 76 + 14 * layer, np.minimum(np.maximum(x, 0), 58 + 14 * layer))
            q[:, 0] = side * (x + (want_x - x) * 0.12 * nk)
            z = np.where(front, 84 + 20 * layer, np.minimum(q[:, 2], -30 + 26 * layer))
            q[:, 2] += (z - q[:, 2]) * 0.14 * smoothstep(700, 620, q[:, 1])
            fx = np.where(front, 80 + 22 * layer, np.clip(x, 0, 80))
            q[:, 0] += (side * fx - q[:, 0]) * 0.10 * smoothstep(600, 560, q[:, 1])
            h, nn = height(q)
            t2 = 1.0 + 16 * layer * smoothstep(700, 600, q[:, 1])
            low = h < t2
            q[low] += (nn * (t2 - h)[:, None])[low]
        if "cut" in st:
            stop = q[:, 1] < st["cut"](root, layer)
            q[stop] = p[stop] + (q[stop] - p[stop]) * 0.02
        nd = q - p
        ln = np.linalg.norm(nd, axis=1, keepdims=True)
        d = np.where(ln > 1e-6, nd / np.maximum(ln, 1e-6), d)
        p = q
        out.append(p.copy())
    return np.stack(out, 1)


def frame(P):
    t = unit(np.gradient(P, axis=1))
    up = np.array([0.31, 0.2, 0.93])
    a = unit(np.cross(t, up))
    return t, a, np.cross(t, a)


def clump(P, size, amount, seed):
    """Draw strands towards the middle of their lock, more at the tips."""
    r = np.random.default_rng(seed)
    n = len(P)
    m = max(2, int(n / size))
    c = r.choice(n, m, replace=False)
    # strands of one lock start together and end together
    key = np.concatenate([P[:, 0], P[:, P.shape[1] // 2] * 0.5, P[:, -1] * 0.5], 1)
    _, i = cKDTree(key[c]).query(key)
    s = np.linspace(0, 1, P.shape[1])[None, :, None]
    keep = r.uniform(0.35, 1.0, n)[:, None, None]
    C = P[c][i]
    off = P[:, :1] - C[:, :1]
    w = amount * keep * s ** 0.8
    return P * (1 - w) + (C + off * 0.25) * w, i


def curl(P, radius, wave, group, seed, start=0.12):
    r = np.random.default_rng(seed)
    t, a, b = frame(P)
    ln = np.cumsum(np.r_["1", np.zeros((len(P), 1)), np.linalg.norm(np.diff(P, axis=1), axis=2)], 1)
    ph = r.uniform(0, 6.28, group.max() + 1)[group][:, None] + r.normal(0, 0.35, len(P))[:, None]
    wl = wave * r.uniform(0.75, 1.3, group.max() + 1)[group][:, None]
    s = np.linspace(0, 1, P.shape[1])[None]
    am = radius * np.clip(s / start, 0, 1) * r.uniform(0.75, 1.2, len(P))[:, None]
    x = ln / wl * 6.283 + ph
    return P + a * (np.cos(x) * am)[..., None] + b * (np.sin(x) * am)[..., None]


def frizz(P, amount, seed, scale=12.0):
    r = np.random.default_rng(seed)
    s = np.linspace(0, 1, P.shape[1])[None, :, None]
    off = r.uniform(-500, 500, (len(P), 1, 3))
    nz = np.stack([noise(P + off, scale, 60 + k) for k in range(3)], 2)
    return P + nz * amount * s


def resample(P, k, power=1.0):
    """Even spacing along the strand, k points."""
    seg = np.linalg.norm(np.diff(P, axis=1), axis=2)
    ln = np.r_["1", np.zeros((len(P), 1)), np.cumsum(seg, 1)]
    t = (np.linspace(0, 1, k) ** power)[None] * ln[:, -1:]
    out = np.zeros((len(P), k, 3), np.float32)
    idx = np.stack([np.minimum(np.searchsorted(ln[i], t[i], side="right") - 1, P.shape[1] - 2) for i in range(len(P))])
    a = np.take_along_axis(ln, idx, 1)
    b = np.take_along_axis(ln, idx + 1, 1)
    f = np.clip((t - a) / np.maximum(b - a, 1e-6), 0, 1)[..., None]
    A = np.take_along_axis(P, idx[..., None], 1)
    Bb = np.take_along_axis(P, (idx + 1)[..., None], 1)
    out[:] = A * (1 - f) + Bb * f
    return out


# --- combing directions -------------------------------------------------------------------------------------------
def from_whorl(fwd=0.0, side=0.0):
    def f(p, n):
        v = unit(p - WHORL)
        v = v + np.array([side, 0, fwd]) * smoothstep(780, 840, p[:, 1])[:, None]
        # on the sides everything runs down and a little back
        s = smoothstep(810, 770, p[:, 1])[:, None]
        v = v * (1 - s) + np.array([0, -1.0, -0.35]) * s
        return tangent(v, n)
    return f


def parted(x0, back=0.5, fringe=0.0, sweep=0.0):
    def f(p, n):
        s = np.where(p[:, 0] > x0, 1.0, -1.0)
        far = smoothstep(0, 22, np.abs(p[:, 0] - x0))
        v = np.stack([s * (1.1 - 0.3 * far), -0.6 * far, -back * np.ones(len(p)) + fringe * smoothstep(60, 120, p[:, 2]) - sweep * smoothstep(50, 92, p[:, 2])], 1)
        low = smoothstep(805, 750, p[:, 1])[:, None]
        v = v * (1 - low) + np.array([0, -1.0, -0.25]) * low
        # the parting ends at the crown: behind it the hair falls away from the whorl to all sides
        w = np.array([x0 * 0.6, 850.0, 14.0])
        away = p - w
        away[:, 1] -= 14.0
        behind = smoothstep(16, -12, p[:, 2])[:, None]
        return tangent(unit(v) * (1 - behind) + unit(away) * behind, n)
    return f


def backwards(p, n):
    v = np.array([0, 0.0, -1.0]) + np.array([0, -0.9, 0]) * smoothstep(20, -40, p[:, 2])[:, None]
    low = smoothstep(800, 740, p[:, 1])[:, None]
    return tangent(v * (1 - low) + np.array([0, -0.55, -0.85]) * low, n)


def towards(q):
    q = np.array(q, float)

    def f(p, n):
        return tangent(q - p, n)
    return f


top = lambda p: smoothstep(775, 835, p[:, 1])
const = lambda x: (lambda p: np.full(len(p), float(x)))


def mix_len(lo, hi, a=775, b=830):
    return lambda p: lo + (hi - lo) * smoothstep(a, b, p[:, 1])


STYLES = {
    # name: strands, points per strand, growth, then lock size/strength, curls, frizz
    "buzz": dict(n=30000, k=3, length=mix_len(3.0, 6.5), comb=from_whorl(), rise=1.6, mess=0.15, steps=6, gravity=0, lift=lambda q, s: 1.0, clump=(4, 0.1), frizz=0.2),
    "crop": dict(n=30000, k=6, length=mix_len(5, 27), comb=from_whorl(0.5, 0.15), rise=1.25, mess=0.34, lock=9, stiff=0.86, steps=14, gravity=0.05, lift=lambda q, s: 7.0 * top(q), clump=(13, 0.42), frizz=1.8),
    "side": dict(n=28000, k=9, length=lambda p: 9 + 70 * smoothstep(735, 832, p[:, 1]) ** 1.6 * (1 - 0.3 * smoothstep(60, -20, p[:, 2])), comb=parted(34, 0.42, 0.25), rise=1.1, mess=0.16, lock=14, stiff=0.80, steps=24, gravity=0.12,
                 lift=lambda q, s: 1.5 + 11.0 * top(q) * smoothstep(20, 90, q[:, 2]), ceiling=lambda q, s: 6 + 12 * top(q), clump=(34, 0.42), frizz=1.0),
    "back": dict(n=28000, k=9, length=lambda p: 10 + 90 * smoothstep(730, 830, p[:, 1]) ** 1.5, comb=backwards, rise=1.25, mess=0.12, lock=13, stiff=0.80, steps=26, gravity=0.08,
                 lift=lambda q, s: 1.5 + 9.0 * top(q) * smoothstep(20, 100, q[:, 2]), ceiling=lambda q, s: 5 + 12 * top(q), clump=(40, 0.45), frizz=1.0),
    "messy": dict(n=26000, k=9, length=mix_len(24, 72, 760, 820), comb=from_whorl(0.35, 0.3), rise=1.3, mess=0.75, lock=17, stiff=0.86, steps=24, gravity=0.35, lift=lambda q, s: 5 + 11.0 * top(q), clump=(38, 0.6), curl=(1.8, 34), frizz=2.2),
    "curls": dict(n=26000, k=16, length=mix_len(30, 78, 750, 820), comb=from_whorl(0.2, 0.0), rise=1.6, mess=0.8, lock=15, stiff=0.90, steps=24, gravity=0.35, lift=lambda q, s: 9 + 13.0 * top(q), clump=(46, 0.75), curl=(4.6, 17), frizz=1.5),
    "afro": dict(n=30000, k=14, length=mix_len(26, 44, 740, 830), comb=lambda p, n: unit(n * 1.0 + from_whorl()(p, n) * 0.1), rise=3.0, mess=0.35, lock=7, stiff=0.97, steps=16, gravity=0.0, hold=0.1, lift=lambda q, s: 1.0, clump=(14, 0.4), curl=(2.2, 6.5), frizz=2.0),
    "short_afro": dict(n=30000, k=8, length=mix_len(6, 14, 750, 830), comb=lambda p, n: unit(n * 1.0 + from_whorl()(p, n) * 0.1), rise=3.0, mess=0.3, lock=5, stiff=0.97, steps=10, gravity=0.0, hold=0.1, lift=lambda q, s: 1.0, clump=(10, 0.4), curl=(1.3, 4.5), frizz=0.8),
    "bob": dict(n=22000, k=14, length=const(260), comb=parted(-22, 0.15, 0, 2.4), part=-22, rise=0.8, mess=0.1, lock=16, stiff=0.72, steps=52, gravity=2.2, lift=lambda q, s: 9.0, ceiling=lambda q, s: 22 + 0 * q[:, 0], cut=lambda q, l: 640 + 24 * l + 0.0 * q[:, 0], clump=(30, 0.3), frizz=2.0),
    "long": dict(n=22000, k=20, length=const(430), comb=parted(6, 0.35, 0, 2.2), part=6, rise=0.8, mess=0.12, lock=18, stiff=0.72, steps=74, gravity=2.6, lift=lambda q, s: 11.0, ceiling=lambda q, s: 30 + 0 * q[:, 0], cut=lambda q, l: 436 + 105 * l, clump=(34, 0.36), curl=(6.0, 95), frizz=3.4),
    "tied": dict(n=24000, k=18, tie=(0, 792, -52), length=const(330), comb=towards((0, 792, -52)), rise=0.35, mess=0.05, lock=14, stiff=0.62, steps=60, gravity=0.0, lift=lambda q, s: 4.5, ceiling=lambda q, s: 6 + 0 * q[:, 0], clump=(40, 0.25), frizz=1.4, tail=330),
    "bun": dict(n=24000, k=20, tie=(0, 806, -52), length=const(330), comb=towards((0, 806, -52)), rise=0.35, mess=0.05, lock=14, stiff=0.62, steps=60, gravity=0.0, lift=lambda q, s: 4.5, ceiling=lambda q, s: 6 + 0 * q[:, 0], clump=(40, 0.25), frizz=1.2, coil=33),
}


def tie_up(P, st, seed):
    """From the point where a strand reaches the band: a tail that falls, or a coil."""
    r = np.random.default_rng(seed)
    q = np.array(st["tie"], float)
    n, k, _ = P.shape
    out = np.zeros((n, 64, 3))
    _, nb = height(q[None])
    nb = nb[0]
    ph, rr = r.uniform(0, 6.283, n), np.sqrt(r.random(n))
    x, y = np.array([1.0, 0, 0]), unit(np.cross(nb, [1.0, 0, 0]))
    ring = q + nb * 7 + (x * np.cos(ph)[:, None] + y * np.sin(ph)[:, None]) * (rr * 10.0)[:, None]
    d = np.linalg.norm(P - q, axis=2)
    hit = np.argmax(d < 24, axis=1)
    hit = np.where((d < 24).any(1), hit, k - 1)
    for i in range(n):
        a = P[i, :max(hit[i], 2) + 1]
        ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))]
        # last part bends into the band
        t = np.linspace(0, ln[-1], 30)
        c = np.stack([np.interp(t, ln, a[:, j]) for j in range(3)], 1)
        w = smoothstep(max(ln[-1] - 30, 0), ln[-1], t)[:, None]
        out[i, :30] = c * (1 - w) + ring[i] * w
    s = np.linspace(0, 1, 34)[None, :, None]
    if "coil" in st:
        R = st["coil"]
        c = q + nb * (R * 0.72)
        ax = unit(nb + np.array([0, 0.25, 0]))
        u = unit(np.cross(ax, [1.0, 0.1, 0]))
        v = np.cross(ax, u)
        tube = R * 0.45
        th = ph[:, None] + np.linspace(0, 1, 34)[None] * r.uniform(5.0, 8.5, n)[:, None]
        tw = r.uniform(0, 6.283, n)[:, None] + th * 1.6
        rad = np.sqrt(r.uniform(0.35, 1, n))[:, None] * tube
        ringr = (R - tube) + rad * np.cos(tw)
        coil = c + (u * np.cos(th)[..., None] + v * np.sin(th)[..., None]) * ringr[..., None] + ax * (rad * np.sin(tw))[..., None]
        w = smoothstep(0, 0.16, np.linspace(0, 1, 34))[None, :, None]
        out[:, 30:] = ring[:, None] * (1 - w) + coil * w
    else:
        L = st["tail"] * r.uniform(0.7, 1.0, n)[:, None, None]
        d0 = unit(nb + np.array([0, 0.55, 0]))
        g = np.array([0, -1.0, 0])
        a = smoothstep(0, 0.55, s)
        path = np.cumsum((d0 * (1 - a) + g * a) / 34, axis=1) * L
        spread = 1 + 1.7 * np.sin(np.clip(s * 1.25, 0, 1) * 3.14159) - 0.75 * smoothstep(0.6, 1.0, s)
        e = ring - q - nb * 7
        out[:, 30:] = ring[:, None] + path + e[:, None] * (spread - 1)
        body = out[:, 30:].reshape(-1, 3)
        h, nn = height(body)
        low = h < 6
        body[low] += (nn * (6 - h)[:, None])[low]
        out[:, 30:] = body.reshape(n, 34, 3)
    return out, rr


def make(name, count=None, seed=11):
    st = STYLES[name]
    n = count or st["n"]
    hangs = "cut" in st
    root, nrm, _ = sample(scalp, int(n * (1.5 if hangs else 1.15)), seed)
    if not hangs:
        root, nrm = root[:n], nrm[:n]
    if "tie" in st:       # nothing is pulled across the ear
        a = angle(root)
        ok = ~((a > 76) & (a < 118) & (root[:, 1] < 758))
        root, nrm = root[ok], nrm[ok]
    P = grow(root, nrm, st, seed + 1)
    if hangs:     # strands that would cross the face, the throat or the body are left out
        x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
        over = ((x < 66) & (y < 765) & (z > 88) & (y > 610)) | ((x < 52) & (y > 540) & (y < 650) & (z > 25))
        h = height(P.reshape(-1, 3))[0].reshape(P.shape[:2])
        ok = (over[:, 3:].sum(1) == 0) & (h.min(1) > -2.5)
        print("   left out %.0f %%" % (100 - 100 * ok.mean()))
        P, root = P[ok][:n], root[ok][:n]
    if "tie" in st:
        P, inside = tie_up(P, st, seed + 2)
    size, am = st["clump"]
    P, g = clump(P, size * n / st["n"], am, seed + 3)
    if "curl" in st:
        P = resample(P, max(st["k"], 40))
        P = curl(P, *st["curl"], g, seed + 4)
    P = frizz(P, st.get("frizz", 1.0), seed + 5)
    # last check against the skin
    q = P[:, 1:].reshape(-1, 3)
    h, nn = height(q)
    low = h < 0.3
    q[low] += (nn * (0.3 - h)[:, None])[low]
    P[:, 1:] = q.reshape(len(P), -1, 3)
    P = resample(P, st["k"], 1.35 if st["k"] > 12 and "curl" not in st or name == "long" else 1.0)
    h, _ = height(P.reshape(-1, 3))
    h = h.reshape(P.shape[:2])
    if "tie" in st:      # inside a tail or a knot it is as dark as near the skin
        h = np.where(h > 6, np.minimum(h, 1.2 + 3.6 * inside[:, None] ** 3), h)
    return P, root, g, h


def cards(name):
    """Broad ribbons for games: thick strands of hair, each with a direction across."""
    st = STYLES[name]
    n = {"buzz": 0, "short_afro": 0}.get(name, 900)
    if n == 0:
        return None
    P, root, g, h = make(name, n * 3, seed=31)
    # keep evenly spread ones: farthest first by grid
    r = np.random.default_rng(3)
    o = r.permutation(len(P))
    key = np.floor(root[o] / 9.0).astype(int)
    _, first, inv, cnt = np.unique(key, axis=0, return_index=True, return_inverse=True, return_counts=True)
    rank = np.zeros(len(o), int)
    seen = {}
    for i, k in enumerate(inv.ravel()):
        rank[i] = seen.get(k, 0)
        seen[k] = rank[i] + 1
    sel = o[np.argsort(rank, kind="stable")][:n]
    k = min(st["k"], 10)
    Q = resample(P[sel].astype(float), k)
    t = unit(np.gradient(Q, axis=1))
    _, nn = height(Q.reshape(-1, 3))
    side = unit(np.cross(t, nn.reshape(Q.shape)))
    for j in range(1, k):      # no sudden flips
        f = np.sign((side[:, j] * side[:, j - 1]).sum(1, keepdims=True))
        side[:, j] *= np.where(f == 0, 1, f)
    return Q, side


def hair_root_tri(P):
    return cKDTree(B[np.unique(F)]).query(P)[1]


def face_faces():
    return M.surf["head"]["point"][M.surf["head"]["lods"][0]][:, [0, 2, 1]]


def uv_of(points_uv):
    """Position, normal and point weights at places in the head's texture space."""
    s = M.surf["head"]
    uv, tri, pt = s["uv"], s["lods"][0], s["point"]
    T = uv[tri]
    P, NN, ids, ws = [], [], [], []
    c = cKDTree(T.mean(1))
    for q in points_uv:
        J = c.query(q, k=60)[1]
        a, e1, e2 = T[J, 0], T[J, 1] - T[J, 0], T[J, 2] - T[J, 0]
        det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
        det = np.where(np.abs(det) < 1e-12, 1e9, det)
        r = q - a
        x = (r[:, 0] * e2[:, 1] - r[:, 1] * e2[:, 0]) / det
        y = (e1[:, 0] * r[:, 1] - e1[:, 1] * r[:, 0]) / det
        w = np.stack([1 - x - y, x, y], 1)
        k = np.argmax(np.where(np.abs(det) > 1e8, -9, w.min(1)))
        j = J[k]
        w = np.clip(w[k], 0, 1)
        w /= w.sum()
        i = pt[tri[j]]
        P.append(w @ B[i])
        NN.append(w @ N[i])
        ids.append(i)
        ws.append(w)
    return np.array(P), unit(np.array(NN)), np.array(ids), np.array(ws)


# centre line of the brow from the inside to the temple (u, v), half width
BROWS = {
    "straight": ([(0.440, 0.2205), (0.405, 0.2165), (0.36, 0.2125), (0.315, 0.2115), (0.275, 0.2150), (0.248, 0.2215)], [0.0110, 0.0142, 0.0142, 0.0126, 0.0088, 0.0030]),
    "soft": ([(0.437, 0.2190), (0.403, 0.2140), (0.36, 0.2085), (0.315, 0.2065), (0.274, 0.2115), (0.246, 0.2200)], [0.0098, 0.0120, 0.0112, 0.0092, 0.0060, 0.0022]),
    "arched": ([(0.433, 0.2190), (0.400, 0.2125), (0.36, 0.2055), (0.320, 0.2020), (0.278, 0.2085), (0.246, 0.2205)], [0.0080, 0.0098, 0.0090, 0.0072, 0.0046, 0.0018]),
}


def brows(shape, seed=5):
    """One set of brow hairs per side in the texture space of the face, denser core first."""
    r = np.random.default_rng(seed)
    out = []
    n = 1700
    c, hw = (np.array(a) for a in BROWS[shape])
    s = np.linspace(0, 1, len(c))
    x = r.beta(1.45, 1.25, n)
    off = np.clip(r.normal(0, 0.48, n), -1.15, 1.15)
    cx = np.stack([np.interp(x, s, c[:, 0]), np.interp(x, s, c[:, 1])], 1)
    q = cx.copy()
    q[:, 1] += off * np.interp(x, s, hw)
    d = np.stack([np.interp(x + .02, s, c[:, 0]) - np.interp(x - .02, s, c[:, 0]), np.interp(x + .02, s, c[:, 1]) - np.interp(x - .02, s, c[:, 1])], 1)
    d = unit(d)
    # hairs stand up at the inner end and lie along the brow further out; upper ones lean down, lower ones up
    up = np.interp(x, [0, 0.12, 0.35, 1], [1.3, 0.7, 0.28, 0.05]) - off * np.interp(x, [0, 0.3, 1], [0.0, 0.35, 0.25])
    d = unit(d + np.stack([np.zeros(n), -up], 1) + r.normal(0, 0.13, (n, 2)))
    ln = np.interp(x, [0, 0.3, 0.7, 1], [6.5, 9.5, 9.0, 6.0]) * r.uniform(0.6, 1.1, n)
    rank = r.random(n) * 0.7 + np.abs(off) * 0.85      # fewer hairs: a narrower brow
    o = np.argsort(rank)
    k = 5
    for side in (0, 1):
        pts = []
        for j in range(k):
            t = j / (k - 1)
            bend = np.stack([np.zeros(n), 0.35 * t * np.ones(n) * np.interp(x, [0, .2, 1], [0.6, 0.2, 0.05])], 1)
            u = q + unit(d + bend) * (ln * t / 262.0)[:, None]     # about 262 mm of skin over the whole picture height
            if side:
                u = np.stack([1 - u[:, 0], u[:, 1]], 1)
            P, nn, ids, w = uv_of(u[o])
            pts.append((P + nn * (0.15 + 1.5 * np.sin(t * 2.2) * 0.8) , ids, w))
        out.append((np.stack([a[0] for a in pts], 1), np.stack([a[1] for a in pts], 1), np.stack([a[2] for a in pts], 1)))
    return out


def lashes(seed=6):
    """Follow the lash strips of the scan set, which already move with the lids."""
    s = M.surf["lash"]
    uv, pt, tri = s["uv"], s["point"], s["lods"][0]
    return uv, pt, tri


def beard(seed=8):
    from PIL import Image
    reg = np.asarray(Image.open(os.path.join(REPO, "app/addons/menschen/tex/head_region.png")).convert("RGBA")).astype(np.float32) / 255
    r = np.random.default_rng(seed)
    s = M.surf["head"]
    uv, tri, pt = s["uv"], s["lods"][0], s["point"]
    f = pt[tri]
    T = B[f]
    ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1)
    look = lambda q: reg[np.clip((q[:, 1] * reg.shape[0]).astype(int), 0, reg.shape[0] - 1), np.clip((q[:, 0] * reg.shape[1]).astype(int), 0, reg.shape[1] - 1), 1]
    w = ar * look(uv[tri].mean(1))
    c = uv[tri].mean(1)
    w *= 1 + 1.3 * (c[:, 1] < 0.53) * (np.abs(c[:, 0] - 0.5) < 0.125)      # the moustache is the densest part
    n = 64000
    k = r.choice(len(f), n, p=w / w.sum())
    u = r.random((n, 2))
    a = np.sqrt(u[:, :1])
    b = np.concatenate([1 - a, a * (1 - u[:, 1:]), a * u[:, 1:]], 1)
    q = (uv[tri[k]] * b[..., None]).sum(1)
    dens = look(q)
    ok = r.random(n) < dens
    k, b, q, dens = k[ok], b[ok], q[ok], dens[ok]
    P = (T[k] * b[..., None]).sum(1)
    nn = unit((N[f[k]] * b[..., None]).sum(1))
    lip = smoothstep(0.52, 0.49, q[:, 1]) * (np.abs(q[:, 0] - 0.5) < 0.125)
    down = np.array([0, -1.0, 0.0]) + np.stack([np.sign(P[:, 0]) * lip * 0.9 - np.sign(P[:, 0]) * 0.15, 0 * lip, 0.15 + 0 * lip], 1)
    zone = np.where(lip > 0.5, 0, np.where(np.abs(q[:, 0] - 0.5) < 0.12, 1, 2))   # moustache, chin, cheeks
    d = unit(nn * 0.9 + down + np.stack([noise(P, 5, 90 + i) for i in range(3)], 1) * 0.35 + r.normal(0, 0.12, (len(P), 3)))
    pts = [P + nn * 0.05]
    rel = np.where(zone == 0, 0.75, np.where(zone == 1, 1.0, 0.8)) * r.uniform(0.55, 1.1, len(P))
    for j in range(5):         # length 1 = 20 mm, shortened when used
        h, m = height(pts[-1])
        d = unit(d * 0.8 + 0.2 * unit(down - m * np.maximum((down * m).sum(1, keepdims=True), 0) * 0 + np.array([0, -0.5, 0])))
        x = pts[-1] + d * (rel * 4.0)[:, None]
        h, m = height(x)
        lo = h < 0.5
        x[lo] += (m * (0.5 - h)[:, None])[lo]
        pts.append(x)
    return np.stack(pts, 1), f[k], b, zone


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[0] == "pack":
        import s07_pack
        s07_pack.main()
        sys.exit()
    for name in (list(STYLES) if a[0] == "all" else a):
        if name == "face":
            br = {k: brows(k) for k in BROWS}
            bd = beard()
            np.savez(WORK + "/hair_face.npz", **{"brow_%s_%s%s" % (k, "lr"[i], "piw"[j]): b[i][j] for k, b in br.items() for i in (0, 1) for j in range(3)}, beard=bd[0], beard_i=bd[1], beard_w=bd[2], beard_zone=bd[3])
            print("face hair", bd[0].shape)
            continue
        P, root, g, h = make(name)
        c = cards(name)
        ex = {} if c is None else {"cards": c[0].astype(np.float32), "side": c[1].astype(np.float32)}
        np.savez(WORK + "/hair_%s.npz" % name, P=P.astype(np.float32), group=g, height=h.astype(np.float32), **ex)
        print(name, P.shape, "length mean %.0f mm" % np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1).mean(), "lowest", h.min().round(2))

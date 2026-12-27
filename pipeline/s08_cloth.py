"""Step 8: clothes. A garment starts as a piece of the body surface, cut along its hems, blown up and made larger than
the body. Then it is dropped on the body with a small cloth simulation, so folds come from weight and size, not from a brush.
Done once for an average man and once for an average woman.

python s08_cloth.py <garment> [...]   -> work/cloth_<garment>.npz
"""
from mwd import *
from scipy.spatial import cKDTree
import scipy.sparse as sp
import sys

M = Mwd()
SS = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
ORIG = {"caucasian": 0.5, "african": 0.25, "asian": 0.25}


def body(sex, extra=None):
    w = {"macro/%s-%s-young" % (o, sex): k for o, k in ORIG.items()}
    w.update(extra or {})
    return M.shape(w) * 1000.0


BODY = {"male": body("male"), "female": body("female", {"breast/female-young-averagemuscle-averageweight-averagecup-averagefirmness": 1})}
F = M.surf["body"]["point"][M.surf["body"]["lods"][0]][:, [0, 2, 1]]
FH = M.surf["head"]["point"][M.surf["head"]["lods"][0]][:, [0, 2, 1]]
FUV = M.surf["body"]["lods"][0][:, [0, 2, 1]]
UV = M.surf["body"]["uv"]


def edges_of(tri):
    e = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1)
    ue, cnt = np.unique(e, axis=0, return_counts=True)
    return ue, cnt


def lap(n, e):
    A = sp.csr_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n))
    return sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A


def joints(P):
    return {n: P[np.array(l)].mean(0) for n, l in M.h["joints"].items()}


J = {s: joints(P) for s, P in BODY.items()}


def coords():
    """Position of every body point along arms and legs and around the trunk, the same for both sexes (mean body)."""
    P = (BODY["male"] + BODY["female"]) / 2
    j = joints(P)
    c = {"P": P, "j": j}
    side = np.where(P[:, 0] > 0, "Left", "Right")
    arm = np.zeros(len(P))
    leg = np.zeros(len(P))
    for s in ("Left", "Right"):
        k = side == s
        for out, a, b, d in ((arm, "UpperArm", "LowerArm", "Hand"), (leg, "UpperLeg", "LowerLeg", "Foot")):
            A, B, C = j[s + a], j[s + b], j[s + d]
            u, v = (B - A) / np.linalg.norm(B - A), (C - B) / np.linalg.norm(C - B)
            t1 = ((P - A) @ u) / np.linalg.norm(B - A)
            t2 = 1 + ((P - B) @ v) / np.linalg.norm(C - B)
            m = (u + v) / np.linalg.norm(u + v)
            up = ((P - B) @ m) < 0
            out[k] = np.where(up, np.minimum(t1, 1.0 + 0 * t1), np.maximum(t2, 1.0))[k]
    c["arm"], c["leg"] = arm, leg      # 0 shoulder/hip, 1 elbow/knee, 2 wrist/ankle
    # does a point belong to the arm? weights of the skeleton know
    ids = M.block(M.h["weights"][0], np.uint8).reshape(-1, 8)
    wt = M.block(M.h["weights"][1], "<u2").reshape(-1, 8) / 65535.0
    names = M.h["weight_bones"]
    aset = np.array([("Arm" in n or "Hand" in n or "Elbow" in n or "Wrist" in n or any(q in n for q in ("Thumb", "Index", "Middle", "Ring", "Little"))) for n in names])
    lset = np.array([("Leg" in n or "Foot" in n or "Toes" in n or "Knee" in n or "Ankle" in n) for n in names])
    hset = np.array([any(q in n for q in ("Hand", "Wrist", "Thumb", "Index", "Middle", "Ring", "Little")) for n in names])
    c["is_arm"] = (aset[ids] * wt).sum(1)
    c["is_leg"] = (lset[ids] * wt).sum(1)
    c["is_hand"] = (hset[ids] * wt).sum(1)
    c["ids"], c["wt"] = ids, wt
    return c


C = coords()


jy = lambda n: C["j"][n][1]
HIP = jy("LeftUpperLeg")


def soft(v, n=14):
    e, _ = edges_of(np.r_[F, FH])
    L = lap(len(v), e)
    for _ in range(n):
        v = v + 0.6 * (L @ v - v)
    return v


def field_tank(bottom, neck):
    """Top without sleeves: the arm hole follows the smoothed border between trunk and arm."""
    P, a = C["P"], soft(C["is_arm"], 25)
    f = field_top(9.0, bottom, neck)
    return np.minimum(np.where(C["is_arm"] > 0.5, 200, f), (0.42 - a) * 110)


def field_top(sleeve, bottom, neck, front=None):
    """> 0 inside the garment. sleeve: arm coordinate of the cuff, bottom: height of the hem, neck: (front, back, half width)."""
    P, j = C["P"], C["j"]
    x, y, z = P.T
    arm = C["is_arm"]
    f_low = y - bottom
    f_arm = np.where(arm > 0.5, (sleeve - C["arm"]) * 280, 200)
    # neck line: ring around the neck axis, deeper in front
    ny = j["Neck"][1]
    ang = np.arctan2(z - j["Neck"][2] - 10, np.abs(x))         # 90 deg = front
    t = (np.sin(ang) + 1) / 2
    r = np.hypot(x, (z - j["Neck"][2] - 10) * 0.85)
    lim = ny + neck[1] * (1 - t) + neck[0] * t
    f_neck = lim - y + np.maximum(0, r - neck[2]) * 3.0
    f = np.minimum(np.minimum(np.where(arm > 0.5, 200, f_low), f_arm), f_neck)
    return f


def field_legs(top, length, low_front=0):
    P = C["P"]
    f_top = top + low_front * SS(-40, 90, P[:, 2]) - P[:, 1]
    leg = C["is_leg"]
    f_leg = (length - C["leg"]) * 410
    return np.where(C["is_arm"] > 0.4, -100, np.minimum(f_top, f_leg))


def cut(field, faces=F, fuv=FUV):
    """Triangles with field > 0, cut exactly along the zero line. Points as weights over three body points."""
    ids, wts, uvs, new = [], [], [], {}
    tri = []

    def vert(k):
        if k not in new:
            new[k] = len(ids)
            if len(k) == 1:
                (a, ua), = k
                ids.append((a, a, a)); wts.append((1, 0, 0)); uvs.append(UV[ua])
            else:
                (a, ua), (b, ub) = k
                t = field[a] / (field[a] - field[b])
                ids.append((a, b, b)); wts.append((1 - t, t, 0)); uvs.append(UV[ua] * (1 - t) + UV[ub] * t)
        return new[k]
    fv = field[faces]
    for i in np.where(fv.max(1) > 0)[0]:
        c = [(int(faces[i, k]), int(fuv[i, k])) for k in range(3)]
        s = [field[q[0]] > 0 for q in c]
        poly = []
        for k in range(3):
            a, b = c[k], c[(k + 1) % 3]
            if s[k]:
                poly.append(vert((a,)))
            if s[k] != s[(k + 1) % 3]:
                poly.append(vert(tuple(sorted((a, b)))) if True else 0)
        for k in range(1, len(poly) - 1):
            if len({poly[0], poly[k], poly[k + 1]}) == 3:
                tri.append((poly[0], poly[k], poly[k + 1]))
    return np.array(ids), np.array(wts, float), np.array(uvs), np.array(tri)


class Sheet:
    """Mesh that lies on the body: every vertex = weights over body points (sparse), texture place, faces."""

    def __init__(self, ids, wts, uv, tri):
        n = len(ids)
        self.W = sp.csr_matrix((wts.ravel(), (np.repeat(np.arange(n), 3), ids.ravel())), (n, len(BODY["male"])))
        self.uv, self.tri = uv, tri
        self.weld()

    def weld(self):
        """Texture seams: vertices at the same place move together."""
        p = np.round(self.W @ C["P"], 3)
        _, self.inv = np.unique(p, axis=0, return_inverse=True)
        self.inv = self.inv.ravel()

    def split(self, limit):
        """Halve edges longer than limit until none is left."""
        for _ in range(6):
            p = self.W @ C["P"]
            t = self.tri
            e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
            ue, inv = np.unique(e, axis=0, return_inverse=True)
            inv = inv.reshape(3, -1).T
            ln = np.linalg.norm(p[ue[:, 0]] - p[ue[:, 1]], axis=1)
            # both copies of a seam edge get the same decision, their length is the same
            sel = ln > limit
            if not sel.any():
                break
            mid = np.full(len(ue), -1)
            mid[sel] = len(p) + np.arange(sel.sum())
            a, b = ue[sel].T
            self.W = sp.vstack([self.W, (self.W[a] + self.W[b]) * 0.5]).tocsr()
            self.uv = np.r_[self.uv, (self.uv[a] + self.uv[b]) / 2]
            out = []
            m = mid[inv]
            for (i, j, k), (x, y, z) in zip(t.tolist(), m.tolist()):
                c = (x >= 0) + (y >= 0) + (z >= 0)
                if c == 0:
                    out.append((i, j, k))
                elif c == 3:
                    out += [(i, x, z), (x, j, y), (z, y, k), (x, y, z)]
                elif c == 1:
                    if x >= 0: out += [(i, x, k), (x, j, k)]
                    elif y >= 0: out += [(i, j, y), (i, y, k)]
                    else: out += [(i, j, z), (z, j, k)]
                else:
                    if x < 0: out += [(i, j, y), (i, y, z), (z, y, k)]
                    elif y < 0: out += [(i, x, z), (x, j, k), (x, k, z)]
                    else: out += [(i, x, k), (x, j, y), (x, y, k)]
            self.tri = np.array(out)
        self.weld()


def plain(P):
    """The skin without small forms on chest, belly and seat: cloth spans over them."""
    f = np.r_[F, FH]
    e, _ = edges_of(f)
    L = lap(len(P), e)
    y = P[:, 1]
    w = (SS(C["j"]["LeftLowerLeg"][1], HIP - 100, y) * SS(C["j"]["Neck"][1], C["j"]["Neck"][1] - 60, y) * (C["is_arm"] < 0.4))[:, None]
    Q = P.copy()
    for _ in range(10):
        Q = Q + 0.6 * w * (L @ Q - Q)
    # back out until it covers the real skin again, evenly
    n = vertex_normals(Q, f)
    d = np.maximum(((P - Q) * n).sum(1), 0)
    a = np.concatenate([e, e[:, ::-1]])
    for _ in range(3):
        m = d.copy()
        np.maximum.at(m, a[:, 0], d[a[:, 1]])
        d = m
    for _ in range(8):
        d = d + 0.6 * (L @ d - d)
    return Q + n * d[:, None] * (w > 0)


def straight(x, c_arm, sex, k):
    """Straight cut: the shirt does not follow the waist but goes from chest to hip in one line."""
    j = J[sex]
    y1, y0 = j["UpperChest"][1] - 60, j["LeftUpperLeg"][1] + 10
    c = np.array([0, (j["Chest"][2] + j["Hips"][2]) / 2])
    d = x[:, [0, 2]] - c
    ang, r = np.arctan2(d[:, 1], d[:, 0]), np.linalg.norm(d, axis=1)
    body_ = c_arm < 0.5
    nb = 36
    B_ = np.round((ang / (2 * np.pi)) * nb).astype(int) % nb
    top, bot = np.zeros(nb), np.zeros(nb)
    for b in range(nb):
        m = body_ & (B_ == b)
        a_, b_ = m & (np.abs(x[:, 1] - y1) < 45), m & (np.abs(x[:, 1] - y0) < 45)
        top[b], bot[b] = r[a_].max() if a_.any() else 0, r[b_].max() if b_.any() else 0
    for _ in range(3):
        for q in (top, bot):
            q[:] = 0.5 * q + 0.25 * np.roll(q, 1) + 0.25 * np.roll(q, -1)
    q = (ang / (2 * np.pi)) * nb % nb
    i = np.floor(q).astype(int) % nb
    f = q - np.floor(q)
    pick = lambda t: t[i] * (1 - f) + t[(i + 1) % nb] * f
    t = np.clip((x[:, 1] - y0) / (y1 - y0), 0, 1)
    want = pick(bot) * (1 - t) + pick(top) * t
    w = body_ * SS(y1 + 30, y1 - 60, x[:, 1]) * k
    nr_ = r + w * np.maximum(0, want - r)
    o = x.copy()
    o[:, [0, 2]] = c + d * (nr_ / np.maximum(r, 1e-6))[:, None]
    return o


def simulate(sh, sex, st, under=None):
    """Drape. st: ease (size against the body), gap, steps, weight, pins."""
    P = BODY[sex]
    X = sh.W @ P
    n = sh.inv.max() + 1
    first = np.zeros(n, int)
    first[sh.inv] = np.arange(len(sh.inv))
    x = X[first].copy()
    tri = sh.inv[sh.tri]
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    e, cnt0 = edges_of(tri)
    L = lap(n, e)
    c_arm, c_leg = (sh.W @ C["is_arm"])[first], (sh.W @ C["is_leg"])[first]
    c_at, c_lt = (sh.W @ C["arm"])[first], (sh.W @ C["leg"])[first]
    info = {"arm": c_arm, "leg": c_leg, "at": c_at, "lt": c_lt, "x": (sh.W @ C["P"])[first]}
    # smooth outer shape: forget navel, breasts' gap, muscles
    nr = vertex_normals(x, tri)
    x0 = x.copy()
    for _ in range(st.get("smooth", 14)):
        x = x + 0.6 * (L @ x - x)
    nr = vertex_normals(x, tri)
    gap = st["gap"](info) if callable(st["gap"]) else np.full(n, float(st["gap"]))
    border = np.zeros(n, bool)
    border[np.unique(e[cnt0 == 1])] = True
    x[border] = x0[border]
    if st.get("straight"):
        x = straight(x, c_arm, sex, st["straight"])
        nr = vertex_normals(x, tri)
    x = x + nr * gap[:, None]
    # rest lengths: the cut of the garment, larger than the body
    ease = st["ease"](info) if callable(st["ease"]) else np.full(n, float(st["ease"]))
    d = x[e[:, 0]] - x[e[:, 1]]
    lng = st["long"](info) if callable(st.get("long")) else np.full(n, float(st.get("long", 1.0)))
    along = np.zeros((n, 3))
    along[:, 1] = 1
    for S, sg in (("Left", 1), ("Right", -1)):
        for part, a_, b_ in ((c_arm > .5, "UpperArm", "Hand"), (c_leg > .3, "UpperLeg", "Foot")):
            k = (np.sign(info["x"][:, 0]) == sg) & part
            q = J[sex][S + b_] - J[sex][S + a_]
            along[k] = q / np.linalg.norm(q)

    def cutlen(e, d):
        ln = np.linalg.norm(d, axis=1)
        a = np.abs((d * (along[e[:, 0]] + along[e[:, 1]]) / 2).sum(1)) / np.maximum(ln, 1e-9)
        w_, l_ = (ease[e[:, 0]] + ease[e[:, 1]]) / 2, (lng[e[:, 0]] + lng[e[:, 1]]) / 2
        return ln * (w_ * (1 - a ** 2) + l_ * a ** 2)
    rest = cutlen(e, d)
    r = np.random.default_rng(3)
    # two triangles at one edge: distance of the far corners resists sharp folding
    he = np.concatenate([tri[:, [0, 1, 2]], tri[:, [1, 2, 0]], tri[:, [2, 0, 1]]])
    k = np.sort(he[:, :2], 1)
    o = np.lexsort((k[:, 1], k[:, 0]))
    k, op = k[o], he[o, 2]
    same = (k[1:] == k[:-1]).all(1)
    b = np.stack([op[:-1][same], op[1:][same]], 1)
    b = b[b[:, 0] != b[:, 1]]
    brest = cutlen(b, x[b[:, 0]] - x[b[:, 1]])
    allE = np.r_[e, b]
    allR = np.r_[rest, brest]
    stiff = np.r_[np.ones(len(e)) * 1.0, np.full(len(b), st.get("bend", 0.12))]
    cnt = np.bincount(allE.T.ravel(), np.r_[stiff, stiff], n) + 0.2
    # collision body: skin, and what is worn below
    P = plain(P)
    sk = P[np.unique(np.r_[F, FH])]
    cf = np.r_[F, FH]
    cen = P[cf].mean(1)
    vn = vertex_normals(P, cf)
    fn = np.cross(P[cf[:, 1]] - P[cf[:, 0]], P[cf[:, 2]] - P[cf[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    CP, CN = np.r_[sk, cen], np.r_[vn[np.unique(cf)], fn]
    ext = np.zeros(len(CP))
    if under is not None:
        up, un = under
        CP, CN = np.r_[CP, up], np.r_[CN, un]
        ext = np.zeros(len(CP))
    tree = cKDTree(CP)
    th = st["thick"](info) if callable(st.get("thick")) else np.full(n, float(st.get("thick", 2.5)))
    pins = st["pins"](info, border) if "pins" in st else np.zeros(n)
    home = x.copy()
    v = np.zeros_like(x)
    x += nr * r.normal(0, 0.8, n)[:, None]
    grav = np.array([0, -st.get("weight", 1.0), 0]) * 0.016
    damp = 0.965
    ci = None
    steps = st.get("steps", 220)
    for it in range(steps):
        xp = x.copy()
        v = v * damp + grav
        x = x + v
        for q in range(8):
            d = x[allE[:, 0]] - x[allE[:, 1]]
            ln = np.maximum(np.linalg.norm(d, axis=1), 1e-9)
            s = (ln - allR) / ln * 0.5
            # cloth resists pulling strongly, pushing together weakly: that is where folds come from
            s = np.where(s > 0, s, s * st.get("press", 0.55)) * stiff
            c = d * s[:, None]
            for a in range(3):
                x[:, a] += (np.bincount(allE[:, 1], c[:, a], n) - np.bincount(allE[:, 0], c[:, a], n)) / cnt * 1.3
        if st.get("trace") and it % 5 == 0:
            print(it, np.abs(x).max(), np.abs(x - xp).max(), int(np.abs(x - xp).max(1).argmax()), cnt.min())
        if it % 3 == 0:
            dd, ci = tree.query(x, k=3, workers=6)
            wq = 1 / (dd + 1.0) ** 2
            wq /= wq.sum(1, keepdims=True)
            cn = (CN[ci] * wq[..., None]).sum(1)
            cn /= np.maximum(np.linalg.norm(cn, axis=1, keepdims=True), 1e-9)
        h = (((x[:, None] - CP[ci]) * CN[ci]).sum(2) * wq).sum(1)
        low = h < th
        push = cn[low] * (th[low] - h[low])[:, None]
        x[low] += push
        # friction
        t = x[low] - xp[low]
        t -= cn[low] * (t * cn[low]).sum(1, keepdims=True)
        x[low] -= t * st.get("friction", 0.6)
        x += (home - x) * pins[:, None]
        v = x - xp
        ls = np.linalg.norm(v, axis=1, keepdims=True)
        v *= np.minimum(1, 3.0 / np.maximum(ls, 1e-9))
    # gentle smoothing against jitter, then once more out of the skin
    for _ in range(st.get("final", 2)):
        x = x + 0.35 * (L @ x - x)
    be = e[cnt0 == 1]
    LB = lap(n, be)
    for _ in range(st.get("hem", 12)):      # calm hem lines
        x[border] += 0.5 * (LB @ x - x)[border]
    dd, ci = tree.query(x, k=3, workers=6)
    wq = 1 / (dd + 1.0) ** 2
    wq /= wq.sum(1, keepdims=True)
    h = (((x[:, None] - CP[ci]) * CN[ci]).sum(2) * wq).sum(1)
    cn = (CN[ci] * wq[..., None]).sum(1)
    low = h < th * 0.8
    x[low] += cn[low] * (th[low] * 0.8 - h[low])[:, None]
    return x, vertex_normals(x, tri), tri, border, info


arm_part = lambda i: (i["arm"] > .5)
TOP, NECK = jy("UpperChest"), jy("Neck")
Y = lambda i: i["x"][:, 1]
over = lambda a, b: (lambda i: a + b * SS(HIP + 110, HIP + 60, Y(i)))      # wide enough to fall over the trousers
waist = lambda lo, hi: (lambda i, b: 0.5 * SS(HIP + lo, HIP + hi, Y(i)))

# collar profiles: (height as share, distance from the neck in mm); the first five belong to the outside
STAND = [(0.25, 1.5), (0.5, 2.0), (0.75, 2.0), (0.95, 1.6), (1.0, 0.0), (0.95, -2.4), (0.6, -2.6), (0.2, -2.6), (-0.35, -2.6)]
TURNED = [(0.4, 1.0), (0.8, 1.0), (1.0, 2.4), (0.95, 4.6), (0.6, 6.4), (0.15, 8.0), (-0.28, 9.4), (-0.33, 8.0), (0.1, 6.4)]
GARMENTS = {
    "briefs": dict(field=lambda: field_legs(HIP + 74, 0.31), split=14, hide=6, sim=dict(ease=0.99, gap=1.5, thick=1.3, weight=0.1, steps=60, smooth=8, bend=0.3, friction=0.95, final=4)),
    "tanktop": dict(field=lambda: field_tank(HIP + 5, (-52, -6, 62)), split=12, hide=8, sim=dict(ease=1.0, gap=2.0, thick=1.5, weight=0.15, steps=70, smooth=10, bend=0.3, friction=0.9, final=4)),
    "bra": dict(field=lambda: field_tank(jy("Chest") - 8, (-66, -28, 66)), split=12, hide=8, sim=dict(ease=0.99, gap=1.5, thick=1.4, weight=0.1, steps=70, smooth=10, bend=0.3, friction=0.95, final=4)),
    "tshirt": dict(field=lambda: field_top(0.62, HIP - 22, (-2, 18, 60)), split=11, hide=22, sim=dict(straight=0.85, ease=lambda i: 1.06 + 0.035 * SS(NECK - 250, HIP, Y(i)), long=1.0, gap=lambda i: 5 + 9 * SS(TOP, HIP, Y(i)) + 6 * arm_part(i), thick=over(2.2, 4.5), weight=0.8)),
    "longsleeve": dict(field=lambda: field_top(1.93, HIP - 26, (2, 20, 60)), split=11, hide=22, sim=dict(straight=0.85, ease=1.055, long=lambda i: 1.0 + 0.09 * arm_part(i) * SS(0.6, 1.7, i["at"]), gap=lambda i: 4 + 7 * SS(TOP, HIP, Y(i)) + 3 * arm_part(i), thick=over(2.2, 4.5), weight=0.8)),
    "sweater": dict(field=lambda: field_top(1.95, HIP - 30, (8, 24, 63)), split=12, hide=24, sim=dict(straight=0.85, ease=1.075, long=lambda i: 1.005 + 0.12 * arm_part(i) * SS(0.6, 1.7, i["at"]), gap=lambda i: 9 + 6 * SS(TOP, HIP, Y(i)), thick=over(4.5, 4.0), weight=1.0, bend=0.35, press=0.7)),
    "jacket": dict(field=lambda: field_top(1.97, HIP - 62, (16, 30, 66)), split=12, hide=26, collar=(38, 8.0), sim=dict(straight=0.85, ease=1.085, long=lambda i: 1.005 + 0.10 * arm_part(i) * SS(0.6, 1.6, i["at"]), gap=lambda i: 13 + 5 * SS(TOP, HIP, Y(i)), thick=over(6.5, 3.5), weight=1.1, bend=0.4, press=0.75)),
    "shirt": dict(field=lambda: field_top(1.95, HIP - 44, (8, 26, 62)), split=12, hide=22, collar=(37, 5.0), prof=TURNED, sim=dict(straight=0.85, ease=lambda i: 1.065 + 0.03 * SS(NECK - 250, HIP, Y(i)), long=lambda i: 1.0 + 0.10 * arm_part(i) * SS(0.6, 1.7, i["at"]), gap=lambda i: 6 + 8 * SS(TOP, HIP, Y(i)) + 4 * arm_part(i), thick=over(3.0, 4.2), weight=0.85, bend=0.3)),
    "blouson": dict(field=lambda: field_top(1.95, HIP + 8, (12, 28, 65)), split=12, hide=26, collar=(31, 8.0), sim=dict(straight=0.85, ease=lambda i: 1.10 - 0.05 * SS(HIP + 60, HIP + 20, Y(i)), long=lambda i: 1.02 + 0.15 * arm_part(i) * SS(0.6, 1.6, i["at"]), gap=lambda i: 13 + 5 * SS(TOP, HIP, Y(i)), thick=over(6.5, 4.5), weight=1.0, bend=0.35, press=0.75)),
    "vest": dict(field=lambda: field_tank(HIP - 24, (14, 30, 66)), split=12, hide=20, collar=(37, 8.0), rim=5.0, sim=dict(straight=0.85, ease=1.09, long=1.0, gap=lambda i: 14 + 4 * SS(TOP, HIP, Y(i)), thick=over(8.5, 5.5), weight=0.9, bend=0.5, press=0.75)),
    "chinos": dict(field=lambda: field_legs(HIP + 68, 1.885), split=12, hide=20, sim=dict(ease=lambda i: 1.0 + 0.065 * SS(HIP + 50, HIP - 50, Y(i)), long=lambda i: 1.0 + 0.015 * SS(1.0, 1.9, i["lt"]), gap=lambda i: 3 + 8 * SS(HIP + 20, HIP - 260, Y(i)) + 4 * SS(1.4, 1.9, i["lt"]), thick=lambda i: 2.4 + 4 * SS(1.6, 1.85, i["lt"]), weight=1.0, bend=0.3, press=0.7, pins=waist(42, 66))),
    "trousers": dict(field=lambda: field_legs(HIP + 72, 1.93), split=12, hide=20, sim=dict(ease=lambda i: 1.0 + 0.085 * SS(HIP + 60, HIP - 40, Y(i)), long=lambda i: 1.0 + 0.05 * SS(1.0, 1.9, i["lt"]), gap=lambda i: 3 + 12 * SS(HIP + 40, HIP - 220, Y(i)) + 6 * SS(1.4, 1.9, i["lt"]), thick=lambda i: 2.8 + 5 * SS(1.6, 1.85, i["lt"]), weight=1.0, bend=0.25, press=0.7, pins=waist(45, 70))),
    "jeans": dict(field=lambda: field_legs(HIP + 60, 1.95), split=12, hide=20, sim=dict(ease=lambda i: 1.0 + 0.045 * SS(HIP + 40, HIP - 60, Y(i)), long=lambda i: 1.0 + 0.07 * SS(1.2, 1.9, i["lt"]), gap=lambda i: 2.5 + 4.5 * SS(HIP + 20, HIP - 300, Y(i)) + 7 * SS(1.4, 1.9, i["lt"]), thick=lambda i: 2.3 + 5 * SS(1.6, 1.85, i["lt"]), weight=0.9, bend=0.35, press=0.75, pins=waist(35, 58))),
    "shorts": dict(field=lambda: field_legs(HIP + 66, 0.86), split=12, hide=20, sim=dict(ease=lambda i: 1.0 + 0.09 * SS(HIP + 60, HIP - 40, Y(i)), gap=lambda i: 3 + 14 * SS(HIP + 40, HIP - 200, Y(i)), thick=2.6, weight=0.9, bend=0.25, pins=waist(40, 64))),
    "gloves": dict(field=lambda: np.where((C["arm"] > 1.4) & (C["is_arm"] > 0.5), (C["arm"] - 1.84) * 260, -200), split=9, hide=8, sim=dict(ease=1.0, gap=1.6, thick=1.6, weight=0.0, steps=25, smooth=2, bend=0.4, friction=0.95, final=1, hem=4)),
    "shaft": dict(field=lambda: np.minimum((C["leg"] - 1.42) * 410, 40 + 0 * C["leg"] + np.minimum(0, C["P"][:, 1] - C["j"]["LeftFoot"][1] + 45)), split=12, hide=14, sim=dict(ease=1.0, gap=6.0, thick=5.5, weight=0.0, steps=30, smooth=12, bend=0.4, friction=0.95, final=3)),
}


def rim(sh, xs, inner, deep=16.0):
    """Turns the edges inward so cloth has thickness. Returns new rows for all lists and triangles."""
    tri, inv = sh.tri, sh.inv
    we = inv[tri]
    e = np.concatenate([tri[:, [0, 1, 2]], tri[:, [1, 2, 0]], tri[:, [2, 0, 1]]])
    k = np.sort(inv[e[:, :2]], 1)
    _, i, c = np.unique(k, axis=0, return_inverse=True, return_counts=True)
    e = e[c[i.ravel()] == 1]
    return e


def finish(sh, xs, g):
    """Adds hems with thickness and collars. xs: sex -> positions per point."""
    W, uv = sh.W.tolil(), sh.uv
    base, fv = sh.W @ C["P"], sh.f
    pts = {s: [x] for s, x in xs.items()}
    rows, uvs, tris, attr = [np.arange(len(uv))], [uv], [sh.tri], [np.c_[base, fv, np.zeros(len(uv))]]
    e = rim(sh, xs, None)
    use = np.unique(e[:, :2])
    pos = np.full(len(uv), -1)
    pos[use] = np.arange(len(use))
    n = len(uv)
    # direction into the cloth, in space and in the texture
    into = np.zeros((len(uv), 1), int)
    into[e[:, 0], 0] = e[:, 2]
    into[e[:, 1], 0] = e[:, 2]
    iv = into[use, 0]
    lay = []
    loop_y = base[use, 1]
    neck = np.zeros(len(use), bool)
    if "collar" in g:
        neck = loop_y > jy("UpperArm" if "UpperArm" in C["j"] else "LeftUpperArm") + 5
        neck &= np.abs(base[use, 0]) < 110
    th = g.get("rim", 2.2)
    span = np.linalg.norm(base[iv] - base[use], axis=1)
    duv = (uv[iv] - uv[use]) / np.maximum(span, 1e-6)[:, None]
    LB = None
    out = {}
    levels = []
    if neck.any():
        h, clear = g["collar"]
        prof = g.get("prof", STAND)
        turned = prof is TURNED
        for q, off in prof:
            levels.append(("c", q * h, off))
    else:
        levels = []
    ring_uv, ring_x, ring_a = [], {s: [] for s in xs}, []
    N = max(len(levels), 2)
    for l in range(N):
        U = np.zeros((len(use), 2))
        A = np.c_[base[use], fv[use], np.zeros(len(use))]
        # plain hem: around the edge and up again inside
        q = [(0.6, -0.4 * th), (1.6, -th), (deep_of(g), -th)][min(l, 2)]
        U[:] = uv[use] + duv * q[0]
        A[:, 3], A[:, 4] = q[0], 1
        for s, x in xs.items():
            nr = sh.nrm[s][use]
            d = x[iv] - x[use]
            d -= nr * (d * nr).sum(1, keepdims=True)
            d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
            if l == 0:
                X = x[use] - d * 0.8 - nr * 0.45 * th
            else:
                X = x[use] + d * q[0]
                m_ = np.arange(len(x))[:: 1]
                _, ii = cKDTree(x).query(X, k=4)
                X = x[ii].mean(1) - sh.nrm[s][ii].mean(1) * th * 1.15
            if neck.any():
                hgt, off = levels[l][1], levels[l][2]
                if turned and l > 3:      # the turned part opens in front between its two points
                    hgt = h - (h - hgt) * SS(0, 13, np.abs(x[use][:, 0]) + 60 * (x[use][:, 2] < J[s]["Neck"][2]))[:, None]
                body_ = BODY[s]
                c0 = J[s]["Neck"] + [0, 0, 0]
                ax = J[s]["Head"] - J[s]["Neck"]
                ax /= np.linalg.norm(ax)
                upv = ax * 0.92 + [0, 0.25, -0.05]
                upv /= np.linalg.norm(upv)
                p = x[use] + upv * np.maximum(hgt, -14)
                rad = p - c0
                rad -= upv * (rad @ upv)[:, None]
                r = np.linalg.norm(rad, axis=1, keepdims=True)
                rad /= np.maximum(r, 1e-6)
                p -= rad * np.maximum(0, (r - 74) * 0.5) * np.clip(hgt / 40, 0, 1)
                dd, ii = NECKTREE[s].query(p, k=6)
                nn_ = NECKN[s][ii].mean(1)
                nn_ /= np.linalg.norm(nn_, axis=1, keepdims=True)
                hh = ((p[:, None] - NECKP[s][ii]) * NECKN[s][ii]).sum(2).mean(1)
                want = g["collar"][1] + off
                p += nn_ * np.maximum(0, want - hh)[:, None] + rad * (off if off < 0 else 0)
                X[neck] = p[neck]
            ring_x[s].append(X)
        if neck.any():
            run = np.cumsum([levels[0][1]] + [abs(levels[q][1] - levels[q - 1][1]) for q in range(1, N)])[l] if turned else (levels[l][1] if l < 5 else 2 * levels[4][1] - levels[l][1])
            U[neck] = (uv[use] - duv * run)[neck]
            A[neck, 3], A[neck, 4] = (max(0.0, 1.61 * h - run) if turned else levels[l][1]), 2 if l < 5 or turned else 3
        ring_uv.append(U)
        ring_a.append(A)
    if neck.any():      # calm collar rings
        be = np.stack([pos[e[:, 0]], pos[e[:, 1]]], 1)
        w_inv = np.unique(sh.inv[use], return_inverse=True)[1].ravel()
        m = w_inv.max() + 1
        LB = lap(m, np.unique(np.sort(w_inv[be], 1), axis=0))
        for s in xs:
            for l in range(N):
                y = np.zeros((m, 3)); y[w_inv] = ring_x[s][l]
                for _ in range(10 + 8 * (l > 0)):
                    y += 0.5 * (LB @ y - y)
                ring_x[s][l][neck] = y[w_inv][neck]
    for l in range(N):
        a0 = np.arange(len(use)) + n + (l - 1) * len(use) if l else use
        b0 = np.arange(len(use)) + n + l * len(use)
        i, j = pos[e[:, 0]], pos[e[:, 1]]
        t = np.concatenate([np.stack([a0[j], a0[i], b0[i]], 1), np.stack([a0[j], b0[i], b0[j]], 1)])
        tris.append(t)
        rows.append(use)
        uvs.append(ring_uv[l]); attr.append(ring_a[l])
        for s in xs:
            pts[s].append(ring_x[s][l])
    rows = np.concatenate(rows)
    return sh.W.tocsr()[rows], np.concatenate(uvs), np.concatenate(tris), np.concatenate(attr), {s: np.concatenate(p) for s, p in pts.items()}


deep_of = lambda g: g.get("deep", 16.0)
NECKP, NECKN, NECKTREE = {}, {}, {}
for _s, _P in BODY.items():
    _f = np.r_[F, FH]
    _u = np.unique(_f)
    _u = _u[_P[_u, 1] > J[_s]["LeftUpperArm"][1] - 40]
    NECKP[_s], NECKN[_s] = _P[_u], vertex_normals(_P, _f)[_u]
    NECKTREE[_s] = cKDTree(NECKP[_s])


def make(name):
    g = GARMENTS[name]
    field = g["field"]()
    sh = Sheet(*cut(field))
    sh.split(g["split"])
    sh.f = np.maximum(sh.W @ field, 0)
    xs, sh.nrm, folds = {}, {}, []
    for sex in ("male", "female"):
        x, nr, tri, border, info = simulate(sh, sex, g["sim"])
        xs[sex], sh.nrm[sex] = x[sh.inv], nr[sh.inv]
        e_, _ = edges_of(tri)
        L_, q_ = lap(len(x), e_), x.copy()
        for _ in range(30):
            q_ = q_ + 0.6 * (L_ @ q_ - q_)
        folds.append(((x - q_) * nr).sum(1)[sh.inv])
    W, uv, tri, attr, xs = finish(sh, xs, g)
    base = W @ C["P"]
    n = len(uv)
    w3, i3 = np.zeros((n, 3)), np.zeros((n, 3), int)
    W = W.tocsr(); W.eliminate_zeros()
    for i in range(n):
        a, b = W.indptr[i], W.indptr[i + 1]
        o = np.argsort(-W.data[a:b])[:3]
        w3[i, :len(o)], i3[i, :len(o)] = W.data[a:b][o], W.indices[a:b][o]
    w3 /= w3.sum(1, keepdims=True)
    arm, leg = (w3 * C["arm"][i3]).sum(1), (w3 * C["leg"][i3]).sum(1)
    isarm = (w3 * C["is_arm"][i3]).sum(1)
    # welded numbering over the finished mesh
    _, weld = np.unique(np.round(np.c_[xs["male"], xs["female"]], 2), axis=0, return_inverse=True)
    np.savez(WORK + "/cloth_%s.npz" % name, i3=i3, w3=w3, uv=uv, tri=tri, weld=weld.ravel(), attr=np.c_[attr, arm, leg, isarm, np.r_[(folds[0] + folds[1]) / 2, np.zeros(n - len(folds[0]))]], cover=(field > -14), hide=(field > np.where((C["P"][:, 1] > jy("LeftUpperArm") + 15) & (C["is_arm"] < 0.5), 3.0, 1.0) * g["hide"]), x_male=xs["male"], x_female=xs["female"],
             male=xs["male"] - (BODY["male"][i3] * w3[..., None]).sum(1), female=xs["female"] - (BODY["female"][i3] * w3[..., None]).sum(1))
    print(name, "points", n, "triangles", len(tri), flush=True)


if __name__ == "__main__":
    for n in (sys.argv[1:] or list(GARMENTS)):
        make(n)

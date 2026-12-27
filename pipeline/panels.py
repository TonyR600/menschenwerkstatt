"""Cuts a finished garment into pattern pieces like a tailor does (front, back, sleeves, legs) and lays them flat without
stretching, so that seams and weave have the same size everywhere. LSCM start, then as-rigid-as-possible refinement."""
import numpy as np
import scipy.sparse as sp
from scipy.sparse.linalg import splu, lsqr
from scipy.sparse.csgraph import connected_components
from scipy.optimize import minimize


def armhole(C):
    """Plane where the sleeve is set in: (normal, offset) for the left side, use |x|. Positive on the arm."""
    P, a, j = C["P"], C["is_arm"], C["j"]["LeftUpperArm"]
    m = (np.abs(np.abs(P[:, 0]) - j[0]) < 90) & (P[:, 1] > j[1] - 170) & (P[:, 1] < j[1] + 90) & (C["arm"] < 0.7)
    q = np.c_[np.abs(P[m, 0]), P[m, 1], P[m, 2]] - j
    y = np.where(a[m] > 0.5, 1.0, -1.0)

    def cost(v):
        n = np.array([np.cos(v[0]) * np.cos(v[1]), np.sin(v[0]), np.sin(v[1])])
        return np.log1p(np.exp(-y * (q @ n + v[2]) / 8.0)).mean() + 0.3 * v[1] ** 2
    v = minimize(cost, [-0.4, 0.0, 0.0], method="Nelder-Mead").x
    n = np.array([np.cos(v[0]) * np.cos(v[1]), np.sin(v[0]), np.sin(v[1])])
    n /= np.linalg.norm(n)
    return n, v[2] - n @ j


def side_line(C, y, kind, x=None):
    j = C["j"]
    if kind == "legs":
        hip = j["LeftUpperLeg"][1]
        return np.interp(y, [j["LeftFoot"][1], j["LeftLowerLeg"][1], hip, hip + 70], [j["LeftFoot"][2] - 6, j["LeftLowerLeg"][2] - 8, j["LeftUpperLeg"][2] - 14, j["LeftUpperLeg"][2] - 14])
    if kind == "arm":
        a = [j["LeftUpperArm"], j["LeftLowerArm"], j["LeftHand"]]
        return np.interp(np.abs(x), [q[0] for q in a], [a[0][2] - 4, a[1][2] - 2, a[2][2]])
    return np.full(len(y), j["Chest"][2] - 8)


def label(C, rest, tri, name):
    c = rest[tri].mean(1)
    if name in ("trousers", "jeans", "chinos", "shorts", "shaft"):
        return (c[:, 2] > side_line(C, c[:, 1], "legs")) * 1 + (c[:, 0] > 0) * 2
    if name == "briefs":
        return (c[:, 2] > side_line(C, c[:, 1], "legs")) * 1
    n, o = armhole(C)
    arm = np.c_[np.abs(c[:, 0]), c[:, 1], c[:, 2]] @ n + o > 0
    front = c[:, 2] > np.where(arm, side_line(C, c[:, 1], "arm", c[:, 0]), side_line(C, c[:, 1], "trunk"))
    top = (c[:, 1] > C["j"]["LeftUpperArm"][1] + 10) & ~arm
    front = np.where(top, c[:, 2] > C["j"]["LeftUpperArm"][2] - 4, front)
    l = front * 1 + arm * 2 + (arm & (c[:, 0] > 0)) * 2
    if name in ("jacket", "blouson", "vest", "shirt"):
        l = np.where(~arm & front & (c[:, 0] > 0), 7, l)
    return l


def clean(l, tri, weld):
    """Tiny islands go to the neighbour they share most edges with; every connected piece becomes its own label."""
    w = weld[tri]
    e = np.concatenate([w[:, [0, 1]], w[:, [1, 2]], w[:, [2, 0]]])
    f = np.tile(np.arange(len(tri)), 3)
    k = np.sort(e, 1)
    o = np.lexsort((k[:, 1], k[:, 0]))
    same = (k[o[1:]] == k[o[:-1]]).all(1)
    a, b = f[o[:-1]][same], f[o[1:]][same]
    for _ in range(20):
        s = l[a] == l[b]
        n, comp = connected_components(sp.coo_matrix((np.ones(s.sum()), (a[s], b[s])), (len(tri),) * 2), False)
        size = np.bincount(comp)
        small = np.where(size < 0.02 * len(tri))[0]
        if not len(small):
            break
        c = small[np.argmin(size[small])]
        m = (comp[a] == c) != (comp[b] == c)
        near = np.where(comp[a[m]] == c, l[b[m]], l[a[m]])
        if not len(near):
            break
        l = np.where(comp == c, np.bincount(near).argmax(), l)
    return comp


def flatten(x, t):
    """x points, t triangles of one piece -> 2D in the unit of x."""
    n = len(x)
    a, b, c = x[t[:, 0]], x[t[:, 1]], x[t[:, 2]]
    e1 = b - a
    l1 = np.maximum(np.linalg.norm(e1, axis=1), 1e-4)
    e1 = e1 / l1[:, None]
    nn = np.cross(e1, c - a)
    area = np.maximum(np.linalg.norm(nn, axis=1), 1e-3)
    e2 = np.cross(nn / area[:, None], e1)
    area = area * l1
    P = np.zeros((len(t), 3, 2))                      # every triangle flat on its own
    P[:, 1, 0] = l1
    P[:, 2, 0] = ((c - a) * e1).sum(1)
    P[:, 2, 1] = np.maximum(np.abs(((c - a) * e2).sum(1)), 1e-4)
    # LSCM as sparse least squares in complex numbers, two points pinned
    z = P[..., 0] + 1j * P[..., 1]
    s = 1 / np.sqrt(np.maximum(area, 1e-3))
    W = np.stack([z[:, 2] - z[:, 1], z[:, 0] - z[:, 2], z[:, 1] - z[:, 0]], 1) * s[:, None]
    r = np.repeat(np.arange(len(t)), 3)
    A = sp.csr_matrix((W.ravel(), (r, t.ravel())), (len(t), n))
    p = np.argmin(x[:, 1]); q = np.argmax(np.linalg.norm(x - x[p], axis=1))
    free = np.setdiff1d(np.arange(n), [p, q])
    pin = np.array([0, np.linalg.norm(x[p] - x[q])], complex)
    Af = A[:, free]
    H = (Af.conj().T @ Af + 1e-9 * sp.eye(len(free))).tocsc()
    u = np.zeros(n, complex)
    u[[p, q]] = pin
    u[free] = splu(H).solve(-(Af.conj().T @ (A[:, [p, q]] @ pin)))
    U = np.c_[u.real, u.imag]
    # as rigid as possible
    cot = np.zeros((len(t), 3))
    for k in range(3):
        v1, v2 = P[:, (k + 1) % 3] - P[:, k], P[:, (k + 2) % 3] - P[:, k]
        cr = v1[:, 0] * v2[:, 1] - v1[:, 1] * v2[:, 0]
        cot[:, k] = np.clip((v1 * v2).sum(1) / np.maximum(np.abs(cr), 1e-6), 0.05, 20)
    L = sp.csr_matrix((n, n))
    for k in range(3):
        i, j_ = t[:, (k + 1) % 3], t[:, (k + 2) % 3]
        w = cot[:, k]
        L = L + sp.csr_matrix((np.r_[w, w, -w, -w], (np.r_[i, j_, i, j_], np.r_[i, j_, j_, i])), (n, n))
    lu = splu((L + 1e-7 * sp.eye(n)).tocsc())
    for it in range(60):
        S = np.zeros((len(t), 2, 2))
        for k in range(3):
            i, j_ = (k + 1) % 3, (k + 2) % 3
            S += cot[:, k][:, None, None] * np.einsum("ni,nj->nij", U[t[:, i]] - U[t[:, j_]], P[:, i] - P[:, j_])
        th = np.arctan2(S[:, 1, 0] - S[:, 0, 1], S[:, 0, 0] + S[:, 1, 1])
        R = np.stack([np.stack([np.cos(th), -np.sin(th)], 1), np.stack([np.sin(th), np.cos(th)], 1)], 1)
        B = np.zeros((n, 2))
        for k in range(3):
            i, j_ = (k + 1) % 3, (k + 2) % 3
            d = np.einsum("nij,nj->ni", R, P[:, i] - P[:, j_]) * cot[:, k][:, None]
            np.add.at(B, t[:, i], d)
            np.add.at(B, t[:, j_], -d)
        U = lu.solve(B)
    v1, v2 = U[t[:, 1]] - U[t[:, 0]], U[t[:, 2]] - U[t[:, 0]]
    det = v1[:, 0] * v2[:, 1] - v1[:, 1] * v2[:, 0]
    return U, det / area


def pack(boxes, margin):
    """Shelves; returns places and the side of the square."""
    o = sorted(range(len(boxes)), key=lambda i: -boxes[i][1])
    lo, hi = max(max(b) for b in boxes) * 0.5, sum(max(b) for b in boxes) * 2 + 1
    for _ in range(40):
        s = (lo + hi) / 2
        m = margin * s
        at, x, y, h, ok = {}, m, m, 0, True
        for i in o:
            w_, h_ = boxes[i]
            if x + w_ + m > s:
                x, y, h = m, y + h + m, 0
            at[i] = (x, y)
            if x + w_ + m > s or y + h_ + m > s:
                ok = False
                break
            x += w_ + m
            h = max(h, h_)
        if ok:
            hi, best = s, (at, s)
        else:
            lo = s
    return best


def calm(z):
    """The simulation leaves small sideways jitter; seams and stripes would wobble. Folds (along the normal) stay."""
    tri, weld = z["tri"], z["weld"]
    m = weld.max() + 1
    first = np.unique(weld, return_index=True)[1]
    t = weld[tri]
    part = z["attr"][first, 4]
    e = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)
    e = e[e[:, 0] != e[:, 1]]
    A = sp.csr_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (m, m))
    in_ = sp.diags((part < 0.5).astype(float))
    A0 = in_ @ A @ in_
    L0 = sp.diags(1 / np.maximum(np.asarray(A0.sum(1)).ravel(), 1)) @ A0
    L = sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    rest = z["attr"][first, :3]
    for s in ("male", "female"):
        x = z["x_" + s][first].astype(float)
        total = np.zeros_like(x)
        for _ in range(3):
            n = np.zeros((m, 3))
            f = np.cross(x[t[:, 1]] - x[t[:, 0]], x[t[:, 2]] - x[t[:, 0]])
            for k in range(3):
                np.add.at(n, t[:, k], f)
            n = n + 2 * (L @ n)
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
            u = x - rest
            q = u.copy()
            for _ in range(24):
                q += 0.6 * np.where((part < 0.5)[:, None], L0 @ q - q, 0)
            d = q - u
            d -= n * (d * n).sum(1, keepdims=True)
            d[part > 0.5] = 0
            for _ in range(30):                # the hem goes along
                d = np.where((part < 0.5)[:, None], d, L @ d)
            x += d
            total += d
        far = np.linalg.norm(total, axis=1, keepdims=True)
        lim = 9 * np.tanh(far / 9)
        total *= lim / np.maximum(far, 1e-9)
        z["x_" + s] = z["x_" + s] + total[weld]
        z[s] = z[s] + total[weld]
        print("   calmed %s: %.1f mm mean, %.1f mm most" % (s, np.linalg.norm(total, axis=1).mean(), np.linalg.norm(total, axis=1).max()))
    return z


def closest(p, a, b, c):
    """Closest point on triangles, as barycentric weights (all arrays n x 3)."""
    ab, ac, ap = b - a, c - a, p - a
    dot = lambda u, v: (u * v).sum(-1)
    d1, d2, d3, d4, d5 = dot(ab, ab), dot(ab, ac), dot(ac, ac), dot(ap, ab), dot(ap, ac)
    den = np.maximum(d1 * d3 - d2 * d2, 1e-9)
    v, w = (d3 * d4 - d2 * d5) / den, (d1 * d5 - d2 * d4) / den
    best = np.stack([1 - v - w, v, w], -1)
    bad = (best < 0).any(-1)
    # edges
    tb, tc = np.clip(d4 / np.maximum(d1, 1e-9), 0, 1), np.clip(d5 / np.maximum(d3, 1e-9), 0, 1)
    bc = c - b
    tbc = np.clip(dot(p - b, bc) / np.maximum(dot(bc, bc), 1e-9), 0, 1)
    z = np.zeros_like(tb)
    cand = np.stack([np.stack([1 - tb, tb, z], -1), np.stack([1 - tc, z, tc], -1), np.stack([z, 1 - tbc, tbc], -1)])
    q = cand[..., :1] * a + cand[..., 1:2] * b + cand[..., 2:] * c
    k = ((q - p) ** 2).sum(-1).argmin(0)
    e = np.take_along_axis(cand, k[None, ..., None], 0)[0]
    return np.where(bad[..., None], e, best)


def bind(z, C, BODY, F):
    """Cloth sags in the simulation. Every point is hung on the skin it really lies over now, not where it was cut."""
    from scipy.spatial import cKDTree
    x = {s: z["x_" + s] for s in ("male", "female")}
    X, P = (x["male"] + x["female"]) / 2, (BODY["male"] + BODY["female"]) / 2
    rest = z["attr"][:, :3]
    A, B, D = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
    mid = (A + B + D) / 3
    n, o = armhole(C)
    side = lambda q: np.where(np.c_[np.abs(q[:, 0]), q[:, 1], q[:, 2]] @ n + o > 0, 3, np.where(q[:, 1] < C["j"]["LeftUpperLeg"][1] - 60, 1, 0)) * np.where(q[:, 0] > 0, 1, -1)
    part_f, part_x = side(mid), side(rest)
    _, near = cKDTree(mid).query(X, k=48)
    f = F[near]                                            # n, 48, 3
    w = closest(np.repeat(X[:, None], 48, 1), P[f[..., 0]], P[f[..., 1]], P[f[..., 2]])
    q = (P[f] * w[..., None]).sum(2)
    cost = np.linalg.norm(q - X[:, None], axis=2)
    cost += np.maximum(np.linalg.norm(q - rest[:, None], axis=2) - 70, 0) * 2          # not a different body part
    pf = part_f[near]
    cost += 60 * ((np.abs(pf) != np.abs(part_x)[:, None]) & (np.abs(pf) + np.abs(part_x)[:, None] >= 3))
    cost += 60 * ((np.sign(pf) != np.sign(part_x)[:, None]) & (np.abs(part_x)[:, None] >= 1) & (np.abs(q[..., 0]) > 4))
    k = cost.argmin(1)
    r = np.arange(len(X))
    z["i3"], z["w3"] = f[r, k], w[r, k]
    for s in x:
        z[s] = x[s] - (BODY[s][z["i3"]] * z["w3"][..., None]).sum(1)
    d = np.linalg.norm((z["male"] + z["female"]) / 2, axis=1)
    print("   bound: distance to the skin %.1f mm middle, %.1f mm most" % (np.median(d), d.max()))
    return z


def covered(z, BODY, F):
    """Which skin points lie under the worn garment (hide: well inside, cover: up to its hem)."""
    from scipy.spatial import cKDTree
    P = (BODY["male"] + BODY["female"]) / 2
    X = (z["x_male"] + z["x_female"]) / 2
    n = np.zeros_like(P)
    f = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    for k in range(3):
        np.add.at(n, F[:, k], f)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    if (n[F[:, 0]] * (P[F].mean(1) - [0, 1000, 0]) * [1, 0, 1]).sum() < 0:
        n = -n
    skin = np.unique(F)
    use = z["attr"][:, 4] < 0.5
    Y, fv = X[use], z["attr"][use, 3]
    d, i = cKDTree(Y).query(P[skin], k=24)
    v = Y[i] - P[skin][:, None]
    h = (v * n[skin][:, None]).sum(2)
    t = np.linalg.norm(v - h[..., None] * n[skin][:, None], axis=2)
    ok = np.where((h > -6) & (h < 80), t, 1e3)
    k = ok.argmin(1)
    r = np.arange(len(skin))
    inside, edge, high = ok[r, k] < 13, fv[i[r, k]], np.maximum(h[r, k], 0)
    # close small gaps
    back = np.full(len(P), -1); back[skin] = r
    e = back[np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0)]
    A = sp.csr_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(skin),) * 2)
    m = inside.astype(float)
    for _ in range(3):
        m = np.maximum(m, (A @ m > 0) * 1.0)
    for _ in range(3):
        m = np.minimum(m, (A @ (1 - m) == 0) * 1.0)
    m = m > 0.5
    deg = np.maximum(A @ inside.astype(float), 1)
    edge = np.where(inside, edge, (A @ (inside * edge)) / deg)
    high = np.where(inside, high, (A @ (inside * high)) / deg)
    inside |= m
    # seen from above one can look in between cloth and skin
    hide, cover = np.zeros(len(P), bool), np.zeros(len(P), bool)
    hide[skin[inside & (edge > 9 + 1.6 * high)]] = True
    cover[skin[inside]] = True
    print("   hidden skin points: %d before, %d now; covered %d / %d" % (z["hide"].sum(), hide.sum(), z["cover"].sum(), cover.sum()))
    z["hide"], z["cover"] = hide, cover
    return z


def hem_distance(z):
    """Distance to the nearest hem along the cloth, in mm, measured on the pattern (folds do not disturb it)."""
    from scipy.spatial import cKDTree
    x, tri, part = z["attr"][:, :3], z["tri"], z["attr"][:, 4]
    mix = part[tri].min(1) < 0.5
    mix &= part[tri].max(1) > 0.5
    e = np.concatenate([tri[mix][:, [0, 1]], tri[mix][:, [1, 2]], tri[mix][:, [2, 0]]])
    e = e[(part[e] < 0.5).all(1)]
    if not len(e):
        return z
    q = np.concatenate([x[e[:, 0]] * (1 - k) + x[e[:, 1]] * k for k in np.linspace(0, 1, 9)])
    d, _ = cKDTree(q).query(x)
    z["attr"][:, 3] = np.where(part < 0.5, d, z["attr"][:, 3])
    return z


def cut(z, C, name):
    """npz of a garment -> new lists with points doubled along the seams, uv in 0..1, size of the picture in mm."""
    from s08_cloth import BODY, F
    z = bind(calm({k: z[k] for k in z}), C, BODY, F)
    z = hem_distance(z)
    z = covered(z, BODY, F)
    rest = z["attr"][:, :3]
    tri, weld = z["tri"], z["weld"]
    x = (z["x_male"] + z["x_female"]) / 2
    comp = clean(label(C, rest, tri, name).astype(int), tri, weld)
    key = weld[tri].ravel().astype(np.int64) * 1000 + np.repeat(comp, 3)
    _, first, inv = np.unique(key, return_index=True, return_inverse=True)
    old = tri.ravel()[first]
    t = inv.reshape(-1, 3)
    pieces = []
    for c in range(comp.max() + 1):
        ti = t[comp == c]
        u, k = np.unique(ti, return_inverse=True)
        U, d = flatten(x[old[u]], k.reshape(-1, 3))
        # upright: the way down the body is down in the picture
        r = rest[old[u]]
        arm = np.abs(r[:, 0]).mean() > C["j"]["LeftUpperArm"][0] + 30 and name not in ("trousers", "jeans", "chinos", "shorts", "shaft")
        down = (C["j"]["LeftHand"] - C["j"]["LeftUpperArm"]) * [np.sign(r[:, 0].mean()), 1, 1] if arm else np.array([0, -1.0, 0])
        g = np.linalg.lstsq(np.c_[U, np.ones(len(U))], r @ (down / np.linalg.norm(down)), rcond=None)[0][:2]
        g /= np.linalg.norm(g)
        U = np.c_[U @ [g[1], -g[0]], U @ g]
        U -= U.min(0)
        pieces.append((u, U))
        print("   piece %d: %d triangles, %.0f x %.0f mm, stretch %.2f..%.2f, flipped %d" % (c, len(ti), *U.max(0), *np.percentile(d, [2, 98]), (d < 0).sum()))
    at, s = pack([p[1].max(0) for p in pieces], 0.006)
    uv = np.zeros((len(old), 2))
    for i, (u, U) in enumerate(pieces):
        uv[u] = (U + at[i]) / s
    n = len(z["uv"])
    o = {k: v[old] if len(v) == n and k not in ("tri", "hide", "cover") else v for k, v in z.items()}
    o["uv"], o["tri"], o["metres"] = uv, t, s / 1000
    n_, o_ = armhole(C)
    if name not in ("trousers", "jeans", "chinos", "shorts", "shaft", "briefs"):
        r = o["attr"][:, :3]
        o["attr"][:, 7] = 0.5 + (np.c_[np.abs(r[:, 0]), r[:, 1], r[:, 2]] @ n_ + o_) / 40.0
    return o


if __name__ == "__main__":
    import sys
    from s08_cloth import C, WORK, GARMENTS
    for name in sys.argv[1:] or [g for g in GARMENTS if g not in ("gloves", "bra")]:
        print(name, flush=True)
        o = cut(np.load(WORK + "/cloth_%s.npz" % name), C, name)
        np.savez(WORK + "/cloth_%s_cut.npz" % name, **o)
        print("  points", len(o["uv"]), "metres", round(o["metres"], 2), flush=True)

"""Step 2: bring the MakeHuman head onto the ICT head (non-rigid registration).

Result: for every ICT head vertex the matching point on the MakeHuman surface (triangle + barycentric),
and the other way round. Everything later (sliders, skins, clothes) crosses between the meshes through this.
"""
from common import *
from scipy.spatial import cKDTree
import scipy.sparse as sp
import scipy.sparse.linalg as sl

FS, SS = 16 / 1400, 26 / 1400  # pixel sizes of the front and side pictures the landmarks were picked in
# front view, half face: (MakeHuman px, py), (ICT px, py)
FRONT = {"canthus_in": ((840, 597), (858, 410)), "canthus_out": ((1064, 574), (1093, 400)), "lid_up": ((960, 540), (985, 347)),
         "lid_low": ((955, 608), (985, 438)), "alar": ((853, 905), (863, 715)), "mouth_corner": ((893, 1158), (915, 1006)),
         "lid_up_in": ((895, 560), (915, 372)), "lid_up_out": ((1025, 550), (1050, 368)),
         "cupid": ((742, 1056), (738, 903)), "brow_mid": ((960, 430), (985, 235)), "cheek": ((1000, 760), (1040, 610)),
         "alar_base": ((835, 950), (835, 780))}
# side view, midline
MID = {"nasion": ((207, 660), (181, 535)), "tip": ((110, 850), (50, 740)), "subnasale": ((163, 925), (133, 812)),
       "lip_up": ((144, 985), (117, 895)), "lip_low": ((165, 1050), (130, 965)), "labiomental": ((207, 1125), (165, 1035)),
       "pogonion": ((205, 1180), (161, 1090)), "menton": ((280, 1250), (232, 1182)), "throat": ((505, 1288), (435, 1222)),
       "glabella": ((195, 565), (176, 440)), "forehead": ((235, 400), (210, 270)), "vertex": ((700, 98), (745, -27)),
       "back": ((1228, 500), (1221, 450)), "nape": ((1043, 1100), (1060, 1000))}
EAR = {"ear_top": ((735, 643), (770, 560)), "ear_lobe": ((690, 922), (680, 862)), "ear_back": ((816, 745), (842, 680)),
       "tragus": ((690, 800), (700, 705)), "lobe_front": ((655, 915), (645, 845)), "helix_front": ((692, 700), (717, 620)),
       "ear_back_up": ((790, 680), (822, 600)), "ear_back_low": ((775, 860), (800, 790))}


def pick(v, n, kind, px, cy, cz):
    if kind == "front":
        q = np.array([(px[0] - 700) * FS, cy[0] - (px[1] - 700) * FS])
        d = np.hypot(v[:, 0] - q[0], v[:, 1] - q[1])
        ok = n[:, 2] > 0.0
        ok &= v[:, 2] > 3
        d = np.where(ok, d, 99)
        near = np.where(d < d.min() + 0.12)[0]
        return near[np.argmax(v[near, 2])]
    q = np.array([cz - (px[0] - 700) * SS, cy[1] - (px[1] - 700) * SS])
    d = np.hypot(v[:, 2] - q[0], v[:, 1] - q[1])
    if kind == "mid":
        d = np.where((abs(v[:, 0]) < 0.02), d, 99)
        return int(np.argmin(d))
    d = np.where((v[:, 0] > 5.5), d, 99)
    near = np.where(d < d.min() + 0.15)[0]
    return near[np.argmax(v[near, 0])]


def closest_on_mesh(p, v, t, tn, k=24, pn=None, cosmin=-2.0):
    """Closest point on triangles (candidates from nearest centroids). Returns point, tri index, barycentrics, distance."""
    c = v[t].mean(1)
    _, cand = cKDTree(c).query(p, k=k)
    a, b, d = v[t[cand, 0]], v[t[cand, 1]], v[t[cand, 2]]
    q, bary = closest_tri(p[:, None], a, b, d)
    dist = np.linalg.norm(q - p[:, None], axis=2)
    if pn is not None:
        dist = dist + np.where((tn[cand] * pn[:, None]).sum(2) < cosmin, 1e3, 0)
    j = dist.argmin(1)
    r = np.arange(len(p))
    return q[r, j], cand[r, j], bary[r, j], dist[r, j]


def closest_tri(p, a, b, c):
    ab, ac = b - a, c - a
    n = np.cross(ab, ac)
    nn = np.maximum((n * n).sum(-1, keepdims=True), 1e-18)
    w = p - a
    g = (np.cross(ab, w) * n).sum(-1, keepdims=True) / nn
    be = (np.cross(w, ac) * n).sum(-1, keepdims=True) / nn
    al = 1 - g - be
    inside = (al >= 0) & (be >= 0) & (g >= 0)
    best = al * a + be * b + g * c
    bary = np.concatenate([al, be, g], -1)
    bd = np.where(inside[..., 0], ((best - p) ** 2).sum(-1), np.inf)
    for i, (u, vv) in enumerate(((a, b), (b, c), (c, a))):
        e = vv - u
        s = np.clip(((p - u) * e).sum(-1, keepdims=True) / np.maximum((e * e).sum(-1, keepdims=True), 1e-18), 0, 1)
        q = u + s * e
        d = ((q - p) ** 2).sum(-1)
        m = ~inside[..., 0] & (d < bd)
        z = np.zeros_like(bary)
        z[..., i] = 1 - s[..., 0]
        z[..., (i + 1) % 3] = s[..., 0]
        bary = np.where(m[..., None], z, bary)
        best = np.where(m[..., None], q, best)
        bd = np.where(m, d, bd)
    return best, bary


def similarity(a, b):
    ca, cb = a.mean(0), b.mean(0)
    u, s, vt = np.linalg.svd((b - cb).T @ (a - ca))
    d = np.diag([1, 1, np.sign(np.linalg.det(u @ vt))])
    r = u @ d @ vt
    k = (s * np.diag(d)).sum() / ((a - ca) ** 2).sum()
    return k, r, cb - k * r @ ca


def rbf_warp(src, dst, p, smooth=0.0):
    f = lambda x, y: np.linalg.norm(x[:, None] - y[None], axis=2)
    n = len(src)
    P = np.c_[np.ones(n), src]
    A = np.block([[f(src, src) + smooth * np.eye(n), P], [P.T, np.zeros((4, 4))]])
    w = np.linalg.solve(A, np.r_[dst, np.zeros((4, 3))])
    return f(p, src) @ w[:n] + np.c_[np.ones(len(p)), p] @ w[n:]


def main():
    ict, mh = np.load(WORK + "/ict.npz"), np.load(WORK + "/mh.npz")
    tv = mh_mean(mh["v"]) * 10
    np.save(WORK + "/mh_mean.npy", tv)
    body = mh["group"] == "body"
    mf, _ = triangulate([[i for i in p if i >= 0] for p in mh["f"][body]])
    iv = ict["v"]
    skin = np.arange(len(ict["f"])) < 11144  # face, head and neck
    itri, _ = triangulate([[i for i in p if i >= 0] for p in ict["f"][skin]])
    mn, inn = vertex_normals(tv, mf), vertex_normals(iv, itri)
    pairs = []
    for kind, D in (("front", FRONT), ("mid", MID), ("ear", EAR)):
        for name, (a, b) in D.items():
            i = pick(tv, mn, kind, a, (72, 73), 5)
            j = pick(iv, np.where(np.isfinite(inn), inn, 0), kind, b, (0, 1), 1)
            pairs.append((i, j, name, kind != "mid"))
    # mirror
    mt, it = cKDTree(tv), cKDTree(iv[:11248])
    allp = []
    for i, j, name, two in pairs:
        allp.append((i, j))
        if two:
            di, i2 = mt.query(tv[i] * [-1, 1, 1])
            dj, j2 = it.query(iv[j] * [-1, 1, 1])
            assert di < 0.05 and dj < 0.4, (name, di, dj)
            allp.append((i2, j2))
        print("%-13s MH %6d %s  ICT %6d %s" % (name, i, tv[i].round(2), j, iv[j].round(2)))
    L = np.array(allp)
    k, r, t = similarity(tv[L[:, 0]], iv[L[:, 1]])
    print("similarity scale", k)
    head = tv[:, 1] > 50  # head, neck, shoulders
    used = np.unique(mf)
    use = np.zeros(len(tv), bool)
    use[used] = True
    use &= head
    x0 = (k * (r @ tv.T)).T + t
    np.savez(WORK + "/sim.npz", k=k, r=r, t=t)
    x = rbf_warp(x0[L[:, 0]], iv[L[:, 1]], x0, 0.02)
    # inner surfaces (mouth, eye sockets, nostrils) have no partner: found by looking outwards
    idx = np.where(use)[0]
    loc = -np.ones(len(tv), int)
    loc[idx] = np.arange(len(idx))
    ft = mf[(use[mf]).all(1)]
    e = np.unique(np.sort(np.r_[ft[:, [0, 1]], ft[:, [1, 2]], ft[:, [2, 0]]], 1), axis=0)
    E = loc[e]
    n = len(idx)
    G = sp.csr_matrix((np.r_[np.ones(len(E)), -np.ones(len(E))], (np.r_[np.arange(len(E))] .tolist() + np.arange(len(E)).tolist(), np.r_[E[:, 0], E[:, 1]])), (len(E), n))
    el = np.linalg.norm(x0[e[:, 0]] - x0[e[:, 1]], axis=1)
    WG = sp.diags(1 / np.maximum(el, 0.05))
    Lap = (G.T @ WG @ G)
    deg = sp.diags(1 / np.maximum(Lap.diagonal(), 1e-9))
    B = deg @ Lap  # umbrella operator
    itn = np.cross(iv[itri[:, 1]] - iv[itri[:, 0]], iv[itri[:, 2]] - iv[itri[:, 0]])
    itn /= np.linalg.norm(itn, axis=1, keepdims=True)
    be = boundary_vertices(itri)
    op = openness(tv, mn, ft)[idx]
    outer = op > 0.16
    print('outer share %.2f' % outer.mean())
    x = x[idx]
    x_init = x.copy()
    lm = loc[L[:, 0]]
    for step in range(26):
        w = step / 25
        alpha = 60 * (1 - w) ** 3 + 0.6   # stiffness of the whole displacement field, not of the step
        full = np.zeros_like(tv)
        full[idx] = x
        nn = vertex_normals(full, ft)[idx]
        q, tr, ba, dist = closest_on_mesh(x, iv, itri, itn, 32, nn, 0.55 if w > 0.3 else 0.3)
        good = dist < (3.0 - 2.3 * w)
        on_b = be[itri[tr]].any(1) & (ba.min(1) < 1e-6)
        good &= ~on_b & outer
        wd = good.astype(float)
        tnn = itn[tr]
        # point to plane plus a little point to point
        lam = np.zeros(n)
        lam[lm] = 6 * (1 - 0.8 * w)
        H = 0.12 * sp.diags(wd) + sp.diags(lam) + alpha * (B.T @ B)
        A = sp.block_diag([H, H, H]).tolil()
        rows = []
        N = sp.hstack([sp.diags(wd * tnn[:, c]) for c in range(3)])
        A = sp.csc_matrix(A) + sp.csc_matrix(N.T @ N)
        tgt = np.zeros((n, 3))
        tgt[lm] += (iv[L[:, 1]] - x[lm]) * lam[lm][:, None]
        tgt += 0.12 * wd[:, None] * (q - x)
        rhs = tgt.T.ravel() + N.T @ (wd * ((q - x) * tnn).sum(1))
        old = x - x_init
        rhs -= (alpha * (B.T @ (B @ old))).T.ravel()
        d = sl.spsolve(A, rhs).reshape(3, n).T
        x = x + d
        if step % 5 == 0 or step == 25:
            print(step, "matched %.2f" % good.mean(), "mean dist %.3f" % dist[good].mean(), "step %.3f" % np.abs(d).max())
    out = x0.copy()
    out[idx] = x
    np.savez(WORK + "/reg.npz", mh_on_ict=out, use=use, tri=ft, lm=L, matched=good, idx=idx, openness=op)
    np.savez(WORK + "/t4.npz", v0=out, f0=ft, w0=0.01, c0=(.75, .55, .45), v1=iv + [25, 0, 0], f1=itri, v2=out + [50, 0, 0], f2=ft, c2=(.9, .3, .2), v3=iv + [50, 0, 0], f3=itri, c3=(.3, .5, .9))


def openness(v, n, t, dirs=48, cell=0.12):
    """Share of the outer hemisphere a vertex can see. Near 0 inside mouth, nostrils and eye sockets.
    Works with depth pictures of a dense point sampling from many directions."""
    rng = np.random.default_rng(1)
    d = rng.normal(size=(dirs, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1) / 2
    k = rng.choice(len(t), 900000, p=area / area.sum())
    b = rng.dirichlet((1, 1, 1), len(k))
    pts = (v[t[k]] * b[..., None]).sum(1)
    seen, total = np.zeros(len(v)), np.full(len(v), 1e-9)
    for w in d:
        a = np.cross(w, [0.3, 0.9, 0.31])
        a /= np.linalg.norm(a)
        c = np.cross(w, a)
        lo = np.array([(pts @ a).min(), (pts @ c).min()]) - 1
        m = 2000
        key = lambda p: np.clip(((p @ a - lo[0]) / cell).astype(int), 0, m - 1) * m + np.clip(((p @ c - lo[1]) / cell).astype(int), 0, m - 1)
        z = np.full(m * m, -1e9)
        np.maximum.at(z, key(pts), pts @ w)
        use = (n @ w) > 0.2
        total[use] += 1
        q = v[use]
        slack = 0.15 + cell * 1.5 * np.sqrt(1 / (n[use] @ w) ** 2 - 1)
        seen[use] += (q @ w) > z[key(q)] - slack
    return seen / total


def boundary_vertices(t):
    e = np.sort(np.r_[t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]], 1)
    u, c = np.unique(e, axis=0, return_counts=True)
    b = np.zeros(t.max() + 1, bool)
    b[u[c == 1]] = True
    return b


def mh_mean(v):
    v = v.copy()
    for s in ("female", "male"):
        for e in ("african", "asian", "caucasian"):
            a, d = read_target(MH + f"/targets/macrodetails/{e}-{s}-young.target")
            v[a] += d / 6
        a, d = read_target(MH + f"/targets/macrodetails/universal-{s}-young-averagemuscle-averageweight.target")
        v[a] += d / 2
    return v


if __name__ == "__main__":
    main()

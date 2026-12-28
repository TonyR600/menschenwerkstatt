"""Step 4b: skin weights of the shoulder from a soft body with bones in it.

The weights of the base body come from MakeHuman; with raised arms they pull chest and flank along like a wing. Here the
shoulder is filled with a lattice of soft tetrahedra around rib cage, collar bone, shoulder blade and upper arm bone. The
bones take the places the skeleton of the program gives them for a list of arm positions, the flesh finds its rest
(as rigid as possible, volume kept), and the weights of the skin points are fitted to where the skin comes out.

python s04b_shoulder.py solve <m|w>    -> $WORK/soft_<m|w>.npz     (needs shoulder_<m|w>.json from tools/arm_positions.gd)
python s04b_shoulder.py fit            -> app/data/body.mwd, weights only
"""
import json
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import scipy.sparse as sp
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from common import WORK

H = 0.0095


def load(who):
    d = json.load(open(WORK + "/shoulder_%s.json" % who))
    p = np.array(d["points"]).reshape(-1, 3)
    return p, {k: np.array(v) for k, v in d["joints"].items()}, d["poses"], d["head"]


def cage():
    z = np.load(WORK + "/mh.npz", allow_pickle=True)
    f = z["f"][z["group"] == "body"]
    t = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
    return t[(t >= 0).all(1)]


def inside(g, v, t):
    """Lattice points inside a closed skin: crossings of a line along z. g = (x, y, z) axes."""
    X, Y, Z = g
    o = np.zeros((len(X), len(Y), len(Z)), bool)
    a, b, c = (v[t[:, i]] for i in range(3))
    lo, hi = np.minimum(np.minimum(a, b), c), np.maximum(np.maximum(a, b), c)
    keep = (hi[:, 0] >= X[0]) & (lo[:, 0] <= X[-1]) & (hi[:, 1] >= Y[0]) & (lo[:, 1] <= Y[-1])
    hits = {}
    e = 1.37e-6      # never exactly through an edge
    for A, B, C, l, u in zip(a[keep], b[keep], c[keep], lo[keep], hi[keep]):
        i0, i1 = np.searchsorted(X + e, l[0]), np.searchsorted(X + e, u[0])
        j0, j1 = np.searchsorted(Y + e, l[1]), np.searchsorted(Y + e, u[1])
        det = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
        if abs(det) < 1e-14:
            continue
        for i in range(i0, i1):
            for j in range(j0, j1):
                x, y = X[i] + e, Y[j] + e
                p = ((B[1] - C[1]) * (x - C[0]) + (C[0] - B[0]) * (y - C[1])) / det
                q = ((C[1] - A[1]) * (x - C[0]) + (A[0] - C[0]) * (y - C[1])) / det
                if p >= 0 and q >= 0 and p + q <= 1:
                    hits.setdefault((i, j), []).append(p * A[2] + q * B[2] + (1 - p - q) * C[2])
    for (i, j), z in hits.items():
        z = np.sort(z)
        for k in range(0, len(z) - 1, 2):
            o[i, j] |= (Z > z[k]) & (Z < z[k + 1])
    return o


def seg(p, a, b):
    d = b - a
    t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * d, axis=1), t


def solve(who, rounds=70):
    v, J, poses, NI = load(who)
    v = v[NI:]
    t = cage()
    sc, gh, el = J["LeftShoulder"], J["LeftUpperArm"], J["LeftLowerArm"]
    size = gh[0] / 0.187
    low = J["Spine"][1] + 0.02
    g = [np.arange(-0.03, el[0] + 0.02, H), np.arange(low, sc[1] + 0.13, H), np.arange(-0.24, 0.22, H)]
    cell = inside([q + H / 2 for q in g], v, t)
    # a lattice a little larger than the body, so that every skin point has a cell around it
    grown = cell.copy()
    for ax in range(3):
        grown[tuple(slice(1, None) if i == ax else slice(None) for i in range(3))] |= cell[tuple(slice(None, -1) if i == ax else slice(None) for i in range(3))]
        grown[tuple(slice(None, -1) if i == ax else slice(None) for i in range(3))] |= cell[tuple(slice(1, None) if i == ax else slice(None) for i in range(3))]
    # ... but never across the armpit: a cell outside of the skin belongs to the side whose skin is nearer
    ix = np.full(tuple(len(q) for q in g), -1)
    c = np.argwhere(cell if False else grown)
    c = c[(c < np.array(ix.shape) - 1).all(1)]
    corner = np.array([[i, j, k] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    cs = c[:, None] + corner[None]
    flat = np.unique(cs.reshape(-1, 3), axis=0)
    ix[tuple(flat.T)] = np.arange(len(flat))
    X = np.stack([g[i][flat[:, i]] for i in range(3)], 1)
    ids = ix[tuple(cs.reshape(-1, 3).T)].reshape(-1, 8)
    # five tetrahedra per cell, mirrored from cell to cell
    A = np.array([[0, 1, 2, 4], [3, 1, 2, 7], [5, 1, 4, 7], [6, 2, 4, 7], [1, 2, 4, 7]])
    B = np.array([[1, 0, 3, 5], [2, 0, 3, 6], [4, 0, 5, 6], [7, 3, 5, 6], [0, 3, 5, 6]])
    odd = c.sum(1) % 2 == 1
    T = np.concatenate([ids[~odd][:, A].reshape(-1, 4), ids[odd][:, B].reshape(-1, 4)])
    # bones
    surf = cKDTree(v[np.unique(t)])
    depth = surf.query(X, workers=4)[0]
    hang = np.linalg.norm(X - gh, axis=1)
    y0 = sc[1] - 0.17 * size
    k = np.clip((X[:, 1] - y0) / (0.195 * size), 0, 0.999)
    a, b = 0.126 * size * np.sqrt(1 - k ** 2), 0.096 * size * np.sqrt(1 - k ** 2) + 0.006
    skin = v[np.unique(t)]
    zc = []
    for y in g[1]:
        q = skin[(np.abs(skin[:, 1] - y) < 0.015) & (np.abs(skin[:, 0]) < 0.05)]
        zc.append((q[:, 2].min() + q[:, 2].max()) / 2 if len(q) > 3 else np.nan)
    zc = np.interp(X[:, 1], g[1][~np.isnan(zc)], np.array(zc)[~np.isnan(zc)])
    rib = ((X[:, 0] / a) ** 2 + ((X[:, 2] - zc) / b) ** 2 < 1) & (depth > 0.012)
    ac = gh + np.array([-0.012, 0.030, -0.006]) * size
    dc, _ = seg(X, sc, ac)
    collar = (dc < 0.009) & (depth > 0.004)
    dh, th = seg(X, gh, el)
    ball = np.linalg.norm(X - (gh + np.array([-0.004, 0.004, 0]) * size), axis=1) < 0.021 * size
    arm = ball | ((dh < 0.011 * size) & (th > 0)) | ((th > 0.80) & (dh < 0.085 * size) & (X[:, 0] > gh[0]))      # (not the flank, which lies beside the forearm)
    back = np.array([np.interp(gh[1] - 0.05, *np.sort([[0, 1], [0, 1]]))])      # height of the blade's skin
    q = skin[(np.abs(skin[:, 0] - 0.085 * size) < 0.03) & (np.abs(skin[:, 1] - (gh[1] - 0.05)) < 0.05)]
    zb = q[:, 2].min() + 0.024 * size
    tri = np.array([ac, [gh[0] - 0.118 * size, gh[1] + 0.012 * size, zb - 0.004], [gh[0] - 0.100 * size, gh[1] - 0.135 * size, zb]])
    n = np.cross(tri[1] - tri[0], tri[2] - tri[0])
    n /= np.linalg.norm(n)
    off = (X - tri[0]) @ n
    m2 = np.stack([tri[1] - tri[0], tri[2] - tri[0]], 1)
    uv = np.linalg.lstsq(m2, (X - tri[0] - off[:, None] * n).T, rcond=None)[0].T
    blade = (np.abs(off) < 0.007) & (uv > 0).all(1) & (uv.sum(1) < 1)
    blade |= np.linalg.norm(X - ac, axis=1) < 0.013
    still = rib | (X[:, 0] < 0.0) | (X[:, 1] < low + 0.03) | (X[:, 1] > sc[1] + 0.10)
    w = np.zeros(len(X))
    kind = np.zeros(len(X), int)      # 0 chest, 1 collar bone, 2 blade, 3 arm
    for i, (mask, s) in enumerate(((still, 1.0), (collar, 0.7), (blade, 0.35), (arm, 1.0))):
        w[mask], kind[mask] = s, i
    print(who, "nodes", len(X), "tetrahedra", len(T), "rib", rib.sum(), "collar", collar.sum(), "blade", blade.sum(), "arm", arm.sum(), flush=True)
    D = X[T[:, 1:]] - X[T[:, :1]]                      # rows: edges
    vol = np.linalg.det(D) / 6
    T[vol < 0] = T[vol < 0][:, [0, 2, 1, 3]]
    D = X[T[:, 1:]] - X[T[:, :1]]
    vol = np.linalg.det(D) / 6
    inv = np.linalg.inv(D)                             # F = (x_edges^T) (D^T)^-1  ->  F^T = inv @ x_edges
    G = np.concatenate([-inv.sum(2, keepdims=True), inv], 2)      # 3 x 4: gradient of the four corners
    rows = np.repeat(np.arange(len(T) * 3).reshape(-1, 3), 4, 1).ravel()
    cols = np.repeat(T[:, None], 3, 1).ravel()
    S = sp.csr_matrix((G.reshape(len(T), 3, 4).ravel(), (rows, cols)), (len(T) * 3, len(X)))
    # flesh over ribs and blade slides: soft there
    near = np.minimum(np.where(still[T].any(1), 0.35, 1.0), np.where((kind[T] == 2).any(1) & (w[T] > 0).any(1), 0.5, 1.0))
    mu, lam = near, 3.0 * near
    M = np.repeat(vol * (mu + lam), 3)
    pin = 4000.0 * H * w
    L = (S.T @ sp.diags(M) @ S + sp.diags(pin)).tocsc()
    lu = splu(L)
    print("  ready to solve", flush=True)
    # skin points in their cells
    tc = cKDTree(X[T].mean(1))
    want = np.where((v[:, 0] > 0.0) & (v[:, 1] > low + 0.035) & (v[:, 1] < sc[1] + 0.10) & ((seg(v, gh, el)[1] < 0.86) | (v[:, 0] < gh[0])) & (v[:, 0] < el[0]))[0]
    want = want[np.isin(want, np.unique(t))]
    _, cand = tc.query(v[want], k=16, workers=4)
    best, where, bc = np.full(len(want), -9.0), np.zeros(len(want), int), np.zeros((len(want), 4))
    for j in range(cand.shape[1]):
        q = cand[:, j]
        l = np.einsum("ni,nij->nj", v[want] - X[T[q, 0]], inv[q])
        b4 = np.concatenate([1 - l.sum(1, keepdims=True), l], 1)
        s = b4.min(1)
        k_ = s > best
        best[k_], where[k_], bc[k_] = s[k_], q[k_], b4[k_]
    print("  skin points", len(want), "outside of the lattice", (best < -0.05).sum(), "worst %.2f" % best.min(), flush=True)
    out = []
    x = X.copy()
    order = sorted(range(len(poses)), key=lambda i: (poses[i]["plane"], poses[i]["elev"]))
    bind_el = np.degrees(np.arccos(-(el - gh)[1] / np.linalg.norm(el - gh)))
    mats = lambda p, n: np.array(p["mats"][n]).reshape(3, 4)
    put = lambda m, q: q @ m[:, :3].T + m[:, 3]
    # what is done already stays, the step can go on where it was stopped
    file = WORK + "/soft_%s.npz" % who
    res = {}
    if os.path.exists(file):
        z = np.load(file, allow_pickle=True)
        if z["want"].shape == want.shape and np.abs(z["bind"] - v[want]).max() < 1e-9:
            res = {str(k): z["pos"][j] for j, k in enumerate(z["names"])}
    pool = ThreadPoolExecutor(3)
    parts = np.array_split(np.arange(len(T)), 48)
    G = G.astype(np.float32)

    def local(x):
        """The nearest shape of every tetrahedron that is only turned and keeps its volume."""
        tgt = np.empty((len(T), 3, 3), np.float32)

        def part(q):
            F = np.einsum("nij,njk->nik", G[q], x[T[q]].astype(np.float32))      # transposed gradient
            U, s, Vt = np.linalg.svd(F)
            neg = np.linalg.det(U) * np.linalg.det(Vt) < 0
            U[neg, :, 2] *= -1
            s[neg, 2] *= -1
            s2 = np.maximum(s, 0.12)
            for _ in range(4):      # nearest stretch that keeps the volume
                grad = np.stack([s2[:, 1] * s2[:, 2], s2[:, 0] * s2[:, 2], s2[:, 0] * s2[:, 1]], 1)
                s2 = np.maximum(s2 - ((s2.prod(1) - 1) / (grad ** 2).sum(1))[:, None] * grad, 0.1)
            tgt[q] = (U * ((mu[q, None] + lam[q, None] * s2) / (mu + lam)[q, None])[:, None, :]) @ Vt
        list(pool.map(part, parts))
        return tgt

    last = None
    for i in order:
        p = poses[i]
        if p["name"] in res:
            last = None
            continue
        mc, ma = mats(p, "LeftShoulder"), mats(p, "LeftUpperArm")
        go = put(mc, gh[None])[0]
        # the blade turns up a third as much as the arm (0.337 degrees per degree), about the joint, in its own plane
        ang = np.radians(0.337 * (p["elev"] * (1 if p["plane"] >= 0 else 0.3) - bind_el))
        ax = np.array([-0.45, 0, 0.89])
        K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
        Rb = np.eye(3) + np.sin(ang) * K + (1 - np.cos(ang)) * K @ K
        prot = np.radians(np.interp(p["plane"], [-90, 0, 90, 125], [-8, 0, 10, 16]) * np.clip(p["elev"] / 90, 0, 1))      # and slides around the rib cage
        cy, sy = np.cos(-prot), np.sin(-prot)
        Rb = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ Rb
        goal = X.copy()
        goal[kind == 1] = put(mc, X[kind == 1])
        goal[kind == 2] = (X[kind == 2] - gh) @ Rb.T + go
        goal[kind == 3] = put(ma, X[kind == 3])
        if last != p["plane"]:
            # start: every node goes with the nearest bones
            wa = np.clip((X[:, 0] - gh[0] + 0.05) / 0.10, 0, 1)[:, None]
            x = X * (1 - wa) + put(ma, X) * wa
            last = p["plane"]
        t0, before = time.time(), None
        for r in range(rounds):
            tgt = local(x)
            rhs = S.T @ (M[:, None] * tgt.reshape(-1, 3)) + pin[:, None] * goal
            new = lu.solve(rhs)
            step = np.abs(new - x).max()
            # a little further than asked, as long as the steps get shorter
            x = new + 0.45 * (new - x) if before is not None and step < 1.02 * before and step > 0.0006 else new
            before = step
            if step < 0.0003:
                break
        y = np.einsum("nk,nkj->nj", bc, x[T[where]])
        res[p["name"]] = y
        print("  %-8s rounds %d last step %.2f mm, %.0f s" % (p["name"], r + 1, step * 1000, time.time() - t0), flush=True)
        np.savez(file, want=want, names=list(res), pos=np.stack(list(res.values())), bind=v[want])


GROUP = ["trunk", "Shoulder", "ShoulderLow", "ShoulderHalf", "ShoulderTop", "arm"]


def fit(rounds=14):
    """New weights for the shoulder region of both sides, everything else stays."""
    from scipy.optimize import nnls
    from mwd import Mwd
    from s04_data import Writer
    from common import OUT
    d = Mwd()
    names = list(d.h["weight_bones"])
    n = len(d.base)
    src = d.h.get("weights_mh", d.h["weights"])      # always from the first weights, so that the step can run again
    if "weights_mh" not in d.h:
        d.h["weights_mh"] = d.h["weights"]
    ids = d.block(src[0], "u1").reshape(n, 8).astype(int)
    old = d.block(src[1], "<u2").reshape(n, 8) / 65535.0
    for S in ("Left", "Right"):
        for q in ("ShoulderLow", "ShoulderTop"):
            if S + q not in names:
                names.append(S + q)
    F = np.zeros((n, len(names)))
    np.add.at(F, (np.arange(n)[:, None], ids), old)
    ix = {q: i for i, q in enumerate(names)}
    L = lambda S: [[i for q, i in ix.items() if not q.startswith(("Left", "Right")) or q.endswith(("Hip" , "HipHalf"))]] + [[ix[S + q]] for q in GROUP[1:5]] + [[ix[S + q] for q in ("UpperArmRoll0", "UpperArmRoll1", "UpperArm", "ElbowHalf")]]
    G = L("Left")
    bodies = []
    for who in ("m", "w"):
        p, J, poses, NI = load(who)
        z = np.load(WORK + "/soft_%s.npz" % who, allow_pickle=True)
        bodies.append((p, J, {q["name"]: q for q in poses}, z, NI))
    NI = bodies[0][4]
    want = bodies[0][3]["want"]
    want = want[np.isin(want, bodies[1][3]["want"])]
    g = want + NI
    w0 = np.stack([F[g][:, q].sum(1) for q in G], 1)
    rest = 1 - w0.sum(1)
    print("points", len(g), "weights of other bones there: at most %.3f" % rest.max())
    w0 /= w0.sum(1, keepdims=True)
    # how often an arm is in such a place
    often = lambda e, pl: np.interp(e, [0, 45, 90, 120, 165], [1.0, 0.9, 0.75, 0.45, 0.22]) * (1.0 if 0 <= pl <= 90 else 0.7)
    A, Y, W = [], [], []
    for p, J, poses, z, _ in bodies:
        at = {q: i for i, q in enumerate(z["want"])}
        row = np.array([at[q] for q in want])
        v = p[g]
        for k, nm in enumerate(z["names"]):
            q = poses[str(nm)]
            mats = [np.array(q["mats"][b]).reshape(3, 4) for b in ("UpperChest", "LeftShoulder", "LeftShoulderLow", "LeftShoulderHalf", "LeftShoulderTop", "LeftUpperArmRoll0")]
            A.append(np.stack([v @ m[:, :3].T + m[:, 3] for m in mats], 2))      # points x 3 x bones
            Y.append(z["pos"][k][row])
            W.append(often(q["elev"], q["plane"]))
    A, Y, W = np.stack(A, 1), np.stack(Y, 1), np.array(W)
    p, J = bodies[0][0], bodies[0][1]
    v = p[g]
    t = np.where(v[:, 0] < J["LeftUpperArm"][0], 0, seg(v, J["LeftUpperArm"], J["LeftLowerArm"])[1])
    ramp = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    low = J["Spine"][1] + 0.02
    sure = ramp(v[:, 0], 0.015, 0.07) * ramp(v[:, 1], low + 0.04, low + 0.13) * ramp(-t, -0.72, -0.45) * ramp(-v[:, 1], -(J["LeftShoulder"][1] + 0.095), -(J["LeftShoulder"][1] + 0.035))
    # neighbours on the skin
    tr = cage()
    e = np.unique(np.sort(np.concatenate([tr[:, [0, 1]], tr[:, [1, 2]], tr[:, [2, 0]]]), 1), axis=0)
    pos = np.full(tr.max() + 1, -1)
    pos[want] = np.arange(len(want))
    e = pos[e]
    e = e[(e >= 0).all(1)]
    N = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(want),) * 2).tocsr()
    N = sp.diags(1 / np.maximum(np.asarray(N.sum(1)).ravel(), 1)) @ N
    sw = np.sqrt(W / W.sum())[None, :, None]
    miss = lambda w: np.linalg.norm(np.einsum("npck,nk->npc", A, w) - Y, axis=2)
    a_, y_ = A * sw[..., None], Y * sw
    w = w0.copy()
    k = len(GROUP)
    for r in range(rounds):
        mean = N @ w
        mean = 0.75 * mean + 0.25 * w if r else w0
        lam, keep = 0.018 if r else 0.004, 0.25 * (1 - sure)      # metres: pull towards the neighbours, towards the old weights
        new = np.empty_like(w)
        for i in range(len(w)):
            M = np.concatenate([a_[i].reshape(-1, k), lam * np.eye(k), keep[i] * np.eye(k), 3.0 * np.ones((1, k))])
            b = np.concatenate([y_[i].ravel(), lam * mean[i], keep[i] * w0[i], [3.0]])
            new[i] = nnls(M, b)[0]
        w = new / new.sum(1, keepdims=True)
    s = sure > 0.8
    for nm, x in (("old", w0), ("new", w)):
        m = miss(x)[s]
        print("%s: mean distance from the soft body %.1f mm, a twentieth above %.1f mm" % (nm, 1000 * m.mean(), 1000 * np.quantile(m, 0.95)))
        for j, (body, q) in enumerate([(b, str(q)) for b in "mw" for q in bodies[0][3]["names"]]):
            if body == "m":
                print("     %-7s %.1f / %.1f" % (q, 1000 * m[:, j].mean(), 1000 * np.quantile(m[:, j], 0.95)), end="")
        print()
    # back into single bones: trunk and arm keep the mix they had, or that of the nearest point that has one
    def share(rows, bones, least):
        x = F[rows][:, bones]
        has = x.sum(1) > least
        near = cKDTree(d.base[rows][has]).query(d.base[rows])[1]
        x = np.where(has[:, None], x, x[has][near])
        return x / x.sum(1, keepdims=True)
    new = np.zeros((len(g), len(names)))
    new[:, G[0]] = w[:, :1] * share(g, G[0], 0.15)
    new[:, G[5]] = w[:, 5:] * share(g, G[5], 0.15)
    for i in range(1, 5):
        new[:, G[i][0]] = w[:, i]
    other = [i for i in range(len(names)) if not any(i in q for q in G)]
    new = new * (1 - F[g][:, other].sum(1, keepdims=True))
    new[:, other] = F[g][:, other]
    change = new - F[g]
    side = np.array([ix[q.replace("Left", "R#").replace("Right", "Left").replace("R#", "Right")] for q in names])
    # the points of the scanned head and everything else that lies there go along with their nearest neighbours
    todo = np.where((d.base[:, 0] > 0) & (np.arange(n) < NI))[0]
    dist, near = cKDTree(d.base[g]).query(d.base[todo], k=4)
    ok = dist[:, 0] < 0.012
    k_ = 1 / np.maximum(dist[ok], 1e-5) ** 2
    k_ /= k_.sum(1, keepdims=True)
    F2 = F.copy()
    F2[g] += change
    skin = F[todo[ok]].sum(1) > 0
    F2[todo[ok]] += (change[near[ok]] * k_[..., None]).sum(1) * skin[:, None]
    # the other side: mirrored neighbours
    right = np.where(d.base[:, 0] < -0.0)[0]
    dd, mirror = cKDTree(d.base * [-1, 1, 1]).query(d.base[right])
    changed = np.abs(F2 - F).sum(1) > 1e-6
    use = changed[mirror] & (dd < 0.004)
    F2[right[use]] = F2[mirror[use]][:, side]
    F2 = np.maximum(F2, 0)
    F2 /= F2.sum(1, keepdims=True)
    o = np.argsort(-F2, 1)[:, :8]
    val = np.take_along_axis(F2, o, 1)
    val[val < 0.004] = 0
    val /= val.sum(1, keepdims=True)
    print("changed points", changed.sum(), "+", use.sum(), "mirrored, farthest pair %.1f mm" % (1000 * dd[use].max()))
    # same file, other weights; cloth is cut by what was arm and what was trunk before
    w_ = Writer()
    w_.head = dict(d.h)
    w_.head["weight_bones"] = names
    body = d.b[d.s:]
    w_.blob, w_.off = [body], len(body)
    w_.head["weights"] = [w_.add(o.astype(np.uint8)), w_.add(np.round(val * 65535).astype("<u2"))]
    w_.save(OUT + "/body.mwd")


if __name__ == "__main__":
    if sys.argv[1] == "solve":
        solve(sys.argv[2])
    else:
        fit()

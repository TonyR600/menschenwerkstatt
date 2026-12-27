"""Step 3: one body from two sources. The scan head (ICT) is set onto the MakeHuman body.

Point order of the "full" set: 0..26718 ICT head parts, then 19158 MakeHuman points ("cage", clothes hang on it).
All lengths in metres, y up, looking along +Z, left hand at +X.
"""
from common import *
from s02_register import closest_on_mesh, boundary_vertices
import scipy.sparse as sp
import scipy.sparse.linalg as sl
from scipy.spatial import cKDTree

NI, NM = 26719, 19158
HEAD_SCALE = 0.985  # scan centimetres are true size; the average body is a little smaller than the scan average


def tris_of(f):
    return triangulate([[i for i in p if i >= 0] for p in f])


def main():
    ict, mh, reg, sim = (np.load(WORK + "/%s.npz" % n) for n in ("ict", "mh", "reg", "sim"))
    mean = np.load(WORK + "/mh_mean.npy") * 0.01
    iv, on = ict["v"], reg["mh_on_ict"]
    skin_f = ict["f"][:11144]
    itri, _ = tris_of(skin_f)
    body = mh["group"] == "body"
    bf, bft = mh["f"][body], mh["ft"][body]
    mtri, mtu, msrc = triangulate([list(p) for p in bf], [list(p) for p in bft])
    op = np.ones(NM)
    op[reg["idx"]] = reg["openness"]
    headtri = reg["use"][mtri].all(1) & (op[mtri] > 0.12).any(1)
    ht, htu = mtri[headtri], mtu[headtri]

    # 1. scan head to body space, anchored at the throat
    k, r, t = float(sim["k"]), sim["r"], sim["t"]
    anchor = np.array([0, -9.0, 1.0])
    anchor_b = (r.T @ (anchor - t)) / k * 0.01
    sc = HEAD_SCALE * 0.01
    H = lambda p: (p - anchor) * sc + anchor_b

    # 2. matching point on the MakeHuman surface for every skin point of the scan head
    inn = vertex_normals(iv, itri)
    tn = np.cross(on[ht[:, 1]] - on[ht[:, 0]], on[ht[:, 2]] - on[ht[:, 0]])
    tn /= np.maximum(np.linalg.norm(tn, axis=1, keepdims=True), 1e-9)
    ns = 11248
    q, tr, ba, d = closest_on_mesh(iv[:ns], on, ht, tn, 40, inn[:ns], 0.2)
    bad = np.where(d > 0.6)[0]
    q2, t2, b2, d2 = closest_on_mesh(iv[bad], on, ht, tn, 40)
    tr[bad], ba[bad] = t2, b2
    print("scan->body match: mean %.3f cm, 99%% %.3f" % (d[d < 100].mean(), np.percentile(d[d < 100], 99)), (d > 100).sum())
    rows = np.repeat(np.arange(ns), 3)
    T = sp.csr_matrix((ba.ravel(), (rows, ht[tr].ravel())), (NI, NM))
    corr = (T @ mean)[:ns]

    # 3. weight: 1 = scan shape, 0 = body surface (base of the neck)
    be = boundary_vertices(itri)[:ns]
    e = np.unique(np.sort(np.r_[itri[:, [0, 1]], itri[:, [1, 2]], itri[:, [2, 0]]], 1), axis=0)
    G = sp.csr_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (ns, ns))
    L = sp.diags(np.asarray(G.sum(1)).ravel()) - G
    fix1 = iv[:ns, 1] > -5.6 - 0.25 * iv[:ns, 2]
    # rim plus one ring lies exactly on the body
    outer_rim = be & (iv[:ns, 1] < -9)
    ring = outer_rim | (np.asarray((G @ outer_rim.astype(float))) > 0)
    free = ~(fix1 | ring)
    w = fix1.astype(float)
    w[free] = sl.spsolve(L[free][:, free].tocsc(), -(L[free][:, ~free] @ w[~free]))
    w = np.clip(w, 0, 1)
    w = w * w * (3 - 2 * w)
    W = np.ones(NI)
    W[:ns] = w
    base_i = H(iv)
    base_i[:ns] = w[:, None] * H(iv[:ns]) + (1 - w[:, None]) * corr
    print("rim points", outer_rim.sum(), "gap scan/body at the rim before blending: %.1f mm" % (1000 * np.linalg.norm(H(iv[:ns])[outer_rim] - corr[outer_rim], axis=1).mean()))

    # 4. the cage follows the scan head: MakeHuman head points as points on the scan head
    itn = np.cross(iv[itri[:, 1]] - iv[itri[:, 0]], iv[itri[:, 2]] - iv[itri[:, 0]])
    itn /= np.maximum(np.linalg.norm(itn, axis=1, keepdims=True), 1e-9)
    hv = np.where(reg["use"])[0]
    mq, mt, mb, md = closest_on_mesh(on[hv], iv, itri, itn, 24)
    rim_i = np.where(outer_rim)[0]
    on_rim = outer_rim[itri[mt]].any(1) & (mb.min(1) < 1e-6)
    cover = np.zeros(NM, bool)
    cover[hv] = (~on_rim) & (md < 1.2)
    # everything of the MakeHuman head that is not reachable from the feet without crossing covered faces is dropped
    f_ok = ~cover[bf].any(1)
    drim, _ = cKDTree(iv[rim_i]).query(on[bf].reshape(-1, 3))
    f_ok &= drim.reshape(-1, 4).min(1) > 0.35
    keep = flood(bf, f_ok, int(np.argmin(mean[bf[:, 0], 1])))
    print("body faces kept", keep.sum(), "of", len(bf))
    # deltas for the cage: smooth fall-off outside the scan surface so hats and hair follow
    R = sp.csr_matrix((mb.ravel(), (np.repeat(hv, 3), itri[mt].ravel())), (NM, NI))
    fall = np.zeros(NM)
    fall[hv] = np.where(on_rim, 0, 1)
    R = sp.diags(fall) @ R
    helper = np.array(sorted(set(mh["f"][np.char.startswith(mh["group"], "helper-hair")].ravel()) - {-1}))
    e_help = np.array(sorted(set(mh["f"][np.isin(mh["group"], [g for g in np.unique(mh["group"]) if g.startswith("helper-") and any(x in g for x in ("eye", "teeth", "tongue"))])].ravel()) - {-1}))
    jt = np.array(sorted(set(mh["f"][np.isin(mh["group"], ["joint-head", "joint-head-2", "joint-jaw", "joint-l-eye", "joint-r-eye", "joint-l-lowerlid", "joint-r-lowerlid", "joint-l-upperlid", "joint-r-upperlid", "joint-mouth"])].ravel()) - {-1}))
    extra = np.r_[helper, e_help, jt]
    # helper points: average movement of the nearest scan points
    x_on = np.zeros((NM, 3))
    x_on[:] = (k * (r @ (mean.T * 100))).T + t
    dd, nn = cKDTree(iv[:ns]).query(x_on[extra], k=6)
    ww = 1 / (dd + 0.3) ** 2
    ww /= ww.sum(1, keepdims=True)
    R = R.tolil()
    R[extra] = 0
    R = R.tocsr() + sp.csr_matrix((ww.ravel(), (np.repeat(extra, 6), nn.ravel())), (NM, NI))
    # cage rest shape: MakeHuman head points sit where the scan surface is
    moved = np.zeros((NI, 3))
    moved[:ns] = base_i[:ns] - corr
    base_c = mean + R @ moved

    # 5. inner parts (eyes, teeth, mouth, lashes) follow MakeHuman sliders through nearby skin
    parts = inner_parts()
    N = sp.lil_matrix((NI, NI))
    N[np.arange(ns), np.arange(ns)] = 1.0
    N = N.tocsr()
    rigid = {}
    lids = {}
    for name, (a, b, how) in parts.items():
        idx = np.arange(a, b)
        c = iv[idx].mean(0)
        dist, near = cKDTree(iv[:9409]).query(iv[idx], k=8)
        if how == "skin":
            ww = 1 / (dist + 0.05) ** 2
            ww /= ww.sum(1, keepdims=True)
            N = N + sp.csr_matrix((ww.ravel(), (np.repeat(idx, 8), near.ravel())), (NI, NI))
        else:
            rigid[name] = (a, b)
    np.savez(WORK + "/rigid.npz", **{n: np.array(v) for n, v in rigid.items()})

    # 6. faces, materials, uvs
    faces, fuv, fmat, uvs = [], [], [], []
    uv_i, uv_m = ict["vt"].copy(), mh["vt"]
    uvs = [uv_i, uv_m]
    oi, om = 0, len(uv_i)
    names = ["head", "body", "mouth", "teeth", "eye", "tear", "eyeshade", "lash"]
    mat_of = {"M_Face": 0, "M_GumsTongue": 2, "M_Teeth": 3, "M_ScleraLeft": 4, "M_ScleraRight": 4, "M_IrisLeft": 4, "M_IrisRight": 4, "M_LacrimalFluid": 5, "M_EyeOcclusion": 6, "M_EyeLashes": 7}
    back = (ict["mat"] == "M_BackHead")
    socket = np.arange(len(ict["f"])) >= 11144
    for i, p in enumerate(ict["f"]):
        m = ict["mat"][i]
        if m == "M_EyeBlend" or (back[i] and not socket[i]):
            continue
        n = 4 if p[3] >= 0 else 3
        faces.append(p)
        fuv.append(np.where(ict["ft"][i] >= 0, ict["ft"][i] + oi, -1))
        fmat.append(2 if m == "M_BackHead" else mat_of[m])
    # back of the head and neck: body texture through the matching points
    bh = np.where(back & ~socket)[0]
    chart = uv_charts(bft, len(uv_m))
    tri_chart = chart[htu[:, 0]]
    new_uv = []
    nb = om + len(uv_m)
    cen = np.array([on_center(iv, ict["f"][i]) for i in bh])
    cq, ct, cb_, cd = closest_on_mesh(cen, on, ht, tn, 40, np.array([face_normal(iv, ict["f"][i]) for i in bh]), 0.2)
    fch = tri_chart[ct]
    print("charts on the back of the head", np.unique(fch, return_counts=True))
    for c in np.unique(fch):
        sel = tri_chart == c
        fs = bh[fch == c]
        vs = np.unique(ict["f"][fs])
        vs = vs[vs >= 0]
        _, t2, b2, _ = closest_on_mesh(iv[vs], on, ht[sel], tn[sel], 24, inn[vs], 0.0)
        u = (uv_m[htu[sel][t2]] * b2[..., None]).sum(1)
        loc = -np.ones(NI, int)
        loc[vs] = np.arange(len(vs)) + nb + sum(len(x) for x in new_uv)
        new_uv.append(u)
        for i in fs:
            p = ict["f"][i]
            faces.append(p)
            fuv.append(np.where(p >= 0, loc[p], -1))
            fmat.append(1)
    uvs += new_uv
    nb += sum(len(x) for x in new_uv)
    for p, u in zip(bf[keep], bft[keep]):
        faces.append(p + NI)
        fuv.append(u + om)
        fmat.append(1)
    # 7. seam strip between scan head rim and body
    hole = border_loop(bf[keep])
    rim = border_loop(skin_f, lambda a: iv[a, 1] < -9)
    P = np.r_[base_i, base_c]
    strip = zip_loops(P, rim, hole + NI)
    print("rim", len(rim), "hole", len(hole), "strip", len(strip))
    # uv of the rim in body texture space
    _, t3, b3, _ = closest_on_mesh(iv[rim], on, ht, tn, 40, inn[rim], 0.0)
    u3 = (uv_m[htu[t3]] * b3[..., None]).sum(1)
    uvs.append(u3)
    urim = {int(v): nb + i for i, v in enumerate(rim)}
    nb += len(rim)
    vt_of = {}
    for p, u in zip(bf[keep], bft[keep]):
        for a, b in zip(p, u):
            vt_of.setdefault(int(a) + NI, int(b) + om)
    for tri in strip:
        faces.append(np.array([*tri, -1]))
        fuv.append(np.array([urim[v] if v in urim else vt_of[v] for v in tri] + [-1]))
        fmat.append(1)
    faces, fuv, fmat, uv = np.array(faces), np.array(fuv), np.array(fmat), np.concatenate(uvs)
    # strip orientation like the neighbours
    n_strip = len(strip)
    np.savez(WORK + "/template.npz", v=P, f=faces, fuv=fuv, fmat=fmat, uv=uv, names=names, W=W, anchor=anchor, anchor_b=anchor_b, scale=sc, rim=rim, hole=hole, n_strip=n_strip, corr=corr)
    sp.save_npz(WORK + "/T.npz", T)
    sp.save_npz(WORK + "/R.npz", R)
    sp.save_npz(WORK + "/N.npz", N)
    o = {}
    cols = [(.78, .6, .5), (.72, .55, .46), (.7, .25, .25), (.95, .93, .88), (.95, .95, .95), (.6, .8, .9), (.2, .2, .2), (.1, .1, .1)]
    j = 0
    for m in (0, 1, 2, 3, 4, 7):
        o["v%d" % j], o["f%d" % j], o["c%d" % j] = P * 100, faces[fmat == m], cols[m]
        if m == 1: o["w%d" % j] = 0.03
        j += 1
    np.savez(WORK + "/t5.npz", **o)


def inner_parts():
    return {"mouthsocket": (11248, 13294, "skin"), "socket_l": (13294, 13678, "skin"), "socket_r": (13678, 14062, "skin"),
            "gums": (14062, 17039, "rigid"), "teeth": (17039, 21451, "rigid"), "eye_l": (21451, 23021, "rigid"), "eye_r": (23021, 24591, "rigid"),
            "tear_l": (24591, 24795, "skin"), "tear_r": (24795, 24999, "skin"), "blend": (24999, 25047, "skin"), "occ_l": (25047, 25199, "skin"),
            "occ_r": (25199, 25351, "skin"), "lash_l": (25351, 26035, "skin"), "lash_r": (26035, 26719, "skin")}


def on_center(v, p):
    return v[p[p >= 0]].mean(0)


def face_normal(v, p):
    n = np.cross(v[p[1]] - v[p[0]], v[p[2]] - v[p[0]])
    return n / max(np.linalg.norm(n), 1e-9)


def uv_charts(ft, n):
    e = np.concatenate([ft[:, [i, (i + 1) % 4]] for i in range(4)])
    g = sp.csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n))
    return sp.csgraph.connected_components(g, directed=False)[1]


def flood(f, ok, start):
    if not ok[start]:
        raise SystemExit("start face not usable")
    n = f.max() + 1
    inc = sp.csr_matrix((np.ones(ok.sum() * 4), (np.repeat(np.where(ok)[0], 4), f[ok].ravel())), (len(f), n))
    adj = inc @ inc.T
    lab = sp.csgraph.connected_components(adj, directed=False)[1]
    return ok & (lab == lab[start])


def border_loop(f, cond=None):
    """Ordered rim (follows face winding) of the single hole that is left, optionally limited by a test on points."""
    he = {}
    for p in f:
        p = [int(x) for x in p if x >= 0]
        for a, b in zip(p, p[1:] + p[:1]):
            he[(a, b)] = 1
    nxt = {a: b for (a, b) in he if (b, a) not in he and (cond is None or (cond(a) and cond(b)))}
    loops = []
    left = dict(nxt)
    while left:
        s = next(iter(left))
        loop = [s]
        c = left.pop(s)
        while c != s and c in left:
            loop.append(c)
            c = left.pop(c)
        loops.append(loop)
    loops.sort(key=len, reverse=True)
    print("border loops", [len(x) for x in loops][:6])
    return np.array(loops[0])


def zip_loops(P, a, b):
    """Triangle strip between two rims that run in opposite directions; the best one by dynamic programming."""
    b = b[::-1]
    d = np.linalg.norm(P[a][:, None] - P[b][None], axis=2)
    i0, j0 = np.unravel_index(d.argmin(), d.shape)
    a, b = np.roll(a, -i0), np.roll(b, -j0)
    pa, pb = P[np.r_[a, a[0]]], P[np.r_[b, b[0]]]
    na, nb = len(a), len(b)
    out_n = pa.mean(0) - [0, 0.12, 0]

    def cost(x, y, z):
        n = np.cross(y - x, z - x)
        ar = np.linalg.norm(n)
        c = (x + y + z) / 3 - out_n
        flip = n @ c < 0
        return (np.linalg.norm(x - y) ** 2 + np.linalg.norm(y - z) ** 2 + np.linalg.norm(z - x) ** 2) + (0.01 if flip else 0) + ar * 0.1
    D = np.full((na + 1, nb + 1), np.inf)
    D[0, 0] = 0
    B = np.zeros((na + 1, nb + 1), int)
    for i in range(na + 1):
        for j in range(nb + 1):
            if i and D[i - 1, j] < np.inf:
                c = D[i - 1, j] + cost(pa[i], pa[i - 1], pb[j])
                if c < D[i, j]:
                    D[i, j], B[i, j] = c, 0
            if j and D[i, j - 1] < np.inf:
                c = D[i, j - 1] + cost(pa[i], pb[j - 1], pb[j])
                if c < D[i, j]:
                    D[i, j], B[i, j] = c, 1
    out, i, j = [], na, nb
    while i or j:
        if B[i, j] == 0:
            out.append((int(a[i % na]), int(a[i - 1]), int(b[j % nb])))
            i -= 1
        else:
            out.append((int(a[i % na]), int(b[j - 1]), int(b[j % nb])))
            j -= 1
    return out


if __name__ == "__main__":
    main()

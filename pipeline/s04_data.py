"""Step 4: write app/data/body.mwd - base shape, sliders, expressions, skin weights, triangles with detail levels.

File: b"MWD1", uint32 length of the JSON head, JSON, then zlib blocks. The head lists every block as
[offset, stored size, raw size]. Sliders are lists of uint16 point numbers and int16 offsets.
"""
from common import *
import ctypes
import glob
import pickle
import struct
import zlib
import scipy.sparse as sp
from scipy.spatial import cKDTree
import meshoptimizer as mo
from s03_template import inner_parts, NI, NM

NF = NI + NM
# scan landmarks used for the feature sliders (Multi-PIE numbering, see ICT-FaceKit README)
PIE = [1225, 1888, 1052, 367, 1719, 1722, 2199, 1447, 966, 3661, 4390, 3927, 3924, 2608, 3272, 4088, 3443, 268, 493, 1914, 2044, 1401, 3615, 4240, 4114, 2734, 2509, 978, 4527, 4942, 4857, 1140, 2075, 1147, 4269, 3360, 1507, 1542, 1537, 1528, 1518, 1511, 3742, 3751, 3756, 3721, 3725, 3732, 5708, 5695, 2081, 0, 4275, 6200, 6213, 6346, 6461, 5518, 5957, 5841, 5702, 5711, 5533, 6216, 6207, 6470, 5517, 5966]


def raw_targets():
    """All MakeHuman shapes, parsed once."""
    p = WORK + "/mh_targets.pkl"
    if not os.path.exists(p):
        import concurrent.futures as cf
        fs = [f for f in glob.glob(MH + "/targets/**/*.target", recursive=True) if "genitals" not in f and "expression" not in f]
        with cf.ProcessPoolExecutor(6) as ex:
            r = list(ex.map(read_target, fs, chunksize=20))
        pickle.dump({os.path.relpath(f, MH + "/targets").replace(os.sep, "/"): x for f, x in zip(fs, r)}, open(p, "wb"))
    return pickle.load(open(p, "rb"))


class Writer:
    def __init__(self):
        self.blob, self.off, self.head = [], 0, {}

    def add(self, arr):
        raw = np.ascontiguousarray(arr).tobytes()
        z = zlib.compress(raw, 7)
        self.blob.append(z)
        r = [self.off, len(z), len(raw)]
        self.off += len(z)
        return r

    def save(self, path):
        h = json.dumps(self.head, separators=(",", ":")).encode()
        with open(path, "wb") as fh:
            fh.write(b"MWD1" + struct.pack("<I", len(h)) + h)
            fh.writelines(self.blob)
        print(path, "%.1f MB" % (os.path.getsize(path) / 1e6))


def even_chest(base, mh):
    """Operator that spans the skin smoothly over the small forms of the chest. The people of this program are dressed
    figures, and shirts lie better on it. Works on the base and on every shape alike because it is linear."""
    v = base[NI:]
    n = len(v)
    f = mh["f"][mh["group"] == "body"]
    e = np.concatenate([f[:, [i, (i + 1) % 4]] for i in range(4)])
    e = np.unique(np.sort(e[(e >= 0).all(1)], 1), axis=0)
    A = sp.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    deg = np.asarray(A.sum(1)).ravel()
    L = (sp.eye(n) - sp.diags(1 / np.maximum(deg, 1)) @ A).tocsr()
    S = sp.eye(n).tolil()
    for side in (1, -1):
        c = v[[8544, 8056, 8545, 8066]].mean(0) * [side, 1, 1]
        inner = np.where((np.linalg.norm(v - c, axis=1) < 0.034) & (deg > 0))[0]
        ring = np.unique(np.r_[inner, A[inner].nonzero()[1]])
        Lr = L[ring]
        Q = np.linalg.pinv(Lr[:, inner].toarray()) @ (-Lr.toarray() * ~np.isin(np.arange(n), inner))
        print("chest", len(inner), "points")
        S[inner] = Q
    return S.tocsr()


def main():
    global RAWT
    RAWT = raw_targets()
    os.makedirs(OUT, exist_ok=True)
    t = np.load(WORK + "/template.npz")
    ict, mh = np.load(WORK + "/ict.npz"), np.load(WORK + "/mh.npz")
    T, R, N = (sp.load_npz(WORK + "/%s.npz" % n) for n in "TRN")
    base, W, sc = t["v"], t["W"], float(t["scale"])
    w = Writer()
    S = even_chest(base, mh)
    base = base.copy()
    base[NI:] = S @ base[NI:]

    # cage points that matter: visible body, clothes helpers, joints, head skin
    used = np.zeros(NF, bool)
    f = t["f"]
    used[f[f >= 0]] = True
    used[22221:23021] = used[23791:24591] = False
    cage = np.zeros(NM, bool)
    keepg = [g for g in np.unique(mh["group"]) if g == "body" or g.startswith("joint") or g in ("helper-tights", "helper-skirt", "helper-hair") or "eye" in g]
    cage[mh["f"][np.isin(mh["group"], keepg)].ravel()] = True
    used[NI:] |= cage
    rig = rigid_operators(ict["v"], base)
    skinrow = N @ T

    def to_full(dm):
        """MakeHuman offsets (metres, NM x 3) to the full set."""
        d = np.zeros((NF, 3))
        d[NI:] = dm
        d[:NI] = skinrow @ dm
        for (a, b), ref, op in rig:
            d[a:b] = (op @ d[ref].ravel()).reshape(-1, 3)
        return d

    def scan_full(m):
        d = np.zeros((NF, 3))
        d[:NI] = m * sc * W[:, None]
        d[NI:] = R @ d[:NI]
        return d
    targets = {}

    def put(name, d, thr=2e-6):
        d = d.copy()
        d[NI:] = S @ d[NI:]
        d = d * used[:, None]
        mag = np.abs(d).max(1)
        idx = np.where(mag > max(thr, 3e-5))[0]
        if len(idx) == 0:
            return
        s = max(float(np.abs(d).max() / 32767), 1.5e-5)  # steps of 0.015 mm
        targets[name] = [len(idx), s] + w.add(np.concatenate([idx.astype("<u2").view(np.uint8), np.round(d[idx] / s).astype("<i2").ravel().view(np.uint8)]))

    def load(path):
        d = np.zeros((NM, 3))
        i, x = RAWT[os.path.relpath(path, MH + "/targets").replace(os.sep, "/")]
        d[i] = x * 0.1
        return d
    # --- MakeHuman macro shapes; faces pass through the statistics of the scans
    tg = MH + "/targets/"
    modes = np.array([scan_full(m) for m in ict["identity"]], np.float32)
    face = np.zeros(NF, bool)
    face[:9409] = W[:9409] > 0.98
    A = modes[:, face].reshape(100, -1).T.astype(float)
    AtA = A.T @ A
    # prior: modes have unit spread; the tolerance is set so that no mode is pushed beyond what real people show
    noise = lambda k: np.eye(100) * (0.0004 * k) ** 2 * 300
    eth = {}
    for s in ("female", "male"):
        for a in ("baby", "child", "young", "old"):
            for e in ("african", "asian", "caucasian"):
                eth[e, s, a] = to_full(load(tg + f"macrodetails/{e}-{s}-{a}.target"))
    mean = sum(eth[e, s, "young"] for e in ("african", "asian", "caucasian") for s in ("female", "male")) / 6
    coefs = {}
    for s in ("female", "male"):
        for e in ("african", "asian", "caucasian"):
            rel = eth[e, s, "young"] - mean
            # taller people carry their head higher: shift, turn and scale are not a matter of face shape
            x = base[:NI] - base[:NI][face[:NI]].mean(0)
            M = np.zeros((NI, 3, 7))
            M[:, 0, 0] = M[:, 1, 1] = M[:, 2, 2] = 1
            M[:, :, 3] = x
            M[:, 1, 4], M[:, 2, 4], M[:, 0, 5], M[:, 2, 5], M[:, 0, 6], M[:, 1, 6] = -x[:, 2], x[:, 1], x[:, 2], -x[:, 0], -x[:, 1], x[:, 0]
            q = np.linalg.lstsq(M[face[:NI]].reshape(-1, 7), rel[face].ravel(), rcond=None)[0]
            rig_part = np.zeros((NF, 3))
            rig_part[:NI] = M @ q
            rel = rel - rig_part
            k = 1.0
            while True:
                c = np.linalg.solve(AtA + noise(k), A.T @ rel[face].ravel())
                if np.abs(c).max() < 2.2:
                    break
                k *= 1.25
            lim = np.abs(c).max()
            coefs[f"{e}-{s}"] = c
            proj = np.tensordot(c, modes, 1)
            res = rel[:NI] - proj[:NI]
            blend = W[:, None]
            new = eth[e, s, "young"].copy()
            new[:NI] = mean[:NI] + rig_part[:NI] + rel[:NI] * (1 - blend) + (proj[:NI] + 0.3 * res) * blend
            new[NI:] += R @ (new[:NI] - eth[e, s, "young"][:NI])
            print("scan projection %-9s %-6s largest weight %.2f, kept of the shape %.0f%%" % (e, s, lim, 100 * (1 - (res[face[:NI]] ** 2).sum() / (rel[face] ** 2).sum())))
            shift = new - eth[e, s, "young"]
            for a in ("young", "old", "child", "baby"):
                eth[e, s, a] = eth[e, s, a] + shift * {"young": 1, "old": 1, "child": 0.5, "baby": 0.2}[a]
    for (e, s, a), d in eth.items():
        put(f"macro/{e}-{s}-{a}", d)
    uni0 = np.zeros((NF, 3))
    for p in sorted(glob.glob(tg + "macrodetails/universal-*.target")):
        n = os.path.basename(p)[:-7]
        d = to_full(load(p))
        if n in ("universal-female-young-averagemuscle-averageweight", "universal-male-young-averagemuscle-averageweight"):
            uni0 += d / 2
        put("macro/" + n, d)
    base0 = base - uni0 - mean
    for p in sorted(glob.glob(tg + "macrodetails/height/*.target")):
        put("height/" + os.path.basename(p)[:-7], to_full(load(p)))
    for p in sorted(glob.glob(tg + "macrodetails/proportions/*.target")):
        if "-baby-" not in p:
            put("proportions/" + os.path.basename(p)[:-7], to_full(load(p)))
    # --- detail shapes, left and right as one
    for d in ("armslegs", "asym", "bodyshapes", "breast", "buttocks", "cheek", "chin", "ears", "eyebrows", "eyes", "forehead", "head", "hip", "measure", "mouth", "neck", "nose", "pelvis", "stomach", "torso"):
        for p in sorted(glob.glob(tg + d + "/*.target")):
            n = os.path.basename(p)[:-7]
            if n.startswith("r-") or n.startswith("female-child") or n.startswith("bulge") or n.startswith("female-baby"):
                continue
            x = load(p)
            if n.startswith("l-"):
                n = n[2:]
                x += load(tg + d + "/r-" + n + ".target")
            put(d + "/" + n, to_full(x))
    # --- scan identity modes and feature sliders derived from them
    for i in range(100):
        put("scan/%02d" % i, modes[i], 1e-6)
    feats, sig = features(ict)
    C = np.array([feats[k] for k in feats])
    names = list(feats)
    K = C / sig[:, None]
    # one slider step = one standard deviation of that measure, the others held mostly still
    G = K @ K.T
    D = np.linalg.solve(G + 0.12 * np.eye(len(K)), K)
    D /= (D * K).sum(1, keepdims=True)
    for n, c in zip(names, D):
        put("feature/" + n, np.tensordot(c, modes, 1), 1e-6)
    print("feature sliders", len(names), "largest mode weight %.2f" % np.abs(D).max())
    w.head["feature_modes"] = {n: [round(float(x), 4) for x in c] for n, c in zip(names, D)}
    # --- expressions
    ex = []
    eye = np.zeros(NI, bool)
    eye[21451:24591] = True
    for n, d in zip(ict["expr_names"], ict["expr"]):
        if n.startswith("Pupil"):
            continue
        d = d.copy()
        d[eye] = 0
        ex.append(str(n))
        put("expr/" + str(n), np.r_[d * sc * W[:, None], np.zeros((NM, 3))], 4e-6)
    w.head["expressions"] = ex
    w.head["targets"] = targets
    w.head["count"] = [NF, NI]
    w.head["base"] = w.add(base0.astype("<f4"))
    # --- skeleton joints and weights
    sk = json.load(open(MH + "/rigs/default.mhskel"))
    joints, bones = joint_sets(sk)
    w.head["joints"] = joints
    b, idx, wt = weights(base, skinrow, joints)
    w.head["weight_bones"] = b
    w.head["weights"] = [w.add(idx.astype(np.uint8)), w.add(np.round(wt * 65535).astype("<u2"))]
    eyes(w, base)
    surfaces(w, t, base, ict)
    w.save(OUT + "/body.mwd")


def rigid_operators(iv, base):
    """Eyes and teeth keep their shape: they follow nearby skin by shift and even scaling only."""
    parts = inner_parts()
    out = []
    lips = PIE[48:60]
    for a, b, ref_n, rot in ((21451, 23021, "eye", 0), (23021, 24591, "eye", 0), (14062, 21451, "mouth", 0)):
        if ref_n == "eye":
            c = iv[a:b].mean(0)
            d = np.linalg.norm(iv[:9409] - c, axis=1)
            ref = np.where(d < 1.75)[0]
        else:
            d = cKDTree(iv[lips]).query(iv[:9409])[0]
            ref = np.where((d < 1.2))[0]
        x = base[ref] - base[ref].mean(0)
        n = len(ref)
        # unknowns: shift (3), scale (1)
        M = np.zeros((3 * n, 4))
        for k in range(3):
            M[k::3, k] = 1
        M[:, 3] = x.ravel()
        P = np.linalg.pinv(M)
        y = base[a:b] - base[ref].mean(0)
        Q = np.zeros((3 * (b - a), 4))
        for k in range(3):
            Q[k::3, k] = 1
        Q[:, 3] = y.ravel()
        out.append(((a, b), ref, Q @ P))
    return out


def features(ict):
    """Linear measures on the scan head; each becomes a slider direction. Returns rows over the 100 modes."""
    v, M = ict["v"], ict["identity"].astype(float)
    P = PIE
    f = {}

    def lin(name, terms):
        # terms: list of (point, axis, factor); axis 0 x, 1 y, 2 z
        f[name] = sum(k * M[:, p, a] for p, a, k in terms)
    dist = lambda a, b, ax: [(b, ax, 1.0), (a, ax, -1.0)]
    near = lambda x, y, z=99: int(np.argmin(((v[:9409] - [x, y, z]) ** 2 * [1, 1, 0 if z == 99 else 1]).sum(1) - (0.02 * v[:9409, 2] if z == 99 else 0)))
    lin("face_width", dist(P[1], P[15], 0))
    lin("jaw_width", dist(P[4], P[12], 0))
    lin("chin_width", dist(P[7], P[9], 0))
    lin("face_length", dist(P[8], P[27], 1))
    lin("chin_height", dist(P[8], P[57], 1))
    lin("chin_forward", dist(P[33], P[8], 2))
    fh = near(0, 9.0)
    lin("forehead_height", dist(P[27], 1851, 1) + dist(P[27], 10527, 1))
    lin("forehead_slope", dist(1398, 1851, 2))
    lin("head_width", [(near(8.0, 8.0, 0.5), 0, 1), (near(-8.0, 8.0, 0.5), 0, -1)])
    lin("head_depth", [(1398, 2, 1), (10270, 2, -1)])
    lin("brow_ridge", [(P[19], 2, .5), (P[24], 2, .5), (P[37], 2, -.25), (P[38], 2, -.25), (P[43], 2, -.25), (P[44], 2, -.25)])
    lin("brow_height", [(P[19], 1, .5), (P[24], 1, .5), (P[37], 1, -.5), (P[44], 1, -.5)])
    lin("eye_spacing", [(P[42], 0, 1), (P[39], 0, -1)] if v[P[42], 0] > 0 else [(P[39], 0, 1), (P[42], 0, -1)])
    s = np.sign(v[P[45], 0])
    lin("eye_width", [(P[45], 0, s), (P[42], 0, -s), (P[39], 0, s), (P[36], 0, -s)])
    lin("eye_opening", [(P[43], 1, 1), (P[44], 1, 1), (P[46], 1, -1), (P[47], 1, -1), (P[37], 1, 1), (P[38], 1, 1), (P[40], 1, -1), (P[41], 1, -1)])
    lin("eye_tilt", [(P[45], 1, 1), (P[42], 1, -1), (P[36], 1, 1), (P[39], 1, -1)])
    lin("eye_depth", [(P[27], 2, 1), (P[45], 2, -.5), (P[36], 2, -.5)])
    lin("nose_length", dist(P[33], P[27], 1))
    lin("nose_width", [(P[35], 0, s), (P[31], 0, -s)])
    lin("nose_bridge", [(P[27], 2, 1), (P[42], 2, -.5), (P[39], 2, -.5)])
    lin("nose_bridge_width", [(near(1.0, 2.0), 0, 1), (near(-1.0, 2.0), 0, -1)])
    lin("nose_tip", [(P[30], 2, 1), (P[33], 2, -.5), (P[31], 2, -.25), (P[35], 2, -.25)])
    lin("nose_upturn", [(P[33], 1, -1), (P[30], 1, 1)])
    lin("nose_hump", [(P[28], 2, .5), (P[29], 2, .5), (P[27], 2, -.5), (P[30], 2, -.5)])
    lin("mouth_width", [(P[54], 0, s), (P[48], 0, -s)])
    lin("upper_lip", [(P[51], 1, 1), (P[62], 1, -1)])
    lin("lower_lip", [(P[66], 1, 1), (P[57], 1, -1)])
    lin("lip_forward", [(P[51], 2, .5), (P[57], 2, .5), (P[33], 2, -.5), (P[8], 2, -.5)])
    lin("philtrum", dist(P[51], P[33], 1))
    lin("mouth_corners", [(P[54], 1, .5), (P[48], 1, .5), (P[62], 1, -1)])
    cl, cr = near(5.2, 0.5), near(-5.2, 0.5)
    lin("cheekbones", [(cl, 2, .5), (cr, 2, .5), (cl, 0, .5), (cr, 0, -.5), (P[27], 2, -1)])
    fl, fr = near(4.6, -3.2), near(-4.6, -3.2)
    lin("cheek_fullness", [(fl, 2, .5), (fr, 2, .5), (fl, 0, .7), (fr, 0, -.7), (P[48], 2, -.5), (P[54], 2, -.5)])
    lin("ear_size", [(6844, 1, 1), (7122, 1, -1)])
    lin("ear_out", [(7222, 0, 1), (6754, 0, -1)])
    lin("asymmetry", [(P[30], 0, 1), (P[8], 0, .7), (P[62], 0, .7)])
    sig = np.array([np.sqrt((x * x).sum()) for x in f.values()])
    for (n, x), q in zip(f.items(), sig):
        print("   %-18s spread %.2f mm" % (n, q * 10 * HEAD_MM))
    return f, sig


HEAD_MM = 0.985


def joint_sets(sk):
    J, B = sk["joints"], sk["bones"]
    h = lambda b: [int(i) + NI for i in J[B[b]["head"]]]
    tl = lambda b: [int(i) + NI for i in J[B[b]["tail"]]]
    o = {"Hips": h("root"), "Spine": h("spine05"), "Chest": h("spine03"), "UpperChest": h("spine02"), "Neck": h("neck01"), "NeckTwist": h("neck03"), "Head": h("head"), "HeadTop": tl("head")}
    # Spine points: lower lumbar joint, thoracolumbar joint, mid chest
    for S, s in (("Left", ".L"), ("Right", ".R")):
        o[S + "Shoulder"] = h("clavicle" + s)
        o[S + "UpperArm"] = h("upperarm01" + s)
        o[S + "LowerArm"] = h("lowerarm01" + s)
        o[S + "Hand"] = h("wrist" + s)
        o[S + "UpperLeg"] = h("upperleg01" + s)
        o[S + "LowerLeg"] = h("lowerleg01" + s)
        o[S + "Foot"] = h("foot" + s)
        o[S + "ToeEnd"] = tl("toe1-2" + s)
        o[S + "Toes"] = sum([h("toe%d-1%s" % (i, s)) for i in (1, 2, 3)], [])
        for i, n in enumerate(("Thumb", "Index", "Middle", "Ring", "Little")):
            seg = ("Metacarpal", "Proximal", "Distal") if n == "Thumb" else ("Proximal", "Intermediate", "Distal")
            for k in range(3):
                o[S + n + seg[k]] = h("finger%d-%d%s" % (i + 1, k + 1, s))
            o[S + n + "End"] = tl("finger%d-3%s" % (i + 1, s))
    return o, None


ROLLS = {"UpperArm": ("Roll0", "Roll1", ""), "LowerArm": ("", "Roll1", "Roll2"), "UpperLeg": ("Roll0", "Roll1", "")}


def helper_weights(F, names, base, joints):
    """Spread turning about the long axis over three bones per limb and add bones that turn half way at the big joints."""
    names = list(names)
    ix = {n: i for i, n in enumerate(names)}
    J = {k: base[v].mean(0) for k, v in joints.items()}
    cols = [F[:, i].copy() for i in range(F.shape[1])]

    def bone(n):
        if n not in ix:
            ix[n] = len(names)
            names.append(n)
            cols.append(np.zeros(len(F)))
        return ix[n]
    ss = lambda x: np.clip(x, 0, 1)
    for S in ("Left", "Right"):
        # joints that turn half way
        for child, parents, helper, k in (("UpperArm", ["Shoulder", "UpperChest", "Chest"], "ShoulderHalf", 0.8), ("LowerArm", ["UpperArm"], "ElbowHalf", 0.9), ("Hand", ["LowerArm"], "WristHalf", 0.85),
                                          ("UpperLeg", ["Hips", "Spine"], "HipHalf", 0.8), ("LowerLeg", ["UpperLeg"], "KneeHalf", 0.9), ("Foot", ["LowerLeg"], "AnkleHalf", 0.8)):
            c = ix[S + child]
            ps = [ix[q] if q in ix else ix[S + q] for q in (parents if parents[0] in ("Hips",) else [S + parents[0]] + parents[1:])]
            wp = sum(cols[q] for q in ps)
            m = np.minimum(wp, cols[c]) * k
            h = bone(S + helper)
            for q in ps:
                cols[q] = cols[q] - m * cols[q] / np.maximum(wp, 1e-9)
            cols[c] = cols[c] - m
            cols[h] += 2 * m
        for seg, end in (("UpperArm", "LowerArm"), ("LowerArm", "Hand"), ("UpperLeg", "LowerLeg")):
            a, b = J[S + seg], J[S + end]
            d = b - a
            t = ((base - a) @ d) / (d @ d)
            t = ss((t - 0.08) / 0.84)
            w = cols[ix[S + seg]].copy()
            r = ROLLS[seg]
            ids = [bone(S + seg + x) for x in r]
            sh = [ss(1 - 2 * t), 1 - np.abs(2 * t - 1), ss(2 * t - 1)]
            cols[ix[S + seg]] = np.zeros(len(F))
            for i, q in zip(ids, sh):
                cols[i] = cols[i] + w * q
    return np.stack(cols, 1), names


def weights(base, skinrow, joints):
    W0 = json.load(open(MH + "/rigs/default_weights.mhw"))["weights"]
    m = {"root": "Hips", "pelvis.L": "Hips", "pelvis.R": "Hips", "spine05": "Spine", "spine04": "Spine", "spine03": "Chest", "spine02": "UpperChest", "spine01": "UpperChest", "neck01": "Neck", "neck02": "Neck", "neck03": "NeckTwist",
         "breast.L": "UpperChest", "breast.R": "UpperChest", "eye.L": "Head", "eye.R": "Head"}
    for S, s in (("Left", ".L"), ("Right", ".R")):
        m.update({"clavicle" + s: S + "Shoulder", "shoulder01" + s: S + "Shoulder", "upperarm01" + s: S + "UpperArm", "upperarm02" + s: S + "UpperArm", "lowerarm01" + s: S + "LowerArm", "lowerarm02" + s: S + "LowerArm", "wrist" + s: S + "Hand",
                  "upperleg01" + s: S + "UpperLeg", "upperleg02" + s: S + "UpperLeg", "lowerleg01" + s: S + "LowerLeg", "lowerleg02" + s: S + "LowerLeg", "foot" + s: S + "Foot"})
        for k in range(1, 5):
            m["metacarpal%d" % k + s] = S + "Hand"
        for i, n in enumerate(("Thumb", "Index", "Middle", "Ring", "Little")):
            seg = ("Metacarpal", "Proximal", "Distal") if n == "Thumb" else ("Proximal", "Intermediate", "Distal")
            for k in range(3):
                m["finger%d-%d%s" % (i + 1, k + 1, s)] = S + n + seg[k]
        for i in range(1, 6):
            for k in range(1, 4):
                m["toe%d-%d%s" % (i, k, s)] = S + "Toes"
    names = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "NeckTwist", "Head", "LeftEye", "RightEye"]
    names += sorted(set(m.values()) - set(names))
    ix = {n: i for i, n in enumerate(names)}
    M = np.zeros((NM, len(names)))
    for bone, lst in W0.items():
        n = m.get(bone, "Head")  # all remaining bones are face and tongue bones
        a = np.array(lst)
        np.add.at(M, (a[:, 0].astype(int), ix[n]), a[:, 1])
    s = M.sum(1)
    # helper points without weights: nearest body point
    none = s < 1e-6
    tr = cKDTree(base[NI:][~none])
    _, j = tr.query(base[NI:][none])
    M[none] = M[~none][j]
    M /= M.sum(1, keepdims=True)
    F = np.zeros((NF, len(names)))
    F[NI:] = M
    F[:11248] = (skinrow @ M)[:11248]
    F[:NI] /= np.maximum(F[:NI].sum(1, keepdims=True), 1e-9)
    F[11248:NI] = 0
    F[11248:NI, ix["Head"]] = 1
    F[21451:23021] = 0
    F[23021:24591] = 0
    left_first = base[21451:23021, 0].mean() > 0
    F[21451:23021, ix["LeftEye" if left_first else "RightEye"]] = 1
    F[23021:24591, ix["RightEye" if left_first else "LeftEye"]] = 1
    F, names = helper_weights(F, names, base, joints)
    o = np.argsort(-F, 1)[:, :8]
    v = np.take_along_axis(F, o, 1)
    v[v < 0.004] = 0
    v /= v.sum(1, keepdims=True)
    print("weights: points with more than 4 bones", (v[:, 4] > 0).sum(), "more than 6:", (v[:, 6] > 0).sum())
    return names, o, v


def eyes(w, base):
    """Eye centre from a sphere fit of the white; point lists so the centre can follow the sliders."""
    o = {}
    for a, b in ((21451, 22221), (23021, 23791)):
        p = base[a:b]
        back = p[:, 2] < p[:, 2].max() - 0.006
        q = p[back]
        A = np.c_[2 * q, np.ones(len(q))]
        s = np.linalg.lstsq(A, (q * q).sum(1), rcond=None)[0]
        c = s[:3]
        r = np.sqrt(s[3] + c @ c)
        side = "Left" if c[0] > 0 else "Right"
        # centre as mean of a symmetric point set plus an offset
        o[side] = {"points": [a, b], "offset": (c - p.mean(0)).tolist(), "radius": float(r), "size": float(np.linalg.norm(p - p.mean(0), axis=1).mean()), "iris": [b, b + 800]}
        ir = base[b:b + 800]
        print("eye", side, "centre", c.round(4), "radius mm %.2f" % (r * 1000), "iris z", (ir[:, 2].min() - c[2]) * 1000, (ir[:, 2].max() - c[2]) * 1000, "iris r mm", np.hypot(ir[:, 0] - c[0], ir[:, 1] - c[1]).max() * 1000, "cornea tip", (p[:, 2].max() - c[2]) * 1000)
    w.head["eyes"] = o


def surfaces(w, t, base, ict):
    f, fuv, mat, uv = t["f"], t["fuv"], t["fmat"], t["uv"].copy()
    names = [str(x) for x in t["names"]]
    out = []
    for m, n in enumerate(names):
        s = mat == m
        if n == "eye":  # the inner shell is not needed, the iris is drawn behind the cornea by the shader
            s &= ~(((f >= 22221) & (f < 23021)) | ((f >= 23791) & (f < 24591))).any(1)
        tri, tuv, _ = triangulate([list(p[p >= 0]) for p in f[s]], [list(p[p >= 0]) for p in fuv[s]])
        key = np.stack([tri.ravel(), tuv.ravel()], 1)
        u, inv = np.unique(key, axis=0, return_inverse=True)
        idx = inv.reshape(-1, 3)
        U = uv[u[:, 1]].copy()
        U[:, 0] %= 1.0 if n not in ("eye",) else 1e9
        U[:, 1] = 1 - U[:, 1]
        pos = base[u[:, 0]]
        # order for the vertex cache
        remap = mo.optimize_vertex_cache if False else None
        lods = [idx]
        for ratio in LODS[n]:
            if ratio == 0:
                lods.append(idx[:0])
                continue
            lods.append(simplify(pos, U, idx, ratio, n))
        out.append({"name": n, "verts": len(u), "point": w.add(u[:, 0].astype("<i4")), "uv": w.add(U.astype("<f4")), "lods": [[len(x)] + w.add(x[:, [0, 2, 1]].astype("<i4")) for x in lods]})
        print("%-9s points %6d triangles %s" % (n, len(u), [len(x) for x in lods]))
    tot = [sum(o["lods"][k][0] for o in out) for k in range(4)]
    print("all triangles", tot)
    w.head["surfaces"] = out


LODS = {"head": (0.42, 0.14, 0.04), "body": (0.55, 0.22, 0.07), "mouth": (0.2, 0.05, 0), "teeth": (0.2, 0.04, 0), "eye": (0.25, 0.06, 0.02), "tear": (1, 0, 0), "eyeshade": (1, 0, 0), "lash": (0.6, 0, 0)}


def simplify(pos, uv, idx, ratio, name):
    if ratio >= 1:
        return idx
    P = pos.astype(np.float32)
    nrm = vertex_normals(pos, idx).astype(np.float32)
    dst = np.zeros(idx.size, np.uint32)
    target = int(idx.size * ratio) // 3 * 3
    att = np.concatenate([uv.astype(np.float32) * 1.0, nrm], 1).astype(np.float32)
    n = mo.simplify_with_attributes(dst, idx.astype(np.uint32).ravel(), P, att, np.array([0.3, 0.3, 0.25, 0.25, 0.25], np.float32), target_index_count=target, target_error=ctypes.c_float(1.0), options=mo.SIMPLIFY_LOCK_BORDER if hasattr(mo, "SIMPLIFY_LOCK_BORDER") and name in ("head", "body") else 0)
    n = n[0] if isinstance(n, tuple) else n
    return dst[:n].reshape(-1, 3).astype(int)


if __name__ == "__main__":
    main()

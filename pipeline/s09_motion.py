"""Step 9: motion library. Reads free motion data (Quaternius UAL 1 and 2, CC0; ACCAD motion capture, CC BY 3.0),
carries it over to the bones of the program, finds ground contacts, removes foot sliding, cuts loops.

python s09_motion.py            -> app/data/motion.mwd
"""
from common import *
from s04_data import Writer
import struct
import sys
import zipfile

RIG = json.load(open(os.path.join(REPO, "pipeline", "rig.json")))
FPS = 30


# ---- quaternions, xyzw, arrays of any shape
def qmul(a, b):
    x1, y1, z1, w1 = np.moveaxis(a, -1, 0)
    x2, y2, z2, w2 = np.moveaxis(b, -1, 0)
    return np.stack([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2, w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2], -1)


qinv = lambda q: q * np.array([-1, -1, -1, 1.0])


def qrot(q, v):
    u, w = q[..., :3], q[..., 3:]
    t = 2 * np.cross(u, np.broadcast_to(v, u.shape))
    return v + w * t + np.cross(u, t)


def q2m(q):
    return np.stack([qrot(q, np.array(e, float)) for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], -1)


def m2q(m):
    m = np.asarray(m, float)
    s = m.shape[:-2]
    m = m.reshape(-1, 3, 3)
    t = np.stack([1 + m[:, 0, 0] - m[:, 1, 1] - m[:, 2, 2], 1 - m[:, 0, 0] + m[:, 1, 1] - m[:, 2, 2], 1 - m[:, 0, 0] - m[:, 1, 1] + m[:, 2, 2], 1 + m[:, 0, 0] + m[:, 1, 1] + m[:, 2, 2]], 1)
    k = t.argmax(1)
    q = np.zeros((len(m), 4))
    a = m[:, 2, 1] - m[:, 1, 2], m[:, 0, 2] - m[:, 2, 0], m[:, 1, 0] - m[:, 0, 1]
    b = m[:, 1, 0] + m[:, 0, 1], m[:, 0, 2] + m[:, 2, 0], m[:, 2, 1] + m[:, 1, 2]
    c = [(t[:, 0], b[0], b[1], a[0]), (b[0], t[:, 1], b[2], a[1]), (b[1], b[2], t[:, 2], a[2]), (a[0], a[1], a[2], t[:, 3])]
    for i in range(4):
        o = k == i
        q[o] = np.stack(c[i], 1)[o]
    q /= np.linalg.norm(q, axis=1, keepdims=True)
    return q.reshape(s + (4,))


def frame(a, s):
    """Basis with y along a and x as close to s as possible."""
    y = a / np.linalg.norm(a, axis=-1, keepdims=True)
    x = s - y * (s * y).sum(-1, keepdims=True)
    x = x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-9)
    return np.stack([x, y, np.cross(x, y)], -1)


def qmean(q):
    w, v = np.linalg.eigh(np.einsum("ni,nj->ij", q, q))
    return v[:, -1] * np.sign(v[3, -1] or 1)


def smooth_signs(q):
    q = q.copy()
    for i in range(1, len(q)):
        f = (q[i] * q[i - 1]).sum(-1) < 0
        q[i][f] *= -1
    return q


# ---- target skeleton
T = RIG["male"]
BONES = [b for b in T if b != "Root" and "Eye" not in b]


def order(b, seen=[]):
    p = T[b]["parent"]
    if p and p != "Root" and p not in seen:
        order(p, seen)
    if b not in seen:
        seen.append(b)
    return seen


_o = []
for b in BONES:
    order(b, _o)
BONES = _o
IX = {b: i for i, b in enumerate(BONES)}
PAR = [IX.get(T[b]["parent"], -1) for b in BONES]
OFF = np.array([T[b]["pos"] for b in BONES], float)
REST = np.array([T[b]["rot"] for b in BONES], float)
GREST = np.array([T[b]["grot"] for b in BONES], float)
GPOS = np.array([T[b]["gpos"] for b in BONES], float)
HIP = GPOS[IX["LeftUpperLeg"]][1]


def fk(rot, pos):
    """Local rotations (n, bones, 4) and hips position -> global rotations and positions."""
    g, p = np.zeros_like(rot), np.zeros(rot.shape[:2] + (3,))
    for i in range(len(BONES)):
        if PAR[i] < 0:
            g[:, i], p[:, i] = rot[:, i], pos
        else:
            k = PAR[i]
            g[:, i] = qmul(g[:, k], rot[:, i])
            p[:, i] = p[:, k] + qrot(g[:, k], OFF[i])
    return g, p


def to_local(g):
    r = np.zeros_like(g)
    for i in range(len(BONES)):
        r[:, i] = g[:, i] if PAR[i] < 0 else qmul(qinv(g[:, PAR[i]]), g[:, i])
    return r


# relaxed fingers where the source has none
def relaxed():
    """Turn of every finger bone (x bends, z spreads) of a hand at rest."""
    o = {}
    for s, m in (("Left", 1), ("Right", -1)):
        for f, a, b, c, sp in (("Index", 24, 30, 14, 3), ("Middle", 31, 36, 17, 0), ("Ring", 35, 39, 18, -3), ("Little", 36, 36, 17, -7)):
            o[s + f + "Proximal"], o[s + f + "Intermediate"], o[s + f + "Distal"] = (a, 0, 0), (b, 0, 0), (c, 0, 0)
        o[s + "ThumbProximal"], o[s + "ThumbDistal"] = (14, 0, 0), (18, 0, 0)
    return o


# ---- Quaternius
def read_glb(z, n):
    b = zipfile.ZipFile(z).read(n)
    l = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + l]), b[20 + l + 8:]


def acc(g, b, i):
    a = g["accessors"][i]
    v = g["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    assert a["componentType"] == 5126
    return np.frombuffer(b, "<f4", a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n).astype(float)


def ual_names(first):
    m = {}
    for s, S in (("L", "Left"), ("R", "Right")):
        l = s.lower()
        if first:
            q = {"shoulder": "Shoulder", "upper_arm": "UpperArm", "forearm": "LowerArm", "hand": "Hand", "thigh": "UpperLeg", "shin": "LowerLeg", "foot": "Foot", "toe": "Toes"}
            m.update({"DEF-%s.%s" % (a, s): S + b for a, b in q.items()})
            fn = lambda f, i: "DEF-%s.0%d.%s" % ({"thumb": "thumb"}.get(f, "f_" + f), i, s)
        else:
            q = {"clavicle": "Shoulder", "upperarm": "UpperArm", "lowerarm": "LowerArm", "hand": "Hand", "thigh": "UpperLeg", "calf": "LowerLeg", "foot": "Foot", "ball": "Toes"}
            m.update({"%s_%s" % (a, l): S + b for a, b in q.items()})
            fn = lambda f, i: "%s_0%d_%s" % (f, i, l)
        for f, F in (("index", "Index"), ("middle", "Middle"), ("ring", "Ring"), ("pinky", "Little"), ("thumb", "Thumb")):
            for i, seg in enumerate(("Metacarpal", "Proximal", "Distal") if f == "thumb" else ("Proximal", "Intermediate", "Distal")):
                m[fn(f, i + 1)] = S + F + seg
    m.update({"DEF-hips": "Hips", "DEF-spine.001": "Spine", "DEF-spine.002": "Chest", "DEF-spine.003": "UpperChest", "DEF-neck": "Neck", "DEF-head": "Head"} if first else
             {"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest", "neck_01": "Neck", "Head": "Head"})
    return m


class Ual:
    def __init__(s, z, n, first):
        s.g, s.b = read_glb(z, n)
        N = s.g["nodes"]
        s.par = {c: i for i, x in enumerate(N) for c in x.get("children", [])}
        s.names = ual_names(first)
        s.id = {v: i for i, x in enumerate(N) for v in [s.names.get(x.get("name"))] if v}
        s.rest = [(np.array(x.get("rotation", [0, 0, 0, 1.0])), np.array(x.get("translation", [0, 0, 0.0]))) for x in N]
        s.root = [i for i, x in enumerate(N) if x.get("name") == "root"][0]
        s.clips = {a["name"]: a for a in s.g["animations"]}
        g, p = s.pose({}, 1)
        s.g0, s.p0 = g, p

    def pose(s, ch, n):
        g, p = {}, {}

        def get(i):
            if i in g:
                return
            r = ch.get((i, "rotation"), np.tile(s.rest[i][0], (n, 1)))
            t = ch.get((i, "translation"), np.tile(s.rest[i][1], (n, 1)))
            if i in s.par:
                k = s.par[i]
                get(k)
                g[i] = qmul(g[k], r)
                p[i] = p[k] + qrot(g[k], t)
            else:
                g[i], p[i] = r, t
        for i in list(s.id.values()) + [s.root]:
            get(i)
        return g, p

    def clip(s, name):
        a = s.clips[name]
        end = max(s.g["accessors"][q["input"]]["max"][0] for q in a["samplers"])
        n = max(2, int(round(end * FPS)) + 1)
        t = np.linspace(0, end, n)
        ch = {}
        for c in a["channels"]:
            path = c["target"]["path"]
            if path == "scale":
                continue
            q = a["samplers"][c["sampler"]]
            k, v = acc(s.g, s.b, q["input"])[:, 0], acc(s.g, s.b, q["output"])
            if path == "rotation":
                v = smooth_signs(v)
            v = np.stack([np.interp(t, k, v[:, j]) for j in range(v.shape[1])], 1)
            if path == "rotation":
                v /= np.linalg.norm(v, axis=1, keepdims=True)
            ch[(c["target"]["node"], path)] = v
        g, p = s.pose(ch, n)
        G = np.tile(GREST, (n, 1, 1))
        for b in BONES:
            if b in s.id:
                i = s.id[b]
                G[:, IX[b]] = qmul(qmul(g[i], qinv(s.g0[i])), GREST[IX[b]])
        mid = lambda P: (P[s.id["LeftUpperLeg"]] + P[s.id["RightUpperLeg"]]) / 2
        k = HIP / mid(s.p0)[0, 1]
        return finish_pose(G, mid(p) * k)


def finish_pose(G, mid):
    """Hips placed so that the middle of both hip joints is at mid."""
    m0 = (GPOS[IX["LeftUpperLeg"]] + GPOS[IX["RightUpperLeg"]]) / 2 - GPOS[IX["Hips"]]
    loc = qrot(qinv(GREST[IX["Hips"]]), m0)
    pos = mid - qrot(G[:, IX["Hips"]], loc)
    return smooth_signs(to_local(G)), pos


# ---- ACCAD
class Bvh:
    def __init__(s, text):
        l = text.split("MOTION")
        s.name, s.par, s.off, s.ch, st, end = [], [], [], [], [], False
        for w in (x.split() for x in l[0].splitlines()):
            if not w:
                continue
            if w[0] in ("ROOT", "JOINT", "End"):
                st.append(len(s.name))
                s.par.append(st[-2] if len(st) > 1 else -1)
                s.name.append(w[1] if w[0] != "End" else s.name[st[-2]] + "End")
                s.off.append(None); s.ch.append([])
            elif w[0] == "OFFSET":
                s.off[st[-1]] = [float(x) for x in w[1:4]]
            elif w[0] == "CHANNELS":
                s.ch[st[-1]] = w[2:]
            elif w[0] == "}":
                st.pop()
        rows = [r for r in l[1].strip().splitlines()]
        s.dt = float(rows[1].split(":")[1])
        s.data = np.array([[float(x) for x in r.split()] for r in rows[2:] if r.strip()])
        s.id = {n: i for i, n in enumerate(s.name)}

    def pose(s):
        n = len(s.data)
        g, p, c = [], [], 0
        for i in range(len(s.name)):
            r = np.tile([0, 0, 0, 1.0], (n, 1))
            t = np.tile(np.array(s.off[i]), (n, 1))
            for ch in s.ch[i]:
                v = s.data[:, c]
                c += 1
                k = "XYZ".index(ch[0])
                if "pos" in ch:
                    t[:, k] = v
                else:
                    q = np.zeros((n, 4))
                    q[:, k], q[:, 3] = np.sin(np.radians(v) / 2), np.cos(np.radians(v) / 2)
                    r = qmul(r, q)
            if s.par[i] < 0:
                g.append(r); p.append(t)
            else:
                g.append(qmul(g[s.par[i]], r))
                p.append(p[s.par[i]] + qrot(g[s.par[i]], t))
        return np.stack(g, 1), np.stack(p, 1) / 100


MAP = {"Hips": "Hips", "ToSpine": "Spine", "Spine": "Chest", "Spine1": "UpperChest", "Neck": "Neck", "Head": "Head"}
for S in ("Left", "Right"):
    MAP.update({S + "Shoulder": S + "Shoulder", S + "Arm": S + "UpperArm", S + "ForeArm": S + "LowerArm", S + "Hand": S + "Hand", S + "UpLeg": S + "UpperLeg", S + "Leg": S + "LowerLeg", S + "Foot": S + "Foot", S + "ToeBase": S + "Toes"})
E_ = lambda *v: np.array(v, float)


class Accad:
    def __init__(s, who):
        s.z = zipfile.ZipFile(RAW + "/accad/%s.zip" % who)
        s.who = who
        s.files = {n[:-4].split("_", 1)[1]: n for n in s.z.namelist() if n.endswith(".bvh")}
        pick = [n for n in s.files if any(k in n for k in ("_Stand", "Walk1", "_Walk", "C03_Run", "C3_Run", "PickUp", "PickupBox", "Swing"))][:40]
        poses = [Bvh(s.z.read(s.files[n]).decode("latin1")) for n in pick if "To" not in n or "Pick" in n][:14]
        s.b = poses[0]
        G, P = zip(*[q.pose() for q in poses])
        G, P = np.concatenate(G), np.concatenate(P)
        I = s.b.id
        s.cal = {}
        # joints that hinge: one fixed axis per bone, found where the limb is bent
        for S in ("Left", "Right"):
            for up, lo, end in ((S + "Arm", S + "ForeArm", S + "Hand"), (S + "UpLeg", S + "Leg", S + "Foot")):
                a, b = P[:, I[lo]] - P[:, I[up]], P[:, I[end]] - P[:, I[lo]]
                h = np.cross(a / np.linalg.norm(a, axis=1, keepdims=True), b / np.linalg.norm(b, axis=1, keepdims=True))
                w = np.linalg.norm(h, axis=1)
                ok = w > np.percentile(w, 60)
                for j, v in ((up, a), (lo, b)):
                    ax = qrot(qinv(G[ok, I[j]]), h[ok]).mean(0)
                    al = qrot(qinv(G[:, I[j]]), v).mean(0)
                    s.cal[j] = frame(al, ax)
                    s.spread = np.degrees(np.arccos(np.clip((qrot(qinv(G[ok, I[j]]), h[ok]) / w[ok][:, None]) @ (ax / np.linalg.norm(ax)), -1, 1))).mean()
        # everything else is measured against quiet standing
        st = [n for n in s.files if n.endswith("1_Stand")][0]
        g, p = Bvh(s.z.read(s.files[st]).decode("latin1")).pose()
        i0 = slice(5, 40)
        lat = (p[i0, I["LeftUpLeg"]] - p[i0, I["RightUpLeg"]]).mean(0)
        yaw = np.arctan2(-lat[2], lat[0])
        s.yaw0 = E_(0, np.sin(yaw / 2), 0, np.cos(yaw / 2))
        s.ref = {n: qmul(qinv(qmean(g[i0, I[n]])), s.yaw0) for n in MAP if n in I}
        for S in ("Left", "Right"):       # feet point where they point
            d = (p[i0, I[S + "ToeBase"]] - p[i0, I[S + "Foot"]]).mean(0)
            y = np.arctan2(d[0], d[2])
            s.ref[S + "Foot"] = qmul(qinv(qmean(g[i0, I[S + "Foot"]])), E_(0, np.sin(y / 2), 0, np.cos(y / 2)))
            s.ref[S + "ToeBase"] = qmul(qinv(qmean(g[i0, I[S + "ToeBase"]])), E_(0, np.sin(y / 2), 0, np.cos(y / 2)))
            s.wrist = getattr(s, "wrist", {})
            s.wrist[S] = qmean(qmul(qinv(G[:, I[S + "ForeArm"]]), G[:, I[S + "Hand"]]))
        s.leg = np.mean([np.linalg.norm(P[:, I[a]] - P[:, I[b]], axis=1).mean() for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"))]) * 2
        s.k = (np.linalg.norm(OFF[IX["LeftLowerLeg"]]) + np.linalg.norm(OFF[IX["LeftFoot"]])) / s.leg
        m = (p[i0, I["LeftUpLeg"]] + p[i0, I["RightUpLeg"]]).mean(0) / 2
        s.ground = m[1] * s.k - HIP + 0.004

    def clip(s, name):
        b = Bvh(s.z.read(s.files[name]).decode("latin1"))
        g, p = b.pose()
        n = len(g)
        I = b.id
        G = np.tile(GREST, (n, 1, 1))
        t_rest = {"Arm": E_(1, 0, 0), "ForeArm": E_(1, 0, 0), "UpLeg": E_(0, -1, 0), "Leg": E_(0, -1, 0)}
        for src, dst in MAP.items():
            if src not in I:
                continue
            q = g[:, I[src]]
            if src in s.cal:
                S = "Left" if src.startswith("Left") else "Right"
                kind = src[len(S):]
                a = t_rest[kind] * ((1 if S == "Left" else -1) if "Arm" in kind else 1)
                h = E_(0, -1 if S == "Left" else 1, 0) if "Arm" in kind else E_(1, 0, 0)
                c = qmul(q, m2q(s.cal[src]))
                G[:, IX[dst]] = qmul(c, qmul(qinv(m2q(frame(a, h))), GREST[IX[dst]]))
            elif src.endswith("Hand"):
                S = src[:-4]
                f = IX[S + "LowerArm"]
                rel = qmul(qmul(qinv(g[:, I[S + "ForeArm"]]), q), qinv(np.broadcast_to(s.wrist[S], q.shape)))     # in the axes of the source forearm
                w = qmul(qmul(g[:, I[S + "ForeArm"]], rel), qinv(g[:, I[S + "ForeArm"]]))
                G[:, IX[dst]] = qmul(w, qmul(G[:, f], qmul(qinv(GREST[f]), GREST[IX[dst]])))
            else:
                G[:, IX[dst]] = qmul(qmul(q, s.ref[src]), GREST[IX[dst]])
        rel = relaxed()
        for b_ in BONES:
            i = IX[b_]
            if b_ in rel:
                x = np.radians(np.array(rel[b_], float)) / 2
                e = np.r_[x, np.sqrt(max(1 - (x ** 2).sum(), 0))]
                G[:, i] = qmul(qmul(G[:, PAR[i]], REST[i]), np.broadcast_to(e / np.linalg.norm(e), (n, 4)))
            elif PAR[i] >= 0 and b_ not in MAP.values():
                G[:, i] = qmul(G[:, PAR[i]], REST[i])
        mid = (p[:, I["LeftUpLeg"]] + p[:, I["RightUpLeg"]]) / 2 * s.k
        mid[:, 1] -= s.ground
        r, pos = finish_pose(G, mid)
        r, pos = resample(r, pos, b.dt)
        return calm(r), calm(pos)


def resample(r, pos, dt):
    n = len(r)
    if abs(dt * FPS - 1) < 0.02:
        return r, pos
    t = np.arange(0, (n - 1) * dt, 1 / FPS) / dt
    i = np.minimum(t.astype(int), n - 2)
    f = (t - i)
    q = r[i] * (1 - f)[:, None, None] + r[i + 1] * f[:, None, None]
    return q / np.linalg.norm(q, axis=-1, keepdims=True), pos[i] * (1 - f)[:, None] + pos[i + 1] * f[:, None]


def calm(x):
    """Light smoothing against marker noise."""
    if len(x) < 7:
        return x
    y = np.concatenate([x[:1]] * 2 + [x] + [x[-1:]] * 2)
    k = np.array([-3, 12, 17, 12, -3]) / 35
    o = sum(k[i] * y[i:len(x) + i] for i in range(5))
    return o / np.linalg.norm(o, axis=-1, keepdims=True) if x.shape[-1] == 4 else o


# ---- ground contact
A_Y, T_Y = GPOS[IX["LeftFoot"]][1], GPOS[IX["LeftToes"]][1]


def runs(m, least=3, gap=2):
    m = m.copy()
    least, gap = least * (FPS // 30), gap * (FPS // 30)
    for val, l in ((False, gap), (True, least)):
        i = 0
        while i < len(m):
            j = i
            while j < len(m) and m[j] == m[i]:
                j += 1
            if m[i] == val and j - i < l and i > 0 and j < len(m):
                m[i:j] = not val
            i = j
    return m


def segments(m):
    d = np.diff(np.r_[0, m.astype(int), 0])
    return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))


def sole(g, S):
    """Lowest point of the sole below the ankle, for the turn of foot and toes: heel, ball, tip."""
    f, t = IX[S + "Foot"], IX[S + "Toes"]
    F, O = qmul(g[:, f], qinv(GREST[f])), qmul(g[:, t], qinv(GREST[t]))
    ball = GPOS[t] - GPOS[f]
    y = [qrot(F, np.array([x, -A_Y, -0.05]))[:, 1] for x in (-0.02, 0.02)]
    b = qrot(F, ball)
    for x in (-0.03, 0.03):
        y.append(b[:, 1] + qrot(F, np.array([x, -T_Y, 0.0]))[:, 1])
    y.append(b[:, 1] + qrot(O, np.array([0, -T_Y, 0.055]))[:, 1])
    return np.min(y, 0)


def foot_bias(r):
    """How foot and toes of a recording are turned while the person stands flat: the marks were never put on exactly."""
    out = {}
    r = r.copy()
    for part in ("Foot", "Toes"):
        for S in ("Left", "Right"):
            k = IX[S + part]
            g, _ = fk(r, np.zeros((len(r), 3)))
            u = np.median(qrot(qinv(qmul(g[:, k], qinv(GREST[k]))), E_(0, 1, 0)), 0)
            u /= np.linalg.norm(u)
            ang = np.arccos(np.clip(u[1], -1, 1))
            ax = np.cross([0, 1, 0], u)
            ax /= max(np.linalg.norm(ax), 1e-9)
            ang = min(ang, np.radians(22))
            out[k] = qmul(qmul(qinv(GREST[k]), np.r_[ax * np.sin(ang / 2), np.cos(ang / 2)]), GREST[k])
            r[:, k] = qmul(r[:, k], np.broadcast_to(out[k], r[:, k].shape))
            print("   %s%s turned by %.1f degrees" % (S, part, np.degrees(ang)))
    return out


def unbias(r, b):
    r = r.copy()
    for k, q in b.items():
        r[:, k] = qmul(r[:, k], np.broadcast_to(q, r[:, k].shape))
    return r


def soft(x, k):
    """Smoothing over about a sixth of a second at any frame rate (k: weights at 30 frames per second)."""
    k = np.array(k, float)
    m = max(1, FPS // 30)
    if m > 1:
        i = np.arange(-(len(k) // 2) * m, len(k) // 2 * m + 1) / m
        k = np.interp(i, np.arange(len(k)) - len(k) // 2, k)
    k /= k.sum()
    h = len(k) // 2
    p = np.concatenate([x[:1]] * h + [x] + [x[-1:]] * h)
    return sum(k[j] * p[j:len(x) + j] for j in range(len(k)))


def flatten(r, S, on):
    """A foot that carries weight lies flat: small tilts of foot and toes go, a real heel lift stays."""
    w = soft(on.astype(float), [1, 2, 3, 2, 1])
    for part, a0, a1 in (("Foot", 4, 20), ("Toes", 6, 30)):
        k = IX[S + part]
        g, _ = fk(r, np.zeros((len(r), 3)))
        R = qmul(g[:, k], qinv(GREST[k]))
        up = qrot(R, E_(0, 1, 0))
        ang = np.degrees(np.arccos(np.clip(up[:, 1], -1, 1)))
        t = np.clip((ang - a0) / (a1 - a0), 0, 1)
        back = np.radians(ang) * w * (1 - t * t * (3 - 2 * t))
        ax = np.cross(up, E_(0, 1, 0))
        ax /= np.maximum(np.linalg.norm(ax, axis=1, keepdims=True), 1e-9)
        q = np.c_[ax * np.sin(back / 2)[:, None], np.cos(back / 2)]
        r[:, k] = qmul(qinv(g[:, PAR[k]]), qmul(q, g[:, k]))


def feet(r, pos, vel=np.zeros(3), loop=False, ground=True):
    """Finds contacts and moves the ankles so planted feet stay put. vel: speed of the root for clips made on the spot."""
    if ground:
        g, p = fk(r, pos)
        y = np.minimum(p[:, IX["LeftToes"], 1], p[:, IX["RightToes"], 1]) - T_Y
        a = np.minimum(p[:, IX["LeftFoot"], 1], p[:, IX["RightFoot"], 1]) - A_Y
        low = np.percentile(np.minimum(y, a), 12)
        if abs(low) < 0.09:
            pos = pos - E_(0, low, 0)
    n = len(r)
    t = np.arange(n)[:, None] / FPS
    g, p = fk(r, pos)
    ank, con = [], []
    for S in ("Left", "Right"):
        A, B = p[:, IX[S + "Foot"]] + vel * t, p[:, IX[S + "Toes"]] + vel * t
        # one leg of a recording can stand higher than the other: each foot gets its own ground
        own = np.percentile(np.minimum(A[:, 1] - A_Y, B[:, 1] - T_Y), 8 if loop else 15) if ground else 0.0
        own = own if abs(own) < (0.13 if loop else 0.07) else 0.0
        A[:, 1] -= own
        B[:, 1] -= own
        sp = lambda q: np.linalg.norm(np.gradient(q, axis=0) * FPS, axis=1)
        va, vb = sp(A), sp(B)
        fast = max(0.65, 0.36 * np.linalg.norm(vel + [1, 0, 1] * (pos[-1] - pos[0]) * FPS / n))      # runners roll over the foot
        heel = runs((A[:, 1] < A_Y + 0.035) & (va < fast))
        toe = runs((B[:, 1] < T_Y + 0.030) & (vb < fast))
        flatten(r, S, heel | toe)
        g, p = fk(r, pos)
        p[:, [IX[S + "Foot"], IX[S + "Toes"]], 1] -= own
        A, B = p[:, IX[S + "Foot"]] + vel * t, p[:, IX[S + "Toes"]] + vel * t
        cor, w = np.zeros((n, 3)), np.zeros(n)
        for m, q, y0 in ((toe, B, T_Y), (heel, A, A_Y)):
            for a, b in segments(m):
                lock = np.median(q[a:b], 0)
                lock[1] = y0
                c = lock - q[a:b]
                e = np.ones(b - a)
                k = min(3 * (FPS // 30), (b - a) // 2)
                if k and a > 0:
                    e[:k] = np.linspace(0.3, 1, k + 1)[:-1]
                if k and b < n:
                    e[-k:] = np.minimum(e[-k:], np.linspace(1, 0.3, k + 1)[1:])
                cor[a:b] += c * e[:, None]
                w[a:b] += e
        m = w > 0
        cor[m] /= w[m][:, None]
        full = np.where(m)[0]
        if len(full):
            i = np.arange(n)
            c2 = np.stack([np.interp(i, full, cor[full, k]) for k in range(3)], 1)
            near = np.min(np.abs(i[:, None] - full[None]), 1)
            cor = np.where(m[:, None], cor, c2 * np.exp(-(near / FPS * 7.5) ** 2)[:, None])
            cor = soft(cor, [1, 2, 3, 2, 1])
        a = p[:, IX[S + "Foot"]] + cor
        # the sole itself stands on the ground: turned foot and all, never below it
        y = a[:, 1] + sole(g, S)
        c, n_ = -y, len(y)
        on = heel | toe
        full = np.where(on)[0]
        if len(full):
            i = np.arange(n_)
            near = np.min(np.abs(i[:, None] - full[None]), 1)
            c = np.where(on, c, np.interp(i, full, c[full]) * np.exp(-(near / FPS * 6.0) ** 2))
            c = np.clip(c, -0.07, 0.07)
        else:
            c = np.zeros(n_)
        c += np.maximum(0, -(y + c))
        s_ = soft(c, [1, 2, 1])
        a[:, 1] += np.where(on, c, np.maximum(s_, -y))
        ank.append(a)
        con.append(np.clip(heel * 1 + toe * 2, 0, 3))
    return pos, np.stack(ank, 1), np.stack(con, 1)


def turn(r, pos, yaw):
    q = E_(0, np.sin(yaw / 2), 0, np.cos(yaw / 2))
    r = r.copy()
    r[:, 0] = qmul(np.broadcast_to(q, r[:, 0].shape), r[:, 0])
    return r, qrot(np.broadcast_to(q, pos.shape[:1] + (4,)), pos)


def heading(r):
    f = qrot(qmul(r[:, 0], qinv(GREST[0])), E_(0, 0, 1))
    return np.arctan2(f[:, 0], f[:, 2])


def straighten(r, pos, by="move"):
    """Start at the origin, looking (or moving) along +Z."""
    d = pos[-1] - pos[0]
    far = np.hypot(d[0], d[2])
    y = np.arctan2(d[0], d[2]) if by == "move" and far > 0.5 else np.median(heading(r[:8]))
    if by == "back":
        y = np.arctan2(-d[0], -d[2])
    r, pos = turn(r, pos, -y)
    return r, pos - pos[0] * [1, 0, 1]


def cut_loop(r, pos, side=False):
    """One or two whole cycles out of steady walking, joined without a jump."""
    g, p = fk(r, pos)
    rel = p[:, :22] - p[:, :1]
    v = np.gradient(rel, axis=0) * 0.25 * FPS / 10
    n = len(r)
    best = None
    x = p[:, IX["LeftFoot"], 2] - p[:, IX["RightFoot"], 2] if not side else p[:, IX["LeftFoot"], 0] - p[:, IX["RightFoot"], 0]
    f = np.abs(np.fft.rfft(x - x.mean(), 512))
    f[:3] = 0
    T0 = 512 / f.argmax()
    for a in range(2, n):
        for c in (1,):
            for b in range(int(a + T0 * c * 0.88), int(a + T0 * c * 1.12) + 1):
                if b >= n - 1:
                    break
                e = np.linalg.norm(rel[a] - rel[b], axis=1).mean() + np.linalg.norm(v[a] - v[b], axis=1).mean() * 0.5
                e -= 0.002 * (c - 1)
                if best is None or e < best[0]:
                    best = (e, a, b, c)
    e, a, b, c = best
    return (*close_cut(r, pos, a, b, side), c, e)


def close_cut(r, pos, a, b, side=False):
    """Frames a to b as a loop made on the spot -> turns, places, speed"""
    r, pos = r[a:b + 1].copy(), pos[a:b + 1].copy()
    m = b - a
    # spread what is missing at the joint over the whole cycle
    w = (np.arange(m + 1) / m)[:, None]
    d = pos[-1] - pos[0]
    y = np.arctan2(d[0], d[2]) if not side else np.median(heading(r))
    r, pos = turn(r, pos, -y)
    d = pos[-1] - pos[0]
    vel = d / m * FPS
    vel[1] = 0
    if side:
        vel[2] = 0
    pos -= w * (d - vel * m / FPS)
    pos -= vel * (np.arange(m + 1)[:, None] / FPS)
    pos -= pos.mean(0) * [1, 0, 1]
    q = qmul(qinv(r[-1]), r[0])
    q *= np.sign(q[:, 3:] + 1e-12)
    ang = 2 * np.arccos(np.clip(q[:, 3], -1, 1))
    ax = q[:, :3] / np.maximum(np.linalg.norm(q[:, :3], axis=1, keepdims=True), 1e-9)
    for i in range(m + 1):
        h = ang * (i / m) / 2
        r[i] = qmul(r[i], np.c_[ax * np.sin(h)[:, None], np.cos(h)])
    return smooth_signs(r), pos, vel


def feet_loop(r, pos, vel):
    """Contacts of a loop: three rounds, the middle one counts."""
    m = len(r) - 1
    R = np.concatenate([r[:m], r[:m], r[:m + 1]])
    X = np.concatenate([pos[:m], pos[:m], pos[:m + 1]])
    R = smooth_signs(R)
    p2, ank, con = feet(R, X, vel, True)
    s = slice(m, 2 * m + 1)
    r[:] = R[s]
    a = ank[s] - 0
    return p2[s], a, con[s]


def spot_speed(r, pos):
    """How fast the ground runs below a loop made on the spot."""
    g, p = fk(r, pos)
    v = []
    for S in ("Left", "Right"):
        q = p[:, IX[S + "Toes"]]
        d = np.gradient(q, axis=0) * FPS
        low = q[:, 1] < np.percentile(q[:, 1], 35)
        v.append(d[low])
    v = np.concatenate(v)
    o = -np.median(v, 0)
    o[1] = 0
    return o if np.linalg.norm(o) > 0.25 else np.zeros(3)


# ---- which clips
UAL1 = {"Idle_Loop": "idle", "Idle_Talking_Loop": "talk", "Idle_Torch_Loop": "idle_torch", "Walk_Loop": "walk_easy", "Walk_Formal_Loop": "walk_formal", "Jog_Fwd_Loop": "jog", "Sprint_Loop": "sprint", "Crouch_Idle_Loop": "crouch_idle", "Crouch_Fwd_Loop": "crouch_walk",
        "Sitting_Enter": "sit_down", "Sitting_Idle_Loop": "sit", "Sitting_Talking_Loop": "sit_talk", "Sitting_Exit": "stand_up", "Interact": "reach", "PickUp_Table": "pick_up_table", "Fixing_Kneeling": "kneel_work", "Death01": "fall_dead", "Hit_Chest": "hit_chest", "Hit_Head": "hit_head",
        "Jump_Start": "jump_start", "Jump_Loop": "jump_air", "Jump_Land": "jump_land", "Roll": "roll", "Push_Loop": "push", "Pistol_Idle_Loop": "pistol_idle", "Pistol_Aim_Neutral": "pistol_aim", "Pistol_Aim_Up": "pistol_aim_up", "Pistol_Aim_Down": "pistol_aim_down", "Pistol_Shoot": "pistol_shoot", "Pistol_Reload": "pistol_reload",
        "Punch_Jab": "jab", "Punch_Cross": "cross", "Dance_Loop": "dance", "Driving_Loop": "drive", "Swim_Fwd_Loop": "swim", "Swim_Idle_Loop": "tread_water", "Sword_Attack": "sword_swing", "Sword_Idle": "sword_idle"}
UAL2 = {"Idle_FoldArms_Loop": "arms_folded", "Idle_TalkingPhone_Loop": "phone", "Idle_No_Loop": "shake_head", "Yes": "nod", "Idle_Rail_Loop": "lean_rail", "Idle_Rail_Call": "call_out", "Consume": "eat", "Chest_Open": "open_chest", "ClimbUp_1m_RM": "climb_up", "OverhandThrow": "throw", "Walk_Carry_Loop": "walk_carry", "LayToIdle": "get_up", "Hit_Knockback": "knocked_back",
        "Farm_Harvest": "harvest", "Farm_PlantSeed": "plant", "Farm_Watering": "water_plants", "TreeChopping_Loop": "chop", "Slide_Start": "slide_start", "Slide_Loop": "slide", "Slide_Exit": "slide_exit", "Melee_Hook": "hook", "Zombie_Idle_Loop": "zombie_idle", "Zombie_Walk_Fwd_Loop": "zombie_walk", "Zombie_Scratch": "zombie_scratch"}
# name in the library: (file, kind). loop: steady cycle, shot: once, idle: on the spot, closed with a soft joint
AC = {
    "Female1": {"walk_w": ("B03_Walk1", "loop"), "run_w": ("C03_Run", "loop"), "walk_back_w": ("B05_WalkBackwards", "loop"), "run_back_w": ("C07_RunBackwards", "loop"), "step_left_w": ("B22_SideStepLeft", "side"), "step_right_w": ("B23_SideStepRight", "side"), "stand_w": ("A01_Stand", "idle"), "sway_w": ("A02_Sway", "idle"), "look_around_w": ("A04_Look", "shot"),
                "wait_w": ("D2_Wait", "shot"), "gestures_w": ("D3_ConversationGestures", "shot"), "start_walk_w": ("B01_StandToWalk", "shot"), "stop_walk_w": ("B02_WalkToStand", "shot"), "walk_turn_left_w": ("B09_WalkTurnLeft90", "shot"), "walk_turn_right_w": ("B12_WalkTurnRight90", "shot"), "walk_turn_around_w": ("B15_WalkTurnAround180", "shot"),
                "pick_up_box_w": ("A05_PickUpBox", "shot"), "walk_box_w": ("B20_WalkWithBox", "loop"), "crouch_w": ("A07_Crouch", "shot"), "lie_down_w": ("A08_CrouchToLie", "shot"), "rise_w": ("A10_LieToCrouch", "shot"), "skip_w": ("A13_Skipping", "shot"), "run_stop_w": ("C02_RunToStand", "shot"), "walk_to_run_w": ("C05_WalkToRun", "shot"), "hop_w": ("B17_WalkToHopToWalk1", "shot")},
    "Male1": {"walk_m": ("B3_Walk", "loop"), "run_m": ("C03_Run", "loop"), "walk_back_m": ("B6_WalkBackwards", "loop"), "step_left_m": ("B22_SideStepLeft", "side"), "step_right_m": ("B23_SideStepRight", "side"), "stand_m": ("A1_Stand", "idle"), "sway_m": ("A2_Sway", "idle"), "swing_arms": ("A3_SwingArms", "shot"), "look_around_m": ("A4_LookAround", "shot"),
              "start_walk_m": ("B1_StandToWalk", "shot"), "stop_walk_m": ("B2_WalkToStand", "shot"), "start_run_m": ("C01_StandToRun", "shot"), "stop_run_m": ("C02_RunToStand", "shot"), "walk_turn_left_m": ("B9_WalkToTurnLeft90", "shot"), "walk_turn_right_m": ("B12_WalkTurnRight90", "shot"), "walk_turn_around_m": ("B15_WalkTurnAround", "shot"), "run_turn_left_m": ("C11_RunTurnLeft90", "shot"), "run_turn_right_m": ("C14_RunTurnRight90", "shot"), "run_turn_around_m": ("C17_RunTurnAround", "shot"),
              "pick_up_box_m": ("A5_PickUpBox", "shot"), "lift_box_m": ("A6_LiftBox", "shot"), "walk_box_m": ("B20_WalkWithBox", "loop"), "crouch_m": ("A7_Crouch", "shot"), "lie_down_m": ("A8_CrouchToLie", "shot"), "rise_m": ("A10_LieToCrouch", "shot"), "crawl": ("A11_CrawlForward", "shot"), "run_jump_m": ("C20_Run2Jump2Walk", "shot"), "walk_to_run_m": ("C05_WalkToRun", "shot")},
    "Male2": {"walk_m2": ("B3_Walk", "loop"), "run_m2": ("C3_Run", "loop"), "walk_back_m2": ("B5_WalkBackwards", "loop"), "stand_m2": ("A1_Stand", "idle"), "look_around_m2": ("A4_LookAround", "shot"), "ready": ("D1_StandToReady", "shot"), "victory": ("D9_Victory1", "shot"), "bow": ("D7_WalkToBow", "shot"), "kick_front": ("G2_FrontKick", "shot"), "kick_round": ("G8_RoundhouseLeft", "shot"), "punch_jab": ("E1_JabLeft", "shot"), "punch_cross": ("E4_CrossRight", "shot"), "duck": ("E21_DuckLeft", "shot"),
              "start_walk_m2": ("B1_StandToWalk", "shot"), "stop_walk_m2": ("B2_WalkToStand", "shot"), "walk_turn_left_m2": ("B9_WalkTurnLeft90", "shot"), "run_stop_m2": ("C2_RunToStand", "shot")},
}
TAGS = [("idle", ("idle", "stand_", "sway", "wait", "arms_folded", "lean", "look_around")), ("talk", ("talk", "gestures", "phone", "nod", "shake", "call")), ("walk", ("walk", "step_")), ("run", ("run", "jog", "sprint", "skip")), ("sit", ("sit", "stand_up", "drive")), ("ground", ("crouch", "lie", "rise", "crawl", "get_up", "kneel", "roll", "slide")), ("fall", ("fall", "hit_", "knocked")), ("grasp", ("reach", "pick", "box", "open", "eat", "harvest", "plant", "water_", "chop", "push", "throw")), ("fight", ("pistol", "sword", "jab", "cross", "hook", "kick", "punch", "duck", "ready", "zombie")), ("other", ("",))]


def stand_part(r, pos, least=2.5, most=7.0):
    """Part of a standing recording in which the person really stands: little way of the hips, end like the start."""
    n, best = len(r), None
    a, b = int(least * FPS), int(most * FPS)
    for i in range(0, max(n - a, 1), 3):
        for j in range(i + a, min(i + b, n), 5):
            x = pos[i:j]
            e = np.ptp(x, axis=0).max() + 1.2 * np.linalg.norm(x[-1] - x[0]) + 0.35 * np.abs(r[i] - r[j - 1] * np.sign((r[i] * r[j - 1]).sum(-1, keepdims=True))).sum(-1).max()
            e -= 0.006 * (j - i) / FPS * (1 if e < 1 else HIP)
            if best is None or e < best[0]:
                best = (e, i, j)
    if best is None:
        return r, pos
    _, i, j = best
    print("  stands %.1f to %.1f s, way %.3f" % (i / FPS, j / FPS, np.ptp(pos[i:j], axis=0).max()))
    x = pos[i:j].copy()
    x[:, [0, 2]] -= x[:, [0, 2]].mean(0)
    return r[i:j], x


def close_loop(r, pos, k=12):
    """Idle on the spot: blend the end into the beginning."""
    n = len(r)
    k = min(k, n // 3)
    m = n - k
    R, X = r[:m].copy(), pos[:m].copy()
    for i in range(k):
        f = (i + 1) / (k + 1)
        f = f * f * (3 - 2 * f)
        q = r[m + i] * (1 - f)
        s = np.sign((r[m + i] * r[i]).sum(-1, keepdims=True))
        q = q + r[i] * s * f
        R[i] = q / np.linalg.norm(q, axis=-1, keepdims=True)
        X[i] = pos[m + i] * (1 - f) + pos[i] * f
    R = np.concatenate([R, R[:1]]); X = np.concatenate([X, X[:1]])
    return smooth_signs(R), X


def collect():
    """Everything from Quaternius and ACCAD."""
    out = {}
    u1 = Ual(RAW + "/ual1/a.zip", "Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb", True)
    u2 = Ual(RAW + "/ual2/a.zip", "Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb", False)
    for u, table in ((u1, UAL1), (u2, UAL2)):
        bias = foot_bias(u.clip("Idle_Loop" if u is u1 else "Idle_FoldArms_Loop")[0])
        for src, name in table.items():
            r, pos = u.clip(src)
            r = unbias(r, bias)
            loop = "Loop" in src
            vel = spot_speed(r, pos) if loop and any(k in name for k in ("walk", "jog", "sprint")) else np.zeros(3)
            if loop:
                pos, ank, con = feet_loop(r, pos, vel)
            else:
                pos, ank, con = feet(r, pos, ground=False)
            out[name] = dict(r=r, pos=pos, ank=ank, con=con, vel=vel, loop=loop, src="Quaternius " + ("UAL1 " if u is u1 else "UAL2 ") + src, lic="CC0-1.0")
    for who, table in AC.items():
        a = Accad(who)
        print(who, "leg %.3f scale %.3f ground %.3f" % (a.leg, a.k, a.ground))
        bias = foot_bias(stand_part(*a.clip(next(v[0] for k, v in table.items() if k.startswith("stand"))))[0])
        for name, (src, kind) in table.items():
            if src not in a.files:
                print("missing", who, src)
                continue
            r, pos = a.clip(src)
            r = unbias(r, bias)
            vel, note = np.zeros(3), ""
            if kind in ("loop", "side"):
                r, pos = straighten(r, pos, "move" if kind == "loop" and "back" not in name else ("back" if "back" in name else "look"))
                r, pos, vel, c, e = cut_loop(r, pos, kind == "side")
                if "back" in name and vel[2] > 0:
                    r, pos = turn(r, pos, np.pi)
                    vel = vel * [-1, 1, -1]
                pos, ank, con = feet_loop(r, pos, vel)
                note = "cycle %d joint %.3f speed %.2f" % (c, e, np.linalg.norm(vel))
            else:
                r, pos = straighten(r, pos, "look")
                if kind == "idle":
                    if name.startswith("stand"):
                        r, pos = stand_part(r, pos)
                    r, pos = close_loop(r, pos)
                    pos, ank, con = feet_loop(r, pos, vel)
                else:
                    pos, ank, con = feet(r, pos)
            out[name] = dict(r=r, pos=pos, ank=ank, con=con, vel=vel, loop=kind != "shot", src="ACCAD %s %s" % (who, src), lic="CC-BY-3.0")
            if note:
                print(name, note)
    return out


def carried(con, loop, fps, ramp=0.1):
    """Contact of a foot with how firmly it stands: 1 at the edges of a step, 255 a tenth of a second inside it."""
    on = np.asarray(con) > 0
    n = len(on)
    o = np.zeros(on.shape, np.uint8)
    for s in range(2):
        q = np.concatenate([on[:-1, s]] * 3) if loop else np.pad(on[:, s], n, mode="edge")
        t = np.arange(len(q))
        off = np.flatnonzero(~q)
        if len(off):
            k = np.searchsorted(off, t)
            d = np.minimum(t - np.concatenate([[-9999], off])[k], np.concatenate([off, [99999]])[k] - t) / (ramp * fps)
        else:
            d = np.full(len(q), 9.0)
        d = np.clip(d, 0, 1)
        m = n - 1 if loop else n
        o[:, s] = np.where(q, np.maximum(np.round(255 * d * d * (3 - 2 * d)), 1), 0)[m:m + n]
    return o


def entry(w, n, c):
    """One clip: its blocks go to the writer, what the head says about it comes back."""
    tag = c.get("tag") or next(t for t, keys in TAGS if any(k in n for k in keys))
    # turns in steps of 1/4096; every track on its own as differences, low bytes first, which packs four times better
    q = np.round(smooth_signs(c["r"]) * 4096).astype("<i2").reshape(len(c["r"]), -1)
    d = np.diff(q, axis=0, prepend=0 * q[:1]).astype("<i2").T.copy()
    q_ = np.frombuffer(d.tobytes(), "u1").reshape(-1, 2).T
    o = {"frames": len(q), "loop": bool(c["loop"]), "speed": [round(float(x) / HIP, 4) for x in c["vel"]], "tag": tag, "source": c["src"], "licence": c["lic"],
         "turns": w.add(q_), "hips": w.add((c["pos"] / HIP).astype("<f4")), "ankle": w.add((c["ank"] / HIP).astype("<f4")), "contact": w.add(carried(c["con"], c["loop"], c.get("fps", FPS)))}
    for k in ("fps", "strides", "strokes", "said", "high", "frozen", "away", "doubt", "again", "plain", "held"):
        if k in c:
            o[k] = c[k]
    return o


def pack(out, gaits=None, alias=None):
    """gaits: {name: {walk: clips by speed, run: clips by speed, ...}}"""
    w = Writer()
    w.head.update(fps=FPS, bones=BONES, hip=HIP, ankle=A_Y, toe=T_Y, ankle_z=float(GPOS[IX["LeftFoot"]][2]), ball=float(GPOS[IX["LeftToes"]][2]), heel=-0.052)
    clips = {}
    for n, c in out.items():
        clips[n] = entry(w, n, c)
    w.head["clips"] = clips
    w.head["joint"] = [round(float(x), 5) for x in fk(REST[None], np.zeros((1, 3)))[1][0, IX["LeftUpperLeg"]]]      # hip joint, seen from the pelvis
    w.head["gaits"] = gaits or {}
    w.head["alias"] = alias or {}
    w.save(OUT + "/motion.mwd")
    np.savez(WORK + "/motion.npz", **{n + "__" + k: v for n, c in out.items() for k, v in c.items() if k in ("r", "pos", "ank", "con", "vel")})
    print(len(clips), "clips", round(sum(c["frames"] / c.get("fps", FPS) for c in clips.values())), "seconds")


if __name__ == "__main__":
    pack(collect())

"""Step 12: walking measured on people. Marker recordings of Schreiber and Moissenet 2019 (50 adults, five speeds, 52 markers,
100 frames per second, CC BY 4.0) -> turns of the bones of the program. Every joint comes from the marks on the bones below the
skin: blades, elbows, both sides of the wrist, both ends of the hand, heel and ball of the foot. The head carried no marks;
it is kept steady in space the way people do it.

Used by s09_motion.py. Alone it prints measures: python s12_walk.py [person ...]
"""
from common import *
import sys
import zipfile
from scipy.signal import butter, filtfilt
import c3d
from s09_motion import BONES, E_, GPOS, GREST, HIP, IX, OFF, PAR, REST, finish_pose, fk, frame, m2q, qinv, qmean, qmul, qrot, relaxed, smooth_signs, to_local

FPS = 60
SRC = "Schreiber and Moissenet 2019"
LEG = np.linalg.norm(OFF[IX["LeftLowerLeg"]]) + np.linalg.norm(OFF[IX["LeftFoot"]])
ANKLE, BALL = GPOS[IX["LeftFoot"]], GPOS[IX["LeftToes"]]
HEEL_AT = np.array([0.0, -ANKLE[1], -0.052])                 # heel, ball and tip of the sole seen from the ankle
BALL_AT = np.array([0.0, -ANKLE[1], BALL[2] - ANKLE[2]])
TIP = 0.062
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
T_DIR = {"Arm": E_(1, 0, 0), "Leg": E_(0, -1, 0)}


def rotvec(q):
    q = q * np.sign(q[..., 3:] + 1e-12)
    s = np.linalg.norm(q[..., :3], axis=-1, keepdims=True)
    a = 2 * np.arctan2(s, q[..., 3:])
    return q[..., :3] * np.where(s > 1e-8, a / np.maximum(s, 1e-8), 2.0)


def quat(v):
    a = np.linalg.norm(v, axis=-1, keepdims=True)
    return np.concatenate([v * np.where(a > 1e-8, np.sin(a / 2) / np.maximum(a, 1e-8), 0.5), np.cos(a / 2)], -1)


def slerp(a, b, w):
    return qmul(a, quat(rotvec(qmul(qinv(a), b)) * w))


def yaw_q(y):
    y = np.asarray(y, float)
    return np.stack([0 * y, np.sin(y / 2), 0 * y, np.cos(y / 2)], -1)


def basis(x, y):
    """Turn whose x axis is as close to x as y allows."""
    y = unit(y)
    x = unit(x - y * (x * y).sum(-1, keepdims=True))
    return m2q(np.stack([x, y, np.cross(x, y)], -1))


# The list of labels that comes with the data has two marks the wrong way round: SJN is the notch above the breastbone, SXS its lower end.
# mean over all people measured here: left -0.2, right 4.6 degrees outwards. The mark on the heel does not sit quite in the middle;
# in the literature people walk with their feet turned out by about six degrees
OUTWARDS = {"L": 6.2, "R": 1.4}


def sole(f, S):
    """Turn of the foot. It points from the heel to the second toe; the line across the balls of the foot runs aslant."""
    up = np.cross(f["ball"] - f["heel"], f["wide"])
    q = basis(np.cross(up, f["toe2"] - f["heel"]), up)
    return qmul(yaw_q(np.full(len(q), np.radians(OUTWARDS[S]) * (1 if S == "L" else -1))), q)


class Walk:
    """One recording: turns of all bones in space, middle of the hip joints, ankles, events."""

    def __init__(s, raw):
        m, rate, P = c3d.read(raw)
        sub = dict(zip(P["SUBJECT"]["LABELS"], P["SUBJECT"]["VALUES"]))
        s.sex, s.age, s.height, s.weight = int(sub["gender"]), sub["age"], sub["height"], sub["weight"]
        ev = P["EVENT"]
        s.ev = {}
        for i, (c, l) in enumerate(zip(ev["CONTEXTS"], ev["LABELS"])):
            s.ev.setdefault(c[0] + ("S" if "Strike" in l else "O"), []).append(ev["TIMES"][2 * i] * 60 + ev["TIMES"][2 * i + 1])
        for k in s.ev:
            s.ev[k].sort()
        b, a = butter(4, 9.0 / (rate / 2))
        M = {k: filtfilt(b, a, v[:, [1, 2, 0]], axis=0, padlen=30) for k, v in m.items()}      # y up
        n = len(M["CV7"])
        c = (M["L_IAS"] + M["R_IAS"]) / 2
        d = c[-1] - c[0]
        q = yaw_q(np.full(n, -np.arctan2(d[0], d[2])))      # walks along +Z
        M = {k: qrot(q, v) for k, v in M.items()}
        s.n, s.rate, s.m = n, rate, M
        mid = lambda *k: sum(M[i] for i in k) / len(k)
        # pelvis
        front, back = mid("L_IAS", "R_IAS"), mid("L_IPS", "R_IPS")
        lat = M["L_IAS"] - M["R_IAS"] + (M["L_IPS"] - M["R_IPS"])
        fwd = front - back
        up = np.cross(fwd, lat)
        s.pelvis = basis(lat, up)
        # hip joints (Harrington 2007, from depth of the pelvis, width and length of the leg)
        pd = np.linalg.norm(fwd, axis=1).mean()
        pw = np.linalg.norm(M["L_IAS"] - M["R_IAS"], axis=1).mean()
        ll = (sub["L_legLength"] + sub["R_legLength"]) / 2
        s.hip = {}
        for S, g in (("L", 1), ("R", -1)):
            at = np.array([g * (0.28 * pd + 0.16 * pw + 0.0079), -0.16 * pw - 0.04 * ll - 0.0071, -0.24 * pd - 0.0099])
            s.hip[S] = front + qrot(s.pelvis, at)
        s.mid = (s.hip["L"] + s.hip["R"]) / 2
        # trunk
        top, low = mid("CV7", "SJN"), mid("TV10", "SXS")
        s.thorax = basis(M["L_SAE"] - M["R_SAE"] + 2 * np.cross(top - low, mid("SJN", "SXS") - mid("CV7", "TV10")) / 0.12, top - low)
        s.lean = top - s.mid
        s.top = top
        s.w = {}
        for S, g in (("L", 1), ("R", -1)):
            acro = mid(S + "_SAA", S + "_SAE")
            wide = np.linalg.norm(M["L_SAE"] - M["R_SAE"], axis=1).mean()
            sh = acro - unit(top - low) * 0.155 * wide
            el, wr = mid(S + "_HLE", S + "_HME"), mid(S + "_RSP", S + "_UHE")
            hinge = (M[S + "_HME"] - M[S + "_HLE"]) * g
            s.w[S] = dict(acro=acro, sh=sh, el=el, wr=wr, hinge=hinge, hand=mid(S + "_HM2", S + "_HM5") - wr, across=M[S + "_HM2"] - M[S + "_HM5"],
                          kn=mid(S + "_FLE", S + "_FME"), an=mid(S + "_FAL", S + "_TAM"), khinge=(M[S + "_FLE"] - M[S + "_FME"]) * g,
                          heel=M[S + "_FCC"], ball=mid(S + "_FM1", S + "_FM5"), toe2=M[S + "_FM1"] * 0.65 + M[S + "_FM5"] * 0.35, wide=(M[S + "_FM5"] - M[S + "_FM1"]) * g)
        s.leg = np.mean([np.linalg.norm(s.hip[S] - s.w[S]["kn"], axis=1).mean() + np.linalg.norm(s.w[S]["kn"] - s.w[S]["an"], axis=1).mean() for S in "LR"])
        s.speed = np.linalg.norm((s.mid[-1] - s.mid[0]) * [1, 0, 1]) / ((n - 1) / rate)


class Person:
    """All recordings of one person and what is constant in them: how the marks sit on the bones."""

    def __init__(s, z, who):
        s.who = who
        s.t = {}
        for f in sorted(x for x in z.namelist() if x.endswith(".c3d") and x.split("/")[1] == who):
            c = f.split("_")[-2]
            if c not in ("C1", "C2", "C3", "C4", "C5"):
                continue
            try:
                w = Walk(z.read(f))
                if all(len(w.ev.get(k, [])) >= 2 for k in ("LS", "RS")):
                    s.t.setdefault(c, []).append(w)
            except Exception as e:
                print("  left out", f.split("/")[-1], e)
        al = [w for l in s.t.values() for w in l]
        s.sex, s.age, s.height, s.weight = al[0].sex, al[0].age, al[0].height, al[0].weight
        s.leg = np.mean([w.leg for w in al])
        s.k = LEG / s.leg
        cat = lambda f: np.concatenate([f(w)[::3] for w in al])
        fwd = lambda q: qrot(q, E_(0, 0, 1))
        pitch = lambda v: np.arctan2(-v[:, 1], v[:, 2])
        # the pelvis of the program stands upright at rest; walking tips it about two degrees more than standing
        a = np.median(pitch(fwd(cat(lambda w: w.pelvis)))) - np.radians(2.0)
        s.pel = quat(np.array([-a, 0, 0]))
        # the trunk leans as the line from the hips to the base of the neck does
        lean = cat(lambda w: w.lean)
        rest = GPOS[IX["Neck"]] - (GPOS[IX["LeftUpperLeg"]] + GPOS[IX["RightUpperLeg"]]) / 2
        a = np.median(pitch(fwd(cat(lambda w: w.thorax))))
        s.incl = np.degrees(np.median(np.arctan2(lean[:, 2], lean[:, 1])) - np.arctan2(rest[2], rest[1]))
        s.tho = quat(np.array([-a + np.radians(np.clip(s.incl + 3.0, -2, 5)), 0, 0]))
        # shoulder girdle: middle place of the shoulder tip seen from the trunk
        s.acro = {S: unit(np.median(cat(lambda w: qrot(qinv(w.thorax), w.w[S]["acro"] - w.m["SJN"])), 0)) for S in "LR"}
        # foot: turn of the marks while the foot stands flat
        s.foot, s.ground = {}, {}
        for S in "LR":
            Q, Y = [], []
            for w in al:
                f = w.w[S]
                sp = np.linalg.norm(np.gradient(f["heel"], axis=0), axis=1) * w.rate + np.linalg.norm(np.gradient(f["ball"], axis=0), axis=1) * w.rate
                q = sole(f, S)
                o = sp < 0.12
                if o.sum() > 4:
                    v = fwd(q[o])
                    Q.append(qmul(qinv(yaw_q(np.arctan2(v[:, 0], v[:, 2]))), q[o]))
                    Y.append(f["an"][o][:, 1])
            Q = np.concatenate(Q)
            s.foot[S] = qinv(qmean(Q))
            s.ground[S] = np.median(np.concatenate(Y))

    def solve(s, w):
        """Turns of the bones of the program in space for one recording -> (n, bones, 4)."""
        n = w.n
        G = np.tile(GREST, (n, 1, 1))
        put = lambda b, q: G.__setitem__((slice(None), IX[b]), qmul(q, np.broadcast_to(GREST[IX[b]], q.shape)))
        pel = qmul(w.pelvis, np.broadcast_to(s.pel, w.pelvis.shape))
        tho = qmul(w.thorax, np.broadcast_to(s.tho, w.pelvis.shape))
        put("Hips", pel)
        put("Spine", slerp(pel, tho, 0.30))
        put("Chest", slerp(pel, tho, 0.68))
        put("UpperChest", tho)
        for S, side, g in (("L", "Left", 1), ("R", "Right", -1)):
            q = w.w[S]
            # the blade: its way away from its middle place, carried by the trunk
            v = unit(qrot(qinv(w.thorax), q["acro"] - w.m["SJN"]))
            r = np.broadcast_to(s.acro[S], v.shape)
            ax = np.cross(r, v)
            dev = quat(unit(ax) * np.arcsin(np.clip(np.linalg.norm(ax, axis=1, keepdims=True), 0, 1)))
            dev = qmul(qmul(qinv(np.broadcast_to(s.tho, dev.shape)), dev), np.broadcast_to(s.tho, dev.shape))
            put(side + "Shoulder", qmul(tho, dev))
            for b, a, h, kind in ((side + "UpperArm", q["el"] - q["sh"], q["hinge"], "Arm"), (side + "LowerArm", q["wr"] - q["el"], q["hinge"], "Arm"),
                                  (side + "UpperLeg", q["kn"] - w.hip[S], q["khinge"], "Leg"), (side + "LowerLeg", q["an"] - q["kn"], q["khinge"], "Leg")):
                t = T_DIR[kind] * (g if kind == "Arm" else 1)
                th = E_(0, -g, 0) if kind == "Arm" else E_(1, 0, 0)
                put(b, qmul(m2q(frame(a, h)), np.broadcast_to(qinv(m2q(frame(t, th))), (n, 4))))
            put(side + "Hand", qmul(m2q(frame(q["hand"], q["across"])), np.broadcast_to(qinv(m2q(frame(E_(g, 0, 0), E_(0, 0, 1)))), (n, 4))))
            f = sole(q, S)
            put(side + "Foot", qmul(f, np.broadcast_to(s.foot[S], f.shape)))
        # head: steady in space, looks a little down, nods against the bobbing of the body
        f = qrot(tho, E_(0, 0, 1))
        y = np.arctan2(f[:, 0], f[:, 2])
        up = qrot(tho, E_(0, 1, 0))
        roll = np.arctan2(-up[:, 0], up[:, 1])
        bob = w.top[:, 1] - w.top[:, 1].mean()
        head = qmul(yaw_q(0.12 * y), quat(np.stack([np.radians(2.0) + np.radians(38.0) * bob, 0 * y, 0.10 * roll], 1)))
        put("Head", head)
        put("Neck", slerp(tho, head, 0.55))
        rel = relaxed()
        for b in BONES:
            i = IX[b]
            if b in rel:
                G[:, i] = qmul(qmul(G[:, PAR[i]], np.broadcast_to(REST[i], (n, 4))), np.broadcast_to(quat(np.radians(np.array(rel[b], float))), (n, 4)))
            elif b.endswith("Metacarpal") or b.endswith("Toes"):
                G[:, i] = qmul(G[:, PAR[i]], np.broadcast_to(REST[i], (n, 4)))
        return G

    def stride(s, w):
        """One step of each foot, from left touch-down to left touch-down, 60 frames per second, moves along +Z."""
        a, b = w.ev["LS"][0], w.ev["LS"][-1]
        G = s.solve(w)
        n = max(8, int(round((b - a) * FPS)))
        t = (a + (b - a) * np.arange(n + 1) / n) * w.rate
        t = np.clip(t, 0, w.n - 1.001)
        i, f = t.astype(int), (t % 1)[:, None]
        L = smooth_signs(to_local(smooth_signs(G)))
        at = lambda x: x[i] * (1 - f) + x[i + 1] * f
        rot = slerp(L[i], L[i + 1], f[:, None])
        k = s.k
        o = dict(rot=rot, n=n, T=b - a, mid=at(w.mid) * k, ank=np.stack([at(w.w[S]["an"]) for S in "LR"], 1) * k)
        o["mid"][:, 1] += ANKLE[1] - (s.ground["L"] + s.ground["R"]) / 2 * k
        for j, S in enumerate("LR"):
            o["ank"][:, j, 1] += ANKLE[1] - s.ground[S] * k
        ph = lambda x: (x - a) / (b - a)
        inside = lambda l: [ph(x) for x in l if 0.02 < ph(x) < 0.98]
        o["LO"], o["RS"], o["RO"] = (inside(w.ev.get(x, [])) or [None] for x in ("LO", "RS", "RO"))
        # the right foot leaves the ground shortly after the left one has touched it
        o["LO"], o["RS"], o["RO"] = o["LO"][0], o["RS"][0], o["RO"][0]
        d = o["mid"][-1] - o["mid"][0]
        q = yaw_q(np.array(-np.arctan2(d[0], d[2])))
        o["mid"] = qrot(np.broadcast_to(q, (n + 1, 4)), o["mid"] - o["mid"][0] * [1, 0, 1])
        o["ank"] = qrot(np.broadcast_to(q, (n + 1, 2, 4)), o["ank"] - w_xz(at(w.mid)[0] * k))
        o["rot"][:, 0] = qmul(np.broadcast_to(q, (n + 1, 4)), o["rot"][:, 0])
        return o


def w_xz(v):
    return v * [1, 0, 1]


def ease_ends(d0, d1, v0, v1, n, short=5):
    """Correction with given value and slope (per frame) at both ends. The value fades over less than half of the stride,
    the slope within a few frames: spread over the whole stride it would tip and drag the foot that stands."""
    t = np.arange(n + 1.0).reshape((-1,) + (1,) * d0.ndim)
    fade = lambda x: 1 - bump(x / (0.4 * n))
    kick = lambda x: x * (1 - np.clip(x / short, 0, 1)) ** 2
    return fade(t) * d0 + fade(n - t) * d1 + kick(t) * v0 - kick(n - t) * v1


def chain(L):
    """Strides one after the other in a ring, joined without a jump in place or speed. -> rot, mid, ank, marks (frame, foot, kind)"""
    m = len(L)
    for x in L:      # own drift to the side goes, the middle of the way is x = 0
        c = x["mid"][:, 0].mean()
        x["mid"][:, 0] -= c
        x["ank"][..., 0] -= c
    ends = []
    for i in range(m):
        a, b = L[i], L[(i + 1) % m]
        qa, qb = a["rot"][-1], b["rot"][0]
        d = rotvec(qmul(qinv(qa), qb))
        va, vb = rotvec(qmul(qinv(a["rot"][-2]), qa)), rotvec(qmul(qinv(qb), b["rot"][1]))
        gap = a["mid"][-1] * [1, 0, 1]
        P = lambda o, k, sh: np.concatenate([(o["mid"][k] - sh)[None], o["ank"][k] - sh])
        pa, pb = P(a, -1, w_xz(a["mid"][-1]) * [0, 0, 1]), P(b, 0, w_xz(b["mid"][0]) * [0, 0, 1])
        ua, ub = P(a, -1, 0) - P(a, -2, 0), P(b, 1, 0) - P(b, 0, 0)
        ends.append(dict(d=d, dv=vb - va, p=pb - pa, u=ub - ua))
    R, X, marks, z, f = [], [], [], 0.0, 0
    for i in range(m):
        x, e0, e1 = L[i], ends[i - 1], ends[i]
        n = x["n"]
        c = ease_ends(-e0["d"] / 2, e1["d"] / 2, -e0["dv"] / 2, e1["dv"] / 2, n)
        rot = qmul(x["rot"], quat(c))
        p = np.concatenate([x["mid"][:, None], x["ank"]], 1) + ease_ends(-e0["p"] / 2, e1["p"] / 2, -e0["u"] / 2, e1["u"] / 2, n)
        p[..., 2] += z - x["mid"][0, 2]
        z += x["mid"][-1, 2] - x["mid"][0, 2]
        R.append(rot[:-1]); X.append(p[:-1])
        marks += [(f, 0, "S"), (f + x["LO"] * n, 0, "O"), (f + x["RS"] * n, 1, "S"), (f + x["RO"] * n, 1, "O")]
        f += n
    R, X = np.concatenate(R), np.concatenate(X)
    return smooth_signs(R), X[:, 0], X[:, 1:], marks, z, f


def bump(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def plant(R, mid, ank, marks, way, n):
    """Feet on the ground: the heel stays where it lands, the ball where it stands, the toes stay flat until they leave.
    Between two steps the measured way of the ankle is kept, only its ends move to where the foot really stands."""
    G, _ = fk(R, np.zeros((n, 3)))
    con = np.zeros((n, 2), int)
    out = ank.copy()
    toes = {}
    for j, side in enumerate(("Left", "Right")):
        i, o = IX[side + "Foot"], IX[side + "Toes"]
        strikes = sorted(m[0] for m in marks if m[1] == j and m[2] == "S")
        offs = sorted(m[0] for m in marks if m[1] == j and m[2] == "O")
        spans = []
        for a in strikes:
            b = min([x for x in offs if x > a] or [min(offs) + n])
            spans.append((a, b if b > a else b + n))
        # the marks never sit exactly: in the middle of standing the whole sole lies on the ground
        F = qmul(G[:, i], np.broadcast_to(qinv(GREST[i]), (n, 4)))
        k = np.concatenate([np.arange(int(a + 0.25 * (b - a)), int(a + 0.5 * (b - a)) + 1) % n for a, b in spans])
        up = np.median(qrot(qinv(F[k]), np.broadcast_to(E_(0, 1, 0), (len(k), 3))), 0)
        up /= np.linalg.norm(up)
        ax = np.cross([0, 1, 0], up)
        q = quat(ax / max(np.linalg.norm(ax), 1e-9) * min(np.arccos(np.clip(up[1], -1, 1)), np.radians(15)))
        F = qmul(F, np.broadcast_to(q, F.shape))
        R[:, i] = qmul(R[:, i], np.broadcast_to(qmul(qmul(qinv(GREST[i]), q), GREST[i]), (n, 4)))
        G[:, i] = qmul(F, np.broadcast_to(GREST[i], (n, 4)))
        f = qrot(F, E_(0, 0, 1))
        pitch = np.arcsin(np.clip(f[:, 1], -1, 1))       # up is positive
        err_at = []
        ext = np.zeros(n)
        for a, b in spans:
            fr = np.arange(int(np.ceil(a)), int(np.floor(b)) + 1)
            k = fr % n
            zz = (fr // n) * way
            pos = ank[k, j] + np.stack([0 * zz, 0 * zz, zz], 1)
            pt = pitch[k]
            # where the ball stands: measured while the foot is flat
            flat = np.abs(pt) < np.radians(6)
            if flat.sum() < 3:
                flat = np.abs(pt) <= np.sort(np.abs(pt))[min(3, len(pt) - 1)]
            stand = np.median((pos + qrot(F[k], np.broadcast_to(BALL_AT, pos.shape)))[flat], 0)
            stand[1] = 0.0
            yaw = np.median(np.arctan2(f[k][flat][:, 0], f[k][flat][:, 2]))
            Y = yaw_q(np.full(len(k), yaw))
            heel = stand + qrot(Y, np.broadcast_to(HEEL_AT - BALL_AT, pos.shape))
            # the ball lifts only when the toes can bend no further
            most = np.radians(38)
            e = np.maximum(-pt, 0)
            bent = most * np.tanh(e / most)
            ball = stand + np.stack([0 * e, np.sin(np.maximum(e - bent, 0)) * TIP, 0 * e], 1)
            from_heel = heel - qrot(F[k], np.broadcast_to(HEEL_AT, pos.shape))
            from_ball = ball - qrot(F[k], np.broadcast_to(BALL_AT, pos.shape))
            w = bump(pt / np.radians(5) * 0.5 + 0.5)[:, None]
            goal = from_heel * w + from_ball * (1 - w)
            out[k, j] = goal - np.stack([0 * zz, 0 * zz, zz], 1)
            con[k, j] = np.where(pt > np.radians(3), 1, np.where(pt < np.radians(-4), 2, 3))
            ext[k] = bent
            err_at.append((fr[0], fr[-1], goal[0] - pos[0], goal[-1] - pos[-1], bent[-1]))
        # the foot in the air: the error of the ends fades over
        m = len(err_at)
        for q in range(m):
            _, end, _, e0, b0 = err_at[q]
            nx = err_at[(q + 1) % m]
            start = nx[0] + (n if q == m - 1 else 0)
            while start <= end:
                start += n
            fr = np.arange(end + 1, start)
            t = (fr - end) / (start - end)
            k = fr % n
            out[k, j] = ank[k, j] + e0 * (1 - bump(t))[:, None] + nx[2] * bump(t)[:, None]
            # a swinging foot clears the ground by a good centimetre
            low = np.min([(out[k, j] + qrot(F[k], np.broadcast_to(q_, (len(k), 3))))[:, 1] for q_ in (HEEL_AT, BALL_AT, BALL_AT + E_(0, 0, TIP))], 0)
            miss = np.maximum(0.015 * bump(np.minimum(t, 1 - t) / 0.22) - low, 0)
            soft = np.convolve(np.pad(miss, 6), np.hanning(9) / np.hanning(9).sum(), "same")[6:-6]
            out[k, j, 1] += np.maximum(miss, soft * bump(np.minimum(t, 1 - t) / 0.1))
            ext[k] = b0 * np.exp(-((fr - end) / FPS / 0.055) ** 1.5) - np.radians(6) * bump((t - 0.55) / 0.35)
        ex = np.concatenate([ext] * 3)
        ker = np.array([1, 2, 3, 2, 1]) / 9
        ext = np.convolve(ex, ker, "same")[n:2 * n]
        toes[side] = ext
        # bend about the axis across the foot
        ax = np.stack([-ext, 0 * ext, 0 * ext], 1)
        g = qmul(qmul(F, quat(ax)), np.broadcast_to(GREST[o], (n, 4)))
        R[:, o] = qmul(qinv(G[:, i]), g)
    return out, con


def typical(L, count):
    """The strides that are most like the others: now and then somebody looks at the floor or bends down on the way."""
    f, lost = [], []
    for x in L:
        g, q = fk(x["rot"], np.zeros((len(x["rot"]), 3)))
        d = q[:, IX["Neck"]] - q[:, 0]
        h = qrot(qmul(g[:, IX["Head"]], np.broadcast_to(qinv(GREST[IX["Head"]]), (len(g), 4))), np.broadcast_to(E_(0, 0, 1), (len(g), 3)))
        lean = np.degrees(np.arctan2(d[:, 2], d[:, 1]))
        look = np.degrees(np.arcsin(np.clip(h[:, 1], -1, 1)))
        # degrees; a stride that is one tenth longer weighs as much as three degrees
        # nor does a thigh spin about its length: a mark on the knee was lost
        u = x["rot"][:, [IX["LeftUpperLeg"], IX["RightUpperLeg"]]]
        spin = np.degrees(2 * np.arccos(np.clip(np.abs((u[1:] * u[:-1]).sum(-1)), 0, 1))).max() * FPS
        lost.append(max(spin - 500, 0) / 40)
        f.append([lean.mean(), lean.max() - lean.min(), look.mean() * 0.5, x["n"] / np.mean([y["n"] for y in L]) * 30, (x["mid"][-1, 2] - x["mid"][0, 2]) * 30])
    f = np.array(f)
    off = np.linalg.norm(f - np.median(f, 0), axis=1) + lost
    keep = sorted(np.argsort(off)[:count])
    if off[keep].max() > 5:
        keep = [k for k in keep if off[k] <= 5] if (off <= 5).sum() >= 2 else keep
    print("   strides", len(L), "kept", [int(k) for k in keep], "off", off.round(1))
    return [L[k] for k in keep]


def clip(p, cond, count=5):
    """Loop of several different strides of one person at one speed -> entry for the motion library."""
    L = [p.stride(w) for w in p.t[cond]]
    L = [x for x in L if None not in (x["LO"], x["RS"], x["RO"])]
    L = typical(L, count)
    R, mid, ank, marks, way, n = chain(L)
    ank, con = plant(R, mid, ank, marks, way, n)
    marks_ = [int(m[0]) for m in marks if m[1] == 0 and m[2] == "S"] + [n]
    vel = E_(0, 0, way / n * FPS)
    t = np.arange(n)[:, None] / FPS
    G, _ = fk(R, np.zeros((n, 3)))
    r, pos = finish_pose(G, mid - vel * t)
    ank = ank - (vel * t)[:, None]
    ring = lambda x: np.concatenate([x, x[:1]])
    r = smooth_signs(ring(r))
    c = np.mean(pos, 0) * [1, 0, 1]
    return dict(r=r, pos=ring(pos) - c, ank=ring(ank) - c, con=ring(con), vel=vel, loop=True, fps=FPS, strides=marks_, src=SRC + " " + p.who + " " + cond, lic="CC-BY-4.0")


def people():
    z = zipfile.ZipFile(RAW + "/schreiber/gait.zip")
    return z, sorted({x.split("/")[1] for x in z.namelist() if x.endswith(".c3d")})


if __name__ == "__main__":
    z, who = people()
    for w in sys.argv[1:] or who:
        p = Person(z, w)
        print(w, "MF"[1 - p.sex] if p.sex else "F", "age %d height %.2f weight %.0f leg %.3f lean %.1f" % (p.age, p.height, p.weight, p.leg, p.incl), {c: (len(l), round(float(np.mean([x.speed for x in l])), 2)) for c, l in p.t.items()})

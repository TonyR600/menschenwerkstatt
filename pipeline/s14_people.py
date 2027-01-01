"""Step 14: people who talk, listen, stand, sit and turn, with all fingers.
Rocketbox: animations of the Microsoft Rocketbox library (MIT), FBX, 30 frames per second.
BEAT: conversations and talks by 30 speakers (Apache 2.0), BVH, 120 frames per second, zero pose is a T pose.
Every bone is described by where it points and by the axis its joint bends about; that carries over to any skeleton.
"""
from common import *
import os
import s09_motion as M
import fbx
from s09_motion import BONES, Bvh, E_, GPOS, GREST, HIP, IX, OFF, PAR, REST, finish_pose, m2q, q2m, qinv, qmean, qmul, qrot, relaxed, smooth_signs
from s12_walk import LEG, quat, rotvec, slerp, unit
import s13_cmu as S13
from s13_cmu import lowpass

ROCKET, BEAT = RAW + "/rocketbox/", RAW + "/beat/"
FINGER = ("Thumb", "Index", "Middle", "Ring", "Little")
PART = {"Thumb": ("Metacarpal", "Proximal", "Distal")}


def goals():
    """Bone -> (direction, bending axis) in the T pose."""
    o = {b: (E_(0, 1, 0), E_(1, 0, 0)) for b in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")}
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        o[S + "Shoulder"] = (E_(m, 0, 0), E_(0, 0, -m))
        o[S + "UpperArm"] = o[S + "LowerArm"] = (E_(m, 0, 0), E_(0, -m, 0))
        o[S + "Hand"] = (E_(m, 0, 0), E_(0, 0, -m))
        for f in FINGER[1:]:
            for p in ("Proximal", "Intermediate", "Distal"):
                o[S + f + p] = o[S + "Hand"]
        for p in PART["Thumb"]:
            i = GREST[IX[S + "Thumb" + p]]
            o[S + "Thumb" + p] = (qrot(i, E_(0, 1, 0)), qrot(i, E_(1, 0, 0)))
        o[S + "UpperLeg"] = o[S + "LowerLeg"] = o[S + "Foot"] = (E_(0, -1, 0), E_(1, 0, 0))
        o[S + "Toes"] = (E_(0, 0, 1), E_(1, 0, 0))
    return o


GOAL = goals()
basis = lambda d, h: np.stack([h, d, np.cross(h, d)], -1)


# ---- Rocketbox
BIP = {"Hips": "Pelvis", "Spine": "Spine", "Chest": "Spine1", "UpperChest": "Spine2", "Neck": "Neck", "Head": "Head"}
for S, k in (("Left", "L "), ("Right", "R ")):
    BIP.update({S + "Shoulder": k + "Clavicle", S + "UpperArm": k + "UpperArm", S + "LowerArm": k + "Forearm", S + "Hand": k + "Hand",
                S + "UpperLeg": k + "Thigh", S + "LowerLeg": k + "Calf", S + "Foot": k + "Foot", S + "Toes": k + "Toe0"})
    for f, n in enumerate(FINGER):
        for p, e in zip(PART.get(n, ("Proximal", "Intermediate", "Distal")), ("", "1", "2")):
            BIP[S + n + p] = "%sFinger%d%s" % (k, f, e)


def rocketbox(name):
    """-> {bone: matrices}, middle of the hips in leg lengths, eyes, frames per second"""
    m = fbx.Motion(ROCKET + name + ".fbx")
    R, P = m.world()
    j = {n[6:]: i for i, n in enumerate(m.joints) if n.startswith("Bip01 ")}
    o = {}
    for b, s in BIP.items():
        r = R[:, j[s]]
        bend = -1.0 if b[4 if b[0] == "L" else 5:] in ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg", "Foot", "Toes") else 1.0
        A = basis(r[..., 0], r[..., 2] * bend)
        if b.endswith("Shoulder"):      # its third axis looks up on the left, down on the right
            A = basis(r[..., 0], np.cross(r[..., 2], r[..., 0]) * (1.0 if b[0] == "L" else -1.0))
        o[b] = A
    leg = np.linalg.norm(m.pos[0, j["L Calf"]]) + np.linalg.norm(m.pos[0, j["L Foot"]])
    eye = [np.einsum("nji,nj->ni", R[:, j["Head"]], R[:, j[e], :, 0]) for e in ("LEye", "REye")]
    return o, (P[:, j["L Thigh"]] + P[:, j["R Thigh"]]) / 2 / leg, eye, m.fps


# ---- BEAT
BV = {"Hips": "Hips", "Spine": "Spine1", "Chest": "Spine2", "UpperChest": "Spine3", "Neck": "Neck1", "Head": "Head"}
for S in ("Left", "Right"):
    BV.update({S + "Shoulder": S + "Shoulder", S + "UpperArm": S + "Arm", S + "LowerArm": S + "ForeArm", S + "Hand": S + "Hand", S + "UpperLeg": S + "UpLeg", S + "LowerLeg": S + "Leg",
               S + "Foot": S + "Foot", S + "Toes": S + "ToeBase"})
    for n in FINGER:
        for k, p in enumerate(PART.get(n, ("Proximal", "Intermediate", "Distal"))):
            BV[S + n + p] = "%sHand%s%d" % (S, "Pinky" if n == "Little" else n, k + 1)


def beat(name, a=0.0, b=None, fps=30, hz=8.0):
    t = open(BEAT + name + ".bvh").read()
    v = Bvh(t)
    rate = 1 / v.dt
    e = len(v.data) if b is None else min(len(v.data), int(b * rate) + 1)
    v.data = v.data[int(a * rate):e]
    g, p = v.pose()
    g = smooth_signs(g)
    g = lowpass(g, hz, rate)
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    p = lowpass(p, hz, rate)
    s = int(round(rate / fps))
    g, p = g[::s], p[::s]
    j = v.id
    o = {}
    off = np.array(v.off)
    for bone, n in BV.items():
        d, h = GOAL[bone]
        if "Thumb" in bone:      # its own direction in the zero pose
            kid = off[j[n[:-1] + str(int(n[-1]) + 1)]]
            d = kid / np.linalg.norm(kid)
            h = unit(h - d * (h @ d))
        o[bone] = q2m(g[:, j[n]]) @ basis(d, h)
    leg = np.linalg.norm(off[j["LeftLeg"]]) + np.linalg.norm(off[j["LeftFoot"]])
    return o, (p[:, j["LeftUpLeg"]] + p[:, j["RightUpLeg"]]) / 2 * 100 / leg, None, fps


# ---- both
TRUNK = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder")


def _turns(o):
    """Turn of every known bone in space (n, bones, 4), ours; the rest is filled later."""
    n = len(o["Hips"])
    G = np.tile(GREST, (n, 1, 1))
    for b in o:
        G[:, IX[b]] = qmul(m2q(o[b] @ basis(*GOAL[b]).T), np.broadcast_to(GREST[IX[b]], (n, 4)))
    return G


def rv(q):
    q = q * np.sign(q[..., 3:] + 1e-12)
    a = np.linalg.norm(q[..., :3], axis=-1, keepdims=True)
    return q[..., :3] * np.where(a > 1e-9, 2 * np.arctan2(a, q[..., 3:]) / np.maximum(a, 1e-9), 2.0)


def yaw_of(q):
    f = qrot(q, np.broadcast_to(E_(0, 0, 1), q.shape[:-1] + (3,)))
    y = np.arctan2(f[..., 0], f[..., 2])
    return quat(np.stack([0 * y, y, 0 * y], -1))


def quiet(*takes):
    """How someone holds the trunk on average: what the marks or the drawn skeleton add to our rest pose.
    Pitch only for the spine, the same on both sides for the shoulders."""
    c = {b: [] for b in TRUNK}
    for o in takes:
        G = _turns(o)
        c["Hips"].append(qmul(qinv(yaw_of(G[:, 0])), G[:, 0]))
        for b in TRUNK[1:]:
            c[b].append(qmul(qinv(G[:, PAR[IX[b]]]), G[:, IX[b]]))
    e = {}
    for b in TRUNK:
        q = qmean(np.concatenate(c[b]))
        d = rv(qmul(q, qinv(REST[IX[b]])) if b != "Hips" else q)      # in the parent
        e[b] = d if b.endswith("Shoulder") else d * [1, 0, 0]
    l, r = e["LeftShoulder"], e["RightShoulder"] * [1, -1, -1]
    m = (l + r) / 2
    e["LeftShoulder"], e["RightShoulder"] = m, m * [1, -1, -1]
    return e


def body(o, mid, calm):
    n = len(mid)
    G0 = _turns(o)
    G = G0.copy()
    for b in BONES:
        i = IX[b]
        k = PAR[i]
        if b == "Hips":
            G[:, 0] = qmul(G0[:, 0], np.broadcast_to(qinv(quat(calm[b])), (n, 4)))
        elif b in TRUNK:
            l = qmul(qinv(G0[:, k]), G0[:, i])
            fix = -calm[b]
            if b.endswith("Shoulder"):      # someone at rest lets the shoulders hang a little below the T pose
                fix = fix + np.radians([0, 0, -4.0 if b[0] == "L" else 4.0])
            G[:, i] = qmul(G[:, k], qmul(np.broadcast_to(quat(fix), (n, 4)), l))
        elif b not in o:
            G[:, i] = qmul(G[:, k], np.broadcast_to(REST[i], (n, 4)))
        elif "Thumb" in b:      # only where it points; how it is rolled belongs to the hand
            base = qmul(G[:, k], np.broadcast_to(REST[i], (n, 4)))
            have, want = qrot(base, np.broadcast_to(E_(0, 1, 0), (n, 3))), o[b][..., 1]
            ax = np.cross(have, want)
            s = np.linalg.norm(ax, axis=1, keepdims=True)
            G[:, i] = qmul(quat(ax / np.maximum(s, 1e-9) * np.arctan2(s, (have * want).sum(1, keepdims=True))), base)
    r, pos = finish_pose(smooth_signs(G), mid * LEG)
    return smooth_signs(r), pos


def calm_wrists(r, most=38.0):
    """Hands thrown far back or forward at the wrist are a habit of single speakers; beyond a limit they go along less."""
    for S in ("Left", "Right"):
        i = IX[S + "Hand"]
        v = rotvec(qmul(np.broadcast_to(qinv(REST[i]), (len(r), 4)), r[:, i]))
        x = np.degrees(v[:, 0])
        over = np.maximum(np.abs(x) - most, 0)
        v[:, 0] = np.radians(np.sign(x) * (np.minimum(np.abs(x), most) + 18 * np.tanh(over / 40)))
        r[:, i] = qmul(np.broadcast_to(REST[i], (len(r), 4)), quat(v))
    return r


def easy_arms(r, elbow=0.82, wrist=0.6, most=14.0, rest=(2.0, 0.0, 2.0)):
    """Arms of someone walking. The few marks on hand and forearm bend the wrist by a constant amount that nobody has, and
    sometimes flip it over: what is left is how it moves, about a hand in line with the forearm. The elbow, too, hangs straighter."""
    r = r.copy()
    n = len(r)
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        i = IX[S + "Hand"]
        v = rv(qmul(np.broadcast_to(qinv(REST[i]), (n, 4)), r[:, i]))
        ok = (np.abs(v[:, 1] - np.median(v[:, 1])) < np.radians(45)) & (np.linalg.norm(v, axis=1) < np.radians(80))
        if ok.sum() < n // 3:
            v = v * 0
        elif not ok.all():
            k = np.flatnonzero(ok)
            v = np.stack([np.interp(np.arange(n), np.concatenate([k - n + 1, k, k + n - 1]), np.tile(v[k, c], 3)) for c in range(3)], 1)
        a = np.radians(most)
        v = np.radians(np.array(rest) * [1, m, m]) + a * np.tanh((v - v.mean(0)) * wrist / a)
        r[:, i] = qmul(np.broadcast_to(REST[i], (n, 4)), quat(v))
        i = IX[S + "LowerArm"]
        v = rv(qmul(np.broadcast_to(qinv(REST[i]), (n, 4)), r[:, i]))
        r[:, i] = qmul(np.broadcast_to(REST[i], (n, 4)), quat(v * [elbow, 1, 1]))
    return smooth_signs(r)


def lively(r, trunk=1.5, head=1.25, seconds=5.0, fps=30):
    """The suits of these recordings damp the back: how trunk and head move about their slow mean is made larger again."""
    r = r.copy()
    k = int(seconds * fps / 2) * 2 + 1
    w = np.hanning(k + 2)[1:-1]
    w /= w.sum()
    for b, g in (("Spine", trunk), ("Chest", trunk), ("UpperChest", trunk), ("Neck", head), ("Head", head)):
        i = IX[b]
        q = smooth_signs(r[:, i:i + 1])[:, 0]
        m = np.stack([np.convolve(np.pad(q[:, c], k // 2, mode="edge"), w, "valid") for c in range(4)], 1)
        m /= np.linalg.norm(m, axis=1, keepdims=True)
        v = rotvec(qmul(qinv(m), q))
        a = np.linalg.norm(v, axis=1, keepdims=True)
        most = np.radians(14)      # what is already large grows no more
        r[:, i] = qmul(m, quat(v * (1 + (g - 1) * np.exp(-(a / most) ** 2))))
    return r


def smooth(x, seconds, fps):
    """Average over a bell of this width; the ends are held."""
    k = max(int(seconds * fps / 2) * 2 + 1, 3)
    w = np.hanning(k + 2)[1:-1]
    y = np.asarray(x, float).reshape(len(x), -1)
    y = np.stack([np.convolve(np.pad(y[:, c], k // 2, mode="edge"), w / w.sum(), "valid") for c in range(y.shape[1])], 1)
    return y.reshape(np.shape(x))


def soft_wrists(r, free=28.0, more=20.0):
    """How far a hand leans out of the line of its forearm: up to `free` degrees as recorded, beyond it ever less."""
    r = r.copy()
    for S in ("Left", "Right"):
        i = IX[S + "Hand"]
        q = qmul(np.broadcast_to(qinv(REST[i]), (len(r), 4)), r[:, i])
        q = q * np.sign(q[:, 3:] + 1e-12)
        t = q * [0, 1, 0, 1]
        t = t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-6)
        v = rv(qmul(q, qinv(t)))
        a = np.degrees(np.linalg.norm(v, axis=1, keepdims=True))
        to = np.where(a > free, free + more * np.tanh((a - free) / (2 * more)), a)
        r[:, i] = qmul(np.broadcast_to(REST[i], (len(r), 4)), qmul(quat(v * to / np.maximum(a, 1e-6)), t))
    return smooth_signs(r)


def firm_wrists(r, pos, fps):
    """A raised hand may sink at the wrist while it moves, but nobody holds it hanging: what lasts is lifted into the line of the
    forearm. An open palm may lie a little lower than one that points down."""
    r = smooth_signs(r)
    for S in ("Left", "Right"):
        i, k, u = IX[S + "Hand"], IX[S + "LowerArm"], IX[S + "UpperArm"]
        G, X = M.fk(r, pos)
        n = len(r)
        fore = qrot(G[:, k], np.broadcast_to(E_(0, 1, 0), (n, 3)))
        hand = qrot(G[:, i], np.broadcast_to(E_(0, 1, 0), (n, 3)))
        palm = qrot(G[:, i], np.broadcast_to(E_(0, 0, 1), (n, 3)))[:, 1]
        drop = np.degrees(np.arcsin(np.clip(fore[:, 1], -1, 1)) - np.arcsin(np.clip(hand[:, 1], -1, 1)))
        up = np.clip((X[:, i, 1] - X[:, u, 1] + 0.44) / 0.14, 0, 1)
        over = np.maximum(drop - 3.0 - 9.0 * np.clip((palm + 0.2) / 0.6, 0, 1), 0) * up
        lasts = np.minimum(smooth(over, 0.8, fps), smooth(np.maximum(over, smooth(over, 0.3, fps)), 0.2, fps)) * 0.9
        ax = np.cross(hand, np.broadcast_to(E_(0, 1, 0), (n, 3)))
        ax = ax / np.maximum(np.linalg.norm(ax, axis=1, keepdims=True), 1e-6)
        r[:, i] = qmul(qinv(G[:, k]), qmul(quat(ax * np.radians(lasts)[:, None]), G[:, i]))
    return smooth_signs(r)


def straight_wrists(r, pos, fps, free=9.0, much=0.65):
    """While somebody talks the hand leans out of the line of the forearm for a moment, with the stroke. What lasts longer than
    that looks like a cramp, most of all sideways: it goes back towards the line. Hands that hold each other stay."""
    r = smooth_signs(r)
    G, X = M.fk(r, pos)
    apart = np.linalg.norm(X[:, IX["LeftHand"]] - X[:, IX["RightHand"]], axis=1)
    alone = smooth(np.clip((apart - 0.20) / 0.10, 0, 1), 0.3, fps)
    for S in ("Left", "Right"):
        i = IX[S + "Hand"]
        q = qmul(np.broadcast_to(qinv(REST[i]), (len(r), 4)), r[:, i])
        q = q * np.sign(q[:, 3:] + 1e-12)
        t = q * [0, 1, 0, 1]
        t = t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-6)
        v = np.degrees(rv(qmul(q, qinv(t))))
        lasts = np.stack([smooth(v[:, k], 0.35, fps) for k in range(3)], 1) * [0.8, 1, 1.15]
        a = np.linalg.norm(lasts, axis=1, keepdims=True)
        off = lasts / np.maximum(a, 1e-6) * np.maximum(a - free, 0) * much * alone[:, None]
        r[:, i] = qmul(np.broadcast_to(REST[i], (len(r), 4)), qmul(quat(np.radians(v - off)), t))
    return smooth_signs(r)


def free_elbows(r, pos, fps, back=34.0, away_=7.0):
    """An elbow that stays at the ribs while the forearm points out to the side looks tied on, and few shoulders can turn that far.
    The elbow gives way backwards and a little outwards, the hand stays about where it is."""
    r = smooth_signs(r)
    n = len(r)
    G, X = M.fk(r, pos)
    left = X[:, IX["LeftUpperArm"]] - X[:, IX["RightUpperArm"]]
    left = left * [1, 0, 1]
    left = left / np.linalg.norm(left, axis=1, keepdims=True)
    front = np.cross(left, np.broadcast_to(E_(0, 1, 0), (n, 3)))
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        c, u, k, i = (IX[S + b] for b in ("Shoulder", "UpperArm", "LowerArm", "Hand"))
        d = lambda a, b: (X[:, b] - X[:, a]) / np.linalg.norm(X[:, b] - X[:, a], axis=1, keepdims=True)
        out = (d(k, i) * left).sum(1) * m
        lift = np.degrees(np.arccos(np.clip(-d(u, k)[:, 1], -1, 1)))
        up = np.clip((X[:, i, 1] - X[:, u, 1] + 0.46) / 0.14, 0, 1)
        w = smooth(np.clip((out - 0.22) / 0.4, 0, 1) * np.clip((38 - lift) / 20, 0, 1) * up, 0.45, fps)
        ax = d(u, i)
        e = X[:, k] - X[:, u]
        way = np.sign((np.cross(ax, e) * front).sum(1))      # which way round brings the elbow back
        q = quat(ax * (-way * np.radians(back) * w)[:, None])
        a = quat(front * (m * np.radians(away_) * w)[:, None])      # the whole arm a little away from the body
        g = {c: G[:, c], u: qmul(a, qmul(q, G[:, u])), k: qmul(a, qmul(q, G[:, k])), i: qmul(a, slerp(G[:, i], qmul(q, G[:, i]), np.full((n, 1), 0.6)))}
        g[c] = qmul(quat(front * (m * np.radians(3.0) * w)[:, None]), G[:, c])
        for b in (c, u, k, i):
            r[:, b] = qmul(qinv(g[PAR[b]] if PAR[b] in g else G[:, PAR[b]]), g[b])
    return smooth_signs(r)


def own_legs(c, fps):
    """Bodies in the recordings are not built like the one the motions are kept on. Pelvis and feet are brought to where the
    recorded turns of the legs put them: the pelvis rides over the foot that carries, a foot in the air hangs on its leg. Only what
    two feet on the ground cannot agree on is left to the knees. Without this everybody walks with bent knees."""
    r, pos, ank, con = c["r"], c["pos"], c["ank"], c["con"] > 0
    n = len(r)
    F = M.fk(r, pos)[1][:, [IX["LeftFoot"], IX["RightFoot"]]]
    e = ank - F
    on = con.any(1)
    if on.mean() < 0.15 or np.median(np.linalg.norm(e[con], axis=1)) > 0.09:
        return c      # climbing, rolling: hands or a prop carry
    k = max(int(0.12 * fps) * 2 + 1, 3)
    w = np.hanning(k + 2)[1:-1]
    w /= w.sum()
    loop = bool(c["loop"])
    def low(y):
        y = np.asarray(y, float)
        if loop:      # the last frame is the first one again
            y = np.concatenate([y[:-1]] * 3)[n - 1 - k:2 * (n - 1) + k + 1]
            o = np.stack([np.convolve(y[:, j], w, "same") for j in range(y.shape[1])], 1)[k:k + n]
            return o
        return np.stack([np.convolve(np.pad(y[:, j], k // 2, mode="edge"), w, "valid") for j in range(y.shape[1])], 1)
    a = low(con)
    # the foot in front decides, its leg is almost straight and shows every millimetre; the one behind has its heel up already
    up = np.maximum(ank[..., 1] - np.quantile(ank[..., 1], 0.05), 0)
    a = a * a * (3 - 2 * a) * np.exp(-np.maximum(up - 0.012, 0) / 0.022) + 1e-3 * np.exp(-np.maximum(ank[..., 1] - ank[..., 1].min(), 0) / 0.05) + 1e-6
    d = (e * a[..., None]).sum(1) / a.sum(1, keepdims=True)
    d = np.clip(d, -0.07, 0.07)
    for _ in range(3):      # softly: the pelvis was recorded without any jolt
        d = low(d)
    # a foot that comes down goes over softly; one that leaves rolls off its toes and is let go before the last of them is up
    hold = np.clip(low(np.clip(low(con) * 6, 0, 1)), 0, 1)
    L = max(int(0.15 * fps), 2)
    for s in (0, 1):
        for b in range(n):
            if con[b - 1 if b else (n - 2 if loop else 0), s] and not con[b, s]:
                for j in range(-L, L + 1):
                    i = b + j
                    if loop:
                        i %= n - 1
                    if 0 <= i < n:
                        u = np.clip(-j / L, 0, 1)
                        hold[i, s] = min(hold[i, s], 1 - (1 - u * u * (3 - 2 * u)) * np.clip((up[i, s] - 0.05) / 0.05, 0, 1))
        if loop:
            hold[-1, s] = hold[0, s]
    keep = low(hold)[..., None]
    A = F + d[:, None]
    # nothing sinks into the ground on the way
    G = M.fk(r, pos)[0]
    at = M.fk(REST[None], pos[:1])[1][0]
    for s, S in enumerate(("Left", "Right")):
        f = qmul(G[:, IX[S + "Foot"]], np.broadcast_to(qinv(GREST[IX[S + "Foot"]]), (n, 4)))
        for o in (at[IX[S + "Toes"]] - at[IX[S + "Foot"]], np.array([0, at[IX[S + "Toes"], 1] - at[IX[S + "Foot"], 1], -0.05])):
            y = lambda q: q[:, s, 1] + qrot(f, np.broadcast_to(o, (n, 3)))[:, 1]
            A[:, s, 1] += np.maximum(np.minimum(y(ank), 0.03) - y(A), 0)
    return dict(c, pos=pos + d, ank=ank * keep + A * (1 - keep))


def go_along(r, pos, fps, lag=0.08, much=1.0):
    """Gestures come from the trunk: chest, shoulders and weight set out a moment before the hands, and one hand leads the
    other. The suits of these recordings caught the arms much better than the back, so this is put back in from where the
    hands are: the shoulder on the side of the higher hand comes forward, both hands up open the chest, the pelvis gives way."""
    r, pos = smooth_signs(r), pos.copy()
    n = len(r)
    G, X = M.fk(r, pos)
    turn_ = yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4))))
    here = lambda q: qrot(qinv(turn_), q)
    hand = {S: here(X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) for S in ("Left", "Right")}
    # one hand leads: the one that travels less comes a little later, unless they hold each other
    way = {S: np.linalg.norm(np.diff(hand[S], axis=0), axis=1).sum() for S in hand}
    late = min(way, key=way.get)
    apart = np.linalg.norm(hand["Left"] - hand["Right"], axis=1)
    w = smooth(np.clip((apart - 0.16) / 0.14, 0, 1), 0.5, fps)
    t = np.clip(np.arange(n) - lag * fps * w, 0, n - 1.001)
    i, f = t.astype(int), (t % 1)[:, None]
    for b in BONES:
        if b.startswith(late) and not any(x in b for x in ("Leg", "Foot", "Toes")):
            k = IX[b]
            r[:, k] = slerp(r[i, k], r[i + 1, k], f)
    G, X = M.fk(r, pos)
    hand = {S: here(X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) for S in ("Left", "Right")}
    up = {S: np.clip((hand[S][:, 1] + 0.32) / 0.45, 0, 1.3) for S in hand}
    out = {S: np.clip((hand[S][:, 2] - 0.05) / 0.35, 0, 1.3) + np.clip((np.abs(hand[S][:, 0]) - 0.20) / 0.25, 0, 1.2) * 0.6 for S in hand}
    reach = {S: up[S] * 0.6 + out[S] * 0.5 * np.clip(up[S] * 3, 0, 1) for S in hand}
    lead = max(1, int(round(0.10 * fps)))
    def signal(x):
        x = smooth(x, 0.55, fps)
        x = x - 0.75 * smooth(x, 7.0, fps)
        return np.concatenate([x[lead:], np.repeat(x[-1:], lead)])
    side = signal(reach["Left"] - reach["Right"])
    both = signal((reach["Left"] + reach["Right"]) / 2)
    # degrees: pitch, yaw (left positive), roll about the front (left side up is positive)
    v = np.radians(np.stack([-4.5 * both, -6.0 * side, 2.5 * side], 1)) * much
    share = {"Hips": 0.22, "Spine": 0.5, "Chest": 0.78, "UpperChest": 1.0, "Neck": 0.6, "Head": 0.3}
    N = G.copy()
    for b in BONES:
        k = share.get(b, 0.0 if any(x in b for x in ("Leg", "Foot", "Toes")) else 1.0)
        if k:
            N[:, IX[b]] = qmul(quat(qrot(turn_, v * k)), G[:, IX[b]])
    for S, m in (("Left", 1.0), ("Right", -1.0)):      # the shoulder girdle rises with the arm
        e = np.radians(9.0) * smooth(np.clip((up[S] - 0.45) / 0.7, 0, 1), 0.3, fps) * m * much
        k = IX[S + "Shoulder"]
        N[:, k] = qmul(quat(qrot(turn_, np.stack([0 * e, 0 * e, e], 1))), N[:, k])
    for b in BONES:
        k = IX[b]
        r[:, k] = N[:, k] if k == 0 else qmul(qinv(N[:, PAR[k]]), N[:, k])
    # the weight goes to the other side of the leading hand, and a little back when both reach forward
    s = smooth(side, 0.5, fps)
    z = smooth(both, 0.5, fps)
    pos = pos + qrot(turn_, np.stack([-0.016 * s, 0 * s, -0.012 * z], 1)) * much
    return smooth_signs(r), pos


def weight_moves(c, want=(0.095, 0.0, 0.06), yaw=5.0, roll=2.6):
    """Many of these people were told to stay on their mark: arms and head talk above legs that are nailed down. What the pelvis
    does do about its slow mean is made larger until it is as much as with those who stood freely, and where that is little the
    gestures lead it: it gives way from the hand that reaches out and turns a little with it. Feet stay where they are."""
    r, pos, fps = c["r"].copy(), c["pos"].copy(), c.get("fps", 30)
    n = len(r)
    if n < 6 * fps:
        return c
    span = np.median([np.ptp(pos[i:i + 5 * fps], axis=0) for i in range(0, n - 5 * fps, fps)], axis=0)
    free = float(np.clip(1.25 - span[0] / 0.10, 0, 1))      # 1 = stands like a post
    if free <= 0:
        return c
    m = smooth(pos, 8.0, fps)
    d = smooth(pos - m, 0.25, fps)
    for k in (0, 2):
        g = np.clip(want[k] / max(span[k], 1e-4), 1.0, 2.4) - 1.0
        x = d[:, k] * g
        pos[:, k] += want[k] * 0.6 * np.tanh(x / (want[k] * 0.6))
    G, X = M.fk(r, pos)
    turn_ = yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4))))
    here = lambda q: qrot(qinv(turn_), q)
    hand = {S: here(X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) for S in ("Left", "Right")}
    up = {S: np.clip((hand[S][:, 1] + 0.30) / 0.40, 0, 1.2) for S in hand}
    out = {S: up[S] * (0.5 + np.clip((np.abs(hand[S][:, 0]) - 0.15) / 0.25, 0, 1.2)) for S in hand}
    side = smooth(out["Left"] - out["Right"], 0.7, fps)
    side = np.tanh(side - 0.6 * smooth(side, 8.0, fps)) * free
    both = smooth(out["Left"] + out["Right"], 0.7, fps)
    both = np.tanh((both - smooth(both, 8.0, fps)) * 0.7) * free
    lead = max(1, int(0.12 * fps))
    early = lambda x: np.concatenate([x[lead:], np.repeat(x[-1:], lead)])
    side, both = early(side), early(both)
    pos += qrot(turn_, np.stack([-0.034 * side, 0 * side, 0.016 * both], 1))
    # the pelvis turns with the arm and sinks on the side that carries less; from the chest up everything stays where it was
    v = np.radians(np.stack([0 * side, -yaw * side, roll * side], 1))
    N = G.copy()
    for b, k in (("Hips", 1.0), ("Spine", 0.55)):
        N[:, IX[b]] = qmul(quat(qrot(turn_, v * k)), G[:, IX[b]])
    for b in ("Hips", "Spine", "Chest", "LeftUpperLeg", "RightUpperLeg"):
        k = IX[b]
        r[:, k] = N[:, k] if k == 0 else qmul(qinv(N[:, PAR[k]]), N[:, k] if b in ("Spine", "Chest") else G[:, k])
    return dict(c, r=smooth_signs(r), pos=pos)


def less_rocking(c, most=0.105, tilt=0.55):
    """Somebody who rocks from one leg to the other all the time looks restless as soon as the words are calm ones: as far as with
    other people, and the trunk leans over less. Where the arms point and where the face looks stays."""
    r, pos, fps = c["r"].copy(), c["pos"].copy(), c.get("fps", 30)
    n = len(r)
    if n < 6 * fps:
        return c
    span = np.median([np.ptp(pos[i:i + 5 * fps, 0]) for i in range(0, n - 5 * fps, fps)])
    quick = np.abs(np.diff(smooth(M.fk(r, pos)[1][:, IX["Head"]], 0.1, fps)[:, 0])).mean() * fps      # the head of most speakers goes aside with 5 cm/s
    k = min(most / span, 0.062 / quick, 1.0)
    if k > 0.97:
        return c
    tilt = max(tilt * min(0.075 / quick, 1.0), 0.3)
    m = smooth(pos, 6.0, fps)
    pos[:, 0] = m[:, 0] * (0.5 + 0.5 * k) + (pos[:, 0] - m[:, 0]) * k
    G, X = M.fk(r, pos)
    turn_ = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    v = qrot(qinv(turn_), X[:, IX["Neck"]] - X[:, IX["Hips"]])
    a = np.arctan2(v[:, 0], v[:, 1])      # above 0 = over to the left
    a = smooth((a * (1 - tilt))[:, None], 0.2, fps)[:, 0]
    ax = qrot(turn_, np.broadcast_to(E_(0, 0, 1), (n, 3)))
    N = G.copy()
    for b, w in (("Spine", 0.55), ("Chest", 0.85), ("UpperChest", 1.0), ("Neck", 0.7), ("Head", 0.45)):
        N[:, IX[b]] = qmul(quat(ax * (a * w)[:, None]), G[:, IX[b]])
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head"):
        j = IX[b]
        r[:, j] = qmul(qinv(N[:, PAR[j]]), N[:, j])
    # an arm that hangs keeps hanging
    for S in ("Left", "Right"):
        j, sh = IX[S + "UpperArm"], IX[S + "Shoulder"]
        down = np.clip((-qrot(G[:, j], np.broadcast_to(E_(0, 1, 0), (n, 3)))[:, 1] - 0.6) / 0.35, 0, 1)[:, None]
        was = qmul(N[:, IX["UpperChest"]], qmul(qinv(G[:, IX["UpperChest"]]), G[:, j]))
        g = slerp(was, G[:, j], down)
        shoulder = qmul(N[:, IX["UpperChest"]], r[:, sh])
        r[:, j] = qmul(qinv(shoulder), g)
    return dict(c, r=smooth_signs(r), pos=pos)


def swing(r, pos, S, deg):
    """Turns an upper arm to the front by deg (one number or one a frame), about the axis through both shoulders."""
    n = len(r)
    G, _ = M.fk(r, pos)
    j = IX[S + "UpperArm"]
    turn_ = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    ax = qrot(turn_, np.broadcast_to(M.E_(-1, 0, 0), (n, 3))) * np.radians(np.broadcast_to(deg, (n,)))[:, None]
    r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(quat(ax), G[:, j]))
    return r


def arm_angles(r, pos, S):
    """How far the hand is in front of the shoulder (degrees, 0 = straight below), and the bend of the elbow."""
    G, X = M.fk(r, pos)
    turn_ = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (len(r), 4))))
    h = qrot(qinv(turn_), X[:, IX[S + "Hand"]] - X[:, IX[S + "UpperArm"]])
    a, b = unit(X[:, IX[S + "LowerArm"]] - X[:, IX[S + "UpperArm"]]), unit(X[:, IX[S + "Hand"]] - X[:, IX[S + "LowerArm"]])
    return np.degrees(np.arctan2(h[:, 2], -h[:, 1])), np.degrees(np.arccos(np.clip((a * b).sum(1), -1, 1)))


def even_swing(c, to=5.0, much=0.7):
    """The marks on the shoulder sit a little differently on everybody, so some seem to swing only in front of the body and others
    only behind it. The middle of the swing comes near to where it is with most people: the hand just in front of the hip."""
    r = c["r"].copy()
    for S in ("Left", "Right"):
        mid = arm_angles(r, c["pos"], S)[0][:-1].mean()
        r = swing(r, c["pos"], S, (to - mid) * much)
    return smooth_signs(r)


def soft_elbows(r, pos, least=13.0):
    """No arm hangs like a stick: an elbow is bent by about least degrees at the smallest."""
    r = r.copy()
    for S in ("Left", "Right"):
        e = arm_angles(r, pos, S)[1]
        want = least + np.log1p(np.exp((e - least) / 5.0)) * 5.0
        j = IX[S + "LowerArm"]
        x = np.radians(np.maximum(want - e, 0))
        r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return smooth_signs(r)


def first_step(c, off, land, side=0.040, arm=15.0):
    """Before the right foot can leave the ground the weight has to be over the left one, and the left arm answers the right leg.
    In these takes of single steps both are hardly there. off, land: when the right foot leaves and comes down, seconds."""
    r, pos, fps = c["r"].copy(), c["pos"].copy(), c.get("fps", 30)
    t = np.arange(len(r)) / fps
    bell = lambda m, a, b: np.exp(-((t - m) / np.where(t < m, a, b)) ** 2)
    way = np.stack([side * bell(off, 0.26, 0.24), 0 * t, 0.010 * bell(off, 0.18, 0.2)], 1)      # put on last, see pack()
    r = swing(r, pos, "Left", arm * bell((off + land) / 2 + 0.06, 0.22, 0.24))
    r = soft_elbows(r, pos)
    j = IX["LeftLowerArm"]
    x = np.radians(9.0 * bell((off + land) / 2 + 0.12, 0.22, 0.26))
    r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r), shift=way)


def let_go(r, pos, fps, S, a, b, rest, much=0.85, down=0.55, up=0.5):
    """An arm that stays in the air for no reason sinks between a and b (seconds) towards how it hangs."""
    r = r.copy()
    t = np.arange(len(r)) / fps
    w = np.clip((t - a) / down, 0, 1), np.clip((b - t) / up, 0, 1)
    w = np.minimum(w[0] ** 2 * (3 - 2 * w[0]), w[1] ** 2 * (3 - 2 * w[1])) * much
    w = smooth(w[:, None], 0.12, fps)
    for name in M.BONES:
        if name.startswith(S) and not any(x in name for x in ("Leg", "Foot", "Toes")):
            j = IX[name]
            q = rest[j] * np.sign((r[:, j] * rest[j]).sum(1, keepdims=True) + 1e-12)
            r[:, j] = slerp(r[:, j], q, w)
    return smooth_signs(r)


def comb(c, S="Right"):
    """Fingers that go through hair bend one after the other behind the ear and let go of it one after the other."""
    r, fps = c["r"].copy(), c.get("fps", 30)
    X = M.fk(r, c["pos"])[1]
    w = smooth(np.clip((X[:, IX[S + "Hand"], 1] - X[:, IX["Neck"], 1] + 0.02) / 0.10, 0, 1)[:, None], 0.35, fps)[:, 0]
    if w.max() <= 0:
        return c
    t = np.cumsum(w) / max(w.sum(), 1e-6)
    for f, a, late in (("Index", 7, 0.0), ("Middle", 13, 0.05), ("Ring", 18, 0.10), ("Little", 23, 0.16)):
        for part, much in (("Proximal", 0.8), ("Intermediate", 1.5), ("Distal", 0.8)):
            j = IX[S + f + part]
            x = np.radians(a * much * w * (1.5 * np.clip((t - late) * 3.0, 0, 1) + 0.4) * (1 - 1.05 * np.clip((t - late - 0.50) / 0.35, 0, 1)))
            r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def follow_look(c, free=14.0, share=0.42, most=17.0, lag=0.16):
    """Whoever looks to the side for more than a moment takes the shoulders along, a little later than the eyes. In these takes
    the neck does it alone. The head keeps looking where it looks."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    G, _ = M.fk(r, c["pos"])
    look = lambda b: np.degrees(2 * np.arctan2(*yaw_of(qmul(G[:, IX[b]], np.broadcast_to(qinv(GREST[IX[b]]), (n, 4))))[:, [1, 3]].T))
    d = (look("Head") - look("UpperChest") + 180) % 360 - 180
    x = np.sign(d) * np.maximum(np.abs(d) - free, 0) * share
    x = smooth((most * np.tanh(x / most))[:, None], 0.55, fps)[:, 0]
    k = int(lag * fps)
    x = np.concatenate([np.repeat(x[:1], k), x[:n - k]])
    if np.abs(x).max() < 1.5:
        return c
    N = G.copy()
    up = lambda a: np.stack([0 * a, np.sin(np.radians(a) / 2), 0 * a, np.cos(np.radians(a) / 2)], 1)
    for b, w in (("Hips", 0.12), ("Spine", 0.4), ("Chest", 0.72), ("UpperChest", 1.0), ("Neck", 0.5)):
        N[:, IX[b]] = qmul(up(x * w), G[:, IX[b]])
    for b in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperLeg", "RightUpperLeg"):
        j = IX[b]
        r[:, j] = N[:, j] if j == 0 else qmul(qinv(N[:, PAR[j]]), N[:, j])
    return dict(c, r=smooth_signs(r))


def chest_against(c, want=9.0):
    """Walking, the chest turns against the pelvis, the more the freer somebody walks. With some of the measured people hardly
    anything of it is left, because the marks sat on a loose shirt: brought up to what is usual at this speed."""
    r, n = c["r"].copy(), len(c["r"])
    G, _ = M.fk(r, c["pos"])
    a = np.unwrap(2 * np.arctan2(*yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))[:, [1, 3]].T))
    d = np.degrees(a - a[:-1].mean())
    v = float(np.linalg.norm(c["vel"]))
    want = want * float(np.clip(v / 1.5, 0.6, 1.25))
    k = float(np.clip(want / max(np.ptp(d), 1.0), 1.0, 2.6)) - 1.0
    if k <= 0.02:
        return c
    x = np.radians(d * k)
    up = lambda a: np.stack([0 * a, np.sin(a / 2), 0 * a, np.cos(a / 2)], 1)
    N = G.copy()
    for b, w in (("Spine", 0.3), ("Chest", 0.7), ("UpperChest", 1.0), ("Neck", 0.4)):
        N[:, IX[b]] = qmul(up(x * w), G[:, IX[b]])
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head"):
        j = IX[b]
        r[:, j] = qmul(qinv(N[:, PAR[j]]), N[:, j])
    return dict(c, r=smooth_signs(r))


FINGERS = ("Index", "Middle", "Ring", "Little")


def soft_hands(r, fps, least=((9, 14, 6), (14, 19, 8), (19, 23, 10), (22, 25, 11)), wrist=22.0):
    """A hand that is held open is no paddle: the fingers keep a slight bend, more from finger to finger towards the little one,
    and the back of the hand is not pressed towards the forearm."""
    r = r.copy()
    n = len(r)
    for S in ("Left", "Right"):
        for f, l in zip(FINGERS, least):
            for part, w in zip(("Proximal", "Intermediate", "Distal"), l):
                b = S + f + part
                if b not in IX:
                    continue
                j = IX[b]
                q = qmul(np.broadcast_to(qinv(REST[j]), (n, 4)), r[:, j])
                a = np.degrees(2 * np.arctan2(q[:, 0], q[:, 3]))
                a = (a + 180) % 360 - 180
                x = np.log1p(np.exp((w - a) / 4.0)) * 4.0
                x = np.radians(smooth(np.minimum(x, 40)[:, None], 0.15, fps)[:, 0])
                r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
        j = IX[S + "Hand"]
        q = qmul(np.broadcast_to(qinv(REST[j]), (n, 4)), r[:, j])
        a = (np.degrees(2 * np.arctan2(q[:, 0], q[:, 3])) + 180) % 360 - 180      # below 0 = bent back
        over = np.maximum(-a - wrist, 0)
        x = np.radians(smooth((over - 14.0 * np.tanh(over / 28.0))[:, None], 0.12, fps)[:, 0])
        r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return smooth_signs(r)


def last_step(c, high=0.05):
    """First and last frame and side of the last step in which a foot really leaves the ground."""
    con, y = c["con"].reshape(len(c["r"]), 2) > 0, c["ank"][:, :, 1]
    best = (-1, -1, 0)
    for s in (0, 1):
        a = None
        for i in range(len(con) + 1):
            if i < len(con) and not con[i, s]:
                a = i if a is None else a
            elif a is not None:
                if y[a:i, s].max() - np.quantile(y[:, s], 0.05) > high and i - 1 > best[1]:
                    best = (a, i - 1, s)
                a = None
    return best


def feet_hold(c):
    """A foot that stands does not turn on the floor with the body: it keeps its direction until it is lifted and turns in the air.
    The first stand keeps how it began, the last one how it ends."""
    r, fps, n = smooth_signs(c["r"].copy()), c.get("fps", 30), len(c["r"])
    G, _ = M.fk(r, c["pos"])
    for s, S in enumerate(("Left", "Right")):
        j = IX[S + "Foot"]
        sole = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        y = yaw_of(sole)
        yaw = np.unwrap(2 * np.arctan2(y[:, 1], y[:, 3]))
        on = c["con"][:, s] > 0
        e = np.flatnonzero(np.diff(np.concatenate([[0], on.astype(int), [0]])))
        seg = [(a, b) for a, b in zip(e[::2], e[1::2]) if b - a > 0.12 * fps]
        if len(seg) < 2:
            continue
        d = np.full(n, np.nan)
        for k, (a, b) in enumerate(seg):
            want = yaw[a] if k == 0 else 0.35 * yaw[min(a + int(0.1 * fps), b - 1)] + 0.65 * yaw[b - 1] if k == len(seg) - 1 else yaw[a:b].mean()
            d[a:b] = want - yaw[a:b]
        for (_, a), (b, _) in zip(seg, seg[1:]):
            u = np.arange(1, b - a + 1) / (b - a + 1)
            u = 0.45 * u + 0.55 * u * u * (3 - 2 * u)      # all the way through the air, not in a flick
            d[a:b] = yaw[a - 1] + d[a - 1] + (yaw[b] + d[b] - yaw[a - 1] - d[a - 1]) * u - yaw[a:b]
        ok = ~np.isnan(d)
        d = np.interp(np.arange(n), np.flatnonzero(ok), d[ok])
        q = np.stack([0 * d, np.sin(d / 2), 0 * d, np.cos(d / 2)], 1)
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(q, G[:, j]))
    return dict(c, r=smooth_signs(r))


def even_pace(c, keep=0.5):
    """Between two steps the pelvis gets slower and faster by a tenth. In some recordings it is a third, and with a change to
    another walk on top that looks like a push."""
    pos, fps, n = c["pos"].copy(), c.get("fps", 30), len(c["pos"])
    k = int(0.9 * fps)
    p = pos[:, [0, 2]]
    q = np.concatenate([p[0] + (p[0] - p[1:k + 1][::-1]), p, p[-1] + (p[-1] - p[-k - 1:-1][::-1])])
    w = np.exp(-0.5 * (np.arange(-k, k + 1) / (0.20 * fps)) ** 2)
    w /= w.sum()
    low = np.stack([np.convolve(q[:, j], w, "valid") for j in (0, 1)], 1)
    speed = np.linalg.norm(np.gradient(low, axis=0), axis=1) * fps
    on = smooth((np.clip((speed - 0.5) / 0.5, 0, 1) * (1 - keep))[:, None], 0.3, fps)
    pos[:, [0, 2]] = p + (low - p) * on
    return dict(c, pos=pos)


def low_close(c, much=0.52):
    """Whoever stops does not throw the last foot up behind as in full walk: it comes in low."""
    r, ank, fps = c["r"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(r)
    a, b, s = last_step(c)
    if b < 0:
        return c
    x = np.clip((np.arange(n) - a + 0.10 * fps) / max(b - a + 0.10 * fps, 1), 0, 1)
    w = much * np.clip(np.sin(x * np.pi) * 1.6, 0, 1)
    low = np.quantile(ank[:, s, 1], 0.05)
    ank[:, s, 1] = low + (ank[:, s, 1] - low) * (1 - w)
    S = ("Left", "Right")[s]
    G, _ = M.fk(r, c["pos"])
    j = IX[S + "Foot"]
    f = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
    flat = qmul(yaw_of(f), np.broadcast_to(GREST[j], (n, 4)))
    g = slerp(G[:, j], flat, w[:, None])
    r[:, j] = qmul(qinv(G[:, PAR[j]]), g)
    return dict(c, r=smooth_signs(r), ank=ank)


def onto_the_seat(c):
    """The moment the seat takes over the weight: the back gives way a little and comes up again, head and shoulders later."""
    r, pos, fps = c["r"].copy(), c["pos"].copy(), c.get("fps", 30)
    t = np.arange(len(r)) / fps
    y = pos[:, 1]
    at = t[np.flatnonzero(y < y[-1] + 0.012)[0]]
    jolt = lambda late, up=0.09, down=0.24: np.exp(-((t - at - late) / np.where(t < at + late, up, down)) ** 2)
    pos[:, 1] -= 0.013 * jolt(0.03, 0.07, 0.12) - 0.004 * jolt(0.32, 0.12, 0.16)
    for b, e, late in (("Spine", 7.0, 0.07), ("Chest", 5.6, 0.12), ("Neck", 4.0, 0.17), ("Head", 5.0, 0.23)):
        x = np.radians(e * jolt(late))
        r[:, IX[b]] = qmul(r[:, IX[b]], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r), pos=pos)


def near_arms(c, rest, keep=(0.45, 0.65), hand=0.35):
    """Somebody who turns on the spot in these recordings holds both arms off the body with open fingers, like someone about to
    draw. The arms come closer to how they hang when the person stands, one more than the other, and trail behind the trunk."""
    r = c["r"].copy()
    fps, n = c.get("fps", 30), len(r)
    for k, S in enumerate(("Left", "Right")):
        for name in M.BONES:
            if not name.startswith(S) or any(x in name for x in ("Leg", "Foot", "Toes")):
                continue
            j = IX[name]
            w = hand if any(x in name for x in ("Thumb", "Index", "Middle", "Ring", "Little")) else keep[k]
            r[:, j] = slerp(np.broadcast_to(rest[j], (n, 4)), r[:, j], np.full((n, 1), w))
        # behind the trunk: the arm keeps for a moment the direction it had
        G, _ = M.fk(r, c["pos"])
        late = np.clip(np.arange(n) - (0.19 + 0.06 * k) * fps, 0, n - 1.001)
        yaw_ = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
        i, f = late.astype(int), (late % 1)[:, None]
        lag = qmul(slerp(yaw_[i], yaw_[i + 1], f), qinv(yaw_))
        j = IX[S + "UpperArm"]
        g = qmul(slerp(np.broadcast_to([0, 0, 0, 1.0], (n, 4)), lag, np.full((n, 1), 0.75)), G[:, j])
        # both arms are flung a little: one to the front, one to the back, and swing back past where they hang
        a = np.unwrap(2 * np.arctan2(yaw_[:, 1], yaw_[:, 3]))
        v = np.gradient(smooth(a[:, None], 0.25, fps)[:, 0]) * fps      # turning speed, radians a second
        x, w_, own = np.zeros(n), 0.0, 5.2 if k == 0 else 4.7
        for q in range(1, n):      # a pendulum on the shoulder that turns under it
            acc = -own * own * x[q - 1] - 2 * 0.24 * own * w_ + (v[q] - v[q - 1]) * fps * (-1.55 if k == 0 else 1.35)
            w_ += acc / fps
            x[q] = x[q - 1] + w_ / fps
        ax = qrot(yaw_, np.broadcast_to(E_(1, 0, 0), (n, 3))) * (0.5 * np.tanh(x / 0.5))[:, None]
        g = qmul(quat(ax), g)
        r[:, j] = qmul(qinv(G[:, PAR[j]]), g)
    return dict(c, r=smooth_signs(r))


def toes_in(c, most=15.0, least=2.0):
    """Feet of somebody who stands: turned out by no more than most and by no less than least degrees. The knees go along by half."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    con = c["con"].reshape(n, 2) > 0
    if con.all(1).mean() < 0.5:
        return c
    g, _ = M.fk(r, c["pos"])
    h = qmul(g[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4)))
    face = smooth(np.unwrap(2 * np.arctan2(h[:, 1], h[:, 3]))[:, None], 3.0, fps)[:, 0]
    for k, S in enumerate(("Left", "Right")):
        out = 1.0 if k == 0 else -1.0
        d = qmul(g[:, IX[S + "Foot"]], np.broadcast_to(qinv(GREST[IX[S + "Foot"]]), (n, 4)))
        yaw = (2 * np.arctan2(d[:, 1], d[:, 3]) - face + np.pi) % (2 * np.pi) - np.pi
        yaw = np.degrees(yaw) * out
        soft = np.where(yaw > most, most + (yaw - most) * 0.25, np.where(yaw < least, least + (yaw - least) * 0.4, yaw))
        a = np.radians(smooth((soft - yaw)[:, None], 0.2, fps)[:, 0]) * out
        for b, share in (("UpperLeg", 0.4), ("LowerLeg", 0.4), ("Foot", 1.0)):
            j = IX[S + b]
            q = np.stack([0 * a, np.sin(a * share / 2), 0 * a, np.cos(a * share / 2)], 1)
            g[:, j] = qmul(q, g[:, j])
        for b in ("UpperLeg", "LowerLeg", "Foot"):
            j = IX[S + b]
            r[:, j] = qmul(qinv(g[:, PAR[j]]), g[:, j])
    return dict(c, r=smooth_signs(r))


def drive_arms(r, more=1.58, front=-3.0, open_=10.0):
    """These runners were recorded on a few metres of floor and hold their arms high and still. On an open way the arms drive:
    they swing further about the shoulder, the elbows well past the back, and are a little less bent."""
    r = r.copy()
    n = len(r)
    for S in ("Left", "Right"):
        i, j = IX[S + "UpperArm"], IX[S + "LowerArm"]
        q = smooth_signs(r[:, i:i + 1])[:, 0]
        m = q[:-1].mean(0)
        m = np.broadcast_to(m / np.linalg.norm(m), (n, 4))
        r[:, i] = qmul(m, quat(rv(qmul(qinv(m), q)) * more))
        G, _ = M.fk(r, np.zeros((n, 3)))
        chest = qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4)))
        ax = qrot(chest, np.broadcast_to(M.E_(-1, 0, 0), (n, 3))) * np.radians(front)
        r[:, i] = qmul(qinv(G[:, IX[S + "Shoulder"]]), qmul(quat(ax), G[:, i]))
        r[:, j] = qmul(r[:, j], np.broadcast_to(quat(np.array([-np.radians(open_), 0, 0])), (n, 4)))
    return smooth_signs(r)


def _pitch(G, name, front):
    """How far a bone leans to the front against standing, degrees."""
    v = qrot(qmul(G[:, IX[name]], np.broadcast_to(qinv(GREST[IX[name]]), (len(G), 4))), np.broadcast_to(E_(0, 1, 0), (len(G), 3)))
    return np.degrees(np.arctan2((v * front).sum(1), v[:, 1]))


def one_back(c, name="", round_=2.5, arms=6.0):
    """Whoever runs leans as a whole, 7 degrees forwards (Teng and Powers 2014), and the back keeps the curves it has when
    standing: no more hollow in the loins than there (Levine 2007). The marks of these runners put 13 to 18 degrees into the
    loins and hold the ribs upright above them, which looks like a chest pushed out. Here the lean is shared by the
    whole back, the ribs a little further than the loins; the base of the neck stays where it was, and so does the look."""
    r, n, fps, loop = c["r"].copy(), len(c["r"]), c.get("fps", 30), bool(c["loop"])
    G, X = M.fk(r, np.zeros((n, 3)))
    front = qrot(yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4)))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
    side = np.cross(np.broadcast_to(E_(0, 1, 0), (n, 3)), front)
    tri = ("Spine", "Chest", "UpperChest")
    slow = (lambda x: np.full(n, x[:-1].mean())) if loop else (lambda x: smooth(x[:, None], 0.8, fps)[:, 0])
    p = {b: slow(_pitch(G, b, front)) for b in ("Hips",) + tri + ("Neck",)}
    long = [np.linalg.norm(OFF[IX[b]]) for b in ("Chest", "UpperChest", "Neck")]      # what lies above the joint of each
    lean = sum(p[b] * l for b, l in zip(tri, long)) / sum(long)
    hollow = np.maximum(p["Spine"], p["Chest"]) - p["UpperChest"]
    w = np.clip((hollow - 1.0) / 4.0, 0, 1)
    w = w * w * (3 - 2 * w)
    at = np.cumsum([0] + long[:-1]) + np.array(long) / 2      # height of the middle of each part
    at = at - (at * long).sum() / sum(long)
    at = at / (at[2] - at[0])
    goal = {b: lean + round_ * 2 * k for b, k in zip(tri, at)}
    goal["Hips"] = np.maximum(p["Hips"], np.minimum(0.75 * lean, p["Hips"] + 3.0))
    goal["Neck"] = p["Neck"] + 0.55 * (goal["UpperChest"] - p["UpperChest"])
    N = G.copy()
    for b in goal:
        N[:, IX[b]] = qmul(quat(side * np.radians((goal[b] - p[b]) * w)[:, None]), G[:, IX[b]])
    for b in ("Hips",) + tri + ("Neck", "Head"):
        j = IX[b]
        r[:, j] = N[:, j] if j == 0 else qmul(qinv(N[:, PAR[j]]), N[:, j])
    for S in ("Left", "Right"):      # the arms hang from the shoulder as before, and swing a little further to the front
        j, s = IX[S + "UpperArm"], IX[S + "Shoulder"]
        r[:, j] = qmul(qinv(qmul(N[:, IX["UpperChest"]], r[:, s])), qmul(quat(-side * np.radians(arms * w)[:, None]), G[:, j]))
        j = IX[S + "UpperLeg"]
        r[:, j] = qmul(qinv(r[:, 0]), G[:, j])
    if w.max() > 0.05:
        q = lambda P_, b: _pitch(P_, b, front)[:-1].mean()
        G2 = M.fk(r, np.zeros((n, 3)))[0]
        print("  %s back: pelvis %.0f loins %.0f chest %.0f ribs %.0f neck %.0f -> %.0f %.0f %.0f %.0f %.0f" % ((name,) + tuple(q(g, b) for g in (G, G2) for b in ("Hips",) + tri + ("Neck",))))
    return dict(c, r=smooth_signs(r))


def loose_arms(c, name="", elbow=35.0, late=0.055, least=14.0):
    """The arm of someone walking is a chain of pendulums: the elbow opens by a good 25 degrees from front to back (28 +- 9 in
    Kahn 2019, 30 +- 10 in Kang 2023, 14 +- 7 in Kim 2025), and the hand hangs loosely on the forearm and comes a moment later
    (wrist: 8.5 degrees in a cycle). Of both hardly anything was left in the recordings, whose hands carried few marks. When and how unevenly an elbow
    bends stays that of the person."""
    r, n, fps = c["r"].copy(), len(c["r"]), c.get("fps", 30)
    v = float(np.linalg.norm(c["vel"]))
    ring = lambda x, s: np.fft.irfft(np.fft.rfft(x[:-1]) * np.exp(-0.5 * (2 * np.pi * np.fft.rfftfreq(n - 1, 1 / fps) * s) ** 2), n - 1)
    close = lambda x: np.concatenate([x, x[:1]])
    told = []
    for S in ("Left", "Right"):
        e = arm_angles(r, c["pos"], S)[1]
        was = np.ptp(e)
        want = max(was, 0.3 * was + 0.7 * elbow * float(np.clip(v / 1.3, 0.45, 1.3)))
        k = min(want / max(was, 3.0), 3.0)
        e2 = close(ring(e, 0.03))
        mid = e2[:-1].mean()
        to = mid + (e2 - mid) * k
        to = to + max(least + 0.5 * np.ptp(to) + 0.5 - to[:-1].mean(), 0.0)      # never a stick, not even behind the body
        to = least + np.log1p(np.exp((to - least) / 4.0)) * 4.0
        j = IX[S + "LowerArm"]
        x = np.radians(to - e)
        r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
        # the middle of the swing of the hand stays where it was
        a0, a1 = arm_angles(c["r"], c["pos"], S)[0][:-1].mean(), arm_angles(r, c["pos"], S)[0][:-1].mean()
        r = swing(r, c["pos"], S, (a0 - a1) * 0.8)
        told += [was, np.ptp(arm_angles(r, c["pos"], S)[1])]
    r = trailing(dict(c, r=r), late)
    print("  %s elbows open by %.0f and %.0f degrees, before %.0f and %.0f" % (name, told[1], told[3], told[0], told[2]))
    return dict(c, r=smooth_signs(r))


def trailing(c, late=0.055, most=9.0):
    """The hand follows the forearm a moment later, about the axis both swing about."""
    r, n, fps = c["r"].copy(), len(c["r"]), c.get("fps", 30)
    G, X = M.fk(r, c["pos"])
    front = qrot(yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4)))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
    side = np.cross(np.broadcast_to(E_(0, 1, 0), (n, 3)), front)
    for S in ("Left", "Right"):
        f = X[:, IX[S + "Hand"]] - X[:, IX[S + "LowerArm"]]
        a = np.degrees(np.unwrap(np.arctan2((f * front).sum(1), -f[:, 1])))      # to the front
        t = np.arange(n)
        if c["loop"]:
            m = n - 1
            before = np.interp((t - late * fps) % m, np.arange(m + 1), np.concatenate([a[:m], a[:1]]))
            d = before - a
            d = np.fft.irfft(np.fft.rfft(d[:m]) * np.exp(-0.5 * (2 * np.pi * np.fft.rfftfreq(m, 1 / fps) * 0.03) ** 2), m)
            d = np.concatenate([d, d[:1]])
        else:
            d = smooth((np.interp(t - late * fps, t, a) - a)[:, None], 0.12, fps)[:, 0]
        d = most * np.tanh(d / most)
        j = IX[S + "Hand"]
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(quat(-side * np.radians(d)[:, None]), G[:, j]))
    return smooth_signs(r)


def settle(r, fps):
    """A joint that jumps within one frame, while it moves calmly before and after, was solved the other way round there:
    the turn is spread over a sixth of a second."""
    from scipy.ndimage import gaussian_filter1d
    r = smooth_signs(r).copy()
    k = fps / 30.0
    two = int(round(2 * k))
    for b in range(1, r.shape[1]):
        v = np.degrees(2 * np.arccos(np.abs((r[1:, b] * r[:-1, b]).sum(1)).clip(0, 1))) * fps
        near = np.maximum(np.pad(v, (two, 0), mode="edge")[:-two], np.pad(v, (0, two), mode="edge")[two:])
        spike = np.flatnonzero((v > 330) & (v > 2.4 * near + 90))
        if not len(spike):
            continue
        t = np.arange(len(r))[:, None]
        w = np.exp(-0.5 * ((t - spike[None] - 0.5) / (3.0 * k)) ** 2).max(1) ** 0.5
        q = gaussian_filter1d(r[:, b], 2.2 * k, axis=0, mode="nearest")
        q /= np.linalg.norm(q, axis=1, keepdims=True)
        r[:, b] = slerp(r[:, b], q, w[:, None])
    return smooth_signs(r)


def unhurried(r, pos, fps, top=150.0):
    """Where the head turns faster than somebody who merely looks around (degrees per second), time runs slower."""
    from scipy.ndimage import gaussian_filter1d
    r = smooth_signs(r)
    g = r[:, 0]
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head"):
        g = qmul(g, r[:, IX[b]])
    w = np.abs((g[1:] * g[:-1]).sum(1)).clip(0, 1)
    v = np.append(np.degrees(2 * np.arccos(w)) * fps, 0.0)
    v = gaussian_filter1d(v, fps * 0.05, mode="nearest")
    slow = gaussian_filter1d(np.maximum(v / top, 1.0), fps * 0.1, mode="nearest")
    at = np.concatenate([[0], np.cumsum((slow[1:] + slow[:-1]) / 2)])      # when each frame is reached, in new frames
    t = np.interp(np.arange(int(at[-1]) + 1), at, np.arange(len(r))).clip(0, len(r) - 1.001)
    i, f = t.astype(int), (t % 1)[:, None]
    return smooth_signs(slerp(r[i], r[i + 1], f[:, None])), pos[i] * (1 - f) + pos[i + 1] * f


def _hand(r, S, bend):
    """Fingers of one side (bend: name of the finger bone -> degrees), as many frames as r."""
    for b, v in bend.items():
        if b.startswith(S):
            r[:, IX[b]] = qmul(np.broadcast_to(REST[IX[b]], (len(r), 4)), np.broadcast_to(quat(np.radians(np.array(v, float))), (len(r), 4)))


def hands_at_rest(r):
    r = r.copy()
    for S in ("Left", "Right"):
        _hand(r, S, M.relaxed())
    return r


def open_hands(r):
    """Recordings without fingers: a hand that is lifted above the elbow opens."""
    o = r.copy()
    flat = {}
    for S in ("Left", "Right"):
        for f, a, b, c, sp in (("Index", 4, 9, 6, 5), ("Middle", 7, 10, 6, 1), ("Ring", 9, 13, 7, -4), ("Little", 9, 14, 8, -10)):
            flat[S + f + "Proximal"], flat[S + f + "Intermediate"], flat[S + f + "Distal"] = (a, 0, sp if S == "Left" else -sp), (b, 0, 0), (c, 0, 0)
        flat[S + "ThumbProximal"], flat[S + "ThumbDistal"] = (4, 0, 0), (6, 0, 0)
    a, b = r.copy(), r.copy()
    _, x = M.fk(r, np.zeros((len(r), 3)))
    for S in ("Left", "Right"):
        _hand(a, S, M.relaxed())
        _hand(b, S, flat)
        up = (x[:, IX[S + "Hand"]] - x[:, IX[S + "LowerArm"]])[:, 1] / 0.25
        w = np.clip((up + 0.2) / 0.7, 0, 1)
        w = np.convolve(np.pad(w * w * (3 - 2 * w), 3, mode="edge"), np.ones(7) / 7, "valid")
        for n in flat:
            if n.startswith(S):
                o[:, IX[n]] = slerp(a[:, IX[n]], b[:, IX[n]], w[:, None])
    return smooth_signs(o)


def finish(r, pos, fps, src, lic, look="look", tag="talk", loop=False, **more):
    """Feet on the ground, facing forward."""
    M.FPS = S13.FPS = fps
    r = S13.flat_feet(r, pos)
    r, pos = M.straighten(r, pos, look)
    if loop:
        r, pos = M.close_loop(r, pos, int(fps * 0.6))
    r, pos, ank, con = S13.plant(r, pos, np.zeros(3), loop)
    return dict(r=r, pos=pos, ank=ank, con=con, vel=np.zeros(3), loop=loop, fps=fps, src=src, lic=lic, tag=tag, **more)


def strokes(r, pos, fps):
    """Moments in which a hand arrives: end of every fast way, with its strength (metres per second) -> [[seconds, strength]]"""
    g, x = M.fk(r, pos)
    all_ = []
    for S in ("Left", "Right"):
        q = x[:, IX[S + "Hand"]] - x[:, IX["UpperChest"]]
        v = np.linalg.norm(np.gradient(q, axis=0), axis=1) * fps
        v = M.soft(v, [1, 2, 3, 2, 1])
        i = 1
        for i in range(2, len(v) - 2):
            if v[i] > 0.45 and v[i] >= v[i - 1] and v[i] > v[i + 1] and v[i] >= v[max(0, i - int(0.12 * fps)):i + int(0.12 * fps) + 1].max():
                k = i
                while k < len(v) - 1 and v[k] > 0.4 * v[i] and v[k + 1] <= v[k] + 1e-4:
                    k += 1
                all_.append([round(k / fps, 2), round(float(v[i]), 2)])
    all_.sort()
    out = []
    for t, s in all_:
        if out and t - out[-1][0] < 0.16:
            if s > out[-1][1]:
                out[-1] = [t, s]
        else:
            out.append([t, s])
    return out


def begins(r, pos, fps):
    """Recordings without words: moments in which somebody who acts out a talk could begin to speak. The hands are quiet and a
    gesture follows soon. -> [[from, to]] like words()"""
    g, x = M.fk(r, pos)
    v = np.max([smooth(np.linalg.norm(np.gradient(x[:, IX[S + "Hand"]] - x[:, IX["UpperChest"]], axis=0), axis=1) * fps, 0.3, fps) for S in ("Left", "Right")], 0)
    s = [t for t, f in strokes(r, pos, fps) if f > 0.45]
    o = []
    n = len(v) / fps
    for t in s:
        i = int(t * fps)
        k = i
        while k > 0 and v[k] > 0.12:
            k -= 1
        a = round(max(k / fps, 0.05), 2)
        if t - a < 1.6 and (not o or a - o[-1][0] > 1.0):
            if o:
                o[-1][1] = round(a - 0.1, 2)
            o.append([a, round(n, 2)])
    return o


def heights(r, pos, fps):
    """How high the higher hand is over the upper chest, centimetres, twice a second."""
    g, x = M.fk(r, pos)
    h = np.maximum(x[:, IX["LeftHand"], 1], x[:, IX["RightHand"], 1]) - x[:, IX["UpperChest"], 1]
    n = fps // 2
    return [int(round(h[i:i + n].max() * 100)) for i in range(0, len(h), n)]


def frozen(r, pos, fps):
    """Times in which a raised hand stands still in the air for longer than a held gesture does -> [[from, to]]"""
    from scipy.ndimage import uniform_filter1d
    g, x = M.fk(r, pos)
    o = []
    y = x[:, IX["UpperChest"], 1] - 0.17
    hands = [x[:, IX[S + "Hand"]] for S in ("Left", "Right")]
    v = np.maximum(*[np.linalg.norm(np.gradient(uniform_filter1d(h, max(3, fps // 8), axis=0), axis=0), axis=1) * fps for h in hands])
    mid = x[:, IX["UpperChest"]]
    far = [np.hypot(h[:, 0] - mid[:, 0], h[:, 2] - mid[:, 2]) > 0.40 for h in hands]      # hands that rest before the belly may do so
    still = (v < 0.075) & ((hands[0][:, 1] > y) & far[0] | (hands[1][:, 1] > y) & far[1])
    a = None
    for i, s in enumerate(np.append(still, False)):
        if s and a is None:
            a = i
        elif not s and a is not None:
            if (i - a) / fps > 0.75:
                o.append([round(a / fps, 2), round(i / fps, 2)])
            a = None
    return o


def away(r, pos, fps, odd=None):
    """Times in which the face is turned far from whoever is spoken to, the body hangs over to one side or an elbow stands out
    like a wing -> [[from, to]]. odd: further frames that do not suit a talk"""
    from scipy.ndimage import uniform_filter1d
    g, x = M.fk(r, pos)
    front = lambda b, d: qrot(qmul(g[:, IX[b]], np.broadcast_to(qinv(GREST[IX[b]]), (len(r), 4))), np.broadcast_to(np.array(d, float), (len(r), 3)))
    f = front("Head", (0, 0, 1))
    yaw, down = np.degrees(np.arctan2(f[:, 0], f[:, 2])), np.degrees(np.arcsin(-f[:, 1].clip(-1, 1)))
    down -= np.median(down)
    up = x[:, IX["Neck"]] - x[:, IX["Hips"]]
    lean = np.degrees(np.arctan2(np.abs(up[:, 0]), up[:, 1]))
    bad = (np.abs(yaw) > 38) | (down > 20) | (lean > 11)
    for S, sg in (("Left", 1), ("Right", -1)):
        e, s, h = x[:, IX[S + "LowerArm"]], x[:, IX[S + "UpperArm"]], x[:, IX[S + "Hand"]]
        out = (e - s)[:, 0] * sg
        bad |= (out > 0.15) & (e[:, 1] > s[:, 1] - 0.17) & (h[:, 1] < e[:, 1] + 0.16) & ((h - e)[:, 0] * sg < 0.02)
    if odd is not None:
        bad |= odd > 0.5
    bad = uniform_filter1d(bad.astype(float), max(3, fps // 5)) > 0.5
    o, a = [], None
    for i, s in enumerate(np.append(bad, False)):
        if s and a is None:
            a = i
        elif not s and a is not None:
            if (i - a) / fps > 0.5:
                o.append([round(a / fps, 2), round(i / fps, 2)])
            a = None
    return o


BALL = E_(0, -0.075, 0.145)      # from the ankle to the ball of the foot, sole flat, in hip heights (here everything else is in metres)


def stand_firm(c, slow=0.075, small=0.016):
    """Whoever stands and talks shuffles now and then without quite lifting the foot, and marks creep. A foot either stands,
    then the ball stays on one spot (the heel may come up over it), or it takes a step, then it leaves the ground."""
    r, ank, fps = c["r"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(ank)
    con = c["con"].reshape(n, 2) > 0
    if con.all(1).mean() < 0.5:
        return c
    new = con.copy()
    for s in (0, 1):
        j = IX[("Left", "Right")[s] + "Foot"]
        G, _ = M.fk(r, c["pos"])
        lies = lambda g: qmul(g, np.broadcast_to(qinv(GREST[j]), (n, 4)))
        ball = lambda g: ank[:, s][:, [0, 2]] + qrot(lies(g), np.broadcast_to(BALL * M.HIP, (n, 3)))[:, [0, 2]]
        p = ball(G[:, j])
        v = np.linalg.norm(np.gradient(smooth(p, 0.12, fps), axis=0), axis=1) * fps
        go = (v > slow) | ~con[:, s]
        e = np.flatnonzero(np.diff(np.concatenate([[0], (~go).astype(int), [0]])))
        rest = [[a, b] for a, b in zip(e[::2], e[1::2]) if b - a >= max(3, int(0.12 * fps))]
        if not rest:
            continue
        mid = lambda q, a, b: np.median(q[a:b], 0)
        # a foot that is lifted for a moment and put back where it was looks like a twitch
        for (_, y), (a, b) in zip(rest, rest[1:]):
            if a - y < 0.75 * fps and np.linalg.norm(mid(p, a, b) - mid(p, max(y - 8, 0), y)) < 0.05 and ank[y:a, s, 1].max() < 0.17:
                k = np.linspace(0, 1, a - y + 2)[:, None]
                k = k * k * (3 - 2 * k)
                G0, G1 = G[y - 1, j], G[a, j]
                n_ = a - y + 2
                g = slerp(np.broadcast_to(G0, (n_, 4)), np.broadcast_to(G1 * np.sign((G0 * G1).sum()), (n_, 4)), k)
                r[y - 1:a + 1, j] = qmul(qinv(G[y - 1:a + 1, PAR[j]]), g)
                ank[y - 1:a + 1, s] = ank[y - 1, s] * (1 - k) + ank[a, s] * k
                con[y:a, s] = True
                new[y:a, s] = True
        G, _ = M.fk(r, c["pos"])
        p = ball(G[:, j])
        # what is hardly a move is none
        l = [rest[0]]
        for a, b in rest[1:]:
            x, y = l[-1]
            if con[y:a, s].all() and np.linalg.norm(mid(p, a, b) - mid(p, x, y)) < small:
                l[-1][1] = b
            else:
                l.append([a, b])

        def hold(q):
            """What has to be added to q so that it stands still in every rest and gets from one to the next as it was recorded."""
            off = np.zeros_like(q)
            for a, b in l:
                off[a:b] = mid(q, a, b) - q[a:b]
            off[:l[0][0]], off[l[-1][1]:] = off[l[0][0]], off[l[-1][1] - 1]
            for (x, y), (a, b) in zip(l, l[1:]):
                u = np.linspace(0, 1, a - y + 2).reshape((-1,) + (1,) * (q.ndim - 1))
                u = u * u * (3 - 2 * u)
                off[y - 1:a + 1] = off[y - 1] * (1 - u) + off[a] * u
            return off

        # it does not turn on the spot while it stands
        yaw = np.unwrap(2 * np.arctan2(*yaw_of(lies(G[:, j]))[:, [1, 3]].T))
        t = hold(yaw)
        g = qmul(np.stack([0 * t, np.sin(t / 2), 0 * t, np.cos(t / 2)], 1), G[:, j])
        r[:, j] = qmul(qinv(G[:, PAR[j]]), g)
        p = ball(g)
        off = hold(p)
        for (x, y), (a, b) in zip(l, l[1:]):
            if con[y:a, s].all():      # it never left the ground: one even way, and a little higher
                w = np.linspace(0, 1, a - y + 2)[:, None]
                w = w ** 3 * (w * (6 * w - 15) + 10)
                here, there = mid(p, x, y), mid(p, a, b)
                off[y - 1:a + 1] = here * (1 - w) + there * w - p[y - 1:a + 1]
                ank[y - 1:a + 1, s, 1] += np.sin(np.pi * np.linspace(0, 1, a - y + 2)) ** 2 * min(0.012 + 0.12 * np.linalg.norm(there - here), 0.03)
            new[y:a, s] = False
        ends = np.r_[0:l[0][0], l[-1][1]:n]
        new[ends, s] &= ~go[ends]
        ank[:, s, 0] += off[:, 0]
        ank[:, s, 2] += off[:, 1]
    return dict(c, r=smooth_signs(r), ank=ank, con=new.astype(c["con"].dtype).reshape(c["con"].shape))


def no_haste(c, down=1.05, any_=1.9, turn=5.6):
    """Hands that fall back faster than they struck, or that flip over, look dropped as soon as the words are other ones. There the
    recording runs a little slower, body and all. Times that were already marked move with it."""
    fps, n = c.get("fps", 30), len(c["r"])
    G, X = M.fk(c["r"], c["pos"])
    need = np.ones(n)
    for S in ("Left", "Right"):
        h = X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]
        d = np.gradient(smooth(h, 0.1, fps), axis=0) * fps
        v = np.linalg.norm(d, axis=1)
        falls = np.clip(-d[:, 1] / np.maximum(v, 0.2) * 1.6 - 0.3, 0, 1)
        q = G[:, IX[S + "Hand"]]
        w = np.append(2 * np.arccos(np.clip(np.abs((q[1:] * q[:-1]).sum(1)), 0, 1)) * fps, 0)
        need = np.maximum(need, v / (any_ + (down - any_) * falls))
        need = np.maximum(need, smooth(w[:, None], 0.12, fps)[:, 0] / turn)
    need = np.minimum(need, 1.75)
    k = int(0.08 * fps)
    need = np.array([need[max(i - k, 0):i + k + 1].max() for i in range(n)])
    return slower(c, smooth(need[:, None], 0.30, fps)[:, 0])


def slower(c, need):
    """The recording runs slower by need (one number for every frame), body and all. Times that were already marked move with it."""
    fps, n = c.get("fps", 30), len(c["r"])
    t = np.concatenate([[0], np.cumsum((need[1:] + need[:-1]) / 2)]) / fps      # new time of every frame
    if t[-1] < (n - 1) / fps + 0.03:
        return c
    m = int(t[-1] * fps) + 1
    x = np.interp(np.arange(m) / fps, t, np.arange(n))
    i = np.clip(x.astype(int), 0, n - 2)
    u = np.clip(x - i, 0, 1)
    r = smooth_signs(c["r"])
    lerp = lambda q: q[i] + (q[i + 1] - q[i]) * u.reshape((-1,) + (1,) * (q.ndim - 1))
    o = dict(c, r=smooth_signs(slerp(r[i], r[i + 1], np.broadcast_to(u[:, None, None], (m, r.shape[1], 1)) if r.ndim == 3 else u[:, None])), pos=lerp(c["pos"]), ank=lerp(c["ank"]), con=np.minimum(c["con"][i], c["con"][i + 1]))
    to = lambda a: round(float(np.interp(float(a), np.arange(n) / fps, t)), 3)
    for key in ("strokes", "said"):
        if key in c:
            o[key] = [[to(q[0])] + list(q[1:]) for q in c[key]]
    return o


def limp(c, rest, hand=0.6, fingers=0.7):
    """Hands that have nothing to do hang from the wrists: closer to how they hang when the person stands."""
    r, n = c["r"].copy(), len(c["r"])
    for name in M.BONES:
        w = hand if name in ("LeftHand", "RightHand") else fingers if any(b in name for b in ("Thumb", "Index", "Middle", "Ring", "Little")) else 0
        if w:
            j = IX[name]
            r[:, j] = slerp(np.broadcast_to(rest[j], (n, 4)), r[:, j], np.full((n, 1), 1 - w))
    return dict(c, r=smooth_signs(r))


def apart(c, S="Left", late=0.17):
    """Two hands never do the same thing at the same moment: one arm follows the other."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    x = np.clip(np.arange(n) - late * fps, 0, n - 1.001)
    i = x.astype(int)
    u = (x - i)[:, None]
    q = smooth_signs(r)
    for name in M.BONES:
        if name.startswith(S) and not any(b in name for b in ("Leg", "Foot", "Toes")):
            j = IX[name]
            r[:, j] = slerp(q[i, j], q[i + 1, j], u)
    return dict(c, r=smooth_signs(r))


def comes_to_rest(c, rest, ends=-31.0):
    """Whoever stops is carried on for a moment: the pelvis goes on over the front foot, the knee gives, the chest goes over the
    toes and comes back. Both arms finish the swing they were in, like pendulums on shoulders that stand still."""
    r, pos, fps, n = c["r"].copy(), c["pos"].copy(), c.get("fps", 30), len(c["r"])
    v = np.gradient(smooth(pos[:, [0, 2]], 0.35, fps), axis=0) * fps
    speed = np.linalg.norm(v, axis=1)
    brake = np.maximum(-np.gradient(smooth(speed[:, None], 0.25, fps)[:, 0]) * fps, 0)      # m/s2
    G, _ = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    def hangs(own, damp, k):
        x, w, o = 0.0, 0.0, np.zeros(n)
        for i in range(n):
            w += (-own * own * x - 2 * damp * own * w + brake[i] * k) / fps
            x += w / fps
            o[i] = x
        return o
    body = hangs(6.2, 0.30, 3.2)
    side, front = (qrot(yaw, np.broadcast_to(E_(*a), (n, 3))) for a in ((1, 0, 0), (0, 0, 1)))
    N = G.copy()
    for b, w in (("Spine", 0.5), ("Chest", 0.85), ("UpperChest", 1.0), ("Neck", 0.7), ("Head", 0.35)):
        N[:, IX[b]] = qmul(quat(side * (body * w)[:, None]), G[:, IX[b]])
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head"):
        r[:, IX[b]] = qmul(qinv(N[:, PAR[IX[b]]]), N[:, IX[b]])
    down = lambda g: qrot(g, np.broadcast_to(E_(0, 1, 0), (n, 3)))
    fore = lambda g: np.arctan2((down(g) * front).sum(1), -down(g)[:, 1])
    stop = int(np.flatnonzero(speed > 0.35).max())      # the pelvis has arrived
    t = np.arange(n) / fps
    a0 = max(stop - int(0.34 * fps), 2)
    w = _ease((t - a0 / fps) / 0.22)
    still = smooth_signs(r.copy())
    for S in ("Left", "Right"):
        _towards(still, S, rest, w, 0.0, fps, 0.8)
    for S, own in (("Left", 5.9), ("Right", 5.3)):
        j, sh, lo = IX[S + "UpperArm"], IX[S + "Shoulder"], IX[S + "LowerArm"]
        was = fore(G[:, j])
        shoulder = qmul(N[:, IX["UpperChest"]], r[:, sh])
        hung = qmul(shoulder, still[:, j])
        at = fore(hung)
        x, u = was[a0], np.clip((was[a0 + 1] - was[a0 - 2]) / 3 * fps, -3.2, 3.2)
        o = was.copy()
        for i in range(a0, n):
            o[i] = x
            u += (-own * own * (x - at[-1]) - 2 * 0.20 * own * u) / fps
            x += u / fps
        g = qmul(quat(-side * ((o - at) * w)[:, None]), hung)
        g = slerp(qmul(quat(-side * (o - was)[:, None]), G[:, j]), g, w[:, None])
        r[:, j] = qmul(qinv(shoulder), g)
        k = np.maximum(np.concatenate([np.zeros(2), (o - at)[:-2]]), 0) * 0.45 * w
        r[:, lo] = qmul(still[:, lo], quat(np.stack([k, 0 * k, 0 * k], 1)))
        for name in M.BONES:
            if name.startswith(S) and (name.endswith("Hand") or any(q in name for q in FINGER)):
                r[:, IX[name]] = still[:, IX[name]]
    shift = front * (body * 0.11)[:, None]      # put on after own_legs(), which would take it away again
    give = np.maximum(hangs(8.0, 0.55, 1.0), 0)      # the knee gives as it brakes
    shift[:, 1] -= 0.042 * smooth((give / max(give.max(), 1e-6))[:, None], 0.15, fps)[:, 0]
    c = dict(c, r=smooth_signs(r), pos=pos, shift=shift)
    # at the end nobody turns further than the feet
    G, _ = M.fk(c["r"], pos)
    r = c["r"].copy()
    look = np.degrees(np.unwrap(2 * np.arctan2(*yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))[:, [1, 3]].T)))
    x = smooth(np.maximum(ends - look, 0)[:, None], 0.35, fps)[:, 0]
    g = qmul(np.stack([0 * x, np.sin(np.radians(x) / 2), 0 * x, np.cos(np.radians(x) / 2)], 1), G[:, 0])
    for S in ("Left", "Right"):
        j = IX[S + "UpperLeg"]
        r[:, j] = qmul(qinv(g), G[:, j])
    r[:, 0] = g
    return dict(c, r=smooth_signs(r))


ARM = ("UpperArm", "LowerArm", "Hand")
FINGER = ("Thumb", "Index", "Middle", "Ring", "Little")


def _ease(x):
    x = np.clip(x, 0, 1)
    return x * x * x * (x * (x * 6 - 15) + 10)


def _raised(r, pos, S):
    """How far a forearm is up: 0 = hangs, 1 = level."""
    G, X = M.fk(r, pos)
    y = qrot(G[:, IX[S + "LowerArm"]], np.broadcast_to(E_(0, 1, 0), (len(r), 3)))[:, 1]
    return np.clip((y + 0.75) / 0.4, 0, 1), X


def _towards(r, S, rest, w, late=0.0, fps=30, fingers=0.6):
    """Lets an arm go towards a pose at rest, w per frame; the forearm follows the upper arm, the hand the forearm."""
    n = len(r)
    for name in M.BONES:
        if not name.startswith(S) or any(b in name for b in ("Leg", "Foot", "Toes", "Shoulder")):
            continue
        j = IX[name]
        k = 0 if "UpperArm" in name else 1 if "LowerArm" in name else 2
        x = np.interp(np.arange(n) - k * late * fps, np.arange(n), w) * (fingers if k == 2 and "Hand" not in name else 1.0)
        r[:, j] = slerp(r[:, j], np.broadcast_to(rest[j], (n, 4)), x[:, None])
    return r


def tires(c, rest, after=0.55):
    """Nobody keeps a hand up in front of the body that has nothing to do: after a moment it sinks and comes back for the next stroke."""
    r, pos, fps, n = c["r"].copy(), c["pos"], c.get("fps", 30), len(c["r"])
    r = smooth_signs(r)
    done = []
    for S, T in (("Left", "Right"), ("Right", "Left")):
        up, X = _raised(r, pos, S)
        h = X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]
        v = np.linalg.norm(np.gradient(smooth(h, 0.15, fps), axis=0), axis=1) * fps
        v = smooth(v[:, None], 0.3, fps)[:, 0]
        near = np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX[T + "Hand"]], axis=1) < 0.17
        still = (up > 0.5) & (v < 0.20) & ~near
        i, w = 0, np.zeros(n)
        while i < n:
            if not still[i]:
                i += 1
                continue
            b = i
            gap = 0
            while b + 1 < n and gap < 0.2 * fps:
                b += 1
                gap = 0 if still[b] else gap + 1
            b -= gap
            a0, b0 = i / fps + after, b / fps
            if b0 - a0 > 1.0:
                t = np.arange(n) / fps
                w = np.maximum(w, _ease((t - a0) / 0.85) * (1 - _ease((t - b0 + 0.75) / 1.0)))
                done.append((S[0], round(a0, 1), round(b0, 1)))
            i = b + 1
        if w.max() > 0:
            _towards(r, S, rest, w * 0.88, 0.05, fps)
    if done:
        print("  tires", done)
    return dict(c, r=smooth_signs(r))


def uneven(c, rest, late=0.13, less=0.38):
    """Both hands in the same shape at the same height look like a mirror: one of them follows, lower and with less effort."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    (a, X), (b, _) = _raised(r, pos, "Left"), _raised(r, pos, "Right")
    G, _ = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    p = [qrot(qinv(yaw), X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) for S in ("Left", "Right")]
    m = p[1] * np.array([-1, 1, 1.0])
    same = 1 - np.clip((np.linalg.norm(p[0] - m, axis=1) - 0.07) / 0.09, 0, 1)
    wide = np.clip((np.linalg.norm(p[0] - p[1], axis=1) - 0.22) / 0.08, 0, 1)
    w = smooth((same * wide * np.minimum(a, b))[:, None], 0.5, fps)[:, 0]
    if w.max() < 0.15:
        return c
    way = [np.abs(np.gradient(smooth(q, 0.2, fps), axis=0)).sum() for q in p]
    S = "Left" if way[0] < way[1] else "Right"
    x = np.clip(np.arange(n) - late * fps * smooth(w[:, None], 0.5, fps)[:, 0], 0, n - 1.001)
    i, u = x.astype(int), (x % 1)[:, None]
    q = r.copy()
    for name in M.BONES:
        if name.startswith(S) and not any(k in name for k in ("Leg", "Foot", "Toes")):
            j = IX[name]
            r[:, j] = slerp(q[i, j], q[i + 1, j], u)
    _towards(r, S, rest, np.clip(w, 0, 1) * less, 0.0, fps, 0.8)
    return dict(c, r=smooth_signs(r))


def earns(c, rest, name="", stroke=0.50, hold=0.45, most=1.5):
    """While one hand talks the other one either joins in or rests. Half a gesture is neither: a hand that comes up a little and
    waits there, or stays in the air long after its last stroke, hangs instead. What earns a hand its place in the air: a
    stroke that arrives at least half way up, or touching the other hand, the hip or the head."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    up = {S: _raised(r, pos, S)[0] for S in ("Left", "Right")}
    h = {S: X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]] for S in up}
    v = {S: np.linalg.norm(np.gradient(smooth(h[S], 0.08, fps), axis=0), axis=1) * fps for S in up}
    busy = {S: smooth((up[S] * (0.25 + np.minimum(v[S], 1.5)))[:, None], 0.8, fps)[:, 0] for S in up}

    def own(S, a, b):
        """Strokes that arrive raised -> [[starts, arrives]] in frames"""
        o = []
        for i in range(max(a, 1), min(b, n - 1)):
            if v[S][i] > stroke and v[S][i] >= v[S][i - 1] and v[S][i] > v[S][i + 1]:
                k = i
                while k < b - 1 and v[S][k] > 0.4 * v[S][i] and v[S][k + 1] <= v[S][k] + 1e-4:
                    k += 1
                if up[S][k] > 0.42 and up[S][k] > up[S][i] - 0.25:      # not the way down
                    o.append([i, k])
        return o

    beats = {S: np.array([i for i, _ in own(S, 0, n)] + [-9 * fps]) for S in up}
    near = np.linalg.norm(h["Left"] - h["Right"], axis=1) < 0.20
    lies = {S: near | (np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX["Head"]], axis=1) < 0.24) for S in up}
    for k, a, b in held(c):
        for S in up:
            if k in ("clasp", "hip" + S[0]):
                lies[S][int(a * fps):int(b * fps) + 1] = True
    t = np.arange(n) / fps
    done = []
    for S, T in (("Left", "Right"), ("Right", "Left")):
        w = np.zeros(n)
        e = np.flatnonzero(np.diff(np.concatenate([[0], (up[S] > 0.05).astype(int), [0]])))
        for a, b in zip(e[::2], e[1::2]):
            if b - a < 0.3 * fps:
                continue
            good = own(S, a, b)      # what it is up for
            on = np.flatnonzero(np.diff(np.concatenate([[0], lies[S][a:b].astype(int), [0]])))
            good = sorted(good + [[a + x, a + y - 1] for x, y in zip(on[::2], on[1::2]) if y - x > 0.25 * fps])
            gaps, last = [], a - 0.5 * fps
            for x, y in good:
                gaps.append((last, x))
                last = max(last, y)
            gaps.append((last, b + 0.5 * fps))
            for k, (x, y) in enumerate(gaps):
                first, end = k == 0, k == len(gaps) - 1
                i, j = int(max(x, 0)), int(min(y, n - 1)) + 1
                talks = ((beats[T] > x + 0.15 * fps) & (beats[T] < y - 0.05 * fps)).any()
                if not talks and busy[T][i:j].mean() < 1.15 * busy[S][i:j].mean():      # it is the one that talks
                    continue
                if (y - x) / fps < (0.9 if first or end else most):
                    continue
                f0 = x / fps + (0.0 if first else hold)
                f1 = y / fps + (0.0 if end else 0.12)      # up again takes as long as people take for it, not a jerk into the stroke
                if f1 - f0 < 0.5:
                    continue
                w = np.maximum(w, _ease((t - f0) / (0.3 if first else 0.65)) * (1 - _ease((t - f1 + (0.3 if end else 0.9)) / (0.3 if end else 0.9))))
                done.append((S[0], round(float(max(f0, 0)), 1), round(float(f1), 1)))
        if w.max() > 0:
            _towards(r, S, rest, w * 0.94, 0.05, fps)
    if done:
        print("  %-18s rests instead of hovering" % name, done)
    return dict(c, r=smooth_signs(r))


def aimless(c):
    """Times in which a hand hovers half raised without going anywhere, or stands folded beside its own shoulder: nobody could say
    what it means -> [[from, to]]"""
    r, pos, fps, n = c["r"], c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    o = []
    for S, T in (("Left", "Right"), ("Right", "Left")):
        up, _ = _raised(r, pos, S)
        h = X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]
        v = smooth(np.linalg.norm(np.gradient(smooth(h, 0.15, fps), axis=0), axis=1)[:, None] * fps, 0.4, fps)[:, 0]
        near = np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX[T + "Hand"]], axis=1) < 0.20
        arm = -qrot(G[:, IX[S + "UpperArm"]], np.broadcast_to(E_(0, 1, 0), (n, 3)))[:, 1]
        fold = (np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX[S + "UpperArm"]], axis=1) < 0.25) & (arm > 0.72)
        for bad, least in (((up > 0.12) & (up < 0.85) & (v < 0.30) & ~near, 1.1), (fold, 0.35)):
            a = None
            for i, q in enumerate(np.append(bad, False)):
                if q and a is None:
                    a = i
                elif not q and a is not None:
                    if (i - a) / fps > least:
                        o.append([round(a / fps, 2), round(i / fps, 2)])
                    a = None
    return sorted(o)


def doubts(c):
    """How little the hands say, twice a second, 0 to 10: a raised hand that stands still for long or drifts about without a
    stroke, a hand hanging from its wrist in the air, the same shape again within a few seconds."""
    r, pos, fps, n = c["r"], c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    p = {S: qrot(qinv(yaw), X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) for S in ("Left", "Right")}
    near = np.linalg.norm(p["Left"] - p["Right"], axis=1) < 0.18
    from scipy.ndimage import maximum_filter1d
    d, ups = np.zeros(n), {}
    for S in ("Left", "Right"):
        up = ups[S] = _raised(r, pos, S)[0]
        v = np.linalg.norm(np.gradient(smooth(p[S], 0.12, fps), axis=0), axis=1) * fps
        still, a = (up > 0.35) & (v < 0.13) & ~near, None
        for i, q in enumerate(np.append(still, False)):
            if q and a is None:
                a = i
            elif not q and a is not None:
                d[min(a + int(0.8 * fps), i):i] += 1.0
                a = None
        peak = maximum_filter1d(smooth(v[:, None], 0.15, fps)[:, 0], int(1.3 * fps) | 1)
        d += 0.8 * np.clip(up * 2, 0, 1) * np.clip((0.75 - peak) / 0.35, 0, 1) * ~near * (v > 0.10)
        w = r[:, IX[S + "Hand"]]
        bend = np.degrees(2 * np.arctan2(w[:, 0] * np.sign(w[:, 3]), np.abs(w[:, 3])))
        d += 0.7 * np.clip((bend - 24) / 16, 0, 1) * np.clip(up * 2, 0, 1) * ~near
    both = np.concatenate([p["Left"] * np.maximum(ups["Left"], 0.2)[:, None], p["Right"] * np.maximum(ups["Right"], 0.2)[:, None]], 1)
    ends = [(int(t * fps), f) for t, f in strokes(r, pos, fps) if f > 0.6 and max(ups["Left"][min(int(t * fps), n - 1)], ups["Right"][min(int(t * fps), n - 1)]) > 0.5]
    for k, (i, _) in enumerate(ends):
        for j, _ in ends[:k]:
            if 1.2 * fps < i - j < 12.0 * fps and np.linalg.norm(both[i] - both[j]) < 0.09:
                d[i:i + int(1.5 * fps)] += 0.9
                break
    h = fps // 2
    return [int(round(min(d[i:i + h].mean(), 1.0) * 10)) for i in range(0, n, h)]


def shape(c):
    """What the hands do as a picture, twice a second: for each arm where the hand is, where the palm looks and where the fingers
    point, in the same terms for left and right -> (half seconds, 2, 9), and how far the arm is up (half seconds, 2)."""
    r, pos, fps, n = c["r"], c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    back = qinv(yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4)))))
    o, u = [], []
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        g = G[:, IX[S + "Hand"]]
        v = [qrot(back, X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) / 0.13, qrot(back, qrot(g, np.broadcast_to(E_(0, 0, 1), (n, 3)))) * 1.1, qrot(back, qrot(g, np.broadcast_to(E_(0, 1, 0), (n, 3)))) * 0.8]
        o.append(np.concatenate([q * np.array([m, 1, 1]) for q in v], 1))
        u.append(_raised(r, pos, S)[0])
    h = fps // 2
    at = np.minimum(np.arange(0, n, h) + h // 2, n - 1)
    return np.stack(o, 1)[at], np.stack(u, 1)[at]


def again(c, near=0.62):
    """For every half second: how many half seconds ago the hands last showed the same picture, with something else in between.
    0 = not yet, or the arms hang. Left and right are the same: a palm offered to the left and then to the right is twice the
    same gesture. An arm swept wide to the side, or both, is one gesture too, however the hands are turned."""
    p, u = shape(c)
    wide = [(p[:, :, 0] > 0.29 / 0.13).all(1) & (u > 0.5).all(1)] + [(p[:, k, 0] > 0.36 / 0.13) & (u[:, k] > 0.5) for k in (0, 1)]
    n, s = len(p), u.argmax(1)
    q, up = p[np.arange(n), s], u.max(1) > 0.5
    d = np.linalg.norm(p[None] - q[:, None, None], axis=3)      # of moment i to both arms of moment j
    d[:, u < 0.5] = 9.0
    d = d.min(2)
    o = []
    for i in range(n):
        x, away_ = 0, 0
        for w in wide:
            if w[i] and not x:
                e = [j for j in range(max(i - 32, 0), i) if w[j] and (~w[j:i]).sum() >= 2]
                x = i - e[-1] if e else 0
        if up[i] and not x:
            for j in range(i - 1, max(i - 33, -1), -1):
                if d[i, j] > near * 1.5:
                    away_ += 1
                elif d[i, j] < near and away_ >= 2:
                    x = i - j
                    break
        o.append(x)
    return o


def lands(c, most=1.45, much=1.0, least=0.9):
    """No arm drops like a stone: where a hand falls faster than most (metres a second) this arm alone takes longer, catches up
    while it hangs, and swings past the place where it comes to rest. least: slower falls end without a swing."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    o = r.copy()
    for S in ("Left", "Right"):
        h = X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]
        d = np.gradient(smooth(h, 0.07, fps), axis=0) * fps
        v = np.linalg.norm(d, axis=1)
        falls = np.clip(-d[:, 1] / np.maximum(v, 0.2) * 2.0 - 0.4, 0, 1)
        need = 1 + np.clip(v / most - 1, 0, 1.2) * falls
        need = np.array([need[max(i - 2, 0):i + 3].max() for i in range(n)])
        need = smooth(need[:, None], 0.16, fps)[:, 0]
        # the clock of this arm: slower while it falls, a little faster afterwards until it is on time again
        x, t = np.zeros(n), 0.0
        for i in range(n):
            x[i] = t
            f = np.interp(t, np.arange(n), need)
            t += 1 / f if f > 1.02 else 1 + min(0.05 * (i + 1 - t), 0.30) * float(np.clip(1.4 - np.interp(t, np.arange(n), v) / 0.5, 0, 1))
            t = min(t, i + 1)
        i0 = np.clip(x.astype(int), 0, n - 2)
        u = np.clip(x - i0, 0, 1)[:, None]
        for name in BONES:
            if name.startswith(S) and not any(q in name for q in ("Leg", "Foot", "Toes")):
                j = IX[name]
                o[:, j] = slerp(r[i0, j], r[i0 + 1, j], u)
        # after the fall a small swing past, dying away; only an arm that hangs then
        fk, Y = M.fk(o, pos)
        g = Y[:, IX[S + "Hand"]] - Y[:, IX["UpperChest"]]
        e = np.gradient(smooth(g, 0.07, fps), axis=0) * fps
        w = np.linalg.norm(e, axis=1)
        up = _raised(o, pos, S)[0]
        front = qrot(yaw_of(qmul(fk[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4)))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
        ahead = (g * front).sum(1)
        swing_, last = np.zeros(n), -99
        for i in range(2, n - 2):
            if w[i] < 0.45 <= w[i - 1] and up[i] < 0.15 and i - last > 0.6 * fps:
                a = max(i - int(0.45 * fps), 0)
                peak = w[a:i].max()
                if peak > least and g[i, 1] < g[a, 1] - 0.10:
                    s = (np.arange(n) - i) / fps
                    way = -1.0 if ahead[a] > ahead[i] - 0.03 else 1.0      # on in the direction it came
                    swing_ += way * min(peak, 1.8) * 5.0 * np.where(s > 0, np.exp(-np.maximum(s, 0) / 0.42) * np.sin(np.maximum(s, 0) * 5.6), 0)
                    last = i
        swing_ = smooth(swing_[:, None], 0.10, fps)[:, 0] * np.clip(1 - up * 3, 0, 1) * much
        late = np.interp(np.arange(n) - 0.09 * fps, np.arange(n), swing_)
        side = qrot(yaw_of(qmul(fk[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4)))), np.broadcast_to(E_(1, 0, 0), (n, 3)))
        j = IX[S + "UpperArm"]
        N = qmul(quat(-side * np.radians(swing_)[:, None]), fk[:, j])      # about the axis from left to right: positive = to the front
        o[:, j] = qmul(qinv(fk[:, PAR[j]]), N)
        j = IX[S + "LowerArm"]
        o[:, j] = qmul(o[:, j], quat(np.stack([np.radians(np.maximum(0.7 * late, -2.0)), 0 * late, 0 * late], 1)))
    return dict(c, r=smooth_signs(o))


def opens(c, much=0.95):
    """A raised hand with curled fingers and the thumb standing off looks as if it wanted a lift. Where the fingers are curled
    more or less alike it means nothing: the hand opens, relaxed, the thumb beside it. A finger that points stays as it is."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    b = r.copy()
    for S in ("Left", "Right"):
        flat = {}
        for f, x, y, z, sp in (("Index", 9, 13, 7, 5), ("Middle", 12, 18, 9, 1), ("Ring", 16, 23, 10, -3), ("Little", 18, 27, 11, -8)):
            flat[S + f + "Proximal"], flat[S + f + "Intermediate"], flat[S + f + "Distal"] = (x, 0, sp if S == "Left" else -sp), (y, 0, 0), (z, 0, 0)
        flat[S + "ThumbProximal"], flat[S + "ThumbDistal"] = (8, 0, 0), (12, 0, 0)
        up = _raised(r, pos, S)[0]
        bend = []
        for f in FINGERS:
            a = 0
            for part in ("Proximal", "Intermediate"):
                j = IX[S + f + part]
                q = qmul(np.broadcast_to(qinv(REST[j]), (n, 4)), r[:, j])
                a = a + (np.degrees(2 * np.arctan2(q[:, 0], q[:, 3])) + 180) % 360 - 180
            bend.append(a)
        bend = np.array(bend)
        three = bend[1:].mean(0)
        w = np.clip((three - 50) / 25, 0, 1) * (1 - np.clip((22 - bend[0]) / 10, 0, 1) * np.clip((three - 85) / 25, 0, 1)) * np.clip(up * 2, 0, 1)
        w = smooth(w[:, None], 0.45, fps)[:, 0] * much
        if w.max() < 0.05:
            continue
        _hand(b, S, flat)
        for k in flat:
            r[:, IX[k]] = slerp(r[:, IX[k]], b[:, IX[k]], w[:, None])
    return dict(c, r=smooth_signs(r))


def falls_in(c, turn=20.0, more=9.0):
    """An arm that sinks after a gesture falls close to the body: the elbow goes first, the forearm does not unfold to the side."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    for S, sg in (("Left", 1.0), ("Right", -1.0)):
        h = qrot(qinv(yaw), X[:, IX[S + "Hand"]] - X[:, IX[S + "UpperArm"]])
        v = np.gradient(smooth(h, 0.12, fps), axis=0) * fps
        out = h[:, 0] * sg
        w = np.clip(-v[:, 1] / 0.7 - 0.25, 0, 1) * np.clip((out - 0.05) / 0.12, 0, 1)
        w = np.clip(smooth(w[:, None], 0.40, fps)[:, 0] * 1.5, 0, 1)
        x = np.radians(turn) * w * sg
        j = IX[S + "UpperArm"]
        r[:, j] = qmul(r[:, j], quat(np.stack([0 * x, x, 0 * x], 1)))
        j, x = IX[S + "LowerArm"], np.radians(more) * w
        r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def stand_tall(c, rest, w):
    """Whoever greets grows: the pelvis stands over the feet and the legs are nearly straight, and the chest does not hang back.
    rest: somebody standing, w: how much, for every frame."""
    r, pos, ank, fps, n = c["r"].copy(), c["pos"].copy(), c["ank"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    front = qrot(yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4)))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
    g0, x0 = M.fk(rest["r"], rest["pos"])
    f0 = qrot(yaw_of(qmul(g0[:, 0], np.broadcast_to(qinv(GREST[0]), (len(g0), 4)))), np.broadcast_to(E_(0, 0, 1), (len(g0), 3)))
    want = float(((rest["pos"] - rest["ank"].mean(1)) * f0).sum(1).mean())
    now = ((pos - ank.mean(1)) * front).sum(1)
    pos += front * ((want - now) * w)[:, None]
    pos[:, 1] += (float(np.quantile(rest["pos"][:, 1] - rest["ank"][:, :, 1].min(1), 0.6)) - (pos[:, 1] - ank[:, :, 1].min(1))).clip(0, 0.06) * w
    # the trunk as upright as when standing
    lean = lambda g, f: np.arctan2((qrot(g[:, IX["UpperChest"]], np.broadcast_to(E_(0, 1, 0), (len(g), 3))) * f).sum(1), 1.0)
    x = (float(lean(g0, f0).mean()) + np.radians(6.0) - lean(G, front)) * w
    ax = np.cross(np.broadcast_to(E_(0, 1, 0), (n, 3)), front)
    N = G.copy()
    for b, k in (("Hips", 0.35), ("Spine", 0.7), ("Chest", 1.0), ("UpperChest", 1.0)):
        N[:, IX[b]] = qmul(quat(ax * (x * k)[:, None]), G[:, IX[b]])
    for b in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftUpperArm", "RightUpperArm"):
        j = IX[b]
        if b.endswith("UpperArm"):      # arms point where they did
            sh = qmul(N[:, IX["UpperChest"]], r[:, IX[b[:-8] + "Shoulder"]])
            r[:, j] = qmul(qinv(sh), G[:, j])
        else:
            r[:, j] = N[:, j] if j == 0 else qmul(qinv(N[:, PAR[j]]), N[:, j])
    return dict(c, r=smooth_signs(r), pos=pos)


def let_fall(c, rest, own=5.4):
    """Hands that pushed on the thighs let go as soon as the body is upright: the arms fall, swing past and come to rest."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    y = pos[:, 1]
    up = int(np.flatnonzero(y > y[0] + 0.86 * (y[-1] - y[0]))[0])
    t = (np.arange(n) - up) / fps
    G, _ = M.fk(r, pos)
    side = qrot(yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4)))), np.broadcast_to(E_(1, 0, 0), (n, 3)))
    for S, late, much in (("Left", 0.05, 13.0), ("Right", 0.0, 9.0)):
        _towards(r, S, rest, _ease((t - late + 0.12) / 0.50) * 0.92, 0.03, fps, 0.9)
        u = np.maximum(t - late - 0.16, 0)
        x = np.radians(much) * np.sin(own * u) * np.exp(-1.6 * u)      # to the back first
        G, _ = M.fk(r, pos)
        j = IX[S + "UpperArm"]
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(quat(side * x[:, None]), G[:, j]))
    return dict(c, r=smooth_signs(r))


def unfold(c, near=0.26, far=0.36):
    """A hand folded up beside its own shoulder says nothing: the upper arm comes to the front and the elbow opens, so that the
    gesture stands before the chest where others see it."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    side = qrot(yaw, np.broadcast_to(E_(1, 0, 0), (n, 3)))
    for S in ("Left", "Right"):
        d = np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX[S + "UpperArm"]], axis=1)
        hangs = -qrot(G[:, IX[S + "UpperArm"]], np.broadcast_to(E_(0, 1, 0), (n, 3)))[:, 1]
        w = smooth((np.clip((far - d) / (far - near), 0, 1) * np.clip((hangs - 0.30) / 0.25, 0, 1))[:, None], 0.45, fps)[:, 0]
        if w.max() < 0.05:
            continue
        j = IX[S + "UpperArm"]
        g = qmul(quat(-side * (np.radians(30.0) * w)[:, None]), G[:, j])
        r[:, j] = qmul(qinv(G[:, PAR[j]]), g)
        x = -np.radians(44.0) * w
        r[:, IX[S + "LowerArm"]] = qmul(r[:, IX[S + "LowerArm"]], quat(np.stack([x, 0 * x, 0 * x], 1)))
    # an elbow that is folded further than a right angle and a bit belongs to a hand that touches something
    G, X = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    side = qrot(yaw, np.broadcast_to(E_(1, 0, 0), (n, 3)))
    for S, sg in (("Left", 1.0), ("Right", -1.0)):
        a, b, h = (X[:, IX[S + q]] for q in ("UpperArm", "LowerArm", "Hand"))
        u, v = a - b, h - b
        flex = 180 - np.degrees(np.arccos(np.clip((u * v).sum(1) / np.linalg.norm(u, axis=1) / np.linalg.norm(v, axis=1), -1, 1)))
        out = qrot(qinv(yaw), h - X[:, IX["UpperChest"]])[:, 0] * sg
        w = np.clip((flex - 98) / 30, 0, 1.3) * np.clip((out - 0.04) / 0.08, 0, 1)
        w = smooth(w[:, None], 0.4, fps)[:, 0]
        if w.max() < 0.05:
            continue
        j = IX[S + "UpperArm"]
        g = qmul(quat(-side * (np.radians(16.0) * w)[:, None]), G[:, j])
        r[:, j] = qmul(qinv(G[:, PAR[j]]), g)
        x = -np.radians(26.0) * w
        r[:, IX[S + "LowerArm"]] = qmul(r[:, IX[S + "LowerArm"]], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def other_hand(c, rest, near=0.23, within=15.0):
    """The same gesture again within a few seconds looks like a machine: the second time the other hand does it. Only where both
    arms hang before and after."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    up = {S: _raised(r, pos, S)[0] for S in ("Left", "Right")}
    G, X = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    p = {S: qrot(qinv(yaw), X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]]) for S in up}
    busy = np.maximum(up["Left"], up["Right"]) > 0.12
    e = np.flatnonzero(np.diff(np.concatenate([[0], busy.astype(int), [0]])))
    parts = []
    for a, b in zip(e[::2], e[1::2]):
        if parts and a - parts[-1][1] < 0.3 * fps:
            parts[-1][1] = b
        else:
            parts.append([a, b])
    w, was, done = np.zeros(n), [], []
    ends = [0] + [b for _, b in parts] , [a for a, _ in parts] + [n - 1]
    for k, (a, b) in enumerate(parts):
        if b - a < 0.4 * fps:
            continue
        top = {S: up[S][a:b].max() for S in up}
        S = max(up, key=lambda s: up[s][a:b].sum() + 1e-3 * top[s])
        T = "Left" if S == "Right" else "Right"
        i = a + np.flatnonzero(up[S][a:b] > 0.6 * top[S])
        q = p[S][i].mean(0) * [1 if S == "Left" else -1, 1, 1]
        one = up[T][a:b].sum() < 0.55 * up[S][a:b].sum()
        same = lambda side, d=near: min([(a - t0) / fps for s0, q0, t0 in was if s0 == side and np.linalg.norm(q0 - q) < d] + [99])
        # both ends need an arm that hangs for a moment, else the change would show
        room = (a - ends[0][k]) > 0.2 * fps and (ends[1][k + 1] - b) > 0.2 * fps
        if one and room and same(S) < within and same(T, near * 0.55) > same(S):
            t = np.arange(n) / fps
            x, y = min(0.55, (a - ends[0][k]) / fps), min(0.55, (ends[1][k + 1] - b) / fps)
            w = np.maximum(w, _ease((t - a / fps + x) / (x + 0.08)) * (1 - _ease((t - b / fps + 0.08) / (y + 0.08))))
            done.append((S[0], round(a / fps, 1), round(b / fps, 1)))
            S = T
        was.append((S, q, b))
    if not done:
        return c
    print("  other hand", done)
    q = r.copy()
    for S, T in (("Left", "Right"), ("Right", "Left")):
        for b in M.BONES:
            if b.startswith(S) and not any(k in b for k in ("Leg", "Foot", "Toes", "Eye")):
                m = r[:, IX[T + b[len(S):]]] * [1, -1, -1, 1]
                m = m * np.sign((m * r[:, IX[b]]).sum(1))[:, None]
                q[:, IX[b]] = slerp(r[:, IX[b]], m, w[:, None])
    # the chest that went along goes along to the other side
    for b in ("Spine", "Chest", "UpperChest"):
        m = r[:, IX[b]] * [1, -1, -1, 1]
        q[:, IX[b]] = slerp(r[:, IX[b]], m, w[:, None] * 0.8)
    return dict(c, r=smooth_signs(q))


def ready(c, rest):
    """Between two gestures that follow at once the arm does not fall all the way: the hand that is needed again waits half way,
    before the belly. After a longer pause it hangs: a hand half up for seconds is neither a gesture nor rest."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    up = {S: _raised(r, pos, S)[0] for S in ("Left", "Right")}
    parts = []
    e = np.flatnonzero(np.diff(np.concatenate([[0], (np.maximum(up["Left"], up["Right"]) > 0.12).astype(int), [0]])))
    for a, b in zip(e[::2], e[1::2]):
        if parts and a - parts[-1][1] < 0.25 * fps:
            parts[-1][1] = b
        elif b - a > 0.35 * fps:
            parts.append([a, b])
    t = np.arange(n) / fps
    luck = lambda k: (np.sin(k * 12.9898 + n * 0.071) * 43758.5453) % 1.0
    w = {S: np.zeros(n) for S in up}
    shape = {S: np.zeros((n, 3)) for S in up}
    for k in range(len(parts) - 1):
        a, b = parts[k][1] / fps, parts[k + 1][0] / fps
        if b - a > 1.7 or luck(k) < 0.15:
            continue
        s0, s1 = ({S: up[S][x:y].sum() for S in up} for x, y in (parts[k], parts[k + 1]))
        S = max(s0, key=s0.get)
        T = "Left" if S == "Right" else "Right"
        both = s0[T] > 0.5 * s0[S] or luck(k + 40) > 0.62
        for q, x in ((S, 0.0),) + (((T, 1.0),) if both else ()):
            stays = s1[q] > 0.4 * max(s1.values())      # it is needed again at once
            if not stays:
                continue
            go = _ease((t - a + (0.42 if x == 0 else 0.15)) / (0.62 if x == 0 else 0.85))
            end = (1 - _ease((t - b + 0.10) / 0.50)) if stays else (1 - _ease((t - b - 0.25 * luck(k + 9)) / 1.0))
            v = go * end
            m = v > w[q]
            shape[q][m] = [66 + 16 * luck(k + 11) - 13 * x, 19 + 15 * luck(k + 23) + 7 * x, 9 + 8 * luck(k + 31)]
            w[q] = np.maximum(w[q], v)
    G, _ = M.fk(r, pos)
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    side = qrot(yaw, np.broadcast_to(E_(1, 0, 0), (n, 3)))
    for S, sg in (("Left", 1.0), ("Right", -1.0)):
        if w[S].max() < 0.05:
            continue
        sh = np.radians(smooth(shape[S], 0.5, fps))
        u, lo = IX[S + "UpperArm"], IX[S + "LowerArm"]
        P0 = qmul(G[:, IX["UpperChest"]], r[:, IX[S + "Shoulder"]])
        g = qmul(quat(-side * sh[:, 2:]), qmul(P0, np.broadcast_to(rest[u], (n, 4))))
        q = {u: qmul(qmul(qinv(P0), g), quat(np.stack([0 * sh[:, 0], sh[:, 1] * sg, 0 * sh[:, 0]], 1))),
             lo: qmul(np.broadcast_to(rest[lo], (n, 4)), quat(np.stack([sh[:, 0], 0 * sh[:, 0], 0 * sh[:, 0]], 1)))}
        for b in M.BONES:
            if b.startswith(S) and not any(k in b for k in ("Leg", "Foot", "Toes", "Eye", "Shoulder", "UpperArm", "LowerArm")):
                q[IX[b]] = np.broadcast_to(rest[IX[b]], (n, 4))
        for j, v in q.items():
            v = v * np.sign((v * r[:, j]).sum(1) + 1e-12)[:, None]
            r[:, j] = slerp(r[:, j], v, (w[S] * (0.95 if j in (u, lo) else 0.6))[:, None])
    return dict(c, r=smooth_signs(r))


def hang_down(c, rest, much=0.85):
    """An arm that is almost straight and stands off the body for a while without moving does nothing: it hangs down."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    for S in ("Left", "Right"):
        a = X[:, IX[S + "Hand"]] - X[:, IX[S + "UpperArm"]]
        long = np.linalg.norm(a, axis=1)
        off = np.degrees(np.arccos(np.clip(-a[:, 1] / long, -1, 1)))
        full = np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX[S + "LowerArm"]], axis=1) + np.linalg.norm(X[:, IX[S + "LowerArm"]] - X[:, IX[S + "UpperArm"]], axis=1)
        v = np.linalg.norm(np.gradient(smooth(X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]], 0.12, fps), axis=0), axis=1) * fps
        near = (long / full > 0.86) & (off < 52)
        idle = near & (v < 0.30)
        e = np.flatnonzero(np.diff(np.concatenate([[0], idle.astype(int), [0]])))
        w = np.zeros(n)
        for i, j in zip(e[::2], e[1::2]):
            if j - i > 0.22 * fps:
                while i > 0 and near[i - 1] and off[i - 1] < off[i] + 0.1:      # a hand that waits half way up starts later, in one go
                    i -= 1
                w[i:j] = 1
        # lifted a little and dropped again between two such times: it stays down
        e = np.flatnonzero(np.diff(np.concatenate([[1], w.astype(int), [1]])))
        for i, j in zip(e[::2], e[1::2]):
            if i > 0 and j < n and j - i < 1.3 * fps and near[i:j].all():
                w[i:j] = 1
        w = _ease(smooth(w[:, None], 0.35, fps)[:, 0]) * much
        for b, late in (("UpperArm", 0.0), ("LowerArm", 0.05), ("Hand", 0.1)):
            j = IX[S + b]
            x = np.interp(np.arange(n) - late * fps, np.arange(n), w)
            q = np.broadcast_to(rest[j], (n, 4)) * np.sign((r[:, j] * rest[j]).sum(1, keepdims=True) + 1e-12)
            if b == "UpperArm":      # down as the world sees it: a trunk that leans does not take the arm with it
                sh = qmul(G[:, IX["UpperChest"]], r[:, IX[S + "Shoulder"]])
                g = qmul(sh, q)
                d = qrot(g, np.broadcast_to(E_(0, 1, 0), (n, 3)))
                lean = qrot(G[:, IX["UpperChest"]], np.broadcast_to(E_(0, 1, 0), (n, 3)))
                ax = np.cross(lean, np.broadcast_to(E_(0, 1, 0), (n, 3)))      # takes the lean of the trunk back out
                s = np.linalg.norm(ax, axis=1)
                g = qmul(quat(ax / np.maximum(s, 1e-6)[:, None] * (np.arcsin(np.clip(s, 0, 0.6)) * 0.8)[:, None]), g)
                q = qmul(qinv(sh), g)
                q = q * np.sign((r[:, j] * q).sum(1, keepdims=True) + 1e-12)
            r[:, j] = slerp(r[:, j], q, x[:, None])
    return dict(c, r=smooth_signs(r))


def living_holds(c, much=1.0):
    """Nobody holds a hand up like a statue: it grows heavy and sinks a little, the lower one of two more than the other, and it
    marks the words with small beats until the next stroke."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    h = {S: X[:, IX[S + "MiddleProximal"]] for S in ("Left", "Right")}
    chest = X[:, IX["UpperChest"]]
    apart = np.linalg.norm(h["Left"] - h["Right"], axis=1)
    free = np.clip((apart - 0.07) / 0.05, 0, 1)      # hands that hold each other stay together
    t = np.arange(n) / fps
    for S, T in (("Left", "Right"), ("Right", "Left")):
        up = _raised(r, pos, S)[0]
        v = np.linalg.norm(np.gradient(smooth(h[S] - chest, 0.15, fps), axis=0), axis=1) * fps
        v = smooth(v[:, None], 0.2, fps)[:, 0]
        y, o = 0.0, np.zeros(n)
        for i in range(n):
            still = v[i] < 0.24 and up[i] > 0.14
            y += (min(y + 0.55 / fps, 1.0) - y) if still else -y / 0.30 / fps
            o[i] = y
        lower = smooth(np.clip(0.5 + (h[T] - h[S])[:, 1] / 0.08, 0, 1)[:, None], 0.5, fps)[:, 0] * np.clip(_raised(r, pos, T)[0] * 2, 0, 1)
        o = smooth(o[:, None], 0.25, fps)[:, 0] * free * much
        heavy = o * (0.95 + 0.7 * lower)
        ph = 1.9 if S == "Left" else 0.0
        # beats: down in an eighth of a second, slowly back, no two of the same size, none like a clock
        hold = np.clip(o * 4.0, 0, 1)
        beat, at, k = np.zeros(n), 0.2 + 0.1 * ph, 0
        while at < n / fps:
            u = t - at
            size = 0.35 + 0.65 * ((np.sin(k * 7.77 + ph + n * 0.013) * 43758.5453) % 1.0)
            beat += size * np.where(u < 0, np.exp(-(u / 0.10) ** 2), np.exp(-(u / 0.24) ** 2))
            beat -= 0.35 * size * np.exp(-((u + 0.24) / 0.11) ** 2)      # it lifts a little first
            at += 0.62 + 0.55 * ((np.sin(k * 3.33 + ph) * 24634.6345) % 1.0)
            k += 1
        beat *= hold * much * (1.0 - 0.45 * lower)      # the lower hand only goes along
        late = np.interp(t - 0.07, t, beat)
        for b, x in (("UpperArm", 5.0 * heavy + 2.0 * beat), ("LowerArm", -17.0 * heavy - 9.0 * beat), ("Hand", 7.0 * heavy + 9.0 * late)):
            j, x = IX[S + b], np.radians(x)
            if b == "UpperArm":      # back towards where it hangs
                q = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
                a = qrot(G[:, j], np.broadcast_to(E_(0, 1, 0), (n, 3)))
                ax = np.cross(a, np.broadcast_to(E_(0, -1, 0), (n, 3)))
                ax /= np.maximum(np.linalg.norm(ax, axis=1), 1e-3)[:, None]
                r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(quat(ax * x[:, None]), G[:, j]))
            else:
                r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def finger_life(c, much=1.0):
    """Fingers are loose: they come after the hand when it is swung and stopped, each at its own pace, open on a stroke and sink
    together again, the little one most, while the hand is held up."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    for S in ("Left", "Right"):
        up = _raised(r, pos, S)[0]
        h = smooth(X[:, IX[S + "MiddleProximal"]] - X[:, IX["UpperChest"]], 0.10, fps)
        v = np.gradient(h, axis=0) * fps
        acc = np.gradient(v, axis=0) * fps
        palm = qrot(G[:, IX[S + "Hand"]], np.broadcast_to(E_(0, 0, 1), (n, 3)))
        push = (acc * palm).sum(1)      # m/s2 towards the side of the palm: the fingers stay behind
        speed = smooth(np.linalg.norm(v, axis=1)[:, None], 0.15, fps)[:, 0]
        still = np.clip((0.35 - speed) / 0.2, 0, 1) * np.clip(up * 2, 0, 1)
        for k, (f, own, g, sink, tau) in enumerate((("Thumb", 11.0, 0.35, 5.0, 1.0), ("Index", 13.0, 0.7, 6.0, 1.5), ("Middle", 11.5, 0.9, 11.0, 1.1), ("Ring", 10.0, 1.05, 15.0, 0.9), ("Little", 9.0, 1.2, 13.0, 0.7))):
            x = u = y = 0.0
            o = np.zeros(n)
            for i in range(n):
                u += (-own * own * x - 2 * 0.42 * own * u - 1.25 * g * own * own * np.clip(push[i], -14, 14)) / fps
                x += u / fps
                y += ((1.0 if still[i] > 0.5 else 0.0) - y) / (tau if still[i] > 0.5 else 0.22) / fps
                o[i] = np.clip(x, -13, 15) + sink * (y - 0.35 * np.clip(up[i] * 2, 0, 1))
            t = np.arange(n) / fps
            o += (np.sin(t * (1.7 + 0.31 * k) + k * 2.1 + (3.0 if S == "Left" else 0.0)) * 2.2 + np.sin(t * (0.83 + 0.17 * k) + k) * 2.6) * np.clip(up * 2, 0, 1)
            o = smooth(o[:, None], 0.08, fps)[:, 0] * much
            for part, q in (("Proximal", 0.7), ("Intermediate", 1.0), ("Distal", 0.5)):
                b = S + f + part
                if b not in IX:
                    continue
                j = IX[b]
                a = qmul(np.broadcast_to(qinv(REST[j]), (n, 4)), r[:, j])
                bend = (np.degrees(2 * np.arctan2(a[:, 0], a[:, 3])) + 180) % 360 - 180
                x = o * q
                if f != "Thumb":      # no paddle: loose fingers are never straight side by side, the little one is bent most
                    least = (9 + 5 * (k - 1), 13 + 5 * (k - 1), 6 + 2 * (k - 1))[("Proximal", "Intermediate", "Distal").index(part)] * (1.0 if S == "Right" else 1.15) + o * 0.35
                    lack = least - (bend + x)
                    x = x + 0.5 * (lack + np.sqrt(lack * lack + 16.0)) * np.clip(up * 3, 0.5, 1)
                x = np.where(x < 0, np.maximum(x, np.minimum(2.0 - bend, 0)), np.minimum(x, np.maximum(75.0 - bend, 0)))      # not bent back, not a fist
                x = np.radians(x)
                r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def nods(c, much=1.0):
    """Every stroke of a hand has a small accent of the head: up a little before, down with the hand, slowly back, leaning now to
    the hand and now away from it; the chest gives a third of it."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    t = np.arange(n) / fps
    up = {S: _raised(r, pos, S)[0] for S in ("Left", "Right")}
    bell = lambda u, a, b: np.exp(-(u / np.where(u < 0, a, b)) ** 2)
    v, place = np.zeros((n, 3)), np.zeros((n, 3))
    last = held = -9.0
    for k, (at, f) in enumerate(strokes(r, pos, fps)):
        i = min(int(at * fps), n - 1)
        if max(up["Left"][i], up["Right"][i]) < 0.25 or at - last < 0.55:
            continue
        last = at
        a = much * np.clip(f / 1.3, 0.35, 1.0) * (0.75 + 0.35 * np.sin(k * 2.4 + 1.0))
        sg = 1.0 if up["Left"][i] > up["Right"][i] else -1.0
        v[:, 0] += a * (7.0 * bell(t - at, 0.12, 0.34) - 2.6 * bell(t - at + 0.30, 0.13, 0.12))
        if k % 2 == 0 or at - held > 1.6:      # and the head goes to another place and stays there for a while
            to = np.array([np.sin(k * 3.1 + n) * 2.6, sg * (3.5 + 3.0 * np.sin(k * 1.7)), (4.6 if np.sin(k * 5.3 + n * 0.3) > 0 else -4.6) * (0.5 + 0.5 * abs(np.sin(k * 2.2)))])
            w = _ease((t - at + 0.32) / 0.55)[:, None]
            place = place * (1 - w) + to * much * w
            held = at
        v[:, 1] += a * 3.0 * sg * bell(t - at - 0.05, 0.22, 0.6)
        v[:, 2] += a * 2.6 * sg * (1.0 if k % 3 else -1.0) * bell(t - at - 0.08, 0.25, 0.7)
    v = np.radians(smooth(v + place, 0.08, fps))
    for b, k in (("UpperChest", 0.30), ("Neck", 0.35), ("Head", 0.65)):
        r[:, IX[b]] = qmul(r[:, IX[b]], quat(v * k))
    return dict(c, r=smooth_signs(r))


def over_the_leg(c, much=0.55, before=0.42, after=0.55, gives=0.016):
    """Before a foot leaves the ground the weight is above the other one, and the knee gives a little when it takes the weight."""
    pos, ank, fps, n = c["pos"].copy(), c["ank"], c.get("fps", 30), len(c["pos"])
    con = c["con"].reshape(n, 2) > 0
    t = np.arange(n) / fps
    add, sum_ = np.zeros((n, 3)), np.zeros(n)
    for s in (0, 1):
        e = np.flatnonzero(np.diff(np.concatenate([[1], con[:, s].astype(int), [1]])))
        for a, b in zip(e[::2], e[1::2]):
            if b - a < 3:
                continue
            w = _ease((t - a / fps + before) / before) * (1 - _ease((t - b / fps + 0.10) / after))
            d = ank[min(a + 1, n - 1), 1 - s] - pos
            add += d * [1, 0, 1] * w[:, None]
            sum_ += w
            for at, k in ((a / fps - 0.06, 0.8), (b / fps + 0.10, 1.0)):
                pos[:, 1] -= gives * k * np.exp(-((t - at) / np.where(t < at, 0.13, 0.20)) ** 2)
    pos += smooth(add / np.maximum(sum_, 1)[:, None], 0.18, fps) * much
    return within_reach(dict(c, pos=pos))


def sympathy(c, much=0.13, late=0.12):
    """While one hand talks the other arm is not switched off: it goes along a little and later."""
    r, pos, fps, n = smooth_signs(c["r"].copy()), c["pos"], c.get("fps", 30), len(c["r"])
    ups = {S: _raised(r, pos, S)[0] for S in ("Left", "Right")}
    G, _ = M.fk(r, pos)
    ax = lambda q: rv(qmul(np.broadcast_to(qinv(qmean(q)), q.shape), q))
    add = {}
    for S, T in (("Left", "Right"), ("Right", "Left")):
        w = smooth((np.clip(1 - 1.4 * ups[S], 0, 1) * np.clip(ups[T] * 1.5, 0, 1))[:, None], 0.5, fps)[:, 0]
        for b, k in (("Shoulder", 1.6), ("UpperArm", 1.0), ("LowerArm", 1.0)):
            d = ax(r[:, IX[T + b]])
            d = smooth(d, 0.2, fps) - smooth(d, 2.4, fps)
            d = np.stack([np.interp(np.arange(n) - late * fps, np.arange(n), d[:, i]) for i in range(3)], 1)
            add[S + b] = np.clip(d * [1, 0, 0] * much * k, -0.16, 0.16) * w[:, None]
    for b, d in add.items():
        r[:, IX[b]] = qmul(r[:, IX[b]], quat(d))
    return dict(c, r=smooth_signs(r))


def slow_shift(c, top=0.10):
    """Who stands and waits does not jerk from one leg to the other: the pelvis takes its time, the ribs come after it."""
    r, pos, fps, n = c["r"].copy(), c["pos"].copy(), c.get("fps", 30), len(c["r"])
    v = np.abs(np.gradient(smooth(pos[:, :1], 0.15, fps)[:, 0])) * fps
    w = smooth(np.clip((v - top) / top, 0, 1)[:, None], 0.9, fps)[:, 0]
    w = np.clip(w * 2.2, 0, 1)
    pos[:, [0, 2]] += (smooth(pos, 1.25, fps) - pos)[:, [0, 2]] * w[:, None]
    x = smooth(pos[:, :1], 0.12, fps)[:, 0]
    a = np.clip((x - np.interp(np.arange(n) - 0.17 * fps, np.arange(n), x)) / 0.45 * 0.9, -0.09, 0.09)
    G, _ = M.fk(r, pos)
    N = G.copy()
    ax = np.broadcast_to(E_(0, 0, 1), (n, 3))
    for b, k in (("Spine", 0.55), ("Chest", 0.9), ("UpperChest", 1.0), ("Neck", 0.6), ("Head", 0.2)):
        N[:, IX[b]] = qmul(quat(ax * (a * k)[:, None]), G[:, IX[b]])
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head"):
        r[:, IX[b]] = qmul(qinv(N[:, PAR[IX[b]]]), N[:, IX[b]])
    return dict(c, r=smooth_signs(r), pos=pos)


def rocks(c, most=0.12, within=0.9):
    """Times in which somebody swings from one side to the other as on a boat -> [[from, to]]"""
    fps, n = c.get("fps", 30), len(c["r"])
    X = M.fk(c["r"], c["pos"])[1][:, IX["Head"]]
    k = int(within * fps)
    d = np.array([np.ptp(X[max(i - k // 2, 0):i + k // 2 + 1, 0]) for i in range(n)])
    bad = d > most
    o, a = [], None
    for i, s in enumerate(np.append(bad, False)):
        if s and a is None:
            a = i
        elif not s and a is not None:
            o.append([round(max(a / fps - 0.3, 0), 2), round(i / fps + 0.3, 2)])
            a = None
    return o


TURN_IN = 34.0


def elbow_leads(c, S="Right", lead=0.17, late=0.05):
    """An arm that goes up to the head is lifted by the shoulder: the elbow goes first, the forearm folds on the way."""
    r, fps, n = smooth_signs(c["r"].copy()), c.get("fps", 30), len(c["r"])
    X = M.fk(r, c["pos"])[1]
    y = X[:, IX[S + "Hand"], 1] - X[:, IX[S + "UpperArm"], 1]
    top = np.flatnonzero(y > -0.02)
    if len(top) == 0:
        return c
    low = np.flatnonzero((np.arange(n) < top[0]) & (y < np.quantile(y, 0.05) + 0.03))
    a, b = (low[-1] if len(low) else 0) / fps, top[0] / fps
    t = np.arange(n) / fps
    w = _ease((t - a + 0.45) / 0.45) * (1 - _ease((t - b) / 0.45))
    for name, d in ((S + "Shoulder", lead), (S + "UpperArm", lead), (S + "LowerArm", -late), (S + "Hand", -late * 2)):
        x = np.clip(np.arange(n) + d * w * fps, 0, n - 1.001)
        i, j = x.astype(int), IX[name]
        r[:, j] = slerp(r[i, j], r[i + 1, j], (x % 1)[:, None])
    # out to the side a little, so that the elbow draws an arc
    g, _ = M.fk(r, c["pos"])
    yaw = yaw_of(qmul(g[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    j = IX[S + "UpperArm"]
    m = (a + b) / 2 + 0.06
    bell = np.exp(-((t - m) / np.where(t < m, 0.24, 0.30)) ** 2)
    v = np.radians(8.0) * bell * (1.0 if S == "Left" else -1.0)
    to = qrot(yaw, np.broadcast_to(E_(0, 0, 1), (n, 3))) * v[:, None] - qrot(yaw, np.broadcast_to(E_(1, 0, 0), (n, 3))) * (np.radians(32.0) * bell)[:, None]
    r[:, j] = qmul(qinv(g[:, PAR[j]]), qmul(quat(to), g[:, j]))
    # the upper arm turns in, so that the hand goes up in front of the ribs and not out to the side
    x = np.radians(TURN_IN) * np.exp(-((t - m + 0.03) / np.where(t < m - 0.03, 0.24, 0.19)) ** 2) * (1.0 if S == "Left" else -1.0)
    r[:, j] = qmul(r[:, j], quat(np.stack([0 * x, x, 0 * x], 1)))
    j, x = IX[S + "LowerArm"], np.radians(-20.0) * bell      # and the forearm stays open for longer
    r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def low_shoulders(c, rest, much=0.65):
    """Hands on the hips: the arms rest there, so the shoulders sink as soon as they have arrived."""
    h = [q for q in held(c) or [] if q[0].startswith("hip")]
    if not h:
        return c
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    t = np.arange(n) / fps
    for S in ("Left", "Right"):
        w = np.zeros(n)
        for k, a, b in [q[:3] for q in h if q[0] == "hip" + S[0]]:
            w = np.maximum(w, _ease((t - a + 0.25) / 0.8) * (1 - _ease((t - b + 0.2) / 0.5)))
        j = IX[S + "Shoulder"]
        r[:, j] = slerp(r[:, j], np.broadcast_to(rest[j], (n, 4)), (w * much)[:, None])
    return dict(c, r=smooth_signs(r))


def eyes_up(c, most):
    """A face that looks down for long looks sad or asleep: beyond some degrees the neck takes most of it back."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    G, _ = M.fk(r, c["pos"])
    f = qrot(qmul(G[:, IX["Head"]], np.broadcast_to(qinv(GREST[IX["Head"]]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
    down = np.degrees(np.arcsin(np.clip(-f[:, 1], -1, 1)))
    x = smooth(np.maximum(down - most, 0)[:, None], 0.4, fps)[:, 0] * 0.75
    if x.max() < 1:
        return c
    side = qrot(yaw_of(qmul(G[:, IX["Head"]], np.broadcast_to(qinv(GREST[IX["Head"]]), (n, 4)))), np.broadcast_to(E_(1, 0, 0), (n, 3)))
    N = G.copy()
    N[:, IX["Neck"]] = qmul(quat(-side * np.radians(x * 0.45)[:, None]), G[:, IX["Neck"]])
    N[:, IX["Head"]] = qmul(quat(-side * np.radians(x)[:, None]), G[:, IX["Head"]])
    for b in ("Neck", "Head"):
        r[:, IX[b]] = qmul(qinv(N[:, PAR[IX[b]]]), N[:, IX[b]])
    return dict(c, r=smooth_signs(r))


def chest_first(c, chest=0.10, arms=0.0):
    """Turning, the head goes first, the shoulders follow, the pelvis comes last: recorded on a mark they go almost as one block."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    G, _ = M.fk(r, c["pos"])
    look = lambda b: np.unwrap(2 * np.arctan2(*yaw_of(qmul(G[:, IX[b]], np.broadcast_to(qinv(GREST[IX[b]]), (n, 4))))[:, [1, 3]].T))
    at = lambda a, d: np.interp(np.arange(n) + d * fps, np.arange(n), a)
    up = lambda x: np.stack([0 * x, np.sin(x / 2), 0 * x, np.cos(x / 2)], 1)
    y, h = look("UpperChest"), look("Hips")
    x, z = at(y, chest) - y, at(h, -0.05) - h
    x = np.radians(16) * np.tanh(x / np.radians(16))
    N = G.copy()
    for b, w, v in (("Hips", 0.0, 1.0), ("Spine", 0.35, 0.6), ("Chest", 0.75, 0.25), ("UpperChest", 1.0, 0.0), ("Neck", 0.5, 0.0)):
        N[:, IX[b]] = qmul(up(x * w + z * v), G[:, IX[b]])
    for b in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperLeg", "RightUpperLeg"):
        j = IX[b]
        r[:, j] = N[:, j] if j == 0 else qmul(qinv(N[:, PAR[j]]), N[:, j])
    return dict(c, r=smooth_signs(r))


def carry(c, was):
    """Whoever lifts a foot has the weight on the other one. Where the rocking of a talker was made less, or creeping feet were
    brought to rest, the pelvis goes back to where it was recorded above the foot that stays while the other one steps, and it
    starts and ends as slowly as with everybody who was recorded talking (98 steps). was: the take before all that."""
    pos, ank, fps, n = c["pos"].copy(), c["ank"], c.get("fps", 30), len(c["pos"])
    con = c["con"].reshape(n, 2) > 0
    if con.all(1).mean() < 0.5 or len(was["pos"]) != n:
        return c
    ease = lambda u: np.clip(u, 0, 1) ** 3 * (np.clip(u, 0, 1) * (np.clip(u, 0, 1) * 6 - 15) + 10)
    t = np.arange(n) / fps
    add, sum_ = np.zeros((n, 3)), np.zeros(n)
    for s in (0, 1):
        e = np.flatnonzero(np.diff(np.concatenate([[1], con[:, s].astype(int), [1]])))
        for a, b in zip(e[::2], e[1::2]):
            if b - a < 2 or not con[a:b, 1 - s].all():
                continue
            w = ease((t - a / fps + 0.62) / 0.62) * (1 - ease((t - b / fps + 0.08) / 0.95))
            d = (was["pos"] - was["ank"][:, 1 - s]) - (pos - ank[:, 1 - s])
            add += d * w[:, None]
            sum_ += w
    pos += smooth(add / np.maximum(sum_, 1)[:, None], 0.12, fps)
    return within_reach(dict(c, pos=pos))


def over_the_feet(c, name=""):
    """For somebody who stands now and then and takes steps in between: whenever both feet stand the centre of gravity comes to
    4.5 cm in front of the ankles (they were recorded 7 to 13 cm in front, hanging in the knees) and between the feet, and the leg
    that carries gets straighter. In between it goes over slowly."""
    pos, ank, fps, n = c["pos"].copy(), c["ank"], c.get("fps", 30), len(c["pos"])
    flat = lambda v: v * [1, 0, 1]
    on = (c["con"].reshape(n, 2) > 0).all(1) & (np.linalg.norm(np.gradient(smooth(flat(pos), 0.2, fps), axis=0), axis=1) * fps < 0.25)
    first = pos.copy()
    for _ in range(2):
        G, X = M.fk(c["r"], pos)
        t = sum(qrot(qmul(G[:, IX[S + "Foot"]], np.broadcast_to(qinv(GREST[IX[S + "Foot"]]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3))) for S in ("Left", "Right"))
        t = smooth(flat(t), 0.5, fps)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        for s, S in enumerate(("Left", "Right")):
            X[:, IX[S + "Foot"]] = ank[:, s]
            X[:, IX[S + "LowerLeg"]] = (X[:, IX[S + "UpperLeg"]] + ank[:, s]) / 2
        m = mass(X)[0]
        e = flat(ank[:, 0] - ank[:, 1])
        load = np.clip(0.5 + ((m - ank.mean(1)) * e).sum(1) / np.maximum((e ** 2).sum(1), 1e-4), 0.15, 0.85)[:, None]
        d = ((m - ank[:, 0] * load - ank[:, 1] * (1 - load)) * t).sum(1) - 0.045
        few = 0.02
        off = (smooth((d * on)[:, None], 1.4, fps)[:, 0] + few * np.median(d[on])) / (smooth(on.astype(float)[:, None], 1.4, fps)[:, 0] + few)
        off = smooth(off[:, None], 0.8, fps)[:, 0]
        pos = pos - t * (off * 0.9)[:, None]
        # nor does it hang outside the foot that carries: they leant so far that they would have fallen over
        l = 0.5 + ((m - ank.mean(1)) * e).sum(1) / np.maximum((e ** 2).sum(1), 1e-4)
        side = (0.5 + 0.43 * np.tanh((l - 0.5) / 0.45) - l) * on
        side = np.clip(side, -0.5, 0.5)[:, None] * e
        pos = pos + smooth(smooth(side, 0.7, fps) / (smooth(on.astype(float)[:, None], 0.7, fps) + 0.15), 0.3, fps)
    X = M.fk(c["r"], pos)[1]
    top = np.full(n, np.inf)
    for s, S in enumerate(("Left", "Right")):
        la, lb = np.linalg.norm(OFF[IX[S + "LowerLeg"]]), np.linalg.norm(OFF[IX[S + "Foot"]])
        L = np.sqrt(la * la + lb * lb + 2 * la * lb * np.cos(np.radians(6.0)))
        h = X[:, IX[S + "UpperLeg"]] - ank[:, s]
        top = np.minimum(top, np.sqrt(np.maximum(L * L - (h[:, [0, 2]] ** 2).sum(1), 0.2)) - h[:, 1])
    from scipy.ndimage import minimum_filter1d
    pos[:, 1] += np.clip(smooth(minimum_filter1d(top, max(int(0.7 * fps), 3), mode="nearest")[:, None], 0.4, fps)[:, 0], 0, 0.06) * 0.9
    way = pos - first
    print("  %-18s over the feet: pelvis %.0f mm back, %.0f mm up" % (name, 1000 * np.median(-(way * t).sum(1)), 1000 * np.median(way[:, 1])))
    c = within_reach(dict(c, pos=pos))
    return dict(c, r=smooth_signs(legs_to(c["r"], c["pos"], ank)))


def on_the_ground(c, name=""):
    """Nobody who waits has both feet in the air: where the two soles are above the ground they go down until one of them stands."""
    ank, n = c["ank"].copy(), len(c["r"])
    G, _ = M.fk(c["r"], c["pos"])
    low = np.zeros((n, 2))
    for s, S in enumerate(("Left", "Right")):
        j = IX[S + "Foot"]
        sole = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        low[:, s] = np.minimum(*[(qrot(sole, np.broadcast_to(E_(0, -0.066, z), (n, 3))) + ank[:, s])[:, 1] for z in (0.143, -0.055)])
    gap = np.maximum(low.min(1), 0)
    if gap.max() < 0.003:
        return c
    down = np.maximum(smooth(gap[:, None], 0.10, c.get("fps", 30))[:, 0], gap)
    ank[:, :, 1] -= np.minimum(down[:, None], np.maximum(low, 0))
    print("  %-18s both feet were off the ground for %.0f %% of the time, up to %.1f cm" % (name, 100 * (gap > 0.004).mean(), 100 * gap.max()))
    return dict(c, r=smooth_signs(legs_to(c["r"], c["pos"], ank)), ank=ank)


def within_reach(c, most=0.994, sink=0.025):
    """A foot that comes down far away takes the pelvis along in time: no leg has to be longer than it is, and the pelvis does
    not drop at the last moment."""
    pos, ank, fps, n = c["pos"].copy(), c["ank"], c.get("fps", 30), len(c["pos"])
    # a leg that is almost long enough: a few millimetres down are enough, sideways it would be centimetres
    X = M.fk(c["r"], pos)[1]
    low = np.zeros(n)
    for s, S in enumerate(("Left", "Right")):
        hip, knee, foot = (X[:, IX[S + b]] for b in ("UpperLeg", "LowerLeg", "Foot"))
        full = (np.linalg.norm(knee - hip, axis=1) + np.linalg.norm(foot - knee, axis=1)) * most
        d = ank[:, s] - hip
        may = np.sqrt(np.maximum(full ** 2 - d[:, 0] ** 2 - d[:, 2] ** 2, 0))
        low = np.maximum(low, np.clip(-d[:, 1] - may, 0, sink) * (ank[:, s, 1] < ank[:, s, 1].min() + 0.06))
    from scipy.ndimage import maximum_filter1d
    pos[:, 1] -= smooth(maximum_filter1d(low, int(0.3 * fps) | 1)[:, None], 0.3, fps)[:, 0]
    for _ in range(3):
        X = M.fk(c["r"], pos)[1]
        push = np.zeros((n, 2))
        for s, S in enumerate(("Left", "Right")):
            hip, knee, foot = (X[:, IX[S + b]] for b in ("UpperLeg", "LowerLeg", "Foot"))
            full = (np.linalg.norm(knee - hip, axis=1) + np.linalg.norm(foot - knee, axis=1)) * most
            d = ank[:, s] - hip
            flat = np.linalg.norm(d[:, [0, 2]], axis=1)
            may = np.sqrt(np.maximum(full ** 2 - d[:, 1] ** 2, 0))
            over = np.clip(flat - may, 0, 0.10) * (ank[:, s, 1] < ank[:, s, 1].min() + 0.06)
            push += d[:, [0, 2]] / np.maximum(flat, 1e-6)[:, None] * over[:, None]
        if np.abs(push).max() < 0.002:
            break
        k = int(0.10 * fps)      # the longest way of the neighbours counts, so that the soft curve still reaches it
        l = np.linalg.norm(push, axis=1)
        far = np.array([push[max(i - k, 0) + np.argmax(l[max(i - k, 0):i + k + 1])] for i in range(n)])
        pos[:, [0, 2]] += smooth(far, 0.5, fps)
    return dict(c, pos=pos)


def same_ground(c):
    """The program lets every stride of a loop last equally long and cover equally much ground. The recorded ones do not quite:
    without this a foot would slide by up to three centimetres in some of them. The ball stays where it is put down."""
    r, ank, n = c["r"].copy(), c["ank"].copy(), len(c["r"])
    m = np.asarray(c["strides"], float)
    ph = np.interp(np.arange(n), m, np.arange(len(m)))
    way = np.asarray(c["vel"], float)[[0, 2]] * (n - 1) / c.get("fps", 30) / (len(m) - 1)
    G, _ = M.fk(r, c["pos"])
    for s in (0, 1):
        j = IX[("Left", "Right")[s] + "Foot"]
        ball = (ank[:, s] + qrot(qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4))), np.broadcast_to(BALL * M.HIP, (n, 3))))[:-1][:, [0, 2]]
        k = n - 1
        three, p3 = np.concatenate([ball] * 3), np.concatenate([ph[:-1] + (len(m) - 1) * i for i in (-1, 0, 1)])
        fast = np.linalg.norm(np.gradient(three + way * p3[:, None], axis=0), axis=1) * c.get("fps", 30)
        on = np.concatenate([c["con"].reshape(n, 2)[:-1, s] > 0] * 3) & (fast < 0.28)      # toes that leave are let go
        e = np.flatnonzero(np.diff(np.concatenate([[0], on.astype(int), [0]])))
        off, done = np.zeros((3 * k, 2)), []
        for a, b in zip(e[::2], e[1::2]):
            if b - a < 4:
                continue
            g = three[a:b] + way * p3[a:b, None]
            off[a:b] = np.median(g, 0) - g
            done.append((a, b))
        for (x, y), (a, b) in zip(done, done[1:]):
            u = np.linspace(0, 1, a - y + 2)[:, None]
            u = u * u * (3 - 2 * u)
            off[y - 1:a + 1] = off[y - 1] * (1 - u) + off[a] * u
        off = off[k:2 * k]
        off = np.append(off, off[:1], 0)
        ank[:, s, 0] += off[:, 0]
        ank[:, s, 2] += off[:, 1]
        # the foot lands the way it is going to stand: no turning on the heel while it goes flat
        f = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        yaw = np.unwrap(2 * np.arctan2(*yaw_of(f)[:, [1, 3]].T))[:-1]
        y3 = np.concatenate([yaw] * 3)
        t = np.zeros(3 * k)
        for a, b in done:
            t[a:b] = np.median(y3[a:b]) - y3[a:b]
        for (x, y), (a, b) in zip(done, done[1:]):
            u = np.linspace(0, 1, a - y + 2)
            t[y - 1:a + 1] = t[y - 1] + (t[a] - t[y - 1]) * u * u * (3 - 2 * u)
        t = np.append(t[k:2 * k], t[k])
        t = np.clip(smooth(t[:, None], 0.10, c.get("fps", 30))[:, 0], -0.35, 0.35)
        ball3 = np.broadcast_to(BALL * M.HIP, (n, 3))
        turn = np.stack([0 * t, np.sin(t / 2), 0 * t, np.cos(t / 2)], 1)
        ank[:, s] += (qrot(f, ball3) - qrot(qmul(turn, f), ball3)) * E_(1, 0, 1)
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(turn, G[:, j]))
    return dict(c, r=smooth_signs(r), ank=ank)


def near_body(c, mean=0.066, most=0.034):
    """Arms of somebody walking hang down from the shoulders and swing to the front and back, not away from the body: thick marks
    on the forearms and wide sleeves in the laboratory held them off. Where a build needs room the program gives it."""
    r, n = c["r"].copy(), len(c["r"])
    for S, sg in (("Left", 1.0), ("Right", -1.0)):
        G, X = M.fk(r, c["pos"])
        t = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
        h = qrot(qinv(t), X[:, IX[S + "Hand"]] - X[:, IX[S + "UpperArm"]])
        out, down = h[:, 0] * sg, np.maximum(-h[:, 1], 0.2)
        m = out[:-1].mean()
        want = min(m, mean) + most * np.tanh((out - m) / most)
        a = (want - out) / np.hypot(down, h[:, 2]) * sg
        ax = qrot(t, np.broadcast_to(E_(0, 0, 1), (n, 3))) * a[:, None]
        j = IX[S + "UpperArm"]
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(quat(ax), G[:, j]))
    return smooth_signs(r)


def fall_free(c, S="Right", out=13.0, late=9.0):
    """An arm that comes down from the head swings out to the side, passes where it will hang and comes back."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, c["pos"])
    y = X[:, IX[S + "Hand"], 1] - X[:, IX[S + "UpperArm"], 1]
    top = np.flatnonzero(y > -0.05)
    if len(top) == 0:
        return c
    a = top[-1] / fps
    low = np.flatnonzero((np.arange(n) > top[-1]) & (y < -0.40))
    b = low[0] / fps if len(low) else a + 0.5
    t = np.arange(n) / fps
    bell = lambda m, u, d: np.exp(-((t - m) / np.where(t < m, u, d)) ** 2)
    sg = 1.0 if S == "Left" else -1.0
    yaw = yaw_of(qmul(G[:, IX["UpperChest"]], np.broadcast_to(qinv(GREST[IX["UpperChest"]]), (n, 4))))
    side = np.radians(out) * bell((a + b) / 2 + 0.05, 0.28, 0.40) * sg
    back = np.radians(late) * (bell(b + 0.22, 0.20, 0.24) - 0.45 * bell(b + 0.68, 0.22, 0.26))
    j = IX[S + "UpperArm"]
    v = qrot(yaw, np.broadcast_to(E_(0, 0, 1), (n, 3))) * side[:, None] + qrot(yaw, np.broadcast_to(E_(1, 0, 0), (n, 3))) * back[:, None]
    r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(quat(v), G[:, j]))
    j = IX[S + "LowerArm"]
    x = np.radians(7.0) * bell(b + 0.34, 0.2, 0.3)
    r[:, j] = qmul(r[:, j], quat(np.stack([x, 0 * x, 0 * x], 1)))
    return dict(c, r=smooth_signs(r))


def steady_trunk(c, keep=0.45, seconds=0.9):
    """In the first step the trunk leans into the walk and comes up again over the whole of it, not with a nod from the waist."""
    r, fps, n = c["r"].copy(), c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, c["pos"])
    yaw = yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4))))
    v = qrot(qinv(yaw), X[:, IX["Neck"]] - X[:, IX["Hips"]])
    a = np.arctan2(v[:, 2], v[:, 1])
    want = smooth(a[:, None], seconds, fps)[:, 0]
    d = (want - a) * (1 - keep)
    ax = qrot(yaw, np.broadcast_to(E_(1, 0, 0), (n, 3)))
    N = G.copy()
    for b, w in (("Spine", 0.5), ("Chest", 0.9), ("UpperChest", 1.0), ("Neck", 0.6)):
        N[:, IX[b]] = qmul(quat(ax * (d * w)[:, None]), G[:, IX[b]])
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder"):
        j = IX[b]
        r[:, j] = qmul(qinv(N[:, PAR[j]]), N[:, j] if "Shoulder" not in b else qmul(N[:, PAR[j]], r[:, j]))
    for S in ("Left", "Right"):      # the arms hang as before
        j, sh = IX[S + "UpperArm"], IX[S + "Shoulder"]
        r[:, j] = qmul(qinv(qmul(N[:, IX["UpperChest"]], r[:, sh])), G[:, j])
    return dict(c, r=smooth_signs(r))


def held(c, near=False):
    """Times in which a hand is on the hip or the hands hold each other -> [[what, from, to]], what: hipL, hipR, clasp. On another
    build they would hang in the air just beside it: the program lays them on. near: also hands that are only close to it."""
    from scipy.ndimage import uniform_filter1d
    r, pos, fps, n = c["r"], c["pos"], c.get("fps", 30), len(c["r"])
    G, X = M.fk(r, pos)
    t = qinv(yaw_of(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4)))))
    at = lambda b: qrot(t, X[:, IX[b]] - X[:, 0])
    palm = {S: at(S + "Hand") * 0.45 + at(S + "MiddleProximal") * 0.55 for S in ("Left", "Right")}
    v = {S: np.linalg.norm(np.gradient(smooth(palm[S], 0.15, fps), axis=0), axis=1) * fps for S in palm}
    is_ = {}
    for S, sg in (("Left", 1), ("Right", -1)):
        p, e = palm[S], at(S + "LowerArm")
        is_["hip" + S[0]] = (p[:, 0] * sg > 0.09) & (p[:, 0] * sg < 0.27) & (p[:, 1] > 0.02) & (p[:, 1] < 0.26) & (np.abs(p[:, 2]) < 0.17) & (e[:, 0] * sg > p[:, 0] * sg + 0.05) & (e[:, 1] < p[:, 1] + 0.30) & (e[:, 2] < p[:, 2] + 0.03) & (v[S] < 0.28)
        if near:
            is_["hip" + S[0]] |= (p[:, 0] * sg > 0.05) & (p[:, 0] * sg < 0.33) & (p[:, 1] > -0.02) & (p[:, 1] < 0.38) & (np.abs(p[:, 2]) < 0.22) & (e[:, 0] * sg > p[:, 0] * sg + 0.04) & (e[:, 0] * sg > 0.27) & (v[S] < 0.40)
    d = np.linalg.norm(palm["Left"] - palm["Right"], axis=1)
    m = (palm["Left"] + palm["Right"]) / 2
    is_["clasp"] = (d < 0.135) & (np.abs(np.gradient(smooth(d[:, None], 0.15, fps)[:, 0])) * fps < 0.22) & (m[:, 2] > 0.06) & (m[:, 1] < 0.42) & (np.abs(m[:, 0]) < 0.16)
    o = []
    for k, x in is_.items():
        x = uniform_filter1d(x.astype(float), max(3, int(fps * 0.3))) > 0.5
        e = np.flatnonzero(np.diff(np.concatenate([[0], x.astype(int), [0]])))
        for a, b in zip(e[::2], e[1::2]):
            if (b - a) / fps >= (0.6 if k != "clasp" else 0.7):
                o.append([k, round(float(a) / fps, 2), round(float(b) / fps, 2)])
    return o


def straight_feet(c, keep=0.45):
    """The markers on a shoe roll with it, so a foot in the air seems to turn out more than it does. A foot that swings turns
    out little more than it does on the ground: of what is beyond that only a part stays."""
    r, fps, n = c["r"].copy(), c["fps"], len(c["r"])
    con = c["con"].reshape(n, 2) > 0
    for k, S in enumerate(("Left", "Right")):
        j, up = IX[S + "Foot"], IX[S + "LowerLeg"]
        g, _ = M.fk(r, c["pos"])
        d = qmul(g[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        yaw = 2 * np.arctan2(d[:, 1], d[:, 3])
        yaw = (yaw + np.pi) % (2 * np.pi) - np.pi
        stand = np.angle(np.exp(1j * yaw[con[:, k]]).mean())
        off = (yaw - stand + np.pi) % (2 * np.pi) - np.pi
        w = smooth(np.where(con[:, k], 0.0, 1.0)[:, None], 0.1, fps)[:, 0] if not c.get("loop") else ring_smooth(np.where(con[:, k], 0.0, 1.0), 0.1 * fps)
        w = np.where(con[:, k], np.clip(w - 0.25, 0, 1), w)
        a = -off * (1 - keep) * w
        q = np.stack([0 * a, np.sin(a / 2), 0 * a, np.cos(a / 2)], 1)
        r[:, j] = qmul(qinv(g[:, up]), qmul(q, g[:, j]))
    return smooth_signs(r)


def ring_smooth(x, n):
    """x of a loop whose last frame is its first, averaged over n frames."""
    from scipy.ndimage import gaussian_filter1d
    y = gaussian_filter1d(x[:-1].astype(float), n / 2.5, axis=0, mode="wrap")
    return np.concatenate([y, y[:1]])


def even(c, cycles=1, keep=0.3):
    """A single recorded cycle of running keeps what was chance in its two steps for ever, and somebody seems to limp. The way
    of the hips up and down is made nearly the same on both sides."""
    pos = c["pos"].copy()
    n = len(pos) - 1
    y = pos[:-1, 1]
    half = n / cycles / 2
    i = (np.arange(n) + half) % n
    a = i.astype(int)
    other = y[a] + (y[(a + 1) % n] - y[a]) * (i - a)
    y = y - (y - other) / 2 * (1 - keep)
    pos[:, 1] = np.append(y, y[0])
    return pos


def condense(c, odd=(), pause=0.8, over=0.6, name=""):
    """Somebody who acts out a talk without words lets the arms hang for seconds between two gestures; who really talks goes on
    after about one. What is too long is cut out while the hands hang, and so is what does not suit a talk (odd: [[from, to]]
    seconds). A cut is only made where both feet stand on the same places before and after, and it is faded over."""
    fps, r, pos, ank, con = c["fps"], smooth_signs(c["r"]), c["pos"].copy(), c["ank"].copy(), c["con"].copy()
    n, K = len(r), int(over * fps)
    flag = np.zeros(n)
    for p, q in odd:
        flag[int(p * fps):int(q * fps)] = 1
    G, X = M.fk(r, pos)
    hand = np.stack([X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]] for S in ("Left", "Right")], 1)
    v = np.linalg.norm(np.gradient(smooth(hand, 0.2, fps), axis=0), axis=2).max(1) * fps
    low = (hand[..., 1].max(1) < -0.195) & (v < 0.5)
    runs, a = [], None
    for i in range(n + 1):
        if i < n and low[i]:
            a = i if a is None else a
        elif a is not None:
            if i - a > 0.25 * fps:
                runs.append((a, i))
            a = None
    stands = con.reshape(n, 2) > 0
    todo = []
    for a, b in runs:
        if b - a > (pause + 0.35) * fps and a > 0.8 * fps and b < n - 0.8 * fps:
            todo.append((a, b, a, b))
    for p, q in odd:
        before, after = [x for x in runs if x[0] < p * fps], [x for x in runs if x[1] > q * fps]
        if before and after:
            todo.append((before[-1][0], min(before[-1][1], int(p * fps) + 4), max(after[0][0], int(q * fps) - 4), after[0][1]))
        else:
            print("   nowhere to cut", name, p, q)
    todo.sort()
    share = np.array([2.0 if b in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head") else 1.0 if "Arm" in b or b.endswith(("Hand", "Shoulder", "Leg")) else 0.1 for b in BONES])
    cuts = []
    for a0, a1, b0, b1 in todo:
        best = (1e9,)
        same = (a0, a1) == (b0, b1)
        for i in range(a0 + 2, max(min(a1 - K, a0 + (int(0.45 * fps) if same else 999)), a0 + 3), 2):
            if not same and i + K > a1 + 6:
                break
            for j in range(max(b0, i + K, b1 - K - int(0.45 * fps) if same else 0), max(b1 - K + 3, b0 + 1), 2):
                if j + K >= n or not (stands[i:i + K + 1].all() and stands[j:j + K + 1].all()):
                    continue
                e = ank[i, 0] - ank[i, 1], ank[j, 0] - ank[j, 1]
                turn = np.arctan2(e[0][0], e[0][2]) - np.arctan2(e[1][0], e[1][2])
                turn = (turn + np.pi) % (2 * np.pi) - np.pi
                off = abs(np.hypot(e[0][0], e[0][2]) - np.hypot(e[1][0], e[1][2]))
                q = quat(np.array([[0, turn, 0]]))
                foot = max(np.degrees(2 * np.arccos(min(1.0, abs((qmul(q, G[j:j + 1, IX[S + "Foot"]]) * G[i, IX[S + "Foot"]]).sum())))) for S in ("Left", "Right"))
                if off > 0.02 or foot > 7.0:
                    continue
                d = np.degrees(2 * np.arccos(np.clip(np.abs((r[i, 1:] * r[j, 1:]).sum(1)), 0, 1)))
                cost = (d * share[1:]).sum() / share[1:].sum() + off * 150 + foot * 0.5
                if cost < best[0]:
                    best = (cost, i, j, turn)
        if best[0] < (9.0 if same else 14.0):
            cuts.append(best)
        elif not same:
            print("   feet or bearing do not fit", name, round(b0 / fps, 1), best[0])
    # one after the other, from the end, so that the numbers in front stay true
    ends = n
    for cost, i, j, turn in sorted(cuts, key=lambda q: -q[1]):
        if j + K >= ends:
            continue
        ends = i
        q = quat(np.array([[0, turn, 0]]))
        mid0, mid1 = (ank[i, 0] + ank[i, 1]) / 2, (ank[j, 0] + ank[j, 1]) / 2
        put = lambda x: qrot(np.broadcast_to(q, x.shape[:-1] + (4,)), x - mid1 * [1, 0, 1]) + mid0 * [1, 0, 1]
        r2, pos2, ank2 = r[j:].copy(), put(pos[j:]), put(ank[j:])
        r2[:, 0] = qmul(np.broadcast_to(q, (len(r2), 4)), r2[:, 0])
        w = np.arange(K) / K
        w = (w * w * (3 - 2 * w))
        s = np.sign((r[i:i + K] * r2[:K]).sum(2, keepdims=True) + 1e-12)
        r = np.concatenate([r[:i], slerp(r[i:i + K], r2[:K] * s, np.broadcast_to(w[:, None, None], (K, r.shape[1], 1))), r2[K:]])
        pos = np.concatenate([pos[:i], pos[i:i + K] * (1 - w[:, None]) + pos2[:K] * w[:, None], pos2[K:]])
        ank = np.concatenate([ank[:i], ank[i:i + K] * (1 - w[:, None, None]) + ank2[:K] * w[:, None, None], ank2[K:]])
        con = np.concatenate([con[:i], np.minimum(con[i:i + K], con[j:j + K]), con[j + K:]])
        flag = np.concatenate([flag[:i], np.minimum(flag[i:i + K], flag[j:j + K]), flag[j + K:]])
    print("   %s: %.1f -> %.1f s, %d cuts" % (name, n / fps, len(r) / fps, len(cuts)))
    return dict(c, r=smooth_signs(r), pos=pos, ank=ank, con=con, odd=flag)


def words(name, a=0.0):
    """Times in which someone speaks, pauses below a third of a second left out -> [[from, to]]"""
    import re
    t = open(BEAT + name + ".TextGrid", encoding="utf8", errors="replace").read()
    t = t.split('name = "words"')[1].split("item [2]")[0]
    o = []
    for x, y, w in re.findall(r"xmin = ([\d.]+)\s+xmax = ([\d.]+)\s+text = \"([^\"]*)\"", t):
        x, y = float(x) - a, float(y) - a
        if not w.strip() or y < 0:
            continue
        if o and x - o[-1][1] < 0.33:
            o[-1][1] = round(y, 2)
        else:
            o.append([round(max(x, 0), 2), round(y, 2)])
    return o


def girdle(arm, m):
    """How the shoulder goes along with the arm: the same formula as `girdle` in motion.gd. arm: direction seen from the
    chest, m: 1 left, -1 right -> degrees up, degrees to the front."""
    high = arm[:, 1] + 1.0
    return 14.0 * (high - 0.3), 12.0 * arm[:, 2] - 6.0 * (high - 0.3)


# Sources of which only a few motions come at a time: their shoulders were measured once, degrees up and to the front
# (at rest, per height of the arm, per way of the arm to the front). Kimodo: the eight examples of its makers.
SHOULDERS = {"Kimodo": np.array([[-1.5, 17.5, 5.8], [0.4, 0.5, 16.7]])}


def own_shoulders(out, known=SHOULDERS):
    """Takes out of every recording what the shoulder does because of the arm, and keeps what somebody does with it beyond
    that (a shrug, a hunch). The skeletons of the sources differ: some hold the collar bone still, some let it hang low,
    some lift it twice as far. The program adds the measured rhythm to every pose, whatever arm and body it is."""
    group = lambda c: next((s for s in ("BEAT", "Rocketbox", "ACCAD", "Quaternius", "Kimodo") if s in c["src"]), "still")
    seen = {}
    for k, c in out.items():
        G = M.fk(c["r"], np.zeros((len(c["r"]), 3)))[0]
        ch = G[:, IX["UpperChest"]]
        for S, m in (("Left", 1.0), ("Right", -1.0)):
            j, u = IX[S + "Shoulder"], IX[S + "UpperArm"]
            own = qmul(c["r"][:, j], np.broadcast_to(qinv(REST[j]), (len(ch), 4)))      # seen from the chest
            to = qrot(own, np.broadcast_to(E_(m, 0, 0), (len(ch), 3)))
            arm = qrot(qmul(qinv(ch), G[:, u]), np.broadcast_to(E_(0, 1, 0), (len(ch), 3)))
            up, front = np.degrees(np.arcsin(np.clip(to[:, 1], -1, 1))), np.degrees(np.arctan2(to[:, 2], m * to[:, 0]))
            seen[k, S] = (arm, up, front, G[:, u], ch, m)
    fits = {}
    for g in set(map(group, out.values())):
        if g in known:
            fits[g] = known[g]
            continue
        l = [v for (k, S), v in seen.items() if group(out[k]) == g]
        arm, up, front = (np.concatenate([v[i] for v in l]) for i in range(3))
        if g == "still":
            fits[g] = np.array([[np.median(up), 0, 0], [np.median(front), 0, 0]])
            continue
        b = np.clip(((arm[:, 1] + 1) * 6).astype(int), 0, 11)
        w = 1 / np.sqrt(np.bincount(b, minlength=12)[b])[:, None]
        A = np.stack([np.ones(len(arm)), arm[:, 1] + 1, arm[:, 2]], 1)
        fits[g] = np.stack([np.linalg.lstsq(A * w, y[:, None] * w, rcond=None)[0][:, 0] for y in (up, front)])
        print("  shoulders of %s: up %.1f + %.1f high %+.1f front, to the front %.1f %+.1f high %+.1f front" % (g, *fits[g].ravel()))
    left = []
    for k, c in out.items():
        r = c["r"].copy()
        for S in ("Left", "Right"):
            arm, up, front, gu, ch, m = seen[k, S]
            j, u = IX[S + "Shoulder"], IX[S + "UpperArm"]
            e = []
            for y, f in zip((up, front), fits[group(c)]):
                d = y - f[0] - f[1] * (arm[:, 1] + 1) - f[2] * arm[:, 2]
                mid = np.median(d)
                d = d - mid + 2.0 * np.tanh(mid / 2.0)
                e.append(9.0 * np.tanh(d / 9.0))
            left.append(np.abs(e[0]))
            q = qmul(quat(np.stack([0 * e[1], np.radians(-e[1] * m), 0 * e[1]], 1)), quat(np.stack([0 * e[0], 0 * e[0], np.radians(e[0] * m)], 1)))
            r[:, j] = qmul(q, np.broadcast_to(REST[j], (len(ch), 4)))
            r[:, u] = qmul(qinv(qmul(ch, r[:, j])), gu)
        c["r"] = smooth_signs(r)
    print("  shoulders by themselves: %.1f degrees on average, a hundredth above %.1f" % (np.concatenate(left).mean(), np.quantile(np.concatenate(left), 0.99)))
    return out


def _hinged(gu, u, f, sure, jl, prior, fps, loop):
    """Rolls the upper bone about itself until the lower one bends about the hinge and nowhere else.
    gu: turns of the upper bone, u, f: directions of both bones, sure: 0..1 how well the bend shows the hinge."""
    n = len(gu)
    a0 = qrot(qmul(gu, np.broadcast_to(REST[jl], (n, 4))), np.broadcast_to(E_(1, 0, 0), (n, 3)))
    h = np.cross(u, f)
    h /= np.maximum(np.linalg.norm(h, axis=1, keepdims=True), 1e-9)
    phi = np.arctan2((np.cross(a0, h) * u).sum(1), (a0 * h).sum(1))
    # a straight limb shows no hinge: there it stays as it is shortly before and after
    wide = smooth_c(sure * np.exp(1j * phi), 0.5, fps, loop) + 0.02 * np.exp(1j * prior)
    z = sure * np.exp(1j * phi) + (1 - sure) * 0.3 * wide / np.maximum(np.abs(wide), 1e-9)
    z = smooth_c(z, 0.08, fps, loop)
    phi = np.angle(z)
    gu = qmul(quat(u * phi[:, None]), gu)
    # the lower bone: hinge first, what is missing to its direction (hardly anything) after it
    base = qmul(gu, np.broadcast_to(REST[jl], (n, 4)))
    beta = np.arccos(np.clip((u * f).sum(1), -1, 1))
    gl = qmul(base, quat(np.stack([beta, 0 * beta, 0 * beta], 1)))
    now = qrot(gl, np.broadcast_to(E_(0, 1, 0), (n, 3)))
    return gu, qmul(arc(now, f), gl)


def arc(a, b):
    """Shortest turn from one direction to another."""
    q = np.concatenate([np.cross(a, b), 1 + (a * b).sum(1, keepdims=True)], 1)
    return q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)


def smooth_c(z, s, fps, loop):
    from scipy.ndimage import gaussian_filter1d
    m = "wrap" if loop else "nearest"
    return gaussian_filter1d(z.real, s * fps, mode=m) + 1j * gaussian_filter1d(z.imag, s * fps, mode=m)


def soft_stop(x, lo, hi):
    """Nothing happens up to 0.8 of the range, beyond it the joint gives way less and less."""
    o = x.copy()
    for s, m in ((1, hi), (-1, -lo)):
        over = s * x - 0.8 * m
        o = np.where(over > 0, s * (0.8 * m + 0.25 * m * np.tanh(np.maximum(over, 0) / (0.45 * m))), o)
    return o


def human_joints(c, name=""):
    """Joints of recordings bend where marks and other skeletons put them. Here every joint gets back what it can do:
    elbow and knee are hinges, the turn of the hand comes from the forearm, the kneecap looks where the foot points
    (feet stand 7 degrees further out), the trunk turns in the chest and hardly in the loins, wrists have an end.
    Places of elbows, wrists and ankles and the turns of chest, hands and feet stay as recorded."""
    r, n, fps, loop = c["r"].copy(), len(c["r"]), c.get("fps", 30), bool(c["loop"])
    ident = lambda b: np.broadcast_to(qinv(GREST[IX[b]]), (n, 4))
    # --- trunk
    G = M.fk(r, np.zeros((n, 3)))[0]
    keep = {b: G[:, IX[b]].copy() for b in ("UpperChest", "LeftShoulder", "RightShoulder", "Neck")}
    tri = ("Spine", "Chest", "UpperChest")
    v = np.stack([rv(qmul(np.broadcast_to(qinv(REST[IX[b]]), (n, 4)), r[:, IX[b]])) for b in tri], 1)      # frames x bones x (bend, turn, aside)
    still = np.median(v[..., 0], 0)
    move = v[..., 0] - still
    v[..., 0] = still + move.sum(1, keepdims=True) * [0.50, 0.33, 0.17]
    v[..., 1] = v[..., 1].sum(1, keepdims=True) * [0.12, 0.46, 0.42]
    v[..., 2] = v[..., 2].sum(1, keepdims=True) * [0.42, 0.38, 0.20]
    g = G[:, 0]
    for k, b in enumerate(tri[:2]):
        j = IX[b]
        r[:, j] = qmul(np.broadcast_to(REST[j], (n, 4)), quat(v[:, k]))
        g = qmul(g, r[:, j])
    r[:, IX["UpperChest"]] = qmul(qinv(g), keep["UpperChest"])
    # --- arms
    G, X = M.fk(r, np.zeros((n, 3)))
    unit_ = lambda q: q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        ju, jl, jh = (IX[S + b] for b in ("UpperArm", "LowerArm", "Hand"))
        u, f = unit_(X[:, jl] - X[:, ju]), unit_(X[:, jh] - X[:, jl])
        beta = np.degrees(np.arccos(np.clip((u * f).sum(1), -1, 1)))
        t = np.clip((beta - 7) / 20, 0, 1)
        gu, gl = _hinged(G[:, ju], u, f, t * t * (3 - 2 * t), jl, 0.0, fps, loop)
        r[:, ju] = qmul(qinv(G[:, PAR[ju]]), gu)
        r[:, jl] = qmul(qinv(gu), gl)
        h = qmul(np.broadcast_to(qinv(REST[jh]), (n, 4)), qmul(qinv(gl), G[:, jh]))
        w = h[:, 3:] * 1.0
        tw = np.stack([0 * h[:, 1], h[:, 1], 0 * h[:, 1], h[:, 3]], 1)
        tw /= np.maximum(np.linalg.norm(tw, axis=1, keepdims=True), 1e-9)
        tw *= np.where(tw[:, 3:] < 0, -1, 1)
        sw = np.degrees(rv(qmul(h, qinv(tw))))
        turn = np.degrees(np.unwrap(2 * np.arctan2(tw[:, 1], tw[:, 3])))
        turn -= 360 * np.round(np.median(turn) / 360)
        sw[:, 0] = soft_stop(sw[:, 0], -62, 62)
        sw[:, 2] = m * soft_stop(sw[:, 2] * m, -34, 24)
        turn = m * soft_stop(turn * m, -92, 88)
        r[:, jh] = qmul(np.broadcast_to(REST[jh], (n, 4)), qmul(quat(np.radians(sw)), quat(np.radians(np.stack([0 * turn, turn, 0 * turn], 1)))))
    # --- legs
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        ju, jl, jf = (IX[S + b] for b in ("UpperLeg", "LowerLeg", "Foot"))
        hip, knee, ank = X[:, ju], X[:, jl], X[:, jf]
        ax = unit_(ank - hip)
        flat = lambda q: unit_(q - ax * (q * ax).sum(1, keepdims=True))
        u, f = unit_(knee - hip), unit_(ank - knee)
        beta = np.degrees(np.arccos(np.clip((u * f).sum(1), -1, 1)))
        step = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
        about = lambda v, d: qrot(quat(ax * np.radians(d)[:, None]), v)
        side = lambda a, b: np.degrees(np.arctan2((np.cross(a, b) * ax).sum(1), (a * b).sum(1)))      # the axis points down: plus is outwards on the right
        # where the kneecap should look: with the foot, a little further in; a hanging or pointed foot does not tell, there the thigh does
        toe = qrot(qmul(G[:, jf], ident(S + "Foot")), np.broadcast_to(E_(0, 0, 1), (n, 3)))
        tells = step(np.abs(ax[:, 1]), 0.35, 0.65) * step(np.linalg.norm(np.cross(ax, toe), axis=1), 0.45, 0.75)
        own = flat(np.cross(u, qrot(qmul(G[:, ju], np.broadcast_to(REST[jl], (n, 4))), np.broadcast_to(E_(1, 0, 0), (n, 3)))))
        ref = flat(tells[:, None] * about(flat(toe), np.full(n, 7.0 * m)) + (1 - tells[:, None]) * own)
        look = flat(knee - hip)
        d = side(ref, look)
        # a knee that is behind the line from hip to ankle was bent the wrong way: it becomes straight
        way = beta * np.clip(np.cos(np.radians(d)) / 0.5, -1, 1)
        beta = np.maximum(way, 2.5) + 1.5 * np.exp(-np.abs(way - 2.5) / 1.5)
        sure = step(beta, 3.5, 15)
        free = 6 + 16 * step(beta, 14, 54)      # degrees: the more it bends, the more the knee itself says
        go = sure * (tells * free * np.tanh(d / free) + (1 - tells) * d)
        look = about(ref, go)
        look = flat(np.stack([smooth_c(look[:, k] + 0j, 0.10, fps, loop).real for k in range(3)], 1))
        la, lb = np.linalg.norm(OFF[jl]), np.linalg.norm(OFF[jf])
        be = np.radians(beta)
        al = np.arctan2(lb * np.sin(be), la + lb * np.cos(be))
        cs = lambda x: (np.cos(x)[:, None], np.sin(x)[:, None])
        (c1, s1), (c2, s2) = cs(al), cs(be - al)
        u, f = c1 * ax + s1 * look, c2 * ax - s2 * look
        gu = qmul(arc(unit_(knee - hip), u), G[:, ju])
        a0 = qrot(qmul(gu, np.broadcast_to(REST[jl], (n, 4))), np.broadcast_to(E_(1, 0, 0), (n, 3)))
        h = unit_(np.cross(-ax, look))      # knee forward, leg down: the hinge points to the left of the person
        phi = np.arctan2((np.cross(a0, h) * u).sum(1), (a0 * h).sum(1))
        gu = qmul(quat(u * phi[:, None]), gu)
        gl = qmul(qmul(gu, np.broadcast_to(REST[jl], (n, 4))), quat(np.stack([be, 0 * be, 0 * be], 1)))
        gl = qmul(arc(qrot(gl, np.broadcast_to(E_(0, 1, 0), (n, 3))), f), gl)
        r[:, ju] = qmul(qinv(G[:, PAR[ju]]), gu)
        r[:, jl] = qmul(qinv(gu), gl)
        r[:, jf] = qmul(qinv(gl), G[:, jf])
    return dict(c, r=smooth_signs(r))


def mass(X):
    """Centre of gravity of a body from its joints (shares of the segments after de Leva 1996), middle of hips and of shoulders."""
    p = lambda b: X[:, IX[b]]
    hip, sho = (p("LeftUpperLeg") + p("RightUpperLeg")) / 2, (p("LeftUpperArm") + p("RightUpperArm")) / 2
    c = 0.435 * (hip + 0.55 * (sho - hip)) + 0.069 * (p("Head") + 0.5 * (p("Head") - p("Neck")))
    for S in ("Left", "Right"):
        c = c + 0.027 * (p(S + "UpperArm") * 0.42 + p(S + "LowerArm") * 0.58) + 0.016 * (p(S + "LowerArm") * 0.54 + p(S + "Hand") * 0.46) + 0.006 * p(S + "Hand")
        c = c + 0.1416 * (p(S + "UpperLeg") * 0.59 + p(S + "LowerLeg") * 0.41) + 0.0433 * (p(S + "LowerLeg") * 0.56 + p(S + "Foot") * 0.44) + 0.0137 * (p(S + "Foot") * 0.6 + p(S + "Toes") * 0.4)
    return c / (0.504 + 2 * 0.2482), hip, sho


def legs_to(r, pos, ank, upright=True):
    """Turns thighs and shanks so that the ankles are where they should be; knees keep looking where they look, feet keep their turn.
    upright: they look to the front of the pelvis. Not for somebody on the knees with the trunk far down, there the hinge tells."""
    r, n = r.copy(), len(r)
    unit_ = lambda q: q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9)
    G, X = M.fk(r, pos)
    for s, S in enumerate(("Left", "Right")):
        ju, jl, jf = (IX[S + b] for b in ("UpperLeg", "LowerLeg", "Foot"))
        la, lb = np.linalg.norm(OFF[jl]), np.linalg.norm(OFF[jf])
        hip, knee = X[:, ju], X[:, jl]
        d = ank[:, s] - hip
        l = np.clip(np.linalg.norm(d, axis=1), 0.2, (la + lb) * 0.9998)
        ax = unit_(d)
        hinge = qrot(qmul(G[:, ju], np.broadcast_to(REST[jl], (n, 4))), np.broadcast_to(E_(1, 0, 0), (n, 3)))
        look = np.cross(hinge, ax)
        look = unit_(look - ax * (look * ax).sum(1, keepdims=True))
        if upright:
            look *= np.where((look * qrot(G[:, 0], np.broadcast_to(E_(0, 0, 1), (n, 3)))).sum(1, keepdims=True) < -0.5, -1, 1)
        else:
            look = -look
        ca = np.clip((la * la + l * l - lb * lb) / (2 * la * l), -1, 1)
        to = hip + ax * (la * ca)[:, None] + look * (la * np.sqrt(1 - ca * ca))[:, None]
        gu = qmul(arc(unit_(knee - hip), unit_(to - hip)), G[:, ju])
        gl = qmul(gu, np.broadcast_to(r[:, jl], (n, 4)))
        gl = qmul(arc(qrot(gl, np.broadcast_to(E_(0, 1, 0), (n, 3))), unit_(hip + ax * l[:, None] - to)), gl)
        r[:, ju] = qmul(qinv(G[:, PAR[ju]]), gu)
        r[:, jl] = qmul(qinv(gu), gl)
        r[:, jf] = qmul(qinv(gl), G[:, jf])
    return r


def toes_down(c, name=""):
    """Nobody who waits stands on the heels with the toes in the air for long: it looks as if the foot carried nothing. The heel
    stays where it is, the toes come down; for landing and lifting off it stays as recorded."""
    r, ank, fps = c["r"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(r)
    G, _ = M.fk(r, c["pos"])
    axis = lambda *v: np.broadcast_to(E_(*v), (n, 3))
    long_ = 0.0
    for s, S in enumerate(("Left", "Right")):
        j = IX[S + "Foot"]
        sole = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        f = qrot(sole, axis(0, 0, 1))
        up = np.arctan2(f[:, 1], np.linalg.norm(f[:, [0, 2]], axis=1))
        on = (c["con"][:, s] > 0) & (up > np.radians(5.0))
        i = 0
        while i < n:      # what is over within a third of a second is a step
            e = i
            while e < n and on[e] == on[i]:
                e += 1
            if on[i] and (e - i) / fps < 0.30:
                on[i:e] = False
            elif on[i]:
                long_ = max(long_, (e - i) / fps)
            i = e
        if not on.any():
            continue
        w = np.clip(smooth(on.astype(float)[:, None], 0.12, fps)[:, 0], 0, 1)
        less = w * np.maximum(up - np.radians(3.0) * np.tanh(up / np.radians(3.0)), 0)
        new = qmul(sole, quat(np.stack([less, 0 * less, 0 * less], 1)))
        heel, ball = axis(0, -0.066, -0.055), axis(0, -0.066, 0.143)
        low = lambda q: np.minimum(qrot(q, heel)[:, 1], qrot(q, ball)[:, 1])
        ank[:, s] += (qrot(sole, heel) - qrot(new, heel)) * [1, 0, 1]
        ank[:, s, 1] += low(sole) - low(new)
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(new, np.broadcast_to(GREST[j], (n, 4))))
    if long_ == 0.0:
        return c
    print("  %-18s toes down: they were in the air for up to %.1f s" % (name, long_))
    r = smooth_signs(r)
    return dict(c, r=smooth_signs(legs_to(r, c["pos"], ank)), ank=ank)


def soles_down(c, name=""):
    """A foot that stands lies flat from side to side. In some recordings of talks the sensor of a foot had slipped: there it stood
    on its edge or lay on its side. The heel may be up, that is how a free leg rests."""
    r, ank, fps = c["r"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(r)
    G, _ = M.fk(r, c["pos"])
    axis = lambda *v: np.broadcast_to(E_(*v), (n, 3))
    worst = []
    for s, S in enumerate(("Left", "Right")):
        j = IX[S + "Foot"]
        sole = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        x, up = qrot(sole, axis(1, 0, 0)), qrot(sole, axis(0, 1, 0))
        roll = np.arctan2(x[:, 1], up[:, 1])
        on = c["con"][:, s] > 0
        w = np.clip(smooth(on.astype(float)[:, None], 0.08, fps)[:, 0], 0, 1)
        may = lambda deg: np.radians(deg) * np.tanh(roll / np.radians(deg))
        q = quat(np.stack([0 * roll, 0 * roll, w * may(2.0) + (1 - w) * may(14.0) - roll], 1))
        new = qmul(sole, q)
        worst.append(np.degrees(np.abs(roll[on]).max()) if on.any() else 0.0)
        ball = axis(0, -0.066, 0.143)
        ank[:, s] += (qrot(sole, ball) - qrot(new, ball)) * [1, 0, 1]
        low = np.minimum(qrot(new, ball)[:, 1], qrot(new, axis(0, -0.066, -0.055))[:, 1]) + ank[:, s, 1]
        far = np.clip((np.abs(roll) - np.radians(2)) / np.radians(4), 0, 1)      # it is as high as it was where nothing is wrong
        ank[:, s, 1] -= low * w * smooth(far[:, None], 0.08, fps)[:, 0]
        r[:, j] = qmul(qinv(G[:, PAR[j]]), qmul(new, np.broadcast_to(GREST[j], (n, 4))))
    if max(worst) < 3.0:
        return c
    print("  %-18s soles down: they stood up to %.0f and %.0f degrees on their edge" % (name, *worst))
    r = smooth_signs(r)
    return dict(c, r=smooth_signs(legs_to(r, c["pos"], ank)), ank=ank)


def lift_feet(c, name=""):
    """Whoever shifts a foot while talking or waiting lifts it, by one to three centimetres. In the recordings half of these small
    steps slid over the ground. Higher in the middle of the way, and the foot goes on only when it is up."""
    r, ank, fps = c["r"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(r)
    con = c["con"].reshape(n, 2) > 0
    if con.all(1).mean() < 0.45 or c["loop"] and np.linalg.norm(c["vel"]) > 0.2:
        return c
    G, _ = M.fk(r, c["pos"])
    axis = lambda *v: np.broadcast_to(E_(*v), (n, 3))
    done = 0
    for s, S in enumerate(("Left", "Right")):
        j = IX[S + "Foot"]
        sole = qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4)))
        ball = qrot(sole, axis(0, -0.066, 0.143)) + ank[:, s]
        low = np.minimum(ball[:, 1], (qrot(sole, axis(0, -0.066, -0.055)) + ank[:, s])[:, 1])
        e = np.flatnonzero(np.diff(np.concatenate([[0], (~con[:, s]).astype(int), [0]])))
        for a, b in zip(e[::2], e[1::2]):
            a, b = max(a - 1, 0), min(b, n - 1)
            way = ball[b] - ball[a]
            far = np.linalg.norm(way * [1, 0, 1])
            if a == 0 or b == n - 1 or b - a < 3 or far < 0.015:
                continue
            u = np.arange(b - a + 1) / (b - a)
            soft = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
            edge = min(0.10 * fps / (b - a), 0.45)
            up = min(0.012 + 0.12 * far, 0.030) * soft(np.minimum(u, 1 - u) / max(edge, 0.3))
            lift = np.maximum(up - np.maximum(low[a:b + 1], 0), 0)
            if lift.max() < 0.004:
                continue
            # the way over the ground: not before it is up, and there before it is down
            go = soft((u - 0.5 * edge) / (1 - edge))[:, None]
            much = min(lift.max() / 0.008, 1.0)
            on = ball[a] + way * go - ball[a:b + 1]
            ank[a:b + 1, s] += on * [much, 0, much]
            ank[a:b + 1, s, 1] += lift
            done += 1
    if not done:
        return c
    print("  %-18s lifts the feet in %d steps" % (name, done))
    return dict(c, r=M.smooth_signs(legs_to(r, c["pos"], ank)), ank=ank)


def balance(c, name=""):
    """Someone standing keeps the centre of gravity 4 to 5 cm in front of the ankles and stands on an almost straight leg.
    The recordings were put on this skeleton from others: some stood on their heels, others over their toes, most in their knees.
    The pelvis goes to where the body is in balance, feet closer together where they stood wide, a bent back rises half the way."""
    r, pos, ank, fps = c["r"].copy(), c["pos"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(r)
    on = (c["con"] > 0).all(1)
    if on.mean() < 0.45 or c["loop"] and np.linalg.norm(c["vel"]) > 0.2:
        return c
    flat = lambda v: v * [1, 0, 1]
    # --- the back: what leans for long rises, from the loins up; the head keeps its turn, the arms hang on as they hung
    G, X = M.fk(r, pos)
    front = lambda b: qrot(qmul(G[:, IX[b]], np.broadcast_to(qinv(GREST[IX[b]]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
    f = smooth(flat(front("Hips")), 0.5, fps)
    f /= np.linalg.norm(f, axis=1, keepdims=True)
    _, hip, sho = mass(X)
    v = sho - hip
    lean = np.degrees(np.arctan2((v * f).sum(1), v[:, 1]))
    slow = smooth(lean[:, None], 0.8, fps)[:, 0]
    less = np.maximum(slow - 5.0, 0) * 0.55      # 3 degrees are upright on this skeleton
    axis = np.cross(np.broadcast_to(E_(0, 1, 0), (n, 3)), f)
    if less.max() > 0.5:
        keep = {b: G[:, IX[b]].copy() for b in ("Neck", "Head", "LeftUpperArm", "RightUpperArm")}
        g = G.copy()
        for k, b in ((0.45, "Spine"), (0.8, "Chest"), (1.0, "UpperChest")):
            g[:, IX[b]] = qmul(quat(-axis * np.radians(less * k)[:, None]), G[:, IX[b]])
        for b in ("LeftShoulder", "RightShoulder"):
            g[:, IX[b]] = qmul(quat(-axis * np.radians(less)[:, None]), G[:, IX[b]])
        neck = quat(-axis * np.radians(less * 0.5)[:, None])
        g[:, IX["Neck"]] = qmul(neck, keep["Neck"])
        for b in ("Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder", "Neck", "Head", "LeftUpperArm", "RightUpperArm"):
            j = IX[b]
            r[:, j] = qmul(qinv(g[:, PAR[j]]), g[:, j])
    # --- the feet: no wider than people stand, no lunge from one step to the next
    toes = sum(qrot(qmul(G[:, IX[S + "Foot"]], np.broadcast_to(qinv(GREST[IX[S + "Foot"]]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3))) for S in ("Left", "Right"))
    toes = flat(toes)
    toes /= np.maximum(np.linalg.norm(toes, axis=1, keepdims=True), 1e-9)
    wide = np.linalg.norm(flat(ank[:, 0] - ank[:, 1]), axis=1)
    k = [1.0, 1.0]
    if np.linalg.norm(toes.mean(0)) > 0.95:      # looks one way all the time: moved together by the same share always, no foot slides
        ahead = toes.mean(0) / np.linalg.norm(toes.mean(0))
        for i, (a, q, free) in enumerate(((np.cross(E_(0, 1, 0), ahead), 0.5, 0.245), (ahead, 0.96, 0.12))):
            w = np.quantile(np.abs((ank[:, 0] - ank[:, 1]) @ a), q)
            k[i] = min(1.0, (free + 0.35 * max(w - free, 0)) / max(w, 1e-6))
            mid = np.median((ank[:, 0] + ank[:, 1]) / 2 @ a)
            ank -= a * (((ank @ a) - mid) * (1 - k[i]))[..., None]
            pos -= a * (((pos @ a) - mid) * (1 - k[i]))[:, None]
    # --- the pelvis is higher over the leg that carries (22 mm between the joints with all weight on one side, as in the best
    # recordings). In others it was measured askew: then the leg with the weight was bent and the free one straight
    G, X = M.fk(r, pos)
    e = flat(ank[:, 0] - ank[:, 1])
    m = mass(X)[0]
    left = smooth((0.5 + ((m - ank.mean(1)) * e).sum(1) / np.maximum((e ** 2).sum(1), 1e-4))[:, None], 0.35, fps)[:, 0]
    a, b = X[:, IX["LeftUpperLeg"]], X[:, IX["RightUpperLeg"]]
    high = (a - b)[:, 1]
    calm_ = smooth(high[:, None], 0.5, fps)[:, 0]
    # nobody carries the weight on a raised heel for long: a foot that carries lies flat, a free one may rest on its toes
    for s, (S, share) in enumerate((("Left", left), ("Right", 1 - left))):
        j = IX[S + "Foot"]
        q = G[:, j]
        front = qrot(qmul(q, np.broadcast_to(qinv(GREST[j]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
        yaw = np.arctan2(front[:, 0], front[:, 2])
        level = qmul(quat(np.stack([0 * yaw, yaw, 0 * yaw], 1)), np.broadcast_to(GREST[j], (n, 4)))
        x = np.clip((share - 0.30) / 0.25, 0, 1)
        much = 0.92 * x * x * (3 - 2 * x) * np.clip((-front[:, 1] - 0.03) / 0.10, 0, 1)      # only where the heel is up
        much = smooth((much * on)[:, None], 0.15, fps)[:, 0]
        level = level * np.where((q * level).sum(1, keepdims=True) < 0, -1, 1)
        new = q + (level - q) * much[:, None]
        new /= np.linalg.norm(new, axis=1, keepdims=True)
        ball = qrot(np.broadcast_to(qinv(GREST[j]), (n, 4)), np.broadcast_to(E_(0, -0.066, 0.143), (n, 3)))
        ank[:, s] += qrot(q, ball) - qrot(new, ball)
        r[:, j] = qmul(qinv(G[:, PAR[j]]), new)
        G[:, j] = new
    want = 0.022 * np.tanh((left - 0.5) / 0.14) + 0.7 * (high - calm_)
    half = np.linalg.norm(a - b, axis=1)
    tilt = np.arcsin(np.clip(want / half, -0.4, 0.4)) - np.arcsin(np.clip(high / half, -0.6, 0.6))
    tilt = smooth(tilt[:, None], 0.10, fps)[:, 0]
    way = np.cross(a - b, E_(0, 1, 0))
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    g = qmul(quat(way * tilt[:, None]), G[:, 0])
    check = (qrot(quat(way * tilt[:, None]), a - b)[:, 1] - want)
    if np.abs(check).mean() > np.abs(high - want).mean():      # the axis points the other way
        g = qmul(quat(-way * tilt[:, None]), G[:, 0])
    mid = (a + b) / 2 - pos
    r[:, 0] = g
    pos = pos + mid - qrot(qmul(g, qinv(G[:, 0])), mid)
    for S in ("Left", "Right"):
        j = IX[S + "UpperLeg"]
        r[:, j] = qmul(qinv(g), G[:, j])
    j, j2 = IX["Spine"], IX["Chest"]      # the loins take it up, the chest stays as it is
    sp = qmul(quat(way * (tilt * (0.5 if np.abs(check).mean() <= np.abs(high - want).mean() else -0.5))[:, None]), G[:, j])
    r[:, j] = qmul(qinv(g), sp)
    r[:, j2] = qmul(qinv(sp), G[:, j2])
    # --- forwards or backwards until the body is in balance
    first, own = pos.copy(), None
    for _ in range(3):
        X = M.fk(r, pos)[1]
        for s, S in enumerate(("Left", "Right")):      # where the legs will be
            X[:, IX[S + "Foot"]] = ank[:, s]
            X[:, IX[S + "LowerLeg"]] = (X[:, IX[S + "UpperLeg"]] + ank[:, s]) / 2
        m = mass(X)[0]
        load = np.clip(0.5 + ((m - ank.mean(1)) * (ank[:, 0] - ank[:, 1])).sum(1) / np.maximum((flat(ank[:, 0] - ank[:, 1]) ** 2).sum(1), 1e-4), 0.15, 0.85)[:, None]
        t = smooth(toes, 0.5, fps)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        # with one foot in front nobody hangs half way between them: most of the weight is on one leg, the other one rests
        apart_ = np.clip((np.abs(((ank[:, 0] - ank[:, 1]) * t).sum(1)) - 0.04) / 0.08, 0, 1)[:, None]
        own = smooth(load, 0.4, fps) if own is None else own
        one = 0.5 + 0.36 * np.tanh((own - 0.5) * 7.0)
        load = load + (one - own) * smooth(apart_, 0.3, fps)
        under = ank[:, 0] * load + ank[:, 1] * (1 - load)
        d = ((m - under) * t).sum(1)
        dm = np.median(d[on])
        slow = smooth(d[:, None], 0.6, fps)[:, 0]
        goal = 0.045 + 0.030 * np.tanh((slow - dm) / 0.055)
        pos = pos + t * ((goal - slow) / 0.80)[:, None] * [1, 0, 1]
    # --- and up, until the leg that carries is almost straight
    X = M.fk(r, pos)[1]
    top = np.full(n, np.inf)
    for s, S in enumerate(("Left", "Right")):
        la, lb = np.linalg.norm(OFF[IX[S + "LowerLeg"]]), np.linalg.norm(OFF[IX[S + "Foot"]])
        L = np.sqrt(la * la + lb * lb + 2 * la * lb * np.cos(np.radians(3.5)))
        h = X[:, IX[S + "UpperLeg"]] - ank[:, s]
        top = np.minimum(top, np.sqrt(np.maximum(L * L - (h[:, [0, 2]] ** 2).sum(1), 0.2)) - h[:, 1])
    from scipy.ndimage import minimum_filter1d
    need = smooth(minimum_filter1d(top, max(int(0.7 * fps), 3), mode="nearest")[:, None], 0.25, fps)[:, 0]
    pos[:, 1] += np.where(need > 0, need * 0.92, need)
    pos[:, 1] += np.minimum(smooth(np.minimum(top - np.where(need > 0, need * 0.92, need), 0)[:, None], 0.08, fps)[:, 0], 0)
    print("  %-18s in balance: pelvis %+.0f mm to the front, %+.0f mm up, feet x %.2f and %.2f, back up to %.0f degrees straighter, pelvis tilted %+.1f" % (name, 1000 * np.median(((pos - first) * toes).sum(1)), 1000 * np.median(pos[:, 1] - first[:, 1]), k[0], k[1], less.max(), np.degrees(np.median(tilt))))
    return dict(c, r=smooth_signs(legs_to(r, pos, ank)), pos=pos, ank=ank)


def long_push(c, name="", knee=16.0):
    """A runner pushes off with an almost straight leg (15 to 20 degrees at the knee). Where the recording was put on this
    skeleton with bent ones, the pelvis rides higher by the same amount all the time."""
    r, pos, ank, con = c["r"], c["pos"], c["ank"], c["con"] > 0
    X = M.fk(r, pos)[1]
    need = []
    for s, S in enumerate(("Left", "Right")):
        la, lb = np.linalg.norm(OFF[IX[S + "LowerLeg"]]), np.linalg.norm(OFF[IX[S + "Foot"]])
        h = X[:, IX[S + "UpperLeg"]] - ank[:, s]
        L = np.sqrt(la * la + lb * lb + 2 * la * lb * np.cos(np.radians(knee)))
        up = np.sqrt(np.maximum(L * L - (h[:, [0, 2]] ** 2).sum(1), 0.2)) - h[:, 1]
        need.append(up[con[:, s]].min() if con[:, s].any() else 0.0)
    d = float(np.clip(np.mean(need), 0.0, 0.035))
    print("  %-18s pelvis rides %.0f mm higher for the push" % (name, 1000 * d))
    pos = pos + [0, d, 0]
    # the leg comes to its longest softly and folds again softly: the last millimetres are taken off at the foot, which leaves the ground then
    X, ank = M.fk(r, pos)[1], ank.copy()
    for s, S in enumerate(("Left", "Right")):
        L = np.linalg.norm(OFF[IX[S + "LowerLeg"]]) + np.linalg.norm(OFF[IX[S + "Foot"]])
        h = ank[:, s] - X[:, IX[S + "UpperLeg"]]
        l = np.linalg.norm(h, axis=1)
        a, b = 0.970 * L, 0.9955 * L
        l2 = np.where(l > a, a + (b - a) * (1 - np.exp(-np.maximum(l - a, 0) / (b - a))), l)
        ank[:, s] = X[:, IX[S + "UpperLeg"]] + h * (l2 / l)[:, None]
    return dict(c, r=smooth_signs(legs_to(r, pos, ank)), pos=pos, ank=ank)


def ends_in_balance(c, name="", first=True, last=True, fade=1.1):
    """Starts, stops and turns begin and end in the same balance as everybody who stands, so that nothing gives way where they meet.
    A turn takes the way from one end to the other, everything else lets go of it within a second."""
    r, pos, ank, fps = c["r"], c["pos"], c["ank"], c.get("fps", 30)
    n = len(r)
    G, X = M.fk(r, pos)
    f = qrot(qmul(G[:, 0], np.broadcast_to(qinv(GREST[0]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3))) * [1, 0, 1]
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    m, mid, e = mass(X)[0], ank.mean(1), (ank[:, 0] - ank[:, 1]) * [1, 0, 1]
    load = np.clip(0.5 + ((m - mid) * e).sum(1) / np.maximum((e ** 2).sum(1), 1e-4), 0.15, 0.85)[:, None]
    d = ((m - ank[:, 0] * load - ank[:, 1] * (1 - load)) * f).sum(1)
    q = max(n // 12, 3)
    a, b = (float(np.clip((0.050 - x.mean()) / 0.80, -0.065, 0.065)) * y for x, y in ((d[:q], first), (d[-q:], last)))
    t = np.arange(n) / fps
    ease = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    if first and last:
        w = a + (b - a) * ease(t / t[-1])
    else:
        w = a * (1 - ease(t / fade)) + b * ease((t - t[-1] + fade) / fade)
    print("  %-18s balance at the ends: %+.0f and %+.0f mm" % (name, 1000 * a, 1000 * b))
    pos = pos + f * w[:, None]
    # nothing reaches farther than legs are long
    hip = M.fk(r, pos)[1]
    low = np.zeros(n)
    for s, S in enumerate(("Left", "Right")):
        L = (np.linalg.norm(OFF[IX[S + "LowerLeg"]]) + np.linalg.norm(OFF[IX[S + "Foot"]])) * 0.9992
        h = hip[:, IX[S + "UpperLeg"]] - ank[:, s]
        low = np.minimum(low, np.sqrt(np.maximum(L * L - (h[:, [0, 2]] ** 2).sum(1), 0.2)) - h[:, 1])
    from scipy.ndimage import minimum_filter1d
    low = smooth(minimum_filter1d(low, max(int(0.3 * fps), 3), mode="nearest")[:, None], 0.10, fps)[:, 0]
    pos = pos + np.stack([0 * low, low, 0 * low], 1)
    return dict(c, r=smooth_signs(legs_to(r, pos, ank)), pos=pos)


def narrow_turn(c, name="", most=52.0):
    """Someone turning on the spot opens the feet by 50 to 65 degrees, then the second one follows. In some recordings they
    stood at a right angle for most of a second, with both knees out and the pelvis hanging between them. The foot that goes first
    lands less far round, the second one starts to pivot on its ball earlier, and the pelvis comes up over the leg that carries."""
    r, pos, ank, fps = c["r"].copy(), c["pos"].copy(), c["ank"].copy(), c.get("fps", 30)
    n = len(r)
    G, X = M.fk(r, pos)
    yaw = []
    for S in ("Left", "Right"):
        j = IX[S + "Foot"]
        f = qrot(qmul(G[:, j], np.broadcast_to(qinv(GREST[j]), (n, 4))), np.broadcast_to(E_(0, 0, 1), (n, 3)))
        yaw.append(np.unwrap(np.arctan2(f[:, 0], f[:, 2])))
    o = np.degrees(yaw[0] - yaw[1])
    o -= 360 * np.round(np.median(o) / 360)
    more = 10.0 * np.log1p(np.exp((o - most) / 10.0))
    more = smooth(np.maximum(more - 0.6, 0)[:, None], 0.12, fps)[:, 0] * 0.9
    first = 0 if (yaw[0][-1] + yaw[1][-1]) > (yaw[0][0] + yaw[1][0]) else 1      # to the left the left foot goes first
    for s, S in enumerate(("Left", "Right")):
        by = np.radians(more * (0.45 if s == first else 0.55)) * (-1 if s == 0 else 1)
        ju, jl, jf = IX[S + "UpperLeg"], IX[S + "LowerLeg"], IX[S + "Foot"]
        ball = qrot(qmul(G[:, jf], np.broadcast_to(qinv(GREST[jf]), (n, 4))), np.broadcast_to(E_(0, -0.066, 0.143), (n, 3)))
        q = quat(np.stack([0 * by, by, 0 * by], 1))
        new = qmul(q, G[:, jf])
        ank[:, s] += ball - qrot(q, ball)
        ax = X[:, jf] - X[:, ju]
        ax /= np.linalg.norm(ax, axis=1, keepdims=True)
        gu = qmul(quat(-ax * (by * 0.8)[:, None]), G[:, ju])      # the knee goes along with the foot
        r[:, ju] = qmul(qinv(G[:, PAR[ju]]), gu)
        r[:, jf] = qmul(qinv(qmul(gu, r[:, jl])), new)
    # up, until the straighter leg is almost straight
    from scipy.ndimage import minimum_filter1d
    X = M.fk(r, pos)[1]
    top = []
    for s, S in enumerate(("Left", "Right")):
        la, lb = np.linalg.norm(OFF[IX[S + "LowerLeg"]]), np.linalg.norm(OFF[IX[S + "Foot"]])
        L = np.sqrt(la * la + lb * lb + 2 * la * lb * np.cos(np.radians(10.0)))
        h = X[:, IX[S + "UpperLeg"]] - ank[:, s]
        top.append(np.sqrt(np.maximum(L * L - (h[:, [0, 2]] ** 2).sum(1), 0.2)) - h[:, 1])
    top = np.minimum(*top)
    lift = smooth(minimum_filter1d(np.maximum(top, 0) * 0.9, max(int(0.12 * fps), 3), mode="nearest")[:, None], 0.10, fps)[:, 0]
    pos[:, 1] += np.minimum(lift, 0.045)
    print("  %-18s feet open up to %.0f instead of %.0f degrees, pelvis up to %.0f mm higher" % (name, (o - more).max(), o.max(), 1000 * min(lift.max(), 0.045)))
    return dict(c, r=smooth_signs(legs_to(r, pos, ank)), pos=pos, ank=ank)


def no_loiter(c, rest, name=""):
    """A hand that stops in front of the belt with a bent elbow, touching nothing, while the other one speaks: it goes on down and hangs."""
    r, pos, fps, n = c["r"], c["pos"], c.get("fps", 30), len(c["r"])
    count = 0
    for S, T in (("Left", "Right"), ("Right", "Left")):
        G, X = M.fk(r, pos)
        up = _raised(r, pos, S)[0]
        h = X[:, IX[S + "Hand"]] - X[:, IX["Hips"]]
        v = smooth(np.linalg.norm(np.gradient(smooth(X[:, IX[S + "Hand"]] - X[:, IX["UpperChest"]], 0.15, fps), axis=0), axis=1)[:, None] * fps, 0.3, fps)[:, 0]
        near = np.linalg.norm(X[:, IX[S + "Hand"]] - X[:, IX[T + "Hand"]], axis=1) < 0.20
        bad = (up > 0.06) & (h[:, 1] < 0.10) & (v < 0.26) & ~near
        e = np.flatnonzero(np.diff(np.concatenate([[0], bad.astype(int), [0]])))
        for a, b in zip(e[::2], e[1::2]):
            if b - a < 0.7 * fps:
                continue
            # as long as it stays low, whatever small moves it makes there
            while a > 0 and up[a - 1] > 0.03 and h[a - 1, 1] < 0.12 and not near[a - 1]:
                a -= 1
            while b < n and up[b] > 0.03 and h[b, 1] < 0.12 and not near[b]:
                b += 1
            r = let_go(r, pos, fps, S, a / fps - 0.15, b / fps + 0.15, rest, 0.92, 0.6, 0.5)
            count += 1
    if count:
        print("  %-18s %d times a hand no longer stops before the belt" % (name, count))
    return dict(c, r=r)


def no_lurch(c, name="", most=0.18):
    """A trunk that is thrown to the other side within a third of a second while the words are calm ones: it takes its time.
    Slow leaning and everything small stays as it was."""
    r, pos, fps = c["r"].copy(), c["pos"], c.get("fps", 30)
    n = len(r)
    G, X = M.fk(r, pos)
    v = X[:, IX["Head"]] - X[:, IX["Hips"]]
    d = v[:, [0, 2]] / np.maximum(v[:, 1:2], 0.2)
    speed = np.linalg.norm(np.gradient(smooth(d, 0.10, fps), axis=0), axis=1) * fps * v[:, 1].mean()
    from scipy.ndimage import maximum_filter1d
    w = np.clip((maximum_filter1d(speed, int(0.6 * fps)) - most) / 0.12, 0, 1)
    w = smooth(w[:, None], 0.35, fps)
    slow = smooth(d, 1.1, fps)
    more = (slow - d) * w * 0.85
    if np.abs(more).max() < 0.01:
        return c
    ax = np.stack([more[:, 1], 0 * more[:, 0], -more[:, 0]], 1)      # leaning to +z turns about +x, to +x about -z
    N = G.copy()
    for b, k in (("Spine", 0.55), ("Chest", 0.9), ("UpperChest", 1.15), ("Neck", 0.9), ("Head", 0.45)):
        N[:, IX[b]] = qmul(quat(ax * k), G[:, IX[b]])
    for b in ("Spine", "Chest", "UpperChest", "Neck", "Head"):
        j = IX[b]
        r[:, j] = qmul(qinv(N[:, PAR[j]]), N[:, j])
    for S in ("Left", "Right"):      # an arm that hangs keeps hanging
        j, sh = IX[S + "UpperArm"], IX[S + "Shoulder"]
        down = np.clip((-qrot(G[:, j], np.broadcast_to(E_(0, 1, 0), (n, 3)))[:, 1] - 0.6) / 0.35, 0, 1)[:, None]
        was = qmul(N[:, IX["UpperChest"]], qmul(qinv(G[:, IX["UpperChest"]]), G[:, j]))
        r[:, j] = qmul(qinv(qmul(N[:, IX["UpperChest"]], r[:, sh])), slerp(was, G[:, j], down))
    Y = M.fk(r, pos)[1]
    u = Y[:, IX["Head"]] - Y[:, IX["Hips"]]
    q = lambda a: np.quantile(np.linalg.norm(np.gradient(smooth(a[:, [0, 2]], 0.10, fps), axis=0), axis=1) * fps, 0.995)
    print("  %-18s trunk thrown aside in %.0f %% of the time: %.2f instead of %.2f m/s" % (name, 100 * (w > 0.3).mean(), q(u), q(v)))
    return dict(c, r=smooth_signs(r))


def no_lunge(c, name="", shorter=0.06, below=0.004):
    """The first step out of standing is shorter than the next ones, and the pelvis sinks no lower than it does while walking on."""
    r, pos, ank, fps = c["r"].copy(), c["pos"].copy(), c["ank"].copy(), c.get("fps", 30)
    on, n = c["con"] > 0, len(r)
    t = np.arange(n)
    ease = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    off = [int(np.flatnonzero(~on[:, s])[0]) for s in (0, 1)]
    a = int(np.argmin(off))      # goes first
    land = [int(off[s] + np.flatnonzero(on[off[s]:, s])[0]) for s in (0, 1)]
    way = (ank[land[1 - a], 1 - a] - ank[0, 1 - a]) * [1, 0, 1]
    way /= np.linalg.norm(way)
    was = pos[:, 1].min()
    for s in (0, 1):
        ank[:, s] -= way * (shorter * ease((t - off[s]) / (land[s] - off[s])))[:, None]
    pos -= way * (shorter * ease((t - off[a] + 4) / (land[1 - a] - off[a])))[:, None]
    floor = max(pos[land[1 - a]:, 1].min() - below, pos[:10, 1].mean() - 0.040)
    s_ = 0.006
    high = floor + s_ * np.logaddexp(0, (pos[:, 1] - floor) / s_)
    w = 1 - ease((t - land[a] - 6) / 14.0)
    pos[:, 1] += (high - pos[:, 1]) * w
    # the foot left behind rolls over its ball as far as the leg needs
    G, X = M.fk(r, pos)
    for s, S in enumerate(("Left", "Right")):
        jf, ju, jl = IX[S + "Foot"], IX[S + "UpperLeg"], IX[S + "LowerLeg"]
        la, lb = np.linalg.norm(OFF[jl]), np.linalg.norm(OFF[jf])
        L = np.sqrt(la * la + lb * lb + 2 * la * lb * np.cos(np.radians(15.0)))
        rel = qmul(G[:, jf], np.broadcast_to(qinv(GREST[jf]), (n, 4)))
        ball = qrot(rel, np.broadcast_to(E_(0, -0.066, 0.143), (n, 3)))
        side = qrot(rel, np.broadcast_to(E_(1, 0, 0), (n, 3))) * [1, 0, 1]
        side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
        hip, ang = X[:, ju], np.zeros(n)
        behind = ((hip - ank[:, s]) * way).sum(1) > 0.05
        lo, hi = np.zeros(n), np.full(n, 0.7)
        far = lambda x: np.linalg.norm(hip - (ank[:, s] + ball - qrot(quat(side * x[:, None]), ball)), axis=1)
        for _ in range(18):
            m = (lo + hi) / 2
            bad = far(m) > L
            lo, hi = np.where(bad, m, lo), np.where(bad, hi, m)
        ang = np.where(behind & (far(0 * lo) > L), hi, 0)
        ang = smooth(np.maximum(ang, 0)[:, None], 0.05, fps)[:, 0]
        q = quat(side * ang[:, None])
        ank[:, s] += ball - qrot(q, ball)
        new = qmul(q, G[:, jf])
        r[:, jf] = qmul(qinv(G[:, PAR[jf]]), new)
        j = IX[S + "Toes"]      # the toes stay on the ground
        r[:, j] = qmul(qinv(new), G[:, j])
    r = legs_to(r, pos, ank)
    print("  %-18s pelvis down to %.0f instead of %.0f mm at the first step" % (name, 1000 * pos[:land[a] + 8, 1].min(), 1000 * was))
    return dict(c, r=smooth_signs(r), pos=pos, ank=ank)

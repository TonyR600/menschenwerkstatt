"""Step 13: recordings of the CMU Graphics Lab Motion Capture Database (free for every use, 120 frames per second) as they are
passed on in BVH. The first frame of a file is a T pose; every turn is measured against it.
"""
from common import *
import os
from scipy.signal import butter, filtfilt
import s09_motion as M
from s09_motion import BONES, Bvh, E_, GPOS, GREST, HIP, IX, OFF, PAR, REST, finish_pose, frame, m2q, qinv, qmean, qmul, qrot, relaxed, smooth_signs, to_local
from s12_walk import FPS, LEG, quat, rotvec, slerp, unit, yaw_q

SCALE = 0.056444 * 100      # Bvh.pose() divides by 100
MAP = {"Hips": "Hips", "LowerBack": "Spine", "Spine": "Chest", "Spine1": "UpperChest", "Neck1": "Neck", "Head": "Head"}
for S in ("Left", "Right"):
    MAP.update({S + "Shoulder": S + "Shoulder", S + "Arm": S + "UpperArm", S + "ForeArm": S + "LowerArm", S + "Hand": S + "Hand",
                S + "UpLeg": S + "UpperLeg", S + "Leg": S + "LowerLeg", S + "Foot": S + "Foot", S + "ToeBase": S + "Toes"})


def lowpass(x, hz, rate):
    b, a = butter(2, hz / (rate / 2))
    return filtfilt(b, a, x, axis=0, padlen=min(60, len(x) - 2))


def load(name, hz=9.0):
    """-> turns in space of the source bones, places in metres, names, all at the frame rate of the recording"""
    b = Bvh(open(RAW + "/cmu/%s.bvh" % name, encoding="latin1").read())
    g, p = b.pose()
    p = p * SCALE
    g0, p0 = g[0], p[0]
    g, p = smooth_signs(g[1:]), p[1:]
    rate = 1 / b.dt
    g = lowpass(g, hz, rate)
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    return g, lowpass(p, hz, rate), g0, p0, b.id, rate


def convert(name, hz=9.0):
    g, p, g0, p0, I, rate = load(name, hz)
    n = len(g)
    G = np.tile(GREST, (n, 1, 1))
    for src, dst in MAP.items():
        q = qmul(g[:, I[src]], np.broadcast_to(qinv(g0[I[src]]), (n, 4)))
        side = "Left" if src.startswith("Left") else "Right" if src.startswith("Right") else ""
        kind = src[len(side):]
        if side and kind in ("Arm", "ForeArm", "UpLeg", "Leg"):       # what the limb lacks to a true T pose
            end = side + {"Arm": "ForeArm", "ForeArm": "Hand", "UpLeg": "Leg", "Leg": "Foot"}[kind]
            v = unit(p0[I[end]] - p0[I[src]])
            t = E_(1 if side == "Left" else -1, 0, 0) if "Arm" in kind else E_(0, -1, 0)
            ax = np.cross(t, v)
            s = np.linalg.norm(ax)
            fix = quat(ax / max(s, 1e-9) * np.arctan2(s, t @ v))
            q = qmul(q, np.broadcast_to(fix, q.shape))
        G[:, IX[dst]] = qmul(q, np.broadcast_to(GREST[IX[dst]], q.shape))
    # the upper arm of these files is rolled about its length: the elbow has to bend about the elbow of the program
    for side, s in (("Left", 1), ("Right", -1)):
        u, l = (qrot(G[:, IX[side + b]], np.broadcast_to(qrot(qinv(GREST[IX[side + b]]), E_(s, 0, 0)), (n, 3))) for b in ("UpperArm", "LowerArm"))
        h = np.cross(u, l)
        w = np.linalg.norm(h, axis=1)
        o = w > min(0.4, np.percentile(w, 70))
        for b in ("UpperArm", "LowerArm"):
            q = qmul(G[:, IX[side + b]], np.broadcast_to(qinv(GREST[IX[side + b]]), (n, 4)))
            v = qrot(qinv(q[o]), h[o]).mean(0)
            roll = quat(np.array([np.arctan2(v[2], v[1]) - (0 if s < 0 else np.pi), 0, 0]))
            G[:, IX[side + b]] = qmul(qmul(q, np.broadcast_to(roll, q.shape)), np.broadcast_to(GREST[IX[side + b]], q.shape))
    rel = relaxed()
    for b in BONES:
        i = IX[b]
        if b in rel:
            G[:, i] = qmul(qmul(G[:, PAR[i]], np.broadcast_to(REST[i], (n, 4))), np.broadcast_to(quat(np.radians(np.array(rel[b], float))), (n, 4)))
        elif b.endswith("Metacarpal"):
            G[:, i] = qmul(G[:, PAR[i]], np.broadcast_to(REST[i], (n, 4)))
    leg = np.mean([np.linalg.norm(p0[I[a]] - p0[I[b]]) for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"))]) * 2
    mid = (p[:, I["LeftUpLeg"]] + p[:, I["RightUpLeg"]]) / 2 * LEG / leg
    r, pos = finish_pose(G, mid)
    t = np.arange(0, (n - 1) / rate, 1 / FPS) * rate
    i = np.minimum(t.astype(int), n - 2)
    f = (t - i)[:, None]
    return smooth_signs(slerp(r[i], r[i + 1], f[:, None])), pos[i] * (1 - f) + pos[i + 1] * f, (g0, p0, I)


# ---- feet of any recording
from s12_walk import BALL_AT, HEEL_AT, TIP, bump


def mend_feet(r, most=72.0):
    """No ankle bends that far: such a foot was read wrongly. A few frames are filled from their neighbours; a foot that is
    wrong all the time gets the turn its shin had against the other foot, seen in the mirror."""
    r = r.copy()
    n = len(r)
    for S in ("Left", "Right"):
        i = IX[S + "Foot"]
        a = np.degrees(2 * np.arccos(np.clip(np.abs((r[:, i] * REST[i]).sum(-1)), 0, 1)))
        bad = a > most
        if not bad.any():
            continue
        if bad.mean() > 0.4:
            o = IX[("Right" if S == "Left" else "Left") + "Foot"]
            q = qmul(np.broadcast_to(qinv(GREST[o]), (n, 4)), qmul(np.broadcast_to(GREST[o], (n, 4)), qmul(np.broadcast_to(qinv(REST[o]), (n, 4)), r[:, o])))
            r[:, i] = qmul(np.broadcast_to(REST[i], (n, 4)), q * [1, -1, -1, 1])
            print("   foot of the other side", S)
            continue
        bad = np.convolve(bad, np.ones(5), "same") > 0
        k = np.flatnonzero(~bad)
        t = np.arange(n)
        a = k[np.clip(np.searchsorted(k, t, "right") - 1, 0, len(k) - 1)]
        b = k[np.clip(np.searchsorted(k, t, "left"), 0, len(k) - 1)]
        w = np.where(b > a, (t - a) / np.maximum(b - a, 1), 0.0)[:, None]
        r[:, i] = slerp(r[a, i], r[b, i], w * w * (3 - 2 * w))
    return smooth_signs(r)


def flat_feet(r, pos):
    """The marks on a shoe never sat exactly: the turn a foot has while it stands still is taken out."""
    r = mend_feet(r)
    for S in ("Left", "Right"):
        f, t = IX[S + "Foot"], IX[S + "Toes"]
        g, x = M.fk(r, pos)
        v = lambda q: np.linalg.norm(np.gradient(q, axis=0), axis=1) * FPS
        s = v(x[:, f]) + v(x[:, t])
        o = s < max(0.25, np.percentile(s, 12))
        F = qmul(g[:, f], np.broadcast_to(qinv(GREST[f]), g[:, f].shape))
        up = np.median(qrot(qinv(F[o]), np.broadcast_to(E_(0, 1, 0), (o.sum(), 3))), 0)
        up /= np.linalg.norm(up)
        ax = np.cross([0, 1, 0], up)
        a = min(np.arccos(np.clip(up[1], -1, 1)), np.radians(20))
        q = quat(ax / max(np.linalg.norm(ax), 1e-9) * a)
        r[:, f] = qmul(r[:, f], np.broadcast_to(qmul(qmul(qinv(GREST[f]), q), GREST[f]), r[:, f].shape))
        g, _ = M.fk(r, pos)
        r[:, t] = np.broadcast_to(REST[t], r[:, t].shape)
    return r


def contacts(r, pos, vel=np.zeros(3), still=0.45):
    """Times each foot carries weight -> per foot list of (first, last frame)."""
    g, x = M.fk(r, pos)
    n = len(r)
    t = np.arange(n)[:, None] / FPS
    out, own = [], []
    way = np.linalg.norm(np.gradient(x[:, 0] + vel * t, axis=0)[:, [0, 2]], axis=1) * FPS
    fast = np.maximum(still, 0.30 * M.soft(way, [1, 2, 3, 2, 1]))
    for S in ("Left", "Right"):
        f, o = IX[S + "Foot"], IX[S + "Toes"]
        F = qmul(g[:, f], np.broadcast_to(qinv(GREST[f]), (n, 4)))
        A = x[:, f] + vel * t
        heel, ball = A + qrot(F, np.broadcast_to(HEEL_AT, (n, 3))), A + qrot(F, np.broadcast_to(BALL_AT, (n, 3)))
        low = np.minimum(heel[:, 1], ball[:, 1])
        base = np.percentile(low, 10)
        own.append(base)
        on = np.zeros(n, bool)
        for q in (heel, ball):
            v = np.linalg.norm(np.gradient(q, axis=0), axis=1) * FPS
            on |= (q[:, 1] < base + 0.045) & (v < fast)
        on = M.runs(on, 2, 2)
        out.append([(a, b - 1) for a, b in M.segments(on)])
    return out, own


def plant(r, pos, vel=np.zeros(3), loop=False):
    """Feet of any recording on the ground: heel and ball stand where they stand, toes stay flat until they leave.
    r, pos: one way (or one round of a loop, whose last frame equals the first). -> r, pos, ankles, contact"""
    if loop:
        m = len(r) - 1
        R = smooth_signs(np.concatenate([r[:m]] * 3 + [r[:1]]))
        X = np.concatenate([pos[:m]] * 3 + [pos[:1]])
        a, b, c, d = plant(R, X, vel)
        s = slice(m, 2 * m + 1)
        return a[s], b[s], c[s], d[s]
    n = len(r)
    r = r.copy()
    t = np.arange(n)[:, None] / FPS
    con, own = contacts(r, pos, vel)
    pos = pos - E_(0, (own[0] + own[1]) / 2, 0)
    g, x = M.fk(r, pos)
    ank, mark = np.zeros((n, 2, 3)), np.zeros((n, 2), int)
    for j, S in enumerate(("Left", "Right")):
        i, o = IX[S + "Foot"], IX[S + "Toes"]
        F = qmul(g[:, i], np.broadcast_to(qinv(GREST[i]), (n, 4)))
        f = qrot(F, np.broadcast_to(E_(0, 0, 1), (n, 3)))
        pitch = np.arcsin(np.clip(f[:, 1], -1, 1))
        A = x[:, i] + vel * t
        A[:, 1] -= own[j] - (own[0] + own[1]) / 2
        out, ext, ends = A.copy(), np.full(n, -np.radians(5)), []
        off = lambda q, k: qrot(F[k], np.broadcast_to(q, (len(k), 3)))
        for a, b in con[j]:
            k = np.arange(a, b + 1)
            pt = pitch[k]
            w = bump(pt / np.radians(5) * 0.5 + 0.5)[:, None]
            e = np.maximum(-pt, 0)
            most = np.radians(38)
            bent = most * np.tanh(e / most)
            heel, ball = A[k] + off(HEEL_AT, k), A[k] + off(BALL_AT, k)
            flat = np.abs(pt) < np.radians(6)
            if flat.sum() < 3:
                flat = np.abs(pt) <= np.sort(np.abs(pt))[min(3, len(pt) - 1)]
            stand = np.median(ball[flat], 0)
            stand[1] = 0
            yaw = np.arctan2(f[k][flat][:, 0], f[k][flat][:, 2])
            Y = yaw_q(np.full(len(k), np.arctan2(np.sin(yaw).mean(), np.cos(yaw).mean())))
            hs = stand + qrot(Y, np.broadcast_to(HEEL_AT - BALL_AT, (len(k), 3)))
            bl = stand + np.stack([0 * e, np.sin(np.maximum(e - bent, 0)) * TIP, 0 * e], 1)
            goal = (hs - off(HEEL_AT, k)) * w + (bl - off(BALL_AT, k)) * (1 - w)
            out[k] = goal
            mark[k, j] = np.where(pt > np.radians(3), 1, np.where(pt < np.radians(-4), 2, 3))
            ext[k] = bent
            ends.append((a, b, goal[0] - A[a], goal[-1] - A[b], bent[-1]))
        if ends:
            a = ends[0][0]
            k = np.arange(0, a)
            out[k] = A[k] + ends[0][2] * np.exp(-((a - k) / FPS / 0.25) ** 2)[:, None]
            b = ends[-1][1]
            k = np.arange(b + 1, n)
            out[k] = A[k] + ends[-1][3] * np.exp(-((k - b) / FPS / 0.25) ** 2)[:, None]
            ext[k] = ends[-1][4] * np.exp(-((k - b) / FPS / 0.055) ** 1.5) - np.radians(5) * bump((k - b) / FPS / 0.2)
        for (a0, b0, c0, d0, x0), (a1, b1, c1, d1, x1) in zip(ends, ends[1:]):
            k = np.arange(b0 + 1, a1)
            if not len(k):
                continue
            u = (k - b0) / (a1 - b0)
            out[k] = A[k] + d0 * (1 - bump(u))[:, None] + c1 * bump(u)[:, None]
            ext[k] = x0 * np.exp(-((k - b0) / FPS / 0.055) ** 1.5) - np.radians(5) * bump((u - 0.5) / 0.35)
        # the sole never goes through the ground
        k = np.arange(n)
        low = np.minimum((out + off(HEEL_AT, k))[:, 1], (out + off(BALL_AT, k))[:, 1])
        up = np.maximum(-low, 0) * (mark[:, j] == 0)
        out[:, 1] += np.maximum(M.soft(up, [1, 2, 1]), up)
        ext = M.soft(ext, [1, 3, 1])
        gt = qmul(qmul(F, quat(np.stack([-ext, 0 * ext, 0 * ext], 1))), np.broadcast_to(GREST[o], (n, 4)))
        r[:, o] = qmul(qinv(g[:, i]), gt)
        ank[:, j] = out - vel * t
    return smooth_signs(r), pos, ank, mark


# Everyone stands a little differently in the marker suit. Mean trunk and head pitch (degrees) against the rest pose
# that a person of this collection keeps in quiet walking; it is taken out of all their recordings.
def pitches(r, pos):
    g, x = M.fk(r, pos)
    d = x[:, IX["Neck"]] - x[:, 0]
    h = qrot(qmul(g[:, IX["Head"]], np.broadcast_to(qinv(GREST[IX["Head"]]), (len(r), 4))), np.broadcast_to(E_(0, 0, 1), (len(r), 3)))
    return np.degrees(np.arctan2(d[:, 2], d[:, 1]).mean()) - 8.0, np.degrees(np.arcsin(h[:, 1]).mean())


def poise(r, pos, trunk, head, left=0.0):
    """Trunk turned back by so many degrees, head lifted by so many, trunk and head tipped to the left; the arms go along."""
    r = r.copy()
    g, _ = M.fk(r, pos)
    side = qrot(qmul(g[:, 0], np.broadcast_to(qinv(GREST[0]), (len(r), 4))), np.broadcast_to(E_(1, 0, 0), (len(r), 3)))
    for bone, w in (("Spine", trunk * 0.45), ("Chest", trunk * 0.35), ("UpperChest", trunk * 0.20), ("Neck", (head - trunk) * 0.5), ("Head", (head - trunk) * 0.5)):
        i = IX[bone]
        g, _ = M.fk(r, pos)
        q = quat(side * -np.radians(w))
        r[:, i] = qmul(qinv(g[:, PAR[i]]), qmul(q, g[:, i]))
    if left:
        ahead = np.cross(side, np.broadcast_to(E_(0, 1, 0), side.shape))
        for bone, w in (("Spine", 0.6), ("Chest", 0.4)):
            i = IX[bone]
            g, _ = M.fk(r, pos)
            r[:, i] = qmul(qinv(g[:, PAR[i]]), qmul(quat(-ahead * np.radians(left * w)), g[:, i]))
    return r


def take(name, a=0.0, b=None, look="look", hz=9.0, lean=(0.0, 0.0)):
    """A part of a recording as it is, from second a to b."""
    r, pos, _ = convert(name, hz)
    r = flat_feet(r, pos)
    s = slice(int(a * FPS), None if b is None else int(b * FPS) + 1)
    r, pos = M.straighten(r[s], pos[s], look)
    r = poise(r, pos, *lean)
    r, pos, ank, con = plant(r, pos)
    return dict(r=r, pos=pos, ank=ank, con=con, vel=np.zeros(3), loop=False, fps=FPS, src="CMU " + name, lic="CMU")


def loop(name, a=0.0, b=None, hz=9.0, trunk=None, head=-1.0):
    """One steady cycle out of a recording, closed without a jump."""
    r, pos, _ = convert(name, hz)
    r = flat_feet(r, pos)
    s = slice(int(a * FPS), None if b is None else int(b * FPS) + 1)
    r, pos = M.straighten(r[s], pos[s])
    r, pos, vel, c, e = M.cut_loop(r, pos)
    if trunk is not None:
        t, h = pitches(r, pos)
        r = poise(r, pos, t - trunk, head - h)
    r, pos, ank, con = plant(r, pos, vel, True)
    print("  %s cycle %.2f s joint %.3f speed %.2f" % (name, (len(r) - 1) / FPS, e, np.linalg.norm(vel)))
    return dict(r=r, pos=pos, ank=ank, con=con, vel=vel, loop=True, fps=FPS, src="CMU " + name, lic="CMU")

"""Holds every joint of every motion against what human joints can do.

python joint_check.py [name part]     needs $WORK/motion.npz from s15_library.py pack
Ranges in degrees, active movement of adults where a source gives it: docs/recherche/02_anatomie.md and daten/koerper.json
(Soucie 2011, Roaas 1982, Gill 2020, Troke 2001, Fujimori 2012 and 2014, Zarate 2023). Some room is added for the
places of the joints of our skeleton, which are not exactly those of the studies.
"""
import sys
import numpy as np
from common import WORK
import s09_motion as M
from s09_motion import GREST, IX, REST, qinv, qmul, qrot, E_

ROOM = 8.0
#            what: (lowest, highest) as measured
LIMITS = {
    "hip bend": (-18, 121), "hip aside": (-30, 39), "hip turn": (-33, 34),
    "knee bend": (-2, 140), "knee aside": (-4, 4), "knee turn": (-12, 15),
    "ankle down": (-30, 55), "ankle aside": (-25, 20),
    "elbow bend": (-3, 146), "elbow aside": (-6, 6), "forearm turn": (-85, 80),
    "wrist bend": (-62, 62), "wrist aside": (-32, 22),
    "arm high": (0, 160), "arm back": (-62, 999),
    "lumbar bend": (-29, 60), "lumbar aside": (-29, 29), "lumbar turn": (-8, 8),
    "chest bend": (-20, 30), "chest aside": (-20, 20), "chest turn": (-35, 35),
    "neck bend": (-60, 50), "neck aside": (-45, 45), "neck turn": (-80, 80),
}


def angles(r):
    """name -> (n, sides) degrees"""
    n = len(r)
    G = M.fk(r, np.zeros((n, 3)))[0]
    B = {b: qmul(G[:, i], np.broadcast_to(qinv(GREST[i]), (n, 4))) for b, i in IX.items()}      # turn away from the T pose, body axes
    rel = lambda a, b: qmul(qinv(B[a]), B[b])
    d = lambda q, v: qrot(q, np.broadcast_to(E_(*v), (n, 3)))
    deg = np.degrees

    def bent(q, long, m=1.0):
        """bend about x, tilt to the side, turn about the long axis"""
        v = d(q, long)
        s = 1.0 if long[1] > 0 else -1.0
        bend = deg(np.arctan2(s * v[:, 2], s * v[:, 1]))
        side = deg(np.arcsin(np.clip(v[:, 0], -1, 1))) * m
        # turn that is left after the shortest way to v
        a = np.cross(np.broadcast_to(E_(*long), v.shape), v)
        w = 1 + (v * E_(*long)).sum(1)
        sw = np.concatenate([a, w[:, None]], 1)
        sw /= np.linalg.norm(sw, axis=1, keepdims=True)
        tw = qmul(qinv(sw), q)
        t = 2 * deg(np.arctan2(tw[:, 1], tw[:, 3]))
        return bend, side, (t + 180) % 360 - 180
    o = {}

    def put(k, *v):
        o[k] = np.stack(v, 1)
    b, s, t = {}, {}, {}
    for S, m in (("Left", 1.0), ("Right", -1.0)):
        b[S], s[S], t[S] = bent(rel("Hips", S + "UpperLeg"), (0, -1, 0), m)
        t[S] = t[S] * m
    put("hip bend", -b["Left"], -b["Right"])
    put("hip aside", s["Left"], s["Right"])
    put("hip turn", t["Left"], t["Right"])
    l = [np.degrees(M_rv(qmul(np.broadcast_to(qinv(REST[IX[S + "LowerLeg"]]), (n, 4)), r[:, IX[S + "LowerLeg"]]))) for S in ("Left", "Right")]
    put("knee bend", *(np.abs(q[:, 0]) * np.sign(np.median(q[:, 0]) + 1e-9) * np.sign(q[:, 0]) for q in l))
    put("knee turn", *(q[:, 1] for q in l))
    put("knee aside", *(q[:, 2] for q in l))
    l = [np.degrees(M_rv(qmul(np.broadcast_to(qinv(REST[IX[S + "Foot"]]), (n, 4)), r[:, IX[S + "Foot"]]))) for S in ("Left", "Right")]
    put("ankle down", *(-q[:, 0] for q in l))
    put("ankle aside", *(q[:, 2] * m for q, m in zip(l, (1, -1))))
    l = [np.degrees(M_rv(qmul(np.broadcast_to(qinv(REST[IX[S + "LowerArm"]]), (n, 4)), r[:, IX[S + "LowerArm"]]))) for S in ("Left", "Right")]
    put("elbow bend", *(np.linalg.norm(q[:, [0, 2]], axis=1) for q in l))
    put("elbow aside", *(q[:, 2] for q in l))
    fore = [q[:, 1] for q in l]
    l = [np.degrees(M_rv(qmul(np.broadcast_to(qinv(REST[IX[S + "Hand"]]), (n, 4)), r[:, IX[S + "Hand"]]))) for S in ("Left", "Right")]
    put("forearm turn", *((a + q[:, 1]) * m for a, q, m in zip(fore, l, (1, -1))))
    put("wrist bend", *(q[:, 0] for q in l))
    put("wrist aside", *(q[:, 2] * m for q, m in zip(l, (1, -1))))
    arm = [d(rel("UpperChest", S + "UpperArm"), (m, 0, 0)) * [m, 1, 1] for S, m in (("Left", 1), ("Right", -1))]
    put("arm high", *(deg(np.arccos(np.clip(-a[:, 1], -1, 1))) for a in arm))
    put("arm back", *(np.where(a[:, 1] < 0.3, deg(np.arctan2(a[:, 2], np.maximum(np.hypot(a[:, 0], np.minimum(a[:, 1], 0)), 1e-6))), 0) for a in arm))
    for name, a, c in (("lumbar", "Hips", "Chest"), ("chest", "Chest", "UpperChest"), ("neck", "UpperChest", "Head")):
        x, y, z = bent(rel(a, c), (0, 1, 0))
        put(name + " bend", x)
        put(name + " aside", y)
        put(name + " turn", z)
    return o


def M_rv(q):
    q = q * np.where(q[:, 3:] < 0, -1, 1)
    s = np.linalg.norm(q[:, :3], axis=1, keepdims=True)
    return q[:, :3] / np.maximum(s, 1e-9) * 2 * np.arctan2(s, q[:, 3:])


def main(part=""):
    z = np.load(WORK + "/motion.npz")
    names = sorted({k.split("__")[0] for k in z.files})
    seen, bad = {}, {}
    for n in names:
        if part not in n:
            continue
        for k, v in angles(z[n + "__r"].astype(float)).items():
            seen.setdefault(k, []).append(v.ravel())
            lo, hi = LIMITS[k]
            over = np.maximum(v - hi - ROOM, lo - ROOM - v).max(1)
            if (over > 0).mean() > 0.01:
                bad.setdefault(k, []).append((round(float(over.max())), n, round(100 * float((over > 0).mean()))))
    print("%-14s %8s %8s %8s %8s %8s   measured" % ("", "lowest", "1 %", "middle", "99 %", "highest"))
    for k, v in seen.items():
        v = np.concatenate(v)
        print("%-14s %8.0f %8.0f %8.0f %8.0f %8.0f   %s" % (k, v.min(), *np.quantile(v, [0.01, 0.5, 0.99]), v.max(), LIMITS[k]))
    for k, l in bad.items():
        print("%-14s beyond in %d motions: %s" % (k, len(l), ", ".join("%s +%d (%d %%)" % (n, o, s) for o, n, s in sorted(l, reverse=True)[:14])))
    return bad


if __name__ == "__main__":
    main(*sys.argv[1:2])

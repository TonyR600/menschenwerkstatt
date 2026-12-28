"""Step 16: setting off, stopping and turning on the spot, from the motion matching recordings of the Open 3D Engine
(Apache 2.0 or MIT), FBX, 30 frames per second. The first frame of a file is a T pose; every turn is measured against it.
"""
from common import *
import functools
import fbx
import s09_motion as M
import s14_people as P
from s09_motion import IX, qinv, qmean, qmul
from s12_walk import quat, slerp

BONE = {"Hips": "C_pelvis", "Spine": "C_spine_01", "Chest": "C_spine_03", "UpperChest": "C_spine_04", "Neck": "C_neck_01", "Head": "C_head"}
for S, k in (("Left", "L_"), ("Right", "R_")):
    BONE.update({S + a: k + b for a, b in (("Shoulder", "clavicle"), ("UpperArm", "arm"), ("LowerArm", "elbow"), ("Hand", "wrist"), ("UpperLeg", "leg"), ("LowerLeg", "knee"), ("Foot", "foot"), ("Toes", "toe"))})

# name: recording, from, to (seconds), kind
TAKES = {
    "start_walk_m": ("Walk1", 41.55, 44.55, "go"), "start_walk_w": ("WalkTurns1", 50.6, 54.0, "go"),
    "stop_walk_m": ("Snake1", 88.15, 90.75, "halt"),
    "turn_right_90_m": ("TurnOnSpot1", 29.27, 30.92, -90), "turn_left_90_m": ("TurnOnSpot1", 38.90, 41.45, 90),
    "turn_right_90_w": ("TurnOnSpot1", 27.95, 29.33, -90), "turn_left_90_w": ("TurnOnSpot1", 37.40, 38.95, 90),
    "turn_right_180_m": ("TurnOnSpot1", 56.35, 57.90, -180), "turn_left_180_m": ("TurnOnSpot1", 54.15, 56.0, 180),
    "turn_right_180_w": ("TurnOnSpot1", 43.20, 45.1, -180), "turn_left_180_w": ("TurnOnSpot1", 74.5, 76.2, 180),
}


@functools.lru_cache(None)
def raw(name):
    m = fbx.Motion(RAW + "/o3de/%s.fbx" % name)
    R, X = m.world()
    j = {n[:-4]: i for i, n in enumerate(m.joints)}
    o = {b: R[:, j[s]] @ R[0, j[s]].T @ P.basis(*P.GOAL[b]) for b, s in BONE.items()}
    leg = np.linalg.norm(X[0, j["L_leg"]] - X[0, j["L_knee"]]) + np.linalg.norm(X[0, j["L_knee"]] - X[0, j["L_foot"]])
    return o, (X[:, j["L_leg"]] + X[:, j["R_leg"]]) / 2 / leg, m.fps


@functools.lru_cache(None)
def calm():
    o, _, fps = raw("Walk1")
    return P.quiet({b: v[int(40.8 * fps):int(41.9 * fps)] for b, v in o.items()})


def yaw(q):
    f = P.qrot(q, np.broadcast_to(M.E_(0, 0, 1), (len(q), 3)))
    return np.unwrap(np.arctan2(f[:, 0], f[:, 2]))


def take(name, a, b, kind):
    o, mid, fps = raw(name)
    s = slice(int(a * fps), int(b * fps) + 1)
    r, pos = P.body({k: v[s] for k, v in o.items()}, mid[s], calm())
    r = P.hands_at_rest(r)
    if isinstance(kind, int):      # what is missing to the full angle grows along with the turn
        y = yaw(qmul(r[:, 0], np.broadcast_to(qinv(M.GREST[0]), (len(r), 4))))
        go = (y - y[:3].mean()) / (y[-3:].mean() - y[:3].mean())
        e = np.clip(go, 0, 1) * (np.radians(kind) - (y[-3:].mean() - y[:3].mean()))
        q = quat(np.stack([0 * e, e, 0 * e], -1))
        d = np.diff(pos, axis=0, prepend=pos[:1])
        r[:, 0] = qmul(q, r[:, 0])
        pos = pos[:1] * [1, 0, 1] + np.cumsum(P.qrot(q, d * [1, 0, 1]), 0) + pos * [0, 1, 0]
    return P.finish(r, pos, fps, "O3DE " + name, "Apache-2.0 or MIT", look="look", tag="walk")


def halt(c):
    """At the end of this recording the head looks aside and one hand goes up: the head is held, the arm sinks to rest."""
    r = c["r"].copy()
    n = len(r)
    for b in ("Neck", "Head"):
        i = IX[b]
        m = np.broadcast_to(M.REST[i], (n, 4))
        r[:, i] = slerp(m, r[:, i], np.full((n, 1), 0.25))
    k = int(1.32 * c["fps"])
    w = np.clip((np.arange(n) - k + 6) / 14, 0, 1)
    w = (w * w * (3 - 2 * w))[:, None]
    rest = take("Walk1", 41.0, 41.6, "go")["r"]
    for b in M.BONES:
        if b.startswith("Right") and not any(x in b for x in ("Leg", "Foot", "Toes")):
            i = IX[b]
            h = r[min(k, n - 1), i]
            was = r[:, i].copy()
            was[k:] = h
            r[:, i] = slerp(was, np.broadcast_to(qmean(rest[:, i]), (n, 4)), w * 0.8)
    return dict(c, r=M.smooth_signs(r))


def all_():
    out = {}
    for n, t in TAKES.items():
        out[n] = take(*t)
        if t[3] == "halt":
            out[n] = halt(out[n])
    return out


if __name__ == "__main__":
    for n, c in all_().items():
        y = yaw(qmul(c["r"][:, 0], np.broadcast_to(qinv(M.GREST[0]), (len(c["r"]), 4))))
        print("%-18s %.2f s  turned %4.0f  way %s" % (n, len(c["r"]) / c["fps"], np.degrees(y[-1] - y[0]), (c["pos"][-1] - c["pos"][0]).round(2)))

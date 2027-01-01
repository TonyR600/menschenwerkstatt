"""Step 17: motions made by NVIDIA Kimodo from a sentence (code Apache 2.0, model under the NVIDIA Open Model License, which claims
nothing on what comes out). They are not recordings of people. They fill gaps nobody has recorded for free: hurt, drunk, hit, falling.
Kimodo knows no fingers: hands rest. Never use it for talking.

python s17_kimodo.py ask            writes the commands for Kimodo: $MW_CACHE/roh/kimodo/ask.cmd and ask.sh
python s17_kimodo.py look [part]    measures every sample that came back
python s17_kimodo.py try [part]     app/data/motion.mwd and all samples in one library for looking at, $WORK/motion_kimodo.mwd
python s17_kimodo.py keep           puts the samples named in KEEP and the recordings of s18_later.py into app/data/motion.mwd (s15_library.py pack does it, too)
"""
from common import *
import re
import struct
import sys
import s09_motion as M
import s14_people as P
from s09_motion import IX, Bvh, E_, qinv, qmul, qrot
from s12_walk import quat, unit
import s13_cmu as S13

HOME = os.path.join(RAW, "kimodo")
MODEL, FPS, SAMPLES = "Kimodo-SOMA-RP-v1.2", 30, 4
LIC = "free (made with Kimodo)"

# name: sentence, seconds (10 at most), kind, tag. walk: a loop of several strides, shot: once from beginning to end, down: the same
# for somebody who ends on the ground, up: for somebody who comes from there, climb: for somebody who leaves it with hands and feet, stand: a loop on
# the spot. More samples of something: how many and the seed at the end of the line
ASK = {
    "walk_hurt": ("A person with an injured right leg limps forward slowly.", 10, "walk", "walk"),
    "walk_sneak": ("A person sneaks forward stealthily with bent knees and careful steps.", 10, "walk", "walk"),
    "walk_tired": ("An exhausted person walks forward slowly with hanging head and shoulders.", 10, "walk", "walk"),
    "walk_drunk": ("A drunk person staggers forward and sways from side to side.", 8, "shot", "walk"),
    "back_off": ("A scared person walks backwards slowly with both hands raised in front of the chest.", 6, "shot", "walk"),
    "hit_stagger": ("A person is hit in the chest, staggers a few steps backwards and stays on their feet.", 4, "shot", "fall"),
    "hit_shoulder": ("A person is hit in the left shoulder, twists to the side and stays on their feet.", 3, "shot", "fall"),
    "fall_front": ("A person's knees give way and they collapse forward onto the ground and lie still.", 5, "down", "fall"),
    "fall_back": ("A person is knocked over backwards, falls onto their back and lies still.", 5, "down", "fall"),
    "take_cover": ("A person walking forward suddenly ducks down into a crouch and protects their head with both arms.", 5, "shot", "ground"),
    "tired_more": ("An exhausted person walks forward slowly with hanging head and shoulders.", 10, "walk", "walk", 10, 501),
    "tired_trudge": ("A very tired person trudges forward with heavy steps, arms hanging loosely at their sides.", 10, "walk", "walk", 10, 502),
    "cover_quick": ("A person quickly crouches down on the spot and holds both forearms above their head for protection.", 5, "shot", "ground", 10, 504),
    "dodge_back": ("A person quickly leans back and steps away to avoid a punch.", 3, "shot", "fight", 8, 622),
    "angry_stomp": ("An angry person walks forward with fast heavy steps and clenched fists.", 10, "walk", "walk", 8, 631),
    "scared_look": ("A frightened person walks forward hesitantly and looks around nervously.", 10, "walk", "walk", 8, 641),
    "kneelup": ("A person kneeling on one knee stands up, one hand pushing on their thigh, and stands still.", 3, "up", "ground", 8, 903),
    "hitleg_b": ("A standing person's right leg gives way, they sink onto one knee, get back up and stand.", 5, "up", "fall", 8, 712),
}
# What goes into the program: name: (name in ASK, number of the sample, from, to: seconds, if not all of it). Chosen by eye, without knowing which film came from
# where (docs/recherche/04_bewegung.md).
KEEP = {"walk_hurt": ("walk_hurt", 1), "walk_hurt2": ("walk_hurt", 3), "walk_tired": ("tired_trudge", 1), "walk_tired2": ("tired_more", 8),
        "walk_sneak": ("walk_sneak", 0), "walk_drunk": ("walk_drunk", 0), "walk_drunk2": ("walk_drunk", 2), "back_off": ("back_off", 0), "back_off2": ("back_off", 2),
        "hit_stagger": ("hit_stagger", 3), "hit_shoulder": ("hit_shoulder", 1), "fall_back": ("fall_back", 2), "fall_back2": ("fall_back", 3),
        "take_cover": ("take_cover", 1), "take_cover2": ("cover_quick", 2),
        "walk_angry": ("angry_stomp", 1), "walk_scared": ("scared_look", 7), "dodge_back": ("dodge_back", 2, 0.2, 2.1), "kneel_up": ("kneelup", 3, 0.3, 2.9),
        "hit_leg": ("hitleg_b", 2, 0, 4.5)}

# ---- the skeleton of Kimodo (SOMA): 77 joints in files, 30 in the examples of its makers
TRUNK = ["Hips", "Spine1", "Spine2", "Chest", "Neck1", "Neck2", "Head"]
ARM, LEG_ = ["Shoulder", "Arm", "ForeArm", "Hand"], ["Leg", "Shin", "Foot", "ToeBase"]
_fingers = ["HandThumb%s" % i for i in ("1", "2", "3", "End")] + ["Hand%s%s" % (f, i) for f in ("Index", "Middle", "Ring", "Pinky") for i in ("1", "2", "3", "4", "End")]
_both = lambda part: [S + b for S in ("Left", "Right") for b in part]
SOMA = {77: TRUNK + ["HeadEnd", "Jaw", "LeftEye", "RightEye"] + _both(ARM + _fingers) + _both(LEG_ + ["ToeEnd"]),
        30: TRUNK + ["Jaw", "LeftEye", "RightEye"] + _both(ARM + ["HandThumbEnd", "HandMiddleEnd"]) + _both(LEG_)}
BONE = {"Hips": "Hips", "Spine": "Spine1", "Chest": "Spine2", "UpperChest": "Chest", "Neck": "Neck1", "Head": "Head"}
for S in ("Left", "Right"):
    BONE.update({S + a: S + b for a, b in (("Shoulder", "Shoulder"), ("UpperArm", "Arm"), ("LowerArm", "ForeArm"), ("Hand", "Hand"), ("UpperLeg", "Leg"), ("LowerLeg", "Shin"), ("Foot", "Foot"), ("Toes", "ToeBase"))})
# where bones point and bend in its T pose, if not where ours do (m: 1 left, -1 right). The hand lies turned by 11 degrees
REST_ = {"UpperLeg": lambda m: (E_(0, -0.9998, -0.0190), E_(1, 0, 0)), "LowerLeg": lambda m: (E_(0, -0.9966, -0.0820), E_(1, 0, 0)), "Hand": lambda m: (E_(m, 0, 0), E_(0, -0.188, -0.982) * m)}
# What its skeleton adds to our rest pose, degrees (see quiet in s14_people.py): two calm walks of Kimodo against seven of our people.
# In a T pose its chest leans back and its head looks down, so without this everybody looks at the sky.
CALM = {"Hips": (-5.6, 0, 0), "Spine": (1.5, 0, 0), "Chest": (-3.9, 0, 0), "UpperChest": (12.4, 0, 0), "Neck": (2.3, 0, 0), "Head": (-17.4, 0, 0),
        "LeftShoulder": (14.1, -9.8, -12.5), "RightShoulder": (14.1, 9.8, 12.5)}


def read(path):
    """-> {joint: matrices in space against the T pose}, {joint: places in metres}, frames per second"""
    if path.endswith(".npz"):
        with np.load(path, allow_pickle=False) as z:
            R, X = z["global_rot_mats"].astype(float), z["posed_joints"].astype(float)
        if R.shape[1] not in SOMA:
            raise SystemExit("%s has %d joints. Only the SOMA models of Kimodo fit, not G1 and not SMPL-X." % (path, R.shape[1]))
        names, fps = SOMA[R.shape[1]], FPS
    else:
        b = Bvh(open(path, encoding="utf8").read())
        g, X = b.pose()
        rest = unit(np.array(b.off[b.id["LeftForeArm"]]))
        if rest[0] < 0.999:
            raise SystemExit("%s does not rest in a T pose: make it with --bvh --bvh_standard_tpose, or take the .npz beside it." % path)
        R, names, fps = M.q2m(g), b.name, int(round(1 / b.dt))
    return {n: R[:, i] for i, n in enumerate(names)}, {n: X[:, i] for i, n in enumerate(names)}, fps


def convert(path):
    """-> turns and places of our bones"""
    R, X, fps = read(path)
    o = {}
    for b, s in BONE.items():
        k = b.replace("Left", "").replace("Right", "")
        o[b] = R[s] @ P.basis(*(REST_[k](1 if b[0] == "L" else -1) if k in REST_ else P.GOAL[b]))
    d = lambda a, b: np.linalg.norm(X[a][0] - X[b][0])
    leg = d("LeftLeg", "LeftShin") + d("LeftShin", "LeftFoot")
    r, pos = P.body(o, (X["LeftLeg"] + X["RightLeg"]) / 2 / leg, {b: np.radians(v) for b, v in CALM.items()})
    return P.hands_at_rest(r), pos, fps


# The back of the body as seen from its joints, metres (up and to the front): five built people, about their average. The seat
# is 3 cm flatter than this, but the program puts the hips of somebody who lies that much lower than they are in here.
BACK = {"Hips": (0, 0, -0.07), "Chest": (0, 0, -0.08), "UpperChest": (0, 0.05, -0.085), "Head": (0, 0.06, -0.10)}


def eased(x, fps):
    """Never less than x and never less than nothing, without corners"""
    k = max(int(0.12 * fps), 1)
    x = np.pad(np.maximum(x, 0), 2 * k, mode="edge")
    x = np.array([x[max(i - k, 0):i + k + 1].max() for i in range(len(x))])
    w = np.hanning(2 * k + 3)[1:-1]
    return np.convolve(x, w / w.sum(), "same")[2 * k:-2 * k]


def on_the_floor(c, deep=0.02, upright=True):
    """Our people are thicker than the skeleton of Kimodo, so who lies on the back would lie in the floor. Hips go up until the
    trunk lies on it (deep: that much is flesh and gives way), then the neck bends until the head does. Feet stay."""
    r, pos, fps = c["r"].copy(), c["pos"].copy(), c["fps"]
    n = len(r)

    def low(b):
        G, X = M.fk(r, pos)
        g = qmul(G[:, IX[b]], np.broadcast_to(qinv(M.GREST[IX[b]]), (n, 4)))
        return (X[:, IX[b]] + qrot(g, np.broadcast_to(E_(*BACK[b]), (n, 3))))[:, 1]

    pos[:, 1] += eased(-deep - np.min([low(b) for b in ("Hips", "Chest", "UpperChest")], 0), fps)
    for _ in range(2):
        a = eased(-deep - low("Head"), fps) / 0.19      # from the neck to the back of the head
        for b in ("Neck", "Head"):
            r[:, IX[b]] = qmul(r[:, IX[b]], quat(np.stack([a / 2, 0 * a, 0 * a], 1)))
    return dict(c, r=P.legs_to(r, pos, c["ank"], upright), pos=pos)


def out_of_the_floor(c, knee=0.055, elbow=0.05, hand=0.035, fold=0.25):
    """Kimodo lets who kneels or gets up sink in with knees, elbows and hands, by up to 15 cm. Hips go up until the knees lie on the
    floor and no heel sits inside the seat (fold: from hip to ankle), feet stay; then the arms bend until elbows and hands are on it."""
    r, pos, fps = c["r"].copy(), c["pos"].copy(), c["fps"]
    n = len(r)
    for _ in range(4):
        _, X = M.fk(r, pos)
        need = [knee - X[:, IX[S + "LowerLeg"], 1] for S in ("Left", "Right")]
        need += [fold - np.linalg.norm(X[:, IX[S + "UpperLeg"]] - c["ank"][:, j], axis=1) for j, S in enumerate(("Left", "Right"))]
        pos[:, 1] += eased(np.max(need, 0), fps)
        r = P.legs_to(r, pos, c["ank"], False)
    for S in ("Left", "Right"):
        for a, b, low in (("UpperArm", "LowerArm", elbow), ("LowerArm", "Hand", hand), ("Hand", "MiddleProximal", 0.02)):
            i, j = IX[S + a], IX[S + b]
            G, X = M.fk(r, pos)
            d = X[:, j] - X[:, i]
            l = np.linalg.norm(d, axis=1)
            y = np.clip(np.maximum(X[:, j, 1], low) - X[:, i, 1], -l, l)
            side = d * [1, 0, 1] + qrot(G[:, 0], np.broadcast_to(E_(0, 0, 0.01), (n, 3))) * [1, 0, 1]      # an arm straight down gives way to the front
            to = side * (np.sqrt(np.maximum(l * l - y * y, 0)) / np.maximum(np.linalg.norm(side, axis=1), 1e-6))[:, None]
            to[:, 1] = y
            to = np.where((X[:, j, 1] < low)[:, None], to, d)
            g = qmul(P.arc(d / l[:, None], to / l[:, None]), G[:, i])
            r[:, i] = qmul(qinv(G[:, M.PAR[i]]), g)
    return dict(c, r=M.smooth_signs(r), pos=pos)


def strides(r, pos, count=4):
    """The best few strides for a loop: from one landing of the left foot to a later one that looks the same. -> frames"""
    con, _ = S13.contacts(r, pos)
    down = []
    for a, b in con[0]:      # a foot that only twitches on the ground has not made a step: a stride takes 0.6 s at least
        if a > 1 and b - a > 3 and (not down or a - down[-1] >= 0.6 * M.FPS):
            down.append(a)
    _, x = M.fk(r, pos)
    x = x[:, :22] - x[:, :1]
    v = np.gradient(x, axis=0) * 0.25 * M.FPS / 10
    best = None
    for i, a in enumerate(down):
        for j in range(i + 1, min(i + count, len(down) - 1) + 1):
            b = down[j]
            e = np.linalg.norm(x[a] - x[b], axis=1).mean() + np.linalg.norm(v[a] - v[b], axis=1).mean() * 0.5 - 0.006 * (j - i)
            if best is None or e < best[0]:
                best = (e, down[i:j + 1])
    if best is None:
        raise ValueError("no two steps of the left foot in it")
    return best[1]


def take(path, kind="shot", tag="other", src="", cut=()):
    r, pos, fps = convert(path)
    M.FPS = S13.FPS = fps
    r = P.settle(r, fps)
    if cut:
        a, b = (int(round(x * fps)) for x in cut)
        r, pos = r[a:b + 1], pos[a:b + 1]
    if kind in ("shot", "stand"):
        c = P.finish(r, pos, fps, src, LIC, look="look", tag=tag, loop=kind == "stand")
    elif kind == "climb":      # steps and ledges are where Kimodo puts them, only the first one is ours
        r, pos = M.straighten(r, pos, "look")
        pos, ank, con = M.feet(r, pos - E_(0, 0.011, 0), ground=False)
        return P.human_joints(dict(r=r, pos=pos, ank=ank, con=con, vel=np.zeros(3), loop=False, fps=fps, src=src, lic=LIC, tag=tag))
    elif kind in ("down", "up"):      # who lies has no soles to find the ground by; Kimodo knows where it is
        if kind == "up":      # who lies looks nowhere: it counts where they look once they stand
            r, pos = M.turn(r, pos, -np.median(M.heading(r[-8:])))
            pos = pos - pos[0] * [1, 0, 1]
        else:
            r, pos = M.straighten(r, pos, "look")
        pos, ank, con = M.feet(r, pos - E_(0, 0.011, 0), ground=False)      # its people stand that much above it on our legs
        c = dict(r=r, pos=pos, ank=ank, con=con, vel=np.zeros(3), loop=False, fps=fps, src=src, lic=LIC, tag=tag)
        c = P.human_joints(c)
        return out_of_the_floor(on_the_floor(c, upright=False)) if kind == "up" else on_the_floor(c)
    else:
        r = S13.flat_feet(r, pos)
        r, pos = M.straighten(r, pos)
        s = strides(r, pos)
        r, pos, vel = M.close_cut(r, pos, s[0], s[-1])
        r, pos, ank, con = S13.plant(r, pos, vel, True)
        c = dict(r=r, pos=pos, ank=ank, con=con, vel=vel, loop=True, fps=fps, src=src, lic=LIC, tag=tag, strides=[int(k - s[0]) for k in s])
    return P.human_joints(P.own_legs(c, fps))


def samples(part=""):
    """name -> files that came back from Kimodo"""
    o = {}
    for n in ASK:
        d = os.path.join(HOME, n)
        l = [os.path.join(d, f) for f in sorted(os.listdir(d))] if os.path.isdir(d) else [d + ".npz"] if os.path.exists(d + ".npz") else []
        l = [f for f in l if f.endswith(".npz")] or [f for f in l if f.endswith(".bvh")]
        if l and part in n:
            o[n] = l
    if not o:
        raise SystemExit("Nothing%s in %s. First: python s17_kimodo.py ask" % (" like " + part if part else "", HOME))
    return o


def number(path):
    m = re.search(r"_(\d+)\.\w+$", path)
    return int(m[1]) if m else 0


def make(wanted):
    """{name in the library: (name in ASK, file, from, to)} -> clips"""
    out = {}
    for k, (n, f, *cut) in wanted.items():
        try:
            out[k] = take(f, *ASK[n][2:4], src="Kimodo %s %d" % (n, number(f)), cut=cut)
        except ValueError as e:
            print("  %s left out: %s" % (k, e))
    return P.own_shoulders(out) if out else out


def ask():
    """One line for every motion. The text model of Kimodo is big: kimodo_textencoder in a second window keeps it loaded."""
    os.makedirs(HOME, exist_ok=True)
    l = ['kimodo_gen "%s" --model %s --duration %.1f --num_samples %d --seed %d --output %s' % (t, MODEL, s, *(more or (SAMPLES, 100 + i)), n) for i, (n, (t, s, _, _, *more)) in enumerate(ASK.items())]
    with open(HOME + "/ask.cmd", "w", newline="\r\n") as fh:
        fh.write("\n".join(["@echo off", 'cd /d "%~dp0"'] + [x + " || exit /b 1" for x in l]) + "\n")
    with open(HOME + "/ask.sh", "w", newline="\n") as fh:
        fh.write("\n".join(["#!/bin/sh", "set -e", 'cd "$(dirname "$0")"'] + l) + "\n")
    print("%d lines: %s/ask.cmd and ask.sh" % (len(l), HOME))


def slide(path):
    """How fast a foot moves while Kimodo itself says that it stands, in cm/s, before anything is mended."""
    with np.load(path, allow_pickle=False) as z:
        X, c = z["posed_joints"], z["foot_contacts"].astype(bool)
    names, v = SOMA[X.shape[1]], []
    part = ["Foot", "ToeBase", "ToeEnd"][:c.shape[1] // 2]      # files know the tip of the toes as well, the examples do not
    for k, b in enumerate(_both(part)):
        s = np.linalg.norm(np.diff(X[:, names.index(b)], axis=0), axis=1) * FPS * 100
        v.append(s[c[1:, k] & c[:-1, k]])
    v = np.concatenate(v)
    return v.mean() if len(v) else 0.0


def look(part=""):
    import joint_check as J
    l = samples(part)
    clips = make({(n, f): (n, f) for n in l for f in l[n]})
    for n in l:
        print('%s: "%s"' % (n, ASK[n][0]))
        for f in l[n]:
            c = clips.get((n, f))
            if not c:
                continue
            q, bad = c["r"], []
            for k, v in J.angles(q).items():
                over = np.maximum(v - J.LIMITS[k][1] - J.ROOM, J.LIMITS[k][0] - J.ROOM - v).max(1)
                if (over > 0).mean() > 0.01:
                    bad.append("%s +%.0f (%.0f %%)" % (k, over.max(), 100 * (over > 0).mean()))
            fast = np.degrees(2 * np.arccos(np.abs((q[1:, 1:] * q[:-1, 1:]).sum(-1)).clip(0, 1))).max() * c["fps"]
            way = "%.2f m/s, strides: %d" % (np.linalg.norm(c["vel"]), len(c["strides"]) - 1) if c["loop"] else "%.2f m of way" % np.linalg.norm((c["pos"][-1] - c["pos"][0]) * [1, 0, 1])
            print("  %d  %4.1f s  %s  feet slid %s  fastest joint %.0f deg/s  beyond joints: %s" % (
                number(f), (len(q) - 1) / c["fps"], way, "%.1f cm/s" % slide(f) if f.endswith(".npz") else "?", fast, ", ".join(bad) or "none"))


def add(clips, path):
    """app/data/motion.mwd and these clips, written to path. The first recordings stay as they are; what came from Kimodo and from
    s18_later.py before makes way (it always lies at the end of the file)."""
    from s18_later import NAMES
    b = open(OUT + "/motion.mwd", "rb").read()
    n = 8 + struct.unpack("<I", b[4:8])[0]
    w = M.Writer()
    w.head = json.loads(b[8:n])
    all_ = w.head["clips"]
    old = [k for k, c in all_.items() if c["source"].startswith("Kimodo") or k in NAMES]
    w.off = min([all_[k]["turns"][0] for k in old], default=len(b) - n)
    w.blob = [b[n:n + w.off]]
    for k in old:
        del all_[k]
    for k, c in clips.items():
        if k in all_:
            raise SystemExit("%s is the name of another motion already" % k)
        all_[k] = M.entry(w, k, c)
    w.save(path)


def keep():
    l = samples() if KEEP else {}
    wanted = {}
    for name, (n, k, *cut) in KEEP.items():
        f = next((f for f in l.get(n, ()) if number(f) == k), None)
        if not f:
            raise SystemExit("KEEP wants sample %d of %s, it is not in %s" % (k, n, HOME))
        wanted[name] = (n, f, *cut)
    import s18_later
    later, c = s18_later.make(), make(wanted)
    add({**later, **c}, OUT + "/motion.mwd")
    print(len(later), "later recordings,", len(c), "motions of Kimodo")


if __name__ == "__main__":
    what, part = (sys.argv[1:] + ["", ""])[:2]
    if what == "ask":
        ask()
    elif what == "look":
        look(part)
    elif what == "try":
        to = WORK + "/motion_kimodo.mwd"
        c = make({"%s_%d" % (n, number(f)): (n, f) for n, l in samples(part).items() for f in l})
        add(c, to)
        print("%d samples. To see them, set MENSCHEN_MOTION to this file and start the program." % len(c))
    elif what == "keep":
        keep()
        import s15_library
        s15_library.write_list()
    else:
        print(__doc__)

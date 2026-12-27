"""Folds: every cut garment is draped again with much finer points and a little too much cloth where clothes wrinkle
(elbow, cuff, waist, crotch, knee, ankle). The result moves the points of the garment and is left in
work/folds_<garment>.npz as a height for the map.

BLENDER=... python s08_folds.py <garment> [...]
"""
from s08_cloth import *
import subprocess

DO = {   # growth everywhere, growth in the zones, weight, stiffness
    "tshirt": (0.012, 0.075, 0.22, 0.15), "longsleeve": (0.012, 0.085, 0.22, 0.15), "tanktop": (0.006, 0.05, 0.2, 0.1),
    "shirt": (0.012, 0.085, 0.24, 0.3), "blouson": (0.010, 0.09, 0.4, 2.5), "vest": (0.004, 0.03, 0.4, 6.0), "chinos": (0.010, 0.07, 0.42, 2.0),
    "sweater": (0.008, 0.075, 0.4, 3.0), "jacket": (0.008, 0.07, 0.45, 6.0),
    "trousers": (0.014, 0.085, 0.4, 1.5), "jeans": (0.008, 0.075, 0.45, 3.0), "shorts": (0.012, 0.07, 0.4, 1.5),
}


def finer(v, t, data):
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    ue, inv = np.unique(e, axis=0, return_inverse=True)
    x, y, z = (inv.reshape(3, -1) + len(v))
    i, j, k = t.T
    f = np.concatenate([np.stack(q, 1) for q in ((i, x, z), (x, j, y), (z, y, k), (x, y, z))])
    up = lambda q: np.concatenate([q, (q[ue[:, 0]] + q[ue[:, 1]]) / 2])
    return up(v), f, [up(q) for q in data], ue


def run(name):
    z = dict(np.load(WORK + "/cloth_%s_cut.npz" % name))
    low, high, mass, bend = DO[name]
    a = z["attr"]
    keep = a[:, 4] < 0.5
    ids, inv = np.unique(z["weld"][keep], return_inverse=True)
    pts = np.where(keep)[0]
    first = np.zeros(len(ids), int)
    first[inv] = pts
    num = np.full(len(a), -1)
    num[pts] = inv
    t = num[z["tri"][keep[z["tri"]].all(1)]]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    x = z["x_male"][first].astype(float)
    b = a[first]
    y, f, arm, leg, isarm = b[:, 1], b[:, 3], b[:, 5], b[:, 6], b[:, 7]
    g = lambda q, m, s: np.exp(-((q - m) / s) ** 2)
    if name in ("trousers", "jeans", "chinos", "shorts"):
        grow = np.maximum.reduce([0.75 * g(leg, 1.0, 0.2) * (y < HIP - 60), SS(1.5, 1.85, leg) * (name != "shorts"), 0.55 * g(y, HIP - 30, 70)])
        pin = SS(HIP + 38, HIP + 58, y)
        cuff = (leg > 1.5) & (f < 14)
        pin = np.maximum(pin, 0.35 * cuff)
    else:
        el = (isarm > 0.5) * np.maximum(g(arm, 1.0, 0.3), 0.8 * SS(1.35, 1.8, arm))
        pit = 0.7 * g(isarm, 0.5, 0.3) * (y < jy("LeftUpperArm") - 20)
        grow = np.maximum.reduce([el, pit, 0.55 * SS(HIP + 190, HIP + 60, y) * (isarm < 0.5)])
        neck = (y > jy("LeftUpperArm") - 40) & (np.abs(b[:, 0]) < 120)
        pin = np.maximum(neck * SS(45, 20, f), ((isarm > 0.5) & (arm > 1.3)) * SS(24, 12, f))
        shoulder = SS(jy("LeftUpperArm") + 25, jy("LeftUpperArm") + 45, y)
        pin = np.maximum(pin, 0.12 * shoulder)
    e, _ = edges_of(t)
    L = lap(len(x), e)
    for _ in range(6):
        grow = grow + 0.5 * (L @ grow - grow)
    v, tf, (pin, grow), ue = finer(x, t, [pin, grow])
    r = np.random.default_rng(5)
    e2, _ = edges_of(tf)
    L2 = lap(len(v), e2)
    noise = r.normal(0, 1, len(v))
    for _ in range(6):
        noise = L2 @ noise
    n0 = vertex_normals(v, tf)
    start = v + n0 * (noise / noise.std())[:, None] * 0.6 * (1 - pin)[:, None]
    B = plain(BODY["male"])
    bf = np.r_[F, FH]
    used, bi = np.unique(bf, return_inverse=True)
    np.savez(WORK + "/folds_in_%s.npz" % name, v=start / 1000, f=tf, bv=B[used] / 1000, bf=bi.reshape(-1, 3), pin=pin, grow=np.clip(grow, 0, 1), low=low, high=high, mass=mass, bend=bend, frames=55)
    q = subprocess.run([os.environ["BLENDER"], "-b", "--factory-startup", "--python-exit-code", "1", "--python", os.path.join(os.path.dirname(os.path.abspath(__file__)), "folds_bl.py"), "--",
                        WORK + "/folds_in_%s.npz" % name, WORK + "/folds_out_%s.npy" % name], capture_output=True, text=True)
    if q.returncode:
        sys.exit(q.stdout[-2500:] + q.stderr[-1500:])
    s = np.load(WORK + "/folds_out_%s.npy" % name) * 1000.0
    for _ in range(2):
        s = s + 0.4 * (L2 @ s - s)
    d = s - v
    h = (d * n0).sum(1)
    print(name, "points", len(v), "height mm p1 p50 p99", np.percentile(h, [1, 50, 99]).round(1), "moved max", np.linalg.norm(d, axis=1).max().round(1), flush=True)
    np.savez(WORK + "/folds_%s.npz" % name, v=v, s=s, f=tf, h=h, ue=ue, first=first, num=num, nc=len(x))


if __name__ == "__main__":
    for n in sys.argv[1:] or DO:
        run(n)

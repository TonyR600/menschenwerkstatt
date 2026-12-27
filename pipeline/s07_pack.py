"""Collects the grown hair in app/data/hair.mwd (same container as body.mwd) and draws the lash and strand maps."""
from s04_data import Writer
import s07_hair as H
from s07_hair import *
from PIL import Image, ImageDraw
from s05_skin import save

STEP = 0.02     # mm per unit
ORG = np.array([0, 660.0, 50.0])
Q = lambda p: np.clip(np.round((p - ORG) / STEP), -32767, 32767).astype("<i2")


def lash_map(n=2048):
    r = np.random.default_rng(2)
    im = Image.new("L", (n * 2, n * 2))
    d = ImageDraw.Draw(im)
    N = n * 2
    rows = [(0.012, 0.152, 1), (0.178, 0.318, 1), (0.344, 0.484, 1), (0.514, 0.654, 0), (0.68, 0.82, 0), (0.846, 0.986, 0)]
    for side in (0, 1):
        for a, b, up in rows:
            u0, u1 = (0.012, 0.49) if side == 0 else (0.51, 0.988)
            cnt = int(r.integers(30, 36) if up else r.integers(16, 20))
            for i in range(cnt):
                x = (i + r.uniform(0.1, 0.9)) / cnt
                outer = 1 - x if side == 0 else x     # towards the temple
                L = (0.50 + 0.36 * outer * (1.15 - outer * 0.45) + r.normal(0, 0.05)) if up else (0.36 + 0.2 * outer + r.normal(0, 0.05))
                if min(x, 1 - x) < 0.05:
                    L *= 0.6
                lean = (0.10 + 0.45 * (outer - 0.35)) * (-1 if side == 0 else 1) + r.normal(0, 0.10)
                bend = r.normal(0, 0.10) + lean * 0.4
                t = np.linspace(0, 1, 14)
                X = (u0 + x * (u1 - u0)) + (lean * t + bend * t ** 2) * (b - a) * L
                Y = a + 0.004 + t * L * (b - a)
                X = np.clip(X, u0 + 0.002, u1 - 0.002)
                w = (7.5 if up else 5.2) * r.uniform(0.75, 1.15)
                for j in range(13):
                    ww = max(1, int(round(w * (1 - t[j]) ** 0.7 + 1.0)))
                    d.line([X[j] * N, Y[j] * N, X[j + 1] * N, Y[j + 1] * N], fill=255, width=ww)
    a = np.asarray(im.resize((n, n), Image.BOX)).astype(np.float32) / 255
    save("lash.png", np.repeat(a[..., None], 3, 2))


def strand_map(n=1024):
    """Atlas for hair cards: eight locks side by side. R brightness per hair, G root to tip, B depth, A cover."""
    r = np.random.default_rng(12)
    out = np.zeros((n, n, 4), np.float32)
    out[..., 0] = 0.5
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    out[..., 1] = y
    w = n // 8
    for c in range(8):
        dens = [70, 60, 52, 46, 38, 30, 20, 12][c]
        order = r.permutation(dens)
        for i in order:
            x0 = r.uniform(0.10, 0.90)
            amp, f, ph = r.uniform(0.0, 0.05), r.uniform(0.5, 1.6), r.uniform(0, 6.28)
            end = r.uniform(0.72, 1.0)
            tip = 0.5 + (x0 - 0.5) * r.uniform(0.35, 1.05)
            Y = np.arange(n)
            t = Y / n
            X = (x0 * (1 - t ** 1.5) + tip * t ** 1.5 + amp * np.sin(t * 6.28 * f + ph) * t) * w
            hw = r.uniform(0.8, 1.7) * np.clip((end - t) / 0.25, 0, 1) ** 0.6
            br, dp = r.uniform(0.25, 0.8), r.random()
            for k in range(-3, 4):
                xi = np.floor(X).astype(int) + k
                cov = np.clip(hw - np.abs(xi + 0.5 - X) + 0.5, 0, 1)
                ok = (cov > 0) & (xi >= 1) & (xi < w - 1)
                yy, xx = Y[ok], xi[ok] + c * w
                a = cov[ok]
                old = out[yy, xx]
                shade = br * (1 - 0.35 * (np.abs(xi[ok] + 0.5 - X[ok]) / 2))
                out[yy, xx, 0] = old[:, 0] * (1 - a) + shade * a
                out[yy, xx, 2] = old[:, 2] * (1 - a) + dp * a
                out[yy, xx, 3] = np.maximum(old[:, 3], a)
    save("hair_cards.png", out)
    # relief of the single hairs, so that light breaks on them
    from scipy.ndimage import gaussian_filter
    h = gaussian_filter((out[..., 2] * 0.6 + out[..., 0] * 0.8) * out[..., 3], (6, 0.7))
    g = np.gradient(h, axis=1) * 5.0
    n = np.stack([-g, np.zeros_like(g), np.ones_like(g)], -1)
    save("hair_cards_normal.png", n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5)


def hold(root):
    """0..1: how long hair stays at a point when it gets thinner. Below 0.2: between the young and the grown hairline."""
    a = angle(root)
    line, young = np.interp(a, HL_A, HL_Y), np.interp(a, HL_A, HL_YOUNG)
    front = np.clip((root[:, 1] - line) / 60, 0, 1) * 0.5 + 0.5 * smoothstep(125, 10, root[:, 2])
    crown = np.linalg.norm((root - [0, 852, -2]) / [48, 60, 42], axis=1)
    order = 0.2 + 0.8 * np.minimum(front * 1.6, crown * 0.8 + 0.12)
    order = np.clip(order, 0, 1)
    order = order + (1 - order) * smoothstep(818, 788, root[:, 1])
    between = (root[:, 1] < line + 2) & (line - young > 1.5) & (root[:, 2] > CZ)
    t = np.clip((root[:, 1] - young) / np.maximum(line - young, 1.0), 0, 1)
    return np.where(between, 0.02 + 0.17 * t, order)


def main():
    w = Writer()
    w.head["step"], w.head["origin"] = STEP / 1000, (ORG / 1000).tolist()
    surf = np.unique(np.r_[M.surf["head"]["point"], M.surf["body"]["point"]])
    tree = cKDTree(B[surf])
    hi = np.zeros((0, 3))
    styles = {}
    for name in STYLES:
        z = np.load(WORK + "/hair_%s.npz" % name)
        P, h = z["P"].astype(float), z["height"]
        n, k, _ = P.shape
        o = np.random.default_rng(7).permutation(n)      # any first part of the list is an even thinning
        P, h, g = P[o], h[o], z["group"][o]
        root = P[:, 0]
        hi = np.r_[hi, P.reshape(-1, 3)]
        order = hold(root) + np.random.default_rng(9).normal(0, 0.012, n)
        st = {"n": n, "k": k, "pos": w.add(Q(P)), "height": w.add(np.clip(h * 4, 0, 255).astype(np.uint8)), "root": w.add(surf[tree.query(root)[1]].astype("<u2")),
              "lock": w.add((g % 65536).astype("<u2")), "bald": w.add((np.clip(order, 0.004, 1) * 255).astype(np.uint8))}
        if "cards" in z:
            c = z["cards"].astype(float)
            st["cards"] = [c.shape[0], c.shape[1], w.add(Q(c)), w.add(np.round(z["side"] * 127).astype(np.int8)), w.add(surf[tree.query(c[:, 0])[1]].astype("<u2"))]
        styles[name] = st
    w.head["styles"] = styles
    # lattice that carries hair along when the head changes shape
    cell = 20.0
    lo = np.floor(np.percentile(hi, 0.0, 0) / cell) * cell - cell
    dim = (np.ceil((hi.max(0) - lo) / cell) + 2).astype(int)
    g = np.stack(np.meshgrid(*[np.arange(d) for d in dim], indexing="ij"), -1).reshape(-1, 3) * cell + lo
    d, i = tree.query(g, k=8)
    ww = 1 / (d + 6.0) ** 3
    ww /= ww.sum(1, keepdims=True)
    w.head["lattice"] = {"lo": (lo / 1000).tolist(), "cell": cell / 1000, "dim": dim.tolist(), "ids": w.add(surf[i].astype("<u2")), "w": w.add(np.round(ww * 65535).astype("<u2"))}
    print("lattice", dim)
    # face hair: every point hangs on three skin points
    z = np.load(WORK + "/hair_face.npz")
    face = {}
    from s07_hair import BROWS
    for s in [k + "_" + e for k in BROWS for e in "lr"]:
        P, ids, wt = z["brow_%sp" % s], z["brow_%si" % s], z["brow_%sw" % s]
        off = P - (B[ids] * wt[..., None]).sum(2)
        face["brow_" + s] = {"n": P.shape[0], "k": P.shape[1], "ids": w.add(ids.astype("<u2")), "w": w.add(np.round(np.clip(wt, 0, 1) * 65535).astype("<u2")), "off": w.add(np.round(off / STEP).astype("<i2"))}
    P, ids, wt = z["beard"], z["beard_i"], z["beard_w"]
    o = np.random.default_rng(3).permutation(len(P))
    P, ids, wt = P[o], ids[o], wt[o]
    r0 = (B[ids] * wt[..., None]).sum(1)
    face["beard"] = {"n": len(P), "k": P.shape[1], "ids": w.add(ids.astype("<u2")), "w": w.add(np.round(wt * 65535).astype("<u2")), "off": w.add(np.round((P - r0[:, None]) / STEP).astype("<i2")), "zone": w.add(z["beard_zone"][o].astype(np.uint8))}
    w.head["face"] = face
    # scalp cover per skin point, for the dark ground under the hair
    s = scalp(B)
    s[M.h["count"][1]:] *= B[M.h["count"][1]:, 1] > 600
    w.head["scalp"] = w.add(np.clip(np.round(s * 255), 0, 255).astype(np.uint8))
    w.head["hold"] = w.add(np.clip(np.round(hold(B) * 255), 0, 255).astype(np.uint8))
    # rim of the lids where the lashes stand: 255 upper lid, less on the lower one
    pt = np.unique(M.surf["lash"]["point"])
    hd = np.unique(M.surf["head"]["point"])
    d, i = cKDTree(B[hd]).query(B[pt])
    foot = pt[d < 0.35]
    eye = B[np.unique(M.surf["eye"]["point"])]
    mid = np.stack([eye[eye[:, 0] < 0].mean(0), eye[eye[:, 0] > 0].mean(0)])
    d, i = cKDTree(B[foot]).query(B[hd])
    up = B[hd][:, 1] > mid[(B[hd][:, 0] > 0).astype(int), 1] - 1.0
    rim = np.zeros(len(B))
    rim[hd] = np.exp(-(d / 0.8) ** 2) * np.where(up, 1.0, 0.45)
    print("lash feet", len(foot), "rim points", (rim > 0.3).sum())
    # nostrils, ears, below the chin: how much light gets there
    if not os.path.exists(WORK + "/light.npy") or "light" in sys.argv:
        import subprocess
        np.savez(WORK + "/light_in.npz", v=B, f=skin_mesh(), n=vertex_normals(B, skin_mesh()), i=surf)
        subprocess.run([os.environ["BLENDER"], "-b", "--factory-startup", "--python", os.path.join(os.path.dirname(os.path.abspath(__file__)), "light_bl.py"), "--", WORK + "/light_in.npz", WORK + "/light.npy"], check=True, capture_output=True)
    li = np.ones(len(B))
    li[surf] = np.load(WORK + "/light.npy")
    w.head["light"] = w.add(np.clip(np.round(li * 255), 0, 255).astype(np.uint8))
    w.head["rim"] = w.add(np.round(rim * 255).astype(np.uint8))
    # gums and teeth must not come through the skin: nearest outer skin point and how deep they lie below it
    n = vertex_normals(B, skin_mesh())
    inner = np.unique(np.r_[M.surf["mouth"]["point"], M.surf["teeth"]["point"]])
    lipy = B[inner][:, 1]
    out = hd[(n[hd][:, 2] > 0.2) & (B[hd][:, 2] > 95) & (B[hd][:, 1] > 610) & (B[hd][:, 1] < 705)]
    d, i = cKDTree(B[out]).query(B[inner])
    q = out[i]
    depth = ((B[q] - B[inner]) * n[q]).sum(1)
    ok = (d < 16) & (depth > 1.0) & (depth > d * 0.6)
    print("guarded points", ok.sum(), "depth", np.percentile(depth[ok], [0, 10, 50]))
    w.head["guard"] = w.add(np.stack([inner[ok], q[ok], np.round(np.minimum(depth[ok], 3.0) * 1000)], 1).astype("<u2"))
    w.save(OUT + "/hair.mwd")


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a or "maps" in a:
        lash_map()
        strand_map()
    if not a or "data" in a:
        main()

"""Step 5: skin maps. Colour variation comes from the CC0 MakeHuman skins, split into melanin, blood and lightness,
so any skin tone can be mixed later. Pores, creases and wrinkles are computed here.

python s05_skin.py head|body|wrinkles|region [size]
"""
from common import *
from raster import *
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.spatial import cKDTree
import scipy.sparse as sp
import sys
from s03_template import uv_charts

TEX = os.path.join(REPO, "app", "addons", "menschen", "tex")
os.makedirs(TEX, exist_ok=True)
Image.MAX_IMAGE_PIXELS = None
EM = np.array([0.42, 0.78, 1.12])   # how strongly melanin darkens linear red, green, blue
EH = np.array([0.12, 0.95, 0.72])   # the same for blood
RANGE_M, RANGE_H, RANGE_L = 1.2, 1.2, 0.8


def layout(mat_id):
    t = np.load(WORK + "/template.npz")
    f, fuv, mat, uv = t["f"], t["fuv"], t["fmat"], t["uv"].copy()
    uv[:, 1] = 1 - uv[:, 1]
    s = mat == mat_id
    tri, tuv, _ = triangulate([list(p[p >= 0]) for p in f[s]], [list(p[p >= 0]) for p in fuv[s]])
    return t["v"], tri, tuv, uv


def maps(mat_id, size):
    """Position (mm) and normal per texel."""
    v, tri, tuv, uv = layout(mat_id)
    ti, ba = rasterize(uv, tuv, size)
    ntri = np.concatenate([layout(m)[1] for m in (0, 1)])
    n = vertex_normals(v, ntri)
    m = ti >= 0
    pos = spread(tri, ba, ti, v.astype(np.float32) * 1000)
    nor = spread(tri, ba, ti, n.astype(np.float32))
    return pos, nor, m, ti, ba, tri


def lin(x):
    x = x / 255.0
    return np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)


def save(name, a):
    Image.fromarray(np.clip(np.round(a * 255), 0, 255).astype(np.uint8)).save(TEX + "/" + name, compress_level=6)
    print(name, a.shape, "%.1f MB" % (os.path.getsize(TEX + "/" + name) / 1e6))


def mh_uv_of_scan():
    T = sp.load_npz(WORK + "/T.npz")
    mh = np.load(WORK + "/mh.npz")
    b = mh["group"] == "body"
    mf, mft = mh["f"][b], mh["ft"][b]
    ch = uv_charts(mft, len(mh["vt"]))
    main_c = ch[mft[(mf == 294).any(1)][0, 0]]
    vuv = np.zeros((19158, 2))
    for c in sorted(np.unique(ch[mft[:, 0]]), key=lambda c: c == main_c):
        k = ch[mft[:, 0]] == c
        vuv[mf[k].ravel()] = mh["vt"][mft[k].ravel()]
    q = T @ vuv
    q[:, 1] = 1 - q[:, 1]
    return q


SKINS = ["young_caucasian_female/young_lightskinned_female_diffuse", "young_caucasian_male/young_lightskinned_male_diffuse", "young_asian_female/young_lightskinned_female_diffuse3",
         "young_asian_male/young_lightskinned_male_diffuse3", "middleage_caucasian_female/middleage_lightskinned_female_diffuse", "middleage_caucasian_male/middleage_lightskinned_male_diffuse"]


def split(c, ref):
    """Linear colour against a reference to melanin, blood, lightness."""
    d = np.log(np.maximum(c, 0.004) / ref)
    A = np.stack([-EM, -EH, np.ones(3)], 1)
    return d @ np.linalg.inv(A).T


def tone_mean(sampler, mask):
    acc = 0
    for n in SKINS:
        im = lin(np.asarray(Image.open(MHSYS + "/skins/" + n + ".png").convert("RGB")).astype(np.float32)).astype(np.float32)
        c = sampler(im)
        ref = np.median(c[mask][::17], 0)
        acc = acc + split(c, ref) / len(SKINS)
    return acc


def smooth_in(a, m, s):
    w = gaussian_filter(m.astype(np.float32), s) + 1e-6
    return np.stack([gaussian_filter(np.where(m, a[..., k], 0), s) / w for k in range(a.shape[2])], 2)


def inpaint(a, hole, m):
    """Fill marked areas from around, coarse to fine."""
    good = m & ~hole
    out = a.copy()
    for s in (60, 24, 9):
        f = smooth_in(a, good, s)
        w = gaussian_filter(good.astype(np.float32), s)
        k = hole & (w > 0.02)
        out[k] = f[k]
    return out


def encode_tone(t):
    return np.stack([t[..., 0] / RANGE_M / 2 + 0.5, t[..., 1] / RANGE_H / 2 + 0.5, t[..., 2] / RANGE_L / 2 + 0.5], 2)


def head_tone(size=2048):
    pos, nor, m, ti, ba, tri = maps(0, size)
    q = spread(tri, ba, ti, mh_uv_of_scan().astype(np.float32))
    t = tone_mean(lambda im: sample(im, q[..., 0], q[..., 1]), m)
    t = (t + t[:, ::-1]) / 2
    # where the old texture had its border under the chin: replace
    jump = np.hypot(*np.gradient(q[..., 0])) + np.hypot(*np.gradient(q[..., 1]))
    cut = distance_transform_edt(~((jump > 12 / size) & m & (np.arange(size)[:, None] > size * 0.6))) < size * 0.02
    v = np.arange(size)[:, None] / size
    u = np.arange(size)[None, :] / size
    neck = v > 0.72
    t = inpaint(t, cut | (cut[:, ::-1]), m)
    # painted hair and beard shade out: hairline zone keeps only its smooth part
    y, z = pos[..., 1], pos[..., 2]
    # lips drawn from the geometry (outer lip border = landmarks 48..59)
    lips = lip_mask(size)
    fine = t - smooth_in(t, m, size * 0.012)
    low = smooth_in(t, m, size * 0.028)
    far = smooth_in(t, m & (lips < 0.02), size * 0.05)
    hairzone = np.clip((0.19 - v) / 0.09, 0, 1) + np.clip((np.abs(u - 0.5) - 0.30) / 0.06, 0, 1) * (v < 0.3)
    hairzone = gaussian_filter(np.clip(hairzone, 0, 1) * np.ones((size, size)), size * 0.01)[..., None]
    ear = ((np.abs(u - 0.5) > 0.385) & (v > 0.3) & (v < 0.56))[..., None]
    back = np.clip((np.abs(u - 0.5) - 0.405) / 0.03, 0, 1) * np.ones((size, 1)) * (1 - ((np.abs(u - 0.5) < 0.46) & (v > 0.3) & (v < 0.56)))
    hairzone = np.maximum(hairzone, gaussian_filter(back, size * 0.006)[..., None])
    far = far * (1 - 0.8 * hairzone)
    out = low * (1 - hairzone) + far * hairzone
    out = np.where(ear, low, out)
    # lips: even blood colour instead of the painted make-up
    out = out * (1 - lips[..., None]) + far * lips[..., None]
    out[..., 2] = np.clip(out[..., 2], -0.12, 0.12) * 0.5   # painted light and shade
    out[..., 0] = np.clip(out[..., 0], -0.35, 0.35) * 0.75
    out[..., 1] = np.clip(out[..., 1], -0.5, 0.6)
    # anatomical colour zones: more blood on cheeks, nose, ears, chin; yellower forehead; bluish under the eyes
    g = lambda cu, cv, su, sv: np.exp(-(((np.abs(u - 0.5) - cu) / su) ** 2 + ((v - cv) / sv) ** 2))
    out[..., 1] += 0.16 * g(0.17, 0.43, 0.09, 0.075) + 0.24 * g(0.0, 0.405, 0.05, 0.05) + 0.12 * g(0.065, 0.44, 0.03, 0.03) + 0.10 * g(0, 0.69, 0.07, 0.04) - 0.10 * g(0, 0.12, 0.25, 0.06)
    out[..., 1] += 0.18 * g(0.43, 0.41, 0.05, 0.12)
    out[..., 0] += 0.13 * g(0.135, 0.31, 0.07, 0.022) + 0.05 * g(0, 0.12, 0.3, 0.08)
    out[..., 1] += 0.10 * g(0.135, 0.30, 0.06, 0.018) + 0.2 * g(0.1, 0.287, 0.012, 0.01)
    # mottling at several scales, in space so it does not stretch
    for scale, am, ah in ((14, .02, .025), (5, .022, .03), (1.9, .035, .045), (0.8, .035, .045)):
        out[..., 0] += am * noise3(pos / scale, 11 + int(scale * 10)) * m
        out[..., 1] += ah * noise3(pos / scale, 77 + int(scale * 10)) * m
    # moles and freckle seeds: small brown dots, few and irregular
    rng = np.random.default_rng(5)
    P = pos[m]
    c = P[rng.choice(len(P), 90)]
    d, i = cKDTree(c).query(P, distance_upper_bound=2.5, workers=6)
    r = rng.uniform(0.18, 0.55, len(c)) * rng.choice([1, 1, 1, 1.7], len(c))
    s = rng.uniform(0.15, 0.8, len(c))
    ok = np.isfinite(d)
    dot = np.zeros(len(P), np.float32)
    dot[ok] = s[i[ok]] * np.clip((r[i[ok]] - d[ok]) / 0.15 + 0.5, 0, 1)
    a = out[..., 0]
    a[m] += dot
    out[..., 0] = a
    out = out.astype(np.float32)
    save("head_tone.png", pad(np.dstack([encode_tone(out), freckle_map(pos, m)]), m))


def freckle_map(pos, m):
    """Cover of freckles when a person has many: round spots of many sizes, denser in some places."""
    P = pos[m]
    o = np.zeros(len(P), np.float32)
    for gap, lo, hi, seed in ((2.6, 0.25, 0.75, 21), (1.7, 0.15, 0.42, 22), (5.5, 0.4, 1.2, 23)):
        rng = np.random.default_rng(seed)
        d1, d2, i, n = cells(P, gap, seed)
        r = rng.uniform(lo, hi, n).astype(np.float32)[i]
        s = (rng.random(n).astype(np.float32) ** 1.6)[i]
        o = np.maximum(o, s * np.clip((r - d1) / 0.22 + 0.5, 0, 1))
    out = np.zeros(m.shape, np.float32)
    out[m] = o * np.clip(0.6 + 0.6 * noise3(P / 11, 24), 0.15, 1.0)
    return out


def lip_mask(size):
    """Red of the lips from the scan landmarks, soft at the border."""
    from PIL import ImageDraw
    up = [(0.383, 0.5615), (0.402, 0.531), (0.424, 0.507), (0.447, 0.4945), (0.469, 0.4885), (0.485, 0.4895), (0.5, 0.4935)]
    lo = [(0.5, 0.641), (0.47, 0.6405), (0.444, 0.634), (0.422, 0.622), (0.404, 0.604), (0.391, 0.583)]
    poly = up + [(1 - a, b) for a, b in up[::-1]] + [(1 - a, b) for a, b in lo[::-1]] + lo
    k = 2
    im = Image.new("L", (size * k, size * k))
    ImageDraw.Draw(im).polygon([(a * size * k, b * size * k) for a, b in poly], fill=255)
    a = np.asarray(im.resize((size, size), Image.BOX)).astype(np.float32) / 255
    return gaussian_filter(a, size * 0.0022)


def noise3(p, seed):
    """Smooth value noise in space, about -1..1."""
    shape = p.shape[:-1]
    p = p.reshape(-1, 3).astype(np.float32)
    rng = np.random.default_rng(seed)
    tab = rng.uniform(-1, 1, 65536).astype(np.float32)
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    r = np.zeros(len(p), np.float32)
    h = lambda a, b, c: tab[(a * 73856093 ^ b * 19349663 ^ c * 83492791) & 65535]
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                r += w * h(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return (r * 1.6).reshape(shape)


def cells(P, spacing, seed, squash=None):
    """Distances to the two nearest cell points (random points on the surface, evenly spread)."""
    rng = np.random.default_rng(seed)
    Q = P if squash is None else P * squash
    # thinning by a grid gives an even but irregular spread
    k = np.floor(Q / (spacing * 0.8) + rng.uniform(0, 1, 3)).astype(np.int64)
    key = k[:, 0] * 73856093 ^ k[:, 1] * 19349663 ^ k[:, 2] * 83492791
    order = rng.permutation(len(Q))
    _, first = np.unique(key[order], return_index=True)
    c = Q[order[first]] + rng.normal(0, spacing * 0.12, (len(first), 3)).astype(np.float32)
    d, i = cKDTree(c).query(Q, k=2, workers=6)
    return d[:, 0].astype(np.float32), d[:, 1].astype(np.float32), i[:, 0], len(c)


def to_normal(h, pos, m, gain=1.0):
    """Height (mm) to tangent space normal; texel size from the position map."""
    du = np.linalg.norm(np.gradient(pos, axis=1), axis=2)
    dv = np.linalg.norm(np.gradient(pos, axis=0), axis=2)
    lim = 400.0 / pos.shape[0]
    du = np.clip(gaussian_filter(np.minimum(du, lim * 3), 3), 0.004, None)
    dv = np.clip(gaussian_filter(np.minimum(dv, lim * 3), 3), 0.004, None)
    hx = np.gradient(h, axis=1) / du * gain
    hy = np.gradient(h, axis=0) / dv * gain
    n = np.stack([-hx, hy, np.ones_like(h)], 2)  # texture v runs down, normal maps have green up
    n[~m] = (0, 0, 1)
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def detail(which, size=4096):
    pos, nor, m, *_ = maps(0 if which == "head" else 1, size)
    P = pos[m]
    v, u = np.where(m)
    u, v = u / size, v / size
    h = np.zeros(len(P), np.float32)
    ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    if which == "head":
        au = np.abs(u - 0.5)
        g = lambda cu, cv, su, sv: np.exp(-(((au - cu) / su) ** 2 + ((v - cv) / sv) ** 2))
        lips = lip_mask(size)[m]
        big = np.clip(1.0 * g(0.0, 0.40, 0.075, 0.08) + 0.95 * g(0.12, 0.42, 0.085, 0.085) + 0.45 * g(0, 0.69, 0.12, 0.06) + 0.4 * g(0, 0.14, 0.2, 0.07), 0, 1) * (1 - lips)
        lid = np.clip(g(0.135, 0.283, 0.095, 0.03), 0, 1)
        # pores: round pits, larger ones on nose and inner cheeks
        d1, d2, i1, n1 = cells(P, 1.15, 1)
        rng = np.random.default_rng(2)
        dep = rng.uniform(0.2, 1.0, n1).astype(np.float32)[i1]
        rad = rng.uniform(0.16, 0.34, n1).astype(np.float32)[i1]
        h -= np.exp(-(d1 / rad) ** 2) * dep * 0.10 * (0.35 + 1.0 * big) * (1 - lips) * (1 - lid * 0.8)
        # fine relief: polygon furrows between the pores
        f1, f2, j, n2 = cells(P, 0.62, 3)
        h -= np.exp(-((f2 - f1) / 0.11) ** 2) * 0.017 * (1 - lips) * (1 + 0.5 * lid)
        f1, f2, j, n2 = cells(P, 1.7, 4)
        h -= np.exp(-((f2 - f1) / 0.22) ** 2) * 0.030 * (1 - lips)
        # lips: creases running from the mouth line outwards
        L = lips > 0.02
        if L.any():
            f1, f2, j, n2 = cells(P[L], 0.95, 7, np.array([1.0, 0.13, 0.13], np.float32))
            e1, e2, j, n3 = cells(P[L], 0.45, 8, np.array([1.0, 0.2, 0.2], np.float32))
            h[L] -= (np.exp(-((f2 - f1) / 0.2) ** 2) * 0.075 + np.exp(-((e2 - e1) / 0.12) ** 2) * 0.025) * lips[L]
        # skin is not a sphere: gentle unevenness
        h += (0.085 * noise3(P / 3.6, 21) + 0.055 * noise3(P / 2.0, 25) + 0.032 * noise3(P / 1.1, 22)) * (1 - lips) * (1 - 0.6 * lid)
        # neck rings
        for vv, am in ((0.862, 0.16), (0.925, 0.12)):
            line = vv + 0.012 * np.cos((u - 0.5) * 9) + 0.004 * noise3(P / 16, 31)
            h -= am * np.exp(-((v - line) / 0.0028) ** 2) * ss(0.02, 0.2, 0.5 - au)
    else:
        f1, f2, j, n2 = cells(P, 0.95, 3)
        h -= np.exp(-((f2 - f1) / 0.16) ** 2) * 0.022
        f1, f2, j, n2 = cells(P, 2.4, 4)
        h -= np.exp(-((f2 - f1) / 0.24) ** 2) * 0.018
        h += 0.05 * noise3(P / 4.0, 21) + 0.02 * noise3(P / 1.7, 22)
        h += hands(P, pos, nor, m)
    H = np.zeros((size, size), np.float32)
    H[m] = h
    H = pad(H, m)
    n = to_normal(H, pos, m)
    cav = np.zeros((size, size), np.float32)
    low = gaussian_filter(H, 6)
    cav[m] = np.clip(0.5 + (H - low)[m] * 9, 0, 1)
    out = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, cav], 2)
    out[~m] = (0.5, 0.5, 0.5)
    save(which + "_detail.png", pad(out, m))


def hands(P, pos, nor, m):
    """Creases over the finger joints, on both sides, from the skeleton of the base body."""
    J = json.load(open(WORK + "/joints.json"))
    h = np.zeros(len(P), np.float32)
    N = nor[m]
    for S in ("Left", "Right"):
        hand = np.array(J[S + "Hand"]) * 1000
        near = np.linalg.norm(P - hand, axis=1) < 260
        idx = np.where(near)[0]
        Q = P[idx]
        a = np.array(J[S + "IndexProximal"]) * 1000
        b = np.array(J[S + "LittleProximal"]) * 1000
        mid = np.array(J[S + "MiddleProximal"]) * 1000
        palm = np.cross(mid - hand, b - a)
        palm /= np.linalg.norm(palm)
        # palm normal points out of the palm: fingers bend towards it
        tip = np.array(J[S + "MiddleDistal"]) * 1000
        if (tip - mid) @ palm < 0:
            palm = -palm
        inner = (N[idx] @ palm) > 0
        for F in ("Thumb", "Index", "Middle", "Ring", "Little"):
            seg = ("Metacarpal", "Proximal", "Distal", "End") if F == "Thumb" else ("Proximal", "Intermediate", "Distal", "End")
            pts = [np.array(J[S + F + x]) * 1000 for x in seg]
            for k in (1, 2):
                ax = pts[k + 1] - pts[k - 1]
                ax /= np.linalg.norm(ax)
                r = Q - pts[k]
                t = r @ ax
                rad = np.linalg.norm(r - t[:, None] * ax, axis=1)
                sel = rad < 13
                w = np.clip((13 - rad) / 3, 0, 1)
                back = np.zeros(len(Q), np.float32)
                for off, am, wd in ((-3.4, .10, .45), (-1.9, .16, .5), (-0.5, .2, .55), (0.9, .17, .5), (2.3, .12, .45), (3.7, .07, .4)):
                    o = off + 0.35 * noise3(Q / 2.5, 40 + int(off * 10) + k)
                    back -= am * np.exp(-((t - o) / wd) ** 2)
                front = np.zeros(len(Q), np.float32)
                for off, am, wd in ((-0.9, .22, .5), (0.8, .25, .5)):
                    front -= am * np.exp(-((t - off - 0.2 * noise3(Q / 3, 60)) / wd) ** 2)
                h[idx] += np.where(sel, w * np.where(inner, front, back), 0)
    return h


def wrinkles(size=2048):
    """Two pictures with two normal maps each: forehead, frown | eyes, mouth."""
    pos, nor, m, *_ = maps(0, size)
    P = pos[m]
    V, U = np.where(m)
    U, V = U / size, V / size

    def layer(curves):
        h = np.zeros(len(P), np.float32)
        for pts, depth, width, two in curves:
            for side in ((0, 1) if two else (0,)):
                q = np.array([(1 - a, b) if side else (a, b) for a, b in pts])
                t = np.linspace(0, len(q) - 1, 220)
                from scipy.interpolate import CubicSpline
                cs = CubicSpline(np.arange(len(q)), q)(t)
                cs[:, 1] += 0.0016 * np.interp(np.arange(220), np.arange(0, 221, 11), np.random.default_rng(int(1000 * abs(pts[0][0] * 7 + pts[0][1])) + side).normal(size=21))
                x, y = np.clip((cs * size).astype(int), 0, size - 1).T
                c = pos[y, x]
                d, i = cKDTree(c).query(P, distance_upper_bound=width * 5, workers=6)
                ok = np.isfinite(d)
                s = i[ok] / 219
                a = np.clip(np.minimum(s, 1 - s) * 5, 0, 1) ** 0.8
                a = a * (0.75 + 0.35 * noise3(P[ok] / 7, 9))
                r = d[ok] / width
                h[ok] += depth * a * (-np.exp(-r ** 2 * 1.4) + 0.42 * np.exp(-(r - 2.0) ** 2 * 0.7))
        H = np.zeros((size, size), np.float32)
        H[m] = h
        return to_normal(gaussian_filter(pad(H, m), 0.7), pos, m)
    fore = []
    for k, (v, a) in enumerate(((0.062, .5), (0.088, .85), (0.113, 1.0), (0.137, 1.0), (0.16, .75))):
        fore.append(([(0.24, v + .012), (0.32, v - .002), (0.41, v + .002), (0.5, v + .008), (0.59, v + .002), (0.68, v - .002), (0.76, v + .012)], 0.55 * a, 1.25, False))
    for u0, u1, v in ((0.27, 0.42, 0.075), (0.55, 0.72, 0.1), (0.3, 0.45, 0.126), (0.52, 0.7, 0.149)):
        fore.append(([(u0, v), ((u0 + u1) / 2, v - .004), (u1, v + .003)], 0.18, 0.7, False))
    frown = [([(0.474, 0.232), (0.469, 0.205), (0.466, 0.172)], 0.75, 1.3, True), ([(0.45, 0.222), (0.441, 0.2), (0.438, 0.183)], 0.35, 1.0, True),
             ([(0.462, 0.27), (0.5, 0.276), (0.538, 0.27)], 0.4, 1.0, False), ([(0.468, 0.288), (0.5, 0.293), (0.532, 0.288)], 0.25, 0.8, False),
             ([(0.452, 0.305), (0.462, 0.325), (0.466, 0.35)], 0.22, 0.7, True), ([(0.441, 0.312), (0.45, 0.335), (0.452, 0.36)], 0.18, 0.7, True)]
    eyes = [([(0.262, 0.268), (0.232, 0.246), (0.205, 0.226)], 0.4, 0.8, True), ([(0.26, 0.279), (0.228, 0.268), (0.195, 0.258)], 0.5, 0.85, True),
            ([(0.26, 0.29), (0.226, 0.292), (0.192, 0.296)], 0.5, 0.85, True), ([(0.263, 0.302), (0.234, 0.316), (0.204, 0.334)], 0.4, 0.8, True),
            ([(0.405, 0.302), (0.37, 0.311), (0.33, 0.312), (0.29, 0.302)], 0.3, 0.7, True), ([(0.41, 0.309), (0.373, 0.322), (0.33, 0.325), (0.285, 0.313)], 0.35, 0.8, True),
            ([(0.417, 0.316), (0.385, 0.338), (0.345, 0.347), (0.3, 0.338)], 0.4, 1.3, True), ([(0.395, 0.268), (0.36, 0.259), (0.32, 0.262), (0.285, 0.275)], 0.2, 0.6, True)]
    mouth = [([(0.418, 0.425), (0.398, 0.452), (0.378, 0.495), (0.366, 0.55), (0.366, 0.585)], 0.95, 1.9, True), ([(0.375, 0.572), (0.366, 0.605), (0.37, 0.65)], 0.45, 1.3, True),
             ([(0.34, 0.47), (0.322, 0.52), (0.32, 0.575)], 0.3, 1.4, True), ([(0.445, 0.664), (0.5, 0.657), (0.555, 0.664)], 0.4, 1.5, False)]
    for k in range(7):
        a = 0.425 + k * 0.011
        mouth.append(([(a, 0.489 - .001 * k), (a + .002, 0.478 - .001 * k), (a + .004, 0.468 - .001 * k)], 0.12, 0.5, True))
    e = lambda n: [n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5]
    a, b, c, d = (layer(x) for x in (fore, frown, eyes, mouth))
    save("head_wrinkle_a.png", np.stack(e(a) + e(b), 2))
    save("head_wrinkle_b.png", np.stack(e(c) + e(d), 2))


def region(size=1024):
    pos, nor, m, *_ = maps(0, size)
    v = np.arange(size)[:, None] / size * np.ones((1, size))
    u = np.arange(size)[None, :] / size * np.ones((size, 1))
    au = np.abs(u - 0.5)
    ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    lips = lip_mask(size)
    w = 0.012 * noise3(pos / 9, 5)
    # beard: around the mouth, along the jaw, sideburns; soft borders, thinner towards the cheek
    f = 0.35 * w
    ring = ss(1.0, 0.86, np.hypot(au / 0.158, (v - 0.575) / 0.128) + f * 4)
    cheek = np.interp(au[0], [0, 0.13, 0.16, 0.20, 0.25, 0.285, 0.305, 0.32], [0.60, 0.60, 0.598, 0.580, 0.548, 0.51, 0.43, 0.25])[None, :]
    low = np.interp(au[0], [0, 0.12, 0.25, 0.36, 0.45], [0.815, 0.812, 0.795, 0.765, 0.75])[None, :]
    jaw = ss(-0.012, 0.045, v - cheek + f) * ss(0.02, -0.03, v - low + f)
    outer = ss(0.375, 0.355, au - (v > 0.6) * np.clip((v - 0.6) * 1.2, 0, 0.055))
    patch = 1 - 0.55 * np.exp(-(((au - 0.062) / 0.022) ** 2 + ((v - 0.668) / 0.012) ** 2))        # bare spots beside the tuft below the lip
    beard = np.maximum(ring, jaw) * outer * patch * ss(0.24, 0.30, v) * (1 - ss(0.02, 0.35, lips))
    g = lambda cu, cv, su, sv: np.exp(-(((au - cu) / su) ** 2 + ((v - cv) / sv) ** 2))
    oil = np.clip(0.35 + 0.55 * g(0, 0.38, 0.05, 0.09) + 0.4 * g(0, 0.13, 0.17, 0.07) + 0.25 * g(0, 0.69, 0.07, 0.04) + 0.2 * g(0.13, 0.27, 0.07, 0.03) - 0.15 * g(0.22, 0.5, 0.08, 0.1) + 0.05 * noise3(pos / 6, 3), 0, 1)
    thin = np.clip(1.0 * ((au > 0.385) & (v > 0.31) & (v < 0.55)) + 0.7 * g(0.055, 0.44, 0.03, 0.03) + 0.35 * g(0, 0.41, 0.04, 0.04) + 0.3 * g(0.13, 0.283, 0.07, 0.015), 0, 1)
    thin = gaussian_filter(thin, 5)
    out = pad(np.stack([lips, beard, oil, thin], 2), m)
    save("head_region.png", out)


def body_tone(size=2048):
    """Body colour: the same split; chest, groin and seams evened out (figures always wear clothes)."""
    pos, nor, m, *_ = maps(1, size)
    v, u = np.mgrid[0:size, 0:size] / size
    t = tone_mean(lambda im: sample(im, u, v), m)
    P = pos
    J = json.load(open(WORK + "/joints.json"))
    y_ch = np.array(J["UpperChest"])[1] * 1000
    y_hip = np.array(J["LeftUpperLeg"])[1] * 1000
    even = np.zeros((size, size), bool)
    even |= (P[..., 1] < y_ch + 200) & (P[..., 1] > y_ch - 150) & (np.abs(P[..., 0]) < 200) & (P[..., 2] > 0)
    even |= (P[..., 1] < y_hip + 60) & (P[..., 1] > y_hip - 130) & (np.abs(P[..., 0]) < 110)
    hy = np.array(J["Head"])[1] * 1000
    # painted hair at the back of the neck goes too
    head = P[..., 1] > hy - 25 - 75 * np.clip((np.array(J["Head"])[2] * 1000 + 15 - P[..., 2]) / 40, 0, 1)
    soft = gaussian_filter((even & m).astype(np.float32), size * 0.008)[..., None]
    low = smooth_in(t, m & ~even & ~head, size * 0.05)
    mid = smooth_in(t, m, size * 0.003)
    fine = t - mid
    t = (mid * (1 - soft) + low * soft) + np.clip(fine, -0.12, 0.12) * (1 - soft)
    hs = np.clip(gaussian_filter((head & m).astype(np.float32), size * 0.012) * 1.6 - 0.1, 0, 1)[..., None]
    t = t * (1 - hs) + hs * np.array([0.0, 0.0, 0.0])
    # the head chart of the old texture carries painted hair: only the noise below is used there
    chart = gaussian_filter(((u > 0.625) & (v > 0.17) & (v < 0.86)).astype(np.float32), 2)[..., None]
    t = t * (1 - chart)
    # legs and trunk are painted in different tints: take most of the large scale difference out
    t[..., :2] -= 0.7 * smooth_in(t, m, size * 0.04)[..., :2]
    t[..., 2] = np.clip(t[..., 2], -0.35, 0.3) * 0.8
    t[..., 0] = np.clip(t[..., 0], -0.7, 0.8)
    t[..., 1] = np.clip(t[..., 1], -0.7, 0.9)
    # hands and feet: more blood at knuckles and finger tips, elbows, knees
    for S in ("Left", "Right"):
        for n, r, a in [(S + F + k, 9, .35) for F in ("Index", "Middle", "Ring", "Little") for k in ("Proximal", "Intermediate", "Distal", "End")] + [(S + "ThumbProximal", 10, .3), (S + "ThumbEnd", 10, .35), (S + "LowerArm", 45, .12), (S + "LowerLeg", 60, .1), (S + "ToeEnd", 40, .3)]:
            d = np.linalg.norm(P - np.array(J[n]) * 1000, axis=2)
            t[..., 1] += a * 0.5 * np.exp(-(d / r) ** 2)
    for scale, am, ah in ((40, .05, .07), (14, .05, .07), (5, .04, .06), (1.9, .035, .05)):
        t[..., 0] += am * noise3(P / scale, 11 + int(scale)) * m
        t[..., 1] += ah * noise3(P / scale, 77 + int(scale)) * m
    save("body_tone.png", pad(np.dstack([encode_tone(t.astype(np.float32)), freckle_map(pos, m)]), m))
    # region: nails, scalp, palms and soles, thin parts
    nails = nail_mask(size, pos, m)
    scalp = np.clip((P[..., 1] - (np.array(J["Head"])[1] * 1000 - 12 + 6 * noise3(P / 12, 8))) / 25, 0, 1) * m
    palm = np.zeros((size, size), np.float32)
    for S in ("Left", "Right"):
        a, b, h, md, tp = (np.array(J[S + n]) for n in ("IndexProximal", "LittleProximal", "Hand", "MiddleProximal", "MiddleDistal"))
        pn = np.cross(md - h, b - a)
        pn /= np.linalg.norm(pn)
        if (tp - md) @ pn < 0:
            pn = -pn
        k = np.linalg.norm(P - (md * 1000), axis=2) < 170
        k &= ((P / 1000 - h) @ (md - h)) > 0
        palm += k * np.clip((nor @ pn) * 2.0 + 0.3, 0, 1)
        k = P[..., 1] < np.array(J[S + "Foot"])[1] * 1000 - 20
        palm += k * np.clip(-nor[..., 1] * 2 - 0.4, 0, 1) * (np.sign(P[..., 0]) == np.sign(h[0]))
    out = np.stack([nails, scalp, np.clip(gaussian_filter(palm.astype(np.float32), 2), 0, 1)], 2)
    out = np.asarray(Image.fromarray((np.clip(pad(out, m), 0, 1) * 255).astype(np.uint8)).resize((size // 2, size // 2), Image.BOX)) / 255.0
    save("body_region.png", out)


def nail_mask(size, pos, m):
    """The MakeHuman body has modelled nails; they lie on the back of the last finger bones."""
    J = json.load(open(WORK + "/joints.json"))
    im = lin(np.asarray(Image.open(MHSYS + "/skins/" + SKINS[0] + ".png").convert("RGB")).astype(np.float32))
    return np.zeros((size, size), np.float32)


if __name__ == "__main__":
    a = sys.argv[1]
    s = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    k = (s,) if s else ()
    {"head_tone": lambda: head_tone(*k), "head": lambda: detail("head", *k), "body": lambda: detail("body", *k), "wrinkles": lambda: wrinkles(*k), "region": lambda: region(*k), "body_tone": lambda: body_tone(*k)}[a]()

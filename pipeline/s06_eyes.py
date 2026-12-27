"""Step 6: eye maps, drawn from scratch: iris relief and veins of the white.

eye_iris.png  R fibres, G inner ring and flecks, B height (square, iris radius = 0.8 of half the size)
eye_white.png R veins, G yellow stain, B unevenness (whole eye, front in the middle)
"""
from common import *
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from s05_skin import save


def iris(n=1024):
    rng = np.random.default_rng(4)
    na, nr = 2048, 512
    a = np.zeros((nr, na), np.float32)      # polar picture: rows from pupil (0) to rim (1)
    r = np.linspace(0, 1, nr)[:, None]
    # radial fibres: wavy bundles, denser and finer outside
    for _ in range(1500):
        th = rng.uniform(0, na)
        r0, r1 = (rng.uniform(0.0, 0.35), rng.uniform(0.55, 1.0)) if rng.random() < 0.6 else (rng.uniform(0.3, 0.6), 1.0)
        w = rng.uniform(1.2, 5.5)
        am = rng.uniform(0.15, 1.0) * rng.choice([1, 1, 1, -0.7])
        k = np.arange(int(r0 * nr), int(r1 * nr))
        x = th + rng.normal(0, 14) * (k / nr - r0) + rng.uniform(0, 9) * np.sin(k / nr * rng.uniform(5, 22) + rng.uniform(0, 6))
        fade = np.minimum(1, np.minimum(k - k[0], k[-1] - k) / 40.0)
        for d in range(-9, 10):
            v = am * np.exp(-(d / w) ** 2) * fade
            a[k, (x.astype(int) + d) % na] += v
    a = a / a.std() * 0.16
    # crypts: dark almond pits around the inner ring
    c = np.zeros_like(a)
    R, T = np.mgrid[0:nr, 0:na]
    for _ in range(34):
        cr, ct = rng.normal(0.36, 0.07) * nr, rng.uniform(0, na)
        dr, dt = (R - cr) / rng.uniform(16, 46), ((T - ct + na / 2) % na - na / 2) / rng.uniform(12, 38)
        q = dr ** 2 + dt ** 2
        c += rng.uniform(0.3, 1) * (np.exp(-q * 1.4) - 0.45 * np.exp(-(np.sqrt(q) - 1.5) ** 2 * 5))
    ring = np.exp(-((r - 0.33 - 0.03 * np.interp(np.arange(na), np.linspace(0, na, 60), np.r_[(t := rng.normal(size=59)), t[0]])[None]) / 0.05) ** 2)
    fib = 0.5 + a - 0.32 * np.clip(c, -0.5, 1) + 0.12 * ring
    # furrows from the play of the pupil
    for rr in (0.66, 0.78, 0.88):
        fib -= 0.07 * np.exp(-((r - rr - 0.012 * np.sin(np.arange(na)[None] / na * 2 * np.pi * rng.integers(3, 8))) / 0.012) ** 2)
    warm = np.clip(np.exp(-((r - 0.18) / 0.17) ** 2) * (0.85 + a * 1.2) + 0.35 * ring, 0, 1)
    fl = np.zeros_like(a)
    for _ in range(26):
        cr, ct = rng.uniform(0.3, 0.9) * nr, rng.uniform(0, na)
        fl += rng.uniform(0.2, 0.9) * np.exp(-(((R - cr) / rng.uniform(5, 14)) ** 2 + (((T - ct + na / 2) % na - na / 2) / rng.uniform(5, 13)) ** 2))
    warm = np.clip(warm + fl, 0, 1)
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    rad = np.hypot(x, y) / 0.8
    ang = (np.arctan2(y, x) / 2 / np.pi % 1) * na
    # polar r: 0 = pupil edge at 0.0 of the picture; the shader moves the pupil edge itself
    P = lambda q: map_coordinates(q, [np.clip(rad, 0, 1) * (nr - 1), ang], order=1, mode="grid-wrap")
    h = fib - 0.4 * np.clip(c, 0, 1)
    save("eye_iris.png", np.clip(np.stack([P(fib), P(warm), P(gaussian_filter(h, 1.0)) * 0.7 + 0.1], 2), 0, 1))


def white(n=1024):
    from PIL import ImageDraw
    rng = np.random.default_rng(9)
    N = n * 4
    pic = Image.new("L", (N, N))
    dr = ImageDraw.Draw(pic)

    def vein(p, d, w, steps, depth):
        """One vessel, wandering towards the iris and branching."""
        for _ in range(int(steps)):
            r = np.hypot(*(p - 0.5))
            if r < 0.128 or r > 0.5:
                return
            q = p + np.array([np.cos(d), np.sin(d)]) * 0.004
            f = np.clip((r - 0.128) / 0.09, 0.1, 1) * min(1.0, 0.35 + w * 0.14)
            dr.line([*(p * N), *(q * N)], fill=int(255 * f), width=max(1, int(round(w))))
            p = q
            d += rng.normal(0, 0.2)
            w = max(1.0, w * 0.994)
            if depth < 3 and rng.random() < 0.06:
                vein(p.copy(), d + rng.choice([-1, 1]) * rng.uniform(0.4, 0.9), w * 0.7, steps * 0.5, depth + 1)
    for _ in range(130):
        t = rng.choice([0, np.pi]) + rng.normal(0, 0.75) if rng.random() < 0.75 else rng.uniform(0, 2 * np.pi)
        p = 0.5 + rng.uniform(0.3, 0.44) * np.array([np.cos(t), np.sin(t)])
        vein(p, t + np.pi + rng.normal(0, 0.4), rng.uniform(1.5, 7), 90, 0)
    v = np.asarray(pic.resize((n, n), Image.BOX)).astype(np.float32) / 255
    v = np.clip(v * 0.8 + gaussian_filter(v, 5) * 0.9, 0, 1)
    b = gaussian_filter(rng.normal(size=(n, n)), 14, mode="wrap")
    s = gaussian_filter(rng.normal(size=(n, n)), 30, mode="wrap")
    save("eye_white.png", np.stack([v, np.clip(0.5 + s / s.std() * 0.16, 0, 1), np.clip(0.5 + b / b.std() * 0.16, 0, 1)], 2))


if __name__ == "__main__":
    import sys
    if len(sys.argv) < 2:
        iris()
    white()

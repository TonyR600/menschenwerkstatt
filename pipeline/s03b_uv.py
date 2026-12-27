"""Step 3b: some faces along the texture seams of the body stretch over the whole picture. Give their corners the
texture place their neighbours use on the same side; where there is none, continue the pattern from the own corners."""
from common import *
import itertools


def main():
    p = WORK + "/template.npz"
    t = dict(np.load(p))
    f, fuv, mat, uv, v = t["f"], t["fuv"].copy(), t["fmat"], t["uv"], t["v"]
    b = np.where(mat == 1)[0]
    k = f[b] >= 0
    q = uv[np.where(k, fuv[b], fuv[b][:, :1])]
    bad = b[(q.max(1) - q.min(1)).max(1) > 0.06]
    good = np.setdiff1d(b, bad)
    cand = {}
    for i in good:
        for a, u in zip(f[i], fuv[i]):
            if a >= 0:
                cand.setdefault(int(a), set()).add(int(u))
    P = v[np.where(k, f[b], f[b][:, :1])]
    dens = np.median((q.max(1) - q.min(1)).max(1) / np.linalg.norm(P.max(1) - P.min(1), axis=1))
    new, made = [uv], 0
    n0 = len(uv)
    for i in bad:
        c = [int(a) for a in f[i] if a >= 0]
        opts = [sorted(cand.get(a, set()) | {int(u)}) for a, u in zip(c, fuv[i])]
        best = min(itertools.product(*opts), key=lambda s: np.ptp(uv[list(s)], 0).max())
        if np.ptp(uv[list(best)], 0).max() > 0.06:
            # continue from the largest group of corners that belong together
            w = uv[list(best)]
            near = [np.abs(w - x).max(1) < 0.06 for x in w]
            g = max(near, key=lambda m: m.sum())
            x3 = v[c]
            best = list(best)
            for j in np.where(~g)[0]:
                o = np.where(g)[0]
                a = o[np.argmin(np.linalg.norm(x3[o] - x3[j], axis=1))]
                # direction in the picture: away from the other good corners
                d = w[a] - w[o].mean(0)
                d = np.array([0.0, 1.0]) if np.linalg.norm(d) < 1e-6 else d / np.linalg.norm(d)
                new.append((w[a] + d * np.linalg.norm(x3[a] - x3[j]) * dens)[None])
                best[j] = n0 + made
                made += 1
        fuv[i, :len(c)] = best
    t["fuv"], t["uv"] = fuv, np.concatenate(new)
    np.savez(p, **t)
    q = t["uv"][np.where(k, fuv[b], fuv[b][:, :1])]
    print("stretched faces", len(bad), "-> still wide", ((q.max(1) - q.min(1)).max(1) > 0.06).sum(), "new places", made)


if __name__ == "__main__":
    main()

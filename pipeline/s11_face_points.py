"""Where do the 478 points of the face network lie on our head? Measured on pictures of our own people, see face_points.gd.

For every direction of view: the point of the surface (triangle and share of its corners) that a landmark means on average,
and how far it strays, in millimetres. Points on the outline wander with the direction, hence seven tables.
usage: python s11_face_points.py folder app/data/face_points.json
"""
import glob
import json
import sys

import numpy as np

YAW = [-70, -45, -22, 0, 22, 45, 70]


def project(p, v):
    x, y = np.array(v["x"]), np.array(v["y"])
    q = p - np.array(v["at"])
    d = -(q @ np.cross(x, y))
    return np.stack([384 + q @ x / d * v["focal"], 384 - q @ y / d * v["focal"]], 1), d


def hits(p2, depth, tri, facing, pts):
    """The front triangle below every point: number and shares."""
    a, b, c = (p2[tri[:, k]] for k in range(3))
    lo, hi = np.minimum(np.minimum(a, b), c), np.maximum(np.maximum(a, b), c)
    out = []
    for q in pts:
        k = np.where(facing & (lo[:, 0] <= q[0]) & (hi[:, 0] >= q[0]) & (lo[:, 1] <= q[1]) & (hi[:, 1] >= q[1]))[0]
        best = None
        if len(k):
            e1, e2, e = b[k] - a[k], c[k] - a[k], q - a[k]
            det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
            det = np.where(np.abs(det) < 1e-9, 1e-9, det)
            u = (e[:, 0] * e2[:, 1] - e[:, 1] * e2[:, 0]) / det
            w = (e1[:, 0] * e[:, 1] - e1[:, 1] * e[:, 0]) / det
            ok = (u >= -1e-4) & (w >= -1e-4) & (u + w <= 1.0001)
            if ok.any():
                k, u, w = k[ok], u[ok], w[ok]
                z = depth[tri[k, 0]] * (1 - u - w) + depth[tri[k, 1]] * u + depth[tri[k, 2]] * w
                j = z.argmin()
                best = (k[j], u[j], w[j])
        out.append(best)
    return out


def main(folder, out):
    tri = np.fromfile(folder + "/tri.bin", np.int32).reshape(-1, 3)
    uv = np.fromfile(folder + "/uv.bin", np.float32).reshape(-1, 2)
    people = []
    for f in sorted(glob.glob(folder + "/*.json")):
        p = np.fromfile(f[:-5] + ".bin", np.float32).reshape(-1, 3).astype(float)
        people.append((p, json.load(open(f))["views"]))
    print(len(people), "people,", len(tri), "triangles")
    a, b, c = (uv[tri[:, k]] for k in range(3))
    area = (b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0]
    table = []
    for n, yaw in enumerate(YAW):
        got = [[] for _ in range(478)]
        for p, views in people:
            v = views[n]
            p2, d = project(p, v)
            fn = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
            to = np.array(v["at"]) - p[tri[:, 0]]
            s = (fn * to).sum(1)
            facing = s < 0 if (s < 0).sum() and np.median(np.sign((fn * (p[tri[:, 0]] - p.mean(0))).sum(1))) < 0 else s > 0
            q = np.array(v["points"]).reshape(478, 2)
            for i, h in enumerate(hits(p2, d, tri, facing, q)):
                if h is None:      # just outside the outline: the nearest corner of a front triangle
                    k = np.unique(tri[facing])
                    j = k[((p2[k] - q[i]) ** 2).sum(1).argmin()]
                    if np.hypot(*(p2[j] - q[i])) < 14:
                        got[i].append(uv[j])
                else:
                    t = tri[h[0]]
                    got[i].append(uv[t[0]] * (1 - h[1] - h[2]) + uv[t[1]] * h[1] + uv[t[2]] * h[2])
        rows = []
        for i in range(478):
            g = np.array(got[i])
            if len(g) < len(people) * 0.4:
                rows.append(None)
                continue
            m = np.median(g, 0)
            for _ in range(10):
                w = 1 / np.maximum(np.hypot(*(g - m).T), 1e-4)
                m = (g * w[:, None]).sum(0) / w.sum()
            e1, e2, e = b - a, c - a, m - a      # the triangle of the layout that holds this place
            u = (e[:, 0] * e2[:, 1] - e[:, 1] * e2[:, 0]) / area
            w = (e1[:, 0] * e[:, 1] - e1[:, 1] * e[:, 0]) / area
            j = np.minimum(np.minimum(u, w), 1 - u - w).argmax()
            s = np.clip([1 - u[j] - w[j], u[j], w[j]], 0, 1)
            rows.append([tri[j], s / s.sum()])
        far = [[] for _ in range(478)]
        for p, views in people:
            p2, d = project(p, views[n])
            q = np.array(views[n]["points"]).reshape(478, 2)
            for i, r in enumerate(rows):
                if r is not None:
                    mm = 1.6 / views[n]["focal"] * 1000
                    far[i].append((p2[r[0]] * r[1][:, None]).sum(0) * mm - q[i] * mm)
        bias = []
        t = []
        for i, r in enumerate(rows):
            if r is None:
                t.append([0, 0, 0, 0, 0, 0, 99])
                continue
            f = np.array(far[i])
            sd = float(np.sqrt((f ** 2).sum(1).mean() / 2))
            bias.append(sd)
            t.append([int(x) for x in r[0]] + [round(float(x), 3) for x in r[1]] + [round(sd, 2)])
        table.append(t)
        print("yaw %4d: %d points, spread median %.2f mm, tenth %.2f, ninetieth %.2f" % (yaw, len(bias), np.median(bias), *np.percentile(bias, [10, 90])))
    json.dump({"about": "surface point of each of the 478 landmarks per direction of view: three corners of the head surface, their shares, spread in mm",
               "yaw": YAW, "points": table}, open(out, "w"), separators=(",", ":"))


if __name__ == "__main__":
    main(*sys.argv[1:3])

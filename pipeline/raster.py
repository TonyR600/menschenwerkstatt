"""Texture space helpers: which triangle covers a texel, value transfer, edge padding."""
import numpy as np


def rasterize(uv, tri, size):
    """uv in texture space with v down. Returns triangle index per texel (-1 = none) and barycentrics."""
    ti = np.full((size, size), -1, np.int32)
    ba = np.zeros((size, size, 3), np.float32)
    P = uv * size - 0.5
    lo = np.floor(P[tri].min(1)).astype(int)
    hi = np.ceil(P[tri].max(1)).astype(int)
    A, B, C = P[tri[:, 0]], P[tri[:, 1]], P[tri[:, 2]]
    D = (B[:, 0] - A[:, 0]) * (C[:, 1] - A[:, 1]) - (B[:, 1] - A[:, 1]) * (C[:, 0] - A[:, 0])
    for i in range(len(tri)):
        if abs(D[i]) < 1e-12:
            continue
        x0, y0 = max(lo[i, 0], 0), max(lo[i, 1], 0)
        x1, y1 = min(hi[i, 0], size - 1), min(hi[i, 1], size - 1)
        if x1 < x0 or y1 < y0:
            continue
        x = np.arange(x0, x1 + 1)[None, :]
        y = np.arange(y0, y1 + 1)[:, None]
        b = ((x - A[i, 0]) * (C[i, 1] - A[i, 1]) - (y - A[i, 1]) * (C[i, 0] - A[i, 0])) / D[i]
        c = ((B[i, 0] - A[i, 0]) * (y - A[i, 1]) - (B[i, 1] - A[i, 1]) * (x - A[i, 0])) / D[i]
        a = 1 - b - c
        m = (a >= -1e-4) & (b >= -1e-4) & (c >= -1e-4)
        if m.any():
            s = ti[y0:y1 + 1, x0:x1 + 1]
            s[m] = i
            q = ba[y0:y1 + 1, x0:x1 + 1]
            q[m] = np.stack([a[m], b[m], c[m]], 1)
    return ti, ba


def spread(tri, ba, ti, val):
    """Interpolate a per-point value over the texture."""
    out = np.zeros(ti.shape + val.shape[1:], np.float32)
    m = ti >= 0
    t = tri[ti[m]]
    w = ba[m]
    out[m] = sum(val[t[:, k]] * (w[:, k][:, None] if val.ndim > 1 else w[:, k]) for k in range(3))
    return out


def sample(img, u, v, wrap=False):
    """Bilinear, u right, v down, 0..1."""
    h, w = img.shape[:2]
    x, y = u * w - 0.5, v * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    if wrap:
        X0, X1, Y0, Y1 = x0 % w, (x0 + 1) % w, y0 % h, (y0 + 1) % h
    else:
        X0, X1, Y0, Y1 = np.clip(x0, 0, w - 1), np.clip(x0 + 1, 0, w - 1), np.clip(y0, 0, h - 1), np.clip(y0 + 1, 0, h - 1)
    im = img if img.ndim == 3 else img[..., None]
    r = (im[Y0, X0] * (1 - fx) + im[Y0, X1] * fx) * (1 - fy) + (im[Y1, X0] * (1 - fx) + im[Y1, X1] * fx) * fy
    return r if img.ndim == 3 else r[..., 0]


def pad(img, mask, steps=None):
    """Fill texels outside the mask with the nearest colour inside."""
    from scipy.ndimage import distance_transform_edt
    i = distance_transform_edt(~mask, return_distances=False, return_indices=True)
    return img[i[0], i[1]]

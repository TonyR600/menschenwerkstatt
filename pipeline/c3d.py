"""Reads marker recordings in C3D files (points only, metres, y up)."""
import struct
import numpy as np


def params(b, at):
    """{GROUP: {NAME: value}} of the parameter section."""
    p = (at - 1) * 512 + 4
    ids, out, late = {}, {}, []
    while True:
        n, g = struct.unpack("<bb", b[p:p + 2])
        n = abs(n)
        if n == 0:
            break
        name = b[p + 2:p + 2 + n].decode("latin1").strip().upper()
        q = p + 2 + n
        step, = struct.unpack("<h", b[q:q + 2])
        if g < 0:
            ids[-g] = name
        else:
            kind, nd = struct.unpack("<bB", b[q + 2:q + 4])
            dim = list(b[q + 4:q + 4 + nd])
            k = int(np.prod(dim)) if nd else 1
            raw = b[q + 4 + nd:q + 4 + nd + k * abs(kind)]
            if kind == -1:
                w = dim[0] if dim else 1
                v = [raw[i * w:(i + 1) * w].decode("latin1").strip() for i in range(k // max(w, 1))]
            else:
                v = np.frombuffer(raw, {1: "<i1", 2: "<i2", 4: "<f4"}[kind]).tolist()
            late.append((g, name, v))
        if step == 0:
            break
        p = q + step
    for g, name, v in late:
        out.setdefault(ids.get(g, str(g)), {})[name] = v
    return out


def read(b):
    """-> (points {label: (n, 3)}, frames per second, parameters). Missing points are nan."""
    at = b[0]
    P = params(b, at)
    np_, na = struct.unpack("<HH", b[2:6])
    a, z = struct.unpack("<HH", b[6:10])
    scale, start = struct.unpack("<fH", b[12:18])
    rate, = struct.unpack("<f", b[20:24])
    n = z - a + 1
    w = np_ * 4 + na
    assert scale < 0, "only files with real numbers"
    d = np.frombuffer(b, "<f4", n * w, (start - 1) * 512).reshape(n, w)[:, :np_ * 4].reshape(n, np_, 4).astype(float)
    x = np.where(d[..., 3:] >= 0, d[..., :3], np.nan)
    unit = 0.001 if P["POINT"].get("UNITS", ["mm"])[0].lower() == "mm" else 1.0
    names = P["POINT"]["LABELS"] + P["POINT"].get("LABELS2", [])
    return {names[i]: x[:, i] * unit for i in range(np_)}, rate, P

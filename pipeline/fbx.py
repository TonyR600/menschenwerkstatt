"""Reads skeleton motion from binary FBX files (7.x): joints, rest and one local matrix per joint and frame. Nothing in the file is run."""
import struct
import zlib
import numpy as np

SEC = 46186158000            # ticks per second


def _props(b, p, n):
    out = []
    for _ in range(n):
        t = b[p:p + 1]
        p += 1
        if t in b"YCIFDL":
            f = {b"Y": "h", b"C": "?", b"I": "i", b"F": "f", b"D": "d", b"L": "q"}[t]
            k = struct.calcsize("<" + f)
            out.append(struct.unpack_from("<" + f, b, p)[0])
            p += k
        elif t in b"fdlib":
            ln, enc, size = struct.unpack_from("<III", b, p)
            p += 12
            raw = b[p:p + size]
            if enc:
                raw = zlib.decompress(raw)
            out.append(np.frombuffer(raw, {b"f": "<f4", b"d": "<f8", b"l": "<i8", b"i": "<i4", b"b": "u1"}[t], ln))
            p += size
        elif t in b"SR":
            k = struct.unpack_from("<I", b, p)[0]
            raw = b[p + 4:p + 4 + k]
            out.append(raw.decode("utf-8", "replace") if t == b"S" else raw)
            p += 4 + k
        else:
            raise ValueError("unknown property %r" % t)
    return out


class Node:
    __slots__ = ("name", "props", "kids")

    def __init__(s, name, props, kids):
        s.name, s.props, s.kids = name, props, kids

    def all(s, name):
        return [k for k in s.kids if k.name == name]

    def one(s, name):
        for k in s.kids:
            if k.name == name:
                return k


def _nodes(b, p, end, wide):
    f, head = ("<QQQB", 25) if wide else ("<IIIB", 13)
    out = []
    while p < end:
        stop, n, _, ln = struct.unpack_from(f, b, p)
        if stop == 0:
            break
        q = p + head
        name = b[q:q + ln].decode("latin1")
        q += ln
        pr = q
        size = struct.unpack_from(f, b, p)[2]
        out.append(Node(name, _props(b, pr, n), _nodes(b, pr + size, stop, wide) if pr + size < stop else []))
        p = stop
    return out


def tree(path):
    b = open(path, "rb").read()
    if b[:18] != b"Kaydara FBX Binary":
        raise ValueError("not a binary FBX")
    return Node("", [], _nodes(b, 27, len(b), struct.unpack_from("<I", b, 23)[0] >= 7500))


def euler(v, order=0):
    """Degrees (..., 3) -> matrices; order 0 = turn about x, then y, then z."""
    a = np.radians(v)
    c, s = np.cos(a), np.sin(a)
    o, z = np.ones(a.shape[:-1]), np.zeros(a.shape[:-1])
    m = lambda *r: np.stack([np.stack(x, -1) for x in r], -2)
    X = m((o, z, z), (z, c[..., 0], -s[..., 0]), (z, s[..., 0], c[..., 0]))
    Y = m((c[..., 1], z, s[..., 1]), (z, o, z), (-s[..., 1], z, c[..., 1]))
    Z = m((c[..., 2], -s[..., 2], z), (s[..., 2], c[..., 2], z), (z, z, o))
    A = {0: (Z, Y, X), 1: (Y, Z, X), 2: (X, Z, Y), 3: (Z, X, Y), 4: (Y, X, Z), 5: (X, Y, Z)}[order]
    return A[0] @ A[1] @ A[2]


class Motion:
    """joints: names; parent; rot (frames, joints, 3, 3) and pos (frames, joints, 3), local; fps"""

    def __init__(s, path, fps=30):
        t = tree(path)
        ob, co = t.one("Objects"), t.one("Connections")
        model, node, curve = {}, {}, {}
        for m in ob.all("Model"):
            p = {q.props[0]: q.props[4:] for q in m.one("Properties70").kids if q.name == "P"} if m.one("Properties70") else {}
            model[m.props[0]] = (m.props[1].split("\x00")[0], p)
        for m in ob.all("AnimationCurveNode"):
            p = {q.props[0]: q.props[4:] for q in m.one("Properties70").kids if q.name == "P"} if m.one("Properties70") else {}
            node[m.props[0]] = p
        for m in ob.all("AnimationCurve"):
            curve[m.props[0]] = (m.one("KeyTime").props[0], m.one("KeyValueFloat").props[0])
        up, drive, parts = {}, {}, {}
        for c in co.all("C"):
            a, b = c.props[1], c.props[2]
            if c.props[0] == "OO" and a in model and b in model:
                up[a] = b
            elif c.props[0] == "OP" and a in node and b in model:
                drive[(b, c.props[3])] = a
            elif c.props[0] == "OP" and a in curve and b in node:
                parts[(b, c.props[3])] = a
        order, todo = [], [i for i in model if i not in up]
        while todo:
            i = todo.pop(0)
            order.append(i)
            todo += [k for k in model if up.get(k) == i]
        used = [parts[k] for k in parts]
        a = min(curve[k][0][0] for k in used)
        b = max(curve[k][0][-1] for k in used)
        s.fps, n = fps, int(round((b - a) / SEC * fps)) + 1
        at = a + np.arange(n) * (SEC / fps)
        s.joints = [model[i][0] for i in order]
        s.parent = [order.index(up[i]) if i in up else -1 for i in order]
        s.pos, s.rot = np.zeros((n, len(order), 3)), np.zeros((n, len(order), 3, 3))
        s.moved = np.zeros(len(order))
        for j, i in enumerate(order):
            p = model[i][1]
            get = lambda k, d=(0.0, 0.0, 0.0): np.array(p.get(k, d), float)[:3]
            if any(np.any(get(k)) for k in ("RotationOffset", "RotationPivot", "ScalingOffset", "ScalingPivot")):
                raise ValueError("pivots are not handled: " + s.joints[j])

            def track(k):
                v = np.repeat(get(k)[None], n, 0)
                q = drive.get((i, k))
                if q is not None:
                    for c, ax in enumerate("XYZ"):
                        e = parts.get((q, "d|" + ax))
                        if e is not None:
                            v[:, c] = np.interp(at, curve[e][0], curve[e][1])
                        elif "d|" + ax in node[q]:
                            v[:, c] = node[q]["d|" + ax][0]
                return v
            s.pos[:, j] = track("Lcl Translation")
            e = track("Lcl Rotation")
            s.moved[j] = np.ptp(e, 0).max()
            ro = int(p.get("RotationOrder", [0])[0]) if p.get("RotationActive", [1])[0] else 0
            s.rot[:, j] = euler(get("PreRotation")) @ euler(e, ro) @ euler(get("PostRotation")).T
        g = {q.props[0]: q.props[4:] for q in t.one("GlobalSettings").one("Properties70").kids if q.name == "P"}
        s.axes = [g[k][0] for k in ("UpAxis", "UpAxisSign", "FrontAxis", "FrontAxisSign", "CoordAxis", "CoordAxisSign")]
        s.unit = g["UnitScaleFactor"][0]

    def world(s):
        r, p = np.zeros_like(s.rot), np.zeros_like(s.pos)
        for j, k in enumerate(s.parent):
            r[:, j] = s.rot[:, j] if k < 0 else r[:, k] @ s.rot[:, j]
            p[:, j] = s.pos[:, j] if k < 0 else p[:, k] + (r[:, k] @ s.pos[:, j, :, None])[..., 0]
        return r, p

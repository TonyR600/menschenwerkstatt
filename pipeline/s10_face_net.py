"""Turns the two MediaPipe face networks (Apache 2.0) into face_net.mwd, which the program runs by itself.

Needs face_landmarker.task from https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task
in a folder of your choice. With ai-edge-litert installed the result is compared with the original.
usage: python s10_face_net.py folder/face_landmarker.task app/data/face_net.mwd
"""
import json
import struct
import sys
import zipfile
import zlib

import numpy as np

TYPES = {0: np.float32, 1: np.float16, 2: np.int32, 4: np.int64}
OPS = {0: "add", 2: "concat", 3: "conv", 4: "dwconv", 6: "dequantize", 14: "sigmoid", 17: "maxpool", 19: "relu", 22: "reshape", 34: "pad", 54: "prelu"}


class Table:
    """Reads a flatbuffer table by field number."""

    def __init__(self, b, at):
        self.b, self.at = b, at
        self.v = at - struct.unpack_from("<i", b, at)[0]
        self.n = struct.unpack_from("<H", b, self.v)[0]

    def _off(self, i):
        o = 4 + 2 * i
        return struct.unpack_from("<H", self.b, self.v + o)[0] if o < self.n else 0

    def num(self, i, f="<i", d=0):
        o = self._off(i)
        return struct.unpack_from(f, self.b, self.at + o)[0] if o else d

    def _ref(self, i):
        o = self._off(i)
        if not o:
            return 0
        a = self.at + o
        return a + struct.unpack_from("<I", self.b, a)[0]

    def table(self, i):
        a = self._ref(i)
        return Table(self.b, a) if a else None

    def tables(self, i):
        a = self._ref(i)
        if not a:
            return []
        n = struct.unpack_from("<I", self.b, a)[0]
        return [Table(self.b, a + 4 + 4 * k + struct.unpack_from("<I", self.b, a + 4 + 4 * k)[0]) for k in range(n)]

    def array(self, i, t):
        a = self._ref(i)
        if not a:
            return np.zeros(0, t)
        n = struct.unpack_from("<I", self.b, a)[0]
        return np.frombuffer(self.b, t, n, a + 4)


def read(b):
    m = Table(b, struct.unpack_from("<I", b, 0)[0])
    codes = [max(c.num(0, "<b"), c.num(3)) for c in m.tables(1)]
    buf = [q.array(0, np.uint8) for q in m.tables(4)]
    g = m.tables(2)[0]
    shape, const = [], {}
    for i, t in enumerate(g.tables(0)):
        shape.append([int(x) for x in t.array(0, np.int32)])
        d = buf[t.num(2, "<I")]
        if len(d):
            const[i] = np.frombuffer(d.tobytes(), TYPES[t.num(1, "<b")]).reshape(shape[i])
    steps = []
    for o in g.tables(3):
        op = OPS[codes[o.num(0, "<I")]]
        i, q = [int(x) for x in o.array(1, np.int32)], [int(x) for x in o.array(2, np.int32)]
        p = o.table(4)
        if op == "dequantize":
            const[q[0]] = const[i[0]].astype(np.float32)
            continue
        s = {"op": op, "in": i, "out": q[0]}
        if op in ("conv", "dwconv", "maxpool"):
            s["valid"] = p.num(0, "<b")
            s["stride"] = p.num(1)
            s["act"] = p.num({"conv": 3, "dwconv": 4, "maxpool": 5}[op], "<b")
            if op == "maxpool":
                s["size"] = p.num(3)
        elif op in ("add", "concat"):
            s["act"] = p.num(0 if op == "add" else 1, "<b") if p else 0
        steps.append(s)
    return shape, const, steps, [int(x) for x in g.array(1, np.int32)], [int(x) for x in g.array(2, np.int32)]


def pads(n, k, s, valid):
    if valid:
        return 0, (n - k) // s + 1
    o = -(-n // s)
    return max((o - 1) * s + k - n, 0) // 2, o


def run(net, x):
    """Plain reference in numpy; the program does the same."""
    shape, const, steps, i, o = net
    v = {i[0]: x}
    get = lambda k: const[k] if k in const else v[k]
    for s in steps:
        a = get(s["in"][0])
        op = s["op"]
        if op in ("conv", "dwconv", "maxpool"):
            if op == "maxpool":
                kh = kw = s["size"]
            else:
                w, b = get(s["in"][1]), get(s["in"][2])
                kh, kw = w.shape[1:3]
            st = s["stride"]
            py, oh = pads(a.shape[1], kh, st, s["valid"])
            px, ow = pads(a.shape[2], kw, st, s["valid"])
            fill = -1e9 if op == "maxpool" else 0
            q = np.full((a.shape[1] + 2 * kh, a.shape[2] + 2 * kw, a.shape[3]), fill, np.float32)
            q[py:py + a.shape[1], px:px + a.shape[2]] = a[0]
            r = None
            for y in range(kh):
                for z in range(kw):
                    c = q[y:y + oh * st:st, z:z + ow * st:st][:oh, :ow]
                    if op == "maxpool":
                        r = c.copy() if r is None else np.maximum(r, c)
                    else:
                        t = c * w[0, y, z] if op == "dwconv" else c @ w[:, y, z].T
                        r = t if r is None else r + t
            if op != "maxpool":
                r = r + b
            r = r[None]
        elif op == "add":
            r = a + get(s["in"][1])
        elif op == "relu":
            r = np.maximum(a, 0)
        elif op == "prelu":
            r = np.where(a < 0, a * get(s["in"][1]), a)
        elif op == "pad":
            r = np.pad(a, get(s["in"][1]))
        elif op == "reshape":
            r = a.reshape(shape[s["out"]])
        elif op == "concat":
            r = np.concatenate([get(k) for k in s["in"]], 1)
        elif op == "sigmoid":
            r = 1 / (1 + np.exp(-a))
        if s.get("act") == 1:
            r = np.maximum(r, 0)
        assert list(r.shape) == shape[s["out"]], (op, r.shape, shape[s["out"]])
        assert s.get("act", 0) in (0, 1), s
        v[s["out"]] = r
    return [v[k] for k in o]


def main(src, out):
    z = zipfile.ZipFile(src)
    head, body = {}, b""
    for name, f in (("finder", "face_detector.tflite"), ("points", "face_landmarks_detector.tflite")):
        b = z.read(f)
        net = read(b)
        shape, const, steps, i, o = net
        x = np.random.default_rng(1).random(shape[i[0]], np.float32)
        r = run(net, x)
        try:
            from ai_edge_litert.interpreter import Interpreter
            q = Interpreter(model_content=b)
            q.allocate_tensors()
            q.set_tensor(q.get_input_details()[0]["index"], x)
            q.invoke()
            for d in q.get_output_details():
                t = q.get_tensor(d["index"])
                e = min(float(np.abs(k.reshape(-1) - t.reshape(-1)).max()) for k in r if k.size == t.size)
                print(name, d["name"], t.shape, "largest difference", e)
        except ImportError:
            print(name, "not compared: ai-edge-litert is missing")
        used, w = {}, []
        for s in steps:
            for k in s["in"]:
                if k in const and k not in used:
                    c = const[k]
                    d = (c.astype(np.float16) if c.dtype.kind == "f" else c.astype(np.int32)).tobytes()
                    p = zlib.compress(d, 9)
                    used[k] = [len(body), len(p), len(d), "f" if c.dtype.kind == "f" else "i", list(c.shape)]
                    body += p
        head[name] = {"steps": steps, "const": used, "shape": {str(s["out"]): shape[s["out"]] for s in steps}, "input": i[0], "size": shape[i[0]], "output": o}
    head["source"] = "MediaPipe face_landmarker.task, Google, Apache License 2.0; weights unchanged, repacked"
    h = json.dumps(head, separators=(",", ":")).encode()
    open(out, "wb").write(b"MWD1" + struct.pack("<I", len(h)) + h + body)
    print(out, 8 + len(h) + len(body), "bytes")


if __name__ == "__main__":
    main(*sys.argv[1:3])

"""Reads body.mwd back (for checks and later pipeline steps)."""
from common import *
import struct
import zlib


class Mwd:
    def __init__(self, path=None):
        self.b = open(path or OUT + "/body.mwd", "rb").read()
        n = struct.unpack("<I", self.b[4:8])[0]
        self.h = json.loads(self.b[8:8 + n])
        self.s = 8 + n
        self.base = self.block(self.h["base"], "<f4").reshape(-1, 3).astype(float)
        self.surf = {}
        for s in self.h["surfaces"]:
            self.surf[s["name"]] = {"point": self.block(s["point"], "<i4"), "uv": self.block(s["uv"], "<f4").reshape(-1, 2), "lods": [self.block(l[1:], "<i4").reshape(-1, 3) for l in s["lods"] if l[0]]}

    def block(self, r, t):
        return np.frombuffer(zlib.decompress(self.b[self.s + r[0]:self.s + r[0] + r[1]]), t)

    def target(self, name):
        n, k, *r = self.h["targets"][name]
        raw = zlib.decompress(self.b[self.s + r[0]:self.s + r[0] + r[1]])
        d = np.zeros_like(self.base)
        d[np.frombuffer(raw, "<u2", n)] = np.frombuffer(raw, "<i2", n * 3, n * 2).reshape(-1, 3) * k
        return d

    def shape(self, w):
        p = self.base.copy()
        for n, k in w.items():
            if n in self.h["targets"]:
                p += k * self.target(n)
        return p

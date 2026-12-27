"""Cloth simulation with fine points: blender -b --python folds_bl.py -- in.npz out.npy
in.npz: v f (cloth, metres), bv bf (body), pin 0..1, grow 0..1, low high (growth), mass, bend, frames"""
import bpy, sys
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
z = np.load(a[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def mesh(name, v, f):
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], f.tolist())
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    return ob


body = mesh("body", z["bv"], z["bf"])
body.modifiers.new("c", "COLLISION")
body.collision.thickness_outer = 0.002
body.collision.cloth_friction = 12
ob = mesh("cloth", z["v"], z["f"])
for n in ("pin", "grow"):
    g = ob.vertex_groups.new(name=n)
    w = np.round(z[n], 2)
    for q in np.unique(w):
        if q > 0:
            g.add(np.where(w == q)[0].tolist(), float(q), "REPLACE")
m = ob.modifiers.new("cloth", "CLOTH")
s = m.settings
s.quality = 7
s.mass = float(z["mass"])
s.air_damping = 2.0
s.tension_stiffness = 25
s.compression_stiffness = 12
s.shear_stiffness = 4
s.bending_stiffness = float(z["bend"])
s.tension_damping = 10
s.compression_damping = 10
s.bending_damping = 0.8
s.vertex_group_mass = "pin"
s.pin_stiffness = 1.0
s.vertex_group_shrink = "grow"
s.shrink_min = -float(z["low"])
s.shrink_max = -float(z["high"])
m.collision_settings.distance_min = 0.002
m.collision_settings.collision_quality = 3
m.collision_settings.use_self_collision = False
n = int(z["frames"])
sc.frame_start, sc.frame_end = 1, n
m.point_cache.frame_start, m.point_cache.frame_end = 1, n
for f in range(1, n + 1):
    sc.frame_set(f)
e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
o = np.empty(len(z["v"]) * 3, np.float32)
e.data.vertices.foreach_get("co", o)
o = o.reshape(-1, 3)
np.save(a[1], np.stack([o[:, 0], o[:, 2], -o[:, 1]], 1))

"""Quick look at meshes: blender -b --python preview_bl.py -- in.npz out.png [az,el,dist,x,y,z ...]
The npz holds v0,f0,c0 (colour), v1,f1,c1 ...; metres or any unit, y up."""
import bpy, sys, math, os
import numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
z = np.load(a[0]); out = a[1]; cams = [tuple(float(x) for x in c.split(",")) for c in a[2:]]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
i = 0
while "v%d" % i in z:
    v = z["v%d" % i].astype(float); f = z["f%d" % i]; c = z["c%d" % i] if "c%d" % i in z else (0.7, 0.6, 0.5)
    v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)
    me = bpy.data.meshes.new("m"); me.from_pydata(v.tolist(), [], [[int(x) for x in p if x >= 0] for p in f]); me.polygons.foreach_set("use_smooth", [("s%d" % i) not in z] * len(me.polygons))
    ob = bpy.data.objects.new("m", me); sc.collection.objects.link(ob); m = bpy.data.materials.new("m"); m.diffuse_color = (*[float(x) for x in c], 1); me.materials.append(m)
    if ("w%d" % i) in z:
        ob.show_wire = True
        w = bpy.data.objects.new("w", me.copy()); sc.collection.objects.link(w); mod = w.modifiers.new("w", "WIREFRAME"); mod.thickness = float(z["w%d" % i]); w.data.materials.clear(); mm = bpy.data.materials.new("mm"); mm.diffuse_color = (0.05, 0.05, 0.1, 1); w.data.materials.append(mm)
    i += 1
sc.render.engine = "BLENDER_WORKBENCH"; sh = sc.display.shading; sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.show_shadows = False
cam = bpy.data.cameras.new("c"); cam.lens = 85; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.clip_end = 10000; cam.clip_start = 0.01
n = int(os.environ.get("PX", "700")); sc.render.resolution_x = n; sc.render.resolution_y = n; ims = []
for k, (az, el, d, x, y, zz) in enumerate(cams):
    cam.type = "ORTHO" if d < 0 else "PERSP"; cam.ortho_scale = abs(d); d = abs(d) * 3 if d < 0 else d
    t = Vector((x, -zz, y)); a_, e_ = math.radians(az), math.radians(el)
    p = t + Vector((math.sin(a_) * math.cos(e_), -math.cos(a_) * math.cos(e_), math.sin(e_))) * d
    co.location = p; co.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = out + ".%d.png" % k; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(sc.render.filepath); b = np.empty(n * n * 4, np.float32); im.pixels.foreach_get(b); ims.append(b.reshape(n, n, 4)); os.remove(sc.render.filepath)
cols = int(os.environ.get("COLS", len(ims)))
while len(ims) % cols: ims.append(np.zeros_like(ims[0]))
al = np.concatenate([np.concatenate(ims[r * cols:(r + 1) * cols], 1) for r in range(len(ims) // cols)][::-1], 0)
im = bpy.data.images.new("o", al.shape[1], al.shape[0]); im.pixels.foreach_set(al.ravel()); im.filepath_raw = out; im.file_format = "PNG"; im.save()

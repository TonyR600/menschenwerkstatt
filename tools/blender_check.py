"""Opens exported files in Blender and prints what arrived: blender --background --python tools/blender_check.py -- files... [picture.png]"""
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
pic = args.pop() if args[-1].endswith(".png") else None
at = 0.0
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.object.light_add(type="SUN", rotation=(0.8, 0.2, 0.5))
for f in args:
    before = set(bpy.data.objects)
    acts = set(bpy.data.actions)
    if f.endswith(".bvh"):
        bpy.ops.import_anim.bvh(filepath=f, global_scale=0.01, use_fps_scale=False)
    elif f.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=f)
    else:
        bpy.ops.import_scene.gltf(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.name.startswith("Icosphere") or (o.type == "MESH" and ("LOD1" in o.name or "LOD2" in o.name or "LOD3" in o.name)):
            o.hide_render = True
    arm = [o for o in new if o.type == "ARMATURE"][0]
    got = [a for a in bpy.data.actions if a not in acts]
    shapes = max([len(o.data.shape_keys.key_blocks) - 1 for o in new if o.type == "MESH" and o.data.shape_keys] or [0])
    print("FILE", f.replace("\\", "/").split("/")[-1], "bones", len(arm.data.bones), "meshes", sum(o.type == "MESH" for o in new), "shapes", shapes,
          "actions", [(a.name, round(a.frame_range[1] - a.frame_range[0])) for a in got][:6])
    got = [a for a in got if not a.name.startswith("Key")] or got      # expressions are an action of their own
    if got and arm.animation_data:
        arm.animation_data.action = got[0]
        if getattr(got[0], "slots", None):
            arm.animation_data.action_slot = got[0].slots[0]
        a, b = got[0].frame_range
        head = arm.pose.bones.get("Head")
        for t in (0.0, 0.25, 0.5):
            bpy.context.scene.frame_set(int(a + (b - a) * t))
            p = arm.matrix_world @ head.head
            q = arm.matrix_world @ arm.pose.bones["LeftFoot"].head
            print("  at", t, "head", [round(x, 3) for x in p], "left foot", [round(x, 3) for x in q])
    top = arm if arm.parent is None else arm.parent
    top.location.x += at
    at += 1.0
if pic:
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    s.display.shading.color_type = "TEXTURE"
    s.display.shading.show_shadows = True
    s.render.resolution_x, s.render.resolution_y = 1000, 700
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    cam.location = (at / 2 - 0.5 + 1.5, -5.5, 1.2)
    cam.rotation_euler = (Vector((at / 2 - 0.5, 0, 0.95)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 45
    s.camera = cam
    s.render.filepath = pic
    bpy.ops.render.render(write_still=True)

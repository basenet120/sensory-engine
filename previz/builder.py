"""previz builder — spec.json -> clay blockout frames + mp4.

Run under Blender headless:
    blender -b --factory-startup --python builder.py -- spec.json outdir

Renders PNG frames (frames/f####.png), copies frame 1 to <out>-f0.png, then
assembles <out>.mp4 with the brew ffmpeg CLI (yuv420p + faststart) — never
Blender's muxer. Exits nonzero on any failure (Blender happily exits 0 after
an unhandled --python exception, so we hard-exit ourselves).

Verified on Blender 5.2.0 LTS / macOS arm64. Gotchas honored:
- engine id is BLENDER_EEVEE (5.0 renamed it back from _NEXT); enum-probed.
- Workbench flat color needs scene.display.shading.color_type = 'MATERIAL'
  and reads material.diffuse_color (viewport display color).
- New-keyframe interpolation forced LINEAR via the edit preference (survives
  the 4.4+ slotted-action API churn), plus a best-effort fcurve pass.
"""

import json
import math
import os
import shutil
import subprocess
import sys
import traceback

import bpy
from mathutils import Matrix

# ---------------------------------------------------------------- palette

PALETTE = {
    "red":      (0.85, 0.08, 0.08),
    "orange":   (0.90, 0.45, 0.06),
    "yellow":   (0.92, 0.80, 0.08),
    "green":    (0.10, 0.62, 0.14),
    "cyan":     (0.06, 0.68, 0.72),
    "blue":     (0.08, 0.22, 0.85),
    "purple":   (0.48, 0.12, 0.70),
    "magenta":  (0.85, 0.10, 0.52),
    "clay":     (0.55, 0.55, 0.55),
    "emissive": (1.00, 1.00, 1.00),
}
DARK = (0.16, 0.16, 0.16)  # fixed accent for wheels / trunks

D2R = math.pi / 180.0


def rad(deg_xyz):
    return [d * D2R for d in deg_xyz]


# ---------------------------------------------------------------- materials

def get_material(color):
    """color: palette id string or [r,g,b] list."""
    emissive = False
    if isinstance(color, str):
        if color not in PALETTE:
            raise ValueError(f"unknown color id {color!r}; palette: {sorted(PALETTE)}")
        emissive = color == "emissive"
        rgb = PALETTE[color]
        name = f"previz_{color}"
    else:
        rgb = tuple(float(c) for c in color)
        name = "previz_%.2f_%.2f_%.2f" % rgb
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    rgba = (*rgb, 1.0)
    mat.diffuse_color = rgba  # <- what Workbench MATERIAL color mode renders
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = 0.65
        if emissive:
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = 3.0
    return mat


def assign(obj, mat):
    if obj.type == "MESH":
        obj.data.materials.clear()
        obj.data.materials.append(mat)


# ---------------------------------------------------------------- primitives
# Every builder returns the ROOT object; spec pos/rot/scale are applied to it.

def _active():
    return bpy.context.object


def _smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def _empty(name):
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=(0, 0, 0))
    e = _active()
    e.name = name
    return e


def _cube_part(name, size, offset, pivot, parent, rot_deg=(0, 0, 0)):
    """Unit cube baked to `size` meters, mesh shifted by `offset` relative to
    the object origin (the pivot) — so rotations swing about the pivot."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0))
    o = _active()
    o.name = name
    o.data.transform(Matrix.Translation(offset) @ Matrix.Diagonal((*size, 1)))
    o.location = pivot
    o.rotation_euler = rad(rot_deg)
    o.parent = parent
    return o


def make_box(spec):
    bpy.ops.mesh.primitive_cube_add(size=1)
    return _active()


def make_sphere(spec):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=32, ring_count=16)
    o = _active()
    _smooth(o)
    return o


def make_cylinder(spec):
    bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=32)
    o = _active()
    # keep caps flat: smooth only side polys
    for poly in o.data.polygons:
        poly.use_smooth = abs(poly.normal.z) < 0.5
    return o


def make_cone(spec):
    bpy.ops.mesh.primitive_cone_add(radius1=0.5, radius2=0, depth=1, vertices=32)
    o = _active()
    for poly in o.data.polygons:
        poly.use_smooth = abs(poly.normal.z) < 0.9
    return o


def make_wedge(spec):
    """1x1x1 ramp, slope rising toward +Y, centered like the box."""
    verts = [(-0.5, -0.5, -0.5), (0.5, -0.5, -0.5), (0.5, 0.5, -0.5),
             (-0.5, 0.5, -0.5), (-0.5, 0.5, 0.5), (0.5, 0.5, 0.5)]
    faces = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)]
    mesh = bpy.data.meshes.new("wedge")
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    o = bpy.data.objects.new("wedge", mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def make_ground(spec):
    bpy.ops.mesh.primitive_plane_add(size=1)
    return _active()


def make_cyclorama(spec):
    """Studio cyc: 20w floor (X) x 10 deep (+Y) x 6 high, r=2 fillet."""
    w, d, h, r, seg = 20.0, 10.0, 6.0, 2.0, 12
    profile = [(0.0, 0.0), (d - r, 0.0)]
    for i in range(1, seg + 1):
        t = (i / seg) * (math.pi / 2)
        profile.append((d - r + r * math.sin(t), r - r * math.cos(t)))
    profile.append((d, h))
    verts, faces = [], []
    for (y, z) in profile:
        verts += [(-w / 2, y, z), (w / 2, y, z)]
    for i in range(len(profile) - 1):
        a = i * 2
        faces.append((a, a + 1, a + 3, a + 2))
    mesh = bpy.data.meshes.new("cyclorama")
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    o = bpy.data.objects.new("cyclorama", mesh)
    bpy.context.scene.collection.objects.link(o)
    _smooth(o)
    return o


MANNEQUIN_POSES = {
    #            l_arm  r_arm  l_leg  r_leg   (rot X deg about the joint; -X = toward -Y = forward)
    "stand": (    5,    -5,     0,     0),
    "walk":  (   35,   -35,   -30,    30),
    "reach": (  -75,   -75,     5,    -5),
}


def make_mannequin(spec):
    """9-part blocky biped, 1.9 units tall, faces -Y, feet at z=0."""
    pose = spec.get("pose", "stand")
    if pose not in MANNEQUIN_POSES:
        raise ValueError(f"unknown pose {pose!r}; poses: {sorted(MANNEQUIN_POSES)}")
    la, ra, ll, rl = MANNEQUIN_POSES[pose]
    root = _empty("mannequin")
    _cube_part("head",  (0.22, 0.22, 0.24), (0, 0, 0.12),  (0, 0, 1.66), root)
    _cube_part("torso", (0.42, 0.22, 0.55), (0, 0, -0.275), (0, 0, 1.64), root)
    _cube_part("hips",  (0.36, 0.20, 0.24), (0, 0, -0.12), (0, 0, 1.09), root)
    _cube_part("l_arm", (0.11, 0.11, 0.62), (0, 0, -0.31), (-0.29, 0, 1.60), root, (la, 0, 0))
    _cube_part("r_arm", (0.11, 0.11, 0.62), (0, 0, -0.31), (0.29, 0, 1.60), root, (ra, 0, 0))
    _cube_part("l_leg", (0.15, 0.15, 0.80), (0, 0, -0.40), (-0.11, 0, 0.90), root, (ll, 0, 0))
    _cube_part("r_leg", (0.15, 0.15, 0.80), (0, 0, -0.40), (0.11, 0, 0.90), root, (rl, 0, 0))
    # feet pivot at the hip too, sharing the leg rotation -> swing rigidly with the leg
    _cube_part("l_foot", (0.14, 0.30, 0.10), (0, -0.06, -0.85), (-0.11, 0, 0.90), root, (ll, 0, 0))
    _cube_part("r_foot", (0.14, 0.30, 0.10), (0, -0.06, -0.85), (0.11, 0, 0.90), root, (rl, 0, 0))
    return root


def make_car_block(spec):
    """Box body + 4 cylinder wheels, faces +X, wheels resting on z=0."""
    root = _empty("car_block")
    _cube_part("body", (2.2, 1.0, 0.55), (0, 0, 0), (0, 0, 0.62), root)
    _cube_part("cabin", (1.0, 0.9, 0.4), (0, 0, 0), (-0.15, 0, 1.05), root)
    dark = get_material([*DARK])
    for i, (x, y) in enumerate([(0.72, 0.56), (0.72, -0.56), (-0.72, 0.56), (-0.72, -0.56)]):
        bpy.ops.mesh.primitive_cylinder_add(
            radius=0.32, depth=0.18, vertices=24,
            location=(x, y, 0.32), rotation=(math.pi / 2, 0, 0))
        w = _active()
        w.name = f"wheel_{i}"
        w.parent = root
        assign(w, dark)
        w["previz_fixed_color"] = True
    return root


def make_tree_cone(spec):
    """Dark trunk + colored cone, base at z=0."""
    root = _empty("tree_cone")
    bpy.ops.mesh.primitive_cylinder_add(radius=0.09, depth=0.5, vertices=16, location=(0, 0, 0.25))
    trunk = _active()
    trunk.name = "trunk"
    trunk.parent = root
    assign(trunk, get_material([*DARK]))
    trunk["previz_fixed_color"] = True
    bpy.ops.mesh.primitive_cone_add(radius1=0.55, radius2=0, depth=1.3, vertices=24, location=(0, 0, 1.15))
    cone = _active()
    cone.name = "canopy"
    cone.parent = root
    return root


KINDS = {
    "box": make_box, "sphere": make_sphere, "cylinder": make_cylinder,
    "cone": make_cone, "wedge": make_wedge, "ground": make_ground,
    "cyclorama": make_cyclorama, "mannequin": make_mannequin,
    "car_block": make_car_block, "tree_cone": make_tree_cone,
}


# ---------------------------------------------------------------- scene build

def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def build_object(ospec):
    kind = ospec["kind"]
    if kind not in KINDS:
        raise ValueError(f"unknown kind {kind!r}; kinds: {sorted(KINDS)}")
    root = KINDS[kind](ospec)
    root.name = ospec["id"]
    mat = get_material(ospec.get("color", "clay"))
    for o in [root] + list(root.children_recursive):
        if not o.get("previz_fixed_color"):
            assign(o, mat)
    root.location = ospec.get("pos", (0, 0, 0))
    root.rotation_euler = rad(ospec.get("rot", (0, 0, 0)))
    root.scale = ospec.get("scale", (1, 1, 1))
    for kf in ospec.get("keyframes", []):
        f = kf["frame"]
        if "pos" in kf:
            root.location = kf["pos"]
            root.keyframe_insert("location", frame=f)
        if "rot" in kf:
            root.rotation_euler = rad(kf["rot"])
            root.keyframe_insert("rotation_euler", frame=f)
        if "scale" in kf:
            root.scale = kf["scale"]
            root.keyframe_insert("scale", frame=f)
    return root


def track_to(obj, target_obj):
    c = obj.constraints.new("TRACK_TO")
    c.target = target_obj
    c.track_axis = "TRACK_NEGATIVE_Z"
    c.up_axis = "UP_Y"


def build_camera(cspec, frame_end):
    bpy.ops.object.camera_add()
    cam = _active()
    cam.name = "previz_cam"
    cam.data.lens = float(cspec.get("focal", 35))
    bpy.context.scene.camera = cam

    target = cspec.get("target", (0, 0, 1))
    aim = _empty("cam_target")
    aim.location = target

    rig = cspec.get("rig", "static")
    frm = cspec.get("from", (0, -10, 2))
    if cspec.get("keyframes"):
        for kf in cspec["keyframes"]:
            cam.location = kf["pos"]
            cam.keyframe_insert("location", frame=kf["frame"])
        track_to(cam, aim)
    elif rig == "static":
        cam.location = frm
        track_to(cam, aim)
    elif rig in ("dolly", "push_in"):
        cam.location = frm
        cam.keyframe_insert("location", frame=1)
        cam.location = cspec["to"]
        cam.keyframe_insert("location", frame=frame_end)
        track_to(cam, aim)
    elif rig == "orbit":
        cam.parent = aim
        cam.location = [f - t for f, t in zip(frm, target)]
        aim.rotation_euler = (0, 0, 0)
        aim.keyframe_insert("rotation_euler", frame=1)
        aim.rotation_euler = (0, 0, 2 * math.pi)
        # keyframe one past the end -> frame 1 and frame_end+1 coincide (seamless loop)
        aim.keyframe_insert("rotation_euler", frame=frame_end + 1)
        track_to(cam, aim)
    else:
        raise ValueError(f"unknown camera rig {rig!r}")
    return cam


def build_lights(preset, scale=1.0):
    def area(name, loc, energy, size):
        bpy.ops.object.light_add(type="AREA", location=loc)
        li = _active()
        li.name = name
        li.data.energy = energy * scale
        li.data.size = size
        aim = _empty(name + "_aim")
        aim.location = (0, 0, 1)
        track_to(li, aim)
        return li

    if preset == "three_point":
        area("key", (5, -5, 6), 1500, 4)
        area("fill", (-5, -4, 3), 500, 5)
        area("rim", (0, 6, 6), 800, 4)
    elif preset == "single_key":
        area("key", (5, -5, 6), 2000, 4)
    elif preset == "sun":
        bpy.ops.object.light_add(type="SUN", rotation=(50 * D2R, 0, 30 * D2R))
        _active().data.energy = 3.0
    else:
        raise ValueError(f"unknown light preset {preset!r}")


def force_linear_interpolation():
    for action in bpy.data.actions:
        fcurves = getattr(action, "fcurves", None)
        if fcurves is None:  # slotted-action future-proofing
            continue
        for fc in fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"


def setup_world():
    scene = bpy.context.scene
    world = scene.world or bpy.data.worlds.new("previz_world")
    scene.world = world
    gray = (0.28, 0.28, 0.28)
    world.color = gray  # Workbench 'WORLD' background reads this
    if world.use_nodes and world.node_tree:
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (*gray, 1.0)
            bg.inputs["Strength"].default_value = 1.0


def pick_engine(scene, name):
    # NOTE: the static bl_rna enum lists only BLENDER_EEVEE — Workbench/Cycles
    # are dynamic entries. Probe by assignment, don't trust enum_items.
    wanted = {"workbench": ["BLENDER_WORKBENCH"],
              "eevee": ["BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"]}[name]
    for w in wanted:
        try:
            scene.render.engine = w
            return w
        except TypeError:
            continue
    raise RuntimeError(f"no engine accepted for {name!r} (tried {wanted})")


def setup_render(rspec, outdir):
    scene = bpy.context.scene
    engine = rspec.get("engine", "workbench")
    pick_engine(scene, engine)
    # default AgX view transform desaturates the flat ID colors (red -> pink);
    # this is a control signal, keep colors literal
    scene.view_settings.view_transform = "Standard"
    if engine == "workbench":
        sh = scene.display.shading
        sh.light = "STUDIO"
        sh.color_type = "MATERIAL"      # flat per-material color
        sh.show_shadows = True
        sh.show_object_outline = True
        sh.background_type = "WORLD"
        scene.display.render_aa = "8"
    else:
        if hasattr(scene, "eevee"):
            scene.eevee.taa_render_samples = 16

    w, h = rspec.get("res", [704, 704])
    scene.render.resolution_x = int(w)
    scene.render.resolution_y = int(h)
    scene.render.resolution_percentage = 100
    scene.render.fps = int(rspec.get("fps", 24))
    scene.frame_start = 1
    scene.frame_end = int(rspec.get("frames", 24))
    frames_dir = os.path.join(outdir, "frames")
    os.makedirs(frames_dir, exist_ok=True)
    scene.render.filepath = os.path.join(frames_dir, "f")
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    return frames_dir


# ---------------------------------------------------------------- assembly

def find_ffmpeg():
    ff = shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg"
    if not os.path.exists(ff):
        raise RuntimeError("ffmpeg not found (brew ffmpeg expected)")
    return ff


def assemble(frames_dir, outdir, name, fps, n_frames):
    rendered = sorted(f for f in os.listdir(frames_dir) if f.endswith(".png"))
    if len(rendered) != n_frames:
        raise RuntimeError(f"expected {n_frames} frames, rendered {len(rendered)}")
    still = os.path.join(outdir, f"{name}-f0.png")
    shutil.copyfile(os.path.join(frames_dir, "f0001.png"), still)
    mp4 = os.path.join(outdir, f"{name}.mp4")
    cmd = [find_ffmpeg(), "-y", "-loglevel", "error",
           "-framerate", str(fps), "-i", os.path.join(frames_dir, "f%04d.png"),
           "-c:v", "libx264", "-crf", "18", "-preset", "medium",
           "-pix_fmt", "yuv420p", "-movflags", "+faststart", mp4]
    subprocess.run(cmd, check=True)
    if not os.path.exists(mp4) or os.path.getsize(mp4) == 0:
        raise RuntimeError("mp4 assembly produced nothing")
    return mp4, still


# ---------------------------------------------------------------- main

def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    if len(argv) != 2:
        raise SystemExit("usage: blender -b --factory-startup --python builder.py -- spec.json outdir")
    spec_path, outdir = argv
    with open(spec_path) as f:
        spec = json.load(f)
    os.makedirs(outdir, exist_ok=True)

    # new keyframes default to LINEAR (version-proof vs slotted-action API)
    bpy.context.preferences.edit.keyframe_new_interpolation_type = "LINEAR"

    clear_scene()
    setup_world()
    for ospec in spec.get("objects", []):
        build_object(ospec)
    rspec = spec.get("render", {})
    frame_end = int(rspec.get("frames", 24))
    build_camera(spec.get("camera", {}), frame_end)
    # workbench ignores scene lights (studio lighting); eevee sees them for
    # real, and with the Standard view transform full energy blows out
    light_scale = 0.35 if rspec.get("engine", "workbench") == "eevee" else 1.0
    build_lights(spec.get("lights", {}).get("preset", "three_point"), light_scale)
    force_linear_interpolation()
    bpy.context.view_layer.update()

    frames_dir = setup_render(rspec, outdir)
    bpy.ops.render.render(animation=True)

    name = rspec.get("out", "blockout")
    mp4, still = assemble(frames_dir, outdir, name,
                          int(rspec.get("fps", 24)), frame_end)
    print(f"PREVIZ_OK mp4={mp4} still={still} frames={frame_end}")


if __name__ == "__main__":
    try:
        main()
    except Exception:
        traceback.print_exc()
        sys.stdout.flush()
        sys.stderr.flush()
        os._exit(1)

"""Create original editable assets with Blender's background Python runner."""
from pathlib import Path
from math import radians, tau, cos, sin
import bpy
from mathutils import Vector

OUTPUT = Path(__file__).resolve().parents[1] / "assets"
OUTPUT.mkdir(exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, glow=0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*rgb, 1)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = 0.87
    shader.inputs["Emission Color"].default_value = (*rgb, 1)
    shader.inputs["Emission Strength"].default_value = glow
    return result


def empty(name, point=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = point
    return obj


def shape(name, point, scale, mat, parent=None, kind="box", bevel=0.025):
    if kind == "box":
        bpy.ops.mesh.primitive_cube_add(size=1)
    elif kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.5)
    else:
        top = 0.04 if kind == "cone" else 0.5
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.5, radius2=top, depth=1)
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.location = point
    obj.scale = scale
    obj.data.materials.append(mat)
    if kind == "box" and bevel:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        modifier = obj.modifiers.new("Rounded paint edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
    if kind == "sphere":
        for polygon in obj.data.polygons:
            polygon.use_smooth = True
    return obj


def beam(name, start, end, width, mat, parent):
    a, b = Vector(start), Vector(end)
    obj = shape(name, tuple((a+b)/2), (width, width, (b-a).length), mat, parent)
    obj.rotation_euler = (b-a).to_track_quat("Z", "Y").to_euler()
    return obj


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB", export_apply=True)


def hero():
    reset()
    root = empty("Keeper")
    coat = material("Oxblood wool", (0.46, 0.065, 0.036))
    cape = material("Autumn vermilion", (0.68, 0.13, 0.055))
    leather = material("Peat leather", (0.105, 0.058, 0.039))
    steel = material("Burnished iron", (0.27, 0.35, 0.33))
    skin = material("Warm face", (0.76, 0.44, 0.25))
    brass = material("Old brass", (0.75, 0.43, 0.13))
    flame = material("Lamp heart", (1, 0.48, 0.09), 2.5)
    body = empty("BodyRig", (0, 0, 0.88), root)
    shape("Tunic", (0, 0, 0.17), (0.69, 0.48, 0.74), coat, body, "sphere")
    shape("Belt", (0, -0.008, 0.02), (0.64, 0.46, 0.13), leather, body)
    shape("Buckle", (0, -0.25, 0.02), (0.16, 0.07, 0.14), brass, body)
    shape("Hood", (0, 0.036, 0.73), (0.64, 0.56, 0.65), cape, body, "sphere")
    shape("Face", (0, -0.258, 0.70), (0.43, 0.16, 0.39), skin, body, "sphere")
    for x in (-0.075, 0.075):
        shape("Eye", (x, -0.333, 0.72), (0.035, 0.035, 0.048), leather, body, "sphere")
    cloak = empty("CloakRig", (0, 0.21, 0.45), body)
    shape("Cloak", (0, 0.1, -0.35), (0.76, 0.25, 0.93), cape, cloak, "sphere")
    for side in (-1, 1):
        suffix = "L" if side < 0 else "R"
        leg = empty("Leg" + suffix, (0.18*side, 0, -0.05), body)
        shape("Trousers", (0, 0, -0.22), (0.24, 0.26, 0.53), leather, leg, "sphere")
        shape("Boot", (0, -0.08, -0.57), (0.25, 0.43, 0.29), steel, leg)
        arm = empty("Arm" + suffix, (0.36*side, 0, 0.42), body)
        shape("Shoulder", (0, 0.015, -0.04), (0.30, 0.36, 0.32), cape, arm, "sphere")
        shape("Sleeve", (0.055*side, -0.02, -0.265), (0.19, 0.25, 0.44), coat, arm, "sphere")
        hand = (0.10*side, -0.05, -0.43)
        shape("Gauntlet", hand, (0.19, 0.23, 0.21), steel, arm, "sphere")
        if side < 0:
            shape("Lantern glass", (-0.10, -0.095, -0.66), (0.24, 0.24, 0.30), flame, arm)
            for z in (-0.83, -0.48):
                shape("Lantern cap", (-0.10, -0.095, z), (0.30, 0.30, 0.09), brass, arm)
            for x in (-0.22, 0.02):
                shape("Lantern strut", (x, -0.205, -0.655), (0.038, 0.038, 0.34), brass, arm)
        else:
            beam("Spear haft", (0.1, 0.47, -0.43), (0.1, -1.00, -0.43), 0.074, leather, arm)
            tip = shape("Spearhead", (0.1, -1.03, -0.43), (0.25, 0.25, 0.48), brass, arm, "cone")
            tip.rotation_euler.x = radians(90)
    export("keeper")


def tower():
    reset()
    root = empty("Watchtower")
    dark = material("Oak shade", (0.23, 0.105, 0.052))
    wood = material("Warm oak", (0.44, 0.23, 0.11))
    light = material("Cut edges", (0.55, 0.31, 0.14))
    stone = material("Briar slate", (0.31, 0.35, 0.31))
    roof = [
        material("Verde shingle", (0.15, 0.36, 0.24)),
        material("Moss shingle", (0.23, 0.43, 0.27)),
        material("Deep shingle", (0.10, 0.28, 0.20))]
    gold = material("Antique bronze", (0.75, 0.43, 0.13))
    for x in (-0.94, 0.94):
        for y in (-0.94, 0.94):
            shape("Stone footing", (x, y, 0.24), (0.68, 0.68, 0.48), stone, root)
            shape("Oak pillar", (x, y, 1.41), (0.29, 0.32, 2.5), wood, root)
            shape("Column ruff", (x, y, 1.9), (0.36, 0.36, 0.18), gold, root)
    for y in (-0.94, 0.94):
        for direction in (-1, 1):
            beam("Cross brace", (direction*0.94, y, 0.58), (-direction*0.94, y, 1.87), 0.18, dark, root)
    for x in (-0.94, 0.94):
        beam("Side brace", (x, -0.94, 0.63), (x, 0.94, 1.91), 0.16, dark, root)
    shape("Deck rim", (0, 0, 2.17), (2.59, 2.59, 0.29), dark, root)
    for i in range(10):
        shape("Deck plank", (-1.14+i*0.254, 0, 2.36), (0.235, 2.55, 0.15), wood if i % 3 else light, root)
    for angle in range(4):
        a = angle * tau / 4
        post = shape("Railing", (1.12*cos(a), 1.12*sin(a), 2.67), (0.23, 2.17, 0.16), wood, root)
        post.rotation_euler.z = a
    cone = shape("Roof underlay", (0, 0, 3.5), (3.0, 3.0, 1.54), dark, root, "cone")
    cone.rotation_euler.z = tau / 16
    for row in range(5):
        radius = 1.45 - row * 0.24
        count = 16 if row < 3 else 12
        for i in range(count):
            a = i*tau/count + row*0.10
            piece = shape("Layered shingle", (radius*cos(a), radius*sin(a), 2.87+row*0.262), (0.51, radius*tau/count*0.94, 0.12), roof[(i+row*2)%len(roof)], root)
            piece.rotation_euler = (0, radians(43), a)
    shape("Roof finial", (0, 0, 4.47), (0.27, 0.27, 0.52), gold, root, "cone")
    export("watchtower")


hero()
tower()

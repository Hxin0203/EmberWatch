"""Build a mesh-free Blender action library from Bubble's CC0 NPC 1 GLB.

blender -b --factory-startup -P scripts/prepare-keeper-motion-reference.py -- input.glb output.blend
"""

import hashlib
import sys
from pathlib import Path

import bpy


def build(source: Path, output: Path) -> None:
    if output.suffix.lower() != ".blend" or output.exists():
        raise ValueError("Choose a new .blend file for the extracted library.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 60  # The three source clips end on whole frames at 60 Hz.
    bpy.ops.import_scene.gltf(filepath=str(source))
    (rig,) = [obj for obj in scene.objects if obj.type == "ARMATURE"]
    actions = {name: bpy.data.actions[name] for name in ("IDLE", "WALK", "RUN")}

    world = rig.matrix_world.copy()
    rig.parent = None
    rig.matrix_world = world
    for obj in list(scene.objects):
        if obj != rig:
            bpy.data.objects.remove(obj, do_unlink=True)
    for action in actions.values():
        action.use_fake_user = True
        action.asset_mark()
        action.asset_data.author = "Wixell (Bubble)"
        action.asset_data.description = f"{action.name} on the original Bubble NPC 1 rest skeleton"
    bpy.data.orphans_purge(do_recursive=True)

    rig.name = "Bubble NPC 1 - motion reference"
    rig["source"] = "Wixell / Bubble / art/3d/NPC 1.glb (CC0 1.0)"
    rig["source_sha256"] = hashlib.sha256(source.read_bytes()).hexdigest()
    rig.animation_data.action = actions["WALK"]
    rig.animation_data.action_slot = actions["WALK"].slots[0]
    scene.frame_start = 0
    scene.frame_end = round(actions["WALK"].frame_range[1])
    scene.frame_set(0)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                view = area.spaces.active.region_3d
                view.view_location = (0.0, 0.0, 0.55)
                view.view_distance = 3.4
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(output), compress=True)


if __name__ == "__main__":
    source_path, output_path = sys.argv[sys.argv.index("--") + 1:]
    build(Path(source_path).resolve(strict=True), Path(output_path).resolve())

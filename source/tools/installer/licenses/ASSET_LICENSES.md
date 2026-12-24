# One More Shift · Asset credits and notices · 0.4.2

The Windows game uses the Godot 4.8 stable engine. Its copyright notices and MIT license are in [Godot-LICENSE.txt](Godot-LICENSE.txt). Third-party library notices are in [Godot-COPYRIGHT.txt](Godot-COPYRIGHT.txt).

Barlow Medium, Barlow Condensed Bold and Barlow Condensed SemiBold are copyright 2017 The Barlow Project Authors. See the [SIL Open Font License 1.1](OFL_Barlow.txt).

The following notices refer to embedded game assets. Asset paths identify resources in the project. Original project work and licensed third-party content are identified separately. Rights in third-party content remain with its respective creators.

## Weapon models under Creative Commons Attribution 4.0

The following models are used under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The license permits sharing and adaptation subject to its terms. The authors do not endorse this game.

### M16A1

Created by Ed (https://sketchfab.com/ed3800). [Original model](https://sketchfab.com/3d-models/m16a1-6c9ab15df350473bb036361c59c953e4).

Changes to ar.glb — Reoriented (muzzle -Z in Godot), scaled to 1.0 m, origin moved to grip, Muzzle/SightPoint empties added; geometry/textures unchanged (1k).

### MP-5

Created by Buntollv (https://sketchfab.com/Buntollv). [Original model](https://sketchfab.com/3d-models/mp-5-2d17bc9e70704dfb87864f2593f53418).

Changes to smg.glb — Reoriented, scaled to 0.68 m, decimated 21,390 -> 9,699 tris, textures 4K -> 2K, origin at grip, Muzzle/SightPoint empties added.

Changes to models/weapons/smg.glb + smg_material textures — Manufacturer markings and warning label painted out of the base colour, normal and metallic-roughness maps; mesh unchanged.

### Remington 870 (PBR|GR)

Created by tris.blend (https://sketchfab.com/tris09). [Original model](https://sketchfab.com/3d-models/remington-870-pbrgr-26e37df4c38c4e8a9da8adeb4b66bff6).

Changes to pump.glb — Reoriented, scaled to 1.0 m, parts merged to Body/Pump(forend)/Trigger, textures 4K -> 2K, origin at grip, Muzzle/SightPoint empties added.

Changes to models/weapons/pump.glb + pump_remington_baseColor.png — ENV-A1: embedded 2K JPEG base colour (unloadable by Godot's libjpeg-turbo) re-encoded losslessly to PNG; pixels unchanged.

## Motion capture

The walking and running moves of the infected (assets/animations/infected/moves.tres) are adapted from two sources. The authors do not endorse this game.

### The 100STYLE Dataset

Created by Ian Mason. [Dataset](https://zenodo.org/records/8127870), used under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). This work is based on "The 100STYLE Dataset - Ian Mason" (https://zenodo.org/records/8127870), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).

Takes Zombie_FR, Drunk_FR, Drunk_TR1, LimpRight_FR, DragRightLeg_TR1, Angry_FW, Rushed_FW, BentForward_FR and Heavyset_FR. Changes — retargeted to the game skeleton, cut, looped, steps lengthened by up to 28 percent, feet locked, partly mixed with other takes.

### CMU Graphics Lab Motion Capture Database

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. Obtained through the [BVH conversion by B. Hahne](https://github.com/una-dinosauria/cmu-mocap). Free for use in research and commercial projects worldwide.

Takes 09_01, 09_02, 09_08, 09_09, 16_35, 16_36, 16_45, 16_46, 35_17 to 35_21 and 35_24. Changes — retargeted, cut, looped, steps lengthened, posture and arms changed.

## Sources and processing

Adobe Mixamo characters and motion data are incorporated into gameplay. See [Adobe Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html). Sound effects are integrated under the [Pixabay Content License](https://pixabay.com/service/terms/) or [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) as specified below.

| Resource | Source | Author | License | Source record | Date | Changes and processing |
|---|---|---|---|---|---|---|
| assets/characters/art02/operator.res | [Mixamo Swat Guy](https://www.mixamo.com/) via Ch15_nonPBR | Adobe Systems | [Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html), royalty-free game use | tier 0 prototype | 2026-12-17 | Full 46,301-triangle mesh from the existing character source, FBX to GLB to compressed Godot ArrayMesh. Uses mercenary.glb rig. |
| assets/characters/art02/masked.res | [Mixamo Gas Mask](https://www.mixamo.com/) via gasmask_char | Adobe Systems | Mixamo game use as above | tier 0 prototype | 2026-12-17 | Full 41,171-triangle mesh with the mercenary_b.glb rig. Same conversion as operator.res. |
| assets/characters/art02/operator_kit.res, masked_kit.res (GP-2.3) | [Mixamo Swat Guy / Gas Mask](https://www.mixamo.com/), derived from operator.res / masked.res | Adobe Systems | Mixamo game use as above | tier 0 prototype | 2026-12-17 | Same meshes plus a per-vertex kit ID (vertex colour: class, arm coordinate, side) baked from mesh islands, bones and atlas brightness; LODs regenerated. No new download. |
| assets/characters/art02/heavy_plate.res (GP-2.3) | [Mixamo Swat Guy](https://www.mixamo.com/) via operator.res | Adobe Systems | Mixamo game use as above | tier 0 prototype | 2026-12-17 | 1,308-triangle plate-carrier island of the operator in Spine2 rest space, weights removed; rigid heavy armour on the masked skin. |
| assets/characters/art02/helmet.res | [Mixamo Gas Mask](https://www.mixamo.com/) via gasmask_char | Adobe Systems | Mixamo game use as above | tier 0 prototype | 2026-12-17 | 714-triangle helmet island extracted into head space. Removed weights for rigid attachment. |
| game/enemies/field_kit.gdshader | original | project | original shader code | prototype | 2026-12-17 | GP-2.3: per-kit-ID palette (fabric, carrier, pouches, gloves, boots, helmet, gear), role armband, heavy bulk; no emission. Uses the existing licensed character textures. |
| assets/test/test_crate.glb | original (blender/scripts/make_test_cube.py) | project (generated) | original, no third-party content | tier 0 test | 2026-12-16 | procedural beveled cube, Principled BSDF material |
| assets/audio/*.ogg (24 files, rebuilt T1.13 by audio/scripts/build_sfx.py; sources below) | see rows below | see rows below | CC0 (+ original synth sub layer) | tier 0 placeholder | 2026-12-16 | layered, EQ, saturation, compression, clip-limit, peak-normalized -1 dBFS, libvorbis q6 48 kHz mono. Previous pure-synthesis set (gen_sfx.py) superseded |
| (source clip) Black Powder.wav (shots at 0.14 s and 2.94 s) -> revolver_shot_1, _2 | https://opengameart.org/content/gunshots | kurt | CC0 | tier 0 placeholder | 2026-12-16 | sliced single shot, HP/low-shelf EQ, pitch 1.00/1.04, layered with synth crack/thump |
| (source clip) 22 Magnum.wav (shot at 0.23 s) -> revolver_shot_3 | https://opengameart.org/content/gunshots | kurt | CC0 | tier 0 placeholder | 2026-12-16 | sliced, pitch 0.92, layered as above |
| (source clip) Unkown.wav (shot at 0.26 s) -> revolver_shot_4 | https://opengameart.org/content/gunshots | kurt | CC0 | tier 0 placeholder | 2026-12-16 | sliced, pitch 0.97, layered as above |
| (source pack) Kenney Impact Sounds 1.0: impactMetal_heavy_000-004, impactMetal_light_000-003, impactMetal_medium_000/001, impactPunch_medium_000-002, impactPunch_heavy_001/003, impactMining_002, impactWood_heavy_002, impactSoft_medium_001-003, impactSoft_heavy_001, footstep_concrete_000-003/002 -> shots (mech layer), reload, hit_body, hit_head, kill_confirm, footsteps, jump, land | https://kenney.nl/assets/impact-sounds (License.txt: CC0) | Kenney | CC0 | tier 0 placeholder | 2026-12-16 | trimmed, filtered, pitch-shifted, layered, saturated |
| (source pack) Kenney RPG Audio: metalClick, metalLatch, clothBelt, clothBelt2, cloth2, beltHandle1 -> dry_fire, cock, reload_open/close/insert, jump, land | https://kenney.nl/assets/rpg-audio | Kenney | CC0 | tier 0 placeholder | 2026-12-16 | trimmed, filtered, pitch-shifted, layered |
| (source pack) Kenney Interface Sounds: select_002, tick_001, tick_002 -> ui_click, ui_hover, hit_head tick layer | https://kenney.nl/assets/interface-sounds | Kenney | CC0 | tier 0 placeholder | 2026-12-16 | trimmed, high-passed, normalized |
| assets/audio/revolver_shot_1..4.ogg, revolver_reload_open/insert_1..3/close.ogg, revolver_cock.ogg (T1.14) | https://pixabay.com/sound-effects/desert-eagle-90136/ ; https://pixabay.com/sound-effects/revolver-spin-96947/ ; https://pixabay.com/sound-effects/clean-revolver-reload-6889/ | "Desert Eagle" (artist vabadus), "Revolver Spin" (ryansitz), "Clean Revolver Reload" (Dredile), all uploaded by Pixabay user freesound_community | Pixabay Content License (verified on live pages 2026-12-16: free use incl. modification, no attribution required; standalone redistribution of unmodified files prohibited) | tier 0 placeholder (owner-chosen reference) | 2026-12-16 | sliced, pitch-shifted, EQ, saturated, sub layer added, re-encoded Vorbis; only transformed derivatives are in repo, raw files are not |
| assets/audio/{grapple_fire_1..2, grapple_attach_1..2, grapple_reel_loop, grapple_release, slide_loop, wall_scrape_loop, wallrun_step_1..3, mantle, double_jump, walljump, jump, land, footstep_concrete_1..4, hit_body_1..3, hit_head, kill_confirm, ui_click, ui_hover}.ogg (T2.8, audio/scripts/build_real.py; supersedes the synthesized versions) | ~44 Pixabay clips, each page URL + author listed in the sound source appendix of ASSET_LICENSES.md plus Kenney Impact CC0 (impactMining_002, impactMetal_heavy_001) | Pixabay users freesound_community, akivavita, GreatToneColor, Universfield, SoundEffectsParty, DRAGON-STUDIO, Lucas_lesc, Soundque, FreeEverythingxx, Audley_Fergine, u_qqkrn9bn55; Kenney | Pixabay Content License (free use incl. modification, no attribution; standalone redistribution of raw files prohibited) / CC0 | tier 0 placeholder (owner-requested real recordings) | 2026-12-16 | trimmed, layered 2-4 recordings, EQ, pitch, light compression, crossfaded loops, peak -1 dBFS, libvorbis q6; no synthesized layers |
| assets/models/weapons/revolver.glb (+ blender/weapons/revolver.blend, blender/weapons/tex/revolver_{base,orm,normal}.png; v2 magnum rebuild) | original, built procedurally by blender/scripts/build_revolver.py (generic heavy double-action magnum silhouette; no real model's geometry, names, logos or markings copied) | project | original (project-owned) | own build | 2026-12-16 | spline/loft/sweep geometry, bevel + weighted normals, procedural PBR (blued steel, case-hardened parts, walnut) baked to 2K atlas |
| assets/models/weapons/sniper.glb (+ blender/weapons/sniper.blend, tex/sniper_{base,orm,normal}.png; T5.0a) | original, built procedurally by blender/scripts/build_sniper.py (classic bolt-action sniper profile, no mesh/logo/marking copied) | project | original (project-owned) | own build | 2026-12-16 | procedural textures baked to 1K |
| assets/characters/mercenary.glb (+ blender/scripts/build_enemy.py) | https://www.mixamo.com ("Swat Guy" character + 29 animations: Rifle Idle, Rifle Aiming Idle, Firing Rifle, Rifle Walk, Backwards Rifle Walk, Strafe L/R, Rifle Run, Rifle Kneel Idle, Rifle Crouch Walk, Taking Cover Idle, Stand To Cover, Hit Reaction x2, Standing React Small From Right, Head Hit, Hit To Head, Rifle Hit To Back, Falling Down, Getting Up x2, Dying Backwards, Falling Forward Death, Dying (headshot), Flying Back Death, Rifle Death, Falling Idle, Falling, Falling To Landing) | Adobe Systems (Mixamo) | Mixamo free licence per Adobe Mixamo FAQ (helpx.adobe.com/creative-cloud/faq/mixamo-faq.html, checked 2026-12-16): characters and animations royalty free for personal, commercial and non-profit projects incl. video games; downloaded by owner's Adobe account; not redistributable as a stand-alone asset pack | tier 0 placeholder (textured human) | 2026-12-16 | FBX -> GLB via Blender; decimated 46,301 -> 15,999 tris; textures 4K -> 2K (albedo/normal/metal-rough, roughness from glossiness); armature rotated 180 deg to face -Z, metres; hips location curves x0.01; clips renamed; original camo albedo unchanged |
| assets/characters/mercenary_b.glb | https://www.mixamo.com ("Gas Mask" character + same 29 animations as above) | Adobe Systems (Mixamo) | Mixamo free licence, see row above | tier 0 placeholder (textured human) | 2026-12-16 | same pipeline as mercenary.glb (15,999 tris, 2K textures); albedo unchanged (dark tactical gear, gas mask) |
| assets/audio/{smg_*,ar_*,pump_*,sniper_*,kick_whoosh_*,kick_impact_*,lash_*,explosion_*,skillshot,rope_creak_*,land_heavy_*,glass_*,grenade_bounce,hit_helmet,enemy_spotted_*,enemy_callout_*,enemy_pain_*,enemy_death_*,enemy_step*,enemy_grenade_beep,enemy_throw,enemy_stab}.ogg (T2.9, audio/scripts/build_weapons.py) | Pixabay clips listed in the sound source appendix of ASSET_LICENSES.md section T2.9 (https://pixabay.com/sound-effects/); OpenGameArt https://opengameart.org/content/gun-reload-sounds, /shotgun-reload-sound-effects, /gunshot-sounds | authors per sound_candidates.md (freesound_community, Universfield, ivanisms, DRAGON-STUDIO, others) / OpenGameArt uploaders; Kenney | Pixabay Content License (raw files not redistributed); CC0 (OGA, Kenney) | tier 0 placeholder | 2026-12-16 | sliced, layered 2-3 recordings, pitch/EQ/compression, loudness-matched to revolver_shot, 48 kHz Vorbis |
| assets/textures/pbr/concrete/{color,normal,rough}.jpg | https://ambientcg.com/a/Concrete034 (direct: https://ambientcg.com/get?file=Concrete034_2K-JPG.zip) | ambientCG (Lennart Demes) | CC0 1.0 | tier 1 final-quality PBR | 2026-12-16 | 2K JPG, Color/NormalGL/Roughness only, re-encoded JPEG q80/88 |
| assets/textures/pbr/lab/*.jpg | https://ambientcg.com/a/Concrete046 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/asphalt/*.jpg | https://ambientcg.com/a/Asphalt025B | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/corrugated/*.jpg (+metal.jpg) | https://ambientcg.com/a/CorrugatedSteel005 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above, Metalness kept |
| assets/textures/pbr/steel/*.jpg (+metal.jpg) | https://ambientcg.com/a/MetalPlates013 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/rust/*.jpg (+metal.jpg) | https://ambientcg.com/a/Metal041B | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/hazard/*.jpg (+metal.jpg) | https://ambientcg.com/a/PaintedMetal016 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/brick/*.jpg | https://ambientcg.com/a/Bricks097 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/wood/*.jpg | https://ambientcg.com/a/Planks037A | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/textures/pbr/rubber/*.jpg | https://ambientcg.com/a/Rubber004 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | downscaled to 1K |
| assets/textures/pbr/gravel/*.jpg | https://ambientcg.com/a/Gravel041 | ambientCG | CC0 1.0 | tier 1 | 2026-12-16 | as above |
| assets/materials/{skyline,skyline_fog,enemy_mercenary_readable}.gdshader, enemy_mercenary_*readable.tres; chunk props (game/world/chunks/chunk_dress.gd) | original | project | original | own build | 2026-12-16 | procedural shaders and merged-mesh props, no third-party content |
| assets/models/env/containers/barrel_steel_blue.glb | https://polyhaven.com/a/barrel_03 | Serhii Khromov (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/containers/cardboard_box.glb | https://polyhaven.com/a/cardboard_box_01 | Rahul Chaudhary (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 16952->2999 tris |
| assets/models/env/containers/cement_bag.glb | https://polyhaven.com/a/cement_bag | PierreB3D (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/street/concrete_barrier.glb | https://polyhaven.com/a/concrete_road_barrier_02 | Amal Kumar (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 23822->7999 tris |
| assets/models/env/roof/ac_unit_rusted.glb | https://polyhaven.com/a/exterior_aircon_unit | Monsta3D (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/street/fire_hydrant.glb | https://polyhaven.com/a/fire_hydrant | Gonçalo Felício (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 43158->8000 tris |
| assets/models/env/industrial/hand_truck.glb | https://polyhaven.com/a/hand_truck | Mutanzom3D (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 13220->8000 tris |
| assets/models/env/lights/lamp_hanging_industrial.glb | https://polyhaven.com/a/hanging_industrial_lamp | Kuutti Siitonen (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 9530->8000 tris |
| assets/models/env/industrial/storage_cart.glb | https://polyhaven.com/a/industrial_storage_cart | Jule Bielitz (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 18902->11999 tris |
| assets/models/env/industrial/tool_chest.glb | https://polyhaven.com/a/metal_tool_chest | Yann Kervran, John Hutcheson (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 13360->8000 tris |
| assets/models/env/containers/trash_can_metal.glb | https://polyhaven.com/a/metal_trash_can | GurJas Studios (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/ducts/duct_rect_converter.glb, assets/models/env/ducts/duct_round_bend_a.glb, assets/models/env/ducts/duct_round_bend_b.glb, assets/models/env/ducts/duct_round_brace.glb, assets/models/env/ducts/duct_round_double.glb, assets/models/env/ducts/duct_round_fan.glb, assets/models/env/ducts/duct_round_single.glb, assets/models/env/ducts/duct_round_triple.glb, assets/models/env/ducts/vent_rect_fan.glb | https://polyhaven.com/a/modular_airduct_circular_01 | Riley Queen (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/pipes/pipe_01.glb, assets/models/env/pipes/pipe_02.glb, assets/models/env/pipes/pipe_03.glb, assets/models/env/pipes/pipe_04.glb, assets/models/env/pipes/pipe_05.glb, assets/models/env/pipes/pipe_06.glb, assets/models/env/pipes/pipe_07.glb, assets/models/env/pipes/pipe_08.glb | https://polyhaven.com/a/modular_industrial_pipes_01 | Jorge Camacho (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 5788->3999 tris |
| assets/models/env/lights/light_fluorescent_tube.glb | https://polyhaven.com/a/mounted_fluorescent_lights | Ulan Cabanilla (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/containers/military_crate.glb | https://polyhaven.com/a/old_military_crate | Jack Mava (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 8670->8000 tris |
| assets/models/env/street/tyre_old.glb | https://polyhaven.com/a/old_tyre | MP (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/containers/plastic_crate.glb | https://polyhaven.com/a/plastic_crate_03 | Pacific Penguin (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 21740->5999 tris |
| assets/models/env/industrial/generator_portable.glb | https://polyhaven.com/a/portable_generator | James Ray Cock (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 26419->12000 tris |
| assets/models/env/industrial/rollershutter_door.glb, assets/models/env/industrial/rollershutter_door_graffiti.glb | https://polyhaven.com/a/rollershutter_door | MP (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/lights/security_light.glb | https://polyhaven.com/a/security_light | Maximilian Schuster (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/industrial/shelf_steel_frame.glb | https://polyhaven.com/a/steel_frame_shelves_01 | James Ray Cock (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); scale x0.1 to real size |
| assets/models/env/industrial/tool_cart.glb | https://polyhaven.com/a/tool_cart | Savva Zakharov (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 29394->12000 tris |
| assets/models/env/containers/trash_bag.glb | https://polyhaven.com/a/trashbag | Benny Weimer (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 4482->3999 tris |
| assets/models/env/industrial/electrical_cabinet_small.glb | https://polyhaven.com/a/utility_box_01 | James Ray Cock (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/industrial/electrical_cabinet_wide.glb | https://polyhaven.com/a/utility_box_02 | James Ray Cock (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/street/manhole_cover.glb | https://polyhaven.com/a/water_manhole_cover | Raunox (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared); decimated 6301->3999 tris |
| assets/models/env/containers/crate_wood_long.glb | https://polyhaven.com/a/wooden_crate_01 | James Ray Cock (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/containers/crate_wood_large.glb | https://polyhaven.com/a/wooden_crate_02 | James Ray Cock, Jurita Burger (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/models/env/industrial/rack_worn_metal.glb | https://polyhaven.com/a/worn_metal_rack | Luca B (Poly Haven) | CC0 1.0 | tier 1 env prop | 2026-12-17 | ENV-A1 (blender/env/process_env_props.py): variant/kit piece split, joined, origin reset, convex collision child, base colour desat 15%/darken 8%, roughness floor 0.12, 1K textures moved to assets/models/env/_tex/ (shared) |
| assets/textures/env/concrete_hangar_floor/*.jpg | https://polyhaven.com/a/hangar_concrete_floor | Dimitrios Savva (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | 1K JPG Diffuse/nor_gl/Rough(/Metal), renamed color/normal/rough/metal, re-encoded JPEG q88 |
| assets/textures/env/tread_plate_rusty/*.jpg | https://polyhaven.com/a/metal_grate_rusty | Rob Tuytel, Dimitrios Savva (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | 1K JPG Diffuse/nor_gl/Rough(/Metal), renamed color/normal/rough/metal, re-encoded JPEG q88 |
| assets/textures/env/metal_plate_floor/*.jpg | https://polyhaven.com/a/metal_plate | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | 1K JPG Diffuse/nor_gl/Rough(/Metal), renamed color/normal/rough/metal, re-encoded JPEG q88 |
| assets/textures/env/factory_wall_panels/*.jpg | https://polyhaven.com/a/factory_wall | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | 1K JPG Diffuse/nor_gl/Rough(/Metal), renamed color/normal/rough/metal, re-encoded JPEG q88 |
| assets/textures/env/concrete_block_wall/*.jpg | https://polyhaven.com/a/concrete_block_wall_02 | Charlotte Baglioni (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | 1K JPG Diffuse/nor_gl/Rough(/Metal), renamed color/normal/rough/metal, re-encoded JPEG q88 |
| assets/models/env/_tex/*.jpg, *.png | see the Poly Haven prop rows above (textures of those props) | Poly Haven authors above | CC0 1.0 | tier 1 | 2026-12-17 | extracted from the processed props, graded as described, de-duplicated by hash |
| assets/test/test_tone.ogg | original (generated with FFmpeg sine source during T0 toolchain check, see docs/TOOLCHAIN.md FFmpeg row) | project (generated) | original, no third-party content | tier 0 test | 2026-12-16 | 0.5 s sine tone, Vorbis 44.1 kHz mono |
| assets/models/props/kit/*.gltf, *.bin (34 props: pallets, pallet racks, ISO containers 20/40 ft x 5 colours, box semi trailer, horizontal tank, silo, IBC tote, roller conveyor, IPE/HEB beams, railing, catwalk, catwalk stair, rubble chunks/pile, broken slab; PROPS-K1) | original, built procedurally by blender/scripts/props_kit_build.py + props_kit_lib.py | project | original (project-owned geometry) | own build | 2026-12-17 | procedural geometry, bevel + weighted normals, box-projected UVs, convex collision boxes (-convcolonly); textures see rows below |
| assets/models/props/kit/textures/{container_*,paint_orange,paint_yellow,paint_white}_*.jpg | https://polyhaven.com/a/container_side | Dimitrios Savva (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | 1K diff/nor_gl/arm; colour graded per variant (hue shift, saturation, value, warm-grey tint), roughness scaled, re-encoded JPEG |
| assets/models/props/kit/textures/container_rust_*.jpg | https://polyhaven.com/a/rusty_painted_metal | Amal Kumar (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/{paint_blue,paint_white_smooth}_*.jpg | https://polyhaven.com/a/blue_metal_plate | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/paint_green_rust_*.jpg | https://polyhaven.com/a/green_metal_rust | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/steel_rust_*.jpg | https://polyhaven.com/a/rust_coarse_01 | Dimitrios Savva, Rico Cilliers (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/steel_dark_*.jpg | https://polyhaven.com/a/metal_plate | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/grate_plate_*.jpg | https://polyhaven.com/a/metal_grate_rusty | Rob Tuytel, Dimitrios Savva (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/wood_pallet_*.jpg | https://polyhaven.com/a/rough_wood | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/cardboard_*.jpg | https://polyhaven.com/a/plywood | Rob Tuytel (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/concrete_rubble_*.jpg | https://polyhaven.com/a/concrete_debris | Amal Kumar (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/models/props/kit/textures/concrete_rough_*.jpg | https://polyhaven.com/a/rough_concrete | Dimitrios Savva (Poly Haven) | CC0 1.0 | tier 1 | 2026-12-17 | as above |
| assets/audio/ambience/amb_*.ogg (beds + details, AU2) | original (audio/scripts/build_ambience.py) | project (generated) | original, no third-party content | own build | 2026-12-17 | shaped noise, hum, modal synthesis, circular reverb; loop-exact beds |
| assets/audio/{impact_concrete_*,impact_metal_*,impact_wood_*,impact_glass_*,impact_ricochet_*,shell_brass_*,shell_shotgun_*,enemy_whiz_*,panel_rattle_*,door_open}.ogg (AU3) | original (audio/scripts/build_impacts.py) | project (generated) | original, no third-party content | own build | 2026-12-17 | modal synthesis + shaped noise + small-room IR |
| assets/audio/enemy_shot_1..3.ogg (AU3) | derived from this repo's assets/audio/ar_shot_1..3.ogg (see the T2.9 row) | as ar_shot (T2.9 row) | as ar_shot: Pixabay Content License / CC0 (transformed derivative only) | tier 0 placeholder | 2026-12-17 | pitched down 0.83-0.9, low-pass 6.5 kHz, +3 dB at 180 Hz, soft saturation |
| assets/audio/{shot_sub_*,gun_mech_*,gun_tail_indoor_*,gun_tail_outdoor_*}.ogg (AU4) | original (audio/scripts/build_gunfeel.py) | project (generated) | original, no third-party content | own build | 2026-12-17 | synthesized punch, action clicks, IR tails, slap echoes |
| assets/audio/footstep_metal_1..4.ogg (AU4) | derived from this repo's assets/audio/footstep_concrete_1..4.ogg (see the T2.8 row) + synthesized grate resonance | as footstep_concrete (T2.8 row) + project | as footstep_concrete: Pixabay Content License / CC0 (transformed derivative only) | tier 0 placeholder | 2026-12-17 | layered with modal metal resonance and rattle grains |
| assets/vegetation/grass_medium_02/ (glTF 1k + bin + textures) | https://polyhaven.com/a/grass_medium_02 | Rico Cilliers (Poly Haven) | CC0 1.0 | tier 1 env vegetation | 2026-12-17 | ART-OUT: unmodified official 1k glTF download; placed by game/world/dress/vegetation.gd (runtime: alpha-scissor, muted tint, MultiMesh) |
| assets/vegetation/fern_02/ (glTF 1k + bin + textures) | https://polyhaven.com/a/fern_02 | Rob Tuytel (scan), Rico Cilliers (model) (Poly Haven) | CC0 1.0 | tier 1 env vegetation | 2026-12-17 | ART-OUT: unmodified official 1k glTF download; placed by game/world/dress/vegetation.gd (runtime: alpha-scissor, muted tint, MultiMesh) |
| assets/vegetation/shrub_02/ (glTF 1k + bin + textures) | https://polyhaven.com/a/shrub_02 | Rico Cilliers (Poly Haven) | CC0 1.0 | tier 1 env vegetation | 2026-12-17 | ART-OUT: unmodified official 1k glTF download; placed by game/world/dress/vegetation.gd (runtime: alpha-scissor, muted tint, MultiMesh) |
| assets/vegetation/shrub_03/ (glTF 1k + bin + textures) | https://polyhaven.com/a/shrub_03 | Rico Cilliers (Poly Haven) | CC0 1.0 | tier 1 env vegetation | 2026-12-17 | ART-OUT: unmodified official 1k glTF download; placed by game/world/dress/vegetation.gd (runtime: alpha-scissor, muted tint, MultiMesh) |
| assets/vegetation/celandine_01/ (glTF 1k + bin + textures) | https://polyhaven.com/a/celandine_01 | Rob Tuytel (photo), Rico Cilliers (model) (Poly Haven) | CC0 1.0 | tier 1 env vegetation | 2026-12-17 | ART-OUT: unmodified official 1k glTF download; placed by game/world/dress/vegetation.gd (runtime: alpha-scissor, muted tint, MultiMesh) |
| assets/audio/{enemy_fly_whoosh_1..2,heal,heartbeat}.ogg (GP-2.3) | original (audio/scripts/build_gp23.py) | project (generated) | original, no third-party content | own build | 2026-12-17 | shaped noise, sine sweeps, soft saturation; loudness-matched with ffmpeg ebur128 |
| assets/audio/{revolver_shot_*,pump_shot_*,pump_rack,smg_shot_*,ar_shot_*,sniper_shot_*,impact_{concrete,metal,wood,glass,ricochet}_*,hit_body_*,hit_head,hit_helmet,kill_confirm,lash_fire,lash_yank,lash_hold_loop,kick_impact_*,kick_whoosh_*,shot_sub_*,gun_mech_*,gun_tail_*}.ogg (GP-2.3 reprocess) | derived from this repo's own earlier versions of the same files (see the T1.14, T2.8, T2.9, AU3, AU4 rows above) + original synthesized layers | as the earlier rows: Pixabay Content License / CC0 (transformed derivatives only) + project | as the earlier rows + original | tier 0 placeholder | 2026-12-17 | audio/scripts/build_gp23.py: added synthesized crack/sub/tick layers, transient shaping, EQ, tail shaping, per-category LUFS-I match, soft limit (peak under -1 dBFS) |
| assets/models/weapons_v2/sniper_ph.glb (GP-2.4 candidate, not wired in; blender/scripts/prep_weapons_v2.py) | https://polyhaven.com/a/bolt_action_rifle_7_62 (official 2K glTF from dl.polyhaven.org) | Mateusz Sadek (Poly Haven) | CC0 1.0 | tier 1 candidate (pending owner approval) | 2026-12-17 | Turned to the project weapon convention (muzzle -Z in Godot, origin at the firing-hand palm on the stock wrist), real size 1.23 m kept. bolt_a + bolt_b joined to Bolt (pivot on the bore axis), Trigger pivot moved to its top, scope glass split into ScopeLensFront/ScopeLensRear, Muzzle / SightPoint / SightPoint_Iron / SightPoint_Scope empties added. The RedDot sight is our own part from assets/models/weapons/sniper.glb. Textures are unchanged 2K JPEGs, re-encoded at q92. |
| assets/arms_v2/fp_arms_swat.glb (+ fp_arms_swat_file*_arm.png; GP-2.4 candidate, not wired in; blender/scripts/prep_arms_v2.py) | [Mixamo Swat Guy](https://www.mixamo.com/) via Ch15_nonPBR.fbx (same licensed source as assets/characters/art02/operator.res) | Adobe Systems (Mixamo) | [Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html), royalty-free game use | tier 0 candidate (pending owner approval) | 2026-12-17 | Arms cut from the full mesh, keeping the elbow half of the upper arm, forearm, glove and strap islands: 11,074 tris. Kept the Mixamo arm, hand and finger bones (prefix stripped) and added Right/LeftPalmSocket empties. Turned to face -Z with the origin at the eye. Sleeve atlas region cropped to 2K and the other atlas downscaled 4K to 2K. Dropped the nonPBR gloss, specular and emission maps; roughness is constant 0.78 and metallic 0. |
| assets/models/weapons_v2/ar_v2.glb | original (blender/scripts/weapons_v2_build.py) | project | original, no third-party content | tier 0 | 2026-12-17 | Blender, 28,788 triangles, separate magazine and trigger, iron sight and muzzle markers. |
| assets/models/weapons_v2/smg_v2.glb | original (blender/scripts/weapons_v2_build.py) | project | original, no third-party content | tier 0 | 2026-12-17 | Blender, 23,888 triangles, separate magazine and trigger, iron sight and muzzle markers. |
| assets/models/weapons_v2/pump_v2.glb | original (blender/scripts/weapons_v2_build.py) | project | original, no third-party content | tier 0 | 2026-12-17 | Blender, 22,744 triangles, sliding pump and trigger, sight and muzzle markers. |
| game/enemies/gore/operator_*.res, masked_*.res | [Mixamo Swat Guy / Gas Mask](https://www.mixamo.com/), derived from operator_kit.res and masked_kit.res | Adobe Systems | Mixamo game use as above | tier 0 prototype | 2026-12-17 | tests/bake_gore.gd separates each existing rig into six meshes for runtime dismemberment. |
| game/combat/ammo_case.gdshader | original (7237689) | project | original shader code | own build | 2026-12-17 | Procedural cartridge stencils and stripes. game/combat/ammo_drop.gd renders the existing military_crate.glb at 69% scale using its albedo, normal and ORM maps. The source crate and maps are credited above to Jack Mava, Poly Haven, CC0 1.0. |
| game/weapons/muzzle_flash.gdshader | original (ccf6f4e) | project | original shader code | own build | 2026-12-17 | Procedural sphere deformation and emissive falloff aligned to the viewmodel field of view. No texture files. |
| game/weapons/viewmodel.gdshader | project shader with updated material response (ccf6f4e) | project | original shader code | own build | 2026-12-17 | game/weapons/view_materials.gd binds the existing ambientCG MetalPlates013 and Rubber004 roughness maps for steel and polymer on the V2 weapons. Source textures are credited above under assets/textures/pbr/. |
| game/weapons/first_person_arms.gd | procedural meshes generated at runtime (d4609b1, 0a6271e) | project | original geometry and patterns | own build | 2026-12-17 | Articulated gloved fingers and trigger contacts. The script generates the glove surface patterns and assigns viewmodel materials. |
| game/fx/gore_cut.tres | original (88ae1c3) | project | original shader code | own build | 2026-12-17 | Procedural surface and edge variation on the cut faces. The derived character meshes retain the separate source credits above. |
| assets/models/sw_foundry/roller.glb | original (blender/scripts/sw_foundry.py, 2dec7e6) | project | original geometry and material slots | own build | 2026-12-17 | Roller conveyor, 7,692 triangles. Blender generator uses project helpers props_kit_lib.py and weapon_lib.py. Named slots map to ChunkMats by name (paint_blue, trim_light, trim, steel, paint_yellow). No embedded images or external buffers. |
| assets/models/sw_foundry/press.glb | original (blender/scripts/sw_foundry.py, 2dec7e6) | project | original geometry and material slots | own build | 2026-12-17 | Hydraulic press, 7,456 triangles. Blender generator uses project helpers props_kit_lib.py and weapon_lib.py. Named slots map to ChunkMats by name (trim, paint_green, paint_blue, paint_yellow, trim_light, steel, lamp_dim, paint_red). No embedded images or external buffers. |
| assets/models/sw_foundry/hoist.glb | original (blender/scripts/sw_foundry.py, 2dec7e6) | project | original geometry and material slots | own build | 2026-12-17 | Overhead hoist, 4,496 triangles. Blender generator uses project helpers props_kit_lib.py and weapon_lib.py. Named slots map to ChunkMats by name (paint_blue, trim, trim_light, steel, paint_yellow). No embedded images or external buffers. |
| assets/models/sw_foundry/coiler.glb | original (blender/scripts/sw_foundry.py, 2dec7e6) | project | original geometry and material slots | own build | 2026-12-17 | Sheet-metal coiler, 6,368 triangles. Blender generator uses project helpers props_kit_lib.py and weapon_lib.py. Named slots map to ChunkMats by name (paint_blue, trim, paint_yellow, trim_light, steel, paint_green). No embedded images or external buffers. |
| assets/models/sw_vehicle/utility_van.glb | original (blender/scripts/sw_vehicle.py, 6c49e6e) | project | original geometry and materials | own build | 2026-12-17 | Utility van with six meshes and 20,972 triangles shared across cargo, service, refrigeration and crew variants. game/world/chunks/sw_vehicle.gd assigns ChunkMats paint to BodyPaint on Shell and SlidingDoor. Mouldings, Hardware, Glazing and Optics use procedural vertex colours and PBR values. No source images, imported parts or external buffers. |
| game/world/chunks/sw_hvac.gd | runtime generator (6951c90) | project | original geometry | own build | 2026-12-17 | Condenser casings, fan blades, guards, fins and service piping generated in ChunkBase surface batches. game/world/chunks/chunk_roof.gd selects paint_blue or paint_green. Existing ChunkMats provide paint_white, paint_yellow, cable, lamp_dim, pipe_brass, rubber, steel, trim and trim_light. |
| game/weapons/weapon_finishes.gd | project material definitions (17a487b) | project | original material parameters | own build | 2026-12-17 | Shared base colours, metallic and roughness values for Blue steel, Machined edges, Phosphate, Polymer, Rubber and Witness paint on held and world weapons. No new texture files. |
| game/weapons/revolver_reflex.gd | runtime generator (ecf3cba, aca9165) | project | original geometry | own build | 2026-12-17 | Low-profile revolver reflex sight with a sloping hood, mount and glass. Named metal surfaces use the shared parameters from game/weapons/weapon_finishes.gd. |
| game/weapons/reflex.gdshader | original (ecf3cba, aca9165) | project | original shader code | own build | 2026-12-17 | Procedural sight glass and collimated reticle for the revolver and its inspection view. No new texture files. |
| game/world/chunks/sw_freight_models.gd | runtime generator (93db331) | project | original geometry | own build | 2026-12-17 | Six reusable freight meshes for a tank, two case sizes, open and closed carton pallets and a drum pallet. Existing ChunkMats colours are baked into vertices on the shared freight material. No external models or new images. |
| game/world/hazards/trap_profiles.gd | runtime generator (ad38529) | project | original geometry | own build | 2026-12-17 | Faceted catch panels, guard frame, signal housings and two shear drums used by game/world/hazards/scrap_roller.gd. Each mesh surface uses its existing HazardMats material. No imported geometry or images. |
| game/world/hazards/shock_response.gd | runtime effect (ad38529) | project | original geometry and material | own build | 2026-12-17 | Short electrical arcs follow the hit limb. ImmediateMesh draws vertex-coloured triangles with an additive StandardMaterial3D. Existing hazard effects and audio are reused. No new recordings or textures. |
| game/world/chunks/forest_mesh.gd | runtime generator (06e321e, 82179fe) | project | original geometry and material parameters | own build | 2026-12-17 | Faceted conifers, ferns, boulders, cliffs and terrain banks in crossing_woods.gd. Pine colours are flat. Rock, earth and moss use the existing ambientCG Gravel041 maps listed above, via ChunkMats. No new texture files. |
| game/world/chunks/route_seal.gd | runtime generator (7b3d2e8) | project | original geometry | own build | 2026-12-17 | Reusable industrial shutters, louvres, gatehouses and rooftop equipment for closed passages. Built using existing ChunkBase geometry and ChunkMats. No additional mesh or texture imports. |
| assets/audio/{gun_pistol,gun_revolver,gun_pump,gun_smg,gun_ar,gun_carbine,gun_dmr,gun_sniper,gun_lmg,gun_kiln_arc,gun_kiln_scatter,gun_midge,gun_splitter,gun_ridgeback}_1..3.ogg, hit_{flesh,limb,skull}_1..3.ogg (FEEL) | derived from this repo's assets/audio (revolver, pump, smg, ar and sniper shots, impacts, hit and hazard sounds, see their rows) plus synthesized punches (tools/build_gun_sounds.py) | as the source rows | as the source rows: Pixabay Content License / CC0 / own synthesis (transformed derivative only) | tier 0 placeholder | 2026-12-23 | cut, filtered, layered, soft limited |
| assets/fonts/Barlow-Medium.ttf, BarlowCondensed-Bold.ttf, BarlowCondensed-SemiBold.ttf | https://github.com/jpt/barlow | The Barlow Project Authors | SIL OFL 1.1 | Font license supplied | 2017 | Fonts bundled for game menus and HUD. |
| assets/models/arch/**/*.glb | blender/arch/build_floor_street.py, build_rail.py, build_structure.py, build_trim.py | project | original geometry | ENV-K1 | 2026-12-17 | 42 modular architectural meshes built with arch_lib.py. |
| assets/textures/arch/decals/* | blender/arch/make_decals.py | project | original procedural textures | ENV-K1 | 2026-12-17 | Surface wear, markings and relief maps. |
| assets/models/hazards/*.glb | blender/hazards/build_*.py | project | original geometry | ENV-H1 | 2026-12-17 | Six hazard models built using hazard_lib.py and shared material slots. |
| assets/audio/hazards/*.ogg | blender/hazards/synth_hazard_sfx.py | project | synthesized effects | ENV-H1 | 2026-12-17 | Fourteen nonverbal effects synthesized from noise and oscillators. |
| assets/models/props_lash/*.glb | blender/props_lash/build_props_lash.py | project | original geometry | ENV-L1 | 2026-12-17 | Seven prop meshes for cables, chains, hooks, lamps and debris. |
| assets/models/props_lash/sfx/*.ogg | blender/props_lash/synth_prop_sfx.py | project | synthesized effects | ENV-L1 | 2026-12-17 | Seventeen procedural impact sounds. |

## Sound source appendix

The lists below identify source effects used in production. Sound identifiers refer to [Pixabay sound effects](https://pixabay.com/sound-effects/). The final effects combine selections with editing, synthesis and other processing as detailed above.


## Grapple

| Clip (author) | URL slug | Used in |
|---|---|---|
| Crossbow Firing (freesound_community) | film-special-effects-crossbow-firing-95020 | grapple_fire_1 (release thwack) |
| Whip Crack (Universfield) | film-special-effects-whip-crack-123738 | grapple_fire_1 (cable crack) |
| ROPEMvmt Rope Zip Slow MP 6 (freesound_community) | film-special-effects-ropemvmt-rope-zip-slow-mp-6-96318 | grapple_fire_1, _2 (cable whizz) |
| Compressed Air Gun Burst (SoundEffectsParty) | film-special-effects-compressed-air-gun-burst-504173 | grapple_fire_1, _2 (pneumatic burst) |
| grappling gun (akivavita) | film-special-effects-grappling-gun-132447 | grapple_fire_2 (launch), grapple_attach_2 (hit), grapple_reel_loop (winch) |
| Crossbow Shot (freesound_community) | film-special-effects-crossbow-shot-85570 | grapple_fire_2 |
| Whip Snap (Universfield) | film-special-effects-whip-snap-242215 | grapple_fire_2, grapple_release |
| High Clank (freesound_community) | film-special-effects-high-clank-86142 | grapple_attach_1, mantle (soft) |
| Metal Clang sound (freesound_community) | film-special-effects-metal-clang-sound-81634 | grapple_attach_1, grapple_release |
| metal clanks (freesound_community) | film-special-effects-metal-clanks-63680 | grapple_attach_2 |
| Impact Thud (DRAGON-STUDIO) | film-special-effects-impact-thud-372473 | grapple_attach_1/_2 (low thud), hit_body, kill_confirm |
| Tools Ratchet (freesound_community) | technology-tools-ratchet-33787 | grapple_reel_loop (ratchet) |
| Hook_Sound (freesound_community) | film-special-effects-hook-sound-37232 | grapple_release (unclip) |
| Kenney Impact Sounds impactMining_002, impactMetal_heavy_001 (CC0) | https://kenney.nl/assets/impact-sounds | grapple_attach_1/_2 (concrete bite) |

## Movement

| Clip (author) | URL slug | Used in |
|---|---|---|
| Scraping (freesound_community) 68271 and 106682 | film-special-effects-scraping-68271, ...-106682 | slide_loop; wall_scrape_loop (106682, hp) |
| Metal Scraping Metal (freesound_community) | film-special-effects-metal-scraping-metal-108325 | wall_scrape_loop |
| Cloth Grab Foley (Soundque) | household-cloth-grab-foley-soundque-foley-recording-445581 | wall_scrape_loop, mantle |
| Footsteps on Gravel - 2 (DRAGON-STUDIO) | film-special-effects-footsteps-on-gravel-2-397986 | wallrun_step_1..3, walljump |
| BackpackJumpRustle (freesound_community) | film-special-effects-backpackjumprustle-37551 | wallrun_step, jump, double_jump, walljump |
| Jumping Up On Ledge (freesound_community) | household-jumping-up-on-ledge-84640 | mantle |
| Whoosh Effect / Simple Whoosh (DRAGON-STUDIO) | film-special-effects-whoosh-effect-382717, ...-simple-whoosh-382724 | double_jump / jump, walljump |
| walking on concrete ver 2 (FreeEverythingxx) | film-special-effects-walking-on-concrete-ver-2-268513 | footstep_concrete_1..4, jump |
| land2 (freesound_community), JumpLanding (u_qqkrn9bn55), Human Impact on Ground (freesound_community) | film-special-effects-land2-43790, ...-jumplanding-398256, ...-human-impact-on-ground-6982 | land; hit_body_3 |

## Hits, UI

| Clip (author) | URL slug | Used in |
|---|---|---|
| Punch 03 / Punch 06 (Universfield) | film-special-effects-punch-03-352040, ...-punch-06-635893 | hit_body_1..3, hit_head, kill_confirm |
| 086230_Headshot.wav (freesound_community) | film-special-effects-086230-headshotwav-40654 | hit_head |
| Weapon Blow (freesound_community) | film-special-effects-weapon-blow-104421 | hit_head |
| UI click (freesound_community) | film-special-effects-ui-click-43196 | ui_click |
| Button Press (DRAGON-STUDIO) | film-special-effects-button-press-382713 | ui_hover |

## T2.9 · Weapons, combat, glass and enemies

| Author | Clips (slug, Pixabay Content License) |
|---|---|
| freesound_community | ar15-rifle-shot-from-50-yards-away-98831 m4-assault-rifle-long-burst-102682 assault-rifle-single-burst-106408 m16a2-firing-3-single-rounds-2x-burst-106670 g36-e-fire-88029 smgshoot2-35768 fnp90-burst-100583 pump-action-shotgun-cycle-81021 sniper-rifle-5989 sniper-rifle-firing-shot-1-39789 sniper-rifle-firing-2-39885 mosin-nagant-bolt-action-cycle-71670 mosin-nagant-bolt-85049 22-bolt-87481 assault-rifle-reload-104296 m4-rifle-reload-103528 winchester-rifle-loading-and-cocking-34213 mixed-whip-crack-1-102825 electric-zap-001-6374 electrical-shock-zap-106412 oil-barrel-explosion-84926 explosion-42132 explosion-80108 heavy-explosion-in-forest-debris-tree-falling-96193 grenade-37637 people-male-hurt-sound-95206 people-male-grunting-in-pain-45746 people-male-hurt7-48124 people-voice-male-grunt-98362 people-various-male-grunts-27448 people-grunt-1-85280 088524-walkie-talkie-83500 radio-test-73691 glass-break-2-80964 glass-shattering-and-falling-83039 falling-glass-42739 hamp-rope-creaks-49202 bullet-ricochet-108110 |
| universfield | shotgun-blast-352038 gun-reload-123781 power-punch-192118 punch-05-634843 fist-fight-192117 whip-06-487886 people-male-exertion-grunts-352689 people-male-death-scream-123078 people-male-surprise-reaction-242637 broken-glass-impact-454859 glass-shatter-291049 ground-impact-352053 heavy-body-fall-352446 body-hit-ground-250958 |
| ivanisms | first-person-20-gauge-pump-shotgun-blast-standing-variation-a-639574 ...-crouching-639575 ...-standing-variation-b-639579 first-person-pumping-shotgun-variation-a-639573 ...-b-639572 variation-c-insert-shell-into-pump-shotgun-639567 variation-d-...-639568 first-person-9mm-semi-auto-pistol-dry-fire-637500 |
| DRAGON-STUDIO / dragon | gun-reload-511309 whip-386179 zap-hit-474055 electric-discharge-386160 horror-explosion-with-debris-494320 household-glass-breaking-504033 |
| various | gunshot-smg-shot-1-203471 (moniker_subriquet); shotgun-blast-381974 (u_xg7ssi08yr); 50-caliber-rifle-shot-with-shell-ping-132079 (ajhartman42295); bolt-action-rifle-643744 (u_lgzsjxbouw, downloaded, unused); gun-mag-insert-1-395178 / -2-395172 (freesounds); m4a1-reload-sound-316890 (squarebun); dry-fire-gun-364844 / dry-fire-364846 (spinopel); gun-dry-fire-611057 (creator); whoosh-high-kick-243490 (soundreality); near-miss-swing-whoosh-18-233442 / -3-233426 (floraphonic); debris-break-253779 (lordsonny_two); button-click-514785 (tonemarrow); glass-break-316720 (kave_msri); shards-of-glass-456414 (spinopel); broken-glass-403772 (wings_of_freedom, unused); rope-creak-01-sound-effect-340131 (u_9eiwhfb0nv); rope-pull-stress-creak-329906 (u_z4py4r8f4n) |

## Original project models

One More Shift / Codex created these procedural models without external inputs.

- assets/audio/hazards, assets/characters/oms_gear, assets/characters/oms_infected
- assets/models/hazards, assets/models/oms_depot, assets/models/oms_rail, assets/models/oms_zombie
- assets/textures/painted, assets/textures/weapon_skins
- assets/animations/infected (crawling, strikes, entrances, idles and hits; walking and running are adapted from the motion capture named above), assets/models/oms_guns
- assets/models/oms_hands, assets/ui/loading
- assets/models/oms_industrial/power_reel.glb
- assets/models/oms_industrial/service_barrier.glb
- assets/models/oms_industrial/switchgear.glb
- assets/models/oms_carbine/carbine.glb
- assets/models/oms_utilities/coolant_station.glb
- assets/models/oms_utilities/roof_fan.glb
- assets/models/oms_utilities/twin_worklight.glb
- assets/models/oms_arsenal/dmr.glb
- assets/models/oms_arsenal/lmg.glb
- assets/models/oms_hoist/bridge_hoist.glb
- assets/models/oms_hoist/lashed_freight.glb
- assets/models/oms_transit/mooring_bollard.glb
- assets/models/oms_transit/platform_bench.glb
- assets/models/oms_transit/signal_mast.glb
- assets/models/oms_transit/slag_skip.glb
- assets/models/oms_transit/valve_pump.glb
- assets/models/oms_transit/windsock.glb
- assets/models/oms_transit/charge_arch.glb
- assets/models/oms_transit/parking_gate.glb
- assets/models/oms_survival/boarded_window.glb
- assets/models/oms_survival/checkpoint.glb
- assets/models/oms_survival/power_console.glb
- assets/models/oms_survival/salvage_cache.glb
- assets/models/oms_pistol/pistol.glb
- assets/models/oms_recovery/aid_cassette.glb
- assets/models/oms_recovery/safety_wash.glb
- assets/models/oms_recovery/trauma_stretcher.glb
- assets/models/oms_breakroom/locker_bank.glb
- assets/models/oms_breakroom/locker_closed.glb
- assets/models/oms_breakroom/mess_table.glb
- assets/models/oms_breakroom/lunchbox.glb
- assets/models/oms_breakroom/coffee_pump.glb
- assets/models/oms_breakroom/shift_radio.glb
- assets/models/oms_kiln/kiln_arc.glb
- assets/models/oms_kiln/kiln_scatter.glb
- assets/models/oms_husks/husk_a.glb
- assets/models/oms_husks/husk_b.glb
- assets/models/oms_husks/husk_a_clean.glb
- assets/models/oms_husks/husk_b_clean.glb
- assets/models/oms_husks/husk_c.glb
- assets/models/oms_husks/husk_d.glb
- assets/models/oms_husks/husk_e.glb
- assets/models/oms_husks/husk_c_clean.glb
- assets/models/oms_husks/husk_d_clean.glb
- assets/models/oms_husks/husk_e_clean.glb

Gale P9, Rivet Arc and Furnace 8 use the original pistol and Kiln models listed above. Standard, runner and elite infected use the original head models listed above, civilian bodies, clothing and six mesh sections generated by game/enemies/infected_skin.gd. Their underlying skeleton and animation clips retain the separate licences listed above.

## WebRTC

The Windows x64 release includes libwebrtc_native.windows.template_release.x86_64.dll from [Godot webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) by the Godot Engine contributors (MIT). It bundles libdatachannel, libjuice, libsrtp, mbedtls, plog and usrsctp. See the accompanying LICENSE.* files for copyright and license terms.

## Music

[J. S. Bach, Prelude in C major, BWV 846](https://imslp.org/wiki/Special:ReverseLookup/2206), bars 1–19 (assets/audio/score/bwv846.ogg). Adapted for soft keyboard from the public-domain Franz Kroll edition, Bach-Gesellschaft XIV, Breitkopf & Härtel, Leipzig 1866, page 3. Rendered with no third-party recordings.

### WebRTC source code

The Windows package includes [Godot webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/tree/1.2.2-stable). Its [dependency list](https://github.com/godotengine/webrtc-native/blob/1.2.2-stable/thirdparty/README.md) identifies these MPL 2.0 components. To obtain the corresponding source, open each pinned revision and choose **Code** then **Download ZIP**.

- [libdatachannel 0.24.6](https://github.com/paullouisageneau/libdatachannel/tree/6b1e2e620f1e37f0eafeee702eaea0043cb305fd)
- [libjuice 1.7.4](https://github.com/paullouisageneau/libjuice/tree/b89c792e3612faf2f12cf35bcc56857313a06be3)

The [Mozilla Public License 2.0](https://www.mozilla.org/MPL/2.0/) applies to these components. See the installed licenses folder for the individual notices.

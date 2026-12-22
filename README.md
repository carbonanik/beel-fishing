# Beel Fishing — নৌকা ও কোচ / টেটা

A 3D Bangladeshi Beel rowing and spearfishing game built with **Godot 4.7 (GL Compatibility)** and **Blender**. Row a wooden *Nouka* across a serene wetland framed by coconut palms, bamboo groves, water hyacinths (*Kochuripana*), and blooming water lilies (*Shapla*), while aiming and timing throws with traditional *Koch* and *Teta* spears.

![Beel Fishing — Bright Noon Gameplay View](godot/preview_main.png)

## Features

- **Traditional Bangladeshi Beel World**: Planked wooden *Nouka* with *Boitha* paddle, *Logi* bamboo pole, woven *Khalui* basket, and a barefoot fisherman in a plaid *lungi*.
- **Two Spearfishing Weapons**:
  - **`[1]` Koch (কোচ)**: Multi-prong split-bamboo spear with a wider hit bonus and forgiving timing window.
  - **`[2]` Teta (টেটা)**: Longer-range 3-prong barbed iron trident with faster oscillation and bonus points on larger species.
- **Four Native Fish Species**: *Shol* (শোল), *Taki* (টাকি), *Boal* (বোয়াল), and *Punti* (পুঁটি), each with distinct movement, depth, weight ranges, point values, and riverbed shadows.
- **Dynamic Time-of-Day Cycle (`[T]`)**: Smoothly transitions between **Morning Mist (`সকাল`)**, **Bright Noon (`দুপুর`)**, **Golden Sunset (`বিকেলের রোদ`)**, and **Auto Cycle** — updating sky gradients, clouds, fog, water reflections, sun-path shimmer, backlit foliage rims, palm silhouettes, and misty hill haze.
- **Organic Water & Floating Flora**:
  - Two domain-warped, counter-scrolling seamless caustic textures (`caustics_a.png`, `caustics_b.png`) replacing harsh Voronoi lines.
  - Soft underwater mud/sand bed variation (`mud_sand.png`), drifting duckweed (*ক্ষুদিপানা*, `duckweed.png`), shoreline wave dampening, and lapping bank foam along an organic embankment contour.
  - Vertex-colored *Kochuripana* and *Shapla* clusters (deep olive undersides to sunlit yellow-green tips) that gently bob and tilt with the exact same wave math as the water shader, ringed by subtle water-contact foam collars and pushed softly around the boat hull.
- **Layered Treeline & Misty Horizon**: Sculpted earthen embankment ring, multi-branch curved trees, feathery coconut palms, swaying bamboo clumps, shoreline reeds with *Kashful* plumes, rural tin-roofed huts, and three concentric misty village hill ridges.

## Moods & Camera Gallery

| Bright Noon (Wide) | Golden Sunset (`বিকেলের রোদ`) | Morning Mist (`সকাল`) |
| :---: | :---: | :---: |
| ![Bright Noon Wide View](godot/preview_wide.png) | ![Golden Sunset View](godot/preview_sunset.png) | ![Morning Mist View](godot/preview_morning.png) |

## Controls

| Input | Action |
|---|---|
| `W` `A` `S` `D` / Arrow Keys | Row and steer the *Nouka* |
| Mouse | Aim water reticle |
| Hold `LMB` / `Space` | Charge curved strike timing meter & release to throw |
| `1` / `2` / `Tab` | Switch between **Koch** (কোচ) and **Teta** (টেটা) |
| `C` | Toggle over-shoulder aiming camera / wide sailing view |
| `RMB` + Drag | Orbit camera slightly |
| `T` | Cycle time of day (`Noon` → `Sunset` → `Morning` → `Auto`) |

## Tree & Foliage Optimization

Inspired by modern open-world foliage pipelines (GPU instancing, tiered impostors, tight cutout silhouettes, and shadow discipline), the perimeter treeline in [`beel_scenery.gd`](godot/scripts/beel_scenery.gd) and [`beel_foliage_card.gdshader`](godot/shaders/beel_foliage_card.gdshader) is optimized to run smoothly on integrated GPUs (measured on Intel UHD Graphics, Godot 4.7 GL Compatibility):

- **`MultiMeshInstance3D` GPU Instancing**: All trees, palms, bamboo clumps, bushes, reeds, and distant impostors are batched into **18** `MultiMeshInstance3D` nodes (`371` instances) with per-instance color variation.
- **Tiered Impostors (HLOD)**: Front-row groves render layered 3D multi-branch trees; back-row trees and palms use tight inward-facing whole-tree impostor cards (`tree_impostor.png`, `palm_impostor.png`).
- **Tight Silhouette Cutouts**: Leaf clusters use trimmed 8-vertex octagon fans instead of empty-corner square quads, and village trees were streamlined from 99 overlapping quads down to ~14 fuller clusters.
- **Shadow Cleanup & Fast Shader Sway**: Distant alpha-cutout leaves, bushes, reeds, and impostors have `cast_shadow = OFF` (keeping cheap opaque trunk shadows in 7 batched MultiMeshes). Local-space wind sway keyed to `MODEL_MATRIX[3].xz` removes per-vertex `inverse(MODEL_MATRIX)` calls, using built-in `ALPHA_SCISSOR_THRESHOLD`.

| Metric | Before | After | Change |
|---|---:|---:|---:|
| `VillageGroves` `MeshInstance3D` nodes | 454 | **0** | -100% |
| `VillageGroves` `MultiMeshInstance3D` batches | 0 | **18** | GPU-instanced |
| `VillageGroves` shadow casters | 454 | **7** | **-98.5%** |
| Total scene `MeshInstance3D` nodes | 689 | **235** | **-65.9%** |
| Total scene shadow casters | 609 | **162** | **-73.4%** |
| Total draw calls / frame | 994 | **687–726** | **-268 to -307** |
| 4-mood screenshot capture time | 53 s | **< 10 s** | **>5× faster** |

## Project Structure

```text
├── blender/
│   ├── build_assets.py             # Blender script to build & export GLB assets
│   ├── build_scene.py              # Blender reference scene script
│   ├── generate_textures.py        # Procedural texture generator for models & HUD icon
│   ├── beel_assets.blend           # Master asset library
│   ├── beel_fishing_scene.blend    # Reference scene blend file
│   └── renders/                    # Blender reference renders
└── godot/
    ├── project.godot               # Godot 4.7 project (GL Compatibility)
    ├── scenes/main.tscn            # Entry scene
    ├── scripts/
    │   ├── main.gd                 # World assembly & wave clock sync
    │   ├── beel_scenery.gd         # MultiMesh treeline, impostors, huts & floating flora
    │   ├── time_of_day.gd          # Morning / Noon / Sunset cycle & atmosphere blending
    │   ├── water_math.gd           # Shared shoreline contour & wave math
    │   ├── boat_controller.gd      # Nouka rowing, wave buoyancy & dual camera rig
    │   ├── spear_system.gd         # Koch/Teta aiming arc, strike meter & throw physics
    │   ├── fish_ai.gd              # Autonomous swimming AI for Shol, Taki, Boal, Punti
    │   ├── hud.gd                  # Khalui counter, curved strike arc & weapon/time pills
    │   └── sfx_manager.gd          # Procedural/audio feedback manager
    ├── shaders/
    │   ├── beel_water.gdshader     # Dual caustics, mud variation, duckweed, wake & sun glint
    │   ├── beel_sky.gdshader       # Dynamic sky gradient, cumulus clouds & horizon mist
    │   ├── beel_foliage_card.gdshader
    │   ├── beel_floating_flora.gdshader
    │   ├── beel_contact_foam.gdshader
    │   ├── beel_hills.gdshader
    │   └── beel_bed.gdshader
    ├── assets/                     # GLB models, generated textures & Noto Sans Bengali font
    ├── tools/generate_env_textures.py
    └── verify_capture.gd           # Automated 4-mood screenshot capture script
```

## Running Locally

### Play in Godot
1. Install **Godot 4.7** (uses the `GL Compatibility` renderer).
2. Open [`godot/project.godot`](godot/project.godot) in Godot and press **Run (`F5`)**.
   - Or from CLI:
     ```bash
     godot --path godot
     ```

### Regenerate Environment & Foliage Textures
Requires Python 3 with Pillow (`PIL`):
```bash
python3 godot/tools/generate_env_textures.py
```

### Capture Verification Screenshots
```bash
godot --path godot --script res://verify_capture.gd --rendering-driver opengl3
```
This outputs `preview_main.png`, `preview_wide.png`, `preview_sunset.png`, and `preview_morning.png` inside `godot/`.

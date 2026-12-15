# Web Export, Rust/Wasm Physics, and Dual Map Importer (`.bsp` + `.glb`) Guide

Architectural guide for shipping this **Godot 4.8+** CS 1.6 Surf & `de_dust2` project to the **Web**, evaluating **Rust + Wasm**, and implementing a **Dual Map Importer** supporting both runtime **`.glb`** scenes and classic **GoldSrc v30 `.bsp` / `.wad`** maps.

---

## 1. Exporting This Godot 4.8+ Project to Web (HTML5 / Wasm)

### Required Project Settings (Critical Gotchas)
1. **Renderer Override (`Compatibility` for Web)**:
   - Desktop uses `Forward Plus` (Vulkan/D3D12), which WebGL 2 browsers cannot run.
   - Add a Web-only renderer override in `project.godot` so desktop stays `Forward Plus` while Web uses WebGL 2:
     ```ini
     [rendering]
     renderer/rendering_method.web="gl_compatibility"
     ```
2. **Single-Threaded Web Export (Recommended)**:
   - In **Project → Export → Web**: keep **Extensions / Thread Support = OFF** (single-threaded Wasm).
   - Why: Avoids `SharedArrayBuffer` / `COOP` + `COEP` HTTP header requirements so the build deploys cleanly on **GitHub Pages, itch.io, Vercel, and Cloudflare Pages**.
   - Jolt Physics (`3d/physics_engine="Jolt Physics"`) works in single-threaded Web exports (fallback: GodotPhysics3D if you want a slightly smaller `.wasm` binary).
3. **Browser Input & Audio**:
   - **Pointer Lock (`MOUSE_MODE_CAPTURED`)**: Browsers only grant pointer lock inside a direct user click gesture. Our `StartMenu` **"PLAY / LAUNCH MAP"** button already triggers `_capture_mouse()` on click — keep that pattern.
   - **Web Audio**: Procedural `AudioStreamWAV` (`ProceduralAudio`) works natively on Web; audio unlocks automatically on the first click (`PLAY`).
   - **`get_tree().quit()`**: Hide or disable the Start Menu `QUIT` button when `OS.has_feature("web")`.

### Export & Local Test Commands
```bash
# 1. Install Godot 4.8 Web Export Templates in the Godot Editor (Editor -> Manage Export Templates)
# 2. Configure a "Web" preset in export_presets.cfg, then export headless:
mkdir -p build/web
/Applications/Godot.app/Contents/MacOS/Godot --headless --export-release "Web" build/web/index.html

# 3. Serve locally (file:// will fail due to Wasm CORS)
python3 -m http.server 8080 --directory build/web
```

---

## 2. Should You Rewrite Physics in Rust + Wasm?

**Short answer: No — do not rewrite `SourceMovementSolver` in Rust.**

| Layer | Where it runs today | Cost per 100 Hz tick | Worth moving to Rust? |
| --- | --- | --- | --- |
| `SourceMovementSolver` (math) | GDScript | `< 0.15 ms` (1 player + ~8 bots) | **No** — math is tiny, not a bottleneck. |
| Collision sweeps & rigid bodies (`move_and_collide`, `intersect_ray`, `RigidBody3D`) | **Native C++ Jolt Physics** (compiled to Wasm on Web) | Majority of physics time | **No** — already compiled C++ Wasm. |
| `.bsp` / `.wad` binary parsing + mesh generation | One-time on map load | `~40–120 ms` in GDScript (`PackedByteArray`) | **Optional** — GDScript is plenty fast for 2–8 MB CS 1.6 maps. |
| Exact GoldSrc BSP Clipnode Hull Tracer (`LUMP_CLIPNODES`) or 64-player/100-bot sim | Custom engine | High if done in pure GDScript | **Yes** — only place Rust (`gdext`) pays off. |

### Why Skipping Rust Wins Here
- Adding Rust (`godot-rust` / `gdext`) to a **Godot Web export** requires compiling a **custom Godot Web export template** with Emscripten + nightly Rust `wasm32-unknown-emscripten` + matching ABI flags, increasing build friction and `.wasm` bundle size.
- **Better path**: Keep `SourceMovementSolver` in GDScript + Jolt C++ on Web. Only introduce a Rust GDExtension later if you build a **custom BSP clipnode physics solver** (replacing Jolt for 100% bit-exact GoldSrc surf ramps) or scale to **50+ concurrent bots**.

---

## 3. Dual Map Importer Architecture (`.glb` + GoldSrc v30 `.bsp` / `.wad`)

Both importers should output a standard `MapBase` child node (populating `t_spawns`, `ct_spawns`, `triggers`, `water_volumes`, `bomb_site_centers`, and `checkpoints`), so `main.gd`, `SourceMovementSolver`, `GameRulesEngine`, and `BotController` work **unchanged**.

```text
features/maps/importers/
├── dual_map_loader.gd       # Dispatches .bsp vs .glb (file path or Web PackedByteArray upload)
├── glb_map_importer.gd      # GLTFDocument runtime loader + Jolt BVH trimesh + node-prefix triggers
├── bsp_v30_parser.gd        # GoldSrc v30 .bsp binary reader (15 lumps, geometry, entities, models)
└── wad3_loader.gd           # Embedded miptex + external WAD3 palette -> ImageTexture decoder
```

### A. `.glb` Scene Importer + BVH Collision (`glb_map_importer.gd`)
1. **Runtime Load (Desktop & Web)**:
   - Use Godot's built-in `GLTFDocument` + `GLTFState`:
     ```gdscript
     var doc := GLTFDocument.new()
     var state := GLTFState.new()
     doc.append_from_buffer(glb_bytes, "", state) # works on Web FileReader + Desktop!
     var root: Node3D = doc.generate_scene(state)
     ```
2. **BVH Collision Builder**:
   - Walk all `MeshInstance3D` nodes in `root`.
   - For solid map geometry, call `mesh.create_trimesh_shape()` -> `ConcavePolygonShape3D` attached to a `StaticBody3D` on `SourceConstants.LAYER_WORLD`.
   - **Why no custom BVH is needed**: Jolt Physics (`JPH::MeshShape`) automatically compiles `ConcavePolygonShape3D` triangle soups into a **SIMD-accelerated C++ BVH** on creation (zero GDScript BVH overhead!).
   - *Optional custom BVH*: Only build a GDScript/Rust BVH if you want custom per-triangle surf-ramp normal clamping (`Voronoi` seam filtering) outside Jolt.
3. **Convention-Based Trigger & Spawn Extraction**:
   - Parse node name prefixes in the `.glb` hierarchy, compute each node's world `AABB`, register into `MapBase`, and hide/remove the helper mesh:
     - `spawn_t_*` / `spawn_ct_*` -> `t_spawns` / `ct_spawns`
     - `trigger_teleport_*` -> `triggers` (`&"teleport"`)
     - `trigger_push_*` / `trigger_boost_*` -> `triggers` (`&"trigger_push"` / `&"booster"`)
     - `trigger_water_*` -> `water_volumes`
     - `trigger_buyzone_*` / `trigger_site_a` / `trigger_site_b` -> `triggers`

---

### B. GoldSrc v30 `.bsp` & `.wad` Importer (`bsp_v30_parser.gd` + `wad3_loader.gd`)

#### 1. Coordinate & Scale Conversion (GoldSrc Z-Up → Godot Y-Up)
```gdscript
static func goldsrc_to_godot(v: Vector3) -> Vector3:
    return Vector3(v.x, v.z, -v.y) * SourceConstants.HAMMER_TO_METERS
```
*(Flip triangle winding order `(v0, v2, v1)` when committing to `SurfaceTool` so front faces point into the playable map.)*

#### 2. GoldSrc v30 `.bsp` Binary Layout (`StreamPeerBuffer`, Little-Endian)
- **Header**: `int32 version` (must be `30`), followed by 15 `(int32 offset, int32 length)` lump entries:

| Lump | Name | Used For |
| --- | --- | --- |
| `0` | `LUMP_ENTITIES` | ASCII key-value text: spawns, triggers, push vectors, teleport targets, water, wad list |
| `1` | `LUMP_PLANES` | Face plane normals (for surface classification & optional clipnode hull tracing) |
| `2` | `LUMP_TEXTURES` | Embedded `miptex` headers + optional inline pixel data + 256-color RGB palette |
| `3` | `LUMP_VERTICES` | `float32[3]` world vertices |
| `6` | `LUMP_TEXINFO` | UV projection axes (`s_vec, s_shift, t_vec, t_shift`) + `miptex` index |
| `7` | `LUMP_FACES` | `first_edge`, `num_edges`, `texinfo_id`, `lightmap_offset` |
| `9` | `LUMP_CLIPNODES` | Pre-expanded Minkowski hulls (Hull 1 = standing `32x32x72u`, Hull 2 = ducked `32x32x54u`) |
| `12` / `13` | `LUMP_EDGES` / `LUMP_SURFEDGES` | Signed edge indices (negative = reversed edge) forming each face polygon |
| `14` | `LUMP_MODELS` | Sub-models: `*0` = worldspawn static geometry; `*1..*N` = brush entities (triggers, doors, ladders, water) |

#### 3. Geometry, Textures & Collision Build Pipeline
1. **Textures (`wad3_loader.gd`)**:
   - Read `LUMP_TEXTURES` (`miptex`). If `offsets[0] > 0`, decode the embedded 8-bit indexed mip0 + 768-byte palette right after mip3 into `Image.FORMAT_RGBA8` -> `ImageTexture`.
   - If `offsets[0] == 0`, look up the texture name in loaded external `.wad` files (`WAD3` magic, 32-byte directory entries).
   - For textures starting with `{` (grates/fences), convert palette index `255` (pure blue `#0000FF`) to `alpha = 0` and enable `ALPHA_SCISSOR`.
   - Skip `SKY`, `CLIP`, `NULL`, `AAATRIGGER`, `ORIGIN` faces from visible rendering (keep `CLIP` in collision!).
2. **World Mesh (`*0`)**:
   - Group faces by `miptex` index, fan-triangulate each polygon (`(0, i, i+1)` with flipped winding), compute UVs:
     `u = (v.dot(s_vec) + s_shift) / tex_w`, `v_coord = (v.dot(t_vec) + t_shift) / tex_h`.
   - Commit via `SurfaceTool` into a single multi-surface `ArrayMesh` (1 draw call per unique texture!) and build Jolt BVH collision via `mesh.create_trimesh_shape()` on `LAYER_WORLD`.
3. **Entity & Trigger Volume Mapping (`LUMP_ENTITIES` + `LUMP_MODELS`)**:
   - Parse `{ "classname" "..." ... }` blocks into `Array[Dictionary]`.
   - For brush entities referencing `"model": "*N"`, compute the Godot `AABB` of `LUMP_MODELS[N]` (`mins`/`maxs` converted via `goldsrc_to_godot`) and register directly into `MapBase`:

| GoldSrc Entity | Target in `MapBase` | Notes |
| --- | --- | --- |
| `info_player_deathmatch` | `t_spawns` | `angles` yaw -> Godot radians |
| `info_player_start` | `ct_spawns` | `angles` yaw -> Godot radians |
| `func_buyzone` | `triggers` (`&"buy_zone"`) | `team`: `1=T`, `2=CT`, `0=Both` |
| `func_bomb_target` | `triggers` (`&"bomb_site"`) | Also records `bomb_site_centers` |
| `trigger_teleport` | `triggers` (`&"teleport"`) | Resolve `"target"` -> `info_teleport_destination` origin/yaw |
| `trigger_push` | `triggers` (`&"trigger_push"`) | Convert `"angles"` + `"speed"` into `accel_hu` |
| `func_ladder` | `triggers` (`&"ladder"`) | Derive ladder normal from face plane + `top_y = aabb.end.y` |
| `func_water` / `*` with `!` water tex | `water_volumes` | `surface_y = aabb.end.y` |
| `func_breakable` | Dynamic/destructible `StaticBody3D` | Tag `prop_hp` from `"health"` key |

#### 4. Loading User Files on Web
- On Web, browsers cannot read arbitrary disk paths. Use `JavaScriptBridge.eval(...)` to trigger an `<input type="file" accept=".bsp,.wad,.glb" multiple>` picker, pass the `ArrayBuffer` bytes back into GDScript as `PackedByteArray`, and feed them directly into `DualMapLoader.load_from_bytes(filename, bytes)`!

---

## 4. Recommended Implementation Order (Smallest Useful Steps)
1. **Web Export first**: Add `renderer/rendering_method.web="gl_compatibility"`, hide Quit on Web, export and test in browser.
2. **`.glb` Importer**: Add `glb_map_importer.gd` (`GLTFDocument` + `create_trimesh_shape()` + prefix triggers) — ~120 lines, works immediately on Desktop & Web.
3. **GoldSrc v30 `.bsp` + `.wad` Importer**: Implement `bsp_v30_parser.gd` + `wad3_loader.gd` in pure GDScript (`StreamPeerBuffer`), starting with worldspawn geometry + spawns + `trigger_teleport`/`trigger_push`/`func_ladder`/`func_water`.
4. **Rust/Wasm (Only if needed)**: Revisit `gdext` only if profiling shows `.bsp` load time or clipnode surf precision needs native Rust.

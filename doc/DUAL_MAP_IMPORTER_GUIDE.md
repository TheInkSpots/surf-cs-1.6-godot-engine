# Dual Map Importer Guide (`.glb` + CS 1.6 `.bsp` / `.wad`)

The importer pipeline in `features/maps/importers/` loads both **GoldSrc v30 `.bsp` + `.wad`** maps (Counter-Strike 1.6 / Half-Life 1) and **`.glb` / `.gltf`** scenes at runtime, outputting a standard `MapBase` node (`t_spawns`, `ct_spawns`, `triggers`, `water_volumes`, `bomb_site_centers`, `checkpoints`) compatible with `SourceMovementSolver`, `GameRulesEngine`, and `BotController`.

## Architecture

| File | Responsibility |
| --- | --- |
| `features/maps/importers/dual_map_loader.gd` | Entry point: dispatches `.bsp` vs `.glb`/`.gltf` from disk, `PackedByteArray`, or Web file picker (`JavaScriptBridge`) |
| `features/maps/importers/bsp_v30_parser.gd` | GoldSrc v30 `.bsp` binary parser (15 lumps, Z-up → Y-up conversion, multi-surface `ArrayMesh`, Jolt BVH collision, entity mapping) |
| `features/maps/importers/wad3_loader.gd` | Embedded `miptex` + external `WAD3` 8-bit indexed palette → `ImageTexture` decoder (`{` alpha-scissor, `!` water, skip/clip filters) |
| `features/maps/importers/glb_map_importer.gd` | Runtime `GLTFDocument` loader + Jolt BVH trimesh collision + node-prefix spawn/trigger extraction |
| `features/maps/importers/test_importers.gd` | Headless Godot self-test covering WAD3, BSP v30, and GLB round-trip import |

---

## How to Import Old CS 1.6 Maps (`.bsp` + `.wad`)

### 1. Gather the `.bsp` and `.wad` Files
From a standard CS 1.6 installation (e.g. `Steam/steamapps/common/Half-Life/`):
- **Map file**: `cstrike/maps/<mapname>.bsp` (e.g. `de_dust2.bsp`, `surf_ski_2.bsp`, `fy_iceworld.bsp`).
- **Texture archives (`.wad`)**: Many classic maps embed textures inside the `.bsp`, while older Valve/community maps reference external `.wad` files from `cstrike/` and `valve/`:
  - `valve/halflife.wad`
  - `cstrike/cstrike.wad`, `cstrike/cs_dust.wad`, `cstrike/de_aztec.wad`, `cstrike/cs_office.wad`, etc.
  - Missing WADs do **not** crash the importer; unfound textures fall back to deterministic muted colors.

### 2. Load on Desktop (GDScript)
Put the `.bsp` and its `.wad` files in the same folder — `DualMapLoader.load_from_file()` auto-loads every `.wad` in the `.bsp`'s directory when `wad_paths` is omitted:

```gdscript
# Auto-loads sibling .wad files in the same directory:
var map: MapBase = DualMapLoader.load_from_file("/path/to/maps/surf_ski_2.bsp")

# Or pass explicit WAD paths:
var map: MapBase = DualMapLoader.load_from_file(
	"/path/to/cstrike/maps/de_dust2.bsp",
	PackedStringArray(["/path/to/valve/halflife.wad", "/path/to/cstrike/cs_dust.wad"])
)
```

### 3. Load on Web (Browser Upload)
Browsers cannot read arbitrary disk paths. Use `open_web_file_picker()` and select the `.bsp` together with any needed `.wad` files in one multi-file dialog:

```gdscript
DualMapLoader.open_web_file_picker(func(map: MapBase) -> void:
	if map == null:
		return
	world_container.add_child(map)
)
```

Or pass bytes directly if you fetched them via `HTTPRequest` / JS:

```gdscript
var map: MapBase = DualMapLoader.load_from_bytes("de_dust2.bsp", bsp_bytes, [halflife_wad_bytes, dust_wad_bytes])
```

### 4. What Gets Converted Automatically
- **Coordinates & Scale**: GoldSrc Z-up Hammer units → Godot Y-up meters (`Vector3(x, z, -y) * 0.01905`) with flipped triangle winding so faces point inward into the playable space.
- **Rendering & Collision**:
  - `*0` worldspawn faces are grouped by `miptex` into one multi-surface `ArrayMesh` (1 draw call per unique texture).
  - `SKY`, `CLIP`, `NULL`, `AAATRIGGER`, `ORIGIN`, `HINT`, `SKIP` are omitted from rendering.
  - `CLIP` faces are kept in the `StaticBody3D` `ConcavePolygonShape3D` on `SourceConstants.LAYER_WORLD` (compiled by Jolt into a SIMD BVH).
  - Textures prefixed with `{` (grates/fences) turn palette index `255` transparent with `ALPHA_SCISSOR`.
- **Entities**:

| GoldSrc Entity | Mapped To in `MapBase` |
| --- | --- |
| `info_player_deathmatch` | `t_spawns` (with GoldSrc → Godot yaw) |
| `info_player_start` | `ct_spawns` |
| `func_buyzone` | `triggers` (`&"buy_zone"`, `team`: `1=T`, `2=CT`, `0=Both`) |
| `func_bomb_target` | `triggers` (`&"bomb_site"`) + `bomb_site_centers[&"A" / &"B"]` |
| `trigger_teleport` + `info_teleport_destination` | `triggers` (`&"teleport"`, `dest_pos`, `dest_yaw`) |
| `trigger_push` | `triggers` (`&"trigger_push"`, `accel_hu`) |
| `func_ladder` | `triggers` (`&"ladder"`, face `normal`, `top_y`) |
| `func_water` / `!` water brush | `water_volumes` (`aabb`, `surface_y`) + translucent mesh |
| `func_breakable` | `StaticBody3D` on `LAYER_WORLD \| LAYER_PROPS` with `prop_hp` meta |
| `func_wall` / `func_detail` / `func_illusionary` | Static brush mesh (+ collision except `func_illusionary`) |

---

## How to Import `.glb` Maps

Author a level in Blender (or TrenchBroom → `.glb`) and name helper nodes with these prefixes (case-insensitive):

- `spawn_t_*` / `spawn_ct_*` → `t_spawns` / `ct_spawns`
- `trigger_teleport_*` → `triggers` (`&"teleport"`)
- `trigger_push_*` → `triggers` (`&"trigger_push"`, direction = node `-Z`)
- `trigger_boost_*` → `triggers` (`&"booster"`, direction = node `-Z`)
- `trigger_water_*` → `water_volumes`
- `trigger_buyzone_*` → `triggers` (`&"buy_zone"`, suffix `_t` / `_ct` restricts team)
- `trigger_site_a` / `trigger_site_b` → `triggers` (`&"bomb_site"`) + `bomb_site_centers`

All helper meshes are removed after extracting their world `AABB`, and every remaining `MeshInstance3D` gets a `StaticBody3D` + `ConcavePolygonShape3D` on `LAYER_WORLD`.

```gdscript
var map: MapBase = DualMapLoader.load_from_file("/path/to/surf_custom.glb")
```

---

## Wiring into `main.gd` (Optional)

When swapping `current_map` in `main.gd` with an imported `MapBase`, add it to `world_container` (do not call `build_map()`, it is already built). To honor BSP `trigger_teleport` destinations (`info_teleport_destination`), update the `&"teleport"` branch in `main.gd`:

```gdscript
&"teleport":
	if data.has("dest_pos"):
		player.spawn_at(data["dest_pos"], float(data.get("dest_yaw", player.yaw)), player_team, false, false)
		_prev_player_pos = player.global_position
	else:
		_respawn_at_surf_checkpoint()
```

---

## Known Limits & Verification

- **Lightmaps**: BSP `LUMP_LIGHTING` is not baked onto surfaces yet; imported maps use a default `WorldEnvironment` + `DirectionalLight3D` (`MapBuilderHelpers.add_sky_and_sun`).
- **Dynamic GoldSrc entities**: `func_door`, `func_rotating`, `func_train`, and `env_sprite` are not simulated.
- **Self-test**: Run the headless verification suite from the project root:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://features/maps/importers/test_importers.gd
```

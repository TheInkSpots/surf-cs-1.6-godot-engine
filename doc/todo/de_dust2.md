implement a concrete GoldSrc physics rules, authentic CS 1.6 `de_dust2.bsp` spatial geometry, high-brightness vector styling, and strict TypeScript engine constraints:

```markdown
# Role
You are a senior Counter-Strike 1.6 level designer and TypeScript game engine programmer specializing in GoldSrc-style convex brush geometry, tactical sightlines, and bot navigation graphs.

# Objective
Build a complete, drop-in TypeScript map module (`src/maps/deDust2.ts`) recreating an **authentic CS 1.6 `de_dust2.bsp` layout** optimized for a **clean vector aesthetic with brighter, high-visibility surfaces**.

*(Note: If you want a different classic CS 1.6 map instead of `de_dust2`, replace `de_dust2` with `de_inferno`, `de_nuke`, or `de_aztec` while keeping all architecture rules below.)*

# Visual & Surface Direction ("Vector + Brighter Textures")
1. **Clean Vector Silhouette:** Use crisp, strictly axis-aligned `ConvexBrush` geometry (`builder.addBoxBrush`) with zero overlapping or coplanar faces so edges render cleanly without Z-fighting.
2. **Brighter Sunlit Palette:** Favor lighter, high-contrast brush material styles (`'walkable'`, `'ramp'`, `'finish'`) for floors, sandstone walls, ramps, and desert structures, reserving darker `'slate'` strictly for trim, roof caps, and structural borders so players, sightlines, and crates stand out clearly.
3. **High-Contrast Callouts:** Include bright, readable `WorldSign` callout markers at key chokepoints and spawns.

# Authentic CS 1.6 `de_dust2.bsp` Level Design Requirements
Ensure classic CS 1.6 proportions, rotation timings, and tactical landmarks are faithfully represented:
- **T Spawn & Suicide:** Elevated South terrace (`Z = 128`) with sniper parapets, center Suicide stairs dropping to Top Mid, East stairs to Outside Long, and West stairs to Outside B Tunnels.
- **Long A & Pit:** Long Doors House with double-entry chokepoints, Long straightaway with Blue Corner box, a depressed/covered **Long Pit** area at the south end, Car cover, and **A Ramp** climbing to the elevated Bombsite A deck (`Z = 128`).
- **Mid & Catwalk / Short A:** Mid Xbox (`64u` jump-up height for Catwalk boost), Double Doors with an `88u` center gap, Lower B Tunnel entrance, and Catwalk/Short A elevated bridge (`Z = 128`) leading onto A Site.
- **Bombsite A:** Elevated platform (`Z = 128`) with CT Spawn ramp, Short A connector, Goose corner cover, Default plant crate, and Ninja/Short cover boxes.
- **B Tunnels & Bombsite B:** Upper and Lower B Tunnels (with connecting stairs/slope), Upper B exit into B Site, elevated B Site platform (`Z = 48`) with smooth steps, Big Box, Center Double Stack, Closet Car, B Doors, and **B Window** (`44u` crouch-jump sill) overlooking Mid/CT.

# Strict Engine, Physics & Bot Navigation Rules
1. **GoldSrc Step Height Compliance:** Every staircase built with `addStairFlight` MUST use `stepRise <= 16` (strictly under GoldSrc's `18u STEPSIZE`) and `treadDepth` between `24` and `28` so players and bots never snag.
2. **Valid Brush Styles Only:** Restrict `addBoxBrush` style arguments to the engine's supported types: `'walkable' | 'slate' | 'ramp' | 'steep' | 'finish'`.
3. **Unobstructed Bot NavGraph:** Every `NavWaypoint` edge (`{ to: id }`) MUST have a clear, axis-aligned walkable line-of-sight through doorways, tunnels, and stairs—never cut diagonally through wall corners. Tag waypoints accurately (`'ct_spawn'`, `'t_spawn'`, `'bombsite_a'`, `'bombsite_b'`).
4. **Complete Gameplay Entities:** Include `tSpawns` (5), `ctSpawns` (5), `addBombTargetTrigger` for Sites `A` and `B` (`plantTimeSec: 3.2`), a global out-of-bounds fail-safe `teleport` trigger, spawn weapon pickups (`createWeaponRigidBody`), and destructible wooden crates (`createBoxRigidBody` with `hp: 90`).
5. **Output Constraint:** Output the complete, compilable TypeScript file with zero omitted sections or `// TODO` placeholders.

# Reference Implementation (Follow Exact Imports, Types & Structure)

### Key Improvements Made to Your Prompt
- **Translated "texture brighter" into engine-native rules:** Because `BrushBuilder` assigns textures/colors via surface style tags (`'walkable'`, `'ramp'`, `'finish'`, `'slate'`), the prompt explicitly directs the LLM to shift ground and wall brushes away from dark `'slate'` toward brighter `'walkable'` and `'ramp'` surfaces while preventing Z-fighting on vector edges.
- **Added missing CS 1.6 `.bsp` landmarks:** Explicitly calls out **Long Pit**, **Xbox boost height (`64u`)**, **B Window crouch-jump sill (`44u`)**, and **Upper/Lower B Tunnel elevation** so the generated layout plays like authentic `de_dust2`.
- **Locked in GoldSrc & Bot constraints:** Enforces the `<= 16u` stair riser rule and axis-aligned `NavWaypoint` edges so the AI doesn't generate geometry that traps players or bots.

<FollowUp label="Want me to generate the complete upgraded deDust2.ts map file right now?" query="Generate the complete, drop-in TypeScript code for the upgraded, brighter vector-style CS 1.6 de_dust2 map using the BrushBuilder architecture."/>

```

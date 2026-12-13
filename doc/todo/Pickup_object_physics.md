the Engine is updated, now it supports subsystems; make a new map to test them; and update the related UI HUD;

1. pickup object, tactile props
2. ragdolls
2. vehicles
3. Ladder


Source engine supported subsystems:

| Source Subsystem | Legacy Source Approach | Optimized Hybrid / Rapier Implementation | Key Gain |
| --- | --- | --- | --- |
| **Player Shadow** (`IPhysicsPlayerController`) | Kinematic Havok hull + capped linear push force | Velocity-driven shadow body coupled via clamped **Velocity-Level PID**; one-way authority on surf ramps | Props react realistically without corrupting player air-strafe or surf velocity |
| **Gravity Gun** (`CWeaponPhysCannon`) | Raw force-level PD spring $\mathbf{F}_{\text{hold}}$ | Rapier **`PidController`** driving $\mathbf{v}_{\text{cmd}}$ and quaternion log-error $\mathbf{e}_q = \log(\mathbf{q}_{\text{target}} \otimes \mathbf{q}^{-1})$ | Mass-independent stability with zero spring overshoot |
| **Ragdolls & Joints** (`phys_constraintsystem`) | Maximal-coordinate PGS + Baumgarte | **Featherstone ABA** (`MultibodyJointSet`) for skeletons; impulse constraints with $\Vert{}\lambda\Vert{} \gt \lambda_{\max}$ break checks | Zero limb separation during explosions in $O(n)$ time |
| **Ropes & Cables** (`CRopeKeyframe`) | Separate Verlet particle chain | Keep lightweight **Verlet / XPBD** distance relaxation outside the main solver; pin endpoints to rigid bodies | Low CPU cost without polluting TGS contact islands |
| **Vehicles** (`CFourWheelVehiclePhysics`) | Custom raycast suspension + slip tables | Rapier **`DynamicRayCastVehicleController`** with Hookean spring-damper rays and surface-keyed slip curves | Native QBVH raycasts and stable chassis-to-world contact |
| **Buoyancy** (`CPhysicsFluidController`) | AABB submersion fraction $f_{\text{sub}}$ + upward impulse | Keep AABB/multi-sample $f_{\text{sub}}$, but apply upward force at the submerged centroid rather than body center of mass | Generates self-righting torque so floating props do not tumble endlessly |

client:
surf-sandbox/
├── index.html
├── package.json
├── tsconfig.json
└── src/
    ├── main.ts
    ├── styles/
    │   └── sandbox.css
    ├── core/
    │   ├── constants.ts          # 100Hz tickrate, hulls, flags, buttons, state enums
    │   ├── memoryAbi.ts          # Float32/Int32 views over WebAssembly.Memory & CVars
    │   └── coordinates.ts        # GoldSrc (Z-up) <-> Three.js (Y-up) conversions
    ├── physics/
    │   ├── BrushBuilder.ts       # Convex brush plane generation, boxes & surf ramps
    │   └── GoldSrcPhysicsEngine.ts # Swept AABB trace, PM_FlyMove, PM_AirAccelerate, triggers
    ├── maps/
    │   └── surfSandbox01.ts      # Ramps, boosters, 30°–60° calibration wedges, 48u tunnel
    ├── audio/
    │   └── SurfAudioEngine.ts    # Web Audio velocity wind, surf hum, jump/land/boost SFX
    ├── render/
    │   ├── textures.ts           # Procedural CanvasTexture dev-grid & hazard textures
    │   ├── ViewmodelRig.ts       # Scout, USP .45, and Knife viewmodels with sway & bob
    │   └── WorldRenderer.ts      # Two-pass Three.js renderer, sky dome, debug wireframes
    ├── gameplay/
    │   ├── InputController.ts    # Pointer lock, raw mouse look, WASD, scroll jump, hotkeys
    │   ├── RunTracker.ts         # Timer state machine, delta tracking, localStorage Top 3
    │   └── StrafeSyncTracker.ts  # Ring-buffer strafe sync & yaw efficiency calculator
    ├── ui/
    │   ├── HudController.ts      # Speedometer, timer, keycaps, strafe bar, net_graph
    │   └── MenuController.ts     # Presets, CVar sliders, toggles, restart/play actions
    └── app/
        └── SurfApp.ts            # Fixed 100Hz accumulator loop & subsystem wiring

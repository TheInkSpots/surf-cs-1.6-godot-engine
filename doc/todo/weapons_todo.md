Support Shooting & Knife Attacks ; and Weapon system - players can press G drop the guns / take guns from the ground ; and life health blood count ; and shoot / attack with object collision ; 
output completed files of code; 

// In previous AI LLM you have already wrote these files:
SurfAudioEngine.ts  , InputController.ts , GoldSrcPhysicsEngine.ts , ViewModelRig.ts , WorldRenderer.ts

// you only need to give me the following file ... or other missing files ... etc..
SurfApp.ts
surfSandbox02.ts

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
        
---

code:

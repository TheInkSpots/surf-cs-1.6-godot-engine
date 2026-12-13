// src/maps/mapRegistry.ts
import { MapType } from '../physics/BrushBuilder';
import { buildSurfSandbox01, MapBuildResult } from './surfSandbox01';
import { buildSurfSandbox02 } from './surfSandbox02';
import { buildSurfSandbox03 } from './surfSandbox03';
import { buildSurfSandbox04 } from './surfSandbox04';
import { buildDeDust2 } from './deDust2';
import { buildDeDust2Authentic } from './de_dust2_auth';
export type { MapType };

export type MapId =
  | 'surf_sandbox_01'
  | 'surf_sandbox_02'
  | 'surf_sandbox_03'
  | 'surf_sandbox_04'
  | 'de_dust2_auth'
  | 'de_dust2';

export interface MapDefinition {
  id: MapId;
  name: string;
  shortName: string;
  mapType: MapType;
  /** Default bot toggle for this map (surf maps default to false unless player enables bots) */
  defaultBotsEnabled: boolean;
  stages: number;
  difficulty: 'TIER 1' | 'TIER 2' | 'TIER 3' | 'TIER 4';
  description: string;
  build: () => MapBuildResult;
}

export const MAP_LIST: readonly MapDefinition[] = [
  {
    id: 'surf_sandbox_01',
    name: 'Surf Sandbox 01 — Citadel Course',
    shortName: 'MAP 01: SANDBOX',
    mapType: 'surf',
    defaultBotsEnabled: false,
    stages: 4,
    difficulty: 'TIER 1',
    description: '4-stage classic surf course + calibration & VPhysics prop lab.',
    build: buildSurfSandbox01,
  },
  {
    id: 'surf_sandbox_02',
    name: 'Surf Sandbox 02 — Combat Range',
    shortName: 'MAP 02: COMBAT',
    mapType: 'surf',
    defaultBotsEnabled: false,
    stages: 3,
    difficulty: 'TIER 2',
    description: '3-stage combat surf with armory, bleeding targets & finish arena.',
    build: buildSurfSandbox02,
  },
  {
    id: 'surf_sandbox_03',
    name: 'Surf Sandbox 03 — Citadel Gauntlet',
    shortName: 'MAP 03: GAUNTLET',
    mapType: 'surf',
    defaultBotsEnabled: false,
    stages: 5,
    difficulty: 'TIER 3',
    description: '5-stage extended course with 16u step-up stairs, dual split, 90° bank & armories.',
    build: buildSurfSandbox03,
  },
  {
    id: 'surf_sandbox_04',
    name: 'Surf Sandbox 04',
    shortName: 'MAP 04: Final Test',
    mapType: 'surf',
    defaultBotsEnabled: false,
    stages: 6,
    difficulty: 'TIER 4',
    description: 'Rigid body, grav gun, vehicle, and ladder testing (solo by default).',
    build: buildSurfSandbox04,
  },
  {
    id: 'de_dust2_auth',
    name: 'de_dust2 Auth (Bomb Defusal)',
    shortName: 'de_dust2 Auth (Bomb)',
    mapType: 'bomb',
    defaultBotsEnabled: true,
    stages: 7,
    difficulty: 'TIER 4',
    description: 'CS 1.6 Bomb Defusal (Sites A & B) • Long A / Mid / B Tunnels • Full NavGraph',
    build: buildDeDust2Authentic,
  },
  {
    id: 'de_dust2',
    name: 'de_dust2 (Bomb Defusal)',
    shortName: 'de_dust2 (Bomb)',
    mapType: 'bomb',
    defaultBotsEnabled: true,
    stages: 7,
    difficulty: 'TIER 4',
    description: 'CS 1.6 Bomb Defusal (Sites A & B) • Long A / Mid / B Tunnels • Full NavGraph',
    build: buildDeDust2,
  },
];

export const DEFAULT_MAP_ID: MapId = 'surf_sandbox_04';

export function getMapById(id: MapId): MapDefinition {
  return MAP_LIST.find((m) => m.id === id) ?? MAP_LIST[0];
}
import { f32 } from '../core/constants';
import { BrushBuilder, BrushStyle, ConvexBrush, MapType, TriggerVolume } from '../physics/BrushBuilder';
import { createBoxRigidBody, SourceRigidBody, SpawnPoint } from '../physics/GoldSrcPhysicsEngine';

export interface WorldSign {
  x: number;
  y: number;
  z: number;
  yaw: number;
  text: string;
  color: string;
  scale: number;
}

export interface MapBuildResult {
  brushes: ConvexBrush[];
  triggers: TriggerVolume[];
  signs: WorldSign[];
  spawn: SpawnPoint;
  createRigidBodies: () => SourceRigidBody[];
  mapType?: MapType;
}

export function buildSurfSandbox01(): MapBuildResult {
  const builder = new BrushBuilder();
  const signs: WorldSign[] = [];
  const spawn: SpawnPoint = {
    x: f32(-190),
    y: f32(0),
    z: f32(1038),
    yaw: f32(0),
    pitch: f32(-0.07),
  };

  // =========================================================================
  // STAGE 1: SPAWN, DROP-IN ENTRY, TRANSFER & SWEEPING CURVE
  // =========================================================================

  // --- 1. ELEVATED SPAWN PLATFORM ---
  builder.addBoxBrush('spawn_deck', -340, -230, 940, 10, 230, 1000, 'slate');
  builder.addBoxBrush('spawn_back_wall', -356, -230, 1000, -340, 230, 1072, 'slate');
  builder.addBoxBrush('spawn_right_rail', -340, -246, 1000, 10, -230, 1044, 'slate');

  // Start Gate pillars & trig_start volume
  builder.addBoxBrush('start_pillar_l', -14, 210, 1000, 14, 234, 1210, 'finish');
  builder.addBoxBrush('start_pillar_r', -14, -234, 1000, 14, -210, 1210, 'finish');
  builder.addBoxBrush('start_header', -14, -234, 1210, 14, 234, 1236, 'finish');
  builder.addTrigger('trig_start', 'start', -18, -210, 1000, 32, 210, 1210);
  signs.push({
    x: 0,
    y: 0,
    z: 1265,
    yaw: Math.PI,
    text: 'START GATE  •  4-STAGE COURSE  (B: CP | G: CRATE | F: BLAST)',
    color: '#34d399',
    scale: 1.0,
  });

  // --- 2. RAMP 1: DROP-IN ENTRY WEDGE (50° double-sided) ---
  builder.addSurfRampBrush('col_ramp_1', {
    start: [90, 0, 955],
    end: [1420, 0, 745],
    angleDeg: 50,
    height: 330,
    topWidth: 22,
    sides: 'both',
    style: 'ramp',
  });
  signs.push({ x: 520, y: 0, z: 1030, yaw: Math.PI, text: 'STAGE 1  •  50° ENTRY', color: '#fbbf24', scale: 1.05 });

  // --- 3. RAMP 2: OFFSET RIGHT-SIDE 54° SURF RAMP ---
  builder.addSurfRampBrush('col_ramp_2', {
    start: [1700, -340, 760],
    end: [3020, -340, 560],
    angleDeg: 54,
    height: 350,
    topWidth: 22,
    sides: 'both',
    style: 'ramp',
  });
  signs.push({ x: 2260, y: -340, z: 830, yaw: Math.PI, text: 'RAMP 2  •  54° TRANSFER', color: '#fbbf24', scale: 1.05 });

  // --- 4. BOOSTER 1 (trig_push_1) + LAUNCH DECK ---
  builder.addBoxBrush('booster_1_pad', 3080, -580, 210, 3520, -100, 250, 'booster');
  builder.addTrigger('trig_push_1', 'push', 3080, -580, 250, 3540, -100, 760, {
    mode: 'hybrid',
    dirX: 0.92,
    dirY: 0.08,
    dirZ: 0.36,
    addSpeed: 400,
    minSpeedXY: 1450,
    minVelZ: 560,
  });
  signs.push({ x: 3300, y: -340, z: 790, yaw: Math.PI, text: 'BOOSTER 1  •  TRIG_PUSH', color: '#22d3ee', scale: 1.1 });

  // --- 5. CURVED 3-SEGMENT SURF BANK (52° -> 56° -> 58° sweeping left) ---
  builder.addSurfRampBrush('col_ramp_curve_1', {
    start: [4140, -360, 740],
    end: [5120, -187, 635],
    angleDeg: 52,
    height: 390,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  builder.addSurfRampBrush('col_ramp_curve_2', {
    start: [5080, -196, 635],
    end: [5990, 248, 530],
    angleDeg: 56,
    height: 390,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  builder.addSurfRampBrush('col_ramp_curve_3', {
    start: [5950, 226, 530],
    end: [6720, 970, 425],
    angleDeg: 58,
    height: 390,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  signs.push({
    x: 5420,
    y: 120,
    z: 810,
    yaw: Math.PI + 0.45,
    text: 'CURVED BANK  •  52° → 56° → 58°',
    color: '#fbbf24',
    scale: 1.25,
  });

  // =========================================================================
  // STAGE 2: CHECKPOINT 2, DUAL-ANGLE SPLIT & SKY LAUNCH
  // =========================================================================

  const d45 = Math.SQRT1_2;
  const splitOriginX = 7020;
  const splitOriginY = 1270;
  const splitLen = 1320;
  const splitOffset = 350;

  // Stage 2 Checkpoint Trigger (spans exit of curved bank into Dual Split entry)
  builder.addTrigger('trig_cp_2', 'checkpoint', 6660, 900, 120, 7280, 1580, 780, {
    index: 2,
    label: 'STAGE 2 — DUAL SPLIT',
    respawnX: 6920,
    respawnY: 1365,
    respawnZ: 365,
    respawnYaw: Math.PI * 0.25,
    respawnPitch: -0.05,
    respawnVelX: 660,
    respawnVelY: 660,
    respawnVelZ: 0,
  });

  // Side A (Left Branch): 48° Smooth Glide Ramp
  const sAx = splitOriginX - d45 * splitOffset;
  const sAy = splitOriginY + d45 * splitOffset;
  builder.addSurfRampBrush('col_ramp_split_48', {
    start: [sAx, sAy, 470],
    end: [sAx + d45 * splitLen, sAy + d45 * splitLen, 320],
    angleDeg: 48,
    height: 360,
    topWidth: 22,
    sides: 'both',
    style: 'ramp',
  });
  signs.push({
    x: sAx + d45 * 450,
    y: sAy + d45 * 450,
    z: 585,
    yaw: Math.PI + Math.PI * 0.25,
    text: 'STAGE 2A  •  48° SMOOTH GLIDE',
    color: '#fbbf24',
    scale: 1.05,
  });

  // Side B (Right Branch): 60° Steep Aggressive Speed Ramp
  const sBx = splitOriginX + d45 * splitOffset;
  const sBy = splitOriginY - d45 * splitOffset;
  builder.addSurfRampBrush('col_ramp_split_60', {
    start: [sBx, sBy, 470],
    end: [sBx + d45 * splitLen, sBy + d45 * splitLen, 320],
    angleDeg: 60,
    height: 390,
    topWidth: 22,
    sides: 'both',
    style: 'steep',
  });
  signs.push({
    x: sBx + d45 * 450,
    y: sBy + d45 * 450,
    z: 585,
    yaw: Math.PI + Math.PI * 0.25,
    text: 'STAGE 2B  •  60° STEEP SPEED',
    color: '#f97316',
    scale: 1.05,
  });

  // --- 6B. MID-AIR EXPLOSION BOOST GATE (rebalanced to ~1480 u/s arc onto Stage 3) ---
  const b2x = splitOriginX + d45 * (splitLen + 420);
  const b2y = splitOriginY + d45 * (splitLen + 420);
  builder.addBoxBrush('booster_2_pad', b2x - 360, b2y - 360, 40, b2x + 360, b2y + 360, 80, 'booster');
  builder.addTrigger('trig_exp_stage2', 'explosion', b2x - 340, b2y - 340, 80, b2x + 340, b2y + 340, 620, {
    originX: b2x - d45 * 220,
    originY: b2y - d45 * 220,
    originZ: -120,
    maxDamage: 26000,
    radius: 900,
    pushScale: 1.0,
    cooldownTicks: 40,
  });
  builder.addTrigger('trig_push_2', 'push', b2x - 360, b2y - 360, 80, b2x + 360, b2y + 360, 360, {
    mode: 'hybrid',
    dirX: d45,
    dirY: d45,
    dirZ: 0.48,
    addSpeed: 280,
    minSpeedXY: 1480,
    minVelZ: 980,
  });
  signs.push({
    x: b2x,
    y: b2y,
    z: 675,
    yaw: Math.PI + Math.PI * 0.25,
    text: 'EXPLOSION BOOST GATE  •  STAGE 3 LAUNCH',
    color: '#f97316',
    scale: 1.2,
  });

  // =========================================================================
  // STAGE 3: CHECKPOINT 3, HIGH-ALTITUDE APEX SWEEP & BLAST CANYON
  // =========================================================================

  const s3DeckX = b2x + d45 * 1120;
  const s3DeckY = b2y + d45 * 1120;
  builder.addBoxBrush(
    'stage3_sky_deck',
    s3DeckX - 240,
    s3DeckY - 240,
    700,
    s3DeckX + 240,
    s3DeckY + 240,
    740,
    'slate',
  );

  // Stage 3 Checkpoint Trigger (covers sky deck and fly-over air corridor into Ramp 6)
  builder.addTrigger(
    'trig_cp_3',
    'checkpoint',
    s3DeckX - 360,
    s3DeckY - 360,
    680,
    s3DeckX + 460,
    s3DeckY + 460,
    1180,
    {
      index: 3,
      label: 'STAGE 3 — HIGH APEX',
      respawnX: s3DeckX,
      respawnY: s3DeckY,
      respawnZ: 778,
      respawnYaw: 0.38,
      respawnPitch: -0.05,
      respawnVelX: 0,
      respawnVelY: 0,
      respawnVelZ: 0,
    },
  );

  signs.push({
    x: s3DeckX,
    y: s3DeckY,
    z: 960,
    yaw: Math.PI + Math.PI * 0.2,
    text: 'STAGE 3  •  HIGH-ALTITUDE APEX',
    color: '#38bdf8',
    scale: 1.15,
  });

  // --- 7. RAMP 6: 55° HIGH SPINE TURNING EAST-NORTHEAST ---
  builder.addSurfRampBrush('col_ramp_s3_1', {
    start: [9320, 3420, 860],
    end: [10520, 3920, 680],
    angleDeg: 55,
    height: 390,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });

  // --- 8. RAMP 7: 58° APEX TURN SWEEPING SOUTHEAST ---
  builder.addSurfRampBrush('col_ramp_s3_2', {
    start: [10680, 3930, 700],
    end: [11820, 3460, 490],
    angleDeg: 58,
    height: 410,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  signs.push({
    x: 11260,
    y: 3695,
    z: 860,
    yaw: Math.PI - 0.38,
    text: 'APEX SWEEP  •  58° RIGHT BANK',
    color: '#fbbf24',
    scale: 1.2,
  });

  // --- 9. RAMP 8: 60° THREAD-THE-NEEDLE DIVE + OVERHEAD ARCH ---
  builder.addSurfRampBrush('col_ramp_s3_dive', {
    start: [12020, 3260, 520],
    end: [12620, 1980, 210],
    angleDeg: 60,
    height: 430,
    topWidth: 24,
    sides: 'both',
    style: 'steep',
  });

  builder.addBoxBrush('arch_pillar_w', 11780, 2580, -40, 11840, 2660, 860, 'slate');
  builder.addBoxBrush('arch_pillar_e', 12800, 2580, -40, 12860, 2660, 860, 'slate');
  builder.addBoxBrush('arch_beam_top', 11780, 2580, 820, 12860, 2660, 890, 'steep');
  signs.push({
    x: 12320,
    y: 2620,
    z: 945,
    yaw: Math.PI * 0.5,
    text: '60° SPEED DIVE  •  BLAST CANYON AHEAD',
    color: '#f87171',
    scale: 1.25,
  });

  // --- 10. BLAST CANYON (rebalanced to ~1460 u/s onto Stage 4 Slalom) ---
  builder.addBoxBrush('canyon_pad', 12260, 1340, -10, 12960, 1880, 30, 'booster');
  builder.addTrigger('trig_exp_canyon', 'explosion', 12280, 1360, 30, 12940, 1860, 620, {
    originX: 12580,
    originY: 1940,
    originZ: -140,
    maxDamage: 28000,
    radius: 880,
    pushScale: 1.0,
    cooldownTicks: 38,
  });
  builder.addTrigger('trig_push_3', 'push', 12260, 1340, 30, 12960, 1880, 340, {
    mode: 'hybrid',
    dirX: -0.14,
    dirY: -0.94,
    dirZ: 0.34,
    addSpeed: 260,
    minSpeedXY: 1460,
    minVelZ: 680,
  });
  signs.push({
    x: 12610,
    y: 1610,
    z: 685,
    yaw: Math.PI * 0.5,
    text: 'BLAST CANYON  •  RADIAL IMPULSE',
    color: '#f97316',
    scale: 1.2,
  });

  // =========================================================================
  // STAGE 4: CHECKPOINT 4, SOUTH SLALOM, 62° HYPER-WALL & CITADEL FINISH
  // =========================================================================

  // Stage 4 Checkpoint Trigger (covers flight into Ramp 9 South Slalom)
  builder.addTrigger('trig_cp_4', 'checkpoint', 12120, 680, 180, 12960, 1320, 920, {
      index: 4,
      label: 'STAGE 4 — SOUTH SLALOM',
      respawnX: 12640,
      respawnY: 880,
      respawnZ: 480,
      respawnYaw: -1.836,
      respawnPitch: -0.05,
      respawnVelX: -230,
      respawnVelY: -850,
      respawnVelZ: 0,
    });

  // --- 11. RAMP 9: 54° LEFT-SIDE SLALOM ---
  builder.addSurfRampBrush('col_ramp_s4_1', {
    start: [12520, 960, 560],
    end: [12140, -440, 370],
    angleDeg: 54,
    height: 410,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  signs.push({
    x: 12330,
    y: 260,
    z: 670,
    yaw: Math.PI * 0.5,
    text: 'STAGE 4  •  54° SLALOM LEFT',
    color: '#fbbf24',
    scale: 1.15,
  });

  // --- 12. RAMP 10: 58° COUNTER-SLALOM RIGHT ---
  builder.addSurfRampBrush('col_ramp_s4_2', {
    start: [12720, -760, 450],
    end: [12260, -2160, 250],
    angleDeg: 58,
    height: 420,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });

  // --- 13. RAMP 11: 62° HYPER-STEEP FINALE WEDGE ---
  builder.addSurfRampBrush('col_ramp_s4_hyper', {
    start: [11920, -2480, 360],
    end: [10960, -3560, 140],
    angleDeg: 62,
    height: 440,
    topWidth: 24,
    sides: 'both',
    style: 'steep',
  });
  signs.push({
    x: 11440,
    y: -3020,
    z: 490,
    yaw: Math.PI * 0.25,
    text: '62° HYPER-WEDGE  •  HOLD SPEED',
    color: '#f87171',
    scale: 1.2,
  });

  // --- 14. FINAL HYPER-LAUNCH (rebalanced to land cleanly on Citadel Finish) ---
  const b4x = 10460;
  const b4y = -3960;
  builder.addBoxBrush('booster_4_pad', b4x - 380, b4y - 380, -40, b4x + 380, b4y + 380, 0, 'booster');
  builder.addTrigger('trig_exp_finale', 'explosion', b4x - 340, b4y - 340, 0, b4x + 340, b4y + 340, 560, {
    originX: b4x + 240,
    originY: b4y + 150,
    originZ: -180,
    maxDamage: 26000,
    radius: 900,
    pushScale: 1.0,
    cooldownTicks: 40,
  });
  builder.addTrigger('trig_push_4', 'push', b4x - 380, b4y - 380, 0, b4x + 380, b4y + 380, 360, {
    mode: 'hybrid',
    dirX: -0.82,
    dirY: -0.44,
    dirZ: 0.56,
    addSpeed: 240,
    minSpeedXY: 1380,
    minVelZ: 1160,
  });
  signs.push({
    x: b4x,
    y: b4y,
    z: 610,
    yaw: 0.45,
    text: 'FINAL LAUNCH  •  CITADEL FINISH',
    color: '#22d3ee',
    scale: 1.25,
  });

  // --- 15. ELEVATED CITADEL FINISH PLATFORM (trig_end + Victory Crates) ---
  const finX = 9060;
  const finY = -4720;
  const finZ = 700;
  builder.addBoxBrush('finish_platform', finX - 440, finY - 440, finZ - 60, finX + 440, finY + 440, finZ, 'finish');
  builder.addBoxBrush('fin_p1', finX - 420, finY - 420, finZ, finX - 388, finY - 388, finZ + 280, 'finish');
  builder.addBoxBrush('fin_p2', finX + 388, finY - 420, finZ, finX + 420, finY - 388, finZ + 280, 'finish');
  builder.addBoxBrush('fin_p3', finX - 420, finY + 388, finZ, finX - 388, finY + 420, finZ + 280, 'finish');
  builder.addBoxBrush('fin_p4', finX + 388, finY + 388, finZ, finX + 420, finY + 420, finZ + 280, 'finish');
  builder.addTrigger('trig_end', 'end', finX - 420, finY - 420, finZ, finX + 420, finY + 420, finZ + 420);
  signs.push({
    x: finX,
    y: finY,
    z: finZ + 335,
    yaw: 0.45,
    text: 'CITADEL FINISH  •  TRIG_END',
    color: '#34d399',
    scale: 1.4,
  });

  // =========================================================================
  // SIDE CALIBRATION & VPHYSICS PROP LAB (LEFT OF SPAWN)
  // =========================================================================

  builder.addBoxBrush('calib_deck', -340, 230, 940, 560, 1680, 1000, 'slate');
  builder.addBoxBrush('lab_wall_n', -340, 1680, 1000, 560, 1704, 1140, 'slate');
  builder.addBoxBrush('lab_wall_w', -364, 230, 1000, -340, 1704, 1140, 'slate');
  builder.addBoxBrush('lab_wall_e', 560, 1180, 1000, 584, 1704, 1140, 'slate');

  signs.push({
    x: -60,
    y: 310,
    z: 1125,
    yaw: -Math.PI * 0.5,
    text: '← CALIBRATION & VPHYSICS PROP LAB',
    color: '#38bdf8',
    scale: 0.85,
  });

  const calibSpecs: Array<{ y: number; deg: number; style: BrushStyle; label: string; color: string }> = [
    { y: 420, deg: 30, style: 'walkable', label: '30° WALKABLE (nz=0.87)', color: '#2dd4bf' },
    { y: 650, deg: 46, style: 'ramp', label: '46° THRESHOLD (nz=0.69)', color: '#fbbf24' },
    { y: 880, deg: 52, style: 'ramp', label: '52° SURF WEDGE (nz=0.62)', color: '#fb923c' },
    { y: 1110, deg: 60, style: 'steep', label: '60° STEEP WEDGE (nz=0.50)', color: '#f87171' },
  ];

  for (const spec of calibSpecs) {
    const h = 110;
    builder.addSurfRampBrush(`col_calib_${spec.deg}`, {
      start: [90, spec.y, 1000 + h],
      end: [370, spec.y, 1000 + h],
      angleDeg: spec.deg,
      height: h,
      topWidth: 16,
      sides: 'both',
      style: spec.style,
    });
    signs.push({
      x: 230,
      y: spec.y,
      z: 1000 + h + 58,
      yaw: Math.PI,
      text: spec.label,
      color: spec.color,
      scale: 0.72,
    });
  }

  // 48u Crouch-Height Hull Calibration Tunnel
  builder.addBoxBrush('crouch_wall_l', -288, 640, 1000, -264, 940, 1110, 'slate');
  builder.addBoxBrush('crouch_wall_r', -116, 640, 1000, -92, 940, 1110, 'slate');
  builder.addBoxBrush('crouch_roof', -288, 640, 1048, -92, 940, 1110, 'ramp');
  signs.push({
    x: -190,
    y: 635,
    z: 1152,
    yaw: -Math.PI * 0.5,
    text: '48u CROUCH TUNNEL (STAND 72u / DUCK 36u)',
    color: '#fbbf24',
    scale: 0.72,
  });

  // Lab Blast Pad
  builder.addBoxBrush('lab_blast_pad', 240, 1340, 1000, 360, 1460, 1012, 'steep');
  builder.addTrigger('trig_exp_lab', 'explosion', 240, 1340, 1012, 360, 1460, 1120, {
    originX: 300,
    originY: 1400,
    originZ: 1006,
    maxDamage: 62000,
    radius: 540,
    pushScale: 1.25,
    cooldownTicks: 65,
  });
  signs.push({
    x: 110,
    y: 1645,
    z: 1190,
    yaw: -Math.PI * 0.5,
    text: 'VPHYSICS CRATES  •  STEP ON RED PAD OR PRESS F / G / X',
    color: '#f97316',
    scale: 0.85,
  });

  // =========================================================================
  // FAIL FLOOR TELEPORTER (covers full 4-stage world)
  // =========================================================================
  builder.addTrigger('trig_tp_fail', 'teleport', -3000, -7500, -800, 16000, 7000, -160, {
    dest: spawn,
  });

  const createRigidBodies = (): SourceRigidBody[] => [
    // Calibration Lab crates
    createBoxRigidBody('lab_crate_1', { x: 80, y: 1420, z: 1024 }, { x: 24, y: 24, z: 24 }, 38, { restitution: 0.35 }),
    createBoxRigidBody('lab_crate_2', { x: 80, y: 1474, z: 1024 }, { x: 24, y: 24, z: 24 }, 38, { restitution: 0.35 }),
    createBoxRigidBody('lab_crate_3', { x: 134, y: 1447, z: 1024 }, { x: 24, y: 24, z: 24 }, 38, { restitution: 0.35 }),
    createBoxRigidBody('lab_crate_top', { x: 105, y: 1447, z: 1074 }, { x: 22, y: 22, z: 22 }, 28, { restitution: 0.45 }),
    createBoxRigidBody('lab_heavy_block', { x: -120, y: 1460, z: 1030 }, { x: 30, y: 30, z: 30 }, 110, { restitution: 0.15 }),
    createBoxRigidBody('lab_bouncy_cube', { x: -40, y: 1320, z: 1020 }, { x: 18, y: 18, z: 18 }, 18, { restitution: 0.78 }),

    // Stage 3 Sky Deck crates
    createBoxRigidBody('s3_crate_1', { x: s3DeckX - 70, y: s3DeckY + 70, z: 766 }, { x: 24, y: 24, z: 24 }, 35, { restitution: 0.4 }),
    createBoxRigidBody('s3_crate_2', { x: s3DeckX + 70, y: s3DeckY - 70, z: 766 }, { x: 24, y: 24, z: 24 }, 35, { restitution: 0.4 }),

    // Blast Canyon crates
    createBoxRigidBody('canyon_crate_1', { x: 12460, y: 1580, z: 58 }, { x: 26, y: 26, z: 26 }, 32, { restitution: 0.5 }),
    createBoxRigidBody('canyon_crate_2', { x: 12740, y: 1580, z: 58 }, { x: 26, y: 26, z: 26 }, 32, { restitution: 0.5 }),

    // Citadel Finish Victory Stack
    createBoxRigidBody('fin_crate_1', { x: finX - 50, y: finY, z: finZ + 26 }, { x: 26, y: 26, z: 26 }, 30, { restitution: 0.45 }),
    createBoxRigidBody('fin_crate_2', { x: finX + 50, y: finY, z: finZ + 26 }, { x: 26, y: 26, z: 26 }, 30, { restitution: 0.45 }),
    createBoxRigidBody('fin_crate_3', { x: finX, y: finY + 55, z: finZ + 26 }, { x: 26, y: 26, z: 26 }, 30, { restitution: 0.45 }),
    createBoxRigidBody('fin_crate_top', { x: finX, y: finY + 18, z: finZ + 80 }, { x: 24, y: 24, z: 24 }, 22, { restitution: 0.55 }),
  ];

  return {
    brushes: builder.brushes,
    triggers: builder.triggers,
    signs,
    spawn,
    createRigidBodies,
  };
}
// src/maps/surfSandbox02.ts
import { ConvexBrush, TriggerVolume } from '../physics/BrushBuilder';
import {
  createBoxRigidBody,
  createTargetRigidBody,
  createWeaponRigidBody,
  SourceRigidBody,
  SpawnPoint,
} from '../physics/GoldSrcPhysicsEngine';
import { WorldSign } from './surfSandbox01';

export interface SurfMap02Data {
  brushes: ConvexBrush[];
  triggers: TriggerVolume[];
  signs: WorldSign[];
  spawn: SpawnPoint;
  createRigidBodies: () => SourceRigidBody[];
}

type BrushStyle = ConvexBrush['style'];

function makeBoxBrush(
  id: string,
  minX: number,
  maxX: number,
  minY: number,
  maxY: number,
  minZ: number,
  maxZ: number,
  style: BrushStyle = 'slate',
): ConvexBrush {
  return {
    id,
    style,
    minX,
    maxX,
    minY,
    maxY,
    minZ,
    maxZ,
    planes: [
      { nx: 1, ny: 0, nz: 0, d: maxX },
      { nx: -1, ny: 0, nz: 0, d: -minX },
      { nx: 0, ny: 1, nz: 0, d: maxY },
      { nx: 0, ny: -1, nz: 0, d: -minY },
      { nx: 0, ny: 0, nz: 1, d: maxZ },
      { nx: 0, ny: 0, nz: -1, d: -minZ },
    ],
    renderFaces: [
      {
        nx: 0,
        ny: 0,
        nz: 1,
        d: maxZ,
        verts: [
          [minX, minY, maxZ],
          [maxX, minY, maxZ],
          [maxX, maxY, maxZ],
          [minX, maxY, maxZ],
        ],
      },
      {
        nx: 0,
        ny: 0,
        nz: -1,
        d: -minZ,
        verts: [
          [minX, maxY, minZ],
          [maxX, maxY, minZ],
          [maxX, minY, minZ],
          [minX, minY, minZ],
        ],
      },
      {
        nx: 1,
        ny: 0,
        nz: 0,
        d: maxX,
        verts: [
          [maxX, minY, minZ],
          [maxX, maxY, minZ],
          [maxX, maxY, maxZ],
          [maxX, minY, maxZ],
        ],
      },
      {
        nx: -1,
        ny: 0,
        nz: 0,
        d: -minX,
        verts: [
          [minX, maxY, minZ],
          [minX, minY, minZ],
          [minX, minY, maxZ],
          [minX, maxY, maxZ],
        ],
      },
      {
        nx: 0,
        ny: 1,
        nz: 0,
        d: maxY,
        verts: [
          [maxX, maxY, minZ],
          [minX, maxY, minZ],
          [minX, maxY, maxZ],
          [maxX, maxY, maxZ],
        ],
      },
      {
        nx: 0,
        ny: -1,
        nz: 0,
        d: -minY,
        verts: [
          [minX, minY, minZ],
          [maxX, minY, minZ],
          [maxX, minY, maxZ],
          [minX, minY, maxZ],
        ],
      },
    ],
  };
}

/**
 * Symmetric A-frame surf ramp running along X (default height/halfW = 1.25 -> ~51.3 deg, n_z = 0.625 < 0.7).
 */
function makeSurfRampX(
  id: string,
  x0: number,
  x1: number,
  yCenter: number,
  halfW: number,
  zBot: number,
  zTop: number,
  style: BrushStyle = 'ramp',
): ConvexBrush {
  const h = zTop - zBot;
  const w = halfW;
  const len = Math.hypot(h, w);
  const nyL = h / len;
  const nzL = w / len;
  const nyR = -h / len;
  const nzR = w / len;

  const dLeft = nyL * yCenter + nzL * zTop;
  const dRight = nyR * yCenter + nzR * zTop;

  return {
    id,
    style,
    minX: x0,
    maxX: x1,
    minY: yCenter - w,
    maxY: yCenter + w,
    minZ: zBot,
    maxZ: zTop,
    planes: [
      { nx: 1, ny: 0, nz: 0, d: x1 },
      { nx: -1, ny: 0, nz: 0, d: -x0 },
      { nx: 0, ny: nyL, nz: nzL, d: dLeft },
      { nx: 0, ny: nyR, nz: nzR, d: dRight },
      { nx: 0, ny: 0, nz: -1, d: -zBot },
    ],
    renderFaces: [
      // +Y surf slope
      {
        nx: 0,
        ny: nyL,
        nz: nzL,
        d: dLeft,
        verts: [
          [x0, yCenter + w, zBot],
          [x0, yCenter, zTop],
          [x1, yCenter, zTop],
          [x1, yCenter + w, zBot],
        ],
      },
      // -Y surf slope
      {
        nx: 0,
        ny: nyR,
        nz: nzR,
        d: dRight,
        verts: [
          [x1, yCenter - w, zBot],
          [x1, yCenter, zTop],
          [x0, yCenter, zTop],
          [x0, yCenter - w, zBot],
        ],
      },
      // -X end cap
      {
        nx: -1,
        ny: 0,
        nz: 0,
        d: -x0,
        verts: [
          [x0, yCenter - w, zBot],
          [x0, yCenter, zTop],
          [x0, yCenter + w, zBot],
        ],
      },
      // +X end cap
      {
        nx: 1,
        ny: 0,
        nz: 0,
        d: x1,
        verts: [
          [x1, yCenter + w, zBot],
          [x1, yCenter, zTop],
          [x1, yCenter - w, zBot],
        ],
      },
      // Bottom
      {
        nx: 0,
        ny: 0,
        nz: -1,
        d: -zBot,
        verts: [
          [x0, yCenter + w, zBot],
          [x1, yCenter + w, zBot],
          [x1, yCenter - w, zBot],
          [x0, yCenter - w, zBot],
        ],
      },
    ],
  };
}

export function buildSurfSandbox02(): SurfMap02Data {
  const brushes: ConvexBrush[] = [];
  const triggers: TriggerVolume[] = [];
  const signs: WorldSign[] = [];

  // =========================================================================
  // 1. SPAWN DECK & COMBAT / WEAPON RANGE
  // =========================================================================
  brushes.push(
    makeBoxBrush('spawn_deck', -420, 420, -480, 480, 420, 460, 'slate'),
    makeBoxBrush('range_backstop', -420, 420, 456, 480, 460, 660, 'slate'),
    makeBoxBrush('armory_table', -240, -60, -340, -240, 460, 492, 'walkable'),
    makeBoxBrush('launch_lip', 420, 520, -220, 220, 430, 460, 'booster'),
  );

  triggers.push({
    id: 'trig_start',
    type: 'start',
    minX: 430,
    maxX: 520,
    minY: -220,
    maxY: 220,
    minZ: 460,
    maxZ: 680,
    meta: {},
  });

  // =========================================================================
  // 2. STAGE 1 — DUAL SURF RAMPS + BOOSTER PAD
  // =========================================================================
  brushes.push(
    makeSurfRampX('s1_ramp_1', 640, 2240, -210, 175, 100, 320, 'ramp'),
    makeSurfRampX('s1_ramp_2', 2380, 4050, 230, 175, 40, 260, 'ramp'),
    makeBoxBrush('s1_target_ledge', 2750, 3250, -360, -180, 180, 212, 'slate'),
    makeBoxBrush('s1_booster_pad', 4220, 4620, -140, 340, 140, 172, 'booster'),
  );

  triggers.push({
    id: 'trig_boost_1',
    type: 'push',
    minX: 4220,
    maxX: 4620,
    minY: -140,
    maxY: 340,
    minZ: 172,
    maxZ: 340,
    meta: {
      dirX: 1,
      dirY: 0,
      dirZ: 0.38,
      addSpeed: 420,
      minSpeedXY: 1480,
      minVelZ: 560,
      cooldownTicks: 24,
    },
  });

  // =========================================================================
  // 3. STAGE 2 — CHECKPOINT DECK, STEEP 58° SURF RAMPS & BLAST ZONE
  // =========================================================================
  brushes.push(
    makeBoxBrush('s2_checkpoint_deck', 4850, 5450, -260, 260, 320, 360, 'slate'),
    makeSurfRampX('s2_ramp_1', 5620, 7380, 240, 160, 80, 336, 'steep'),
    makeSurfRampX('s2_ramp_2', 7550, 9320, -240, 160, 20, 276, 'steep'),
    makeBoxBrush('s2_blast_bridge', 9480, 9980, -240, 240, 160, 192, 'slate'),
  );

  triggers.push(
    {
      id: 'trig_cp_2',
      type: 'checkpoint',
      minX: 4860,
      maxX: 5440,
      minY: -250,
      maxY: 250,
      minZ: 360,
      maxZ: 580,
      meta: {
        index: 2,
        label: 'STAGE 2 — COMBAT SURF',
        respawnX: 5150,
        respawnY: 0,
        respawnZ: 400,
        respawnYaw: 0,
        respawnPitch: 0,
      },
    },
    {
      id: 'trig_blast_2',
      type: 'explosion',
      minX: 9600,
      maxX: 9860,
      minY: -140,
      maxY: 140,
      minZ: 192,
      maxZ: 360,
      meta: {
        originX: 9730,
        originY: 0,
        originZ: 170,
        maxDamage: 62000,
        radius: 560,
        pushScale: 1.15,
        cooldownTicks: 75,
      },
    },
  );

  // =========================================================================
  // 4. STAGE 3 — FINAL SURF LAUNCH & COMBAT FINISH ARENA
  // =========================================================================
  brushes.push(
    makeSurfRampX('s3_ramp_final', 10180, 12100, 0, 185, 60, 300, 'ramp'),
    makeBoxBrush('finish_arena', 12350, 13450, -520, 520, 220, 260, 'finish'),
    makeBoxBrush('finish_wall_back', 13410, 13450, -520, 520, 260, 480, 'slate'),
  );

  triggers.push({
    id: 'trig_finish',
    type: 'end',
    minX: 12380,
    maxX: 13400,
    minY: -500,
    maxY: 500,
    minZ: 260,
    maxZ: 560,
    meta: {},
  });

  // =========================================================================
  // 5. GLOBAL FAIL FLOOR TELEPORT TRIGGER
  // =========================================================================
  triggers.push({
    id: 'trig_fail_floor',
    type: 'teleport',
    minX: -2000,
    maxX: 16000,
    minY: -5000,
    maxY: 5000,
    minZ: -600,
    maxZ: -170,
    meta: {},
  });

  // =========================================================================
  // 6. WORLD SIGNS
  // =========================================================================
  signs.push(
    {
      x: 420,
      y: 0,
      z: 590,
      yaw: 0,
      scale: 1.1,
      text: 'SURF SANDBOX 02 — COMBAT & WEAPONS',
      color: '#38bdf8',
    },
    {
      x: 0,
      y: 448,
      z: 615,
      yaw: -Math.PI * 0.5,
      scale: 1.0,
      text: 'SHOOT / KNIFE TARGETS — BLOOD & VPHYSICS TEST',
      color: '#f87171',
    },
    {
      x: -150,
      y: -360,
      z: 555,
      yaw: Math.PI * 0.5,
      scale: 0.85,
      text: 'ARMORY: G DROP • E PICK UP WEAPONS',
      color: '#fbbf24',
    },
    {
      x: 5150,
      y: 0,
      z: 510,
      yaw: 0,
      scale: 1.0,
      text: 'STAGE 2 CHECKPOINT — STEEP 58° RAMPS',
      color: '#c084fc',
    },
    {
      x: 13390,
      y: 0,
      z: 410,
      yaw: Math.PI,
      scale: 1.15,
      text: 'FINISH ARENA — CLEAR THE TARGETS',
      color: '#34d399',
    },
  );

  // =========================================================================
  // 7. INITIAL VPHYSICS RIGID BODIES (TARGETS, CRATES, GROUND WEAPONS)
  // =========================================================================
  const createRigidBodies = (): SourceRigidBody[] => [
    createTargetRigidBody('spawn_target_1', { x: -160, y: 360, z: 500 }, 100),
    createTargetRigidBody('spawn_target_2', { x: 0, y: 380, z: 500 }, 100),
    createTargetRigidBody('spawn_target_3', { x: 160, y: 360, z: 500 }, 100),

    createBoxRigidBody('spawn_crate_1', { x: 240, y: -260, z: 486 }, { x: 22, y: 22, z: 22 }, 32, {
      hp: 80,
      restitution: 0.35,
    }),
    createBoxRigidBody('spawn_crate_2', { x: 240, y: -260, z: 534 }, { x: 20, y: 20, z: 20 }, 24, {
      hp: 60,
      restitution: 0.38,
    }),
    createBoxRigidBody('spawn_crate_3', { x: 290, y: -260, z: 486 }, { x: 22, y: 22, z: 22 }, 32, {
      hp: 80,
      restitution: 0.35,
    }),

    createWeaponRigidBody(
      'armory_scout_1',
      { x: -190, y: -290, z: 504 },
      { slot: 1, clipAmmo: 10, reserveAmmo: 90, pickupCooldownTick: 0 },
    ),
    createWeaponRigidBody(
      'armory_usp_1',
      { x: -105, y: -290, z: 502 },
      { slot: 2, clipAmmo: 12, reserveAmmo: 100, silenced: true, pickupCooldownTick: 0 },
    ),

    createTargetRigidBody('s1_target_1', { x: 2900, y: -270, z: 252 }, 75),
    createTargetRigidBody('s1_target_2', { x: 3100, y: -270, z: 252 }, 75),

    createBoxRigidBody('s2_crate_1', { x: 5300, y: -150, z: 386 }, { x: 22, y: 22, z: 22 }, 30, {
      hp: 80,
    }),
    createWeaponRigidBody(
      's2_ground_scout',
      { x: 5260, y: 150, z: 372 },
      { slot: 1, clipAmmo: 10, reserveAmmo: 60, pickupCooldownTick: 0 },
    ),

    createTargetRigidBody('fin_target_1', { x: 12950, y: -220, z: 300 }, 100),
    createTargetRigidBody('fin_target_2', { x: 13080, y: 0, z: 300 }, 100),
    createTargetRigidBody('fin_target_3', { x: 12950, y: 220, z: 300 }, 100),
    createBoxRigidBody('fin_crate_1', { x: 12780, y: -80, z: 286 }, { x: 24, y: 24, z: 24 }, 36, {
      hp: 90,
    }),
    createBoxRigidBody('fin_crate_2', { x: 12780, y: 80, z: 286 }, { x: 24, y: 24, z: 24 }, 36, {
      hp: 90,
    }),
  ];

  return {
    brushes,
    triggers,
    signs,
    spawn: { x: -140, y: 0, z: 500, yaw: 0, pitch: 0 },
    createRigidBodies,
  };
}
// src/maps/surfSandbox03.ts
import { f32 } from '../core/constants';
import { BrushBuilder, BrushStyle } from '../physics/BrushBuilder';
import {
  createBoxRigidBody,
  createTargetRigidBody,
  createWeaponRigidBody,
  SourceRigidBody,
  SpawnPoint,
} from '../physics/GoldSrcPhysicsEngine';
import { MapBuildResult, WorldSign } from './surfSandbox01';

interface StaircaseSpec {
  idPrefix: string;
  /** Center of the bottom step's starting edge */
  startX: number;
  startY: number;
  /** Floor Z of the lower deck */
  baseZ: number;
  /** Cardinal direction of ascent */
  dir: '+x' | '-x' | '+y' | '-y';
  /** Total width perpendicular to climb direction */
  width: number;
  /** Number of steps */
  steps: number;
  /** Step riser height (keep <= 16u so GoldSrc StepMove steps up seamlessly at <= 18u STEPSIZE) */
  riser: number;
  /** Horizontal tread depth per step */
  tread: number;
  /** Base slab thickness beneath the lowest step */
  baseThickness?: number;
  style?: BrushStyle;
}

/**
 * Generates solid convex box steps compatible with CGameMovement::StepMove (sv_stepsize = 18u).
 * Each step extends down to baseZ - baseThickness so there are no underside trace gaps.
 */
function addStaircase(builder: BrushBuilder, spec: StaircaseSpec): { endX: number; endY: number; topZ: number } {
  const {
    idPrefix,
    startX,
    startY,
    baseZ,
    dir,
    width,
    steps,
    riser,
    tread,
    baseThickness = 40,
    style = 'walkable',
  } = spec;

  const halfW = width * 0.5;
  const bottomZ = baseZ - baseThickness;

  for (let i = 0; i < steps; i++) {
    const stepTopZ = baseZ + (i + 1) * riser;
    const d0 = i * tread;
    const d1 = (i + 1) * tread;

    if (dir === '+x') {
      builder.addBoxBrush(
        `${idPrefix}_step_${i + 1}`,
        startX + d0,
        startY - halfW,
        bottomZ,
        startX + d1,
        startY + halfW,
        stepTopZ,
        style,
      );
    } else if (dir === '-x') {
      builder.addBoxBrush(
        `${idPrefix}_step_${i + 1}`,
        startX - d1,
        startY - halfW,
        bottomZ,
        startX - d0,
        startY + halfW,
        stepTopZ,
        style,
      );
    } else if (dir === '+y') {
      builder.addBoxBrush(
        `${idPrefix}_step_${i + 1}`,
        startX - halfW,
        startY + d0,
        bottomZ,
        startX + halfW,
        startY + d1,
        stepTopZ,
        style,
      );
    } else {
      builder.addBoxBrush(
        `${idPrefix}_step_${i + 1}`,
        startX - halfW,
        startY - d1,
        bottomZ,
        startX + halfW,
        startY - d0,
        stepTopZ,
        style,
      );
    }
  }

  const totalRun = steps * tread;
  const topZ = baseZ + steps * riser;
  return {
    endX: dir === '+x' ? startX + totalRun : dir === '-x' ? startX - totalRun : startX,
    endY: dir === '+y' ? startY + totalRun : dir === '-y' ? startY - totalRun : startY,
    topZ,
  };
}

export function buildSurfSandbox03(): MapBuildResult {
  const builder = new BrushBuilder();
  const signs: WorldSign[] = [];

  const spawn: SpawnPoint = {
    x: f32(-260),
    y: f32(0),
    z: f32(1240),
    yaw: f32(0),
    pitch: f32(-0.04),
  };

  // =========================================================================
  // STAGE 0: SPAWN BASTION, STAIRWELL ARMORY & ELEVATED START GATE
  // =========================================================================

  // Lower spawn courtyard (Z = 1200)
  builder.addBoxBrush('spawn_deck', -420, -380, 1140, 140, 380, 1200, 'slate');
  builder.addBoxBrush('spawn_back_wall', -444, -380, 1200, -420, 380, 1440, 'slate');
  builder.addBoxBrush('spawn_south_rail', -420, -404, 1200, 140, -380, 1264, 'slate');

  // Stair Flight A: 10 steps (16u riser x 28u tread) climbing +Y to Armory Mezzanine (Z = 1360)
  addStaircase(builder, {
    idPrefix: 'spawn_armory_stair',
    startX: -280,
    startY: 220,
    baseZ: 1200,
    dir: '+y',
    width: 140,
    steps: 10,
    riser: 16,
    tread: 28,
    style: 'walkable',
  });

  // Elevated Armory Mezzanine (Z = 1360) overlooking a target range across the gap
  builder.addBoxBrush('armory_mezzanine', -420, 500, 1320, 180, 820, 1360, 'slate');
  builder.addBoxBrush('armory_weapon_table', -360, 620, 1360, -140, 740, 1392, 'walkable');
  builder.addBoxBrush('armory_back_wall', -444, 380, 1320, -420, 820, 1540, 'slate');
  // Target gallery platform across from the mezzanine
  builder.addBoxBrush('spawn_range_deck', 360, 520, 1310, 620, 820, 1350, 'slate');
  builder.addBoxBrush('spawn_range_backstop', 620, 520, 1350, 648, 820, 1560, 'slate');

  // Stair Flight B: 5 steps (16u riser x 32u tread) climbing +X from Z = 1200 -> 1280 to Start Gate
  addStaircase(builder, {
    idPrefix: 'start_entry_stair',
    startX: 140,
    startY: 0,
    baseZ: 1200,
    dir: '+x',
    width: 320,
    steps: 5,
    riser: 16,
    tread: 32,
    style: 'walkable',
  });

  // Elevated Start Launch Deck (Z = 1280) + Framing Gate
  builder.addBoxBrush('start_launch_deck', 300, -220, 1220, 440, 220, 1280, 'booster');
  builder.addBoxBrush('start_pillar_l', 396, 200, 1280, 428, 228, 1500, 'finish');
  builder.addBoxBrush('start_pillar_r', 396, -228, 1280, 428, -200, 1500, 'finish');
  builder.addBoxBrush('start_header', 396, -228, 1500, 428, 228, 1532, 'finish');
  builder.addTrigger('trig_start', 'start', 390, -200, 1280, 448, 200, 1500);

  signs.push(
    {
      x: 412,
      y: 0,
      z: 1565,
      yaw: Math.PI,
      text: 'CITADEL GAUNTLET (MAP 03)  •  5 STAGES • STAIRS • COMBAT SURF',
      color: '#34d399',
      scale: 1.15,
    },
    {
      x: -280,
      y: 200,
      z: 1320,
      yaw: -Math.PI * 0.5,
      text: '↑ 16u STEP-UP STAIRS TO ARMORY & TARGET GALLERY',
      color: '#38bdf8',
      scale: 0.85,
    },
    {
      x: -250,
      y: 780,
      z: 1455,
      yaw: -Math.PI * 0.5,
      text: 'ARMORY MEZZANINE  •  SCOUT + USP .45 (G DROP / E PICKUP)',
      color: '#fbbf24',
      scale: 0.82,
    },
  );

  // =========================================================================
  // STAGE 1: TWIN VALLEY DROP, S-TRANSFER & SNIPER PERCH
  // =========================================================================

  // Ramp 1: 50° drop-in wedge
  builder.addSurfRampBrush('s1_ramp_1', {
    start: [540, 0, 1230],
    end: [2040, 0, 990],
    angleDeg: 50,
    height: 360,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });

  // Ramp 2: 53° offset right (-Y) transfer
  builder.addSurfRampBrush('s1_ramp_2', {
    start: [2300, -370, 990],
    end: [3820, -370, 750],
    angleDeg: 53,
    height: 380,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });

  // Flanking combat target gallery on +Y side of Ramp 2 (mid-air snipe targets)
  builder.addBoxBrush('s1_target_gallery', 2780, 210, 790, 3420, 410, 830, 'slate');
  builder.addBoxBrush('s1_gallery_back', 2780, 410, 830, 3420, 434, 960, 'slate');

  // Ramp 3: 55° counter-transfer back to +Y
  builder.addSurfRampBrush('s1_ramp_3', {
    start: [4060, 340, 760],
    end: [5540, 340, 520],
    angleDeg: 55,
    height: 390,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });

  // Stage 1 Booster Pad -> launches to Stage 2 Checkpoint Deck (Z = 420)
  builder.addBoxBrush('s1_booster_pad', 5660, 100, 220, 6100, 580, 260, 'booster');
  builder.addTrigger('trig_push_1', 'push', 5660, 100, 260, 6120, 580, 680, {
    mode: 'hybrid',
    dirX: 0.96,
    dirY: -0.1,
    dirZ: 0.42,
    addSpeed: 420,
    minSpeedXY: 1480,
    minVelZ: 660,
    cooldownTicks: 24,
  });

  signs.push(
    {
      x: 1180,
      y: 0,
      z: 1320,
      yaw: Math.PI,
      text: 'STAGE 1  •  50° DROP-IN  →  53° RIGHT  →  55° LEFT',
      color: '#fbbf24',
      scale: 1.1,
    },
    {
      x: 5880,
      y: 340,
      z: 710,
      yaw: Math.PI,
      text: 'BOOSTER 1  •  STAGE 2 STAIRWELL DECK',
      color: '#22d3ee',
      scale: 1.1,
    },
  );

  // =========================================================================
  // STAGE 2: CHECKPOINT 2, STAIRWELL SPLIT & DUAL-ANGLE ROUTES
  // =========================================================================

  // Checkpoint 2 Landing Deck (Z = 420)
  builder.addBoxBrush('s2_cp_deck', 6900, -280, 360, 7700, 600, 420, 'slate');
  builder.addTrigger('trig_cp_2', 'checkpoint', 6900, -280, 420, 7700, 600, 820, {
    index: 2,
    label: 'STAGE 2 — DUAL SPLIT',
    respawnX: 7260,
    respawnY: 160,
    respawnZ: 460,
    respawnYaw: 0,
    respawnPitch: -0.04,
    respawnVelX: 0,
    respawnVelY: 0,
    respawnVelZ: 0,
  });

  // Stair Flight C: 8 steps (16u riser x 30u tread) climbing +X from Z = 420 -> 548 to High Split Balcony
  addStaircase(builder, {
    idPrefix: 's2_split_stair',
    startX: 7700,
    startY: 360,
    baseZ: 420,
    dir: '+x',
    width: 280,
    steps: 8,
    riser: 16,
    tread: 30,
    style: 'walkable',
  });

  // Upper Split Balcony (+Y, Z = 548) -> feeds High 58° Steep Route
  builder.addBoxBrush('s2_high_balcony', 7940, 220, 508, 8260, 580, 548, 'walkable');
  // Lower Split Lip (-Y, Z = 420) -> feeds Low 50° Technical Route
  builder.addBoxBrush('s2_low_lip', 7700, -560, 380, 8260, -140, 420, 'slate');

  // Branch A (High Risk/Speed): 58° Steep Ramp on +Y
  builder.addSurfRampBrush('s2_ramp_high_58', {
    start: [8420, 420, 535],
    end: [10240, 420, 270],
    angleDeg: 58,
    height: 410,
    topWidth: 24,
    sides: 'both',
    style: 'steep',
  });
  // Framing arch over Branch A
  builder.addBoxBrush('s2_arch_l', 9280, 690, 120, 9340, 740, 760, 'slate');
  builder.addBoxBrush('s2_arch_r', 9280, 100, 120, 9340, 150, 760, 'slate');
  builder.addBoxBrush('s2_arch_top', 9280, 100, 720, 9340, 740, 770, 'steep');

  // Branch B (Low Technical): 50° Glide Ramp on -Y + side combat catwalk
  builder.addSurfRampBrush('s2_ramp_low_50', {
    start: [8420, -420, 430],
    end: [10240, -420, 190],
    angleDeg: 50,
    height: 360,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  builder.addBoxBrush('s2_low_target_ledge', 9100, -860, 220, 9620, -680, 260, 'slate');

  // Stage 2 Convergence Explosion Boost Gate -> launches up to Stage 3 Skybridge (Z = 480)
  builder.addBoxBrush('s2_booster_pad', 10440, -440, 40, 11040, 440, 80, 'booster');
  builder.addTrigger('trig_exp_s2', 'explosion', 10480, -380, 80, 11000, 380, 560, {
    originX: 10540,
    originY: 0,
    originZ: -120,
    maxDamage: 26000,
    radius: 880,
    pushScale: 1.0,
    cooldownTicks: 42,
  });
  builder.addTrigger('trig_push_2', 'push', 10440, -440, 80, 11040, 440, 380, {
    mode: 'hybrid',
    dirX: 1.0,
    dirY: 0,
    dirZ: 0.48,
    addSpeed: 300,
    minSpeedXY: 1520,
    minVelZ: 860,
    cooldownTicks: 24,
  });

  signs.push(
    {
      x: 7690,
      y: 360,
      z: 615,
      yaw: Math.PI,
      text: 'STAIRS UP → HIGH 58° SPEED ROUTE',
      color: '#f97316',
      scale: 0.95,
    },
    {
      x: 7690,
      y: -220,
      z: 560,
      yaw: Math.PI,
      text: 'LOW ROUTE → 50° GLIDE + TARGET GALLERY',
      color: '#fbbf24',
      scale: 0.95,
    },
    {
      x: 10740,
      y: 0,
      z: 620,
      yaw: Math.PI,
      text: 'BLAST LAUNCH GATE  •  STAGE 3 SKYBRIDGE',
      color: '#f97316',
      scale: 1.2,
    },
  );

  // =========================================================================
  // STAGE 3: CHECKPOINT 3, CROUCH-GATE SKYBRIDGE & 90° CURVED BANK
  // =========================================================================

  builder.addBoxBrush('s3_skybridge', 12100, -360, 440, 12960, 360, 480, 'slate');
  builder.addTrigger('trig_cp_3', 'checkpoint', 12100, -360, 480, 12960, 360, 920, {
    index: 3,
    label: 'STAGE 3 — CURVED BANK',
    respawnX: 12360,
    respawnY: 0,
    respawnZ: 520,
    respawnYaw: 0,
    respawnPitch: -0.04,
    respawnVelX: 0,
    respawnVelY: 0,
    respawnVelZ: 0,
  });

  // Optional 48u Crouch-Slide Center Gate (standing 72u hits beam; ducking 36u slides cleanly under)
  builder.addBoxBrush('s3_crouch_pillar_l', 12620, 120, 480, 12680, 160, 620, 'slate');
  builder.addBoxBrush('s3_crouch_pillar_r', 12620, -160, 480, 12680, -120, 620, 'slate');
  builder.addBoxBrush('s3_crouch_beam', 12620, -160, 528, 12680, 160, 620, 'ramp');

  // 3-Segment 90° Sweeping Curved Surf Bank (+X turning smoothly to +Y North)
  builder.addSurfRampBrush('s3_curve_1', {
    start: [13160, 0, 515],
    end: [14220, 260, 405],
    angleDeg: 52,
    height: 400,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  builder.addSurfRampBrush('s3_curve_2', {
    start: [14180, 245, 405],
    end: [14960, 990, 295],
    angleDeg: 56,
    height: 400,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });
  builder.addSurfRampBrush('s3_curve_3', {
    start: [14930, 960, 295],
    end: [15260, 2040, 185],
    angleDeg: 58,
    height: 400,
    topWidth: 24,
    sides: 'both',
    style: 'ramp',
  });

  // Stage 3 North Booster Pad -> launches +Y onto Stage 4 Stair-Tower Bastion (Z = 280)
  builder.addBoxBrush('s3_booster_pad', 14900, 2180, -40, 15620, 2680, 0, 'booster');
  builder.addTrigger('trig_push_3', 'push', 14900, 2180, 0, 15620, 2680, 420, {
    mode: 'hybrid',
    dirX: 0,
    dirY: 1.0,
    dirZ: 0.44,
    addSpeed: 320,
    minSpeedXY: 1500,
    minVelZ: 740,
    cooldownTicks: 24,
  });

  signs.push(
    {
      x: 12650,
      y: 0,
      z: 675,
      yaw: Math.PI,
      text: '48u CROUCH GATE (CTRL)  •  90° CURVED BANK AHEAD',
      color: '#fbbf24',
      scale: 0.95,
    },
    {
      x: 14680,
      y: 720,
      z: 640,
      yaw: Math.PI + 0.78,
      text: '90° SWEEPING BANK  •  52° → 56° → 58°',
      color: '#fbbf24',
      scale: 1.25,
    },
    {
      x: 15260,
      y: 2430,
      z: 490,
      yaw: -Math.PI * 0.5,
      text: 'NORTH LAUNCH  •  STAGE 4 CITADEL STAIR TOWER',
      color: '#22d3ee',
      scale: 1.15,
    },
  );

  // =========================================================================
  // STAGE 4: CHECKPOINT 4, GRAND CITADEL STAIRCASE & 60°–62° HYPER-SLALOM
  // =========================================================================

  // Checkpoint 4 Lower Bastion (Z = 280)
  builder.addBoxBrush('s4_bastion_lower', 14840, 3650, 220, 15680, 4450, 280, 'slate');
  builder.addTrigger('trig_cp_4', 'checkpoint', 14840, 3650, 280, 15680, 4450, 740, {
    index: 4,
    label: 'STAGE 4 — CITADEL TOWER',
    respawnX: 15260,
    respawnY: 4000,
    respawnZ: 320,
    respawnYaw: Math.PI * 0.5,
    respawnPitch: -0.04,
    respawnVelX: 0,
    respawnVelY: 0,
    respawnVelZ: 0,
  });

  // Stair Flight D: Grand Citadel Staircase — 12 steps (16u riser x 30u tread), Z = 280 -> 472
  addStaircase(builder, {
    idPrefix: 's4_citadel_stair',
    startX: 15260,
    startY: 4450,
    baseZ: 280,
    dir: '+y',
    width: 360,
    steps: 12,
    riser: 16,
    tread: 30,
    style: 'walkable',
  });
  // Flanking stair parapet walls for strong architectural framing
  builder.addBoxBrush('s4_stair_wall_w', 15040, 4450, 280, 15080, 4810, 560, 'slate');
  builder.addBoxBrush('s4_stair_wall_e', 15440, 4450, 280, 15480, 4810, 560, 'slate');

  // High Slalom Launch Terrace (Z = 472)
  builder.addBoxBrush('s4_upper_terrace', 14840, 4810, 420, 15680, 5220, 472, 'slate');
  builder.addBoxBrush('s4_weapon_pedestal', 15480, 4920, 472, 15620, 5100, 504, 'walkable');

  // Ramp 4A: 60° Steep Slalom Left
  builder.addSurfRampBrush('s4_ramp_1', {
    start: [14960, 5400, 480],
    end: [14820, 6960, 250],
    angleDeg: 60,
    height: 430,
    topWidth: 24,
    sides: 'both',
    style: 'steep',
  });

  // Ramp 4B: 62° Hyper-Steep Slalom Right
  builder.addSurfRampBrush('s4_ramp_2', {
    start: [15600, 7200, 320],
    end: [15460, 8820, 80],
    angleDeg: 62,
    height: 450,
    topWidth: 24,
    sides: 'both',
    style: 'steep',
  });

  // Citadel Hyper-Arch framing Ramp 4B
  builder.addBoxBrush('s4_arch_w', 15020, 7960, -80, 15080, 8040, 760, 'slate');
  builder.addBoxBrush('s4_arch_e', 15980, 7960, -80, 16040, 8040, 760, 'slate');
  builder.addBoxBrush('s4_arch_top', 15020, 7960, 720, 16040, 8040, 780, 'steep');

  // Final Hyper-Launch Pad -> launches high onto Stage 5 Citadel Finish Arena (Z = 520)
  builder.addBoxBrush('s4_final_pad', 15060, 9020, -80, 15860, 9620, -40, 'booster');
  builder.addTrigger('trig_exp_finale', 'explosion', 15100, 9060, -40, 15820, 9580, 520, {
    originX: 15460,
    originY: 8960,
    originZ: -200,
    maxDamage: 26000,
    radius: 900,
    pushScale: 1.0,
    cooldownTicks: 42,
  });
  builder.addTrigger('trig_push_4', 'push', 15060, 9020, -40, 15860, 9620, 360, {
    mode: 'hybrid',
    dirX: 0,
    dirY: 1.0,
    dirZ: 0.56,
    addSpeed: 280,
    minSpeedXY: 1450,
    minVelZ: 1020,
    cooldownTicks: 24,
  });

  signs.push(
    {
      x: 15260,
      y: 4430,
      z: 515,
      yaw: -Math.PI * 0.5,
      text: 'STAGE 4  •  12-STEP CITADEL STAIRCASE  •  CLEAR TARGETS',
      color: '#c084fc',
      scale: 1.05,
    },
    {
      x: 15530,
      y: 8000,
      z: 830,
      yaw: -Math.PI * 0.5,
      text: '62° HYPER-SLALOM  •  FINAL LAUNCH AHEAD',
      color: '#f87171',
      scale: 1.25,
    },
  );

  // =========================================================================
  // STAGE 5: CITADEL FINISH ARENA & VICTORY OVERLOOK STAIRS
  // =========================================================================

  const finMinX = 14720;
  const finMaxX = 16200;
  const finMinY = 11100;
  const finMaxY = 12360;
  const finZ = 520;

  builder.addBoxBrush('finish_arena', finMinX, finMinY, finZ - 60, finMaxX, finMaxY, finZ, 'finish');
  builder.addBoxBrush('fin_pillar_sw', finMinX + 20, finMinY + 20, finZ, finMinX + 60, finMinY + 60, finZ + 320, 'finish');
  builder.addBoxBrush('fin_pillar_se', finMaxX - 60, finMinY + 20, finZ, finMaxX - 20, finMinY + 60, finZ + 320, 'finish');
  builder.addBoxBrush('fin_pillar_nw', finMinX + 20, finMaxY - 60, finZ, finMinX + 60, finMaxY - 20, finZ + 320, 'finish');
  builder.addBoxBrush('fin_pillar_ne', finMaxX - 60, finMaxY - 60, finZ, finMaxX - 20, finMaxY - 20, finZ + 320, 'finish');
  builder.addBoxBrush('fin_back_wall', finMinX, finMaxY - 28, finZ, finMaxX, finMaxY, finZ + 340, 'slate');

  // Stair Flight E: 6 steps (16u riser x 28u tread) up to Victory Overlook Podium (Z = 616)
  addStaircase(builder, {
    idPrefix: 'fin_podium_stair',
    startX: 15460,
    startY: 11840,
    baseZ: finZ,
    dir: '+y',
    width: 300,
    steps: 6,
    riser: 16,
    tread: 28,
    style: 'walkable',
  });
  builder.addBoxBrush('fin_victory_podium', 15140, 12008, finZ, 15780, 12332, finZ + 96, 'walkable');

  builder.addTrigger('trig_end', 'end', finMinX + 40, finMinY + 40, finZ, finMaxX - 40, finMaxY - 40, finZ + 460);

  signs.push({
    x: 15460,
    y: finMaxY - 40,
    z: finZ + 380,
    yaw: -Math.PI * 0.5,
    text: 'CITADEL FINISH ARENA  •  TRIG_END  •  CLEAR THE GARRISON',
    color: '#34d399',
    scale: 1.4,
  });

  // =========================================================================
  // GLOBAL FAIL FLOOR TELEPORT TRIGGER
  // =========================================================================
  builder.addTrigger('trig_tp_fail', 'teleport', -2000, -3000, -900, 18000, 14500, -240, {
    dest: spawn,
  });

  // =========================================================================
  // INITIAL VPHYSICS RIGID BODIES (WEAPONS, COMBAT TARGETS & CRATES)
  // =========================================================================
  const createRigidBodies = (): SourceRigidBody[] => [
    // --- Stage 0: Spawn Armory Weapons & Target Gallery ---
    createWeaponRigidBody(
      's0_armory_scout',
      { x: -290, y: 680, z: 1404 },
      { slot: 1, clipAmmo: 10, reserveAmmo: 90, pickupCooldownTick: 0 },
    ),
    createWeaponRigidBody(
      's0_armory_usp',
      { x: -195, y: 680, z: 1402 },
      { slot: 2, clipAmmo: 12, reserveAmmo: 100, silenced: true, pickupCooldownTick: 0 },
    ),
    createTargetRigidBody('s0_target_1', { x: 480, y: 580, z: 1390 }, 100),
    createTargetRigidBody('s0_target_2', { x: 510, y: 670, z: 1390 }, 100),
    createTargetRigidBody('s0_target_3', { x: 480, y: 760, z: 1390 }, 100),
    createBoxRigidBody('s0_crate_1', { x: -30, y: 620, z: 1384 }, { x: 22, y: 22, z: 22 }, 32, { hp: 80 }),
    createBoxRigidBody('s0_crate_2', { x: -30, y: 670, z: 1384 }, { x: 22, y: 22, z: 22 }, 32, { hp: 80 }),

    // --- Stage 1: Mid-Air Sniper Gallery Targets ---
    createTargetRigidBody('s1_gallery_target_1', { x: 2940, y: 310, z: 870 }, 75),
    createTargetRigidBody('s1_gallery_target_2', { x: 3100, y: 310, z: 870 }, 75),
    createTargetRigidBody('s1_gallery_target_3', { x: 3260, y: 310, z: 870 }, 75),

    // --- Stage 2: Checkpoint Deck Resupply, Guard & Low-Route Targets ---
    createWeaponRigidBody(
      's2_scout_pickup',
      { x: 7420, y: 480, z: 432 },
      { slot: 1, clipAmmo: 10, reserveAmmo: 90, pickupCooldownTick: 0 },
    ),
    createTargetRigidBody('s2_stair_guard', { x: 8080, y: 380, z: 588 }, 100),
    createTargetRigidBody('s2_low_target_1', { x: 9260, y: -770, z: 300 }, 75),
    createTargetRigidBody('s2_low_target_2', { x: 9460, y: -770, z: 300 }, 75),
    createBoxRigidBody('s2_crate_1', { x: 7520, y: -140, z: 444 }, { x: 24, y: 24, z: 24 }, 34, { hp: 80 }),
    createBoxRigidBody('s2_crate_2', { x: 7520, y: -140, z: 492 }, { x: 20, y: 20, z: 20 }, 24, { hp: 60 }),

    // --- Stage 3: Skybridge USP Resupply & Crates ---
    createWeaponRigidBody(
      's3_usp_pickup',
      { x: 12480, y: 220, z: 492 },
      { slot: 2, clipAmmo: 12, reserveAmmo: 100, silenced: true, pickupCooldownTick: 0 },
    ),
    createTargetRigidBody('s3_bridge_guard', { x: 12840, y: -220, z: 520 }, 100),

    // --- Stage 4: Citadel Stair Tower Garrison & Armory Pedestal ---
    createTargetRigidBody('s4_tower_guard_1', { x: 15160, y: 4980, z: 512 }, 100),
    createTargetRigidBody('s4_tower_guard_2', { x: 15360, y: 5060, z: 512 }, 100),
    createWeaponRigidBody(
      's4_terrace_scout',
      { x: 15550, y: 4980, z: 516 },
      { slot: 1, clipAmmo: 10, reserveAmmo: 90, pickupCooldownTick: 0 },
    ),
    createWeaponRigidBody(
      's4_terrace_usp',
      { x: 15550, y: 5050, z: 514 },
      { slot: 2, clipAmmo: 12, reserveAmmo: 100, silenced: true, pickupCooldownTick: 0 },
    ),

    // --- Stage 5: Citadel Finish Arena Garrison & Victory Crate Pyramid ---
    createTargetRigidBody('fin_target_1', { x: 15160, y: 11680, z: 560 }, 100),
    createTargetRigidBody('fin_target_2', { x: 15760, y: 11680, z: 560 }, 100),
    createTargetRigidBody('fin_target_podium', { x: 15460, y: 12180, z: 656 }, 125),
    createBoxRigidBody('fin_crate_1', { x: 15390, y: 11520, z: 546 }, { x: 24, y: 24, z: 24 }, 34, { hp: 90 }),
    createBoxRigidBody('fin_crate_2', { x: 15530, y: 11520, z: 546 }, { x: 24, y: 24, z: 24 }, 34, { hp: 90 }),
    createBoxRigidBody('fin_crate_top', { x: 15460, y: 11520, z: 594 }, { x: 22, y: 22, z: 22 }, 26, { hp: 70 }),
  ];

  return {
    brushes: builder.brushes,
    triggers: builder.triggers,
    signs,
    spawn,
    createRigidBodies,
  };
}
// src/maps/surfSandbox04.ts
import { f32 } from '../core/constants';
import { BrushBuilder, ConvexBrush, TriggerVolume } from '../physics/BrushBuilder';
import {
  createArticulatedRagdoll,
  createBoxRigidBody,
  createFourWheelVehicle,
  createVerletRope,
  createWeaponRigidBody,
  LadderVolume,
  SourceJoint,
  SourceRigidBody,
  SourceRope,
  SourceVehicle,
  SpawnPoint,
  WaterVolume,
} from '../physics/GoldSrcPhysicsEngine';
import { MapBuildResult, WorldSign } from './surfSandbox01';

export interface SubsystemMapBuildResult extends MapBuildResult {
  createJoints: () => SourceJoint[];
  createRopes: () => SourceRope[];
  createWaterVolumes: () => WaterVolume[];
  createVehicles: () => SourceVehicle[];
  ladders: LadderVolume[];
}

/**
 * Adds a functional LadderVolume plus non-blocking side rails & thin visual rungs
 * so the player sees clear ladder geometry aligned to the climb surface.
 */
function addLadderAssembly(
  builder: BrushBuilder,
  ladders: LadderVolume[],
  opts: {
    id: string;
    /** Center X/Y of the ladder face plane */
    faceX: number;
    faceY: number;
    bottomZ: number;
    topZ: number;
    width: number;
    normalX: number;
    normalY: number;
    climbSpeed?: number;
  },
): void {
  const { id, faceX, faceY, bottomZ, topZ, width, normalX, normalY, climbSpeed = 200 } = opts;
  const halfW = width * 0.5;
  const depth = 16;

  // Tangent along ladder width
  const tx = -normalY;
  const ty = normalX;

  const p0x = faceX - tx * halfW;
  const p0y = faceY - ty * halfW;
  const p1x = faceX + tx * halfW;
  const p1y = faceY + ty * halfW;

  const minX = Math.min(p0x, p1x, p0x + normalX * depth, p1x + normalX * depth);
  const maxX = Math.max(p0x, p1x, p0x + normalX * depth, p1x + normalX * depth);
  const minY = Math.min(p0y, p1y, p0y + normalY * depth, p1y + normalY * depth);
  const maxY = Math.max(p0y, p1y, p0y + normalY * depth, p1y + normalY * depth);

  ladders.push({
    id,
    minX,
    minY,
    minZ: bottomZ,
    maxX,
    maxY,
    maxZ: topZ,
    //maxZ: topZ + 12,
    normalX,
    normalY,
    normalZ: 0,
    climbSpeed,
  });

  // Backplate strip painted with high-contrast booster/hazard style for visibility
  const backThick = 4;
  const bx0 = Math.min(p0x, p1x, p0x - normalX * backThick, p1x - normalX * backThick);
  const bx1 = Math.max(p0x, p1x, p0x - normalX * backThick, p1x - normalX * backThick);
  const by0 = Math.min(p0y, p1y, p0y - normalY * backThick, p1y - normalY * backThick);
  const by1 = Math.max(p0y, p1y, p0y - normalY * backThick, p1y - normalY * backThick);
  builder.addBoxBrush(`${id}_rail_plate`, bx0, by0, bottomZ, bx1, by1, topZ, 'booster');

  // Visual climb rungs every 24u (thin 2u depth so they don't snag StepMove)
  const rungSpacing = 24;
  for (let z = bottomZ + 18; z <= topZ - 12; z += rungSpacing) {
    const rx0 = Math.min(p0x, p1x, p0x + normalX * 2, p1x + normalX * 2);
    const rx1 = Math.max(p0x, p1x, p0x + normalX * 2, p1x + normalX * 2);
    const ry0 = Math.min(p0y, p1y, p0y + normalY * 2, p1y + normalY * 2);
    const ry1 = Math.max(p0y, p1y, p0y + normalY * 2, p1y + normalY * 2);
    builder.addBoxBrush(`${id}_rung_${Math.round(z)}`, rx0, ry0, z - 2, rx1, ry1, z + 2, 'walkable');
  }
}

export function buildSurfSandbox04(): SubsystemMapBuildResult {
  const builder = new BrushBuilder();
  const signs: WorldSign[] = [];
  const ladders: LadderVolume[] = [];

  const spawn: SpawnPoint = {
    x: f32(0),
    y: f32(0),
    z: f32(240),
    yaw: f32(0), // Facing East (+X) toward Bay 1 Prop & Buoyancy Lab
    pitch: f32(-0.04),
  };

  // =========================================================================
  // CENTRAL HUB DECK (Z = 200)
  // =========================================================================
  builder.addBoxBrush('hub_floor', -520, -520, 140, 520, 520, 200, 'slate');
  builder.addBoxBrush('hub_weapon_pedestal', -160, -240, 200, 160, -170, 232, 'walkable');

  // Corner directional pylons
  builder.addBoxBrush('hub_pylon_ne', 480, 480, 200, 520, 520, 380, 'finish');
  builder.addBoxBrush('hub_pylon_nw', -520, 480, 200, -480, 520, 380, 'finish');
  builder.addBoxBrush('hub_pylon_se', 480, -520, 200, 520, -480, 380, 'finish');
  builder.addBoxBrush('hub_pylon_sw', -520, -520, 200, -480, -480, 380, 'finish');

  signs.push(
    {
      x: 490,
      y: 0,
      z: 340,
      yaw: Math.PI,
      text: 'BAY 1 (+X)  •  PROPS • GRAVITY GUN [4/RMB] • ROPES • BUOYANCY',
      color: '#22d3ee',
      scale: 0.95,
    },
    {
      x: 0,
      y: 490,
      z: 340,
      yaw: -Math.PI * 0.5,
      text: 'BAY 2 (+Y)  •  RAGDOLLS • BREAKABLE JOINTS • BLAST STAGE',
      color: '#f87171',
      scale: 0.95,
    },
    {
      x: 0,
      y: -490,
      z: 340,
      yaw: Math.PI * 0.5,
      text: 'BAY 3 (-Y)  •  4-WHEEL RAYCAST VEHICLE PROVING TRACK [E DRIVE]',
      color: '#fbbf24',
      scale: 0.95,
    },
    {
      x: -490,
      y: 0,
      z: 340,
      yaw: 0,
      text: 'BAY 4 (-X)  •  3-TIER LADDER TOWER & 52° SURF SHADOW RETURN',
      color: '#34d399',
      scale: 0.95,
    },
  );

  // =========================================================================
  // BAY 1 (+X): TACTILE PROPS, GRAVITY GUN, VERLET ROPES & BUOYANCY TANK
  // =========================================================================
  // Main prop workshop slab (X: 520..1180)
  builder.addBoxBrush('b1_workshop_floor', 520, -520, 140, 1180, 520, 200, 'slate');
  // Tank perimeter decks surrounding recessed pool [X: 1180..1660, Y: -340..340]
  builder.addBoxBrush('b1_pool_rim_n', 1180, 340, 140, 1780, 520, 200, 'slate');
  builder.addBoxBrush('b1_pool_rim_s', 1180, -520, 140, 1780, -340, 200, 'slate');
  builder.addBoxBrush('b1_pool_rim_e', 1660, -340, 140, 1780, 340, 200, 'slate');
  // Pool basin bottom & inner retaining walls
  builder.addBoxBrush('b1_pool_bottom', 1140, -380, -20, 1700, 380, 20, 'walkable');
  builder.addBoxBrush('b1_pool_wall_w', 1140, -340, 20, 1180, 340, 140, 'slate');
  builder.addBoxBrush('b1_pool_wall_e', 1660, -340, 20, 1700, 340, 140, 'slate');
  builder.addBoxBrush('b1_pool_wall_n', 1180, 340, 20, 1660, 380, 140, 'slate');
  builder.addBoxBrush('b1_pool_wall_s', 1180, -380, 20, 1660, -340, 140, 'slate');

  // Pool exit ladder on West basin wall (normal +X into pool)
  addLadderAssembly(builder, ladders, {
    id: 'lad_pool_exit',
    faceX: 1180,
    faceY: 0,
    bottomZ: 20,
    topZ: 200,
    width: 68,
    normalX: 1,
    normalY: 0,
    climbSpeed: 200,
  });

  // Prop calibration table & overhead Verlet Rope Gantry
  builder.addBoxBrush('b1_prop_bench', 620, -380, 200, 960, -260, 232, 'walkable');
  builder.addBoxBrush('b1_gantry_l', 840, 260, 200, 876, 296, 460, 'slate');
  builder.addBoxBrush('b1_gantry_r', 840, -296, 200, 876, -260, 460, 'slate');
  builder.addBoxBrush('b1_gantry_beam', 840, -296, 440, 876, 296, 472, 'booster');

  signs.push(
    {
      x: 790,
      y: -360,
      z: 310,
      yaw: Math.PI * 0.5,
      text: 'MASS BENCH  •  8kg FOAM  •  32kg WOOD  •  240kg STEEL',
      color: '#38bdf8',
      scale: 0.78,
    },
    {
      x: 1680,
      y: 0,
      z: 310,
      yaw: Math.PI,
      text: 'BUOYANCY TANK (Z=184)  •  SELF-RIGHTING FLOATERS vs IRON SINKS',
      color: '#22d3ee',
      scale: 0.85,
    },
  );

  // =========================================================================
  // BAY 2 (+Y): ARTICULATED RAGDOLLS & BREAKABLE JOINTS ARENA
  // =========================================================================
  builder.addBoxBrush('b2_arena_floor', -560, 520, 140, 560, 1740, 200, 'slate');
  builder.addBoxBrush('b2_back_wall', -560, 1740, 200, 560, 1772, 480, 'slate');
  // 16u step-up blast stage (StepMove friendly)
  builder.addBoxBrush('b2_blast_stage', -260, 960, 200, 260, 1440, 216, 'walkable');

  // Remote blast button pad on West flank (safely triggers explosion at ragdoll stage center)
  builder.addBoxBrush('b2_blast_pad', -440, 1080, 200, -320, 1200, 212, 'steep');
  builder.addTrigger('trig_exp_ragdoll', 'explosion', -440, 1080, 212, -320, 1200, 320, {
    originX: 0,
    originY: 1180,
    originZ: 230,
    maxDamage: 48000,
    radius: 360,
    pushScale: 1.15,
    cooldownTicks: 60,
  });

  // Overhead gallows beam for Verlet-suspended ragdoll
  builder.addBoxBrush('b2_hang_post_l', -180, 1520, 200, -148, 1552, 470, 'slate');
  builder.addBoxBrush('b2_hang_post_r', 148, 1520, 200, 180, 1552, 470, 'slate');
  builder.addBoxBrush('b2_hang_beam', -180, 1520, 448, 180, 1552, 476, 'steep');

  // Door frame for breakable hinged door test (East side of Bay 2)
  builder.addBoxBrush('b2_door_post_l', 300, 920, 200, 328, 948, 340, 'slate');
  builder.addBoxBrush('b2_door_post_r', 440, 920, 200, 468, 948, 340, 'slate');
  builder.addBoxBrush('b2_door_lintel', 300, 920, 340, 468, 948, 368, 'slate');

  signs.push(
    {
      x: -380,
      y: 1140,
      z: 290,
      yaw: 0,
      text: 'STEP ON RED PAD → DETONATE RAGDOLL BLAST (BREAKS JOINTS)',
      color: '#f87171',
      scale: 0.78,
    },
    {
      x: 384,
      y: 934,
      z: 405,
      yaw: -Math.PI * 0.5,
      text: 'BREAKABLE HINGED DOOR  •  PUNT OR SHOOT TO SEVER',
      color: '#fb923c',
      scale: 0.76,
    },
  );

  // =========================================================================
  // BAY 3 (-Y): 4-WHEEL RAYCAST VEHICLE PROVING TRACK
  // =========================================================================
  builder.addBoxBrush('b3_track_floor', -1200, -2320, 140, 1500, -520, 200, 'slate');

  // Perimeter retaining curbs (56u tall)
  builder.addBoxBrush('b3_curb_s', -1200, -2352, 200, 1500, -2320, 268, 'steep');
  builder.addBoxBrush('b3_curb_w', -1232, -2352, 200, -1200, -520, 268, 'steep');
  builder.addBoxBrush('b3_curb_e', 1500, -2352, 200, 1532, -520, 268, 'steep');
  builder.addBoxBrush('b3_curb_nw', -1200, -552, 200, -520, -520, 268, 'steep');
  builder.addBoxBrush('b3_curb_ne', 520, -552, 200, 1500, -520, 268, 'steep');

  // Washboard suspension test ribs (8u tall x 28u wide) along straightaway
  for (let i = 0; i < 4; i++) {
    const rx = 280 + i * 92;
    builder.addBoxBrush(`b3_rib_${i}`, rx, -1120, 200, rx + 26, -740, 208, 'walkable');
  }

  // Smooth 22° double-sided vehicle jump kicker on South return straight
  builder.addSurfRampBrush('b3_vehicle_kicker', {
    start: [260, -1960, 200],
    end: [260, -1580, 200],
    angleDeg: 22,
    height: 76,
    topWidth: 48,
    sides: 'both',
    style: 'ramp',
  });

  // Low-angle side ramp for rollover & chassis contact verification
  builder.addSurfRampBrush('b3_bank_ramp', {
    start: [-860, -1960, 200],
    end: [-860, -1580, 200],
    angleDeg: 26,
    height: 88,
    topWidth: 32,
    sides: 'both',
    style: 'ramp',
  });

  signs.push(
    {
      x: 0,
      y: -760,
      z: 320,
      yaw: Math.PI * 0.5,
      text: '4WD RAYCAST BUGGY  •  PRESS [E] TO DRIVE  •  [SPACE] HANDBRAKE',
      color: '#fbbf24',
      scale: 0.9,
    },
    {
      x: 420,
      y: -1150,
      z: 295,
      yaw: Math.PI * 0.5,
      text: 'SUSPENSION WASHBOARD RIBS  •  WATCH 4-WHEEL HUD COMPRESSION',
      color: '#22d3ee',
      scale: 0.82,
    },
  );

  // =========================================================================
  // BAY 4 (-X): 3-TIER LADDER TOWER & 52° SURF RETURN (SHADOW AUTHORITY TEST)
  // =========================================================================
  // Base deck connecting Hub to Tower
  builder.addBoxBrush('b4_base_floor', -1200, -440, 140, -520, 440, 200, 'slate');

  // Tier 1 Tower Shaft & Deck (Z = 200 -> 520)
  builder.addBoxBrush('b4_pillar_1', -1160, -340, 200, -820, 340, 520, 'slate');
  addLadderAssembly(builder, ladders, {
    id: 'lad_tower_1',
    faceX: -820,
    faceY: 0,
    bottomZ: 200,
    topZ: 520,
    width: 84,
    normalX: 1,
    normalY: 0,
    climbSpeed: 200,
  });

  // Tier 2 Shaft & Deck (Z = 520 -> 840) + 48u Crouch Hatch at top
  builder.addBoxBrush('b4_pillar_2', -1160, 160, 520, -840, 440, 840, 'slate');
  addLadderAssembly(builder, ladders, {
    id: 'lad_tower_2',
    faceX: -990,
    faceY: 160,
    bottomZ: 520,
    topZ: 840,
    width: 80,
    normalX: 0,
    normalY: -1,
    climbSpeed: 200,
  });
  // 48u Crouch Hatch frame across Tier 2 deck
  builder.addBoxBrush('b4_hatch_beam', -1160, 290, 888, -840, 340, 960, 'ramp');

  // Tier 3 Upper Mast & Summit Overlook (Z = 840 -> 1120)
  builder.addBoxBrush('b4_pillar_3', -980, 160, 840, -760, 440, 1120, 'slate');
  builder.addBoxBrush('b4_summit_deck', -1040, -380, 1080, -720, 440, 1120, 'finish');
  addLadderAssembly(builder, ladders, {
    id: 'lad_tower_3',
    faceX: -980,
    faceY: 300,
    bottomZ: 840,
    topZ: 1120,
    width: 80,
    normalX: -1,
    normalY: 0,
    climbSpeed: 220,
  });

  // 52° Surf Return Ramp from Summit (-X, Z=1080) back toward Hub (+X, Z=420)
  // Props perched on the ramp test one-way Player Shadow surf immunity.
  builder.addSurfRampBrush('b4_surf_return', {
    start: [-680, -300, 1060],
    end: [420, -300, 460],
    angleDeg: 52,
    height: 320,
    topWidth: 28,
    sides: 'both',
    style: 'ramp',
  });

  // Start / End timer triggers for optional Tower-to-Hub climb+surf loop
  builder.addTrigger('trig_start', 'start', -800, -80, 200, -720, 80, 340);
  builder.addTrigger('trig_end', 'end', 300, -440, 200, 500, -160, 460);

  signs.push(
    {
      x: -810,
      y: 0,
      z: 360,
      yaw: 0,
      text: 'LADDER 1 (200 u/s)  •  W+A/D FOR FAST DIAGONAL CLIMB • [SPACE] JUMP OFF',
      color: '#34d399',
      scale: 0.78,
    },
    {
      x: -880,
      y: -300,
      z: 1190,
      yaw: Math.PI,
      text: 'SUMMIT (Z=1120)  •  DROP ONTO 52° SURF RAMP (ONE-WAY SHADOW TEST)',
      color: '#fbbf24',
      scale: 0.85,
    },
  );

  // Global fail teleport below track/pool
  builder.addTrigger('trig_tp_fail', 'teleport', -2400, -3200, -600, 2800, 2600, -180, {
    dest: spawn,
  });

  // =========================================================================
  // SUBSYSTEM FACTORIES (RIGID BODIES, JOINTS, ROPES, WATER, VEHICLES)
  // =========================================================================

  const buildRagdollAndJointData = (): { bodies: SourceRigidBody[]; joints: SourceJoint[] } => {
    const ragA = createArticulatedRagdoll('rag_alpha', { x: -90, y: 1180, z: 216 }, { breakForce: 2800 });
    const ragB = createArticulatedRagdoll('rag_beta', { x: 90, y: 1180, z: 216 }, { breakForce: 2800 });
    const ragHang = createArticulatedRagdoll('rag_hang', { x: 0, y: 1536, z: 280 }, { breakForce: 2600 });

    const bodies: SourceRigidBody[] = [
      // --- Hub Pedestal Weapons ---
      createWeaponRigidBody(
        'hub_scout',
        { x: -60, y: -205, z: 244 },
        { slot: 1, clipAmmo: 10, reserveAmmo: 90, pickupCooldownTick: 0 },
      ),
      createWeaponRigidBody(
        'hub_usp',
        { x: 60, y: -205, z: 242 },
        { slot: 2, clipAmmo: 12, reserveAmmo: 100, silenced: true, pickupCooldownTick: 0 },
      ),

      // --- Bay 1: Mass Calibration Props (Foam, Wood, Heavy Steel) ---
      createBoxRigidBody('b1_foam_1', { x: 680, y: -320, z: 254 }, { x: 18, y: 18, z: 18 }, 8, {
        restitution: 0.48,
        buoyancyRatio: 2.2,
      }),
      createBoxRigidBody('b1_wood_1', { x: 780, y: -320, z: 256 }, { x: 22, y: 22, z: 22 }, 32, {
        restitution: 0.28,
        hp: 100,
        buoyancyRatio: 1.45,
      }),
      createBoxRigidBody('b1_steel_heavy', { x: 890, y: -320, z: 258 }, { x: 24, y: 24, z: 24 }, 240, {
        restitution: 0.12,
        surfaceFriction: 1.6,
        buoyancyRatio: 0.35,
      }),

      // --- Bay 1: TGS Soft + NGS 3-Tier Stability Stack ---
      createBoxRigidBody('b1_stack_b1', { x: 980, y: 180, z: 222 }, { x: 22, y: 22, z: 22 }, 34),
      createBoxRigidBody('b1_stack_b2', { x: 1030, y: 180, z: 222 }, { x: 22, y: 22, z: 22 }, 34),
      createBoxRigidBody('b1_stack_mid', { x: 1005, y: 180, z: 266 }, { x: 22, y: 22, z: 22 }, 28),
      createBoxRigidBody('b1_stack_top', { x: 1005, y: 180, z: 308 }, { x: 18, y: 18, z: 18 }, 18),

      // --- Bay 1: Verlet Rope Swinging Crate ---
      createBoxRigidBody('b1_pendulum_crate', { x: 858, y: 0, z: 310 }, { x: 20, y: 20, z: 20 }, 26, {
        restitution: 0.35,
      }),

      // --- Bay 1: Buoyancy Tank Floaters & Sinkers ---
      createBoxRigidBody('b1_buoy_float_1', { x: 1360, y: -120, z: 170 }, { x: 22, y: 22, z: 26 }, 28, {
        buoyancyRatio: 1.75,
        restitution: 0.25,
      }),
      createBoxRigidBody('b1_buoy_float_2', { x: 1480, y: 110, z: 175 }, { x: 28, y: 18, z: 18 }, 24, {
        buoyancyRatio: 1.9,
        restitution: 0.3,
      }),
      createBoxRigidBody('b1_buoy_sink_iron', { x: 1420, y: 0, z: 150 }, { x: 18, y: 18, z: 18 }, 140, {
        buoyancyRatio: 0.32,
      }),

      // --- Bay 2: Articulated Ragdolls & Breakable Hinged Door ---
      ...ragA.bodies,
      ...ragB.bodies,
      ...ragHang.bodies,
      createBoxRigidBody('b2_hinged_door', { x: 384, y: 934, z: 270 }, { x: 54, y: 6, z: 66 }, 42, {
        restitution: 0.2,
        surfaceFriction: 1.1,
      }),

      // --- Bay 3: 4-Wheel Raycast Vehicle Chassis & Slalom Pylons ---
      createBoxRigidBody('veh_buggy_chassis', { x: -120, y: -930, z: 256 }, { x: 72, y: 38, z: 18 }, 420, {
        kind: 'vehicle',
        restitution: 0.12,
        surfaceFriction: 0.75,
        buoyancyRatio: 0.85,
      }),
      createBoxRigidBody('b3_pylon_1', { x: 780, y: -1020, z: 224 }, { x: 16, y: 16, z: 24 }, 14),
      createBoxRigidBody('b3_pylon_2', { x: 960, y: -840, z: 224 }, { x: 16, y: 16, z: 24 }, 14),
      createBoxRigidBody('b3_pylon_3', { x: 1140, y: -1020, z: 224 }, { x: 16, y: 16, z: 24 }, 14),

      // --- Bay 4: Surf Ramp Shadow Authority Test Props ---
      createBoxRigidBody('b4_surf_prop_1', { x: -240, y: -300, z: 855 }, { x: 18, y: 18, z: 18 }, 16),
      createBoxRigidBody('b4_surf_prop_2', { x: 80, y: -300, z: 685 }, { x: 18, y: 18, z: 18 }, 16),
    ];

    const joints: SourceJoint[] = [
      ...ragA.joints,
      ...ragB.joints,
      ...ragHang.joints,
      // Pendulum distance constraint pinning swinging crate to Bay 1 gantry beam
      {
        id: 'b1_jt_pendulum',
        kind: 'distance',
        bodyAId: 'b1_pendulum_crate',
        bodyBId: null,
        localAnchorA: { x: 0, y: 0, z: 20 },
        localAnchorB: { x: 858, y: 0, z: 440 },
        restLength: 110,
        frequencyHz: 14,
        dampingRatio: 0.85,
        breakForce: 3600,
      },
      // Breakable hinge pins for Bay 2 door
      {
        id: 'b2_jt_door_top',
        kind: 'hinge',
        bodyAId: 'b2_hinged_door',
        bodyBId: null,
        localAnchorA: { x: -54, y: 0, z: 46 },
        localAnchorB: { x: 330, y: 934, z: 316 },
        localAxisA: { x: 0, y: 0, z: 1 },
        localAxisB: { x: 0, y: 0, z: 1 },
        frequencyHz: 20,
        dampingRatio: 1.0,
        breakForce: 1500,
      },
      {
        id: 'b2_jt_door_bot',
        kind: 'hinge',
        bodyAId: 'b2_hinged_door',
        bodyBId: null,
        localAnchorA: { x: -54, y: 0, z: -46 },
        localAnchorB: { x: 330, y: 934, z: 224 },
        localAxisA: { x: 0, y: 0, z: 1 },
        localAxisB: { x: 0, y: 0, z: 1 },
        frequencyHz: 20,
        dampingRatio: 1.0,
        breakForce: 1500,
      },
      // Pin hanging ragdoll head to overhead gallows beam
      {
        id: 'b2_jt_hang_pin',
        kind: 'distance',
        bodyAId: 'rag_hang_head',
        bodyBId: null,
        localAnchorA: { x: 0, y: 0, z: 7.5 },
        localAnchorB: { x: 0, y: 1536, z: 448 },
        restLength: 92,
        frequencyHz: 14,
        dampingRatio: 0.9,
        breakForce: 2200,
      },
    ];

    return { bodies, joints };
  };

  const createRigidBodies = (): SourceRigidBody[] => buildRagdollAndJointData().bodies;
  const createJoints = (): SourceJoint[] => buildRagdollAndJointData().joints;

  const createRopes = (): SourceRope[] => [
    // Visual/physical Verlet cable for Bay 1 swinging pendulum crate
    createVerletRope(
      'rope_b1_pendulum',
      { x: 858, y: 0, z: 440 },
      { x: 858, y: 0, z: 330 },
      8,
      {
        startPin: { anchor: { x: 858, y: 0, z: 440 } },
        endPin: { bodyId: 'b1_pendulum_crate', anchor: { x: 0, y: 0, z: 20 } },
      },
    ),
    // Free-draping cable across Bay 1 gantry posts
    createVerletRope(
      'rope_b1_span',
      { x: 858, y: -260, z: 440 },
      { x: 858, y: 260, z: 440 },
      14,
      {
        startPin: { anchor: { x: 858, y: -260, z: 440 } },
        endPin: { anchor: { x: 858, y: 260, z: 440 } },
        damping: 0.03,
      },
    ),
    // Suspension tether on Bay 2 hanging ragdoll
    createVerletRope(
      'rope_b2_ragdoll',
      { x: 0, y: 1536, z: 448 },
      { x: 0, y: 1536, z: 356 },
      7,
      {
        startPin: { anchor: { x: 0, y: 1536, z: 448 } },
        endPin: { bodyId: 'rag_hang_head', anchor: { x: 0, y: 0, z: 7.5 } },
      },
    ),
  ];

  const createWaterVolumes = (): WaterVolume[] => [
    {
      id: 'water_b1_tank',
      minX: 1180,
      minY: -340,
      minZ: 20,
      maxX: 1660,
      maxY: 340,
      maxZ: 200,
      surfaceZ: 184,
      density: 1.0,
      linearDrag: 2.3,
      angularDrag: 2.8,
      currentVel: { x: 0, y: 28, z: 0 },
    },
  ];

  const createVehicles = (): SourceVehicle[] => [
    createFourWheelVehicle('veh_buggy_01', 'veh_buggy_chassis', {
          halfTrackY: 36,
          frontAxleX: 56,
          rearAxleX: -54,
          hubZ: -10,
          restLength: 28,
          wheelRadius: 16,
          stiffness: 7200,
          damping: 850,
          grip: 1.5,
          maxSteerRad: 0.54,
          engineForce: 340000,
          brakeForce: 320000,
        }),
  ];

  return {
    brushes: builder.brushes as ConvexBrush[],
    triggers: builder.triggers as TriggerVolume[],
    signs,
    spawn,
    createRigidBodies,
    createJoints,
    createRopes,
    createWaterVolumes,
    createVehicles,
    ladders,
  };
}

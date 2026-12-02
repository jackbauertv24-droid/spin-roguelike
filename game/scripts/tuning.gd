extends RefCounted

enum Enemy { POT, SAW, SKULL, REGENT, GOLIATH, GEMINI }
enum Hazard { PILLAR, OIL, MAGNET, VENT }
enum Weapon { SCYTHE, CLEAVER, TESLA, ANCHOR, HOOK, BUCKLER, FROST, CENSER, INFERNO, CHAKRAM, MORTAR, DYNAMO }
enum Core { BRASS = 0, GLASS = 1, BASTION = 2, SURGE = 3 }
enum Phase { PLAY, DRAFT, TOPPLING, END }

const VIEW := Vector2(720, 1280)
const HZ := 60
const SUBSTEPS := 4
const WAVE_TIME := 24
const WAVE_COUNT := 3
const CENTER := Vector2(360, 600)
const BOWL_RADIUS := 296.0
const PLAYER_RADIUS := 38.0
const START_RPM := 3500.0
const MAX_RPM := 15000.0
const DANGER_RPM := 1500.0
const OVERDRIVE_RPM := 10000.0
const DRAIN := [135.0, 220.0, 320.0]
const OVERDRIVE_DRAIN := 160.0
const DRAFT_RPM := 350.0
const DRAFT_GRACE := 0.35
const TOPPLE_TIME := 0.35
const END_GUARD := 0.35

const PULL_LOCK := 24.0
const PULL_DEAD := 28.0
const PULL_MAX := 180.0
const TAP_MAX := 0.25
const LAUNCH_MIN := 420.0
const LAUNCH_MAX := 980.0
const SPEED_BASE := 0.75
const SPEED_RPM := 0.65
const LAUNCH_COOLDOWN := 0.75
const AIM_COUNT := 4
const AIM_START := 52.0
const AIM_STEP := 34.0
const AIM_DIM := 0.35
const AIM_FLASH := 0.12
const PARRY_WINDOW := 0.28
const PARRY_GRACE := 0.06
const PARRY_COOLDOWN := 0.65
const PARRY_SUCCESS_COOLDOWN := 0.20
const PARRY_GAIN := 900.0
const PARRY_WHIFF := 200.0
const HIT_STOP := 0.05
const PARRY_BASE := 45.0
const PARRY_RPM := 0.010
const PARRY_KICK := 620.0
const PARRY_RECOIL := 0.85
const PARRY_MIN_RECOIL := 260.0
const PARRY_BURST_SCALE := 1.65

const SPIN_MIN := 3.5
const SPIN_MAX := 26.0
const FRICTION_LOW := 2.8
const FRICTION_HIGH := 1.5
const ENEMY_EXCESS_DRAG := 3.5
const BODY_BASE := 18.0
const BODY_RPM := 0.008
const BODY_SPEED := 500.0
const BODY_MULT_MIN := 0.4
const BODY_MULT_MAX := 2.0
const BODY_COOLDOWN := 0.15
const CONTACT_IFRAME := 0.38
const SHATTER_SPEED := 0.78
const CLASH_RESTITUTION := 0.75
const CLASH_PLAYER_SHARE := 0.40
const PAIR_SHARE := 0.50
const CLASH_PLAYER_KICK := 220.0
const CLASH_ENEMY_KICK := 280.0
const PLAYER_WALL := 0.82
const ENEMY_WALL := 0.70
const WALL_SPARK_SPEED := 180.0

const SOCKETS := [0, 1, 2, 3, 4, 5]
const SOCKET_STEP := PI / 3.0
const WEAPON_BASE := 16.0
const WEAPON_RPM := 0.007
const WEAPON_MULT := [1.0, 1.85, 0.85, 1.45, 0.95, 0.90, 0.95, 0.55, 0.52, 1.10, 2.10, 0.70]
const WEAPON_OFFSET := [68.0, 64.0, 66.0, 82.0, 80.0, 54.0, 64.0, 68.0, 68.0, 64.0, 68.0, 60.0]
const BLADE_RADIUS := [24.0, 26.0, 0.0, 26.0, 24.0, 30.0, 0.0, 32.0, 0.0, 0.0, 0.0, 24.0]
const BLADE_COOLDOWN := [0.18, 0.25, 0.0, 0.34, 0.32, 0.30, 0.0, 0.28, 0.0, 0.0, 0.0, 0.24]
const BLADE_KICK := [240.0, 440.0, 0.0, 540.0, -320.0, 480.0, 0.0, 180.0, 0.0, 0.0, 0.0, 200.0]
const SCYTHE_BONUS := 120.0
const TESLA_RANGE := 190.0
const TESLA_PERIOD_MIN := 0.22
const TESLA_PERIOD_MAX := 0.65
const TESLA_RPM_DIVISOR := 30000.0
const TESLA_SLOW_TIME := 0.20
const TESLA_SPEED_MULT := 0.60

const ENEMY_HP := [[50.0, 220.0], [75.0, 340.0], [95.0, 470.0]]
const REGENT_HP := 2100.0
const SPECIAL_HP := [45.0, REGENT_HP, 14000.0, 11500.0]
const ENEMY_RADIUS := [28.0, 42.0, 24.0, 56.0, 60.0, 46.0]
const ENEMY_ACCEL := [260.0, 520.0, 380.0, 340.0, 300.0, 420.0]
const ENEMY_SPEED := [135.0, 250.0, 195.0, 165.0, 145.0, 190.0]
const ENEMY_REWARD := [300.0, 640.0, 240.0, 1000.0, 1000.0, 1000.0]
const PASSIVE_WEAPON_REWARD_MULT := 0.20
const ACTIVE_WEAPON_REWARD_WINDOW := 0.75
const ENEMY_CONTACT := [[220.0, 550.0], [250.0, 720.0], [280.0, 850.0]]
const SPECIAL_CONTACT := [180.0, 550.0, 680.0, 720.0]
const SAW_PERIOD := 2.8
const SAW_TELEGRAPH := 0.30
const SAW_LUNGE := 560.0
const ENEMY_CAP := 16
const SAW_CAP := 5
const SPAWN_RING := 256.0
const SPAWN_DISTANCE := 140.0
const SPAWN_GRACE := 0.25
const INITIAL_POTS := 3
const INITIAL_RING := 220.0
const POT_INTERVAL := [1.6, 1.7, 1.35]
const POT_DOUBLE_EVERY := 3
const POT_DOUBLE := 2
const SAW_INTERVAL := [8.5, 4.4, 2.9]
const FIRST_SAW := 9.0

const BACKDROP_SIZE := Vector2(720, 1280)
const BOWL_SIZE := Vector2(704, 704)
const CORE_SIZE := Vector2(84, 84)
const ENEMY_SIZE := [Vector2(68, 68), Vector2(96, 96), Vector2(56, 56), Vector2(128, 128), Vector2(136, 136), Vector2(104, 104)]
const WEAPON_SCALE := 0.62
const WEAPON_ORIGIN := Vector2(-64, -108)
const LIGHTNING_SPAN := 168.0
const AIM_SIZE := Vector2(40, 40)
const AURA_SIZE := Vector2(164, 164)
const PARRY_SIZE := Vector2(112, 112)
const SPARK_MIN := 0.4
const SPARK_MAX := 1.1
const SPARK_TIME := 0.16
const LIGHTNING_TIME := 0.14
const SHARD_COUNT := 6
const SHARD_SCALE := 0.42
const SHARD_TRAVEL := 65.0
const SHARD_TIME := 0.40
const POPUP_TIME := 0.45
const POPUP_RISE := 42.0
const PARRY_FIZZLE_TIME := 0.14
const PARRY_BURST_TIME := 0.22
const PARRY_DIM_TIME := 0.12
const DANGER_WOBBLE := 0.12
const DANGER_WOBBLE_RATE := 21.0
const TOPPLE_SQUASH := Vector2(1.15, 0.34)
const STAMP_POSITION := Vector2(706, 1254)
const STAMP_FONT := 12
const STAMP_ALPHA := 0.4
const DRAFT_CARD_SIZE := Vector2(208, 320)
const DRAFT_CARD_ORIGIN := Vector2(28, 430)
const DRAFT_CARD_GAP := 20
const RESTART_CENTER := Vector2(360, 920)
const RESTART_SIZE := Vector2(420, 96)
const MODAL_ALPHA := 0.72

const WAVE_LABEL := Rect2(28, 28, 168, 42)
const TIMER_LABEL := Rect2(220, 28, 280, 36)
const TIMER_FONT := 22
const SCORE_LABEL := Rect2(490, 28, 202, 80)
const RPM_LABEL := Rect2(270, 1044, 180, 58)
const RPM_UNIT_LABEL := Rect2(240, 1102, 240, 32)
const OVERDRIVE_LABEL := Rect2(210, 967, 300, 40)
const LAUNCH_LABEL := Rect2(92, 1172, 238, 35)
const PARRY_LABEL := Rect2(390, 1172, 238, 35)
const LAUNCH_PILL := Vector2(100, 1220)
const PARRY_PILL := Vector2(398, 1220)
const PILL_SIZE := Vector2(222, 10)
const STAMP_SIZE := Vector2(320, 18)
const DRAFT_TITLE := Rect2(28, 38, 664, 70)
const DRAFT_ICON_CENTER := Vector2(104, 108)
const DRAFT_ICON_SIZE := Vector2(132, 132)
const DRAFT_NAME := Rect2(0, 177, 208, 35)
const DRAFT_STAT := Rect2(0, 218, 208, 35)
const END_TITLE := Rect2(28, 232, 664, 68)
const END_STATS := Rect2(110, 340, 500, 140)
const END_SEED := Rect2(36, 482, 648, 36)
const END_SHARE_CARD := Rect2(36, 788, 182, 68)
const END_SAVE_CARD := Rect2(226, 788, 170, 68)
const END_COPY_LINK := Rect2(404, 788, 280, 68)
const END_SHARE_STATUS := Rect2(36, 978, 648, 40)

const MID_BOWL_TICK := 12 * HZ
const CARD_COUNT := 3
const REFORGE_COST := 300.0
const REFORGE_FLOOR := 600.0
const REFORGE_ATTEMPTS := 8
const REFORGE_RECT := Rect2(190, 800, 340, 68)
const BLUEPRINT_CENTER := Vector2(360, 258)
const BLUEPRINT_RADIUS := 96.0
const BLUEPRINT_SLOT := 64.0
const GYRO_LABEL := Rect2(28, 368, 664, 38)
const END_BLUEPRINT_CENTER := Vector2(360, 652)
const WEAPON_MASS := [1.0, 2.0, 1.0, 2.2, 1.5, 1.5, 1.0, 1.0, 1.5, 1.0, 2.0, 1.5]
const WEAPON_NAMES := ["Bone Scythe", "Magma Cleaver", "Tesla Coil", "Iron Anchor",
	"Grapple Hook", "Mirror Buckler", "Frost Obelisk", "Plague Censer",
	"Inferno Nozzle", "Saw Chakram", "Hellfire Mortar", "Dynamo Thruster"]
const WEAPON_STATS := ["Harvests extra RPM\non kills", "Heavy hits\nand knockback", "Zaps nearby foes\nand slows them",
	"Hits harder\nat high speed", "Pulls enemies\ninto your core", "Blocks for RPM\nand faster parries",
	"Cryo pulse\nwith strong slow", "Corrodes foes\nand amplifies damage", "Sweeps the rim\nwith flame",
	"Ricochets and\npierces foes", "Launches shells\nthat blast an area", "Faster launches\nand parry RPM"]
const WEAPON_TIER2_DMG := 1.65
const WEAPON_TIER2_CD := 0.80
const WEAPON_TIER2_RANGE := 1.15
const WEAPON_TIER2_MASS := 1.50
const WEAPON_TIER2_SCALE := 0.79
const WEAPON_TIER2_TINT := Color(1.12, 1.06, 0.92)
const FUSION_SPARK_SCALE := 1.5
enum Alloy { REAPER, VOLCANIC, SUPER, KEELHAUL, SOLAR, CYCLONE }
const ALLOYS := [[0, 7], [1, 10], [2, 6], [3, 4], [5, 11], [8, 9]]
const ALLOY_NAMES := ["Reaper's Censer", "Volcanic Barrage", "Superconductor",
	"Keelhaul", "Solar Aegis", "Blazing Cyclone"]
const ALLOY_COLORS := [Color("#4AF576"), Color("#FF5722"), Color("#7CF6FF"),
	Color("#E8B243"), Color("#FFE082"), Color("#FF9E1B")]
const MASTERWORK := 1.5
const IMBALANCE_BASE := 1.5
const IMBALANCE_SPAN := 3.5
const GYRO_LIMIT := 0.50
const GYRO_DRAIN := 0.85
const WOBBLE_ACCEL := 110.0
const WOBBLE_VISUAL := 7.0
const WOBBLE_DAMAGE := 0.35
const WOBBLE_KICK := 0.25
const WOBBLE_DRAIN := 0.25
const CLEAVER_KICK_II := 560.0
const ANCHOR_KICK_II := 660.0
const ANCHOR_OFFSET_II := 90.0
const ANCHOR_SPEED := 700.0
const ANCHOR_SPEED_DAMAGE := 0.75
const HOOK_KICK_II := -420.0
const HOOK_SLOW_II := 0.25
const SCYTHE_BONUS_II := 200.0
const BUCKLER_RPM := [90.0, 160.0]
const BUCKLER_PARRY_CUT := [0.15, 0.25]
const TESLA_SLOW_II := 0.30
const FROST_RADIUS := 95.0
const FROST_PERIOD := Vector3(0.32, 0.85, 28000.0)
const FROST_SLOW := [0.65, 0.95]
const FROST_SPEED := [0.45, 0.35]
const CORROSION_TIME := 2.5
const CORROSION_DAMAGE := [1.20, 1.85]
const CORROSION_VULNERABILITY := [0.20, 0.30]
const INFERNO_PERIOD := 0.16
const INFERNO_OFFSETS := [[68.0, 112.0], [68.0, 108.0, 144.0]]
const INFERNO_RADIUS := 26.0
const INFERNO_PUSH := 90.0
const CHAKRAM_PERIOD := Vector3(0.35, 0.95, 25000.0)
const CHAKRAM_DIRECTION := Vector2(0.52, 0.85)
const CHAKRAM_SPEED := 540.0
const CHAKRAM_RADIUS := 18.0
const CHAKRAM_TTL := 1.10
const CHAKRAM_RESTITUTION := 0.90
const CHAKRAM_PIERCE := [2, 4]
const MORTAR_PERIOD := Vector3(0.48, 1.25, 25000.0)
const MORTAR_SPEED := 420.0
const MORTAR_RADIUS := 16.0
const MORTAR_TTL := 0.75
const MORTAR_BLAST := [72.0, 92.0]
const MORTAR_KICK := 380.0
const DYNAMO_LAUNCH := [0.18, 0.28]
const DYNAMO_RADIUS := 76.0
const DYNAMO_OFFSET := 44.0
const DYNAMO_DAMAGE := 1.60
const DYNAMO_PARRY := [250.0, 450.0]
const REAPER_RADIUS := 85.0
const REAPER_DAMAGE := 1.40
const REAPER_RPM := 100.0
const VOLCANIC_CUT := 0.30
const VOLCANIC_ANGLE := 0.24
const VOLCANIC_DAMAGE := 0.25
const SUPER_RANGE := 210.0
const SUPER_TARGETS := 4
const SUPER_DAMAGE := 1.35
const SUPER_SHATTER := 0.80
const KEELHAUL_REACH := 12.0
const KEELHAUL_TIME := 1.5
const KEELHAUL_DAMAGE := 2.0
const SOLAR_RADIUS := 145.0
const SOLAR_DAMAGE := 1.80
const SOLAR_KICK := 460.0
const CYCLONE_PERIOD := 0.70
const CYCLONE_DAMAGE := 1.35
const CYCLONE_BURN := 1.00
const CYCLONE_TIME := 2.0
const CYCLONE_FLAME := 0.40
const NOVA_ART_DIAMETER := 236.0
const ARC_ART_SPAN := 100.0
const COLLAR_SIZE := Vector2(54, 54)
const FLAME_ORIGIN := Vector2(-48, -144)
const FLAME_SCALE := 0.72
const STATUS_POPUP_PERIOD := 0.25
const CARD_BADGE := Rect2(7, 12, 194, 27)
const CARD_MASS := Rect2(0, 267, 208, 22)
const CARD_PARTNER := Rect2(0, 292, 208, 24)
const SLOT_TIER := Rect2(0, 43, 64, 21)
const SOCKET_ICON_SCALE := [0.39, 0.46]
const CHAKRAM_ART_FILL := 76.0 / 96.0
const MORTAR_ART_FILL := 44.0 / 64.0

const BOSS_NAMES := ["BONE REGENT", "FURNACE GOLIATH", "GEMINI IDOLS"]
const BOSS_HP := [REGENT_HP, 14000.0, 23000.0]
const BOSS_DRAIN_MULT := 0.85
const BOSS_KNOCKBACK_MULT := 0.35
const BOSS_PARRY_GAIN := 1200.0
const REGENT_PARRY_GAIN := 2000.0
const BOSS_IFRAME := 0.45
const DESCENT_GRACE := 0.50
const RING_RADIUS := 92.0
const VENT_CYCLE := 4.0
const VENT_WARNING := 2.4
const VENT_ERUPTION := 3.2
const HAZARD_RADIUS := [26.0, 54.0, 68.0, 46.0]
const HAZARD_HINTS := [
	"BUMPER: BOUNCES YOU AWAY",
	"OIL: SLIDE FAST OR LOSE SPIN",
	"DRAIN: PULLS YOU IN, EATS SPIN",
	"VENT: ERUPTIONS COST SPIN",
]
const HAZARD_HINT_TIME := 2.8
const HAZARD_HINT_MARGIN := 24.0
const OPENING_OIL_HINT_TIME := 2.0
const HAZARD_SIZE := [60.0, 120.0, 144.0, 100.0]
# Kind, polar angle in degrees, distance from center, vent offset in seconds.
const HAZARD_LAYOUT := [
	[[Hazard.PILLAR, 330, 148, 0], [Hazard.PILLAR, 210, 148, 0], [Hazard.OIL, 90, 148, 0]],
	[[Hazard.VENT, 330, 146, 0], [Hazard.VENT, 210, 146, 2], [Hazard.OIL, 90, 148, 0],
		[Hazard.PILLAR, 0, 168, 0], [Hazard.PILLAR, 180, 168, 0]],
	[[Hazard.MAGNET, 330, 148, 0], [Hazard.MAGNET, 210, 148, 0], [Hazard.VENT, 90, 150, 1],
		[Hazard.PILLAR, 0, 168, 0], [Hazard.PILLAR, 180, 168, 0]],
]

const CRUCIBLE_BURST_DELAY := 0.55
const UNBOUND_BURST_DELAY := 0.45
const TETHER_KICK := 320.0
const BOSS_SLOW_STRENGTH := 0.50
const BOSS_PARRY_DAMAGE_MULT := 1.50
const REGENT_PARRY_DAMAGE_MULT := 2.0
const BOSS_HIT_STOP := 4.0 / HZ
const BOSS_MIN_RECOIL := 420.0
const BOSS_BODY_COOLDOWN := 0.35
const BOSS_PLAYER_SHARE := 0.75
const BOSS_KEELHAUL_DAMAGE := 1.50
const BOSS_HALF_HP := 0.50
const BOSS_SPAWN_Y := 430.0
const BOSS_ALTERNATE_Y := 760.0
const BOSS_SPAWN_PLAYER_Y := 540.0
const ESCORT_TICKS := 270
const ESCORT_CAP := 2
const REGENT_FIRST_SUMMON := 0.60
const REGENT_SUMMON_PERIOD := [4.4, 3.4]
const REGENT_SUMMON_PACK := [3, 4]
const REGENT_SUMMON_CAP := 5
const REGENT_SUMMON_RANGE := 86.0
const REGENT_SUMMON_NOVA := 90.0
const BOSS_CHARGE_PERIOD := [[3.2, 2.4], [3.8, 3.0], [3.4, 2.2]]
const BOSS_CHARGE_WARNING := [0.40, 0.45, 0.40]
const BOSS_CHARGE_SPEED := [Vector2(600, 660), Vector2(580, 580), Vector2(590, 590)]
const BOSS_BURST_RADIUS := 105.0
const BOSS_BURST_LOSS := 320.0
const RING_ARMOR_MULT := 0.55
const RING_EXPOSED_MULT := 1.30
const RING_BREAK_TIME := 3.2
const RING_OVERHEAT_TIME := 1.8
const RING_KICK := 360.0
const GEMINI_OFFSET := 115.0
const GEMINI_FIRST_REWARD := 700.0
const UNBOUND_SPEED := 255.0
const TETHER_FLANK_DISTANCE := 130.0
const TETHER_FLANK_RATE := 0.9
const TETHER_HALF_WIDTH := 14.0
const TETHER_LOSS := 480.0
const TETHER_BREAK_TIME := 3.0
const TETHER_ART_SPAN := 224.0
const PILLAR_PULSE_TIME := 0.10
const PILLAR_PLAYER_RESTITUTION := 1.15
const PILLAR_ENEMY_RESTITUTION := 0.95
const PILLAR_SHOT_RESTITUTION := 0.90
const PILLAR_PLAYER_KICK := 380.0
const PILLAR_ENEMY_KICK := 320.0
const PILLAR_DAMAGE_SPEED := 300.0
const PILLAR_COOLDOWN := 0.25
const PILLAR_DAMAGE := [28.0, 0.006]
const OIL_RADIUS_SHARE := 0.35
const OIL_PLAYER_TRACTION := 0.15
const OIL_ENEMY_TRACTION := 0.25
const OIL_STICKY_SPEED := 240.0
const OIL_SPIN_LOSS := 110.0
const MAGNET_DEAD_ZONE := 4.0
const MAGNET_CORE := 32.0
const MAGNET_SPIN_LOSS := 180.0
const MAGNET_PLAYER_PULL := 210.0
const MAGNET_ENEMY_PULL := 165.0
const MAGNET_BOSS_PULL := 58.0
const VENT_RADIUS_SHARE := 0.6
const VENT_SPIN_LOSS := 320.0
const VENT_PLAYER_KICK := 420.0
const VENT_ENEMY_KICK := 260.0
const VENT_COOLDOWN := 0.25
const VENT_DAMAGE := [35.0, 0.005]
const VENT_BURN_TIME := 1.5
const VENT_BURN_MULT := 0.60

const HEAVY_SLAM_HIT_STOP := 2.0 / HZ
const HIT_FLASH_TIME := 0.06
const HIT_FLASH_TINT := Color(1.75, 1.70, 1.45)
const SHAKE_MAX := 10.0
const SHAKE_DECAY := 36.0
const SHAKE_WALL := 2.5
const SHAKE_LAUNCH := 3.5
const SHAKE_HEAVY := 5.5
const SHAKE_PLAYER_HIT := 6.5
const SHAKE_PARRY := 7.5
const SHAKE_BOSS := 10.0
const BACKDROP_OVERSCALE := Vector2(742, 1318)
const PARTICLE_POOL_SIZE := 72
const LABEL_POOL_SIZE := 24
const POPUP_COALESCE_TIME := 0.06
const ATLAS_MAX_SPRITE := 256
const ATLAS_SHEET_SIZE := 2048
const ATLAS_GUTTER := 2
const AIM_SCALE_MIN := 0.85
const AIM_SCALE_MAX := 1.22
const AIM_STEP_MIN := 30.0
const AIM_STEP_MAX := 40.0
const AIM_GOLD_THRESHOLD := 0.85
const PARRY_SPIN_RATE := 14.0
const PARRY_RING_SUCCESS_SCALE := 1.85
const PARRY_NOVA_RADIUS := 92.0
const PARRY_WHIFF_END_SCALE := 0.62
const REFUND_FLASH_TIME := 0.28
const PARRY_PULSE_TIME := 0.18
const PARRY_PULSE_SCALE := 1.24
const PLAYER_HIT_FLASH_TIME := 0.16

const CORE_SLUGS := ["brass", "glass", "bastion", "surge"]
const CORE_NAMES := ["BRASS IDOL", "GLASS IDOL", "BASTION IDOL", "SURGE IDOL"]
const CORE_SHORT_NAMES := ["BRASS", "GLASS", "BASTION", "SURGE"]
const CORE_TRAITS := [
	"BRASS IDOL: BALANCED BASELINE\n1.0x STATS  |  3,500 START RPM",
	"GLASS IDOL: 2x RPM GAIN  |  FRAGILE HULL\n1.85x HIT LOSS  |  1.25x DRAIN",
	"BASTION IDOL: 1.35x SLAM & PARRY DMG  |  0.32s PARRY\n0.65x HIT LOSS  |  0.85x DRAIN  |  0.8x GAIN",
	"SURGE IDOL: 1.22x LAUNCH  |  0.55s CD  |  1.2x WEAPONS\n1.0s REWARD WINDOW  |  0.8x SLAM  |  1.25x LOSS",
]
const CORE_LOCKED_TEXT := [
	"",
	"LOCKED: Reach 6,000 Peak RPM or 25 Kills in a run",
	"LOCKED: Slay Bone Regent or land 5 Parries in a run",
	"LOCKED: Slay Furnace Goliath or forge 2 Alloys in a run",
]
const CORE_RPM_GAIN := [1.00, 2.00, 0.80, 1.00]
const CORE_RPM_LOSS := [1.00, 1.85, 0.65, 1.25]
const CORE_DRAIN := [1.00, 1.25, 0.85, 1.20]
const CORE_LAUNCH_SPEED := [1.00, 1.00, 0.90, 1.22]
const CORE_LAUNCH_CD := [0.75, 0.75, 0.75, 0.55]
const CORE_REWARD_WINDOW := [0.75, 0.75, 0.75, 1.00]
const CORE_PARRY_WINDOW := [0.28, 0.28, 0.32, 0.28]
const CORE_SLAM_DMG := [1.00, 1.00, 1.35, 0.80]
const CORE_PARRY_DMG := [1.00, 1.00, 1.35, 1.00]
const CORE_WEAPON_DMG := [1.00, 1.00, 1.00, 1.20]
const GLASS_UNLOCK_PEAK := 6000.0
const GLASS_UNLOCK_KILLS := 25
const BASTION_UNLOCK_BOSSES := 1
const BASTION_UNLOCK_PARRIES := 5
const SURGE_UNLOCK_BOSSES := 2
const SURGE_UNLOCK_ALLOYS := 2

const END_CORE_BANNER := Rect2(36, 22, 648, 30)
const END_CORE_ORIGIN := Vector2(38, 58)
const END_CORE_SIZE := Vector2(152, 110)
const END_CORE_STEP := 164.0
const END_CORE_ICON_SIZE := Vector2(60, 60)
const END_CORE_INFO := Rect2(28, 174, 664, 48)

const HINT_PLAY_RECT := Rect2(100, 154, 520, 68)
const HINT_DRAFT_RECT := Rect2(80, 104, 560, 52)
const HINT_ICON_SIZE := Vector2(48, 48)
const HINT_IDLE_TIME := 4.5
const HINT_PARRY_MAX_TIME := 6.5
const HINT_FADE_TIME := 0.18
const HINT_TEXTS := [
	"DRAG BACK AND RELEASE",
	"TAP JUST BEFORE CLASH TO PARRY (+900 RPM)",
	"TAP SOCKET TO AIM ALLOYS  |  DUPLICATES FUSE",
]

const FPS_RECT := Rect2(20, 1236, 440, 32)
const FPS_PERIOD := 0.25

const GUIDED_DRAIN := 75.0
const GUIDED_POT_REWARD := 350.0
const GUIDED_SAW_KILLS := 3
const GUIDE_PROMPT_RECT := Rect2(76, 154, 568, 60)
const GUIDE_MARKER_HOLD := 5.0
const YOU_RING_RADIUS := 46.0
const GUIDE_MARKER_FADE := 1.0
const TARGET_SWITCH_DISTANCE := 32.0
const AIM_PATH_COUNT := 20
const AIM_PATH_SPACING := 36.0
const AIM_SECONDS := 0.9
const AIM_STOP_SPEED := 60.0
const AIM_REBOUND := 96.0
const GOAL_RECT := Rect2(28, 96, 664, 50)
const LIFE_RECT := Rect2(160, 1140, 400, 16)
const LOW_SPIN_RECT := Rect2(566, 1134, 134, 28)
const END_REASON_RECT := Rect2(28, 304, 664, 32)
const GAIN_START_HOLD := 0.20
const GAIN_FLIGHT := 0.45
const GAIN_END_HOLD := 0.25
const GAIN_FLASH := 0.25

const TUTORIAL_DRAIN := 40.0
const TUTORIAL_MIN_RPM := 2000.0
const TUTORIAL_POT_HP := 14.0
const TUTORIAL_SKULL_HP := 20.0
const TUTORIAL_REGENT_HP := 900.0
const TUTORIAL_REGENT_FLOOR := 180.0
const TUTORIAL_STEP_PAUSE := 0.45
const TUTORIAL_PARRY_PAUSE := 0.65
const TUTORIAL_READY_TIME := 1.40
const TUTORIAL_SLOWMO_SCALE := 0.30
const TUTORIAL_SAW_DISTANCE := 175.0
const TUTORIAL_REGENT_DISTANCE := 192.0
const TUTORIAL_SKIP_RECT := Rect2(536, 22, 156, 48)
const END_TUTORIAL_RECT := Rect2(200, 1032, 320, 64)

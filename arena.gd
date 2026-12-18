extends Node3D
# Arena mode (separate from main.gd).
# The player picks Rostam or Esfandiar on the select screen (select.tscn); the AI plays the other one.
# Match: 10 minutes, most kills wins. 1 world unit = 1 meter.

const ARENA_R := 25.0
const WALL_H := 1.0
const WALL_T := 0.6
const WALL_SEG := 96
const FLAG_X := 17.5
const C_PLAYER := Color(0.25, 0.55, 1.0)
const C_ENEMY := Color(1.0, 0.35, 0.3)
# MOBA layout like Mobile Legends: our base bottom-left (SW), enemy base top-right (NE) on the minimap
const FLAG_P := Vector3(-12.374, 0, 12.374)   # 17.5 / sqrt(2) on each axis (our base, SW)
const FLAG_E := Vector3(12.374, 0, -12.374)   # enemy base (NE)
const SPAWN_P := Vector3(-10.253, 0, 10.253)  # 3 m inside our base
const SPAWN_E := Vector3(10.253, 0, -10.253)

# hero (Rostam)
const HERO_DIR := "res://assets/rostam/"
const HERO_R := 0.5
const HERO_H := 2.3
# Esfandiar (arena opponent): own folder, own height, sword-and-scabbard, no bow / gurz
const ESF_DIR := "res://esfandiar/assets/"
const ESF_H := 1.9
const GORD_DIR := "res://gurd/assets/"
const ROSTAM_MACE := "res://assets/rostam/weapons/mace.fbx"   # Rostam's gurz, always in the right hand
const MACE_LEN := 1.5          # length in metres in the game
const MACE_RAW_LEN := 0.95     # length of the mace file as exported
const MACE_GRIP_RAW := -0.3    # grip point along the mace's own Y axis (the thin handle end)
const MACE_BONE := "RightHandMiddle1"   # the base of the middle finger
const MACE_PALM_OFFSET := 0.05          # from that base toward the palm (model units)
const MACE_NUDGE_RIGHT := 0.04   # metres: the grip moves this far toward Rostam's right side
const MACE_NUDGE_UP := 0.04      # metres: and this far up, so the grip sits in the palm (walking pose)
const MACE_ROT := Vector3(0, 0, -0.45)  # the shaft leans toward Rostam's body (about 26 degrees)

# Rostam now uses the Meshy GLB; only the clips that exist in that file are used
const ROSTAM_GLB := "res://assets/rostam/rostam_meshy.glb"
const ROSTAM_CLIPS := {
	# combat spec (Rostam_combat_spec): first name is the spec clip, the rest are fallbacks in the current GLB
	"idle": ["Idle"],
	"run": ["Run", "Walk"],
	"attack_1": ["Strike1_OneHand_Right", "strike001"],
	"attack_2": ["Strike2_TwoHand_Left", "strike002"],
	"attack_3": ["Strike3_TwoHand_Overhead", "strike003"],
	"hold": ["Strike3_Hold"],
	"attack": ["Strike1_OneHand_Right", "strike001"],
	"ult_dash": ["Running", "Run"],
	"kamand": ["Strike2_TwoHand_Left", "strike002"],
	"kamand_1": ["Strike1_OneHand_Right", "strike001"],
	"kamand_2": ["Strike2_TwoHand_Left", "strike002"],
	"gurz_1": ["Strike3_TwoHand_Overhead", "strike003"],
	"gurz_2": ["Strike3_TwoHand_Overhead", "strike003"],
	"tir": ["Strike1_OneHand_Right", "strike001"],
	"ult_channel": ["Strike3_Hold"],
	"ult_hit_1": ["Strike1_OneHand_Right", "strike001"],
	"ult_hit_2": ["Strike2_TwoHand_Left", "strike002"],
	"ult_hit_3": ["Strike3_TwoHand_Overhead", "strike003"],
	"ult_hit_4": ["Strike1_OneHand_Right", "strike001"],
	"ult_hit_5": ["Strike2_TwoHand_Left", "strike002"],
	"ult_hit_6": ["Strike3_TwoHand_Overhead", "strike003"],
	"ult_hit_7": ["Strike3_Hold"],
}   # Gordafarid (spear fighter): model.glb + spear.glb
const GORD_H := 1.9                     # model is 1.9 m tall as exported
const ESF_SWORD_SCALE := 0.789      # sword 1.9 m raw -> 1.5 m (1.5 / 1.9)
# sword.glb (raw): blade points to -Y, the crossguard is at y ~ +0.5, the grip is centered at y ~ +0.75 (from the mesh profile)
const ESF_SWORD_GRIP_Y := 0.75
const ESF_LOOPS := ["idle", "walk", "run", "stun", "ult_channel"]
# Esfandiar's movement: faster than Rostam, and smaller limb swing while moving
const ESF_SPEED := 4.5
# limb swing measured from the idle pose: forward and backward limits in degrees
const ESF_ARM_FWD := 10.0
const ESF_ARM_BACK := 5.0
const ESF_LEG_FWD := 15.0
const ESF_LEG_BACK := 5.0
# which way each upper limb's positive rotation swings forward (measured from the glb skeleton, per clip)
const ESF_SWING_SIGN := {
	"run": {"LeftArm": 1.0, "RightArm": -1.0, "LeftUpLeg": -1.0, "RightUpLeg": 1.0},
	"walk": {"LeftArm": 1.0, "RightArm": -1.0, "LeftUpLeg": -1.0, "RightUpLeg": -1.0},
}
const ESF_START_BLEND := 0.2 # seconds: the walk/run clip starts from the idle pose and blends into its own motion
# Esfandiar's skill (the kamand key): Skill_03, a close sword strike
const ESF_SKILL_ANIM := 0.8
const ESF_SKILL_DMG := 120.0
const ESF_SKILL_R := 2.0
const ESF_SKILL_MANA := 60.0
const ESF_SKILL_CD := 8.0
# gurz is an empowered basic attack that costs mana; false = basic attacks are free (no mana)
const GZ_ON_BASIC := false
# game clip name -> candidate clip names (prepared names first, then the raw Meshy names)
const ESF_CLIPS := {
	"idle": ["Esfandiar_Idle_loop", "Idle"],
	"walk": ["Esfandiar_Walk_loop", "Walking"],
	"run": ["Esfandiar_Run_loop", "Run_03"],
	"run_fast": ["RunFast"],
	"dash": ["RunFast"],
	"attack": ["Esfandiar_Atk01", "Attack"],
	"attack_1": ["Esfandiar_Atk01", "Attack"],
	"attack_2": ["Esfandiar_Atk02", "Attack_mirror"],
	"attack_3": ["Esfandiar_Atk03", "Skill_03"],
	"hit": ["Esfandiar_Hit"],
	"stun": ["Esfandiar_Stun_loop"],
	"death": ["Esfandiar_Death", "Dead"],
	"ult_channel": ["Esfandiar_Ult_loop", "Ult_esfand", "Esf_khoon"],
}
const HERO_SPEED := 4.5  # measured from the reference video: about 1 hero height per second (2.3 m hero)
const AI_SPEED := 3.4     # scaled down with the hero so the opponent keeps the same speed ratio
const AI_PASSIVE := true   # true = the opponent stands still and does nothing (for testing abilities); false = normal AI
const HERO_TURN := 0.18
# movement feel (MOBA style): accelerate, slide to a stop, turn quickly
const ACCEL := 28.0       # m/s^2: top speed in about 0.08 s, like the reference (2 video frames)
const DECEL := 60.0       # m/s^2: full stop in about 0.04 s (1 video frame), no sliding
const TURN_SPEED := 20.0  # facing smoothing (higher = snappier turn)
const MOVE_EPS := 0.2     # below this speed the unit counts as standing still
# how long one-shot clips take on screen (seconds); the clip is sped up or slowed to match
const ATK_ANIM := 0.5    # basic attack (whole clip plays, slowed to this time)
const GZ_ANIM := 0.6      # gurz (empowered attack)
const HIT_FRAC := 0.40   # damage lands at this fraction of the attack clip (wind-up first, then the blow, then recovery)
const LUNGE_DIST := 0.12  # how far the attacker's model steps forward visually (was 0.35, too close to the target)
const HIT_ANIM := 0.3   # being hit
const KAM_ANIM := 0.7    # kamand
const TIR_ANIM := 0.5    # tir
const FACE_OFFSET := 0.0
const HERO_MAX_HP := 1500.0
const HERO_MAX_MANA := 400.0
const MANA_REGEN := 4.0
const BAYAN_ARMOR := 4.0           # Babr-e Bayan passive, level 1 (kit: 4 to 16)
const BAYAN_MR := 25.0             # magic resist, for the 15% weakness (used later)
const HERO_RESPAWN := 5.0
const GAME_TIME := 600.0

# basic attack and Gurz auto-cast (placeholder balance)
const ATK_RANGE := 2.6
const ATTACK_SEEK_RANGE := 999.0   # placeholder: the sight rule ("visible on the map") is defined later
const ATK_CD := 0.55     # time between basic attacks (was 1.0, too slow)
const ATK_COMBO_WINDOW := 2.0   # seconds without attacking before the combo resets
const ATK_DMG := 70.0
const GZ_BONUS := 30.0
const GZ_MANA := 20.0
const GZ_CLEAVE := 0.3
const GZ_CLEAVE_R := 2.0
const GZ_SLOW := 0.15
const GZ_SLOW_T := 1.0

# kamand
const KAM_CD := 16.0
const KAM_MANA := 90.0
const KAM_RANGE := 16.0
const KAM_SPEED := 22.0
const KAM_HIT_R := 1.2
const KAM_ROOT := 1.2
const MENU_RADIUS := 24.0       # right column: store, chat, ping; settings
const ROW_RADIUS := 34.0        # bottom row: recall, regen, execute
const KAM_STOP := 1.6

# kamand item (active): longer pull and root, own cooldown and mana (placeholder balance)
const ITEM_KAM_CD := 25.0
const ITEM_KAM_MANA := 80.0
const ITEM_KAM_PULL := 0.8
const ITEM_KAM_ROOT := 1.5
const ITEM_RADIUS := 34.0

# Bayan item (passive): extra armor and life regeneration (placeholder balance)
const ZARE_ARMOR := 30.0
const ZARE_REGEN := 3.0          # hp per second

# Rakab-e Rakhsh (boots): passive move speed and an active short dash (placeholder balance)
const BOOT_SPEED_BONUS := 0.15
const BOOT_DASH_CD := 12.0
const BOOT_DASH_DIST := 4.0
const BOOT_DASH_T := 0.2
const BOOT_RADIUS := 34.0

# Khod-e Bayi (helmet, passive): extra hp and resistance to control (placeholder balance)
const HELMET_HP := 300.0
const HELMET_CC_RESIST := 0.3    # control durations (silence, root, stun) reduced by 30%

# Gorz-e Gavsar (mace item, weapon): bonus damage, area damage and a chance to stun (placeholder balance)
const MACE_DMG := 20.0
const MACE_CLEAVE := 0.5         # share of the damage that reaches enemies near the target
const MACE_CLEAVE_R := 2.5
const MACE_CHANCE := 0.15        # chance per hit to stun
const MACE_STUN := 1.0

# Tir-e Gorz (active): single-target shot with flight time, high damage, long cooldown (placeholder balance)
const TIR_DMG := 250.0
const TIR_CD := 30.0
const TIR_MANA := 100.0
const TIR_RANGE := 16.0
const TIR_SPEED := 30.0
const TIR_HIT_R := 1.0
const TIR_RADIUS := 48.0

# haft-khan (index 0..2 = level 1..3)
const ULT_CDS := [80.0, 95.0, 110.0]
const ULT_MANAS := [150.0, 225.0, 300.0]
const ULT_DMGS := [60.0, 90.0, 120.0]
const ULT_RANGE := 12.0
const ULT_DASH := 0.25
const ULT_HITS := 7
const ULT_INTERVAL := 0.5
const RostamModel := preload("res://rostam_model.gd")
const POSE := preload("res://rostam_ult_pose.gd")
const ULT_COLS := [Color(0.95, 0.9, 0.7), Color(0.4, 0.6, 1.0), Color(1.0, 0.4, 0.2), Color(0.7, 0.4, 1.0), Color(0.4, 1.0, 0.5), Color(1.0, 0.3, 0.3), Color(1, 1, 1)]

# animation files: put them in assets/rostam/anim/<name>.fbx (see notes)
const ANIM_FILES := ["idle", "run", "attack", "attack_1", "attack_2", "attack_3", "kamand", "kamand_1", "kamand_2", "gurz_1", "gurz_2", "tir", "ult_dash", "ult_channel", "ult_hit_1", "ult_hit_2", "ult_hit_3", "ult_hit_4", "ult_hit_5", "ult_hit_6", "ult_hit_7", "hit"]
const ANIM_LOOPS := ["idle", "run", "ult_channel"]

# camera and HUD
const RECALL_TIME := 3.0      # seconds standing still to recall to base
const RECALL_CD := 30.0
const PING_TIME := 3.0        # how long a ping marks the enemy
const PING_CD := 2.0
const ZOOM_STEPS := [0.8, 1.0, 1.25]
const START_GOLD := 400.0
const MOHRE_MANA := 3.0          # extra mana per second
const SHAMSHIR_DMG := 60.0       # extra damage per basic attack
const KAMAND_CDR := 0.15         # cooldowns run 15% faster
const KHOON_LIFESTEAL := 0.15    # share of damage dealt that comes back as hp
# hero levels (like MLBB): max 15, the ultimate unlocks at level 4 and gets stronger at 8 and 13
const MAX_LEVEL := 15
const ULT_LEVEL := 4
const LVL_HP := 120.0            # max hp per level above 1
const LVL_ARMOR := 2.0           # armor per level above 1
const LVL_DMG := 6.0             # basic attack damage per level above 1
const XP_PER_SEC := 1.0          # passive experience
const KILL_XP := 350.0           # experience for a kill
const XP_BASE := 200.0           # experience to reach the next level: XP_BASE + XP_STEP * level
const XP_STEP := 60.0
const GOLD_PER_SEC := 1.5
const KILL_GOLD := 300.0
const ITEM_CAT := {
	"has_shamshir": "attack", "has_mace": "attack", "has_tir2": "attack", "has_tigh": "attack", "has_khoon": "attack",
	"has_boots": "utility", "has_mohre": "utility", "has_kamand": "utility", "has_zanjir": "utility",
}   # everything else is "defense"
const SHOP_RANGE := 9.0         # items can only be bought this close to your base
const QUEUE_ROSTAM := ["has_boots", "has_shamshir", "has_mace", "has_helmet", "has_zare", "has_kamand", "has_khoon"]
const QUEUE_ESF := ["has_separ", "has_zartosht", "has_zanjirp", "has_tigh", "has_ghalb", "has_koh", "has_jaushan"]
const QUEUE_GORD := ["has_tighah", "has_zarehp", "has_nizet", "has_dastane", "has_chakmeh", "has_ghalb", "has_separ"]

# Gordafarid (spec v2): yurish (middle), neyze (left), hamavard (right, from level 4); levels: lv_tir, lv_kam, lv_haft
const GORD_YURISH_DMG := [100.0, 140.0, 180.0]
const GORD_YURISH_CD := [11.0, 10.0, 9.0]
const GORD_YURISH_MANA := [55.0, 60.0, 65.0]
const GORD_YURISH_RANGE := 6.0
const GORD_NEYZE_DMG := [110.0, 150.0, 190.0]
const GORD_NEYZE_CD := [12.0, 11.0, 10.0]
const GORD_NEYZE_MANA := [60.0, 65.0, 70.0]
const GORD_NEYZE_RANGE := [14.0, 14.0, 14.0]
const GORD_HAMAVARD_DMG := [60.0, 90.0, 120.0, 150.0]   # total, over 4 hits
const GORD_HAMAVARD_CD := [90.0, 105.0, 120.0, 135.0]
const GORD_HAMAVARD_MANA := [150.0, 225.0, 300.0, 375.0]
const GORD_HAMAVARD_HIT_T := [0.5, 0.8, 1.1, 1.4]
const GORD_HAMAVARD_RANGE := 8.0
const GORD_DUEL_OFFSETS := [Vector3(0, 0, -0.7), Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7)]  # strike order: north, east, west, south
const GORD_HORSE_CD := 10.0
const GORD_MARK_T := 2.0          # neyze mark: abilities deal more to the marked hero
const GORD_MARK_BONUS := 0.10
const GORD_CLOAK_QUIET := 5.0     # seconds without dealing or taking damage before the cloak
const GORD_CLOAK_SPEED := 0.10
const GORD_CLOAK_LEN := 6.0       # placeholder (*): how long the cloak lasts; the amame adds 2 s
const GORD_CLOAK_HURT_RED := 0.05 # placeholder (*): incoming damage reduced while cloaked (does not break it)
const GORD_AMAME_EXTRA := 2.0
const GORD_TIGH_DMG := 30.0
const GORD_ZAREH_DMG := 25.0
const GORD_ZAREH_ARMOR := 20.0
const GORD_CHAKMEH_ARMOR := 5.0
const GORD_CHAKMEH_SPEED := 0.10
const GORD_NIZET_RANGE := 8.0
const GORD_NIZET_ATK_MULT := 0.85
const GORD_DASTANE_LIFE := 0.12
const GORD_ATK_HIT_T := 0.5
const GORD_FLIPBOOK := "res://fx/gord_fx/10_ice_spear_trail.jpg"   # spear trail sprite sheet, 4x4 frames
# the attack clips in the glb hold a second swing and a long idle tail; only the first swing is used
const GORD_ATK_LEN := {"attack_1": 1.0, "attack_2": 1.45, "attack_3": 1.35}
# ability points: spent in this order, each ability has a cap (level 1 is the start)
const ABILITY_ORDER := ["tir", "kam", "haft"]
const CAP_TIR := 3
const CAP_KAM := 3
const CAP_HAFT := 4              # rostam; esfandiar's haft has 3 levels
const KILL_POINTS := 3           # points for a hero kill (a level-up gives 1)
const TIGH_CD := 20.0           # gardoone-ye tigh-dar (active, item button)
const TIGH_MANA := 60.0
const TIGH_RANGE := 12.0
const TIGH_DMG := 120.0
const TIGH_R := 2.5
const TIGH_DELAY := 0.5
const TIGH_SLOW := 0.4
const TIGH_SLOW_T := 1.5
const ZANJIR_CUT := 4.0          # kamand cooldown cut per kill (zanjir-e kamand)
# rostam
const TIR_DMGS := [110.0, 150.0, 190.0]     # first head
const TIR_SECOND := 0.6                     # second head: 60% of the first, on the same target
const TIR_SECOND_DELAY := 0.25
const TIR_CDS := [12.0, 11.0, 10.0]
const TIR_MANAS := [70.0, 75.0, 80.0]
const KAM_RANGES := [16.0, 19.0, 22.0]
const KAM_ROOTS := [1.2, 1.6, 2.0]
const KAM_CDS := [16.0, 13.0, 10.0]
const KAM_MANAS := [90.0, 90.0, 90.0]
const HAFT_CDS := [80.0, 95.0, 110.0, 125.0]
const HAFT_MANAS := [150.0, 225.0, 300.0, 375.0]
const HAFT_DMGS := [60.0, 90.0, 120.0, 150.0]   # total damage of the 7 hits
# esfandiar
const ALMAS_DMGS := [120.0, 160.0, 200.0]       # tir almasi (kamand key)
const ALMAS_CDS := [14.0, 13.0, 12.0]
const ALMAS_MANAS := [60.0, 65.0, 70.0]
const ALMAS_STUN := 0.8
const GARD_DMGS := [100.0, 140.0, 180.0]        # gardoone (tir key)
const GARD_CDS := [12.0, 11.0, 10.0]
const GARD_MANAS := [60.0, 65.0, 70.0]
const GARD_RANGE := 10.0
const GARD_DELAY := 0.4
const GARD_W := 1.5
const GARD_SLOW := 0.4
const GARD_SLOW_T := 1.5
const ESF_HAFT_CDS := [90.0, 105.0, 120.0]
const ESF_HAFT_MANAS := [150.0, 225.0, 300.0]
const ESF_HAFT_DMGS := [60.0, 90.0, 120.0]
const ESF_HAFT_STUN := 1.5
const ESF_HAFT_INTERVAL := 0.6   # one strike every 0.6 s; the strike clip is squeezed to exactly this time
const ESF_PASSIVE_RED := 0.08    # passive: less incoming damage
const ESF_WEAK_BONUS := 0.25     # rostam's second head on esfandiar: full damage plus this
const ITEMS := [
	{"name": "Rakab-e Rakhsh", "name_fa": "رکاب رخش", "price": 500, "flag": "has_boots", "icon": "dash", "desc": "سرعت حرکت +15٪ و دش کوتاه", "hero": ""},
	{"name": "Mohre-ye Jadu", "name_fa": "مهره‌ی جادو", "price": 600, "flag": "has_mohre", "icon": "regen", "desc": "احیای ۳ مانا در ثانیه", "hero": ""},
	{"name": "Kolah-khud", "name_fa": "کلاه‌خود", "price": 700, "flag": "has_helmet", "icon": "item", "desc": "+300 جان و ۳۰٪ کاهش زمان کنترل", "hero": ""},
	{"name": "Shamshir-e Tiz", "name_fa": "شمشیر تیز", "price": 750, "flag": "has_shamshir", "icon": "attack", "desc": "+60 آسیب به هر حمله", "hero": ""},
	{"name": "Kamand-e Oolad", "name_fa": "کمند فولاد", "price": 800, "flag": "has_kamand", "icon": "skill", "desc": "۱۵٪ کاهش زمان کول‌داون مهارت‌ها", "hero": ""},
	{"name": "Gorz", "name_fa": "گرز", "price": 900, "flag": "has_mace", "icon": "attack", "desc": "آسیب بیشتر، ضربه‌ی دسته‌جمعی و شانس بیهوشی", "hero": ""},
	{"name": "Zare", "name_fa": "زره", "price": 1000, "flag": "has_zare", "icon": "regen", "desc": "زره +30 و احیای ۳ جان در ثانیه", "hero": ""},
	{"name": "Khoon-e Zendegi", "name_fa": "خون زندگی", "price": 1100, "flag": "has_khoon", "icon": "ult", "desc": "۱۵٪ آسیبی که می‌زنی به جانت برمی‌گردد", "hero": ""},
	{"name": "Babr-e Bayan", "name_fa": "ببر بیان", "price": 700, "flag": "has_babr", "icon": "regen", "desc": "زره +20 و بازیابی ۲ جان در ثانیه", "hero": "rostam"},
	{"name": "Tir-e Do-Sar", "name_fa": "تیر دو سر", "price": 900, "flag": "has_tir2", "icon": "tir", "desc": "آسیب تیر +20٪ و کول‌داون تیر ۱۰٪ کمتر", "hero": "rostam"},
	{"name": "Khod-e Babri", "name_fa": "خود ببری", "price": 600, "flag": "has_khodbabri", "icon": "item", "desc": "۱۵٪ کاهش زمان Stun و Silence", "hero": "rostam"},
	{"name": "Zanjir-e Kamand", "name_fa": "زنجیر کمند", "price": 650, "flag": "has_zanjir", "icon": "skill", "desc": "بعد از هر کشتن ۴ ثانیه کول‌داون کمند کم می‌شود", "hero": "rostam"},
	{"name": "Jaushan-e Zartoshti", "name_fa": "جوشن زرتشتی", "price": 800, "flag": "has_zartosht", "icon": "regen", "desc": "زره +35", "hero": "esfandiar"},
	{"name": "Zanjir-e Pulad", "name_fa": "زنجیر پولادین", "price": 650, "flag": "has_zanjirp", "icon": "item", "desc": "۴۰٪ کاهش زمان Stun و Silence", "hero": "esfandiar"},
	{"name": "Gardoone-ye Tigh-dar", "name_fa": "گردونه‌ی تیغ‌دار", "price": 900, "flag": "has_tigh", "icon": "attack", "desc": "دکمه‌ی آیتم: آسیب ناحیه‌ای و کندی روی هدف، هر ۲۰ ثانیه", "hero": "esfandiar"},
	{"name": "Separ-e Pulad", "name_fa": "سپر پولادین", "price": 900, "flag": "has_separ", "icon": "item", "desc": "+400 جان و +15 زره", "hero": ""},
	{"name": "Kohpeykar", "name_fa": "کوه‌پیکر", "price": 1200, "flag": "has_koh", "icon": "attack", "desc": "+600 جان", "hero": ""},
	{"name": "Ghalb-e Shir", "name_fa": "قلب شیر", "price": 800, "flag": "has_ghalb", "icon": "regen", "desc": "بازیابی ۴ جان در ثانیه", "hero": ""},
	{"name": "Jaushan-e Noghrei", "name_fa": "جوشن نقره‌ای", "price": 1000, "flag": "has_jaushan", "icon": "item", "desc": "۱۰٪ کاهش آسیب دریافتی", "hero": ""},
	{"name": "Negin-e Istadegi", "name_fa": "نگین ایستادگی", "price": 900, "flag": "has_negin", "icon": "skill", "desc": "۲۰٪ کاهش زمان کنترل", "hero": ""},
	{"name": "Zareh-ye Sangi", "name_fa": "زره سنگی", "price": 1100, "flag": "has_sangi", "icon": "regen", "desc": "+40 زره", "hero": ""},
	{"name": "Tigh-e Ahanin", "name_fa": "تیغ آهنین", "price": 1000, "flag": "has_tighah", "icon": "item", "desc": "+30 آسیب فیزیکی", "hero": "gordafarid"},
	{"name": "Neyze-ye Tizro", "name_fa": "نیزه‌ی تیزرو", "price": 1100, "flag": "has_nizet", "icon": "item", "desc": "۱۵٪ سرعت حمله و +۸ برد نیزه", "hero": "gordafarid"},
	{"name": "Dastane-ye Jangavar", "name_fa": "دستانه‌ی جنگاور", "price": 900, "flag": "has_dastane", "icon": "item", "desc": "۱۲٪ مکش جان", "hero": "gordafarid"},
	{"name": "Zare-ye Parkhash", "name_fa": "زرهی پرخاش", "price": 1200, "flag": "has_zarehp", "icon": "item", "desc": "+۲۵ آسیب فیزیکی و +۲۰ زره", "hero": "gordafarid"},
	{"name": "Chakme-ye Razm", "name_fa": "چکمه‌ی رزم", "price": 700, "flag": "has_chakmeh", "icon": "item", "desc": "۱۰٪ سرعت حرکت و +۵ زره", "hero": "gordafarid"},
	{"name": "Amame-ye Nashenas", "name_fa": "عمامه‌ی ناشناس", "price": 800, "flag": "has_amame", "icon": "item", "desc": "مدت نقاب +۲ ثانیه", "hero": "gordafarid"},
	{"name": "Sayeh-ye Pahlavan", "name_fa": "سایه‌ی پهلوان", "price": 1300, "flag": "has_sayeh", "icon": "ult", "desc": "+200 جان و ۲ جان در ثانیه", "hero": ""},
]
const ZOOM_NAMES := ["نزدیک", "معمولی", "دور"]
const EMOTES := ["سلام", "آفرین", "حواست باشه", "بجنگ!"]
const CAM_OFFSET := Vector3(0, 7.3, 6.1)  # MOBA camera like the reference video: ~50 degrees down, ~9.5 m from the hero (hero is ~18% of the screen height)
const JOY_RADIUS := 70.0
const JOY_MARGIN := Vector2(170, 170)
const ATK_RADIUS := 75.0
const KAM_RADIUS := 50.0
const ULT_RADIUS := 50.0

var P: Dictionary        # player's Rostam
var E: Dictionary        # opponent's Rostam (AI)
var cam: Camera3D
var _shake_t := 0.0      # seconds of camera shake left
var _shake_amp := 0.0    # strength in metres (screen offset of the camera)
var hud_ctrl: Control
var joy_idx := -1
var joy_vec := Vector2.ZERO
var atk_idx := -1
var atk_held := false
var game_t := 0.0
var game_over := false
var glitch_mat: ShaderMaterial
var glitch_tw: Tween
var sun_light: DirectionalLight3D
var cam_zoom := 1.0
var zoom_idx := 1
var show_dmg := true
var panel: CanvasLayer = null
var net: Node = null               # online sync (net_sync.gd); null in AI matches
var panel_box: Control = null
var recall_t := 0.0
var recall_cd := 0.0
var ping_t := 0.0
var ping_cd := 0.0
var ping_tick := 0.0
var ping_pos := Vector3.ZERO
var emote_label: Label3D = null
var emote_t := 0.0


var client_mode := false          # a player's device: renders the server's state, sends inputs and commands
var link: Node = null             # the network link (game_link.gd), server or client
var _client_input_t := 0.0
var _snap_t := 0.0
var srv_seq := [0, 0]              # per hero: the last input number the server applied
var srv_hold := [false, false]    # per hero: attack held (sent every tick by its player)
var srv_cmds := [[], []]          # per hero: one-shot commands waiting for the next tick
var server_mode := false          # the dedicated server: both heroes are driven by client commands, no AI, no HUD
var srv_dir := [Vector2.ZERO, Vector2.ZERO]   # per hero (0 = P, 1 = E): the move direction sent by its player
var srv_atk := [false, false]                 # per hero: a basic attack was requested this tick


func _ready():
	server_mode = Engine.has_meta("headless_server")
	client_mode = Engine.has_meta("game_client")
	if Engine.has_meta("game_link"):
		link = Engine.get_meta("game_link")
	view_on = not server_mode   # the dedicated server runs the simulation without any visuals
	if server_mode and link != null:
		link.input_in.connect(srv_input)
		link.cmd_in.connect(func(side: int, name: String): srv_cmds[side].append(name))
	_build_environment()
	_build_ground()
	_build_wall()
	_build_flags()
	P = _make_unit(0, true, SPAWN_P, C_PLAYER)
	E = _make_unit(1, false, SPAWN_E, C_ENEMY)
	_face_now(P, SPAWN_E)
	_face_now(E, SPAWN_P)
	_connect_anims(P)
	_connect_anims(E)
	_build_rings(P)
	_build_rings(E)
	_build_camera()
	_build_hud()
	_build_back_button()
	_build_glitch()
	_build_warmup()


# ---------- warm-up (loading screen before the first frame of play) ----------
const WARM_FRAMES := 60
var _hitstop := 0.0   # seconds the game is frozen on the impact of Rostam's third strike
var _warm_frames := 0
var _warm_nodes: Array = []
var _warm_layer: CanvasLayer = null


func _build_warmup() -> void:
	var root3 := Node3D.new()
	root3.position = Vector3(0, 0, 0)
	add_child(root3)
	for dir in [HERO_DIR, ESF_DIR, GORD_DIR]:
		var m: Node3D = _load_hero_model(dir)
		if m == null:
			continue
		root3.add_child(m)
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.get_animation_list().size() > 0:
			ap.play(ap.get_animation_list()[0])
	_vfx_burst(Vector3.ZERO, Color(1.0, 0.85, 0.4), 8, 1.5)
	_vfx_ring(Vector3.ZERO, Color(0.6, 0.85, 1.0), 1.2, 0.25)
	# every hero's effect textures (both players' heroes can appear on either screen): load them now, not on first use
	for pair in [[ROSTAM_SHEET_DIR, ROSTAM_SHEET], [ESF_SHEET_DIR, ESF_SHEET], [GORD_SHEET_DIR, GORD_SHEET]]:
		for k in pair[1]:
			var fp: String = String(pair[0]) + String(pair[1][k])
			if ResourceLoader.exists(fp):
				load(fp)
	for fp2 in ["res://assets/fx/gord_spear_flipbook.png"]:
		if ResourceLoader.exists(fp2):
			load(fp2)
	_warm_nodes.append(root3)
	_warm_layer = CanvasLayer.new()
	_warm_layer.layer = 100
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warm_layer.add_child(bg)
	var lbl := Label.new()
	lbl.text = "در حال آماده‌سازی..."
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	_warm_layer.add_child(lbl)
	add_child(_warm_layer)
	_warm_frames = WARM_FRAMES


func _end_warmup() -> void:
	for n in _warm_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_warm_nodes.clear()
	if _warm_layer != null and is_instance_valid(_warm_layer):
		_warm_layer.queue_free()
	_warm_layer = null


# ---------- units ----------

func _make_unit(id: int, is_player: bool, spawn: Vector3, col: Color) -> Dictionary:
	var node := Node3D.new()
	node.position = spawn
	add_child(node)
	var visual := Node3D.new()
	node.add_child(visual)
	var is_esf := _is_esf(is_player)
	var is_gord := _is_gord(is_player)
	var model: Node3D = _load_hero_model(GORD_DIR) if is_gord else (_load_hero_model(ESF_DIR) if is_esf else _load_rostam_model())
	if model != null:
		visual.add_child(model)
		_fit_model(model, node, GORD_H if is_gord else (ESF_H if is_esf else HERO_H))
		if is_esf:
			_attach_esf_weapons(model)
		elif is_gord:
			_attach_gord_spear(model)
		else:
			_attach_rostam_mace(model)
	else:
		visual.add_child(RostamModel.build(col))

	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.95, 0.88, 0.6)
	var im := ImmediateMesh.new()
	var rope := MeshInstance3D.new()
	rope.mesh = im
	rope.material_override = m
	rope.visible = false
	add_child(rope)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.25
	sph.height = 0.5
	head.mesh = sph
	head.material_override = m
	head.visible = false
	add_child(head)

	return {
		"id": id, "is_player": is_player, "node": node, "visual": visual,
		"rope": rope, "im": im, "head": head, "spawn": spawn, "col": col,
		"hp": HERO_MAX_HP, "max_hp": HERO_MAX_HP, "mana": HERO_MAX_MANA,
		"armor": BAYAN_ARMOR, "mr": BAYAN_MR, "has_zare": false, "has_boots": false, "has_helmet": false, "has_mace": false, "has_mohre": false, "has_shamshir": false, "has_kamand": false, "has_khoon": false, "has_babr": false, "has_tir2": false, "has_khodbabri": false, "has_zanjir": false, "has_zartosht": false, "has_zanjirp": false, "has_tigh": false, "has_separ": false, "has_koh": false, "has_ghalb": false, "has_jaushan": false, "has_negin": false, "has_sangi": false, "has_sayeh": false, "has_tighah": false, "has_nizet": false, "has_dastane": false, "has_zarehp": false, "has_chakmeh": false, "has_amame": false, "duel_lock": false, "cloak": false, "cloak_fx": null, "cloak_t": 0.0, "quiet_t": 0.0, "mark": 0.0, "lv_tir": 1, "lv_kam": 1, "lv_haft": 1, "cc_red": 0.0, "dmg_red": (ESF_PASSIVE_RED if is_esf else 0.0), "tigh_next": 0.0, "gold": START_GOLD, "xp": 0.0, "stun": 0.0, "tir_cd": 0.0, "tir": null, "dash_cd": 0.0, "dash_t": 0.0,
		"alive": true, "respawn": 0.0, "kills": 0, "lvl": 1,
		"atk_cd": 0.0, "kam_cd": 0.0, "ult_cd": 0.0,
		"root": 0.0, "silence": 0.0, "slow": 0.0, "slow_amt": 0.0,
		"kam": null, "ult": null,
		"pos": spawn, "yaw": 0.0, "slide": null, "vel": Vector2.ZERO, "moved": false, "busy": false, "anim": (_setup_gord_anims(model) if is_gord else (_setup_esf_anims(model) if is_esf else _setup_rostam_anims(model))), "esf": is_esf, "gord": is_gord, "speed": (ESF_SPEED if is_esf else HERO_SPEED), "rings": {},
		"combo": 0, "combo_t": 0.0, "hold_t": 0.0, "item_cd": 0.0, "busy_t": 0.0,
	}


# which hero a side plays: the player's pick from the select screen; the AI gets the other one
# the AI plays Esfandiar against Rostam; against Gordafarid or Esfandiar it plays Rostam
func _is_esf(is_player: bool) -> bool:
	if not is_player and Engine.has_meta("net_role"):
		return String(Engine.get_meta("net_remote_hero", "")) == "esfandiar"
	var pick := String(Engine.get_meta("player_hero", "rostam"))
	return (pick == "esfandiar") if is_player else (pick == "rostam")


func _is_gord(is_player: bool) -> bool:
	if not is_player and Engine.has_meta("net_role"):
		return String(Engine.get_meta("net_remote_hero", "")) == "gordafarid"
	var pick := String(Engine.get_meta("player_hero", "rostam"))
	return is_player and pick == "gordafarid"


func _other(u: Dictionary) -> Dictionary:
	return E if u.id == 0 else P


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# distance between two heroes' edges
func _gap(a: Dictionary, b: Dictionary) -> float:
	return _flat(a.pos, b.pos) - 2.0 * HERO_R


func _can_move(u: Dictionary) -> bool:
	# an attack or skill animation plays out in place: no moving until it ends
	return u.alive and not game_over and u.ult == null and u.root <= 0.0 and u.dash_t <= 0.0 and u.stun <= 0.0 and not u.busy and u.get("hold_t", 0.0) <= 0.0


func _can_cast(u: Dictionary) -> bool:
	return u.alive and not game_over and u.ult == null and u.silence <= 0.0 and u.stun <= 0.0


func _can_attack(u: Dictionary) -> bool:
	return u.alive and not game_over and u.ult == null and u.atk_cd <= 0.0 and u.stun <= 0.0


func _kam_ready(u: Dictionary) -> bool:
	if u.get("gord", false):
		return _gord_ready(u, "neyze")
	var free: bool = (u.tir == null) if u.esf else (u.kam == null)
	return _can_cast(u) and free and u.kam_cd <= 0.0 and u.mana >= _kam_stats(u).mana


func _ult_ready(u: Dictionary) -> bool:
	if u.get("gord", false):
		return _gord_ready(u, "hamavard")
	return u.lvl >= ULT_LEVEL and _can_cast(u) and u.ult_cd <= 0.0 and u.mana >= _haft_stats(u).mana


# nearest enemy hero within range r (edge to edge), or null
# direction to the nearest enemy hero the player can see (ATTACK_SEEK_RANGE), zero if none
func _seek_dir(u: Dictionary) -> Vector2:
	var o := _other(u)
	if not o.alive or _flat(u.pos, o.pos) > ATTACK_SEEK_RANGE:
		return Vector2.ZERO
	var to: Vector3 = o.pos - u.pos
	return Vector2(to.x, to.z).normalized()


func _in_range(u: Dictionary, r: float):
	var o := _other(u)
	if o.alive and _gap(u, o) <= r:
		return o
	return null


func _face(u: Dictionary, p: Vector3):
	var to: Vector3 = p - u.pos
	u.yaw = atan2(to.x, to.z) + FACE_OFFSET


func _face_now(u: Dictionary, p: Vector3):
	_face(u, p)


func _lunge(u: Dictionary):
	var tw := create_tween()
	tw.tween_property(u.visual, "position", Vector3(0, 0, LUNGE_DIST), 0.1)
	tw.tween_property(u.visual, "position", Vector3.ZERO, 0.15)


func _top_speed(u: Dictionary, speed: float) -> float:
	var sp := speed
	if u.has_boots:
		sp *= 1.0 + BOOT_SPEED_BONUS
	if u.slow > 0.0:
		sp *= (1.0 - u.slow_amt)
	if u.get("has_chakmeh", false):
		sp *= 1.0 + GORD_CHAKMEH_SPEED
	if u.get("cloak", false):
		sp *= 1.0 + GORD_CLOAK_SPEED
	return sp


# one frame of movement: accelerate toward the input, slide to a stop when released,
# turn toward the travel direction, and stay inside the arena (sliding along the edge)
func _move_unit(u: Dictionary, d: Vector2, delta: float, speed: float):
	var target := d * _top_speed(u, speed)
	var rate := ACCEL if d.length() > 0.01 else DECEL
	u.vel = u.vel.move_toward(target, rate * delta)
	var spd: float = u.vel.length()
	u.moved = spd > MOVE_EPS
	if spd > 0.3:
		var want := atan2(u.vel.x, u.vel.y) + FACE_OFFSET
		u.yaw = lerp_angle(u.yaw, want, 1.0 - exp(-delta * TURN_SPEED))
	u.pos += Vector3(u.vel.x * delta, 0, 0)
	u.pos += Vector3(0, 0, u.vel.y * delta)
	var lim := ARENA_R - HERO_R
	var flat := Vector2(u.pos.x, u.pos.z)
	if flat.length() > lim:
		var n := flat.normalized()
		flat = n * lim
		var out: float = u.vel.dot(n)
		if out > 0.0:
			u.vel -= n * out   # cancel only the outward part, so the unit slides along the wall
		u.pos = Vector3(flat.x, u.pos.y, u.pos.z)
		u.pos = Vector3(u.pos.x, u.pos.y, flat.y)


# heroes push each other apart instead of overlapping
func _separate_heroes(delta: float):
	if not (P.alive and E.alive):
		return
	if P.get("duel_lock", false) or E.get("duel_lock", false):
		return   # the four-strike ultimate holds the exact spots around the target
	var a: Vector3 = P.pos
	var b: Vector3 = E.pos
	var off := Vector2(a.x - b.x, a.z - b.z)
	var dist := off.length()
	var min_d := 2.0 * HERO_R
	if dist >= min_d or dist < 0.0001:
		return
	# soft push: a fraction of the overlap each frame, so heroes ease apart instead of snapping
	var push := off / dist * (min_d - dist) * 0.5 * clampf(delta * 12.0, 0.0, 1.0)
	P.pos += Vector3(push.x, 0, 0)
	P.pos += Vector3(0, 0, push.y)
	E.pos -= Vector3(push.x, 0, 0)
	E.pos -= Vector3(0, 0, push.y)


# ---------- damage and death ----------

func _deal(src: Dictionary, dst: Dictionary, raw: float, pure := false) -> float:
	if not dst.alive:
		return 0.0
	# online: the remote hero's hp is owned by the other player; send the hit and show it here
	if net != null and dst.get("remote", false) and not src.get("remote", false):
		return _net_hit_out(src, dst, raw, pure)
	if src.get("gord", false):
		_gord_act(src)   # dealing damage breaks the cloak and resets its timer
	if dst.get("gord", false):
		dst.quiet_t = 0.0   # taking damage restarts the quiet timer; it does not break the cloak
		if dst.cloak:
			raw *= 1.0 - GORD_CLOAK_HURT_RED
	var dmg: float = raw if pure else raw * 100.0 / (100.0 + float(dst.armor)) * (1.0 - float(dst.dmg_red))   # armor, then damage reduction
	var applied := minf(dmg, dst.hp)
	dst.hp -= dmg
	if src.get("has_khoon", false) and src.alive:
		src.hp = minf(src.max_hp, src.hp + applied * KHOON_LIFESTEAL)
	if src.get("has_dastane", false) and src.alive:
		src.hp = minf(src.max_hp, src.hp + applied * GORD_DASTANE_LIFE)
	_view_hit(dst, src, dmg, true)
	if dst.hp <= 0.0:
		_kill(dst, src)
	return applied


# ---------- crowd control (stun, root, silence, slow, mark) ----------
# applied here, and on the owner's screen when the target is the other player's hero
# (the owner applies its own resistance, so the raw duration is sent)
func _cc_apply(t: Dictionary, field: String, dur: float, amt: float = 0.0, reduce: bool = true) -> void:
	_cc_local(t, field, dur, amt, reduce)
	if net != null and t.get("remote", false):
		_net_send("cc", {"f": field, "d": dur, "a": amt, "r": reduce})


func _cc_local(t: Dictionary, field: String, dur: float, amt: float, reduce: bool) -> void:
	match field:
		"slow":
			t.slow = maxf(t.slow, dur)
			t.slow_amt = amt
		"mark":
			t.mark = dur
		_:
			var v: float = _cc(t, dur) if reduce else dur
			if field == "root":
				t.root = v if reduce else maxf(t.root, v)
			else:
				t[field] = maxf(t[field], v)


# an ult that is cut short (the mace stun); the owner of a remote hero cancels its own ult too
func _cancel_ult(t: Dictionary) -> void:
	if t.ult == null:
		return
	t.ult = null
	if net != null and t.get("remote", false):
		_net_send("ult_cancel", {})


# ---------- view layer: every visual goes through these; the headless server turns them off (view_on = false) ----------
var view_on := true


func _vsheet(key: String, pos: Vector3, size: float, dur: float, parent: Node3D = null, loops := false) -> MeshInstance3D:
	if not view_on:
		return null
	return _sheet(key, pos, size, dur, parent, loops)


func _vfx_burst(pos: Vector3, col: Color, amount: int, spread: float) -> void:
	if view_on:
		_fx_burst(pos, col, amount, spread)


func _vfx_ring(pos: Vector3, col: Color, r_end: float, dur: float) -> void:
	if view_on:
		_fx_ring(pos, col, r_end, dur)


func _vfx_flipbook(path: String, a: Vector3, b: Vector3, size: float, dur: float, tint: Color) -> void:
	if view_on:
		_fx_flipbook(path, a, b, size, dur, tint)


func _vfx_slash(pos: Vector3, dir: Vector3, col: Color) -> void:
	if view_on:
		_fx_slash(pos, dir, col)


func _vfx_line(a: Vector3, b: Vector3, col: Color, width: float, dur: float) -> void:
	if view_on:
		_fx_line(a, b, col, width, dur)


func _vfx_polyline(pts: Array, col: Color, width: float, dur: float) -> void:
	if view_on:
		_fx_polyline(pts, col, width, dur)


func _vfx_dust_path(from: Vector3, to: Vector3, col: Color, dur: float) -> void:
	if view_on:
		_fx_dust_path(from, to, col, dur)


func _vfx_cloak_mist(parent: Node3D) -> Node3D:
	if not view_on:
		return null
	return _fx_cloak_mist(parent)


func _vfx_mark_ring(parent: Node3D, col: Color, radius: float, hold: float) -> void:
	if view_on:
		_fx_mark_ring(parent, col, radius, hold)


func _vgord_arc_fx(u: Dictionary, t: Dictionary, reach: float, col: Color) -> void:
	if view_on:
		_gord_arc_fx(u, t, reach, col)


func _vglitch(amount: float) -> void:
	if view_on:
		_glitch(amount)


func _vshake(amp: float, dur: float) -> void:
	if view_on:
		_shake(amp, dur)


func _vdmg_num(pos: Vector3, amount: float, col := Color(1, 0.95, 0.5)) -> void:
	if view_on:
		_dmg_num(pos, amount, col)


func _vlunge(u: Dictionary) -> void:
	if view_on:
		_lunge(u)


func _vhit_react(dst: Dictionary, src: Dictionary) -> void:
	if view_on:
		_hit_react(dst, src)


func _vlevel_fx(u: Dictionary) -> void:
	if view_on:
		_level_fx(u)


func _vgpu_spear_trail(from: Vector3, to: Vector3, col: Color, dur: float) -> void:
	if view_on:
		_gpu_spear_trail(from, to, col, dur)


func _vgpu_wave(pos: Vector3, col: Color, amount: int, speed: float) -> void:
	if view_on:
		_gpu_wave(pos, col, amount, speed)


func _vstun_fx(u: Dictionary, _delta: float) -> void:
	if view_on:
		_stun_fx(u, _delta)


# ---------- view: small shows and hides used by the simulation ----------

func _view_free_cloak(u: Dictionary) -> void:
	if u.get("cloak_fx") != null and is_instance_valid(u.cloak_fx):
		u.cloak_fx.queue_free()


func _view_show(u: Dictionary) -> void:
	u.node.visible = true


# ---------- view: abilities (the simulation above only changes state) ----------

func _view_rope(u: Dictionary, on: bool) -> void:
	u.rope.visible = on
	u.head.visible = on


func _view_head(u: Dictionary, on: bool) -> void:
	u.head.visible = on


func _view_kam_cast(u: Dictionary) -> void:
	_vsheet("kamand_cast", u.pos + Vector3(0, 1.0, 0), 2.6, 0.6)


func _view_kam_frame(u: Dictionary, head: Vector3) -> void:
	u.head.position = head
	var hero_c: Vector3 = u.pos + Vector3(0, 1.0, 0)
	u.im.clear_surfaces()
	u.im.surface_begin(Mesh.PRIMITIVE_LINES)
	u.im.surface_add_vertex(hero_c)
	u.im.surface_add_vertex(head)
	u.im.surface_end()


func _view_pull(o: Dictionary) -> void:
	_vsheet("kamand_pull", o.pos + Vector3(0, 1.0, 0), 2.6, 0.5)


func _view_ring(pos: Vector3, col: Color, size: float, dur: float) -> void:
	_vfx_ring(pos, col, size, dur)


func _view_shot_start(kind: String, start: Vector3, aim: Vector3) -> void:
	var dur: float = maxf(0.05, _flat(start, aim) / TIR_SPEED)
	if kind == "almas":
		_vfx_flipbook(ESF_SHEET_DIR + ESF_SHEET["almas_trail"], start, aim, 3.0, dur, Color(1, 1, 1))
	else:
		_vfx_flipbook(ROSTAM_SHEET_DIR + ROSTAM_SHEET["tir_trail"], start, aim, 3.0, dur, Color(1, 1, 1))


func _view_shot_frame(u: Dictionary, pos: Vector3, flying: bool) -> void:
	if u.kam == null:
		u.head.position = pos
	_tir_trail(u, pos, flying)


func _view_shot_impact(o: Dictionary, kind: String) -> void:
	if kind == "almas":
		_vsheet("almas_impact", o.pos + Vector3(0, 1.0, 0), 2.8, 0.5)
	else:
		_vsheet("tir_impact", o.pos + Vector3(0, 1.0, 0), 2.8, 0.5)
	_vglitch(0.6)


func _view_dash_trail(u: Dictionary, start: Vector3, dest: Vector3) -> void:
	var lift := Vector3(0, 0.4, 0)
	if u.esf:
		_vfx_flipbook(ESF_SHEET_DIR + ESF_SHEET["dash"], start + lift, dest + lift, 3.2, 0.5, Color(1, 1, 1))
	else:
		_vfx_flipbook(ROSTAM_SHEET_DIR + ROSTAM_SHEET["rakhsh_dash"], start + lift, dest + lift, 3.2, 0.5, Color(1, 1, 1))


# the ult's start: the burst, the ring, the code pose of Rostam (the clip player stops so it does not fight it)
func _view_ult_start(u: Dictionary) -> void:
	if not u.get("esf", false):
		u["pose_keys"] = POSE.build()   # the ult's pose is driven in code, see rostam_ult_pose.gd
		u["pose_t"] = 0.0
		if u.anim != null:
			u.anim.stop()
	_vfx_burst(u.pos + Vector3(0, 0.1, 0), Color(0.6, 0.45, 0.3), 16, 3.0)
	_vfx_ring(u.pos, Color(1.0, 0.6, 0.2), 1.5, 0.3)


func _view_ult_hit(u: Dictionary, t: Dictionary, k: int) -> void:
	var last: bool = k == ULT_HITS - 1
	if u.esf:
		if last:
			_vsheet("ult_final", t.pos + Vector3(0, 0.2, 0), 4.4, 0.8)
		else:
			_vsheet("ult_hit", t.pos + Vector3(0, 1.0, 0), 3.0, 0.35)
	else:
		if last:
			_vsheet("haft_final", t.pos + Vector3(0, 0.2, 0), 4.4, 0.8)
		else:
			_vsheet("haft_hit", t.pos + Vector3(0, 1.0, 0), 3.0, 0.35)
	_vglitch(0.8 if last else 0.35)


# ---------- view: everything a hit or a death shows (the simulation above only changes state) ----------

func _view_hit(dst: Dictionary, src: Dictionary, dmg: float, show_number: bool) -> void:
	_vfx_burst(dst.pos + Vector3(0, 1.2, 0), Color(1, 0.9, 0.5), 8, 2.0)
	if dst.ult == null:
		_anim_play(dst, "hit", true, HIT_ANIM)
	_vhit_react(dst, src)
	if show_number:
		_vdmg_num(dst.pos + Vector3(0, 2.2, 0), dmg, Color(1, 0.95, 0.5) if src.is_player else Color(1, 0.5, 0.4))


func _view_kill(dst: Dictionary) -> void:
	# fall backwards onto the floor (rotation around the feet, no sinking), then hide
	if dst.get("death_tw") != null and dst.death_tw.is_valid():
		dst.death_tw.kill()
	var dtw := create_tween()
	dst.death_tw = dtw
	dtw.tween_property(dst.node, "rotation:x", -PI * 0.5, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dtw.tween_callback(func(): dst.node.visible = false)
	dst.rope.visible = false
	dst.head.visible = false
	_vfx_burst(dst.pos + Vector3(0, 1.0, 0), Color(0.3, 0.25, 0.2), 24, 4.0)
	_vfx_ring(dst.pos, Color(1.0, 0.3, 0.3), 2.0, 0.5)
	_hide_rings(dst)


# hit reaction: short push away from the attacker and a red flash on the model
func _hit_react(dst: Dictionary, src: Dictionary):
	if not dst.alive or dst.node == null:
		return
	var away: Vector3 = dst.pos - src.pos
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3(0, 0, 1)
	var push := away.normalized() * 0.3
	if dst.has("hit_tw") and dst.hit_tw != null and dst.hit_tw.is_valid():
		dst.hit_tw.kill()
	dst.hit_tw = create_tween()
	dst.hit_tw.tween_property(dst.visual, "position", push, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	dst.hit_tw.tween_property(dst.visual, "position", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.2, 0.2, 0.45)
	var meshes: Array = dst.visual.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		mi.material_overlay = mat
	get_tree().create_timer(0.12).timeout.connect(func():
		for mi in meshes:
			if is_instance_valid(mi):
				mi.material_overlay = null
	)


func _kill(dst: Dictionary, src: Dictionary):
	dst.hp = 0.0
	dst.alive = false
	if dst.get("gord", false):
		dst.cloak = false
		dst.cloak_t = 0.0
		if dst.get("cloak_fx", null) != null and is_instance_valid(dst.cloak_fx):
			_view_free_cloak(dst)
		dst.cloak_fx = null
	dst.respawn = HERO_RESPAWN
	dst.busy = false
	dst.kam = null
	dst.ult = null
	dst.tir = null
	src.kills += 1
	src.gold += KILL_GOLD
	_gain_xp(src, KILL_XP)
	_award_points(src, KILL_POINTS)
	if src.has_zanjir:
		src.kam_cd = maxf(0.0, src.kam_cd - ZANJIR_CUT)
	_view_kill(dst)


func _respawn(u: Dictionary):
	u.alive = true
	u.hp = u.max_hp
	u.mana = HERO_MAX_MANA
	if u.get("death_tw") != null and u.death_tw.is_valid():
		u.death_tw.kill()
	u.node.rotation.x = 0.0
	u.pos = u.spawn
	_view_show(u)
	_vfx_ring(u.spawn, Color(1.0, 0.9, 0.5), 2.0, 0.5)
	_vfx_burst(u.spawn + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.5), 14, 2.0)
	u.atk_cd = 0.0
	u.kam_cd = 0.0
	u.ult_cd = 0.0
	u.root = 0.0
	u.silence = 0.0
	u.slow = 0.0
	_face_now(u, _other(u).pos)


# control duration after the helmet's resistance
func _cc(t: Dictionary, d: float) -> float:
	return d * (1.0 - float(t.cc_red))


func _apply_silence(t: Dictionary, dur: float):
	_cc_apply(t, "silence", dur)
	if t.ult != null:
		t.ult = null          # silence cancels the channel


# damage enemies near a point, except the primary target
func _area(u: Dictionary, center: Dictionary, r: float, primary: Dictionary, dmg: float):
	for o in [P, E]:
		if o.id != u.id and o.id != primary.id and o.alive and _flat(o.pos, center.pos) < r:
			_deal(u, o, dmg)


# ---------- basic attack ----------

func _try_attack(u: Dictionary):
	if client_mode and u.is_player:
		_cmd("atk")
		return
	if not _can_attack(u):
		return
	var t = _in_range(u, ATK_RANGE)
	if t == null:
		return
	u.atk_cd = ATK_CD * (GORD_NIZET_ATK_MULT if u.get("has_nizet", false) else 1.0)
	_face(u, t.pos)
	var gurz: bool = GZ_ON_BASIC and u.mana >= GZ_MANA and not u.get("esf", false) and not u.get("gord", false)
	var combo_name: String = "attack_%d" % (int(u.combo) % 3 + 1)
	var third: bool = not u.get("esf", false) and not u.get("gord", false) and int(u.combo) % 3 == 2
	u.combo += 1
	u.combo_t = ATK_COMBO_WINDOW
	var played: bool = gurz and _anim_pick(u, ["gurz_1", "gurz_2"], true, GZ_ANIM)
	var adur: float = 0.0 if u.get("gord", false) else ATK_ANIM   # gordafarid's attack clips play at their own speed
	if not played and not _anim_play(u, combo_name, true, adur) and not _anim_play(u, "attack", true, adur):
		_vlunge(u)
	else:
		_vlunge(u)
	_net_send("atk", {"n": combo_name, "gz": played, "dur": (GZ_ANIM if played else adur)})
	if gurz:
		u.mana -= GZ_MANA
	var hit_dt: float = (GZ_ANIM if played else ATK_ANIM) * HIT_FRAC
	if u.get("gord", false) and not played:
		hit_dt = GORD_ATK_HIT_T   # the blow lands about half a second into her attack clip
	get_tree().create_timer(hit_dt).timeout.connect(_land_attack.bind(u, t, gurz))
	if third and not gurz:
		get_tree().create_timer(hit_dt).timeout.connect(_rostam_triple_done.bind(u, t))


# the full triple strike: a 0.3 s hit-stop and the target pushed back half a step
# it does not happen if the combo was broken (stun, target out of reach, combo timed out)
func _rostam_triple_done(u: Dictionary, t: Dictionary) -> void:
	if not is_inside_tree() or not u.alive or not t.alive or u.stun > 0.0 or u.combo_t <= 0.0:
		return
	if _in_range(u, ATK_RANGE + 0.5) == null:
		return
	var dir: Vector3 = t.pos - u.pos
	dir.y = 0.0
	if dir.length() > 0.01:
		dir = dir.normalized()
		var lim := ARENA_R - HERO_R
		var dest: Vector3 = t.pos + dir * 0.5
		var flat := Vector2(dest.x, dest.z)
		if flat.length() > lim:
			flat = flat.normalized() * lim
			dest = Vector3(flat.x, dest.y, flat.y)
		_slide(t, dest, 0.12)
	u.hold_t = 1.0   # Strike3_Hold: one second, no movement
	_hitstop = 0.3
	_vshake(0.3, 0.3)


# the blow itself, called when the weapon reaches the target (a stun in between cancels it)
func _land_attack(u: Dictionary, t: Dictionary, gurz: bool):
	if u.get("gord", false) and t.alive:
		_sheet_net("gord_basic", (u.pos + t.pos) * 0.5 + Vector3(0, 1.0, 0), 2.2, 0.3)   # gordafarid's basic slash
	if not is_inside_tree() or not u.alive or not t.alive or u.stun > 0.0:
		return
	var dmg := ATK_DMG
	if gurz:
		dmg += GZ_BONUS
		_sheet_net("gurz_smash", t.pos + Vector3(0, 0.1, 0), 3.0, 0.4)
	if u.has_mace:
		dmg += MACE_DMG
	if u.has_shamshir:
		dmg += SHAMSHIR_DMG
	if u.get("has_tighah", false):
		dmg += GORD_TIGH_DMG
	if u.get("has_zarehp", false):
		dmg += GORD_ZAREH_DMG
	dmg += (u.lvl - 1) * LVL_DMG
	if u.esf:
		_sheet_net("basic", (u.pos + t.pos) * 0.5 + Vector3(0, 1.0, 0), 2.6, 0.3)
	else:
		_sheet_net("basic_mace", (u.pos + t.pos) * 0.5 + Vector3(0, 1.0, 0), 2.6, 0.3)
	_deal(u, t, dmg)
	if u.has_mace:
		_sheet_net("mace_cleave", t.pos + Vector3(0, 0.1, 0), 4.0, 0.5)
		_area(u, t, MACE_CLEAVE_R, t, dmg * MACE_CLEAVE)
		if t.alive and randf() < MACE_CHANCE:
			_cc_apply(t, "stun", MACE_STUN)
			_cancel_ult(t)
			_vfx_burst(t.pos + Vector3(0, 2.0, 0), Color(1, 0.9, 0.3), 12, 2.0)
	if gurz and t.alive:
		_cc_apply(t, "slow", GZ_SLOW_T, GZ_SLOW, false)


# ---------- Esfandiar's skill (Skill_03) ----------







# ---------- kamand ----------

func _cast_kam(u: Dictionary):
	if client_mode and u.is_player:
		_cmd("kam")
		return
	if u.get("gord", false):
		_gord_neyze(u)
		return
	if u.esf:
		_cast_shot(u, "almas")   # esfandiar: tir almasi on the kamand key
		return
	if not _kam_ready(u):
		return
	var kst := _kam_stats(u)
	var t = _in_range(u, kst.range)
	if t == null:
		return
	u.mana -= kst.mana
	u.kam_cd = kst.cd
	if not _anim_pick(u, ["kamand_1", "kamand_2"], true, KAM_ANIM):
		_anim_play(u, "kamand", true, KAM_ANIM)
	_view_kam_cast(u)
	var start: Vector3 = u.pos + Vector3(0, 1.0, 0)
	var aim: Vector3 = t.pos + Vector3(0, 1.0, 0)
	u.kam = {"start": start, "aim": aim, "t": 0.0, "dur": maxf(0.05, _flat(start, aim) / KAM_SPEED), "root": kst.root}
	_view_rope(u, true)


func _update_kam(u: Dictionary, delta: float):
	var k = u.kam
	if k == null:
		return
	k.t += delta
	var f := clampf(k.t / k.dur, 0.0, 1.0)
	var head: Vector3 = k.start.lerp(k.aim, f)
	_view_kam_frame(u, head)
	if f >= 1.0:
		u.kam = null
		_view_rope(u, false)
		var o := _other(u)
		if o.alive and _flat(o.pos, k.aim) < KAM_HIT_R + HERO_R:
			if k.get("item", false):
				_pull_item(o, u)
			else:
				_view_pull(o)
				_pull(o, u, k.root)


func _pull(target: Dictionary, caster: Dictionary, root_amt: float):
	var dir: Vector3 = caster.pos - target.pos
	dir.y = 0.0
	if dir.length() > KAM_STOP:
		var dest: Vector3 = target.pos + dir.normalized() * (dir.length() - KAM_STOP)
		dest.y = 0.0
		_slide(target, dest, 0.3)
	_cc_apply(target, "root", root_amt)
	_view_ring(target.pos, Color(0.95, 0.88, 0.6), 1.0, 0.3)


# ---------- tir-e gorz ----------

# the NAGHAB button: starts the cloak (it does nothing while the cloak is already on)
func _cloak_press(u: Dictionary) -> void:
	if client_mode and u.is_player:
		_cmd("cloak")
		return
	if not u.alive or game_over:
		return
	_cloak_on(u)


func _cast_tir(u: Dictionary):
	if client_mode and u.is_player:
		_cmd("tir")
		return
	if u.get("gord", false):
		_gord_yurish(u)
		return
	if u.esf:
		_cast_gard(u)   # esfandiar: gardoone on the tir key
		return
	_cast_shot(u, "tir")


func _update_tir(u: Dictionary, delta: float):
	var sh = u.tir
	if sh == null:
		return
	sh.t += delta
	var f := clampf(sh.t / sh.dur, 0.0, 1.0)
	var pos: Vector3 = sh.start.lerp(sh.aim, f)
	_view_shot_frame(u, pos, f < 1.0)
	if f >= 1.0:
		u.tir = null
		if u.kam == null:
			_view_head(u, false)
		var o := _other(u)
		if o.alive and _flat(o.pos, sh.aim) < TIR_HIT_R + HERO_R:
			_deal(u, o, sh.dmg)
			if sh.kind == "almas":
				_cc_apply(o, "stun", ALMAS_STUN)
			else:
				get_tree().create_timer(TIR_SECOND_DELAY).timeout.connect(_tir_second.bind(u, o, sh.dmg * TIR_SECOND))
			_view_shot_impact(o, sh.kind)


# flat sweeping arc in front of the attacker, fades out fast
func _fx_slash(pos: Vector3, dir: Vector3, col: Color):
	if not SHOW_FX:
		return
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 12
	for i in range(steps + 1):
		var t: float = float(i) / steps
		var a: float = lerpf(-1.0, 1.0, t)
		var d := Vector3(sin(a), 0.0, cos(a))
		im.surface_set_uv(Vector2(t, 0.0))
		im.surface_add_vertex(d * 0.7 + Vector3(0, 1.0, 0))
		im.surface_set_uv(Vector2(t, 1.0))
		im.surface_add_vertex(d * 1.7 + Vector3(0, 1.0, 0))
	im.surface_end()
	mi.mesh = im
	var mat := _streak_mat(col)
	mi.material_override = mat
	mi.position = pos
	var base: float = atan2(dir.x, dir.z)
	mi.rotation.y = base - 0.6
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "rotation:y", base + 0.6, 0.18)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.chain().tween_callback(mi.queue_free)


# full-screen scanline glitch overlay, driven by glitch_mat's "intensity"
const GLITCH_SHADER := """
shader_type canvas_item;
uniform float intensity = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	float band = floor(UV.y * 60.0);
	float tick = floor(TIME * 20.0);
	float on = step(1.0 - intensity * 0.6, hash(band + tick * 7.0));
	float alpha = on * (0.4 + 0.6 * hash(band * 1.7 + tick));
	vec3 col = mix(vec3(1.0, 0.15, 0.15), vec3(1.0), step(0.85, hash(band + 3.0)));
	COLOR = vec4(col, alpha * intensity * 0.8);
}
"""

func _build_glitch():
	if not SHOW_FX:
		return
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GLITCH_SHADER
	glitch_mat = ShaderMaterial.new()
	glitch_mat.shader = sh
	glitch_mat.set_shader_parameter("intensity", 0.0)
	rect.material = glitch_mat
	layer.add_child(rect)


func _glitch(amount: float):
	if not SHOW_FX or glitch_mat == null:
		return
	if glitch_tw != null and glitch_tw.is_valid():
		glitch_tw.kill()
	glitch_mat.set_shader_parameter("intensity", amount)
	glitch_tw = create_tween()
	glitch_tw.tween_method(func(v: float): glitch_mat.set_shader_parameter("intensity", v), amount, 0.0, 0.35)


# glowing ember trail that follows the tir projectile in world space
func _tir_trail(u: Dictionary, pos: Vector3, on: bool):
	if not SHOW_FX:
		return
	var p = u.get("tir_fx")
	if p == null:
		var col := Color(1.0, 0.6, 0.2)
		p = CPUParticles3D.new()
		p.local_coords = false
		p.amount = 40
		p.lifetime = 0.35
		p.explosiveness = 0.0
		p.emitting = false
		p.direction = Vector3.ZERO
		p.spread = 180.0
		p.initial_velocity_min = 0.0
		p.initial_velocity_max = 0.3
		p.gravity = Vector3.ZERO
		p.scale_amount_min = 0.4
		p.scale_amount_max = 0.9
		p.color = col
		var q := QuadMesh.new()
		q.size = Vector2(0.6, 0.6)
		q.material = _particle_mat(col)
		p.mesh = q
		add_child(p)
		u.tir_fx = p
	p.position = pos
	p.emitting = on


# ---------- boots: dash ----------

func _cast_dash(u: Dictionary):
	if client_mode and u.is_player:
		_cmd("dash")
		return
	if u.get("gord", false):
		return   # gordafarid's horse is on the item button
	if not u.has_boots or u.dash_cd > 0.0 or not _can_move(u):
		return
	var d: Vector2 = _unit_input(u) if (u.is_player or server_mode) else Vector2.ZERO
	var dir := Vector3(d.x, 0, d.y)
	if dir.length() < 0.01:
		dir = Vector3(sin(u.yaw), 0, cos(u.yaw))
	dir = dir.normalized()
	var start: Vector3 = u.pos
	var dest: Vector3 = start + dir * BOOT_DASH_DIST
	var lim := ARENA_R - HERO_R
	var flat := Vector2(dest.x, dest.z)
	if flat.length() > lim:
		flat = flat.normalized() * lim
		dest.x = flat.x
		dest.z = flat.y
	u.dash_cd = BOOT_DASH_CD
	u.dash_t = BOOT_DASH_T
	u.vel = Vector2.ZERO
	_slide(u, dest, BOOT_DASH_T)
	_view_dash_trail(u, start, dest)
	_anim_play(u, "dash", true)


# ---------- kamand item ----------

func _cast_item_kam(u: Dictionary):
	if client_mode and u.is_player:
		_cmd("item")
		return
	if u.get("gord", false):
		_gord_horse(u)
		return
	if u.esf:
		_cast_tigh_item(u)   # esfandiar: gardoone-ye tigh-dar on the item button
		return
	if not _can_cast(u) or u.kam != null or u.item_cd > 0.0 or u.mana < ITEM_KAM_MANA:
		return
	var t = _in_range(u, KAM_RANGE)
	if t == null:
		return
	u.mana -= ITEM_KAM_MANA
	u.item_cd = ITEM_KAM_CD
	var start: Vector3 = u.pos + Vector3(0, 1.0, 0)
	var aim: Vector3 = t.pos + Vector3(0, 1.0, 0)
	u.kam = {"start": start, "aim": aim, "t": 0.0, "dur": maxf(0.05, _flat(start, aim) / KAM_SPEED), "item": true}
	_view_rope(u, true)


func _pull_item(target: Dictionary, caster: Dictionary):
	var dir: Vector3 = caster.pos - target.pos
	dir.y = 0.0
	if dir.length() > KAM_STOP:
		var dest: Vector3 = target.pos + dir.normalized() * (dir.length() - KAM_STOP)
		dest.y = 0.0
		_slide(target, dest, ITEM_KAM_PULL)
	_cc_apply(target, "root", ITEM_KAM_ROOT)
	_vfx_ring(target.pos, Color(0.8, 0.7, 0.4), 1.2, 0.4)


# ---------- haft-khan ----------

func _cast_ult(u: Dictionary):
	if client_mode and u.is_player:
		_cmd("ult")
		return
	if u.get("gord", false):
		_gord_hamavard(u)   # gordafarid's hamavard on the right button
		return
	if not _ult_ready(u):
		return
	var t = _in_range(u, ULT_RANGE)
	if t == null:
		return
	var hst := _haft_stats(u)
	u.mana -= hst.mana
	u.ult_cd = hst.cd
	u.ult = {"target": t, "t": 0.0, "hits": 0}
	_view_ult_start(u)
	_anim_play(u, "ult_dash", true)
	var dir: Vector3 = t.pos - u.pos
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(0, 0, 1)
	var dest: Vector3 = t.pos - dir.normalized() * 1.5
	dest.y = 0.0
	_slide(u, dest, ULT_DASH)
	_face(u, t.pos)


func _update_ult(u: Dictionary, delta: float):
	_ult_pose(u, delta)
	var st = u.ult
	if st == null:
		return
	st.t += delta
	var t: Dictionary = st.target
	while st.hits < ULT_HITS and t.alive and u.alive and st.t >= ULT_DASH + (st.hits + 1) * _ult_interval(u):
		_ult_hit(u, t, st.hits)
		st.hits += 1
	if u.ult != null and (st.hits >= ULT_HITS or not t.alive or not u.alive):
		u.ult = null


# plays the code-driven ult pose; it outlives the ult itself so the last strike settles
func _ult_pose(u: Dictionary, delta: float):
	if not u.has("pose_keys"):
		return
	u.pose_t += delta
	if u.pose_t >= POSE.END_T:
		u.erase("pose_keys")
		return
	var skel := _skel_of(u)
	if skel != null:
		POSE.apply(skel, POSE.sample(u.pose_keys, u.pose_t))


# the Skeleton3D inside this hero's model (found once, then remembered)
func _skel_of(u: Dictionary) -> Skeleton3D:
	if not u.has("skel"):
		u["skel"] = _find_skel(u.visual)
	return u["skel"]


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s != null:
			return s
	return null


func _ult_hit(u: Dictionary, t: Dictionary, k: int):
	var per: float = _haft_stats(u).dmg / float(ULT_HITS)
	_anim_play(u, "ult_hit_%d" % (k + 1), true, _ult_interval(u))   # the strike clip plays in exactly the hit interval
	_view_ult_hit(u, t, k)
	if k == ULT_HITS - 1 and u.esf:
		_cc_apply(t, "stun", ESF_HAFT_STUN)
	_deal(u, t, per)


# ---------- dedicated server: both heroes from commands ----------

# the move input of one hero: the local one, or on the server the one sent by its player
func _unit_input(u: Dictionary) -> Vector2:
	if server_mode:
		return srv_dir[int(u.get("side", 0))]
	return _move_input()


# one tick of movement, commands and attacks for both heroes; index 0 = P, index 1 = E
func _server_step(delta: float) -> void:
	if not P.has("side"):
		P["side"] = 0
		E["side"] = 1
		if Engine.has_meta("start_near"):
			E.pos = P.pos + Vector3(0, 0, 2.0)
	var units := [P, E]
	for i in range(2):
		var u: Dictionary = units[i]
		for name in srv_cmds[i]:
			_srv_do(u, String(name))
		srv_cmds[i].clear()
		if srv_atk[i] or srv_hold[i]:
			_try_attack(u)
		srv_atk[i] = false
		if _can_move(u):
			_move_unit(u, srv_dir[i], delta, float(u.get("speed", HERO_SPEED)))
		else:
			u.vel = Vector2.ZERO
	_separate_heroes(delta)


# called with the input of one player (side 0 or 1): the direction and whether attack is held
func srv_input(side: int, dir: Vector2, attack: bool, seq: int = 0) -> void:
	srv_dir[side] = dir.limit_length(1.0)
	srv_hold[side] = attack
	srv_seq[side] = seq


# a one-shot command from a player, run on the server with that hero
func _srv_do(u: Dictionary, name: String) -> void:
	match name:
		"atk": _try_attack(u)
		"kam": _cast_kam(u)
		"ult": _cast_ult(u)
		"item": _cast_item_kam(u)
		"dash": _cast_dash(u)
		"tir": _cast_tir(u)
		"cloak": _cloak_press(u)


# the state sent to both players: position, facing, hp, mana, alive (per hero, side 0 then 1)
func _snapshot() -> Dictionary:
	var out := []
	for u in [P, E]:
		out.append({"x": u.pos.x, "z": u.pos.z, "y": u.yaw, "hp": u.hp, "mhp": u.max_hp, "m": u.mana, "a": u.alive, "k": srv_seq[out.size()]})
	return {"s": out}


# client: our own hero moves at once (prediction); the server's state corrects it; the other hero glides to its last position
var _input_seq := 0              # the number of the last input sent
var _pred: Array = []            # [[seq, position after that input], ...] for our hero, not yet acknowledged
var _last_ack := 0               # the last input number the server confirmed
var _remote_target := Vector3.ZERO
var _remote_inited := false


func _client_step(delta: float) -> void:
	# 1) our hero moves now, with the input we have
	var dir: Vector2 = _move_input()
	if _can_move(P):
		_move_unit(P, dir, delta, float(P.get("speed", HERO_SPEED)))
	else:
		P.vel = Vector2.ZERO
	# 2) every 1/30 s: send the input with its number and remember where our hero is after it
	_client_input_t += delta
	if _client_input_t >= 1.0 / 30.0 and link != null:
		_client_input_t = 0.0
		_input_seq += 1
		link.send_input(dir, atk_held or Input.is_key_pressed(KEY_SPACE), _input_seq)
		_pred.append([_input_seq, P.pos])
		if _pred.size() > 240:
			_pred.pop_front()
	if link == null or link.last_snap.is_empty():
		return
	# 3) the state from the server
	var sides: Array = link.last_snap.get("s", [])
	for k in range(sides.size()):
		var d: Dictionary = sides[k]
		var is_mine: bool = k == link.my_side
		var u: Dictionary = P if is_mine else E
		var other: Dictionary = E if is_mine else P
		var was_alive: bool = u.alive
		var prev_hp: float = u.hp
		var server_pos := Vector3(float(d.x), u.pos.y, float(d.z))
		if is_mine:
			_reconcile(server_pos, int(d.get("k", 0)))
		else:
			if not _remote_inited:
				u.pos = server_pos
				_remote_inited = true
			_remote_target = server_pos
		u.yaw = float(d.y)
		u.hp = float(d.hp)
		u.max_hp = float(d.mhp)
		u.mana = float(d.m)
		u.alive = bool(d.a)
		if was_alive and u.hp < prev_hp - 0.01:
			_view_hit(u, other, prev_hp - u.hp, true)
		if was_alive and not u.alive:
			_view_kill(u)
		if not was_alive and u.alive:
			_view_show(u)
	if _remote_inited:
		E.pos = E.pos.lerp(_remote_target, clampf(delta * 12.0, 0.0, 1.0))
	cam.position = cam.position.lerp(P.pos + CAM_OFFSET * cam_zoom, clampf(delta * 6.0, 0.0, 1.0))
	cam.look_at(P.pos + Vector3(0, 1.2, 0), Vector3.UP)


# our own hero: the server's position after input 'ack', plus the moves we made after that input
func _reconcile(server_pos: Vector3, ack: int) -> void:
	if ack <= _last_ack:
		return
	_last_ack = ack
	var idx := -1
	for i in range(_pred.size()):
		if int(_pred[i][0]) == ack:
			idx = i
			break
	if idx == -1:
		P.pos = server_pos   # we no longer have the history for that input: take the server's position
		_pred.clear()
		return
	var disp: Vector3 = P.pos - (_pred[idx][1] as Vector3)
	P.pos = Vector3(server_pos.x, P.pos.y, server_pos.z) + disp
	_pred = _pred.slice(idx + 1)


# the ability entry points on a client send a command; the server runs it
func _cmd(name: String) -> void:
	if link != null:
		link.send_cmd(name)


# ---------- AI (the opponent Rostam) ----------

func _update_ai(delta: float):
	if server_mode:
		return   # on the server the second hero is driven by its player
	if net != null:
		return   # online: the other player controls the enemy hero
	if AI_PASSIVE:
		return
	var u := E
	if not u.alive or game_over or not P.alive or u.ult != null:
		return
	var gap := _gap(u, P)
	# the cloak hides gordafarid from the enemy: the AI cannot see her outside attack range
	if P.get("cloak", false) and gap > ATK_RANGE:
		return
	if gap > ATK_RANGE and gap <= ULT_RANGE and _ult_ready(u):
		_cast_ult(u)
		return
	if gap > ATK_RANGE and gap <= _kam_stats(u).range and _kam_ready(u):
		_cast_kam(u)
	if gap > ATK_RANGE and _can_move(u):
		var to: Vector3 = P.pos - u.pos
		to.y = 0.0
		_move_unit(u, Vector2(to.x, to.z).normalized(), delta, float(u.get("speed", AI_SPEED)))
	else:
		_face(u, P.pos)
	if gap <= ATK_RANGE:
		_try_attack(u)


# ---------- per-frame ----------

# shakes the camera for dur seconds; the strongest shake in progress wins
func _shake(amp: float, dur: float) -> void:
	_shake_amp = maxf(_shake_amp, amp)
	_shake_t = maxf(_shake_t, dur)


func _update_shake(delta: float) -> void:
	if cam == null:
		return
	if _shake_t > 0.0:
		_shake_t -= delta
		var k := clampf(_shake_t / 0.3, 0.0, 1.0)   # fades out over the last 0.3 s
		cam.h_offset = randf_range(-1.0, 1.0) * _shake_amp * k
		cam.v_offset = randf_range(-1.0, 1.0) * _shake_amp * k
		if _shake_t <= 0.0:
			_shake_amp = 0.0
	elif cam.h_offset != 0.0 or cam.v_offset != 0.0:
		cam.h_offset = 0.0
		cam.v_offset = 0.0


# a short forced move (pull, dash): the simulation moves pos over time; the Node only follows it
func _slide(u: Dictionary, dest: Vector3, dur: float) -> void:
	u.slide = {"from": u.pos, "to": dest, "t": 0.0, "dur": maxf(dur, 0.001)}
	if net != null and u.get("remote", false):
		_net_send("slide", {"d": dest - u.pos, "dur": dur})   # the owner moves its own hero by the same step


func _update_slides(delta: float) -> void:
	for u in [P, E]:
		var sl = u.get("slide")
		if sl == null:
			continue
		sl.t += delta
		var f: float = clampf(sl.t / sl.dur, 0.0, 1.0)
		u.pos = sl.from.lerp(sl.to, f)
		if f >= 1.0:
			u.slide = null


# the simulation owns positions and facing (pos, yaw); the Node only shows them
func _sync_views() -> void:
	for u in [P, E]:
		if u.has("node") and u.node != null:
			u.node.position = u.pos
			u.node.rotation.y = u.yaw


func _process(delta):
	_sync_views()
	_update_slides(delta)
	hud_ctrl.queue_redraw()
	if net == null and Engine.has_meta("net_role"):
		_net_init()
	_update_shake(delta)
	if _hitstop > 0.0:
		_hitstop -= delta
		hud_ctrl.queue_redraw()
		return
	if _warm_frames > 0:
		# warm-up: the heroes and effects are drawn once under a loading screen so the GPU compiles their shaders
		_warm_frames -= 1
		if _warm_frames == 0:
			_end_warmup()
		return
	if game_over:
		return
	game_t += delta
	if game_t >= GAME_TIME:
		_end_game()
		return

	for u in [P, E]:
		if not u.alive:
			u.respawn -= delta
			if u.respawn <= 0.0:
				_respawn(u)
			continue
		u.combo_t = maxf(0.0, u.combo_t - delta)
		if u.combo_t <= 0.0:
			u.combo = 0
		u.hold_t = maxf(0.0, u.hold_t - delta)
		_anim_base(u)
		u.moved = false
		var cdt: float = delta * (1.0 + (KAMAND_CDR if u.has_kamand else 0.0))   # kamand: faster cooldowns
		u.mana = minf(HERO_MAX_MANA, u.mana + (MANA_REGEN + (MOHRE_MANA if u.has_mohre else 0.0)) * delta)
		u.gold += GOLD_PER_SEC * delta
		_gain_xp(u, XP_PER_SEC * delta)
		if not u.is_player and not server_mode:
			_ai_shop(u)
		u.atk_cd = maxf(0.0, u.atk_cd - cdt)
		u.kam_cd = maxf(0.0, u.kam_cd - cdt)
		u.ult_cd = maxf(0.0, u.ult_cd - cdt)
		u.item_cd = maxf(0.0, u.item_cd - cdt)
		if u.busy:
			u.busy_t -= delta
			if u.busy_t <= 0.0:
				u.busy = false
		u.dash_cd = maxf(0.0, u.dash_cd - cdt)
		u.dash_t = maxf(0.0, u.dash_t - delta)
		u.stun = maxf(0.0, u.stun - delta)
		_vstun_fx(u, delta)
		_gord_tick(u, delta)
		u.tir_cd = maxf(0.0, u.tir_cd - cdt)
		var rg := _regen_rate(u)
		if rg > 0.0:
			u.hp = minf(u.max_hp, u.hp + rg * delta)
		u.root = maxf(0.0, u.root - delta)
		u.silence = maxf(0.0, u.silence - delta)
		u.slow = maxf(0.0, u.slow - delta)
		_update_kam(u, delta)
		_update_ult(u, delta)
		_update_rings(u, delta)
		_update_tir(u, delta)

	_update_menu(delta)
	if client_mode:
		_client_step(delta)
		return
	if server_mode:
		_server_step(delta)
		if link != null:
			_snap_t += delta
			if _snap_t >= 1.0 / 20.0:
				_snap_t = 0.0
				link.send_snap(_snapshot())
		return
	# player
	if atk_held or Input.is_key_pressed(KEY_SPACE):
		_try_attack(P)
	if _can_move(P):
		var dir := _move_input()
		if (atk_held or Input.is_key_pressed(KEY_SPACE)) and dir.length() < 0.01 and _in_range(P, ATK_RANGE) == null:
			dir = _seek_dir(P)   # holding attack with no target in reach: walk to the nearest one
		_move_unit(P, dir, delta, float(P.get("speed", HERO_SPEED)))
	else:
		P.vel = Vector2.ZERO   # rooted, stunned, casting or dashing: stop dead
	_separate_heroes(delta)

	if net != null:
		_net_step(delta)
	_update_ai(delta)

	cam.position = cam.position.lerp(P.pos + CAM_OFFSET * cam_zoom, clampf(delta * 6.0, 0.0, 1.0))
	cam.look_at(P.pos + Vector3(0, 1.2, 0), Vector3.UP)


func _end_game():
	game_over = true
	game_t = GAME_TIME
	atk_held = false
	joy_vec = Vector2.ZERO


# ---------- input ----------

func _input(event):
	if game_over:
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed and event.keycode == KEY_R):
			get_tree().reload_current_scene()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_cast_kam(P)
		elif event.keycode == KEY_2:
			_cast_ult(P)
		elif event.keycode == KEY_3:
			_cast_item_kam(P)
		elif event.keycode == KEY_4:
			_cast_dash(P)
		elif event.keycode == KEY_5:
			_cast_tir(P)
		return
	if panel != null and event is InputEventScreenTouch and event.pressed:
		if panel_box == null or not panel_box.get_global_rect().has_point(event.position):
			_close_panel()
			return
	if panel != null and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if event is InputEventScreenTouch:
		var vp := get_viewport().get_visible_rect().size
		var jc := _joy_center(vp)
		var ac := _atk_center(vp)
		var kc := _kam_center(vp)
		var uc := _ult_center(vp)
		var ic := _item_center(vp)
		var bc := _boot_center(vp)
		var tc := _tir_center(vp)
		if event.pressed and _menu_button_tap(event.position, get_viewport().get_visible_rect().size):
			return
		if event.pressed:
			if joy_idx == -1 and event.position.distance_to(jc) < JOY_RADIUS * 1.5:
				joy_idx = event.index
				_set_joy(event.position, jc)
			elif atk_idx == -1 and event.position.distance_to(ac) < ATK_RADIUS * 1.2:
				atk_idx = event.index
				atk_held = true
				_try_attack(P)
			elif event.position.distance_to(kc) < KAM_RADIUS * 1.2:
				_cast_kam(P)
			elif event.position.distance_to(uc) < ULT_RADIUS * 1.2:
				_cast_ult(P)
			elif event.position.distance_to(ic) < ITEM_RADIUS * 1.2:
				_cast_item_kam(P)
			elif event.position.distance_to(bc) < BOOT_RADIUS * 1.2:
				_cast_dash(P)
			elif event.position.distance_to(tc) < TIR_RADIUS * 1.2:
				_cast_tir(P)
			elif P.get("gord", false) and event.position.distance_to(vp * Vector2(0.345, 0.887)) < ITEM_RADIUS * 1.2:
				_cloak_press(P)
		else:
			if event.index == joy_idx:
				joy_idx = -1
				joy_vec = Vector2.ZERO
			if event.index == atk_idx:
				atk_idx = -1
				atk_held = false
	elif event is InputEventScreenDrag and event.index == joy_idx:
		var vp2 := get_viewport().get_visible_rect().size
		_set_joy(event.position, _joy_center(vp2))


func _set_joy(p: Vector2, center: Vector2):
	var v := (p - center) / JOY_RADIUS
	if v.length() > 1.0:
		v = v.normalized()
	joy_vec = v


func _joy_center(vp: Vector2) -> Vector2:
	return vp * Vector2(0.122, 0.783)


func _atk_center(vp: Vector2) -> Vector2:
	return vp * Vector2(0.9115, 0.8538)


func _kam_center(vp: Vector2) -> Vector2:
	return vp * Vector2(0.824, 0.693)


func _tir_center(vp: Vector2) -> Vector2:
	return vp * Vector2(0.768, 0.882)


func _boot_center(vp: Vector2) -> Vector2:
	return _ult_center(vp) + Vector2(0, -(ULT_RADIUS + BOOT_RADIUS + 18.0))   # directly above the ult button


func _item_center(vp: Vector2) -> Vector2:
	return vp * Vector2(0.429, 0.887)


func _ult_center(vp: Vector2) -> Vector2:
	return vp * Vector2(0.930, 0.594)


func _move_input() -> Vector2:
	var v := joy_vec
	if v.length() < 0.01:
		v = Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		if Input.is_key_pressed(KEY_A):
			v.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			v.x += 1.0
		if Input.is_key_pressed(KEY_W):
			v.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			v.y += 1.0
	if v.length() > 1.0:
		v = v.normalized()
	return v


# ---------- HUD ----------

# draws one or two lines of text centred on a button
# ---------- icon buttons ----------
var _icon_cache := {}

func _icon(name: String) -> Texture2D:
	if not _icon_cache.has(name):
		var path := "res://ui/icons/%s.png" % name
		_icon_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _icon_cache[name]


# a round button with its icon, a gold rim, a dark veil while it is cooling down, and the label under it
func _btn(c: Vector2, r: float, icon: String, ready: bool, lines: Array, fs: int):
	var tex := _hud_icon(icon)
	var rect := Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	if tex != null:
		hud_ctrl.draw_texture_rect(tex, rect, false, Color(1, 1, 1, 1.0 if ready else 0.55))
	else:
		hud_ctrl.draw_circle(c, r, Color(0.3, 0.25, 0.2, 0.8))
	if not ready:
		hud_ctrl.draw_circle(c, r, Color(0, 0, 0, 0.35))
	hud_ctrl.draw_arc(c, r, 0.0, TAU, 48, Color(1.0, 0.82, 0.35, 0.95 if ready else 0.5), 3.0)
	_label(ThemeDB.fallback_font, c + Vector2(0, r + 16), lines, fs)


# a segmented bar: dark well, glossy fill, a divider every segment, and a shadowed label
func _draw_bar(r: Rect2, frac: float, top: Color, bot: Color, text: String, font: Font, segs: int = 10):
	hud_ctrl.draw_rect(Rect2(r.position - Vector2(3, 3), r.size + Vector2(6, 6)), Color(0, 0, 0, 0.85))
	hud_ctrl.draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 2)), Color(1.0, 0.82, 0.35, 0.9))
	hud_ctrl.draw_rect(r, Color(0.05, 0.04, 0.03, 0.97))
	var f := clampf(frac, 0.0, 1.0)
	var fw := r.size.x * f
	if fw > 0.0:
		hud_ctrl.draw_rect(Rect2(r.position, Vector2(fw, r.size.y * 0.55)), top)
		hud_ctrl.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.55), Vector2(fw, r.size.y * 0.45)), bot)
		hud_ctrl.draw_rect(Rect2(r.position, Vector2(fw, r.size.y * 0.3)), Color(1, 1, 1, 0.14))   # gloss
	for i in range(1, segs):
		var x := r.position.x + r.size.x * float(i) / float(segs)
		hud_ctrl.draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + r.size.y), Color(0, 0, 0, 0.75), 2.0)
	if text != "":
		var tp := r.position + Vector2(10, r.size.y * 0.5 + 6)
		hud_ctrl.draw_string(font, tp + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0, 0, 0, 0.9))
		hud_ctrl.draw_string(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


# portrait, HP and mana of the player, under the minimap (top-left)
func _draw_player_panel(font: Font):
	# the socket of the panel sheet is centred at (72, 249) with an inner radius of about 42
	var c := Vector2(72, 249)
	var por := _icon("hero_esfandiar" if P.get("esf", false) else "hero_rostam")
	if por != null:
		hud_ctrl.draw_texture_rect(por, Rect2(c - Vector2(42, 42), Vector2(84, 84)), false)
	hud_ctrl.draw_arc(c, 42.0, 0.0, TAU, 48, Color(1.0, 0.82, 0.35, 0.95), 3.0)
	# gold next to the top of the socket
	_draw_coin(Vector2(150, 222), 12.0, font)
	hud_ctrl.draw_string(font, Vector2(168, 228), str(int(P.gold)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.85, 0.3))
	# xp bar along the bottom of the panel
	hud_ctrl.draw_rect(Rect2(136, 280, 196, 6), Color(0, 0, 0, 0.7))
	hud_ctrl.draw_rect(Rect2(136, 280, 196.0 * clampf(P.xp / _xp_need(P.lvl), 0.0, 1.0), 6), Color(0.7, 0.5, 1.0))
	# level badge at the lower edge of the socket
	var lv := c + Vector2(38, 38)
	hud_ctrl.draw_circle(lv, 13, Color(0.1, 0.08, 0.06))
	hud_ctrl.draw_arc(lv, 13, 0.0, TAU, 24, Color(1.0, 0.82, 0.35), 2.0)
	hud_ctrl.draw_string(font, lv + Vector2(-5, 5), str(int(P.lvl)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


# gold coin: res://ui/icons/coin.png if present, otherwise a drawn gold coin with a dollar sign
func _draw_coin(c: Vector2, r: float, font: Font) -> void:
	var tex := _tex("res://ui/icons/coin.png")
	if tex != null:
		hud_ctrl.draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false)
		return
	hud_ctrl.draw_circle(c, r, Color(0.55, 0.38, 0.08))
	hud_ctrl.draw_circle(c, r * 0.82, Color(1.0, 0.82, 0.25))
	hud_ctrl.draw_arc(c, r * 0.82, 0.0, TAU, 32, Color(1.0, 0.95, 0.6), 1.5)
	hud_ctrl.draw_string(font, c + Vector2(-r * 0.32, r * 0.42), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 1.3), Color(0.45, 0.28, 0.05))


# HP, mana and armor bars above the player's head, like the reference image
func _draw_overhead(font: Font) -> void:
	if cam == null or cam.is_position_behind(P.pos):
		return
	var head := cam.unproject_position(P.pos + Vector3(0, HERO_H + 0.2, 0))
	var w := 120.0
	var bx := head.x - w * 0.5 + 10.0
	var badge := Vector2(bx - 14.0, head.y + 2.0)
	hud_ctrl.draw_circle(badge, 12.0, Color(0.05, 0.04, 0.03))
	hud_ctrl.draw_arc(badge, 12.0, 0.0, TAU, 24, Color(1.0, 0.82, 0.35), 2.0)
	hud_ctrl.draw_string(font, badge + Vector2(-6, 5), str(int(P.lvl)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	_draw_bar(Rect2(bx, head.y - 6.0, w - 10.0, 12.0), P.hp / P.max_hp, Color(0.55, 1.0, 0.55), Color(0.15, 0.62, 0.25), "", font, 10)
	_draw_bar(Rect2(bx, head.y + 10.0, w - 10.0, 7.0), P.mana / HERO_MAX_MANA, Color(0.6, 0.85, 1.0), Color(0.2, 0.4, 0.95), "", font, 6)
	_draw_bar(Rect2(bx, head.y + 21.0, w - 10.0, 6.0), clampf(P.armor / 60.0, 0.0, 1.0), Color(1.0, 0.92, 0.6), Color(0.85, 0.6, 0.2), "", font, 6)


func _mm_pos(center: Vector2, R: float, v: Vector3) -> Vector2:
	return center + Vector2(v.x, v.z) / ARENA_R * R


# minimap: arena circle, north at the top, the two flags and both heroes
func _draw_minimap():
	var c := Vector2(16, 16)
	var size := 164.0
	var center := c + Vector2(size * 0.5, size * 0.5)
	var R := size * 0.5 - 12.0
	hud_ctrl.draw_rect(Rect2(c, Vector2(size, size)), Color(0.04, 0.06, 0.04, 0.88))
	hud_ctrl.draw_circle(center, R, Color(0.22, 0.36, 0.22, 0.95))
	hud_ctrl.draw_arc(center, R, 0.0, TAU, 48, Color(1.0, 0.82, 0.35, 0.95), 2.0)
	var frame := _icon("minimap_frame")
	if frame != null:
		hud_ctrl.draw_texture_rect(frame, Rect2(c - Vector2(10, 10), Vector2(size + 20, size + 20)), false)
	else:
		hud_ctrl.draw_rect(Rect2(c, Vector2(size, size)), Color(1.0, 0.82, 0.35, 0.85), false, 3.0)
	hud_ctrl.draw_string(ThemeDB.fallback_font, Vector2(center.x - 6, c.y + 16), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.92, 0.7))
	hud_ctrl.draw_rect(Rect2(_mm_pos(center, R, FLAG_P) - Vector2(4, 4), Vector2(8, 8)), C_PLAYER)
	hud_ctrl.draw_rect(Rect2(_mm_pos(center, R, FLAG_E) - Vector2(4, 4), Vector2(8, 8)), C_ENEMY)
	if E.alive:
		hud_ctrl.draw_circle(_mm_pos(center, R, E.pos), 5.0, C_ENEMY)
	if P.alive:
		hud_ctrl.draw_circle(_mm_pos(center, R, P.pos), 5.5, Color(1, 1, 1, 0.95))
		hud_ctrl.draw_circle(_mm_pos(center, R, P.pos), 4.0, C_PLAYER)
	if ping_t > 0.0:
		hud_ctrl.draw_arc(_mm_pos(center, R, ping_pos), 6.0 + 3.0 * sin(game_t * 8.0), 0.0, TAU, 24, Color(1.0, 0.9, 0.3, 0.95), 2.0)


# score and timer in a gold-framed panel at the top centre
func _draw_score(font: Font, sz: Vector2):
	var r := Rect2(sz.x * 0.5 - 130, 8, 260, 66)
	hud_ctrl.draw_rect(r, Color(0.05, 0.04, 0.03, 0.82))
	hud_ctrl.draw_rect(r, Color(1.0, 0.82, 0.35, 0.85), false, 2.0)
	hud_ctrl.draw_string(font, r.position + Vector2(18, 36), "YOU %d   -   AI %d" % [P.kills, E.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	var left := maxf(0.0, GAME_TIME - game_t)
	hud_ctrl.draw_string(font, r.position + Vector2(94, 60), "%d:%02d" % [int(left) / 60, int(left) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.92, 0.7))


# passive icons next to the skill buttons: regen while mana is not full, execute when the enemy is low
func _draw_passives(vp: Vector2):
	var pos_regen := vp * Vector2(0.589, 0.887)
	var pos_exec := vp * Vector2(0.669, 0.887)
	_btn(pos_regen, ROW_RADIUS, "regen", P.mana < HERO_MAX_MANA, ["REGEN"], 11)
	_btn(pos_exec, ROW_RADIUS, "execute", E.alive and E.hp / E.max_hp < 0.3, ["EXECUTE"], 11)
	# menu buttons (touch handled in _menu_button_tap)
	var mc := _menu_centers(vp)
	var rc: Vector2 = mc.recall
	_btn(rc, ROW_RADIUS, "recall", recall_cd <= 0.0 and recall_t <= 0.0, [], 11)
	if recall_t > 0.0:
		hud_ctrl.draw_arc(rc, ROW_RADIUS + 6.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - recall_t / RECALL_TIME), 40, Color(0.4, 0.8, 1.0, 0.95), 4.0)
	elif recall_cd > 0.0:
		hud_ctrl.draw_string(ThemeDB.fallback_font, rc + Vector2(-12, -ROW_RADIUS - 6), str(int(ceil(recall_cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	_btn(mc.shop, MENU_RADIUS, "shop", true, [], 11)
	_btn(mc.emote, MENU_RADIUS, "emote", true, [], 11)
	_btn(mc.settings, 24.0, "settings", true, [], 11)
	_btn(mc.ping, MENU_RADIUS, "ping", ping_cd <= 0.0, [], 11)
	# the next queued item sits beside the store; bright when there is enough gold
	var nxt := _next_queued(P)
	if not nxt.is_empty():
		var qc: Vector2 = mc.queue
		var afford: bool = P.gold >= float(nxt.price)
		hud_ctrl.draw_circle(qc, MENU_RADIUS + 3.0, Color(0.1, 0.08, 0.06, 0.9))
		hud_ctrl.draw_arc(qc, MENU_RADIUS + 3.0, 0.0, TAU, 32, Color(1.0, 0.82, 0.35, 0.9 if afford else 0.4), 2.0)
		var tex := _item_tex(nxt)
		if tex != null:
			hud_ctrl.draw_texture_rect(tex, Rect2(qc - Vector2(MENU_RADIUS, MENU_RADIUS), Vector2(MENU_RADIUS * 2.0, MENU_RADIUS * 2.0)), false, Color(1, 1, 1, 1.0 if afford else 0.3))


func _label(font: Font, c: Vector2, lines: Array, fs: int):
	var n: int = lines.size()
	var lh: float = float(fs) + 4.0
	for i in range(n):
		var txt: String = lines[i]
		var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y: float = c.y + (float(i) - float(n - 1) * 0.5) * lh + float(fs) * 0.35
		hud_ctrl.draw_string(font, Vector2(c.x - w * 0.5, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _build_back_button():
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	var b := Button.new()
	b.text = ""
	b.icon = load("res://ui/icons/back.png") if ResourceLoader.exists("res://ui/icons/back.png") else null
	b.expand_icon = true
	b.tooltip_text = "انتخاب قهرمان"
	b.custom_minimum_size = Vector2(48, 48)
	_style_round_button(b, Color(1.0, 0.82, 0.35))
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0
	b.anchor_bottom = 0.0
	b.offset_left = -60.0
	b.offset_right = -12.0
	b.offset_top = 8.0
	b.offset_bottom = 56.0
	b.pressed.connect(func(): get_tree().change_scene_to_file("res://select.tscn"))
	cl.add_child(b)


# the same dark-gold look as the HUD buttons, for menu buttons
func _style_round_button(b: Button, rim: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.06, 0.85)
	sb.border_color = rim
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(28)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)


func _build_hud():
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	hud_ctrl = Control.new()
	hud_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_ctrl.draw.connect(_draw_hud)
	layer.add_child(hud_ctrl)


func _draw_hud():
	var sz := hud_ctrl.size
	var font := ThemeDB.fallback_font
	var ov := _tex("res://hud/shared/overlay.png")
	if ov != null:
		hud_ctrl.draw_texture_rect(ov, Rect2(Vector2.ZERO, sz), false)

	# joystick
	var jc := _joy_center(sz)
	hud_ctrl.draw_circle(jc, JOY_RADIUS, Color(1, 1, 1, 0.18))
	hud_ctrl.draw_arc(jc, JOY_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
	hud_ctrl.draw_circle(jc + joy_vec * JOY_RADIUS, 36.0, Color(1, 1, 1, 0.55))

	# attack
	var ac := _atk_center(sz)
	var aready := _can_attack(P)
	_btn(ac, ATK_RADIUS, "attack", aready, ["ATTACK"], 20)

	# kamand
	var kc := _kam_center(sz)
	_btn(kc, KAM_RADIUS, "skill", _kam_ready(P), ["NEYZE %d" % P.lv_kam] if P.get("gord", false) else (["ALMAS %d" % P.lv_kam] if P.esf else ["SKILL %d" % P.lv_kam]), 16)   # Rostam: kamand, Esfandiar: Skill_03
	if P.kam_cd > 0.0:
		hud_ctrl.draw_string(font, kc + Vector2(-14, -KAM_RADIUS - 8), str(int(ceil(P.kam_cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)

	# haft-khan
	var uc := _ult_center(sz)
	_btn(uc, ULT_RADIUS, "ult", _ult_ready(P), (["HAMAVARD %d" % P.lv_haft] if P.get("gord", false) else ["HAFT %d" % P.lv_haft]) if P.lvl >= ULT_LEVEL else ["LV %d" % ULT_LEVEL], 16)
	if P.ult_cd > 0.0 and P.ult == null:
		hud_ctrl.draw_string(font, uc + Vector2(-14, -ULT_RADIUS - 8), str(int(ceil(P.ult_cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	if P.ult != null:
		var prog := clampf(P.ult.t / (ULT_DASH + ULT_HITS * ULT_INTERVAL), 0.0, 1.0)
		hud_ctrl.draw_rect(Rect2(uc.x - 60, uc.y + ULT_RADIUS + 10, 120, 10), Color(0, 0, 0, 0.6))
		hud_ctrl.draw_rect(Rect2(uc.x - 60, uc.y + ULT_RADIUS + 10, 120 * prog, 10), Color(1.0, 0.7, 0.2))

	# kamand item button
	var ic := _item_center(sz)
	var iready: bool = _item_ready(P)
	_btn(ic, ITEM_RADIUS, "item", iready, ["ASB", "ITEM"] if P.get("gord", false) else (["GARDOONE", "ITEM"] if P.esf else ["KAMAND", "ITEM"]), 11)
	# gordafarid's cloak button, just left of the horse: lit while the cloak is on (passive, no press action)
	if P.get("gord", false):
		_btn(sz * Vector2(0.345, 0.887), ITEM_RADIUS, "cloak", P.get("cloak", false), ["NAGHAB"], 11)
	if P.item_cd > 0.0:
		hud_ctrl.draw_string(font, ic + Vector2(-14, -ITEM_RADIUS - 8), str(int(ceil(P.item_cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

	# tir-e gorz button
	var tc := _tir_center(sz)
	var tready: bool = _tir_ready(P)
	_btn(tc, TIR_RADIUS, "tir", tready, ["YURESH %d" % P.lv_tir] if P.get("gord", false) else (["GARD %d" % P.lv_tir] if P.esf else ["TIR %d" % P.lv_tir]), 16)
	if P.tir_cd > 0.0:
		hud_ctrl.draw_string(font, tc + Vector2(-14, -TIR_RADIUS - 8), str(int(ceil(P.tir_cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

	# boots dash button
	var bc := _boot_center(sz)
	var bready: bool = not P.get("gord", false) and _can_move(P) and P.dash_cd <= 0.0
	_btn(bc, BOOT_RADIUS, "dash", bready, ["-"] if P.get("gord", false) else ["DASH"], 16)
	if P.dash_cd > 0.0:
		hud_ctrl.draw_string(font, bc + Vector2(-14, -BOOT_RADIUS - 8), str(int(ceil(P.dash_cd))), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

	_draw_overhead(font)
	if net != null and not net.is_host:
		hud_ctrl.draw_string(font, Vector2(1040, 40), "PING %d ms" % int(net.rtt_ms), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 1.0, 0.8))
	_draw_minimap()
	_draw_player_panel(font)
	_draw_score(font, sz)
	_draw_passives(sz)

	if not P.alive:
		hud_ctrl.draw_string(font, Vector2(sz.x * 0.5 - 110, sz.y * 0.45), "RESPAWN %d" % int(ceil(P.respawn)), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)

	# opponent bar above its head
	if E.alive:
		var p: Vector2 = cam.unproject_position(E.pos + Vector3(0, 2.3, 0))
		hud_ctrl.draw_rect(Rect2(p.x - 50, p.y, 100, 10), Color(0, 0, 0, 0.6))
		hud_ctrl.draw_rect(Rect2(p.x - 50, p.y, 100 * E.hp / E.max_hp, 10), C_ENEMY)

	# end of match
	if game_over:
		hud_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.6))
		var result := "DRAW"
		if P.kills > E.kills:
			result = "WIN"
		elif P.kills < E.kills:
			result = "LOSE"
		hud_ctrl.draw_string(font, Vector2(sz.x * 0.5 - 130, sz.y * 0.42), result, HORIZONTAL_ALIGNMENT_LEFT, -1, 90, Color.WHITE)
		hud_ctrl.draw_string(font, Vector2(sz.x * 0.5 - 200, sz.y * 0.42 + 60), "YOU %d  -  AI %d" % [P.kills, E.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
		hud_ctrl.draw_string(font, Vector2(sz.x * 0.5 - 220, sz.y * 0.42 + 110), "Tap or press R to play again", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)


# ---------- animation ----------

func _setup_anims(model: Node3D) -> AnimationPlayer:
	if model == null:
		return null
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		ap = AnimationPlayer.new()
		model.add_child(ap)
	var lib: AnimationLibrary
	if ap.has_animation_library(&""):
		lib = ap.get_animation_library(&"")
	else:
		lib = AnimationLibrary.new()
		ap.add_animation_library(&"", lib)
	# no idle.fbx given: use the idle animation embedded in the model (e.g. Idle_Mixamo)
	if not lib.has_animation("idle"):
		var names: PackedStringArray = ap.get_animation_list()
		var pick := ""
		for n in names:
			if String(n).to_lower().contains("idle"):
				pick = String(n)
				break
		if pick == "" and names.size() > 0:
			pick = String(names[0])
		if pick != "":
			var ia := ap.get_animation(pick).duplicate() as Animation
			ia.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation("idle", ia)
	# skeleton path relative to the AnimationPlayer root, used to retarget FBX tracks
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var rel := ""
	if skel != null:
		rel = str(ap.get_node(ap.root_node).get_path_to(skel))
	for anim_name in ANIM_FILES:
		var src := _load_anim_scene(anim_name)
		if src == null:
			continue
		var srcap := src.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if srcap != null:
			var names := srcap.get_animation_list()
			if names.size() > 0 and skel != null:
				var a := srcap.get_animation(names[0]).duplicate() as Animation
				_retarget_anim(a, skel, rel)
				if a.get_track_count() == 0:
					src.queue_free()
					continue
				if anim_name in ANIM_LOOPS:
					a.loop_mode = Animation.LOOP_LINEAR
				if lib.has_animation(anim_name):
					lib.remove_animation(anim_name)
				lib.add_animation(anim_name, a)
		src.queue_free()
	return ap


func _retarget_anim(a: Animation, skel: Skeleton3D, rel: String) -> void:
	# FBX clips point at their own skeleton path; rewrite each track to this model's skeleton
	var i := a.get_track_count() - 1
	while i >= 0:
		var p := str(a.track_get_path(i))
		var c := p.find(":")
		if c < 0 or skel.find_bone(p.substr(c + 1)) == -1:
			a.remove_track(i)
		else:
			var bone := p.substr(c + 1)
			a.track_set_path(i, NodePath(rel + ":" + bone))
			# keep the body in place: drop sideways drift of the hips
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and bone.ends_with("Hips"):
				var n := a.track_get_key_count(i)
				if n > 0:
					var first: Vector3 = a.track_get_key_value(i, 0)
					for k in n:
						var v: Vector3 = a.track_get_key_value(i, k)
						a.track_set_key_value(i, k, Vector3(first.x, v.y, first.z))
		i -= 1


func _load_anim_scene(anim_name: String) -> Node:
	for ext in ["fbx", "glb", "gltf"]:
		var p: String = HERO_DIR + "anim/" + String(anim_name) + "." + String(ext)
		if ResourceLoader.exists(p):
			var ps := load(p) as PackedScene
			if ps != null:
				return ps.instantiate()
	return null


func _connect_anims(u: Dictionary):
	if u.anim != null:
		u.anim.animation_finished.connect(_on_anim_finished.bind(u))


func _on_anim_finished(_anim_name: StringName, u: Dictionary):
	u.busy = false


# plays a clip if the model has it; one-shot clips block the idle/run loop until they end
# dur > 0: the clip is squeezed or stretched to exactly dur seconds (so attacks and hits feel quick)
func _anim_play(u: Dictionary, name: String, one_shot := false, dur := 0.0) -> bool:
	name = _clip(u, name)
	if u.anim == null or not u.anim.has_animation(name):
		return false
	if not one_shot and u.anim.current_animation == name and u.anim.is_playing():
		return true
	var length: float = u.anim.get_animation(name).length
	var spd := 1.0
	if one_shot and dur > 0.0 and length > 0.0:
		spd = length / dur
	u.anim.speed_scale = spd
	u.anim.play(name, 0.1 if one_shot else 0.05)   # idle <-> run switch almost instantly, like the reference
	u.busy = one_shot
	u.busy_t = length / spd if one_shot else 0.0
	return true


# picks one clip at random from the list that exists on this model
func _anim_pick(u: Dictionary, names: Array, one_shot := false, dur := 0.0) -> bool:
	var ok: Array = []
	for n in names:
		var cn := _clip(u, n)
		if u.anim != null and u.anim.has_animation(cn):
			ok.append(cn)
	if ok.is_empty():
		return false
	return _anim_play(u, ok.pick_random(), one_shot, dur)


func _anim_base(u: Dictionary):
	if not u.alive or u.busy:
		return
	if not u.get("esf", false) and not u.get("gord", false) and u.get("hold_t", 0.0) > 0.0:
		_anim_play(u, "hold")   # Rostam stays in Strike3_Hold after the triple strike
		return
	if u.ult != null or u.has("pose_keys"):
		return   # the code pose owns the bones during the ult
	if u.get("gord", false):
		_anim_base_gord(u)
		return
	var base := "idle"
	if u.moved:
		# Esfandiar walks (walk clip, played at double speed); Rostam runs
		base = "walk" if u.esf else "run"
	if u.stun > 0.0:
		base = "idle"   # stunned: the hero stands still (frozen below)
	if u.ult != null and u.ult.t >= ULT_DASH:
		base = "ult_channel"
	_anim_play(u, base)
	# run cadence follows the real speed, so slow steps look slow and full speed looks full
	if u.anim != null:
		u.anim.speed_scale = 0.0 if u.stun > 0.0 else (clampf(u.vel.length() / float(u.get("speed", HERO_SPEED)), 0.7, 1.3) if base == "run" else (2.0 * clampf(u.vel.length() / float(u.get("speed", HERO_SPEED)), 0.7, 1.3) if base == "walk" else 1.0))


# Gordafarid: run_alt while moving (the step speed follows the real speed), idle otherwise
func _anim_base_gord(u: Dictionary) -> void:
	var base := "run_alt" if u.moved else "idle"
	if u.stun > 0.0:
		base = "idle"
	_anim_play(u, base)
	if u.anim != null:
		u.anim.speed_scale = 0.0 if u.stun > 0.0 else (clampf(u.vel.length() / float(u.speed), 0.7, 1.3) if base == "run_alt" else 1.0)


# ---------- effects ----------

func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = col
	m.albedo_texture = _soft_tex()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------- procedural textures (generated at runtime, no image files needed) ----------

var _tex_soft: GradientTexture2D
var _tex_ring: GradientTexture2D
var _tex_streak: GradientTexture2D

func _make_grad(offsets: Array, colors: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	return g

# soft round glow: bright centre, transparent edge
func _soft_tex() -> Texture2D:
	if _tex_soft == null:
		_tex_soft = GradientTexture2D.new()
		_tex_soft.gradient = _make_grad([0.0, 0.4, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		_tex_soft.fill = GradientTexture2D.FILL_RADIAL
		_tex_soft.fill_from = Vector2(0.5, 0.5)
		_tex_soft.fill_to = Vector2(1.0, 0.5)
		_tex_soft.width = 128
		_tex_soft.height = 128
	return _tex_soft

# energy band for rings: bright tube centre, soft edges (torus v runs across the tube)
func _ring_tex() -> Texture2D:
	if _tex_ring == null:
		_tex_ring = GradientTexture2D.new()
		_tex_ring.gradient = _make_grad([0.0, 0.5, 1.0], [Color(1, 1, 1, 0.2), Color(1, 1, 1, 1), Color(1, 1, 1, 0.2)])
		_tex_ring.fill = GradientTexture2D.FILL_LINEAR
		_tex_ring.fill_from = Vector2(0.0, 0.0)
		_tex_ring.fill_to = Vector2(0.0, 1.0)
		_tex_ring.width = 8
		_tex_ring.height = 128
	return _tex_ring

# streak for slash arcs: fades at both tips (arc u runs along the sweep)
func _streak_tex() -> Texture2D:
	if _tex_streak == null:
		_tex_streak = GradientTexture2D.new()
		_tex_streak.gradient = _make_grad([0.0, 0.5, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_tex_streak.fill = GradientTexture2D.FILL_LINEAR
		_tex_streak.fill_from = Vector2(0.0, 0.5)
		_tex_streak.fill_to = Vector2(1.0, 0.5)
		_tex_streak.width = 128
		_tex_streak.height = 8
	return _tex_streak

func _ring_mat(col: Color) -> StandardMaterial3D:
	var m := _glow(col)
	m.albedo_texture = _ring_tex()
	return m

func _streak_mat(col: Color) -> StandardMaterial3D:
	var m := _glow(col)
	m.albedo_texture = _streak_tex()
	return m

# billboard quad material for particles (always faces the camera)
func _particle_mat(col: Color) -> StandardMaterial3D:
	var m := _glow(col)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	return m


const SHOW_FX := true  # false = no particle bursts or rings

# flat ring that grows and fades on the ground
func _fx_ring(pos: Vector3, col: Color, r_end: float, dur: float):
	if not SHOW_FX:
		return
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	mi.mesh = t
	var mat := _ring_mat(col)
	mi.material_override = mat
	mi.position = pos + Vector3(0, 0.05, 0)
	mi.scale = Vector3.ONE * 0.2
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * r_end, dur)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.finished.connect(mi.queue_free)


# short burst of small particles
func _fx_burst(pos: Vector3, col: Color, amount: int, spread: float):
	if not SHOW_FX:
		return
	var p := CPUParticles3D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = spread * 0.5
	p.initial_velocity_max = spread
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.color = col
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	q.material = _particle_mat(col)
	p.mesh = q
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# persistent rings under each hero: root (cyan), silence (purple), slow (blue), channel (orange)
func _build_rings(u: Dictionary):
	var defs := {
		"root": Color(0.3, 0.9, 1.0),
		"silence": Color(0.7, 0.4, 1.0),
		"slow": Color(0.4, 0.6, 1.0),
		"channel": Color(1.0, 0.6, 0.2),
	}
	for key in defs:
		var mi := MeshInstance3D.new()
		var t := TorusMesh.new()
		var r: float = 0.9 if String(key) == "channel" else 0.55
		t.inner_radius = r - 0.08
		t.outer_radius = r
		mi.mesh = t
		mi.material_override = _ring_mat(defs[key])
		mi.position = Vector3(0, 0.05, 0)
		mi.visible = false
		u.node.add_child(mi)
		u.rings[key] = mi


func _update_rings(u: Dictionary, delta: float):
	if u.rings.is_empty():
		return
	u.rings["root"].visible = u.alive and u.root > 0.0
	u.rings["silence"].visible = u.alive and u.silence > 0.0
	u.rings["slow"].visible = u.alive and u.slow > 0.0
	var ch: bool = u.alive and u.ult != null and u.ult.t >= ULT_DASH
	u.rings["channel"].visible = ch
	if ch:
		u.rings["channel"].rotation.y += delta * 3.0


func _hide_rings(u: Dictionary):
	for key in u.rings:
		u.rings[key].visible = false


# ---------- Esfandiar (arena opponent) ----------

# clips come from the character's own glb (embedded AnimationPlayer), so no retargeting is needed
func _setup_esf_anims(model: Node3D) -> AnimationPlayer:
	if model == null:
		return null
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return null
	var lib: AnimationLibrary
	if ap.has_animation_library(&""):
		lib = ap.get_animation_library(&"")
	else:
		lib = AnimationLibrary.new()
		ap.add_animation_library(&"", lib)
	var have: PackedStringArray = ap.get_animation_list()
	var ult_a: Animation = null
	for game_name in ESF_CLIPS:
		var src := ""
		for cand in ESF_CLIPS[game_name]:
			if have.has(cand):
				src = cand
				break
		if src == "":
			continue
		var a := ap.get_animation(src).duplicate() as Animation
		a.loop_mode = Animation.LOOP_LINEAR if game_name in ESF_LOOPS else Animation.LOOP_NONE
		if game_name != "walk":
			_strip_root_xz(a)   # the walk clip stays exactly as it is in the glb
		if game_name == "run":
			_map_swing(a, game_name, lib.get_animation("idle") if lib.has_animation("idle") else null)
		if lib.has_animation(game_name):
			lib.remove_animation(game_name)
		lib.add_animation(game_name, a)
		if game_name == "ult_channel":
			ult_a = a

	# the walk and run clips start from the idle pose (so starting to run looks like leaving idle)
	_match_start_to_idle(lib, ESF_START_BLEND)

	# hit and stun are not in the glb: build them as pose clips from the skeleton (tune angles on the device)
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel != null:
		var rel := str(ap.get_node(ap.root_node).get_path_to(skel))
		if not lib.has_animation("hit"):
			lib.add_animation("hit", _esf_pose_clip(skel, rel, 0.4, false, {
				"Spine01": Vector3(-9, 0, 0), "Spine02": Vector3(-4, 0, 0), "Head": Vector3(-10, 0, 0),
			}, [[0.0, 0.0], [0.1, 1.0], [0.4, 0.0]]))
		if not lib.has_animation("stun"):
			lib.add_animation("stun", _esf_pose_clip(skel, rel, 1.0, true, {
				"Spine": Vector3(15, 0, 0), "Head": Vector3(0, 0, 15),
			}, [[0.0, 1.0], [1.0, 1.0]]))

	# Hefthan: the 7 damage moments of the ult are 7 short slices of the Ult_esfand clip
	if ult_a != null:
		var L := ult_a.length
		for k in ULT_HITS:
			var t0 := float(k) * L / float(ULT_HITS)
			lib.add_animation("ult_hit_%d" % (k + 1), _esf_slice(ult_a, t0, minf(t0 + L / float(ULT_HITS), L)))
	return ap


# shared skill code asks for the Rostam/Esfandiar clip names; Gordafarid maps them to her own clips
const GORD_ALIAS := {
	"tir": "spear_throw", "kamand": "spear_throw", "kamand_1": "spear_throw", "kamand_2": "spear_throw",
	"dash": "spear_dash", "ult_dash": "spear_dash", "ult_channel": "duel_1",
	"ult_hit_1": "duel_1", "ult_hit_2": "duel_2", "ult_hit_3": "duel_3", "ult_hit_4": "duel_4",
	"ult_hit_5": "duel_4", "ult_hit_6": "duel_4", "ult_hit_7": "duel_4",
	"gurz_1": "attack_2", "gurz_2": "attack_3",
}


func _clip(u: Dictionary, n: String) -> String:
	if u.get("gord", false) and GORD_ALIAS.has(n):
		return GORD_ALIAS[n]
	return n


# Gordafarid clips: the glb names are renamed in gurd/assets/model.glb (idle, walk_alt, run_alt, attack_1..3, ...)
func _setup_gord_anims(model: Node3D) -> AnimationPlayer:
	if model == null:
		return null
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return null
	var lib: AnimationLibrary
	if ap.has_animation_library(&""):
		lib = ap.get_animation_library(&"")
	else:
		lib = AnimationLibrary.new()
		ap.add_animation_library(&"", lib)
	var loops := ["idle", "walk_alt", "run_alt"]
	for n in ap.get_animation_list():
		var a := ap.get_animation(n).duplicate() as Animation
		a.loop_mode = Animation.LOOP_LINEAR if n in loops else Animation.LOOP_NONE
		if n in ["walk_alt", "run_alt", "idle"]:
			_strip_root_xz(a)   # stay in place: the game moves the hero, not the clip
		if GORD_ATK_LEN.has(n):
			a = _esf_slice(a, 0.0, GORD_ATK_LEN[n])   # keep only the first swing
		if lib.has_animation(n):
			lib.remove_animation(n)
		lib.add_animation(n, a)
	return ap


# Rostam's model: the Meshy GLB (skeleton and clips inside the file)
func _load_rostam_model() -> Node3D:
	if not ResourceLoader.exists(ROSTAM_GLB):
		return _load_hero_model()
	var ps := load(ROSTAM_GLB) as PackedScene
	if ps == null:
		return _load_hero_model()
	var inst := ps.instantiate() as Node3D
	# the GLB marks the skin as fully metallic, which turns it dark and stony in the game's light:
	# keep its colour texture, make it a non-metal with a matte finish
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		for surf in mesh_inst.mesh.get_surface_count():
			var base := mesh_inst.get_active_material(surf) as BaseMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as BaseMaterial3D
			mat.metallic = 0.0
			mat.roughness = 0.75
			mesh_inst.set_surface_override_material(surf, mat)
	return inst


# maps the game's clip names to the clips inside the GLB (see ROSTAM_CLIPS)
func _setup_rostam_anims(model: Node3D) -> AnimationPlayer:
	if model == null:
		return null
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return null
	var lib: AnimationLibrary
	if ap.has_animation_library(&""):
		lib = ap.get_animation_library(&"")
	else:
		lib = AnimationLibrary.new()
		ap.add_animation_library(&"", lib)
	for game_name in ROSTAM_CLIPS:
		var src := ""
		for cand in ROSTAM_CLIPS[game_name]:
			if ap.has_animation(cand):
				src = cand
				break
		if src == "":
			continue
		var a := ap.get_animation(src).duplicate() as Animation
		var loops: bool = game_name in ["idle", "run", "hold"]
		a.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
		if game_name in ["idle", "run", "hold"]:
			_strip_root_xz(a)   # stay in place: the game moves the hero
		if lib.has_animation(game_name):
			lib.remove_animation(game_name)
		lib.add_animation(game_name, a)
	return ap


# Rostam's mace: 1.5 m long, the grip sits in the PALM of the right hand, the head hangs below
func _attach_rostam_mace(model: Node3D) -> void:
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null or not ResourceLoader.exists(ROSTAM_MACE):
		return
	var real := _find_bone_by_suffix(skel, MACE_BONE)
	var wrist := _find_bone_by_suffix(skel, "RightHand")
	var idx1 := _find_bone_by_suffix(skel, "RightHandIndex1")
	var thumb1 := _find_bone_by_suffix(skel, "RightHandThumb1")
	if real == "" or wrist == "" or idx1 == "" or thumb1 == "":
		return
	var ps := load(ROSTAM_MACE) as PackedScene
	if ps == null:
		return
	# palm side of the hand (skeleton space): perpendicular to the fingers, on the thumb's side
	var b_mid := skel.find_bone(real)
	var mid_pose := skel.get_bone_global_pose(b_mid)
	var wrist_pos := skel.get_bone_global_pose(skel.find_bone(wrist)).origin
	var fingers := (mid_pose.origin - wrist_pos).normalized()
	var across := (skel.get_bone_global_pose(skel.find_bone(idx1)).origin - mid_pose.origin)
	var palm_n := fingers.cross(across).normalized()
	var thumb_side := skel.get_bone_global_pose(skel.find_bone(thumb1)).origin - wrist_pos
	# the thumb test decides the side; the previous build put the grip on the back of the hand, so the side is flipped
	if palm_n.dot(thumb_side) > 0.0:
		palm_n = -palm_n
	# the grip point: a few centimetres from the middle-finger base, toward the palm
	var grip_skel := mid_pose.origin + palm_n * MACE_PALM_OFFSET
	var local_off := mid_pose.basis.inverse() * (grip_skel - mid_pose.origin)
	var ba := BoneAttachment3D.new()
	ba.bone_name = real
	skel.add_child(ba)
	var w := ps.instantiate() as Node3D
	var k: float = model.scale.x   # the fitted height scale of the model, so the length is in metres
	var sc: float = MACE_LEN / (MACE_RAW_LEN * k)
	w.scale = Vector3.ONE * sc
	w.rotation = MACE_ROT
	w.position = -(Basis.from_euler(MACE_ROT) * Vector3(0, MACE_GRIP_RAW * sc, 0))
	# the nudge is measured in Rostam's own directions, then converted into the hand bone's space
	var rb := skel.find_bone(_find_bone_by_suffix(skel, "RightArm"))
	var lb := skel.find_bone(_find_bone_by_suffix(skel, "LeftArm"))
	var hb := skel.find_bone(real)
	if rb >= 0 and lb >= 0 and hb >= 0:
		var right_dir: Vector3 = skel.get_bone_global_pose(rb).origin - skel.get_bone_global_pose(lb).origin
		right_dir.y = 0.0
		if right_dir.length() > 0.001:
			right_dir = right_dir.normalized()
			var nudge_skel: Vector3 = right_dir * MACE_NUDGE_RIGHT + Vector3.UP * MACE_NUDGE_UP
			var hand_pose: Transform3D = skel.get_bone_global_pose(hb)
			var nudge_bone: Vector3 = hand_pose.basis.inverse() * (nudge_skel / k)
			w.position += nudge_bone + local_off
	ba.add_child(w)


# the spear is a separate file: it sits in the right hand, shaft along the forearm
func _attach_gord_spear(model: Node3D) -> void:
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	_attach_weapon(skel, "RightHand", GORD_DIR + "spear.glb", 1.0, Vector3.ZERO, Vector3.ZERO)


# rewrites the first ESF_START_BLEND seconds of walk and run so they start at the idle pose
func _match_start_to_idle(lib: AnimationLibrary, blend_t: float) -> void:
	if not lib.has_animation("idle"):
		return
	var idle: Animation = lib.get_animation("idle")
	for game in ["run"]:
		if not lib.has_animation(game):
			continue
		var src: Animation = lib.get_animation(game)
		var out := Animation.new()
		out.length = src.length
		out.loop_mode = src.loop_mode
		for i in src.get_track_count():
			var path := src.track_get_path(i)
			var ttype := src.track_get_type(i)
			var ti := out.add_track(ttype)
			out.track_set_path(ti, path)
			var idx := _track_index(idle, str(path), ttype)
			var i0: Variant = null
			if idx >= 0 and idle.track_get_key_count(idx) > 0:
				i0 = idle.track_get_key_value(idx, 0)
				out.track_insert_key(ti, 0.0, i0)
			for k in src.track_get_key_count(i):
				var t := src.track_get_key_time(i, k)
				if i0 != null and t == 0.0:
					continue
				var v: Variant = src.track_get_key_value(i, k)
				if i0 != null and t < blend_t:
					v = _blend_value(i0, v, smoothstep(0.0, blend_t, t))
				out.track_insert_key(ti, t, v)
		lib.remove_animation(game)
		lib.add_animation(game, out)


func _track_index(a: Animation, path: String, ttype: int) -> int:
	for i in a.get_track_count():
		if a.track_get_type(i) == ttype and str(a.track_get_path(i)) == path:
			return i
	return -1


func _blend_value(a: Variant, b: Variant, w: float) -> Variant:
	if a is Quaternion and b is Quaternion:
		return (a as Quaternion).slerp(b, w)
	if a is Vector3 and b is Vector3:
		return (a as Vector3).lerp(b, w)
	return b


# a pose clip: bone offsets (degrees, applied in the bone's own frame on top of its rest pose)
# keys: [time, strength] pairs with strength 0..1
func _esf_pose_clip(skel: Skeleton3D, rel: String, length: float, loop: bool, pose: Dictionary, keys: Array) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for bone in pose:
		var bi := skel.find_bone(bone)
		if bi == -1:
			continue
		var ti := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(ti, NodePath(rel + ":" + bone))
		var rest_q: Quaternion = skel.get_bone_rest(bi).basis.get_rotation_quaternion()
		var d: Vector3 = pose[bone] * (PI / 180.0)
		var delta := Quaternion.from_euler(d)
		for kv in keys:
			var q: Quaternion = rest_q * Quaternion.IDENTITY.slerp(delta, kv[1])
			a.rotation_track_insert_key(ti, kv[0], q)
	return a


# a slice of an animation from t0 to t1, moved to start at 0
func _esf_slice(src: Animation, t0: float, t1: float) -> Animation:
	var out := Animation.new()
	out.length = maxf(0.01, t1 - t0)
	out.loop_mode = Animation.LOOP_NONE
	for i in src.get_track_count():
		var ti := out.add_track(src.track_get_type(i))
		out.track_set_path(ti, src.track_get_path(i))
		for k in src.track_get_key_count(i):
			var kt := src.track_get_key_time(i, k)
			if kt >= t0 and kt <= t1:
				out.track_insert_key(ti, kt - t0, src.track_get_key_value(i, k))
	return out


const ESF_ARM_BONES := ["LeftArm", "RightArm", "LeftForeArm", "RightForeArm"]
const ESF_LEG_BONES := ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]


# maps the limb swing of walk/run onto the idle pose: forward up to ESF_*_FWD, backward up to ESF_*_BACK
func _map_swing(a: Animation, clip: String, idle: Animation) -> void:
	var table: Dictionary = ESF_SWING_SIGN.get(clip, {})
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var path := str(a.track_get_path(i))
		var bone := ""
		for b in table:
			if path.ends_with(":" + String(b)):
				bone = String(b)
				break
		if bone == "":
			continue
		var n := a.track_get_key_count(i)
		if n < 2:
			continue
		var sg: float = float(table[bone])
		var is_arm := ESF_ARM_BONES.has(bone)
		var fwd_lim := deg_to_rad(ESF_ARM_FWD if is_arm else ESF_LEG_FWD)
		var back_lim := deg_to_rad(ESF_ARM_BACK if is_arm else ESF_LEG_BACK)
		# deviation of every key from the first key (the idle pose)
		var q0: Quaternion = a.track_get_key_value(i, 0)
		if idle != null:
			var ii := _track_index(idle, path, Animation.TYPE_ROTATION_3D)
			if ii >= 0 and idle.track_get_key_count(ii) > 0:
				q0 = idle.track_get_key_value(ii, 0)   # the idle pose is the centre of the swing
		var axes: Array[Vector3] = []
		var angs: Array[float] = []
		for k in n:
			var dq: Quaternion = (q0.inverse() * (a.track_get_key_value(i, k) as Quaternion)).normalized()
			if dq.w < 0.0:
				dq = -dq
			var ang := 2.0 * acos(clampf(dq.w, -1.0, 1.0))
			var sn := sqrt(maxf(1.0 - dq.w * dq.w, 0.0))
			var ax := Vector3(dq.x, dq.y, dq.z) / sn if sn > 0.000001 else Vector3.RIGHT
			axes.append(ax)
			angs.append(ang)
		# the swing axis: the axis of the largest deviation
		var km := 0
		for k in n:
			if angs[k] > angs[km]:
				km = k
		var ref: Vector3 = axes[km]
		# forward-positive swing value per key
		var fwd: Array[float] = []
		var mx := 0.0
		var mn := 0.0
		for k in n:
			var sgn := 1.0 if axes[k].dot(ref) >= 0.0 else -1.0
			var v := sg * sgn * angs[k]
			fwd.append(v)
			mx = maxf(mx, v)
			mn = minf(mn, v)
		for k in n:
			var v: float = fwd[k]
			if v >= 0.0:
				v = v * fwd_lim / maxf(mx, 0.0001)
			else:
				v = v * back_lim / maxf(-mn, 0.0001)
			a.track_set_key_value(i, k, (q0 * Quaternion(ref, sg * v)).normalized())


# keeps the body in place: the Hips' sideways and forward drift is removed (the code moves the unit)
func _strip_root_xz(a: Animation) -> void:
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_POSITION_3D:
			continue
		if not str(a.track_get_path(i)).ends_with("Hips"):
			continue
		var n := a.track_get_key_count(i)
		if n == 0:
			continue
		var first: Vector3 = a.track_get_key_value(i, 0)
		for k in n:
			var v: Vector3 = a.track_get_key_value(i, k)
			a.track_set_key_value(i, k, Vector3(first.x, v.y, first.z))


# sword in the right hand, scabbard on the hips (rigid, so they are not skinned)
func _attach_esf_weapons(model: Node3D) -> void:
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	# sword: flipped so the blade points along the fingers (hand +Y), and the grip sits at the hand bone
	var sw_rot := Vector3(PI, 0, -0.8)   # tilted across the body, as in the reference
	# the grip (sword-local y = GRIP_Y) must land exactly on the hand bone: offset = -(rotated grip point)
	var grip_local := Basis.from_euler(sw_rot) * Vector3(0, ESF_SWORD_SCALE * ESF_SWORD_GRIP_Y, 0)
	_attach_weapon(skel, "RightHand", ESF_DIR + "sword.glb", ESF_SWORD_SCALE, -grip_local, sw_rot)


# bone names in the Esfandiar model carry a number prefix ("22RightHand"), so match by ending
func _find_bone_by_suffix(skel: Skeleton3D, suffix: String) -> String:
	if skel.find_bone(suffix) != -1:
		return suffix
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		if n.ends_with(suffix):
			return n
	return ""


func _attach_weapon(skel: Skeleton3D, bone: String, path: String, sc: float, offset: Vector3, rot: Vector3) -> void:
	var real := _find_bone_by_suffix(skel, bone)
	if real == "" or not ResourceLoader.exists(path):
		return
	bone = real
	var ps := load(path) as PackedScene
	if ps == null:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var w := ps.instantiate() as Node3D
	w.scale = Vector3.ONE * sc
	w.rotation = rot
	w.position = offset
	ba.add_child(w)


# ---------- helpers: model, damage numbers, environment ----------

func _load_hero_model(dir: String = HERO_DIR) -> Node3D:
	# Models are loaded through Godot's importer. Godot must import the file first
	# (it creates a .import file next to it when the project is opened).
	for ext in ["fbx", "glb", "gltf"]:
		var p: String = dir + "model." + String(ext)
		if ResourceLoader.exists(p):
			var ps := load(p) as PackedScene
			if ps != null:
				return ps.instantiate()
	return null


func _fit_model(model: Node3D, node: Node3D, h: float = HERO_H):
	model.scale = Vector3.ONE
	var box := _model_bounds(model)
	if box.size.y <= 0.0:
		return
	model.scale = Vector3.ONE * (h / box.size.y)
	box = _model_bounds(model)
	var c := box.get_center()
	var base := node.global_position
	model.global_position += Vector3(base.x - c.x, base.y - box.position.y, base.z - c.z)


func _model_bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


func _capsule(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.8
	mi.mesh = cap
	mi.position = Vector3(0, 0.9, 0)
	mi.material_override = _solid(col, 0.7)
	return mi


func _dmg_num(pos: Vector3, amount: float, col := Color(1, 0.95, 0.5)):
	if not show_dmg:
		return
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.font_size = 64
	l.pixel_size = 0.01
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.position = pos
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position", pos + Vector3(0, 1.0, 0), 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _build_camera():
	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.position = P.pos + CAM_OFFSET * cam_zoom
	cam.look_at(P.pos + Vector3(0, 1.2, 0), Vector3.UP)
	cam.current = true


func _build_environment():
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.72)
	env.ambient_light_energy = 0.8
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_ground():
	var body := StaticBody3D.new()
	add_child(body)
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARENA_R
	cyl.bottom_radius = ARENA_R
	cyl.height = 0.4
	cyl.radial_segments = 64
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = Vector3(0, -0.2, 0)
	mi.material_override = _dirt_material()
	body.add_child(mi)
	var shape := CylinderShape3D.new()
	shape.radius = ARENA_R
	shape.height = 0.4
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, -0.2, 0)
	body.add_child(cs)


# dark grey floor with a grid: one tile is 4 m, one grid cell is 1 m
func _dirt_material() -> StandardMaterial3D:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(0.24, 0.24, 0.25))
	var line := Color(0.15, 0.15, 0.16)
	for i in n:
		var edge := (i % 64 == 0) or (i == n - 1)
		for k in n:
			if edge:
				img.set_pixel(i, k, line)
				img.set_pixel(k, i, line)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1)
	m.albedo_texture = tex
	m.roughness = 1.0
	m.metallic_specular = 0.1   # low shine from the light
	m.uv1_scale = Vector3(ARENA_R * 2.0 / 4.0, ARENA_R * 2.0 / 4.0, 1)
	return m


func _build_wall():
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_in := ARENA_R
	var r_out := ARENA_R + WALL_T
	for i in WALL_SEG:
		var a0 := TAU * i / WALL_SEG
		var a1 := TAU * (i + 1) / WALL_SEG
		var am := (a0 + a1) * 0.5
		var shade := rng.randf_range(0.42, 0.58)
		var col := Color(shade, shade * 0.97, shade * 0.92)
		var top_col := col.lightened(0.12)
		_quad(st,
			_p(r_out, a0, 0.0), _p(r_out, a1, 0.0),
			_p(r_out, a1, WALL_H), _p(r_out, a0, WALL_H),
			Vector3(cos(am), 0, sin(am)), col)
		_quad(st,
			_p(r_in, a1, 0.0), _p(r_in, a0, 0.0),
			_p(r_in, a0, WALL_H), _p(r_in, a1, WALL_H),
			Vector3(-cos(am), 0, -sin(am)), col)
		_quad(st,
			_p(r_in, a0, WALL_H), _p(r_in, a1, WALL_H),
			_p(r_out, a1, WALL_H), _p(r_out, a0, WALL_H),
			Vector3.UP, top_col)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := StaticBody3D.new()
	add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)


func _p(r: float, a: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, col: Color):
	for v in [p0, p1, p2, p0, p2, p3]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(v)


func _build_flags():
	_flag(FLAG_P, C_PLAYER)    # our base (SW)
	_flag(FLAG_E, C_ENEMY)     # enemy base (NE)


func _flag(base: Vector3, col: Color):
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.07
	cyl.height = 3.0
	pole.mesh = cyl
	pole.position = base + Vector3(0, 1.5, 0)
	pole.material_override = _solid(Color(0.85, 0.85, 0.8), 0.5)
	add_child(pole)
	var cloth := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.3, 0.9, 0.04)
	cloth.mesh = box
	cloth.position = base + Vector3(0.65, 2.6, 0)
	cloth.material_override = _solid(col, 0.8)
	add_child(cloth)


func _solid(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


# ---------- menu buttons: recall, shop, emote, settings, ping ----------

# returns true when the tap hit one of the menu buttons
func _menu_centers(vp: Vector2) -> Dictionary:
	return {
		"shop": Vector2(vp.x - 32.0, vp.y * 0.123),
		"queue": Vector2(vp.x - 96.0, vp.y * 0.123),
		"emote": Vector2(vp.x - 32.0, vp.y * 0.203),
		"ping": Vector2(vp.x - 32.0, vp.y * 0.283),
		"recall": vp * Vector2(0.509, 0.887),
		"settings": Vector2(254.0, 61.0),
	}


func _menu_button_tap(p: Vector2, vp: Vector2) -> bool:
	var mc := _menu_centers(vp)
	var targets := [
		[mc.recall, ROW_RADIUS + 10.0, _recall_pressed],
		[mc.shop, MENU_RADIUS + 10.0, _open_shop],
		[mc.queue, MENU_RADIUS + 10.0, _buy_queue],
		[mc.emote, MENU_RADIUS + 10.0, _open_emote],
		[mc.settings, MENU_RADIUS + 10.0, _open_settings],
		[mc.ping, MENU_RADIUS + 10.0, _ping_pressed],
	]
	for t in targets:
		if p.distance_to(t[0]) < t[1]:
			t[2].call()
			return true
	return false


func _update_menu(delta: float) -> void:
	recall_cd = maxf(0.0, recall_cd - delta)
	ping_cd = maxf(0.0, ping_cd - delta)
	if recall_t > 0.0:
		# moving, stun, root, ult or death cancels the recall
		if not P.alive or P.stun > 0.0 or P.root > 0.0 or P.ult != null or _move_input().length() > 0.1:
			recall_t = 0.0
		else:
			recall_t -= delta
			if recall_t <= 0.0:
				_do_recall()
	if ping_t > 0.0:
		ping_t -= delta
		ping_tick -= delta
		if ping_tick <= 0.0:
			ping_tick = 0.5
			_vfx_ring(ping_pos, Color(1.0, 0.9, 0.3), 2.5, 0.5)
	if emote_t > 0.0:
		emote_t -= delta
		if emote_t <= 0.0 and emote_label != null:
			emote_label.visible = false


func _recall_pressed() -> void:
	if game_over or not P.alive or recall_t > 0.0 or recall_cd > 0.0:
		return
	recall_t = RECALL_TIME


func _do_recall() -> void:
	recall_t = 0.0
	recall_cd = RECALL_CD
	_vfx_burst(P.pos + Vector3(0, 1.0, 0), Color(0.4, 0.8, 1.0), 14, 2.0)
	P.pos = P.spawn
	P.vel = Vector2.ZERO
	_vfx_burst(P.spawn + Vector3(0, 1.0, 0), Color(0.4, 0.8, 1.0), 14, 2.0)
	_face_now(P, E.pos)


func _ping_pressed() -> void:
	if game_over or ping_cd > 0.0:
		return
	ping_cd = PING_CD
	ping_t = PING_TIME
	ping_tick = 0.0
	ping_pos = E.pos


func _show_emote(text: String) -> void:
	if emote_label == null:
		emote_label = Label3D.new()
		emote_label.font_size = 72
		emote_label.pixel_size = 0.01
		emote_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		emote_label.no_depth_test = true
		emote_label.outline_size = 12
		P.node.add_child(emote_label)
	emote_label.text = text
	emote_label.position = Vector3(0, 2.8, 0)
	emote_label.visible = true
	emote_t = 2.0


func _emote_pick(text: String) -> void:
	_show_emote(text)
	_close_panel()


func _open_emote() -> void:
	var rows := []
	for e in EMOTES:
		rows.append([e, _emote_pick.bind(e)])
	_open_panel("شکلک‌ها", rows)




func _open_settings() -> void:
	var rows := [
		["سایه‌ها: " + ("روشن" if sun_light.shadow_enabled else "خاموش"), _toggle_shadows],
		["فاصله دوربین: " + ZOOM_NAMES[zoom_idx], _cycle_zoom],
		["عدد آسیب: " + ("روشن" if show_dmg else "خاموش"), _toggle_dmg],
		["بازگشت به انتخاب قهرمان", _back_to_select],
	]
	_open_panel("تنظیمات", rows)


func _toggle_shadows() -> void:
	sun_light.shadow_enabled = not sun_light.shadow_enabled
	_open_settings()


func _cycle_zoom() -> void:
	zoom_idx = (zoom_idx + 1) % ZOOM_STEPS.size()
	cam_zoom = ZOOM_STEPS[zoom_idx]
	_open_settings()


func _toggle_dmg() -> void:
	show_dmg = not show_dmg
	_open_settings()


func _back_to_select() -> void:
	get_tree().change_scene_to_file("res://select.tscn")


# a centred panel with one button per row; a row with a null action is a plain line
func _open_panel(title: String, rows: Array) -> void:
	_close_panel()
	panel = CanvasLayer.new()
	panel.layer = 8
	add_child(panel)
	var full := CenterContainer.new()
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(full)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.96)
	sb.border_color = Color(1.0, 0.82, 0.35)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(18)
	pc.add_theme_stylebox_override("panel", sb)
	full.add_child(pc)
	panel_box = pc
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pc.add_child(box)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	box.add_child(t)
	for row in rows:
		if row[1] == null:
			var lb := Label.new()
			lb.text = row[0]
			lb.add_theme_font_size_override("font_size", 20)
			lb.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
			box.add_child(lb)
			continue
		var b := Button.new()
		b.text = row[0]
		b.custom_minimum_size = Vector2(320, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
		_style_round_button(b, Color(1.0, 0.82, 0.35))
		b.pressed.connect(row[1])
		box.add_child(b)
	var close := Button.new()
	close.text = "بستن"
	close.custom_minimum_size = Vector2(320, 56)
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	_style_round_button(close, Color(1.0, 0.82, 0.35))
	close.pressed.connect(_close_panel)
	box.add_child(close)


func _close_panel() -> void:
	if panel != null:
		panel.queue_free()
		panel = null
	panel_box = null


# ---------- economy and shop ----------

var shop_style := "grid"    # "grid" = design 1 (cards), "detail" = design 2 (list + details)
var shop_sel := 0


func _at_base(u: Dictionary) -> bool:
	return _flat(u.pos, u.spawn) <= SHOP_RANGE


func _can_buy(u: Dictionary, it: Dictionary) -> bool:
	return not u[it.flag] and u.gold >= it.price


func _buy(u: Dictionary, it: Dictionary) -> bool:
	if not _can_buy(u, it):
		return false
	u.gold -= it.price
	u[it.flag] = true
	_recalc_stats(u)
	return true


# derives max hp and armor from the items the hero owns
func _recalc_stats(u: Dictionary) -> void:
	var old_max: float = u.max_hp
	var lv := float(u.lvl - 1)
	u.max_hp = HERO_MAX_HP + LVL_HP * lv + (HELMET_HP if u.has_helmet else 0.0) + (400.0 if u.has_separ else 0.0) + (600.0 if u.has_koh else 0.0) + (200.0 if u.has_sayeh else 0.0)
	u.hp = minf(u.hp + maxf(0.0, u.max_hp - old_max), u.max_hp)
	u.armor = BAYAN_ARMOR + LVL_ARMOR * lv + (ZARE_ARMOR if u.has_zare else 0.0) + (20.0 if u.has_babr else 0.0) + (15.0 if u.has_separ else 0.0) + (35.0 if u.has_zartosht else 0.0) + (40.0 if u.has_sangi else 0.0) + (GORD_ZAREH_ARMOR if u.has_zarehp else 0.0) + (GORD_CHAKMEH_ARMOR if u.has_chakmeh else 0.0)
	var red := 0.0
	if u.has_helmet:
		red += HELMET_CC_RESIST
	if u.has_khodbabri:
		red += 0.15
	if u.has_negin:
		red += 0.2
	if u.has_zanjirp:
		red += 0.4
	u.cc_red = minf(0.6, red)
	u.dmg_red = (ESF_PASSIVE_RED if u.esf else 0.0) + (0.10 if u.has_jaushan else 0.0)


# the AI buys the next queued item when it has the gold
func _ai_shop(u: Dictionary) -> void:
	var nxt := _next_queued(u)
	if not nxt.is_empty() and u.gold >= float(nxt.price):
		u.gold -= float(nxt.price)
		u[nxt.flag] = true
		_recalc_stats(u)


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.96)
	sb.border_color = Color(1.0, 0.82, 0.35)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(16)
	return sb


func _mk_button(text: String, cb: Callable, w := 200.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	_style_round_button(b, Color(1.0, 0.82, 0.35))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _txt(text: String, size: int, color := Color(1.0, 0.92, 0.7)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _item_tex(it: Dictionary) -> Texture2D:
	# drop res://items/<name>.png to replace the placeholder icon
	var path := "res://items/%s.png" % String(it.flag).trim_prefix("has_")
	if ResourceLoader.exists(path):
		return load(path)
	return _icon(it.icon)


func _buy_queue() -> void:
	var nxt := _next_queued(P)
	if not nxt.is_empty():
		_buy(P, nxt)


# store: icons only; an item is bright when it can be bought now, dim otherwise

# ---------- hero levels ----------

func _xp_need(lvl: int) -> float:
	return XP_BASE + XP_STEP * float(lvl)


# ultimate rank: 1 from level 4, 2 from level 8, 3 from level 13



func _gain_xp(u: Dictionary, amount: float) -> void:
	if u.lvl >= MAX_LEVEL:
		return
	u.xp += amount
	while u.lvl < MAX_LEVEL and u.xp >= _xp_need(u.lvl):
		u.xp -= _xp_need(u.lvl)
		u.lvl += 1
		_recalc_stats(u)
		_award_points(u, 1)
		_vlevel_fx(u)
	if u.lvl >= MAX_LEVEL:
		u.xp = 0.0


func _level_fx(u: Dictionary) -> void:
	var l := Label3D.new()
	l.text = "LV %d" % u.lvl
	l.font_size = 64
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 12
	l.modulate = Color(1.0, 0.85, 0.3)
	add_child(l)
	l.position = u.pos + Vector3(0, 3.0, 0)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.2, 1.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2)
	tw.tween_callback(l.queue_free)
	_vfx_ring(u.pos, Color(1.0, 0.85, 0.3), 2.5, 0.6)


# cooldown multiplier for kamand and tir: shorter with each hero level



# ---------- HUD art: shared layer + per-hero skill buttons ----------
# res://hud/shared/overlay.png                  full-screen layer for all heroes (frames, joystick base, bars)
# res://hud/heroes/<hero>/<slot>.png             the four hero-specific buttons: attack, skill, tir, ult
const HERO_SLOTS := ["attack", "skill", "tir", "ult"]

var _tex_cache := {}


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func _hero_key() -> String:
	return String(Engine.get_meta("player_hero", "rostam"))


func _hud_icon(name: String) -> Texture2D:
	if name in HERO_SLOTS or name == "item" or name == "cloak":
		var t := _tex("res://hud/heroes/%s/%s.png" % [_hero_key(), name])
		if t != null:
			return t
	return _icon(name)


# ---------- abilities: levels, stats and new spells ----------

func _hero_of(u: Dictionary) -> String:
	if u.get("gord", false):
		return "gordafarid"
	return "esfandiar" if u.esf else "rostam"


func _cap(u: Dictionary, ab: String) -> int:
	if ab == "tir":
		return CAP_TIR
	if ab == "kam":
		return CAP_KAM
	return 3 if u.esf else CAP_HAFT


# each point raises the first ability (in order) that is not yet at its cap
func _award_points(u: Dictionary, n: int) -> void:
	for _i in n:
		for ab in ABILITY_ORDER:
			if u["lv_" + ab] < _cap(u, ab):
				u["lv_" + ab] += 1
				break


func _kam_stats(u: Dictionary) -> Dictionary:
	var i: int = u.lv_kam - 1
	if u.esf:
		return {"mana": ALMAS_MANAS[i], "cd": ALMAS_CDS[i], "range": TIR_RANGE, "dmg": ALMAS_DMGS[i], "root": 0.0}
	return {"mana": KAM_MANAS[i], "cd": KAM_CDS[i], "range": KAM_RANGES[i], "root": KAM_ROOTS[i], "dmg": 0.0}


func _tir_stats(u: Dictionary) -> Dictionary:
	var i: int = u.lv_tir - 1
	if u.esf:
		return {"mana": GARD_MANAS[i], "cd": GARD_CDS[i], "range": GARD_RANGE, "dmg": GARD_DMGS[i]}
	var bonus := 1.2 if u.has_tir2 else 1.0
	var cut := 0.9 if u.has_tir2 else 1.0
	return {"mana": TIR_MANAS[i], "cd": TIR_CDS[i] * cut, "range": TIR_RANGE, "dmg": TIR_DMGS[i] * bonus}


func _haft_stats(u: Dictionary) -> Dictionary:
	var i: int = u.lv_haft - 1
	if u.esf:
		return {"mana": ESF_HAFT_MANAS[i], "cd": ESF_HAFT_CDS[i], "dmg": ESF_HAFT_DMGS[i]}
	return {"mana": HAFT_MANAS[i], "cd": HAFT_CDS[i], "dmg": HAFT_DMGS[i]}


func _ult_interval(u: Dictionary) -> float:
	return ESF_HAFT_INTERVAL if u.esf else ULT_INTERVAL


func _tir_ready(u: Dictionary) -> bool:
	if u.get("gord", false):
		return _gord_ready(u, "yurish")
	return _can_cast(u) and u.tir_cd <= 0.0 and u.mana >= _tir_stats(u).mana and (u.esf or u.tir == null)


# a projectile: rostam's tir (double head) or esfandiar's tir almasi (stun)
func _cast_shot(u: Dictionary, kind: String) -> void:
	var st: Dictionary = _kam_stats(u) if kind == "almas" else _tir_stats(u)
	if not _can_cast(u) or u.tir != null or u.mana < st.mana:
		return
	if (kind == "almas" and u.kam_cd > 0.0) or (kind == "tir" and u.tir_cd > 0.0):
		return
	var t = _in_range(u, st.range)
	if t == null:
		return
	u.mana -= st.mana
	if kind == "almas":
		u.kam_cd = st.cd
	else:
		u.tir_cd = st.cd
	var start: Vector3 = u.pos + Vector3(0, 1.2, 0)
	var aim: Vector3 = t.pos + Vector3(0, 1.2, 0)
	u.tir = {"start": start, "aim": aim, "t": 0.0, "dur": maxf(0.05, _flat(start, aim) / TIR_SPEED), "kind": kind, "dmg": st.dmg}
	_view_head(u, true)
	_anim_pick(u, ["tir", "attack_3", "attack"], true, TIR_ANIM)
	_view_shot_start(kind, start, aim)


# rostam's second head: lands a moment later on the same target
func _tir_second(u: Dictionary, o: Dictionary, dmg: float) -> void:
	if not is_inside_tree() or not u.alive or not o.alive:
		return
	if o.esf:
		_deal(u, o, dmg * (1.0 + ESF_WEAK_BONUS), true)   # full damage: ignores armor and the passive
	else:
		_deal(u, o, dmg)
	_view_ring(o.pos, Color(1, 0.6, 0.3), 1.0, 0.25)


# gardoone: a line in front of esfandiar at the target; slows what it crosses
func _cast_gard(u: Dictionary) -> void:
	var st := _tir_stats(u)
	if not _can_cast(u) or u.tir_cd > 0.0 or u.mana < st.mana:
		return
	var t = _in_range(u, st.range)
	if t == null:
		return
	u.mana -= st.mana
	u.tir_cd = st.cd
	_face(u, t.pos)
	_anim_pick(u, ["tir", "attack_3", "attack"], true, TIR_ANIM)
	var dir: Vector3 = t.pos - u.pos
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	get_tree().create_timer(GARD_DELAY).timeout.connect(_land_gard.bind(u, dir, st.dmg))
	_vsheet("gard_cast", u.pos + Vector3(0, 1.0, 0), 2.8, 0.6)


func _land_gard(u: Dictionary, dir: Vector3, dmg: float) -> void:
	if not is_inside_tree() or not u.alive:
		return
	_vfx_flipbook(ESF_SHEET_DIR + ESF_SHEET["gard_slash"], u.pos + Vector3(0, 0.6, 0), u.pos + Vector3(0, 0.6, 0) + dir * GARD_RANGE, 3.6, 0.5, Color(1, 1, 1))
	var o := _other(u)
	if not o.alive:
		return
	var rel: Vector3 = o.pos - u.pos
	rel.y = 0.0
	var along := rel.dot(dir)
	var across := (rel - dir * along).length()
	if along > 0.0 and along <= GARD_RANGE and across < GARD_W + HERO_R:
		_deal(u, o, dmg)
		_cc_apply(o, "slow", GARD_SLOW_T, GARD_SLOW, false)


func _regen_rate(u: Dictionary) -> float:
	var r := 0.0
	if u.has_zare:
		r += ZARE_REGEN
	if u.has_babr:
		r += 2.0
	if u.has_ghalb:
		r += 4.0
	if u.has_sayeh:
		r += 2.0
	return r


# ---------- flipbook effects (sprite sheets, 4 columns x 4 rows, 16 frames) ----------

const ROSTAM_SHEET_DIR := "res://fx/rostam_fx/"
const ROSTAM_SHEET := {
	"basic_mace": "01_rostam_basic_mace.jpg",
	"mace_cleave": "02_rostam_mace_cleave.jpg",
	"gurz_smash": "03_rostam_gurz_smash.jpg",
	"kamand_cast": "04_rostam_kamand_cast.jpg",
	"kamand_pull": "05_rostam_kamand_pull.jpg",
	"tir_trail": "06_rostam_tir_trail.jpg",
	"tir_impact": "07_rostam_tir_impact.jpg",
	"haft_hit": "08_rostam_haft_hit.jpg",
	"haft_final": "09_rostam_haft_final.jpg",
	"rakhsh_dash": "10_rostam_rakhsh_dash.jpg",
}
const ESF_SHEET_DIR := "res://fx/esf_fx/"
const ESF_SHEET := {
	"basic": "01_esf_basic_slash.jpg",
	"almas_trail": "02_almas_trail.jpg",
	"almas_impact": "03_almas_impact.jpg",
	"gard_cast": "04_gard_cast.jpg",
	"gard_slash": "05_gard_slash.jpg",
	"tigh_burst": "06_tigh_burst.jpg",
	"ult_hit": "07_ult_hit.jpg",
	"ult_final": "08_ult_final.jpg",
	"dash": "09_dash_dust.jpg",
	"stun": "10_stun_stars.jpg",
}
const GORD_SHEET_DIR := "res://fx/gord_fx/"
const GORD_FX_SCALE := 2.0   # all Gordafarid effect sizes are doubled
const GORD_SHEET := {
	"basic": "01_ice_crescent_slash.jpg",
	"strike_ring": "02_ice_ring_pulse.jpg",
	"final_strike": "03_glacial_tempest.jpg",
	"cloak": "04_blizzard_vortex.jpg",
	"horse": "05_frost_mist_trail.jpg",
	"mist": "05_frost_mist_trail.jpg",
	"cloak_off": "06_ring_shatter_burst.jpg",
	"yurish_arc": "07_ice_crescent_arc.jpg",
	"mark": "08_rune_hexagram.jpg",
	"jump_spark": "09_ice_starburst.jpg",
	"hamavard_burst": "11_ice_spiked_star.jpg",
}


# plays one of the Gordafarid sheets on a camera-facing quad; parent=null puts it in the world at pos
func _sheet(key: String, pos: Vector3, size: float, dur: float, parent: Node3D = null, loops := false) -> MeshInstance3D:
	var path: String = ""
	if key.begins_with("gord_"):   # gordafarid's own sheet: "gord_" + name (some names exist in other heroes too)
		path = GORD_SHEET_DIR + String(GORD_SHEET[key.substr(5)])
	elif ROSTAM_SHEET.has(key):
		path = ROSTAM_SHEET_DIR + String(ROSTAM_SHEET[key])
	elif ESF_SHEET.has(key):
		path = ESF_SHEET_DIR + String(ESF_SHEET[key])
	else:
		path = GORD_SHEET_DIR + String(GORD_SHEET[key])
	size *= GORD_FX_SCALE
	if not SHOW_FX or not ResourceLoader.exists(path):
		return null
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(path)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.uv1_scale = Vector3(0.25, 0.25, 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	if parent != null:
		parent.add_child(mi)
		mi.position = pos
	else:
		add_child(mi)
		mi.global_position = pos
	var tw := create_tween()
	if loops:
		tw.set_loops()
	tw.tween_method(func(t: float):
		var idx := mini(15, int(t * 16.0))
		mat.uv1_offset = Vector3(float(idx % 4) * 0.25, float(idx / 4) * 0.25, 0.0), 0.0, 1.0, dur)
	if not loops:
		tw.tween_callback(mi.queue_free)
	return mi

# plays a flipbook on a camera-facing quad that travels from a to b while the frames run
func _fx_flipbook(path: String, a: Vector3, b: Vector3, size: float, dur: float, tint: Color) -> void:
	if not SHOW_FX or not ResourceLoader.exists(path):
		return
	var cols := 4
	var rows := 4
	var frames := 16
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(path)
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.uv1_scale = Vector3(1.0 / cols, 1.0 / rows, 1.0)
	mat.uv1_offset = Vector3(0, 0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = a + Vector3(0, 1.1, 0)
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "position", b + Vector3(0, 1.1, 0), dur)
	tw.tween_method(func(t: float):
		var idx := mini(frames - 1, int(t * frames))
		mat.uv1_offset = Vector3(float(idx % cols) / cols, float(idx / cols) / rows, 0.0), 0.0, 1.0, dur)
	tw.set_parallel(false)
	tw.tween_callback(mi.queue_free)


# ---------- Gordafarid native GPU effects (built with Godot particles, no plugin) ----------

# a glowing trail that follows the spear from the hand to the target
func _gpu_spear_trail(from: Vector3, to: Vector3, col: Color, dur: float) -> void:
	if not SHOW_FX:
		return
	var p := GPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.6
	p.local_coords = false
	# the 4x4 flipbook of the spear sweep (16 frames), played once over each particle's life
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = load("res://assets/fx/gord_spear_flipbook.png")
	mat.albedo_color = col
	mat.particles_anim_h_frames = 4
	mat.particles_anim_v_frames = 4
	mat.particles_anim_loop = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	p.draw_pass_1 = _quad_mesh(1.6, mat)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.8
	pm.scale_max = 1.0
	pm.anim_speed_min = 1.0
	pm.anim_speed_max = 1.0
	pm.color = col
	p.process_material = pm
	p.position = from
	add_child(p)
	p.emitting = true
	var tw := create_tween()
	tw.tween_property(p, "position", to, dur)
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(0.7)
	tw.tween_callback(p.queue_free)


# a one-shot radial burst of glowing particles (the hamavard final wave)
func _gpu_wave(pos: Vector3, col: Color, amount: int, speed: float) -> void:
	if not SHOW_FX:
		return
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.draw_pass_1 = _quad_mesh(0.35, _particle_mat(col))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = speed * 0.6
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -2.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color = col
	p.process_material = pm
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# a slow, soft grey mist that keeps swirling around a hero while the cloak is on
func _gpu_mist(parent: Node3D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 1.6
	p.local_coords = true
	p.position = Vector3(0, 1.0, 0)
	p.draw_pass_1 = _quad_mesh(0.9, _particle_mat(Color(0.7, 0.75, 0.8, 0.5)))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.7
	pm.direction = Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.2
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.8
	pm.scale_max = 1.6
	pm.color = Color(0.7, 0.75, 0.8, 0.5)
	p.process_material = pm
	parent.add_child(p)
	p.emitting = true
	return p


func _quad_mesh(size: float, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	return q


# ---------- Gordafarid effects (spec v3) ----------

# a glowing line from a to b (the silver spear path, the light trail of a dash)
func _fx_line(a: Vector3, b: Vector3, col: Color, width: float, dur: float) -> void:
	if not SHOW_FX:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var len := a.distance_to(b)
	bm.size = Vector3(width, width, maxf(0.05, len))
	mi.mesh = bm
	var mat := _streak_mat(col)
	mi.material_override = mat
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	if len > 0.01:
		mi.look_at(b, Vector3.UP)
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.finished.connect(mi.queue_free)


# a curved slash: a polyline through points, fading out
func _fx_polyline(pts: Array, col: Color, width: float, dur: float) -> void:
	if not SHOW_FX:
		return
	for i in range(pts.size() - 1):
		_vfx_line(pts[i], pts[i + 1], col, width, dur)


# a ring that stays on a moving node (the neyze mark) and fades after hold seconds
func _fx_mark_ring(parent: Node3D, col: Color, radius: float, hold: float) -> void:
	if not SHOW_FX:
		return
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	mi.mesh = t
	var mat := _ring_mat(col)
	mi.material_override = mat
	mi.position = Vector3(0, 0.05, 0)
	mi.scale = Vector3.ONE * radius
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_interval(hold - 0.4)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.4)
	tw.finished.connect(mi.queue_free)


# dust under the feet: flat soft discs dropped along a path
func _fx_dust_path(from: Vector3, to: Vector3, col: Color, dur: float) -> void:
	if not SHOW_FX:
		return
	var steps := 6
	for i in range(steps + 1):
		var p := from.lerp(to, float(i) / float(steps))
		p.y = 0.05
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.45
		cm.bottom_radius = 0.45
		cm.height = 0.02
		mi.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = col
		mi.material_override = mat
		mi.position = p
		add_child(mi)
		var tw := create_tween()
		tw.tween_interval(dur * float(i) / float(steps))
		tw.tween_property(mat, "albedo_color:a", 0.0, dur * 0.6)
		tw.finished.connect(mi.queue_free)


# the grey cloak mist around a hero; returns the node so it can be removed later
func _fx_cloak_mist(parent: Node3D) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 0.75
	cm.height = 2.3
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.6, 0.65, 0.28)
	mi.material_override = mat
	mi.position = Vector3(0, 1.15, 0)
	parent.add_child(mi)
	return mi


# ---------- Gordafarid abilities ----------

# ---------- Gordafarid: skills, passive, horse ----------

func _gord_ready(u: Dictionary, slot: String) -> bool:
	match slot:
		"yurish":
			return _can_cast(u) and u.tir_cd <= 0.0 and u.mana >= GORD_YURISH_MANA[u.lv_tir - 1]
		"neyze":
			return _can_cast(u) and u.kam_cd <= 0.0 and u.mana >= GORD_NEYZE_MANA[u.lv_kam - 1]
		"hamavard":
			return u.lvl >= ULT_LEVEL and _can_cast(u) and u.ult_cd <= 0.0 and u.mana >= GORD_HAMAVARD_MANA[u.lv_haft - 1]
		"horse":
			return _can_move(u) and u.dash_cd <= 0.0
	return false


# every skill or attack breaks the cloak; the timer starts again
func _gord_act(u: Dictionary) -> void:
	u.quiet_t = 0.0
	_cloak_off(u)


func _cloak_off(u: Dictionary) -> void:
	if not u.get("cloak", false):
		return
	u.cloak = false
	if u.get("cloak_fx", null) != null and is_instance_valid(u.cloak_fx):
		_view_free_cloak(u)
	u.cloak_fx = null
	_vsheet("cloak_off", u.pos + Vector3(0, 0.1, 0), 2.4, 0.4)   # gold wave: the veil comes off
	_anim_play(u, "cloak_off", true, 0.4)


func _cloak_on(u: Dictionary) -> void:
	if u.get("cloak", false):
		return
	u.cloak = true
	u.cloak_fx = _vsheet("cloak", Vector3(0, 1.0, 0), 2.6, 1.6, u.node, true)
	u.cloak_t = GORD_CLOAK_LEN + (GORD_AMAME_EXTRA if u.get("has_amame", false) else 0.0)
	_anim_play(u, "cloak_on", true, 0.5)


# per frame: the mark runs out; after 5 s without damage the cloak comes on
func _gord_tick(u: Dictionary, delta: float) -> void:
	if not u.get("gord", false) or not u.alive:
		return
	u.mark = maxf(0.0, u.mark - delta)
	# the cloak starts only from its button; it ends when its time runs out, when she attacks or casts, or on death
	if u.cloak:
		u.cloak_t -= delta
		if u.cloak_t <= 0.0:
			_cloak_off(u)


# abilities deal extra damage to a hero marked by the neyze
func _gord_hit(u: Dictionary, o: Dictionary, raw: float) -> void:
	var dmg := raw * (1.0 + GORD_MARK_BONUS) if o.mark > 0.0 else raw
	_deal(u, o, dmg)


func _gord_yurish(u: Dictionary) -> void:
	if not _gord_ready(u, "yurish"):
		return
	var t = _in_range(u, GORD_YURISH_RANGE)
	if t == null:
		return
	_gord_act(u)
	u.mana -= GORD_YURISH_MANA[u.lv_tir - 1]
	u.tir_cd = GORD_YURISH_CD[u.lv_tir - 1]
	_face(u, t.pos)
	var to: Vector3 = t.pos - u.pos
	to.y = 0.0
	var dest: Vector3 = u.pos + to.normalized() * maxf(0.0, to.length() - 1.2)
	_slide(u, dest, 0.25)
	_anim_play(u, "spear_dash", true, 0.4)
	_vsheet("horse", (u.pos + dest) * 0.5 + Vector3(0, 0.6, 0), 3.0, 0.4)
	var dmg: float = GORD_YURISH_DMG[u.lv_tir - 1]
	get_tree().create_timer(0.25).timeout.connect(_gord_yurish_hit.bind(u, t, dmg))


func _gord_yurish_hit(u: Dictionary, t: Dictionary, dmg: float) -> void:
	if not is_inside_tree() or not u.alive or not t.alive:
		return
	if _flat(u.pos, t.pos) <= 2.5:   # the spear line
		_gord_hit(u, t, dmg)
		_vfx_ring(t.pos, Color(0.6, 0.85, 1.0), 1.2, 0.25)
		_vsheet("yurish_arc", (u.pos + t.pos) * 0.5 + Vector3(0, 1.0, 0), 2.6, 0.35)
		_vshake(0.08, 0.15)


func _gord_neyze(u: Dictionary) -> void:
	if not _gord_ready(u, "neyze"):
		return
	var rng: float = GORD_NEYZE_RANGE[u.lv_kam - 1] + (GORD_NIZET_RANGE if u.get("has_nizet", false) else 0.0)
	var t = _in_range(u, rng)
	if t == null:
		return
	_gord_act(u)
	u.mana -= GORD_NEYZE_MANA[u.lv_kam - 1]
	u.kam_cd = GORD_NEYZE_CD[u.lv_kam - 1]
	_face(u, t.pos)
	_anim_play(u, "spear_throw", true, 0.6)
	_vfx_flipbook(GORD_FLIPBOOK, u.pos + Vector3(0, 0.6, 0), t.pos + Vector3(0, 0.6, 0), 3.2 * GORD_FX_SCALE, 0.6, Color(1.6, 1.6, 1.6))
	var dmg: float = GORD_NEYZE_DMG[u.lv_kam - 1]
	get_tree().create_timer(0.6).timeout.connect(_gord_neyze_hit.bind(u, t, dmg))


func _gord_neyze_hit(u: Dictionary, t: Dictionary, dmg: float) -> void:
	if not is_inside_tree() or not u.alive or not t.alive:
		return
	_gord_hit(u, t, dmg)
	_cc_apply(t, "mark", GORD_MARK_T, 0.0, false)
	_vsheet("mark", Vector3(0, 0.05, 0), [1.6, 2.0, 2.4][u.lv_kam - 1], GORD_MARK_T, t.node)
	_vshake(0.06, 0.12)


func _gord_hamavard(u: Dictionary) -> void:
	if not _gord_ready(u, "hamavard"):
		return
	var t = _in_range(u, GORD_HAMAVARD_RANGE)
	if t == null:
		return
	_gord_act(u)
	u.mana -= GORD_HAMAVARD_MANA[u.lv_haft - 1]
	u.ult_cd = GORD_HAMAVARD_CD[u.lv_haft - 1]
	# she is locked until the last strike; each strike snaps to the spot 0.7 m from the target
	# (north, west, east, south), faces the target and hits; the target is rooted so the spots stay exact
	u.duel_lock = true
	get_tree().create_timer(GORD_HAMAVARD_HIT_T[3] + 0.4).timeout.connect(func(): u.duel_lock = false)
	_cc_apply(t, "root", GORD_HAMAVARD_HIT_T[3] + 0.3, 0.0, false)
	_face(u, t.pos)
	_vsheet("jump_spark", u.pos + Vector3(0, 1.0, 0), 2.4, 0.6)
	_anim_play(u, "duel_1", true, GORD_HAMAVARD_HIT_T[0])   # wind-up: the first strike follows
	var per_hit: float = GORD_HAMAVARD_DMG[u.lv_haft - 1] / 4.0
	for k in 4:
		get_tree().create_timer(GORD_HAMAVARD_HIT_T[k]).timeout.connect(_gord_duel_hit.bind(u, t, per_hit, k))


# a curved blue slash in front of the hero, toward the target
func _gord_arc_fx(u: Dictionary, t: Dictionary, reach: float, col: Color) -> void:
	var o: Vector3 = u.pos
	var d: Vector3 = t.pos - o
	d.y = 0.0
	if d.length() < 0.01:
		return
	d = d.normalized()
	var pts := []
	for i in range(7):
		var ang := -0.9 + 1.8 * float(i) / 6.0
		var v := d.rotated(Vector3.UP, ang) * reach
		pts.append(o + Vector3(0, 1.1, 0) + v)
	_vfx_polyline(pts, col, 0.08, 0.3)


# the spot for strike k, 0.7 m from the target (k: 0 north, 1 east, 2 west, 3 south); clamped to the arena
func _duel_pos(t: Dictionary, k: int) -> Vector3:
	var pos: Vector3 = t.pos + GORD_DUEL_OFFSETS[k]
	var lim := ARENA_R - HERO_R
	var flat := Vector2(pos.x, pos.z)
	if flat.length() > lim:
		flat = flat.normalized() * lim
		pos.x = flat.x
		pos.z = flat.y
	return pos


func _gord_duel_hit(u: Dictionary, t: Dictionary, per_hit: float, k: int) -> void:
	if not is_inside_tree() or not u.alive or not t.alive:
		return
	u.pos = _duel_pos(t, k)   # snap to the strike spot
	_face(u, t.pos)
	_anim_play(u, "duel_%d" % (k + 1), true, 0.3)
	_gord_hit(u, t, per_hit)
	_vsheet("strike_ring", t.pos + Vector3(0, 0.05, 0), 2.2, 0.45)
	_vshake(0.12, 0.2)   # light shake per strike
	if k == 3:
		_vshake(0.35, 0.5)   # strong shake on the final wave
		_cc_apply(t, "stun", 1.5)   # the last strike stuns
		_vsheet("final_strike", t.pos + Vector3(0, 1.0, 0), 4.0, 0.9)   # last strike: blue spear smoke


# the horse: a quick dash with dust
func _gord_horse(u: Dictionary) -> void:
	if not _gord_ready(u, "horse"):
		return
	var d: Vector2 = _unit_input(u) if (u.is_player or server_mode) else Vector2.ZERO
	var dir := Vector3(d.x, 0, d.y)
	if dir.length() < 0.01:
		dir = Vector3(sin(u.yaw), 0, cos(u.yaw))
	dir = dir.normalized()
	var dest: Vector3 = u.pos + dir * BOOT_DASH_DIST
	var lim := ARENA_R - HERO_R
	var flat := Vector2(dest.x, dest.z)
	if flat.length() > lim:
		flat = flat.normalized() * lim
		dest.x = flat.x
		dest.z = flat.y
	u.dash_cd = GORD_HORSE_CD
	_vsheet("horse", (u.pos + dest) * 0.5 + Vector3(0, 0.6, 0), 4.0, 0.6)
	u.dash_cd = GORD_HORSE_CD
	u.dash_t = BOOT_DASH_T
	u.vel = Vector2.ZERO
	_slide(u, dest, BOOT_DASH_T)
	_vfx_burst(u.pos + Vector3(0, 0.1, 0), Color(0.7, 0.55, 0.3), 12, 2.0)


# ---------- store and queues per hero ----------

func _queue_of(u: Dictionary) -> Array:
	if server_mode and int(u.get("side", -1)) == 1 and Engine.has_meta("net_remote_queue"):
		return Engine.get_meta("net_remote_queue")
	if u.is_player and Engine.has_meta("player_queue"):
		return Engine.get_meta("player_queue")
	if u.get("remote", false) and Engine.has_meta("net_remote_queue"):
		return Engine.get_meta("net_remote_queue")   # online: the other player's own item order
	if u.get("gord", false):
		return QUEUE_GORD
	return QUEUE_ESF if u.esf else QUEUE_ROSTAM


func _next_queued(u: Dictionary) -> Dictionary:
	for f in _queue_of(u):
		if not u[f]:
			for it in ITEMS:
				if it.flag == f:
					return it
	return {}


# shared items plus the ones for this hero
func _store_list(u: Dictionary) -> Array:
	var out := []
	for it in ITEMS:
		var h: String = it.get("hero", "")
		if h == "" or h == _hero_of(u):
			out.append(it)
	return out


func _store_buy(it: Dictionary) -> void:
	if client_mode:
		return
	_buy(P, it)
	_open_shop()


var shop_cat := "attack"


func _store_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.35)
	sb.border_color = Color(1.0, 0.82, 0.35, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(12)
	return sb


func _set_cat(cat: String) -> void:
	shop_cat = cat
	_open_shop()


func _open_shop() -> void:
	_close_panel()
	panel = CanvasLayer.new()
	panel.layer = 8
	add_child(panel)
	# a vertical panel next to the store button: two item columns wide
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _store_style())
	var vp := get_viewport().get_visible_rect().size
	pc.position = Vector2(vp.x - 232.0, 48.0)
	panel.add_child(pc)
	panel_box = pc
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	pc.add_child(root)
	root.add_child(_txt("%d" % int(P.gold), 18, Color(1.0, 0.85, 0.3)))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	root.add_child(tabs)
	for cat in [["attack", "حمله"], ["defense", "دفاع"], ["utility", "کمکی"]]:
		var tb := _mk_button(cat[1], _set_cat.bind(cat[0]), 48.0)
		tb.custom_minimum_size = Vector2(48, 28)
		tb.add_theme_font_size_override("font_size", 12)
		if cat[0] == shop_cat:
			tb.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		tabs.add_child(tb)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	for it in _store_list(P):
		if ITEM_CAT.get(it.flag, "defense") != shop_cat:
			continue
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var ib := Button.new()
		ib.icon = _item_tex(it)
		ib.expand_icon = true
		ib.custom_minimum_size = Vector2(60, 60)
		ib.tooltip_text = it.name_fa
		_style_round_button(ib, Color(1.0, 0.82, 0.35))
		var can: bool = (not P[it.flag]) and P.gold >= float(it.price)
		ib.modulate = Color(1, 1, 1, 1) if can else Color(1, 1, 1, 0.3)
		ib.disabled = not can
		if can:
			ib.pressed.connect(_store_buy.bind(it))
		cell.add_child(ib)
		var lb := _txt(it.name_fa, 10)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.custom_minimum_size = Vector2(70, 0)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(lb)
		grid.add_child(cell)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(150, 400)
	sc.add_child(grid)
	root.add_child(sc)



# ---------- gardoone-ye tigh-dar: active item for esfandiar ----------

func _item_ready(u: Dictionary) -> bool:
	if u.get("gord", false):
		return _gord_ready(u, "horse")
	if u.esf:
		return u.has_tigh and _can_cast(u) and u.item_cd <= 0.0 and u.mana >= TIGH_MANA
	return _can_cast(u) and u.kam == null and u.item_cd <= 0.0 and u.mana >= ITEM_KAM_MANA


func _cast_tigh_item(u: Dictionary) -> void:
	if not u.has_tigh or not _can_cast(u) or u.item_cd > 0.0 or u.mana < TIGH_MANA:
		return
	var t = _in_range(u, TIGH_RANGE)
	if t == null:
		return
	u.mana -= TIGH_MANA
	u.item_cd = TIGH_CD
	_face(u, t.pos)
	_anim_pick(u, ["tir", "attack_3", "attack"], true, TIR_ANIM)
	_vfx_ring(t.pos, Color(0.6, 0.9, 1.0), TIGH_R, TIGH_DELAY)
	get_tree().create_timer(TIGH_DELAY).timeout.connect(_land_tigh.bind(u, t))


func _land_tigh(u: Dictionary, t: Dictionary) -> void:
	if not is_inside_tree() or not u.alive:
		return
	var dir: Vector3 = t.pos - u.pos
	dir.y = 0.0
	_vsheet("tigh_burst", t.pos + Vector3(0, 0.5, 0), 3.6, 0.5)
	if t.alive:
		_deal(u, t, TIGH_DMG)
		_cc_apply(t, "slow", TIGH_SLOW_T, TIGH_SLOW, false)
	_area(u, t, TIGH_R, t, TIGH_DMG * 0.5)


# ---------- stun effect: yellow stars orbiting the head while stunned ----------

func _stun_fx(u: Dictionary, _delta: float) -> void:
	var on: bool = u.alive and u.stun > 0.0
	if on and u.get("stun_sheet") == null:
		u["stun_sheet"] = _vsheet("stun", Vector3(0, (ESF_H if u.esf else HERO_H) * 0.95, 0), 1.8, 1.0, u.node, true)
	elif not on and u.get("stun_sheet") != null:
		if is_instance_valid(u.stun_sheet):
			u.stun_sheet.queue_free()
		u["stun_sheet"] = null


# ---------- online combat events ----------

# ---------- event bus: the simulation announces what happened; the network layer listens ----------
signal sim_event(kind: String, data: Dictionary)


func _ev(kind: String, data: Dictionary) -> void:
	sim_event.emit(kind, data)


func _net_send(kind: String, data: Dictionary) -> void:
	_ev(kind, data)


# a hit on the remote hero: it is applied on the other player's screen; here only the blow is shown
func _net_hit_out(src: Dictionary, dst: Dictionary, raw: float, pure: bool) -> float:
	if src.get("gord", false):
		_gord_act(src)
	_net_send("hit", {"raw": raw, "pure": pure})
	_view_hit(dst, src, 0.0, false)
	return 0.0


# an effect sheet that is also shown on the other player's screen
func _sheet_net(key: String, pos: Vector3, size: float, dur: float) -> MeshInstance3D:
	_net_send("sheet", {"k": key, "pos": pos, "size": size, "dur": dur})
	return _vsheet(key, pos, size, dur)


# events from the other player: the remote hero E attacks, or our hero P is hit
func _on_net_event(kind: String, data: Dictionary) -> void:
	match kind:
		"atk":
			var u := E
			if not u.alive:
				return
			var dur: float = float(data.get("dur", ATK_ANIM))
			if bool(data.get("gz", false)):
				_anim_pick(u, ["gurz_1", "gurz_2"], true, dur)
			elif not _anim_play(u, String(data.get("n", "attack_1")), true, dur):
				_anim_play(u, "attack", true, dur)
			_vlunge(u)
		"hit":
			var got: float = _deal(E, P, float(data.get("raw", 0.0)), bool(data.get("pure", false)))
			_net_send("dmg", {"n": got})
		"dmg":
			# our hit landed on the remote hero: show the number and apply our lifesteal
			var n: float = float(data.get("n", 0.0))
			if E.node != null:
				_vdmg_num(E.pos + Vector3(0, 2.2, 0), n, Color(1, 0.95, 0.5))
			if P.get("has_khoon", false) and P.alive:
				P.hp = minf(P.max_hp, P.hp + n * KHOON_LIFESTEAL)
			if P.get("has_dastane", false) and P.alive:
				P.hp = minf(P.max_hp, P.hp + n * GORD_DASTANE_LIFE)
		"slide":
			_slide(P, P.pos + (data.get("d", Vector3.ZERO) as Vector3), float(data.get("dur", 0.3)))
		"cc":
			_cc_local(P, String(data.get("f", "stun")), float(data.get("d", 0.0)), float(data.get("a", 0.0)), bool(data.get("r", true)))
		"ult_cancel":
			_cancel_ult(P)
		"sheet":
			_vsheet(String(data.get("k", "")), data.get("pos", Vector3.ZERO) as Vector3, float(data.get("size", 1.0)), float(data.get("dur", 0.3)))


# ---------- online 1 v 1 ----------

func _net_init() -> void:
	net = load("res://net_sync.gd").new()
	net.name = "NetSync"
	add_child(net)
	net.setup(String(Engine.get_meta("net_role", "host")) == "host", get_tree().root.get_node_or_null("NetRelay"))
	net.event.connect(_on_net_event)
	sim_event.connect(func(k: String, d: Dictionary): net.send_event(k, d))   # online: every sim event goes to the other player
	E["remote"] = true   # the other player's hero: its hp and hits come from the network


# host: moves the client's hero (E) from its input; client: moves its own hero (P) locally and
# follows the host's copy; the host's hero (E) is shown from the snapshots
func _net_step(delta: float) -> void:
	var pxz := Vector2(P.pos.x, P.pos.z)
	var exz := Vector2(E.pos.x, E.pos.z)
	net.tick(delta, pxz, exz, _move_input())
	net.send_state(P.hp, P.alive, delta)
	if net.has_hp:
		if net.remote_alive:
			if E.alive:
				E.hp = net.remote_hp
		elif E.alive:
			_kill(E, P)   # the other hero died on its own screen; P gets the kill here
	if net.is_host:
		var d: Vector2 = net.remote_dir if net.input_fresh() else Vector2.ZERO
		if not E.alive or E.stun > 0.0 or E.root > 0.0 or E.ult != null:
			d = Vector2.ZERO
		_move_unit(E, d, delta, float(E.get("speed", HERO_SPEED)))
	else:
		if net.has_auth() and net.auth_fresh():
			var cur := Vector2(P.pos.x, P.pos.z)
			var a: Vector2 = net.auth_client()
			if cur.distance_to(a) > 1.2:
				P.pos = Vector3(a.x, P.pos.y, P.pos.z)
				P.pos = Vector3(P.pos.x, P.pos.y, a.y)
		var rp: Vector2 = net.remote_pos()
		var before := Vector2(E.pos.x, E.pos.z)
		E.pos = Vector3(rp.x, E.pos.y, E.pos.z)
		E.pos = Vector3(E.pos.x, E.pos.y, rp.y)
		var v := (rp - before) / maxf(delta, 0.001)
		E.vel = v
		E.moved = v.length() > MOVE_EPS
		if v.length() > 0.3:
			var want := atan2(v.x, v.y) + FACE_OFFSET
			E.yaw = lerp_angle(E.yaw, want, 1.0 - exp(-delta * TURN_SPEED))

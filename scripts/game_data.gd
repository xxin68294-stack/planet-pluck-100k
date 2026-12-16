class_name GameData
extends RefCounted

const TOTAL_HAIRS: int = 100000
const PLANET_RADIUS: float = 48.0
const BASE_CLEAR_RADIUS: float = 6.8

# 5 concentric hair biomes back-calculated for a true ~2-3 hour 100k-hair progression (no mid-game collapse!)
const HAIR_ZONES: Array[Dictionary] = [
	{
		"id": 0,
		"name": "浅层绒发区",
		"max_dist": 17.0,
		"hp": 10.0,
		"coin": 1
	},
	{
		"id": 1,
		"name": "浓密黑发林",
		"max_dist": 34.0,
		"hp": 140.0,
		"coin": 6
	},
	{
		"id": 2,
		"name": "粗硬钢丝带",
		"max_dist": 55.0,
		"hp": 2200.0,
		"coin": 35
	},
	{
		"id": 3,
		"name": "深根巨发带",
		"max_dist": 78.0,
		"hp": 36000.0,
		"coin": 210
	},
	{
		"id": 4,
		"name": "传说铁发原",
		"max_dist": 999.0,
		"hp": 650000.0,
		"coin": 1400
	}
]

const TOOLS: Array[Dictionary] = [
	{
		"id": 0,
		"name": "眉镊",
		"subtitle": "单点拔萝卜",
		"desc": "基础拔力 1 · 每次 1 根 · 起步手动打通第一片发林",
		"cost": 0,
		"range": 4.2,
		"radius": 0.65,
		"max_pluck": 1,
		"power": 1.0,
		"cooldown": 0.26,
		"continuous": false,
		"pull_style": "tweezer",
		"accent": Color(0.24, 0.56, 0.94)
	},
	{
		"id": 1,
		"name": "宽头夹",
		"subtitle": "一夹一小撮",
		"desc": "基础拔力 4.5 · 每次 2 根 · 轻松清理浅层绒发区",
		"cost": 220,
		"range": 4.8,
		"radius": 1.35,
		"max_pluck": 2,
		"power": 4.5,
		"cooldown": 0.25,
		"continuous": false,
		"pull_style": "clamp",
		"accent": Color(0.14, 0.68, 0.60)
	},
	{
		"id": 2,
		"name": "强力胶带",
		"subtitle": "成片撕飞",
		"desc": "基础拔力 28 · 每次 4 根 · 突破浓密黑发林主力工具",
		"cost": 3200,
		"range": 5.8,
		"radius": 2.15,
		"max_pluck": 4,
		"power": 28.0,
		"cooldown": 0.27,
		"continuous": true,
		"pull_style": "tape",
		"accent": Color(0.92, 0.64, 0.12)
	},
	{
		"id": 3,
		"name": "电动推子",
		"subtitle": "嗡嗡开出亮通道",
		"desc": "基础拔力 220 · 每次 8 根 · 挺进粗硬钢丝带开路利器",
		"cost": 48000,
		"range": 6.5,
		"radius": 3.00,
		"max_pluck": 8,
		"power": 220.0,
		"cooldown": 0.18,
		"continuous": true,
		"pull_style": "clipper",
		"accent": Color(0.18, 0.72, 0.44)
	},
	{
		"id": 4,
		"name": "工业吸尘器",
		"subtitle": "漩涡连根吸入",
		"desc": "基础拔力 2,400 · 每次 16 根 · 大范围卷动深根巨发带",
		"cost": 750000,
		"range": 9.8,
		"radius": 4.80,
		"max_pluck": 16,
		"power": 2400.0,
		"cooldown": 0.16,
		"continuous": true,
		"pull_style": "vacuum",
		"accent": Color(0.90, 0.40, 0.26)
	},
	{
		"id": 5,
		"name": "黑洞激光脱毛仪",
		"subtitle": "终局清场光束",
		"desc": "基础拔力 32,000 · 每次 34 根 · 横扫传说铁发原冲刺大卤蛋",
		"cost": 14000000,
		"range": 17.0,
		"radius": 8.20,
		"max_pluck": 34,
		"power": 32000.0,
		"cooldown": 0.15,
		"continuous": true,
		"pull_style": "laser",
		"accent": Color(0.52, 0.34, 0.90)
	}
]

# 8 well-paced Augment (强化) milestones spread across the 3-hour journey (~1 every 20-25 min)
const QUESTS: Array[Dictionary] = [
	{
		"id": "q_m1",
		"title": "破冰起步 0.05%",
		"desc": "累计拔掉 50 根头发",
		"type": "total_plucked",
		"target": 50,
		"tier": "silver"
	},
	{
		"id": "q_m2",
		"title": "林缘开荒 0.3%",
		"desc": "累计拔掉 300 根头发",
		"type": "total_plucked",
		"target": 300,
		"tier": "silver"
	},
	{
		"id": "q_m3",
		"title": "初露头皮 1.2%",
		"desc": "累计拔掉 1,200 根头发",
		"type": "total_plucked",
		"target": 1200,
		"tier": "silver"
	},
	{
		"id": "q_m4",
		"title": "开辟通道 4%",
		"desc": "清除全星球 4% 头发 (4,000 根)",
		"type": "total_plucked",
		"target": 4000,
		"tier": "gold"
	},
	{
		"id": "q_m5",
		"title": "发林纵深 10%",
		"desc": "清除全星球 10% 头发 (10,000 根)",
		"type": "total_plucked",
		"target": 10000,
		"tier": "gold"
	},
	{
		"id": "q_m6",
		"title": "头顶放光 22%",
		"desc": "清除全星球 22% 头发 (22,000 根)",
		"type": "total_plucked",
		"target": 22000,
		"tier": "gold"
	},
	{
		"id": "q_m7",
		"title": "半颗卤蛋 42%",
		"desc": "清除全星球 42% 头发 (42,000 根)",
		"type": "total_plucked",
		"target": 42000,
		"tier": "prismatic"
	},
	{
		"id": "q_m8",
		"title": "终局冲锋 68%",
		"desc": "清除全星球 68% 头发 (68,000 根)",
		"type": "total_plucked",
		"target": 68000,
		"tier": "prismatic"
	}
]

# 30 Build-Archetype + Universal Free-Pick Augments (强化)!
# 5 Core Build Trees (暴击流 / 共振流 / 连击流 / 跑打流 / 协同流) with strict `requires` prerequisites,
# PLUS 4 Universal Free-Pick cards per tier so players can freely mix builds or stay flexible!
const AUGMENTS: Dictionary = {
	"silver": [
		{
			"id": "s_crit_hands",
			"arch": "crit",
			"name": "精准暴击手",
			"tag": "暴击流 · 起步",
			"desc": "开启【暴击流】！手动拉扯获得 20% 概率触发「发根暴击」，造成 2.4 倍拔力，解锁后续黄金/虹彩暴击进阶。",
			"effect": "crit",
			"chance": 0.20,
			"mult": 2.4
		},
		{
			"id": "s_resonance",
			"arch": "resonance",
			"name": "毛囊共振",
			"tag": "共振流 · 起步",
			"desc": "开启【共振流】！每拔断 1 根头发，引发毛囊震荡，对周围 2 根头发同步造成 65% 连锁拉扯。",
			"effect": "resonance",
			"value": 2,
			"radius": 2.4,
			"dmg_ratio": 0.65
		},
		{
			"id": "s_hot_streak",
			"arch": "streak",
			"name": "热手连击",
			"tag": "连击流 · 起步",
			"desc": "开启【连击流】！连续拔发叠层「热手」（最高 15 层），每层提升 2.2% 攻速与拔力，越拔越顺手。",
			"effect": "hot_streak",
			"max_stacks": 15,
			"per_stack": 0.022
		},
		{
			"id": "s_bald_skate",
			"arch": "mobility",
			"name": "光头滑步",
			"tag": "跑打流 · 起步",
			"desc": "开启【跑打流】！在秃地上移速 +18%、跳跃更高，并在浓密发林中减少 30% 减速阻力。",
			"effect": "mobility",
			"drag_reduce": 0.30,
			"jump_bonus": 0.22,
			"bald_speed": 0.18
		},
		{
			"id": "s_spring_flea",
			"arch": "helper",
			"name": "跳蚤双连跳",
			"tag": "协同流 · 起步",
			"desc": "开启【协同流】！免费招募 2 只小跳蚤，并解锁「连环弹跳」：跳蚤拔断头发时有 35% 概率立刻追加一跳。",
			"effect": "flea_combo",
			"count": 2,
			"double_chance": 0.35
		},
		{
			"id": "s_first_tug",
			"arch": "free",
			"name": "蓄力猛拽",
			"tag": "通用 · 蓄力爆发",
			"desc": "停手 0.9 秒后的下一次手动发力触发「猛拽」，本次拔力翻倍并震松周围 2 根发根。",
			"effect": "first_tug",
			"bonus": 1.0,
			"splash": 2
		},
		{
			"id": "s_golden_radar",
			"arch": "free",
			"name": "金色呆毛雷达",
			"tag": "通用 · 金发机制",
			"desc": "头皮立刻冒出 8 根 8 倍收益金色呆毛，且后续金色呆毛刷新频率明显提升。",
			"effect": "golden_surge",
			"value": 8,
			"mult": 8
		},
		{
			"id": "s_follicle_chest",
			"arch": "free",
			"name": "发根寻宝",
			"tag": "通用 · 宝箱寻宝",
			"desc": "每拔断 1 根头发，都有 10% 概率爆出一个「发根小宝箱」，随机获得该区域 1～5 倍毛囊币！",
			"effect": "treasure_chance",
			"chance": 0.10,
			"min_mult": 1,
			"max_mult": 5
		},
		{
			"id": "s_wide_grip",
			"arch": "free",
			"name": "顺手多抓",
			"tag": "通用 · 广域手感",
			"desc": "所有手持工具的作用半径 +15%，单次拉扯根数上限 +15%，清林手感更舒畅。",
			"effect": "wide_sweep",
			"reach_mult": 1.15,
			"pluck_mult": 1.15
		}
	],
	"gold": [
		{
			"id": "g_crit_burst",
			"arch": "crit",
			"requires": ["s_crit_hands"],
			"name": "致命发根爆裂",
			"tag": "暴击流 · 进阶",
			"desc": "暴击率额外 +14%，暴击倍率跃升至 3.2 倍；暴击拔断时立刻炸飞周围 4 根头发的韧性！",
			"effect": "crit",
			"chance": 0.14,
			"mult": 3.2,
			"crit_splash": 4
		},
		{
			"id": "g_crit_gold",
			"arch": "crit",
			"requires": ["s_crit_hands"],
			"name": "暴击掘金手",
			"tag": "暴击流 · 掘金",
			"desc": "暴击率 +8%；每次触发发根暴击拔断，都会额外掉落 1.5 倍暴击毛囊币！",
			"effect": "crit_gold",
			"chance": 0.08,
			"coin_bonus": 1.5
		},
		{
			"id": "g_shockwave",
			"arch": "resonance",
			"requires": ["s_resonance"],
			"name": "冲击波共振",
			"tag": "共振流 · 进阶",
			"desc": "毛囊共振大幅扩散：连锁目标 +3、共振半径扩至 3.8m、传导拔力升至 85% 并附带 15% 拔力增益。",
			"effect": "resonance",
			"value": 3,
			"radius": 3.8,
			"dmg_ratio": 0.85,
			"power_mult": 1.15
		},
		{
			"id": "g_resonance_aftershock",
			"arch": "resonance",
			"requires": ["s_resonance"],
			"name": "余震回响波",
			"tag": "共振流 · 余震",
			"desc": "毛囊共振拔断头发时，有 45% 概率在落点追加一次二次余震，再震荡周围 3 根头发！",
			"effect": "resonance_aftershock",
			"chance": 0.45,
			"count": 3
		},
		{
			"id": "g_streak_tempo",
			"arch": "streak",
			"requires": ["s_hot_streak"],
			"name": "狂热节拍器",
			"tag": "连击流 · 进阶",
			"desc": "热手连击上限扩展至 22 层、衰减减半；达到 15 层以上时每次拔断额外溅射周围 2 根头发！",
			"effect": "hot_streak",
			"max_stacks": 22,
			"per_stack": 0.026,
			"decay_mult": 0.5,
			"splash_at_15": 2
		},
		{
			"id": "g_run_and_pluck",
			"arch": "mobility",
			"requires": ["s_bald_skate"],
			"name": "疾风跑拔术",
			"tag": "跑打流 · 进阶",
			"desc": "按住 Shift 奔跑或跳跃滞空时操作工具，攻速 +30%、作用范围 +25%，跑图割草两不误！",
			"effect": "run_pluck",
			"speed_bonus": 0.30,
			"reach_bonus": 0.25
		},
		{
			"id": "g_windbreaker",
			"arch": "mobility",
			"requires": ["s_bald_skate"],
			"name": "破风除障靴",
			"tag": "跑打流 · 清障",
			"desc": "发林减速阻力再减 45%，且按住 Shift 冲刺穿过发林时会自动顺手扯松脚边头发！",
			"effect": "sprint_trample",
			"drag_reduce": 0.45,
			"trample_ratio": 0.45
		},
		{
			"id": "g_helper_overdrive",
			"arch": "helper",
			"requires": ["s_spring_flea"],
			"name": "工兵特训营",
			"tag": "协同流 · 特训",
			"desc": "立即增援 2 只小跳蚤；全体跳蚤与无人机拔力 +45%、单趟搬运容量 +40%！",
			"effect": "helper_boost",
			"dmg_mult": 1.45,
			"carry_mult": 1.40,
			"fleas": 2
		},
		{
			"id": "g_bald_overdrive",
			"arch": "free",
			"name": "卤蛋反光过载",
			"tag": "通用 · 越秃越强",
			"desc": "头皮越秃反光越耀眼！每拔秃 1% 全星球头发，攻速与拔力同步持续成长。",
			"effect": "bald_overdrive",
			"value": 0.009,
			"power_mult": 1.16
		},
		{
			"id": "g_golden_wave",
			"arch": "free",
			"name": "黄金呆毛浪潮",
			"tag": "通用 · 10倍金发",
			"desc": "金色白发收益升至 10 倍，立刻刷出 14 根，拔出金色呆毛时引爆周围 5 根震荡！",
			"effect": "golden_surge",
			"value": 14,
			"mult": 10,
			"burst": 5
		},
		{
			"id": "g_cyclone_sweep",
			"arch": "free",
			"name": "旋风广域收割",
			"tag": "通用 · 范围质变",
			"desc": "所有手持工具作用半径 +22%、单次拉扯根数 +25%，更易一次清出宽阔光头通道。",
			"effect": "wide_sweep",
			"reach_mult": 1.22,
			"pluck_mult": 1.25
		},
		{
			"id": "g_follicle_alchemy",
			"arch": "free",
			"name": "毛囊软化炼金",
			"tag": "通用 · 软化增收",
			"desc": "全局拔力 +22%，同时所有毛囊币获取永久 +30%，平滑渡过中后期高韧性发区。",
			"effect": "power_coin",
			"power_mult": 1.22,
			"coin_mult": 0.30
		}
	],
	"prismatic": [
		{
			"id": "p_crit_overlord",
			"arch": "crit",
			"requires": ["s_crit_hands"],
			"name": "必杀发根处刑",
			"tag": "暴击流 · 终极",
			"desc": "暴击率再 +18%、暴击倍率跃升至 4.2 倍；触发暴击时直接秒杀韧性低于 40% 的顽固硬发！",
			"effect": "crit_overlord",
			"chance": 0.18,
			"mult": 4.2,
			"crit_execute": 0.40
		},
		{
			"id": "p_super_resonance",
			"arch": "resonance",
			"requires": ["s_resonance"],
			"name": "超频连锁矩阵",
			"tag": "共振流 · 终极",
			"desc": "连锁目标 +8、半径扩至 5.8m、100% 满额传导拔力，且基础拔力 +30%，一拔震倒一整片！",
			"effect": "resonance",
			"value": 8,
			"radius": 5.8,
			"dmg_ratio": 1.0,
			"power_mult": 1.30
		},
		{
			"id": "p_fever_engine",
			"arch": "streak",
			"requires": ["s_hot_streak"],
			"name": "极速狂热引擎",
			"tag": "连击流 · 终极",
			"desc": "热手连击上限扩展至 32 层，满层时每一次挥击都将附带 6 根大范围气旋震荡拉扯！",
			"effect": "hot_streak",
			"max_stacks": 32,
			"per_stack": 0.030,
			"fever_burst": 6
		},
		{
			"id": "p_storm_stride",
			"arch": "mobility",
			"requires": ["s_bald_skate"],
			"name": "飓风剃头步",
			"tag": "跑打流 · 终极",
			"desc": "发林阻力彻底归零！Shift 冲刺时踩扯威力翻倍，并每步卷动周围 5 根风暴牵引！",
			"effect": "storm_stride",
			"trample_ratio": 0.90,
			"storm_pull": 5
		},
		{
			"id": "p_helper_overclock",
			"arch": "helper",
			"requires": ["s_spring_flea"],
			"name": "协同僚机协议",
			"tag": "协同流 · 终极",
			"desc": "立即获得 1 架无人机与 2 只跳蚤，手动暴击或拔断时全体助手同步冲锋并享 30% 助手暴击！",
			"effect": "helper_sync",
			"drones": 1,
			"fleas": 2,
			"helper_crit": 0.30
		},
		{
			"id": "p_echo_strike",
			"arch": "free",
			"name": "量子双发回响",
			"tag": "通用 · 双倍挥击",
			"desc": "每次手动挥动工具后，立刻在同一片发林触发一次 85% 威力的延迟回响打击！",
			"effect": "echo_strike",
			"echo_ratio": 0.85
		},
		{
			"id": "p_execute",
			"arch": "free",
			"name": "发根临界斩杀",
			"tag": "通用 · 残血秒拔",
			"desc": "任何韧性低于 32% 的头发一碰即连根秒拔，并额外返还 40% 斩杀毛囊币！",
			"effect": "execute",
			"threshold": 0.32,
			"bonus_coin": 0.40
		},
		{
			"id": "p_sun_egg",
			"arch": "free",
			"name": "太阳神大卤蛋",
			"tag": "通用 · 终极反光",
			"desc": "全星球越秃越耀眼！大幅强化卤蛋反光攻速、拔力 +35% 与单次拔取上限 +30%。",
			"effect": "bald_overdrive",
			"value": 0.016,
			"power_mult": 1.35,
			"pluck_mult": 1.30
		},
		{
			"id": "p_golden_rain",
			"arch": "free",
			"name": "天降金色呆毛雨",
			"tag": "通用 · 15倍金发",
			"desc": "金色白发收益升至 15 倍！立刻刷出 24 根且每拔 1 根引爆周围 10 根黄金冲击波！",
			"effect": "golden_surge",
			"value": 24,
			"mult": 15,
			"burst": 10
		}
	]
}

static func get_zone_for_arc_dist(arc_dist: float) -> Dictionary:
	for z in HAIR_ZONES:
		if arc_dist <= float(z["max_dist"]):
			return z
	return HAIR_ZONES[HAIR_ZONES.size() - 1]

static func format_int(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out

static func format_compact(n: int) -> String:
	if n >= 1000000000:
		return "%.2fB" % (float(n) / 1000000000.0)
	if n >= 1000000:
		return "%.2fM" % (float(n) / 1000000.0)
	if n >= 10000:
		return "%.1fK" % (float(n) / 1000.0)
	return format_int(n)

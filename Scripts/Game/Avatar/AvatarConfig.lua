--- 角色换装系统数据配置表：
--- 定义装备槽位、品质颜色、基础头型与素体部件、动画姿态、全套可穿戴装备与快捷预设。
local AvatarConfig = {}

--- 装备品质色板与显示名称
AvatarConfig.Rarities = {
	common    = { name = "普通", color = { 0.64, 0.70, 0.78, 1.0 } },
	uncommon  = { name = "精良", color = { 0.28, 0.86, 0.54, 1.0 } },
	rare      = { name = "稀有", color = { 0.34, 0.70, 1.00, 1.0 } },
	epic      = { name = "史诗", color = { 0.76, 0.44, 0.98, 1.0 } },
	legendary = { name = "传说", color = { 0.98, 0.78, 0.28, 1.0 } },
}

--- 7 个独立可穿脱装备槽位定义
AvatarConfig.Slots = {
	{ id = "head",     name = "头饰", emptyIcon = "Materials/UI/Avatar/slot_head.dds",     emptyText = "未戴头饰" },
	{ id = "chest",    name = "胸甲", emptyIcon = "Materials/UI/Avatar/slot_chest.dds",    emptyText = "素体布衫" },
	{ id = "arms",     name = "护手", emptyIcon = "Materials/UI/Avatar/slot_arms.dds",     emptyText = "素体裸臂" },
	{ id = "legs",     name = "护腿", emptyIcon = "Materials/UI/Avatar/slot_legs.dds",     emptyText = "素体布裤" },
	{ id = "back",     name = "披风", emptyIcon = "Materials/UI/Avatar/slot_back.dds",     emptyText = "未戴背饰" },
	{ id = "mainhand", name = "主手", emptyIcon = "Materials/UI/Avatar/slot_mainhand.dds", emptyText = "空手" },
	{ id = "offhand",  name = "副手", emptyIcon = "Materials/UI/Avatar/slot_offhand.dds",  emptyText = "空手" },
}

--- 槽位 ID 快速索引
AvatarConfig.SlotById = {}
for _, s in ipairs(AvatarConfig.Slots) do
	AvatarConfig.SlotById[s.id] = s
end

--- 主骨架模型（驱动所有部件同步骨骼动画）
AvatarConfig.MasterRigPath = "Models/Avatar/avatar_rig.mdl"

--- 可选基础头型 / 发型（脱下头盔时可见；戴全覆盔时自动收拢至短发内衬防穿模）
AvatarConfig.HeadStyles = {
	{ id = "rogue",     name = "栗发游侠", model = "Models/Avatar/Parts/head_rogue.mdl",     mat = "Materials/Avatar/rogue.mat" },
	{ id = "knight",    name = "金发骑士", model = "Models/Avatar/Parts/head_knight.mdl",    mat = "Materials/Avatar/knight.mat" },
	{ id = "barbarian", name = "棕须狂战", model = "Models/Avatar/Parts/head_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
	{ id = "mage",      name = "黑发秘法", model = "Models/Avatar/Parts/head_mage.mdl",      mat = "Materials/Avatar/mage.mat" },
}

--- 脱下护甲后还原的独立素体部件映射
AvatarConfig.BaseParts = {
	chest = {
		{ model = "Models/Avatar/Parts/chest_base.mdl", mat = "Materials/Avatar/base.mat" },
	},
	arms = {
		{ model = "Models/Avatar/Parts/arm_l_base.mdl", mat = "Materials/Avatar/base.mat" },
		{ model = "Models/Avatar/Parts/arm_r_base.mdl", mat = "Materials/Avatar/base.mat" },
	},
	legs = {
		{ model = "Models/Avatar/Parts/leg_l_base.mdl", mat = "Materials/Avatar/base.mat" },
		{ model = "Models/Avatar/Parts/leg_r_base.mdl", mat = "Materials/Avatar/base.mat" },
	},
}

--- 角色基础裸装属性
AvatarConfig.BaseStats = {
	hp  = 1200,
	atk = 85,
	def = 40,
	mag = 60,
	spd = 5.0,
}

--- 预览动作列表（均来自下载模型自带骨骼动画）
AvatarConfig.Animations = {
	{ id = "Idle",                 label = "待机" },
	{ id = "Walking_A",            label = "行走" },
	{ id = "Running_A",            label = "奔跑" },
	{ id = "Cheer",                label = "欢呼" },
	{ id = "1H_Melee_Attack_Chop", label = "挥砍" },
	{ id = "Spellcast_Raise",      label = "施法" },
}

--- 全量可穿戴装备条目（覆盖 7 大部位，每个部位均支持独立穿戴与脱下）
AvatarConfig.Items = {
	-- =========================================================================
	-- 1. 头饰 / 头盔槽 (head)
	-- =========================================================================
	{
		id = "helm_knight",
		slot = "head",
		name = "圣殿铁骑全覆盔",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_helmet_knight.dds",
		tuckHeadStyle = "knight",
		parts = {
			{ model = "Models/Avatar/Parts/helmet_knight.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 320, atk = 12, def = 85, mag = 0, spd = -0.1 },
		desc = "百战精钢锻造的十字开面战盔，兼顾视野与全方位颅顶防护。",
	},
	{
		id = "helm_paladin",
		slot = "head",
		name = "晨曦黄金圣骑盔",
		setTag = "黄金圣骑",
		rarity = "legendary",
		icon = "Materials/UI/Avatar/item_helmet_paladin.dds",
		tuckHeadStyle = "knight",
		parts = {
			{ model = "Models/Avatar/Parts/helmet_paladin.mdl", mat = "Materials/Avatar/paladin.mat" },
		},
		stats = { hp = 560, atk = 25, def = 128, mag = 45, spd = 0.0 },
		desc = "镀金圣银打造的教会统帅头盔，闪耀着耀眼的晨曦微光。",
	},
	{
		id = "helm_barbarian",
		slot = "head",
		name = "极地巨熊战首帽",
		setTag = "狂战士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_helmet_barbarian.dds",
		tuckHeadStyle = "barbarian",
		parts = {
			{ model = "Models/Avatar/Parts/helmet_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 420, atk = 48, def = 52, mag = 0, spd = 0.2 },
		desc = "以北境雪原巨熊首级制成的部落荣誉战帽，威慑力十足。",
	},
	{
		id = "helm_mage",
		slot = "head",
		name = "星穹秘法宽檐帽",
		setTag = "星穹法师",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_helmet_mage.dds",
		tuckHair = false,
		parts = {
			{ model = "Models/Avatar/Parts/helmet_mage.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 210, atk = 5, def = 32, mag = 165, spd = 0.1 },
		desc = "紫罗兰奥术织布与金铜带扣缝制的高阶法师帽，大幅提升魔力共鸣。",
	},
	{
		id = "helm_hood",
		slot = "head",
		name = "翡翠密林刺客兜帽",
		setTag = "暗影游侠",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_helmet_hood.dds",
		replacesBaseHead = true,
		parts = {
			{ model = "Models/Avatar/Parts/head_rogue_hooded.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 260, atk = 42, def = 46, mag = 15, spd = 0.4 },
		desc = "贴合面部轮廓的林间隐匿兜帽，穿戴时遮蔽发型，脱下即恢复面容。",
	},

	-- =========================================================================
	-- 2. 胸甲 / 上衣槽 (chest)
	-- =========================================================================
	{
		id = "chest_knight",
		slot = "chest",
		name = "圣殿银钢胸铠",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_chest_knight.dds",
		parts = {
			{ model = "Models/Avatar/Parts/chest_knight.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 680, atk = 18, def = 155, mag = 0, spd = -0.2 },
		desc = "配戴绯红蜡封勋章与厚重皮革束腰的重装板甲。",
	},
	{
		id = "chest_paladin",
		slot = "chest",
		name = "晨曦黄金圣骑胸甲",
		setTag = "黄金圣骑",
		rarity = "legendary",
		icon = "Materials/UI/Avatar/item_chest_paladin.dds",
		parts = {
			{ model = "Models/Avatar/Parts/chest_paladin.mdl", mat = "Materials/Avatar/paladin.mat" },
		},
		stats = { hp = 980, atk = 36, def = 215, mag = 80, spd = 0.1 },
		desc = "圣光大教堂秘库藏品，金色胸甲上印有苍蓝圣殿纹章。",
	},
	{
		id = "chest_barbarian",
		slot = "chest",
		name = "凛冬兽毛胸铠",
		setTag = "狂战士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_chest_barbarian.dds",
		parts = {
			{ model = "Models/Avatar/Parts/chest_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 820, atk = 64, def = 108, mag = 0, spd = 0.2 },
		desc = "毛领战衣配以斜挎粗革背带与金属腰甲，狂野强悍。",
	},
	{
		id = "chest_mage",
		slot = "chest",
		name = "星穹织纹长袍",
		setTag = "星穹法师",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_chest_mage.dds",
		parts = {
			{ model = "Models/Avatar/Parts/chest_mage.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 460, atk = 10, def = 72, mag = 260, spd = 0.1 },
		desc = "腰间挂满魔导药囊与秘术书匣的深紫魔导师长袍。",
	},
	{
		id = "chest_rogue",
		slot = "chest",
		name = "密林潜行轻甲",
		setTag = "暗影游侠",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_chest_rogue.dds",
		parts = {
			{ model = "Models/Avatar/Parts/chest_rogue.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 420, atk = 58, def = 86, mag = 20, spd = 0.5 },
		desc = "剪裁利落的墨绿硬革罩衫，行动毫无声响。",
	},

	-- =========================================================================
	-- 3. 护手 / 臂甲槽 (arms -> 同时控制左臂 + 右臂独立部件)
	-- =========================================================================
	{
		id = "arms_knight",
		slot = "arms",
		name = "圣殿铁骑臂铠",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_arms_knight.dds",
		parts = {
			{ model = "Models/Avatar/Parts/arm_l_knight.mdl", mat = "Materials/Avatar/knight.mat" },
			{ model = "Models/Avatar/Parts/arm_r_knight.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 220, atk = 24, def = 68, mag = 0, spd = 0.0 },
		desc = "双臂金属叠片护臂搭配重铁手甲，格挡力极强。",
	},
	{
		id = "arms_paladin",
		slot = "arms",
		name = "晨曦圣金护手",
		setTag = "黄金圣骑",
		rarity = "legendary",
		icon = "Materials/UI/Avatar/item_arms_paladin.dds",
		parts = {
			{ model = "Models/Avatar/Parts/arm_l_paladin.mdl", mat = "Materials/Avatar/paladin.mat" },
			{ model = "Models/Avatar/Parts/arm_r_paladin.mdl", mat = "Materials/Avatar/paladin.mat" },
		},
		stats = { hp = 360, atk = 45, def = 96, mag = 35, spd = 0.1 },
		desc = "镌刻圣光符文的黄金臂铠，挥剑更具威势。",
	},
	{
		id = "arms_barbarian",
		slot = "arms",
		name = "狂战毛边护腕",
		setTag = "狂战士",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_arms_barbarian.dds",
		parts = {
			{ model = "Models/Avatar/Parts/arm_l_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
			{ model = "Models/Avatar/Parts/arm_r_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 260, atk = 52, def = 42, mag = 0, spd = 0.2 },
		desc = "露出健壮拳骨的兽皮绑带护腕，挥斧干脆利落。",
	},
	{
		id = "arms_mage",
		slot = "arms",
		name = "星穹奥术法袖",
		setTag = "星穹法师",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_arms_mage.dds",
		parts = {
			{ model = "Models/Avatar/Parts/arm_l_mage.mdl", mat = "Materials/Avatar/mage.mat" },
			{ model = "Models/Avatar/Parts/arm_r_mage.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 160, atk = 8, def = 28, mag = 128, spd = 0.1 },
		desc = "紫金镶边宽袖法衣，方便引导高精度奥术法印。",
	},
	{
		id = "arms_rogue",
		slot = "arms",
		name = "密林精皮手套",
		setTag = "暗影游侠",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_arms_rogue.dds",
		parts = {
			{ model = "Models/Avatar/Parts/arm_l_rogue.mdl", mat = "Materials/Avatar/rogue.mat" },
			{ model = "Models/Avatar/Parts/arm_r_rogue.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 150, atk = 46, def = 38, mag = 10, spd = 0.3 },
		desc = "轻盈贴手的鹿皮露指手套，适合高速出刃与拉弦。",
	},

	-- =========================================================================
	-- 4. 护腿 / 战靴槽 (legs -> 同时控制左腿 + 右腿独立部件)
	-- =========================================================================
	{
		id = "legs_knight",
		slot = "legs",
		name = "圣殿重铁胫甲",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_legs_knight.dds",
		parts = {
			{ model = "Models/Avatar/Parts/leg_l_knight.mdl", mat = "Materials/Avatar/knight.mat" },
			{ model = "Models/Avatar/Parts/leg_r_knight.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 310, atk = 10, def = 92, mag = 0, spd = -0.1 },
		desc = "包覆膝甲与铁靴的重装腿甲，下盘稳固如山。",
	},
	{
		id = "legs_paladin",
		slot = "legs",
		name = "晨曦黄金战靴",
		setTag = "黄金圣骑",
		rarity = "legendary",
		icon = "Materials/UI/Avatar/item_legs_paladin.dds",
		parts = {
			{ model = "Models/Avatar/Parts/leg_l_paladin.mdl", mat = "Materials/Avatar/paladin.mat" },
			{ model = "Models/Avatar/Parts/leg_r_paladin.mdl", mat = "Materials/Avatar/paladin.mat" },
		},
		stats = { hp = 480, atk = 22, def = 132, mag = 30, spd = 0.3 },
		desc = "附魔轻羽圣印的黄金胫甲战靴，重甲亦能疾步如飞。",
	},
	{
		id = "legs_barbarian",
		slot = "legs",
		name = "雪原毛皮长靴",
		setTag = "狂战士",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_legs_barbarian.dds",
		parts = {
			{ model = "Models/Avatar/Parts/leg_l_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
			{ model = "Models/Avatar/Parts/leg_r_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 340, atk = 28, def = 64, mag = 0, spd = 0.4 },
		desc = "保暖抗寒的厚实狼毛翻领战靴，踏雪无阻。",
	},
	{
		id = "legs_mage",
		slot = "legs",
		name = "秘法软皮长靴",
		setTag = "星穹法师",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_legs_mage.dds",
		parts = {
			{ model = "Models/Avatar/Parts/leg_l_mage.mdl", mat = "Materials/Avatar/mage.mat" },
			{ model = "Models/Avatar/Parts/leg_r_mage.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 210, atk = 0, def = 44, mag = 115, spd = 0.4 },
		desc = "缀有奥术暗纹的柔韧法师长靴与深色长裤。",
	},
	{
		id = "legs_rogue",
		slot = "legs",
		name = "巡林轻皮短靴",
		setTag = "暗影游侠",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_legs_rogue.dds",
		parts = {
			{ model = "Models/Avatar/Parts/leg_l_rogue.mdl", mat = "Materials/Avatar/rogue.mat" },
			{ model = "Models/Avatar/Parts/leg_r_rogue.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 200, atk = 24, def = 52, mag = 0, spd = 0.8 },
		desc = "灵活轻便的系带短靴，提供优异的奔袭速度。",
	},

	-- =========================================================================
	-- 5. 披风 / 背饰槽 (back -> 绑定 chest 骨骼)
	-- =========================================================================
	{
		id = "back_knight",
		slot = "back",
		name = "绯红皇家披风",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_back_knight.dds",
		parts = {
			{ model = "Models/Avatar/Parts/back_knight_cape.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 180, atk = 15, def = 42, mag = 0, spd = 0.2 },
		desc = "象征王室骑士团荣耀的战损猩红长披风。",
	},
	{
		id = "back_paladin",
		slot = "back",
		name = "苍穹圣殿披风",
		setTag = "黄金圣骑",
		rarity = "legendary",
		icon = "Materials/UI/Avatar/item_back_paladin.dds",
		parts = {
			{ model = "Models/Avatar/Parts/back_paladin_cape.mdl", mat = "Materials/Avatar/paladin.mat" },
		},
		stats = { hp = 320, atk = 24, def = 65, mag = 60, spd = 0.4 },
		desc = "深邃皇家蓝丝绒织就的圣光誓约披风。",
	},
	{
		id = "back_barbarian",
		slot = "back",
		name = "荒原兽皮斗篷",
		setTag = "狂战士",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_back_barbarian.dds",
		parts = {
			{ model = "Models/Avatar/Parts/back_barbarian_cape.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 240, atk = 32, def = 38, mag = 0, spd = 0.1 },
		desc = "整张荒原重兽皮剥制而成的厚重披肩。",
	},
	{
		id = "back_mage",
		slot = "back",
		name = "紫绯星辰斗篷",
		setTag = "星穹法师",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_back_mage.dds",
		parts = {
			{ model = "Models/Avatar/Parts/back_mage_cape.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 160, atk = 0, def = 35, mag = 140, spd = 0.3 },
		desc = "高魔导含量的紫红色奥术斗篷，能汇聚星辰微尘。",
	},
	{
		id = "back_rogue",
		slot = "back",
		name = "森影猎手披风",
		setTag = "暗影游侠",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_back_rogue.dds",
		parts = {
			{ model = "Models/Avatar/Parts/back_rogue_cape.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 140, atk = 28, def = 30, mag = 0, spd = 0.6 },
		desc = "完美融入林间树影的锯齿边翠绿游侠斗篷。",
	},
	{
		id = "back_quiver",
		slot = "back",
		name = "逐风羽箭箭囊",
		setTag = "通用背饰",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_back_quiver.dds",
		parts = {
			{ model = "Models/Avatar/Parts/back_quiver.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 90, atk = 55, def = 15, mag = 0, spd = 0.7 },
		desc = "斜挎于后背的牛皮箭筒，装满翠羽精钢穿甲箭。",
	},

	-- =========================================================================
	-- 6. 主手武器槽 (mainhand -> 绑定 handslot.r 骨骼)
	-- =========================================================================
	{
		id = "wpn_sword_1h",
		slot = "mainhand",
		name = "骑士精钢长剑",
		setTag = "圣殿骑士",
		rarity = "common",
		icon = "Materials/UI/Avatar/item_wpn_sword_1h.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_sword_1h.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 0, atk = 145, def = 15, mag = 0, spd = 0.1 },
		desc = "标准制式骑士单手长剑，攻守平衡。",
	},
	{
		id = "wpn_sword_2h",
		slot = "mainhand",
		name = "破阵银钢重剑",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_wpn_sword_2h.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_sword_2h.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 80, atk = 245, def = 25, mag = 0, spd = -0.2 },
		desc = "修长厚重的银钢双手巨剑，斩击极具破坏力。",
	},
	{
		id = "wpn_sword_gold",
		slot = "mainhand",
		name = "晨曦黄金圣剑",
		setTag = "黄金圣骑",
		rarity = "legendary",
		icon = "Materials/UI/Avatar/item_wpn_sword_gold.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_sword_2h_gold.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 240, atk = 340, def = 45, mag = 90, spd = 0.1 },
		desc = "镶嵌红宝石的黄金飞翼护手巨剑，历代圣骑士团长佩剑。",
	},
	{
		id = "wpn_axe_1h",
		slot = "mainhand",
		name = "碎木单手战斧",
		setTag = "狂战士",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_wpn_axe_1h.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_axe_1h.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 40, atk = 175, def = 5, mag = 0, spd = 0.1 },
		desc = "沉重锋利的单手劈砍斧，适合与圆盾配合突击。",
	},
	{
		id = "wpn_axe_2h",
		slot = "mainhand",
		name = "裂地双刃巨斧",
		setTag = "狂战士",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_wpn_axe_2h.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_axe_2h.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 150, atk = 315, def = 10, mag = 0, spd = -0.3 },
		desc = "双手挥舞的巨型对称开山斧，可一击撕裂重盾。",
	},
	{
		id = "wpn_staff",
		slot = "mainhand",
		name = "翠玉星辰法杖",
		setTag = "星穹法师",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_wpn_staff.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_staff.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 120, atk = 45, def = 20, mag = 365, spd = 0.2 },
		desc = "顶端嵌有翠绿星核宝珠的秘法长杖，释放高阶星穹咒术。",
	},
	{
		id = "wpn_wand",
		slot = "mainhand",
		name = "辉光秘法短杖",
		setTag = "星穹法师",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_wpn_wand.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_wand.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 60, atk = 35, def = 10, mag = 215, spd = 0.4 },
		desc = "灵巧轻盈的单手施法魔杖，可与魔导典籍配合。",
	},
	{
		id = "wpn_dagger",
		slot = "mainhand",
		name = "夜刃猎手短匕",
		setTag = "暗影游侠",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_wpn_dagger.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_dagger.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 40, atk = 185, def = 10, mag = 0, spd = 0.6 },
		desc = "锯齿开锋的近战刺杀短刀，出手极快。",
	},
	{
		id = "wpn_crossbow",
		slot = "mainhand",
		name = "猎隼精钢手弩",
		setTag = "暗影游侠",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_wpn_crossbow.dds",
		parts = {
			{ model = "Models/Avatar/Parts/wpn_crossbow.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 50, atk = 228, def = 10, mag = 0, spd = 0.4 },
		desc = "高张力精钢弓臂连弩，精准穿甲射击。",
	},

	-- =========================================================================
	-- 7. 副手槽 (offhand -> 绑定 handslot.l 骨骼)
	-- =========================================================================
	{
		id = "off_shield_spike",
		slot = "offhand",
		name = "黑铁尖刺堡垒盾",
		setTag = "圣殿骑士",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_off_shield_spike.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_shield_spike.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 260, atk = 35, def = 165, mag = 0, spd = -0.1 },
		desc = "正面镶嵌五枚精钢破甲刺的重盾，兼备反击伤害。",
	},
	{
		id = "off_shield_badge",
		slot = "offhand",
		name = "红白纹章圣盾",
		setTag = "黄金圣骑",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_off_shield_badge.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_shield_badge.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 220, atk = 10, def = 148, mag = 35, spd = 0.0 },
		desc = "绘有皇家红白方格骑士徽记的精铸战盾。",
	},
	{
		id = "off_shield_rect",
		slot = "offhand",
		name = "近卫矩形大盾",
		setTag = "圣殿骑士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_off_shield_rect.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_shield_rect.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 280, atk = 5, def = 158, mag = 0, spd = -0.2 },
		desc = "适合方阵结阵推进的厚重矩形步兵大盾。",
	},
	{
		id = "off_shield_round",
		slot = "offhand",
		name = "红白圆盾",
		setTag = "通用副手",
		rarity = "uncommon",
		icon = "Materials/UI/Avatar/item_off_shield_round.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_shield_round.mdl", mat = "Materials/Avatar/knight.mat" },
		},
		stats = { hp = 140, atk = 12, def = 112, mag = 0, spd = 0.1 },
		desc = "经典轻便木芯包铁圆盾，格挡敏捷。",
	},
	{
		id = "off_shield_barb",
		slot = "offhand",
		name = "北欧战狼圆盾",
		setTag = "狂战士",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_off_shield_barb.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_shield_barbarian.mdl", mat = "Materials/Avatar/barbarian.mat" },
		},
		stats = { hp = 210, atk = 28, def = 126, mag = 0, spd = 0.1 },
		desc = "蓝白十字涂装的北方战士圆盾，粗犷结实。",
	},
	{
		id = "off_spellbook",
		slot = "offhand",
		name = "星穹启示魔导书",
		setTag = "星穹法师",
		rarity = "epic",
		icon = "Materials/UI/Avatar/item_off_spellbook.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_spellbook.mdl", mat = "Materials/Avatar/mage.mat" },
		},
		stats = { hp = 120, atk = 0, def = 42, mag = 225, spd = 0.2 },
		desc = "悬浮翻开的绯红封皮古法典，施法期间持续共鸣。",
	},
	{
		id = "off_dagger",
		slot = "offhand",
		name = "副手淬毒短刃",
		setTag = "暗影游侠",
		rarity = "rare",
		icon = "Materials/UI/Avatar/item_off_dagger.dds",
		parts = {
			{ model = "Models/Avatar/Parts/off_dagger.mdl", mat = "Materials/Avatar/rogue.mat" },
		},
		stats = { hp = 40, atk = 152, def = 24, mag = 0, spd = 0.5 },
		desc = "反手握持的双持格挡短匕，兼顾高速连击与招架。",
	},
}

--- 按 ID 快速索引所有装备
AvatarConfig.ItemById = {}
for _, item in ipairs(AvatarConfig.Items) do
	AvatarConfig.ItemById[item.id] = item
end

--- 一键换装测试预设（支持脱光素体与 5 套完整职业套装）
AvatarConfig.Presets = {
	{
		id = "naked",
		name = "素体脱光",
		headStyle = "rogue",
		equip = {},
	},
	{
		id = "knight",
		name = "圣殿骑士",
		headStyle = "knight",
		equip = {
			head = "helm_knight",
			chest = "chest_knight",
			arms = "arms_knight",
			legs = "legs_knight",
			back = "back_knight",
			mainhand = "wpn_sword_1h",
			offhand = "off_shield_spike",
		},
	},
	{
		id = "paladin",
		name = "黄金圣骑",
		headStyle = "knight",
		equip = {
			head = "helm_paladin",
			chest = "chest_paladin",
			arms = "arms_paladin",
			legs = "legs_paladin",
			back = "back_paladin",
			mainhand = "wpn_sword_gold",
			offhand = "off_shield_badge",
		},
	},
	{
		id = "barbarian",
		name = "狂战士",
		headStyle = "barbarian",
		equip = {
			head = "helm_barbarian",
			chest = "chest_barbarian",
			arms = "arms_barbarian",
			legs = "legs_barbarian",
			back = "back_barbarian",
			mainhand = "wpn_axe_2h",
			offhand = "off_shield_barb",
		},
	},
	{
		id = "mage",
		name = "星穹法师",
		headStyle = "mage",
		equip = {
			head = "helm_mage",
			chest = "chest_mage",
			arms = "arms_mage",
			legs = "legs_mage",
			back = "back_mage",
			mainhand = "wpn_staff",
			offhand = "off_spellbook",
		},
	},
	{
		id = "rogue",
		name = "暗影游侠",
		headStyle = "rogue",
		equip = {
			head = "helm_hood",
			chest = "chest_rogue",
			arms = "arms_rogue",
			legs = "legs_rogue",
			back = "back_quiver",
			mainhand = "wpn_crossbow",
			offhand = "off_dagger",
		},
	},
}

return AvatarConfig

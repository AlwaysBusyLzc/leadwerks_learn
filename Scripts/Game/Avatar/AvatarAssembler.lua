--- 角色模块化换装组装器：
--- 负责管理主骨架（avatar_rig.mdl）及各拆分部件（头型、头盔、胸甲、双臂、双腿、披风、主副手）的加载、
--- SetSkeleton 同步绑定、材质切换、穿戴/脱下素体回退以及实时战力属性计算。
local AvatarConfig = import("AvatarConfig.lua")

local AvatarAssembler = {}
AvatarAssembler.__index = AvatarAssembler

--- 创建模块化角色实例并挂载至世界坐标
---@param world World
---@param pos Vec3
---@param yawDeg number
---@return table
function AvatarAssembler.Create(world, pos, yawDeg)
	local self = setmetatable({}, AvatarAssembler)
	self.world = world
	self.position = pos or Vec3(0, 0, 0)
	self.yaw = yawDeg or 180.0
	self.currentAnim = "Idle"
	self.headStyleId = "rogue"

	-- 7 槽位当前穿戴的装备 ID（nil 表示脱下/素体/空手）
	self.equipped = {}

	-- 长生命周期对象池，防止 Main.lua 每帧 collectgarbage() 回收动态实体或材质
	self.materialCache = {}
	self.modelPool = {}
	self.activeModels = {}

	-- 加载主骨架模型（内含完整待机与动作骨骼动画）
	self.rigModel = LoadModel(self.world, AvatarConfig.MasterRigPath)
	if self.rigModel then
		self.rigModel:SetPosition(self.position, true)
		self.rigModel:SetRotation(0, self.yaw, 0, true)
		self.rigModel:SetCollisionType(0)
		self.rigModel:SetShadows(false)
		self.rigModel:Animate(self.currentAnim, 1.0, 0, ANIMATION_LOOP, 0)
	end

	-- 初始默认展示「素体」状态（再由外部按需穿戴或切换预设）
	self:RebuildAllParts()
	return self
end

--- 缓存加载 PBR 材质
---@param matPath string
---@return Material|nil
function AvatarAssembler:GetMaterial(matPath)
	if not matPath or matPath == "" then return nil end
	if self.materialCache[matPath] then
		return self.materialCache[matPath]
	end
	local mat = LoadMaterial(matPath)
	if mat then
		self.materialCache[matPath] = mat
	end
	return mat
end

--- 获取或延迟加载拆分部件模型，并绑定至主骨架与当前世界位姿
---@param modelPath string
---@param matPath string
---@return Model|nil
function AvatarAssembler:AcquirePartModel(modelPath, matPath)
	local key = modelPath .. "|" .. tostring(matPath)
	local ent = self.modelPool[key]
	if not ent then
		ent = LoadModel(self.world, modelPath)
		if not ent then
			Print("AvatarAssembler 警告: 无法加载部件模型 " .. tostring(modelPath))
			return nil
		end
		ent:SetCollisionType(0)
		ent:SetShadows(true)
		local mat = self:GetMaterial(matPath)
		if mat then
			ent:SetMaterial(mat)
		end
		if self.rigModel and self.rigModel.skeleton then
			ent:SetSkeleton(self.rigModel.skeleton)
		end
		ent:SetPosition(self.position, true)
		ent:SetRotation(0, self.yaw, 0, true)
		ent:SetHidden(true)
		self.modelPool[key] = ent
	end
	return ent
end

--- 根据当前头型和装备状态刷新所有 3D 拆分部件的显隐与绑定
function AvatarAssembler:RebuildAllParts()
	-- 先隐藏所有已池化部件
	for _, ent in pairs(self.modelPool) do
		ent:SetHidden(true)
	end
	self.activeModels = {}

	local function activatePart(spec)
		if not spec or not spec.model then return end
		local ent = self:AcquirePartModel(spec.model, spec.mat)
		if ent then
			ent:SetPosition(self.position, true)
			ent:SetRotation(0, self.yaw, 0, true)
			if self.rigModel and self.rigModel.skeleton then
				ent:SetSkeleton(self.rigModel.skeleton)
			end
			ent:SetHidden(false)
			table.insert(self.activeModels, ent)
		end
	end

	-- 1) 解析头部与头盔：若头盔带 replacesBaseHead 则隐藏基础头，若带 tuckHair 则内衬切换短发头防穿模
	local headItemId = self.equipped["head"]
	local headItem = headItemId and AvatarConfig.ItemById[headItemId] or nil

	if not (headItem and headItem.replacesBaseHead) then
		local styleObj = nil
		local targetStyleId = (headItem and headItem.tuckHeadStyle) or self.headStyleId
		for _, hs in ipairs(AvatarConfig.HeadStyles) do
			if hs.id == targetStyleId then
				styleObj = hs
				break
			end
		end
		styleObj = styleObj or AvatarConfig.HeadStyles[1]
		activatePart({ model = styleObj.model, mat = styleObj.mat })
	end

	if headItem and headItem.parts then
		for _, p in ipairs(headItem.parts) do
			activatePart(p)
		end
	end

	-- 2) 其余 6 大槽位：胸甲/护手/护腿在脱下时自动回退素体部件，披风/主手/副手脱下即空
	local otherSlots = { "chest", "arms", "legs", "back", "mainhand", "offhand" }
	for _, slotId in ipairs(otherSlots) do
		local itemId = self.equipped[slotId]
		local item = itemId and AvatarConfig.ItemById[itemId] or nil
		local parts = nil
		if item and item.parts then
			parts = item.parts
		elseif AvatarConfig.BaseParts[slotId] then
			parts = AvatarConfig.BaseParts[slotId]
		end
		if parts then
			for _, p in ipairs(parts) do
				activatePart(p)
			end
		end
	end
end

--- 穿戴指定装备
---@param itemId string
---@return boolean, table|nil
function AvatarAssembler:Equip(itemId)
	local item = AvatarConfig.ItemById[itemId]
	if not item then return false, nil end
	self.equipped[item.slot] = itemId
	self:RebuildAllParts()
	return true, item
end

--- 脱下指定槽位装备（自动还原为素体或空手）
---@param slotId string
---@return string|nil 被脱下的旧装备 ID
function AvatarAssembler:UnequipSlot(slotId)
	local oldId = self.equipped[slotId]
	if not oldId then return nil end
	self.equipped[slotId] = nil
	self:RebuildAllParts()
	return oldId
end

--- 切换（穿戴或脱下）指定背包物品：若已穿戴则脱下，否则穿戴
---@param itemId string
---@return string action ("equipped" | "unequipped" | "none"), table|nil item
function AvatarAssembler:ToggleItem(itemId)
	local item = AvatarConfig.ItemById[itemId]
	if not item then return "none", nil end
	if self.equipped[item.slot] == itemId then
		self:UnequipSlot(item.slot)
		return "unequipped", item
	else
		self:Equip(itemId)
		return "equipped", item
	end
end

--- 脱下全部装备，一键还原为素体状态
function AvatarAssembler:UnequipAll()
	self.equipped = {}
	self:RebuildAllParts()
end

--- 应用套装预设
---@param presetId string
---@return table|nil
function AvatarAssembler:ApplyPreset(presetId)
	for _, pr in ipairs(AvatarConfig.Presets) do
		if pr.id == presetId then
			if pr.headStyle then
				self.headStyleId = pr.headStyle
			end
			self.equipped = {}
			for slotId, itemId in pairs(pr.equip) do
				self.equipped[slotId] = itemId
			end
			self:RebuildAllParts()
			return pr
		end
	end
	return nil
end

--- 随机混搭所有部位（测试拆件自由组合效果）
function AvatarAssembler:RandomizeOutfit()
	local bySlot = {}
	for _, s in ipairs(AvatarConfig.Slots) do bySlot[s.id] = {} end
	for _, item in ipairs(AvatarConfig.Items) do
		table.insert(bySlot[item.slot], item.id)
	end
	local hs = AvatarConfig.HeadStyles[math.random(1, #AvatarConfig.HeadStyles)]
	self.headStyleId = hs.id
	self.equipped = {}
	for _, s in ipairs(AvatarConfig.Slots) do
		local list = bySlot[s.id]
		if #list > 0 then
			self.equipped[s.id] = list[math.random(1, #list)]
		end
	end
	self:RebuildAllParts()
end

--- 切换基础面容发型
---@param styleId string
function AvatarAssembler:SetHeadStyle(styleId)
	self.headStyleId = styleId
	self:RebuildAllParts()
end

--- 切换骨骼动画姿态
---@param animName string
function AvatarAssembler:PlayAnimation(animName)
	self.currentAnim = animName or "Idle"
	if self.rigModel then
		self.rigModel:Animate(self.currentAnim, 1.0, 180, ANIMATION_LOOP, 0)
	end
end

--- 旋转展示角色朝向（度）
---@param yawDeg number
function AvatarAssembler:SetYaw(yawDeg)
	self.yaw = yawDeg
	if self.rigModel then
		self.rigModel:SetRotation(0, self.yaw, 0, true)
	end
	for _, ent in pairs(self.modelPool) do
		ent:SetRotation(0, self.yaw, 0, true)
	end
end

--- 汇总当前角色实时属性、装扮件数与职业套装判定
---@return table
function AvatarAssembler:ComputeStats()
	local b = AvatarConfig.BaseStats
	local st = {
		hp = b.hp,
		atk = b.atk,
		def = b.def,
		mag = b.mag,
		spd = b.spd,
		equippedCount = 0,
		activePartsCount = #self.activeModels,
	}
	local setCounts = {}
	for _, s in ipairs(AvatarConfig.Slots) do
		local iid = self.equipped[s.id]
		local item = iid and AvatarConfig.ItemById[iid] or nil
		if item then
			st.equippedCount = st.equippedCount + 1
			local ist = item.stats
			if ist then
				st.hp = st.hp + (ist.hp or 0)
				st.atk = st.atk + (ist.atk or 0)
				st.def = st.def + (ist.def or 0)
				st.mag = st.mag + (ist.mag or 0)
				st.spd = st.spd + (ist.spd or 0)
			end
			if item.setTag and item.setTag ~= "通用背饰" and item.setTag ~= "通用副手" then
				setCounts[item.setTag] = (setCounts[item.setTag] or 0) + 1
			end
		end
	end
	st.spd = math.max(1.0, st.spd)
	st.power = math.floor(st.hp * 0.4 + st.atk * 4.5 + st.def * 3.8 + st.mag * 4.2 + st.spd * 25)

	-- 判定当前外观称号
	if st.equippedCount == 0 then
		st.title = "无甲素体 · 冒险新兵"
	else
		local bestTag, bestCnt = nil, 0
		for tag, cnt in pairs(setCounts) do
			if cnt > bestCnt then
				bestTag = tag
				bestCnt = cnt
			end
		end
		if bestTag and bestCnt >= 4 then
			st.title = bestTag .. " · 套装共鸣 (" .. tostring(bestCnt) .. "件)"
		elseif bestTag and bestCnt >= 2 then
			st.title = bestTag .. "混搭 (" .. tostring(st.equippedCount) .. "/7)"
		else
			st.title = "自由混搭冒险者 (" .. tostring(st.equippedCount) .. "/7)"
		end
	end
	return st
end

return AvatarAssembler

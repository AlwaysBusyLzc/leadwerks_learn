--- 角色换装界面主控制器（AvatarHud）：
--- 协调左侧装备面板（EquipmentPanel）、右侧背包面板（InventoryPanel）、
--- 底部试衣动作条（AvatarPreviewBar）、顶部场景标题与 Toast 提示及装备详情悬浮窗。
local Theme = import("../Theme.lua")
local AvatarConfig = import("../../Game/Avatar/AvatarConfig.lua")
local EquipmentPanel = import("EquipmentPanel.lua")
local InventoryPanel = import("InventoryPanel.lua")
local AvatarPreviewBar = import("AvatarPreviewBar.lua")

local AvatarHud = {}
AvatarHud.__index = AvatarHud

--- 加载并缓存所有装备槽位与物品 .dds 图标
---@return table
local function CreateAssetCache()
	local cache = { textures = {} }
	function cache.Get(path)
		if not path or path == "" then return nil end
		if cache.textures[path] then
			return cache.textures[path]
		end
		local tex = LoadTexture(path)
		if tex then
			cache.textures[path] = tex
		end
		return tex
	end

	for _, s in ipairs(AvatarConfig.Slots) do
		cache.Get(s.emptyIcon)
	end
	for _, item in ipairs(AvatarConfig.Items) do
		cache.Get(item.icon)
	end
	return cache
end

--- 创建整套换装测试 UI
---@param controller AvatarTestController
---@return table
function AvatarHud.Create(controller)
	local self = setmetatable({}, AvatarHud)
	self.controller = controller
	self.world = controller.world
	self.assembler = controller.assembler
	self.hudHidden = false
	self.toastTimer = 0.0
	self.keyHeld = {}

	self.font = LoadFont("Fonts/Deng.ttf") or LoadFont("Fonts/arial.ttf")
	self.assets = CreateAssetCache()

	self:BuildInterface()
	self:SyncAll()
	self:ShowToast("avatar_test 换装舞台就绪：点击右侧背包穿戴或左侧槽位脱下装备", Theme.Colors.goldBright, 2.8)
	return self
end

--- 构建或重建自适应界面布局
function AvatarHud:BuildInterface()
	local win = ActiveWindow()
	local fb = win and win:GetFramebuffer() or nil
	local size = fb and fb.size or iVec2(1280, 720)
	self.fbSize = iVec2(size.x, size.y)
	self.scale = Theme.ComputeScale(size.x, size.y)

	self.ui = CreateInterface(self.world, self.font, size)
	self.ui:SetScale(self.scale)
	self.ui.background:SetColor(0, 0, 0, 0)

	local root = self.ui.background
	local S = function(v) return Theme.S(v, self.scale) end

	-- 1. 左侧：角色装备 UI
	self.equipPanel = EquipmentPanel.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		assets = self.assets,
		onUnequipSlot = function(slotId)
			local oldId = self.assembler:UnequipSlot(slotId)
			if oldId then
				local oldItem = AvatarConfig.ItemById[oldId]
				local slotInfo = AvatarConfig.SlotById[slotId]
				local tail = (slotId == "chest" or slotId == "arms" or slotId == "legs") and "（已还原素体）" or "（已清空）"
				self:ShowToast("已脱下「" .. (oldItem and oldItem.name or slotInfo.name) .. "」" .. tail, Theme.Colors.warnRed, 1.8)
				self:SyncAll()
			end
		end,
		onUnequipAll = function()
			self.assembler:UnequipAll()
			self:ShowToast("已脱下全部装备，角色还原为无甲素体状态", Theme.Colors.cyanHighlight, 2.0)
			self:SyncAll()
		end,
		onSelectHeadStyle = function(styleId)
			self.assembler:SetHeadStyle(styleId)
			self:ShowToast("已切换基础面容与发型", Theme.Colors.textGold, 1.4)
			self:SyncAll()
		end,
		onHoverItem = function(item, enter, src)
			self:HandleHoverItem(item, enter, src)
		end,
	})

	-- 2. 右侧：背包仓库 UI
	self.invPanel = InventoryPanel.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		assets = self.assets,
		onToggleItem = function(itemId)
			local action, item = self.assembler:ToggleItem(itemId)
			if action == "equipped" and item then
				self:ShowToast("已穿戴「" .. item.name .. "」", Theme.Colors.okGreen, 1.8)
			elseif action == "unequipped" and item then
				self:ShowToast("已脱下「" .. item.name .. "」", Theme.Colors.warnRed, 1.8)
			end
			self:SyncAll()
		end,
		onHoverItem = function(item, enter, src)
			self:HandleHoverItem(item, enter, src)
		end,
	})

	-- 3. 底部居中：动画姿态与套装预设 bar
	local leftEdge = self.equipPanel.bounds.x + self.equipPanel.bounds.w
	local rightEdge = self.invPanel.bounds.x
	self.previewBar = AvatarPreviewBar.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		leftEdge = leftEdge,
		rightEdge = rightEdge,
		onSelectAnim = function(animId, label)
			self.assembler:PlayAnimation(animId)
			self:ShowToast("切换姿态动画：" .. label, Theme.Colors.cyanHighlight, 1.3)
			self:SyncAll()
		end,
		onSelectPreset = function(presetId)
			local pr = self.assembler:ApplyPreset(presetId)
			if pr then
				self:ShowToast("已应用套装预设：" .. pr.name, Theme.Colors.goldBright, 1.8)
				self:SyncAll()
			end
		end,
		onRandomize = function()
			self.assembler:RandomizeOutfit()
			self:ShowToast("已随机混搭全套 7 部位装备！", Theme.Colors.arcaneBlue, 1.8)
			self:SyncAll()
		end,
		onResetCamera = function()
			if self.controller and self.controller.ResetCamera then
				self.controller:ResetCamera()
				self:ShowToast("已重置试衣间展示视角", Theme.Colors.cyanHighlight, 1.2)
			end
		end,
	})

	-- 4. 顶部中央：场景标牌与操作反馈 Toast
	local availCenterW = math.max(S(320), rightEdge - leftEdge - S(24))
	local topW = math.min(S(460), availCenterW)
	local topH = S(30)
	local topX = math.floor((leftEdge + rightEdge - topW) * 0.5)
	self.topBanner = Theme.CreateStyledPanel(topX, S(16), topW, topH, root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("avatar_test · 角色部件换装实验室", 0, 0, topW, topH, self.topBanner, LABEL_CENTER | LABEL_MIDDLE, 0.82, Theme.Colors.textGold, true)

	local toastW = math.min(S(500), availCenterW)
	local toastH = S(28)
	local toastX = math.floor((leftEdge + rightEdge - toastW) * 0.5)
	self.toastPanel = Theme.CreateStyledPanel(toastX, S(52), toastW, toastH, root, Theme.Colors.panelBgDeep, Theme.Colors.cyanHighlight)
	self.toastLabel = Theme.CreateShadowLabel("", S(8), 0, toastW - S(16), toastH, self.toastPanel, LABEL_CENTER | LABEL_MIDDLE, 0.74, Theme.Colors.textPrimary, true)
	self.toastPanel:SetHidden(true)

	-- 5. 装备详情 Tooltip 浮窗（悬停装备时贴近对应面板侧上方，不遮挡中心 3D 角色）
	local tipW, tipH = S(316), S(166)
	self.tipW = tipW
	self.tipH = tipH
	self.tipLeftX = leftEdge + S(12)
	self.tipRightX = rightEdge - tipW - S(12)
	local tipY = self.previewBar.bounds.y - tipH - S(12)
	self.tipY = tipY

	self.tooltipPanel = Theme.CreateStyledPanel(self.tipRightX, tipY, tipW, tipH, root, Theme.Colors.panelBgDeep, Theme.Colors.goldBright)
	self.tipTitle = Theme.CreateShadowLabel("", S(12), S(10), tipW - S(84), S(22), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.90, Theme.Colors.textGold, true)
	self.tipRarity = Theme.CreateShadowLabel("", S(12), S(10), tipW - S(24), S(22), self.tooltipPanel, LABEL_RIGHT | LABEL_MIDDLE, 0.72, Theme.Colors.textSecondary, true)
	self.tipSlot = Theme.CreateShadowLabel("", S(12), S(34), tipW - S(24), S(18), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.70, Theme.Colors.cyanHighlight, false)
	self.tipStats = Theme.CreateShadowLabel("", S(12), S(56), tipW - S(24), S(20), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.74, Theme.Colors.okGreen, true)
	self.tipDesc = Theme.CreateShadowLabel("", S(12), S(82), tipW - S(24), S(44), self.tooltipPanel, LABEL_LEFT | LABEL_TOP, 0.68, Theme.Colors.textPrimary, false)
	self.tipHint = Theme.CreateShadowLabel("", S(12), tipH - S(28), tipW - S(24), S(20), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.68, Theme.Colors.textGold, true)
	self.tooltipPanel:SetHidden(true)

	-- 6. 隐藏 UI 提示条（按 H 键切换时显示）
	local hidW = S(220)
	self.hiddenHint = Theme.CreateStyledPanel(math.floor((size.x - hidW) * 0.5), S(14), hidW, S(26), root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("界面已隐藏（按 H 键恢复）", 0, 0, hidW, S(26), self.hiddenHint, LABEL_CENTER | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)
	self.hiddenHint:SetHidden(true)
end

--- 同步刷新左右面板及底部栏
function AvatarHud:SyncAll()
	if not self.assembler then return end
	self.equipPanel:Sync(self.assembler)
	self.invPanel:Sync(self.assembler)
	self.previewBar:Sync(self.assembler.currentAnim)
end

--- 处理装备详情悬浮展示
---@param item table|nil
---@param enter boolean
---@param source string "slot" | "bag"
function AvatarHud:HandleHoverItem(item, enter, source)
	if not enter or not item then
		self.tooltipPanel:SetHidden(true)
		return
	end
	local rar = AvatarConfig.Rarities[item.rarity] or AvatarConfig.Rarities.common
	local slotDef = AvatarConfig.SlotById[item.slot]
	local isEquipped = (self.assembler.equipped[item.slot] == item.id)

	local tx = (source == "slot") and self.tipLeftX or self.tipRightX
	self.tooltipPanel:SetShape(tx, self.tipY, self.tipW, self.tipH)
	self.tooltipPanel:SetColor(rar.color[1], rar.color[2], rar.color[3], 0.96, WIDGETCOLOR_BORDER)
	self.tooltipPanel:SetHidden(false)

	self.tipTitle:SetText(item.name)
	self.tipTitle:SetColor(rar.color)
	self.tipRarity:SetText("[" .. rar.name .. "]")
	self.tipRarity:SetColor(rar.color)
	self.tipSlot:SetText(string.format("部位: %s   所属系列: %s", slotDef and slotDef.name or item.slot, item.setTag or "通用"))

	local s = item.stats or {}
	local statArr = {}
	if (s.hp or 0) > 0 then table.insert(statArr, "生命 +" .. tostring(s.hp)) end
	if (s.atk or 0) > 0 then table.insert(statArr, "物攻 +" .. tostring(s.atk)) end
	if (s.def or 0) > 0 then table.insert(statArr, "防御 +" .. tostring(s.def)) end
	if (s.mag or 0) > 0 then table.insert(statArr, "魔攻 +" .. tostring(s.mag)) end
	if (s.spd or 0) ~= 0 then table.insert(statArr, string.format("移速 %+.1f", s.spd)) end
	self.tipStats:SetText(table.concat(statArr, "  "))

	self.tipDesc:SetText(item.desc or "")
	if isEquipped then
		self.tipHint:SetText("状态: 当前已穿戴（点击即脱下）")
		self.tipHint:SetColor(Theme.Colors.warnRed)
	else
		self.tipHint:SetText("状态: 在背包中（点击立即穿戴替换）")
		self.tipHint:SetColor(Theme.Colors.okGreen)
	end
end

--- 展示顶部反馈横幅
---@param text string
---@param color table|nil
---@param duration number|nil
function AvatarHud:ShowToast(text, color, duration)
	self.toastPanel:SetHidden(false)
	self.toastLabel:SetText(text)
	self.toastLabel:SetColor(color or Theme.Colors.textPrimary)
	local bc = color or Theme.Colors.cyanHighlight
	self.toastPanel:SetColor(bc[1], bc[2], bc[3], 0.95, WIDGETCOLOR_BORDER)
	self.toastTimer = duration or 1.8
end

--- 切换隐藏/显示所有 UI（方便单独观察 3D 模型）
function AvatarHud:ToggleHidden()
	self.hudHidden = not self.hudHidden
	self.equipPanel:SetHidden(self.hudHidden)
	self.invPanel:SetHidden(self.hudHidden)
	self.previewBar:SetHidden(self.hudHidden)
	self.topBanner:SetHidden(self.hudHidden)
	if self.hudHidden then
		self.toastPanel:SetHidden(true)
		self.tooltipPanel:SetHidden(true)
	end
	self.hiddenHint:SetHidden(not self.hudHidden)
end

--- 判断鼠标坐标是否位于任意可见 UI 面板内（防止点击 UI 触发 3D 视角拖拽）
---@param mx number
---@param my number
---@return boolean
function AvatarHud:IsPointOverUI(mx, my)
	if self.hudHidden then return false end
	local function hitRect(b)
		return b and mx >= b.x and mx <= (b.x + b.w) and my >= b.y and my <= (b.y + b.h)
	end
	return hitRect(self.equipPanel.bounds) or hitRect(self.invPanel.bounds) or hitRect(self.previewBar.bounds)
end

--- 处理引擎输入与窗口尺寸变动事件
---@param e Event
function AvatarHud:ProcessEvent(e)
	if self.ui then
		self.ui:ProcessEvent(e)
	end

	if e.id == EVENT_KEYDOWN then
		if self.world and self.world:GetPaused() then return true end
		if self.keyHeld[e.data] then return true end
		self.keyHeld[e.data] = true

		if e.data == KEY_H then
			self:ToggleHidden()
			return false
		elseif e.data == KEY_R then
			if self.controller and self.controller.ResetCamera then
				self.controller:ResetCamera()
				self:ShowToast("已重置展示视角", Theme.Colors.cyanHighlight, 1.2)
			end
			return false
		elseif e.data >= KEY_D1 and e.data <= KEY_D6 then
			local idx = (e.data - KEY_D1) + 1
			local anim = AvatarConfig.Animations[idx]
			if anim then
				self.assembler:PlayAnimation(anim.id)
				self:ShowToast("切换姿态动画：" .. anim.label, Theme.Colors.cyanHighlight, 1.3)
				self:SyncAll()
			end
			return false
		end
	elseif e.id == EVENT_KEYUP then
		self.keyHeld[e.data] = nil
	elseif e.id == EVENT_WINDOWSIZE or e.id == EVENT_WINDOWDPICHANGED then
		local win = ActiveWindow()
		local fb = win and win:GetFramebuffer() or nil
		if fb and (fb.size.x ~= self.fbSize.x or fb.size.y ~= self.fbSize.y) then
			self:BuildInterface()
			self:SyncAll()
		end
	end

	return true
end

--- 每帧更新 Toast 自动消隐与窗口自适应保底
---@param dt number
function AvatarHud:Update(dt)
	local win = ActiveWindow()
	local fb = win and win:GetFramebuffer() or nil
	if fb and (fb.size.x ~= self.fbSize.x or fb.size.y ~= self.fbSize.y) then
		self:BuildInterface()
		self:SyncAll()
	end

	if self.toastTimer > 0 then
		self.toastTimer = self.toastTimer - (dt or 0.016)
		if self.toastTimer <= 0 then
			self.toastPanel:SetHidden(true)
		end
	end
end

return AvatarHud

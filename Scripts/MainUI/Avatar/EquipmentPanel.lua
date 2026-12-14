--- 角色装备 UI 面板（屏幕左侧）：
--- 展示角色当前 7 个独立可穿脱装备槽位、穿戴状态、实时汇总属性、基础头型选择与一键脱光功能。
local Theme = import("../Theme.lua")
local AvatarConfig = import("../../Game/Avatar/AvatarConfig.lua")

local EquipmentPanel = {}
EquipmentPanel.__index = EquipmentPanel

--- 格式化单件装备核心属性简述
---@param item table
---@return string
local function FormatItemBriefStats(item)
	if not item or not item.stats then return "" end
	local s = item.stats
	local parts = {}
	if (s.hp or 0) > 0 then table.insert(parts, "+" .. tostring(s.hp) .. "生命") end
	if (s.atk or 0) > 0 then table.insert(parts, "+" .. tostring(s.atk) .. "物攻") end
	if (s.def or 0) > 0 then table.insert(parts, "+" .. tostring(s.def) .. "防御") end
	if (s.mag or 0) > 0 then table.insert(parts, "+" .. tostring(s.mag) .. "魔攻") end
	if #parts == 0 and (s.spd or 0) ~= 0 then
		table.insert(parts, string.format("%+.1f移速", s.spd))
	end
	if #parts > 2 then
		return parts[1] .. "  " .. parts[2]
	end
	return table.concat(parts, "  ")
end

--- 创建左侧角色装备面板
---@param opts table { root, fbW, fbH, scale, assets, onUnequipSlot, onUnequipAll, onSelectHeadStyle, onHoverItem }
---@return table
function EquipmentPanel.Create(opts)
	local self = setmetatable({}, EquipmentPanel)
	self.root = opts.root
	self.scale = opts.scale
	self.assets = opts.assets
	self.onUnequipSlot = opts.onUnequipSlot
	self.onUnequipAll = opts.onUnequipAll
	self.onSelectHeadStyle = opts.onSelectHeadStyle
	self.onHoverItem = opts.onHoverItem

	local S = function(v) return Theme.S(v, self.scale) end
	local margin = S(16)
	local panelW = S(356)
	local panelH = math.min(opts.fbH - margin * 2, S(768))
	local panelX = margin
	local panelY = math.floor((opts.fbH - panelH) * 0.5)

	self.bounds = { x = panelX, y = panelY, w = panelW, h = panelH }
	self.panel = Theme.CreateStyledPanel(panelX, panelY, panelW, panelH, self.root, Theme.Colors.panelBg, Theme.Colors.goldBorder)

	local padX = S(12)
	local innerW = panelW - padX * 2

	-- 1. 顶部标题与装扮件数统计
	local hdrH = S(34)
	local hdrPanel = Theme.CreateStyledPanel(padX, S(10), innerW, hdrH, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
	Theme.CreateShadowLabel("角色装备面板", S(10), 0, innerW - S(100), hdrH, hdrPanel, LABEL_LEFT | LABEL_MIDDLE, 0.92, Theme.Colors.textGold, true)
	self.countLabel = Theme.CreateShadowLabel("已穿 0 / 7", S(10), 0, innerW - S(20), hdrH, hdrPanel, LABEL_RIGHT | LABEL_MIDDLE, 0.78, Theme.Colors.cyanHighlight, true)

	-- 2. 套装称号与实时汇总属性面板
	local statY = S(50)
	local statH = S(96)
	local statBox = Theme.CreateStyledPanel(padX, statY, innerW, statH, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
	self.titleLabel = Theme.CreateShadowLabel("无甲素体 · 冒险新兵", S(10), S(6), innerW - S(20), S(20), statBox, LABEL_LEFT | LABEL_MIDDLE, 0.78, Theme.Colors.goldBright, true)
	self.partsLabel = Theme.CreateShadowLabel("网格部件: 0", S(10), S(6), innerW - S(20), S(20), statBox, LABEL_RIGHT | LABEL_MIDDLE, 0.68, Theme.Colors.textSecondary, false)

	-- 2x3 属性格
	self.statLabels = {}
	local statKeys = {
		{ key = "power", name = "战力", col = Theme.Colors.goldBright },
		{ key = "hp",    name = "生命", col = Theme.Colors.okGreen },
		{ key = "atk",   name = "物攻", col = { 0.98, 0.56, 0.34, 1.0 } },
		{ key = "def",   name = "防御", col = Theme.Colors.cyanHighlight },
		{ key = "mag",   name = "魔攻", col = { 0.78, 0.54, 1.0, 1.0 } },
		{ key = "spd",   name = "移速", col = Theme.Colors.textPrimary },
	}
	local cellW = math.floor((innerW - S(24)) / 2)
	for i, sk in ipairs(statKeys) do
		local c = (i - 1) % 2
		local r = math.floor((i - 1) / 2)
		local sx = S(10) + c * (cellW + S(4))
		local sy = S(30) + r * S(20)
		local lbl = Theme.CreateShadowLabel(sk.name .. ": --", sx, sy, cellW, S(18), statBox, LABEL_LEFT | LABEL_MIDDLE, 0.72, sk.col, true)
		self.statLabels[sk.key] = { label = lbl, name = sk.name }
	end

	-- 3. 7 大独立装备槽位列表
	local slotsStartY = statY + statH + S(10)
	local bottomZoneH = S(110)
	local availH = panelH - slotsStartY - bottomZoneH
	local slotCount = #AvatarConfig.Slots
	local slotGap = S(6)
	local slotH = math.max(S(48), math.floor((availH - slotGap * (slotCount - 1)) / slotCount))

	self.slotWidgets = {}
	for i, slotDef in ipairs(AvatarConfig.Slots) do
		local sy = slotsStartY + (i - 1) * (slotH + slotGap)
		local card = Theme.CreateStyledPanel(padX, sy, innerW, slotH, self.panel, Theme.Colors.panelBgLight, Theme.Colors.steelBorder)

		-- 左侧图标框
		local iconSz = slotH - S(10)
		local iconFrame = Theme.CreateStyledPanel(S(6), S(5), iconSz, iconSz, card, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
		local iconImg = CreatePanel(2, 2, iconSz - 4, iconSz - 4, iconFrame)
		iconImg:SetColor(0, 0, 0, 0)
		local emptyTex = self.assets.Get(slotDef.emptyIcon)
		if emptyTex then
			iconImg:SetTexture(emptyTex, PIXMAP_STRETCH)
		end

		-- 右侧脱下按钮区域预留
		local unequipW = S(56)
		local unequipH = S(26)
		local textX = S(12) + iconSz
		local textW = innerW - textX - unequipW - S(14)

		local nameLabel = Theme.CreateShadowLabel("[" .. slotDef.name .. "] " .. slotDef.emptyText, textX, S(5), textW, S(20), card, LABEL_LEFT | LABEL_MIDDLE, 0.76, Theme.Colors.textMuted, true)
		local subLabel = Theme.CreateShadowLabel("点击右侧背包装备穿戴", textX, S(26), textW, S(18), card, LABEL_LEFT | LABEL_MIDDLE, 0.64, Theme.Colors.textSecondary, false)

		-- 整卡透明悬停与右键快速脱下热区（放在图标和文字上方、脱下按钮下方）
		local cardHit = CreatePanel(0, 0, innerW - unequipW - S(10), slotH, card)
		cardHit:SetColor(0, 0, 0, 0)
		cardHit:SetCursor(CURSOR_HAND)

		-- 右侧独立「脱下」按钮
		local btnX = innerW - unequipW - S(8)
		local btnY = math.floor((slotH - unequipH) * 0.5)
		local unequipBtn = Theme.CreateStyledPanel(btnX, btnY, unequipW, unequipH, card, { 0.34, 0.12, 0.14, 0.94 }, { 0.88, 0.34, 0.34, 0.95 })
		Theme.CreateShadowLabel("脱下", 0, 0, unequipW, unequipH, unequipBtn, LABEL_CENTER | LABEL_MIDDLE, 0.70, Theme.Colors.textPrimary, true)
		local unequipHit = CreatePanel(0, 0, unequipW, unequipH, unequipBtn)
		unequipHit:SetColor(0, 0, 0, 0)
		unequipHit:SetCursor(CURSOR_HAND)
		unequipBtn:SetHidden(true)

		local entry = {
			slotDef = slotDef,
			card = card,
			iconFrame = iconFrame,
			iconImg = iconImg,
			nameLabel = nameLabel,
			subLabel = subLabel,
			unequipBtn = unequipBtn,
			currentItem = nil,
		}

		ListenEvent(EVENT_MOUSEENTER, cardHit, function()
			card:SetColor(0.14, 0.19, 0.28, 0.94, WIDGETCOLOR_BACKGROUND)
			if self.onHoverItem and entry.currentItem then
				self.onHoverItem(entry.currentItem, true, "slot")
			end
			return false
		end)
		ListenEvent(EVENT_MOUSELEAVE, cardHit, function()
			card:SetColor(Theme.Colors.panelBgLight[1], Theme.Colors.panelBgLight[2], Theme.Colors.panelBgLight[3], Theme.Colors.panelBgLight[4], WIDGETCOLOR_BACKGROUND)
			if self.onHoverItem then
				self.onHoverItem(entry.currentItem, false, "slot")
			end
			return false
		end)
		ListenEvent(EVENT_MOUSEDOWN, cardHit, function(ev)
			if (ev.data == MOUSE_RIGHT or ev.data == MOUSE_LEFT) and entry.currentItem and self.onUnequipSlot then
				self.onUnequipSlot(slotDef.id)
				return false
			end
			return true
		end)

		ListenEvent(EVENT_MOUSEENTER, unequipHit, function()
			unequipBtn:SetColor(0.56, 0.18, 0.20, 0.98, WIDGETCOLOR_BACKGROUND)
			if self.onHoverItem and entry.currentItem then
				self.onHoverItem(entry.currentItem, true, "slot")
			end
			return false
		end)
		ListenEvent(EVENT_MOUSELEAVE, unequipHit, function()
			unequipBtn:SetColor(0.34, 0.12, 0.14, 0.94, WIDGETCOLOR_BACKGROUND)
			if self.onHoverItem then
				self.onHoverItem(entry.currentItem, false, "slot")
			end
			return false
		end)
		ListenEvent(EVENT_MOUSEDOWN, unequipHit, function(ev)
			if ev.data == MOUSE_LEFT and self.onUnequipSlot then
				self.onUnequipSlot(slotDef.id)
				return false
			end
			return true
		end)

		self.slotWidgets[slotDef.id] = entry
	end

	-- 4. 底部基础头型切换条 + 全部脱下按钮
	local footY = panelH - bottomZoneH + S(8)
	Theme.CreateShadowLabel("基础面容与发型（脱盔可见）", padX, footY, innerW, S(18), self.panel, LABEL_LEFT | LABEL_MIDDLE, 0.68, Theme.Colors.textSecondary, true)

	local hsY = footY + S(22)
	local hsCount = #AvatarConfig.HeadStyles
	local hsGap = S(6)
	local hsW = math.floor((innerW - hsGap * (hsCount - 1)) / hsCount)
	local hsH = S(26)
	self.headButtons = {}
	for i, hs in ipairs(AvatarConfig.HeadStyles) do
		local hx = padX + (i - 1) * (hsW + hsGap)
		local hb = Theme.CreateStyledPanel(hx, hsY, hsW, hsH, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
		local hl = Theme.CreateShadowLabel(hs.name, 0, 0, hsW, hsH, hb, LABEL_CENTER | LABEL_MIDDLE, 0.64, Theme.Colors.textSecondary, true)
		local hh = CreatePanel(0, 0, hsW, hsH, hb)
		hh:SetColor(0, 0, 0, 0)
		hh:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEDOWN, hh, function(ev)
			if ev.data == MOUSE_LEFT and self.onSelectHeadStyle then
				self.onSelectHeadStyle(hs.id)
				return false
			end
			return true
		end)
		self.headButtons[hs.id] = { panel = hb, label = hl }
	end

	local stripY = hsY + hsH + S(10)
	local stripH = S(32)
	self.stripBtn = Theme.CreateStyledPanel(padX, stripY, innerW, stripH, self.panel, { 0.28, 0.12, 0.14, 0.94 }, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("全部脱下（还原无甲素体状态）", 0, 0, innerW, stripH, self.stripBtn, LABEL_CENTER | LABEL_MIDDLE, 0.78, Theme.Colors.textPrimary, true)
	local stripHit = CreatePanel(0, 0, innerW, stripH, self.stripBtn)
	stripHit:SetColor(0, 0, 0, 0)
	stripHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEENTER, stripHit, function()
		self.stripBtn:SetColor(0.46, 0.16, 0.18, 0.98, WIDGETCOLOR_BACKGROUND)
		self.stripBtn:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
		return false
	end)
	ListenEvent(EVENT_MOUSELEAVE, stripHit, function()
		self.stripBtn:SetColor(0.28, 0.12, 0.14, 0.94, WIDGETCOLOR_BACKGROUND)
		self.stripBtn:SetColor(Theme.Colors.goldBorder[1], Theme.Colors.goldBorder[2], Theme.Colors.goldBorder[3], Theme.Colors.goldBorder[4], WIDGETCOLOR_BORDER)
		return false
	end)
	ListenEvent(EVENT_MOUSEDOWN, stripHit, function(ev)
		if ev.data == MOUSE_LEFT and self.onUnequipAll then
			self.onUnequipAll()
			return false
		end
		return true
	end)

	return self
end

--- 同步刷新所有装备槽位、头型按钮高亮与角色属性数值
---@param assembler table
function EquipmentPanel:Sync(assembler)
	local st = assembler:ComputeStats()
	self.countLabel:SetText(string.format("已穿 %d / %d", st.equippedCount, #AvatarConfig.Slots))
	self.titleLabel:SetText(st.title)
	self.partsLabel:SetText(string.format("激活部件: %d", st.activePartsCount))

	self.statLabels.power.label:SetText("战力: " .. Theme.FormatInt(st.power))
	self.statLabels.hp.label:SetText("生命: " .. Theme.FormatInt(st.hp))
	self.statLabels.atk.label:SetText("物攻: " .. Theme.FormatInt(st.atk))
	self.statLabels.def.label:SetText("防御: " .. Theme.FormatInt(st.def))
	self.statLabels.mag.label:SetText("魔攻: " .. Theme.FormatInt(st.mag))
	self.statLabels.spd.label:SetText(string.format("移速: %.1f m/s", st.spd))

	for _, slotDef in ipairs(AvatarConfig.Slots) do
		local entry = self.slotWidgets[slotDef.id]
		local itemId = assembler.equipped[slotDef.id]
		local item = itemId and AvatarConfig.ItemById[itemId] or nil
		entry.currentItem = item

		if item then
			local rar = AvatarConfig.Rarities[item.rarity] or AvatarConfig.Rarities.common
			local rc = rar.color
			entry.iconFrame:SetColor(rc[1], rc[2], rc[3], 1.0, WIDGETCOLOR_BORDER)
			entry.card:SetColor(rc[1], rc[2], rc[3], 0.72, WIDGETCOLOR_BORDER)
			local tex = self.assets.Get(item.icon)
			if tex then entry.iconImg:SetTexture(tex, PIXMAP_STRETCH) end
			entry.iconImg:SetColor(0, 0, 0, 0)
			entry.nameLabel:SetText("[" .. slotDef.name .. "] " .. item.name)
			entry.nameLabel:SetColor(rc)
			entry.subLabel:SetText(FormatItemBriefStats(item) .. "  (" .. (item.setTag or "") .. ")")
			entry.subLabel:SetColor(Theme.Colors.textSecondary)
			entry.unequipBtn:SetHidden(false)
		else
			entry.iconFrame:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.85, WIDGETCOLOR_BORDER)
			entry.card:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.65, WIDGETCOLOR_BORDER)
			local emptyTex = self.assets.Get(slotDef.emptyIcon)
			if emptyTex then entry.iconImg:SetTexture(emptyTex, PIXMAP_STRETCH) end
			entry.iconImg:SetColor(0, 0, 0, 0)
			entry.nameLabel:SetText("[" .. slotDef.name .. "] " .. slotDef.emptyText)
			entry.nameLabel:SetColor(Theme.Colors.textMuted)
			entry.subLabel:SetText("未装备 · 点击右侧背包穿戴")
			entry.subLabel:SetColor(Theme.Colors.textMuted)
			entry.unequipBtn:SetHidden(true)
		end
	end

	for id, btn in pairs(self.headButtons) do
		if id == assembler.headStyleId then
			btn.panel:SetColor(0.18, 0.26, 0.42, 0.96, WIDGETCOLOR_BACKGROUND)
			btn.panel:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
			btn.label:SetColor(Theme.Colors.textGold)
		else
			btn.panel:SetColor(Theme.Colors.panelBgDeep[1], Theme.Colors.panelBgDeep[2], Theme.Colors.panelBgDeep[3], 0.90, WIDGETCOLOR_BACKGROUND)
			btn.panel:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.85, WIDGETCOLOR_BORDER)
			btn.label:SetColor(Theme.Colors.textSecondary)
		end
	end
end

--- 设置显隐
---@param hide boolean
function EquipmentPanel:SetHidden(hide)
	self.panel:SetHidden(hide)
end

return EquipmentPanel

--- 角色背包 UI 面板（屏幕右侧）：
--- 支持按装备部位筛选（全部/头饰/胸甲/护手/护腿/披风/主手/副手）、分页浏览、
--- 品质框显示、穿戴标记高亮、单击一键穿戴/脱下以及悬停详情对比。
local Theme = import("../Theme.lua")
local AvatarConfig = import("../../Game/Avatar/AvatarConfig.lua")

local InventoryPanel = {}
InventoryPanel.__index = InventoryPanel

local CATEGORIES = {
	{ id = "all",      name = "全部", short = "全" },
	{ id = "head",     name = "头饰", short = "盔" },
	{ id = "chest",    name = "胸甲", short = "甲" },
	{ id = "arms",     name = "护手", short = "手" },
	{ id = "legs",     name = "护腿", short = "腿" },
	{ id = "back",     name = "披风", short = "背" },
	{ id = "mainhand", name = "主手", short = "武" },
	{ id = "offhand",  name = "副手", short = "盾" },
}

local SLOT_BADGE = {}
for _, c in ipairs(CATEGORIES) do
	SLOT_BADGE[c.id] = c.short
end

--- 截断长名称以适配网格卡片底部显示
---@param s string
---@param maxChars integer
---@return string
local function ShortName(s)
	-- UTF-8 中文安全截取前 5 个字符，保持卡片底部整齐
	local bytes = #s
	local count = 0
	local i = 1
	while i <= bytes do
		local b = string.byte(s, i)
		local step = 1
		if b >= 240 then step = 4
		elseif b >= 224 then step = 3
		elseif b >= 192 then step = 2
		end
		count = count + 1
		if count > 5 then
			return string.sub(s, 1, i - 1)
		end
		i = i + step
	end
	return s
end

--- 创建右侧背包面板
---@param opts table { root, fbW, fbH, scale, assets, onToggleItem, onHoverItem }
---@return table
function InventoryPanel.Create(opts)
	local self = setmetatable({}, InventoryPanel)
	self.root = opts.root
	self.scale = opts.scale
	self.assets = opts.assets
	self.onToggleItem = opts.onToggleItem
	self.onHoverItem = opts.onHoverItem
	self.activeCat = "all"
	self.page = 1
	self.pageSize = 16
	self.filteredItems = {}

	local S = function(v) return Theme.S(v, self.scale) end
	local margin = S(16)
	local panelW = S(392)
	local panelH = math.min(opts.fbH - margin * 2, S(768))
	local panelX = opts.fbW - panelW - margin
	local panelY = math.floor((opts.fbH - panelH) * 0.5)

	self.bounds = { x = panelX, y = panelY, w = panelW, h = panelH }
	self.panel = Theme.CreateStyledPanel(panelX, panelY, panelW, panelH, self.root, Theme.Colors.panelBg, Theme.Colors.goldBorder)

	local padX = S(12)
	local innerW = panelW - padX * 2

	-- 1. 顶部标题栏
	local hdrH = S(34)
	local hdrPanel = Theme.CreateStyledPanel(padX, S(10), innerW, hdrH, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
	Theme.CreateShadowLabel("装备背包仓库", S(10), 0, innerW - S(130), hdrH, hdrPanel, LABEL_LEFT | LABEL_MIDDLE, 0.92, Theme.Colors.textGold, true)
	self.countLabel = Theme.CreateShadowLabel("共 0 件", S(10), 0, innerW - S(20), hdrH, hdrPanel, LABEL_RIGHT | LABEL_MIDDLE, 0.76, Theme.Colors.textSecondary, true)

	-- 2. 8 个分类筛选标签（2行 x 4列）
	local catStartY = S(52)
	local catGap = S(6)
	local catW = math.floor((innerW - catGap * 3) / 4)
	local catH = S(26)
	self.catButtons = {}
	for i, cat in ipairs(CATEGORIES) do
		local c = (i - 1) % 4
		local r = math.floor((i - 1) / 4)
		local cx = padX + c * (catW + catGap)
		local cy = catStartY + r * (catH + S(5))
		local cb = Theme.CreateStyledPanel(cx, cy, catW, catH, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
		local cl = Theme.CreateShadowLabel(cat.name, 0, 0, catW, catH, cb, LABEL_CENTER | LABEL_MIDDLE, 0.72, Theme.Colors.textSecondary, true)
		local ch = CreatePanel(0, 0, catW, catH, cb)
		ch:SetColor(0, 0, 0, 0)
		ch:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEDOWN, ch, function(ev)
			if ev.data == MOUSE_LEFT then
				self.activeCat = cat.id
				self.page = 1
				if self.lastAssembler then
					self:Sync(self.lastAssembler)
				end
				return false
			end
			return true
		end)
		self.catButtons[cat.id] = { panel = cb, label = cl }
	end

	-- 3. 4x4 背包物品网格
	local gridTopY = catStartY + catH * 2 + S(16)
	local footH = S(74)
	local gridAvailH = panelH - gridTopY - footH
	local cols = 4
	local rows = 4
	local cellGapX = S(8)
	local cellGapY = S(8)
	local cellW = math.floor((innerW - cellGapX * (cols - 1)) / cols)
	local cellH = math.min(S(116), math.floor((gridAvailH - cellGapY * (rows - 1)) / rows))

	self.gridSlots = {}
	for i = 1, self.pageSize do
		local c = (i - 1) % cols
		local r = math.floor((i - 1) / cols)
		local gx = padX + c * (cellW + cellGapX)
		local gy = gridTopY + r * (cellH + cellGapY)

		local box = Theme.CreateStyledPanel(gx, gy, cellW, cellH, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
		local iconSz = math.min(cellW - S(16), cellH - S(30))
		local iconX = math.floor((cellW - iconSz) * 0.5)
		local iconY = S(6)

		local iconPanel = CreatePanel(iconX, iconY, iconSz, iconSz, box)
		iconPanel:SetColor(0, 0, 0, 0)

		-- 左上部位角标
		local tagW, tagH = S(18), S(15)
		local tagBg = Theme.CreateStyledPanel(S(3), S(3), tagW, tagH, box, Theme.Colors.badgeBg, Theme.Colors.steelBorder)
		local tagLbl = Theme.CreateShadowLabel("", 0, 0, tagW, tagH, tagBg, LABEL_CENTER | LABEL_MIDDLE, 0.58, Theme.Colors.textSecondary, true)

		-- 右上「已穿」金徽标
		local eqW, eqH = S(32), S(16)
		local eqBg = Theme.CreateStyledPanel(cellW - eqW - S(3), S(3), eqW, eqH, box, { 0.12, 0.36, 0.20, 0.96 }, Theme.Colors.okGreen)
		Theme.CreateShadowLabel("已穿", 0, 0, eqW, eqH, eqBg, LABEL_CENTER | LABEL_MIDDLE, 0.58, Theme.Colors.okGreen, true)
		eqBg:SetHidden(true)

		-- 底部名称标签
		local nameLbl = Theme.CreateShadowLabel("", S(2), cellH - S(22), cellW - S(4), S(18), box, LABEL_CENTER | LABEL_MIDDLE, 0.64, Theme.Colors.textPrimary, true)

		-- 顶层透明热区
		local hit = CreatePanel(0, 0, cellW, cellH, box)
		hit:SetColor(0, 0, 0, 0)
		hit:SetCursor(CURSOR_HAND)

		local slot = {
			box = box,
			iconPanel = iconPanel,
			tagBg = tagBg,
			tagLbl = tagLbl,
			eqBg = eqBg,
			nameLbl = nameLbl,
			hit = hit,
			item = nil,
			isEquipped = false,
		}

		ListenEvent(EVENT_MOUSEENTER, hit, function()
			if slot.item then
				box:SetColor(0.14, 0.22, 0.34, 0.96, WIDGETCOLOR_BACKGROUND)
				if self.onHoverItem then
					self.onHoverItem(slot.item, true, "bag")
				end
			end
			return false
		end)
		ListenEvent(EVENT_MOUSELEAVE, hit, function()
			if slot.isEquipped then
				box:SetColor(0.08, 0.16, 0.14, 0.94, WIDGETCOLOR_BACKGROUND)
			else
				box:SetColor(Theme.Colors.panelBgDeep[1], Theme.Colors.panelBgDeep[2], Theme.Colors.panelBgDeep[3], Theme.Colors.panelBgDeep[4], WIDGETCOLOR_BACKGROUND)
			end
			if self.onHoverItem then
				self.onHoverItem(slot.item, false, "bag")
			end
			return false
		end)
		ListenEvent(EVENT_MOUSEDOWN, hit, function(ev)
			if (ev.data == MOUSE_LEFT or ev.data == MOUSE_RIGHT) and slot.item and self.onToggleItem then
				self.onToggleItem(slot.item.id)
				return false
			end
			return true
		end)

		table.insert(self.gridSlots, slot)
	end

	-- 4. 底部分页栏与操作提示
	local pageY = panelH - footH + S(8)
	local btnW, btnH = S(92), S(28)
	self.prevBtn = Theme.CreateStyledPanel(padX, pageY, btnW, btnH, self.panel, Theme.Colors.panelBgLight, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("◀ 上一页", 0, 0, btnW, btnH, self.prevBtn, LABEL_CENTER | LABEL_MIDDLE, 0.70, Theme.Colors.textPrimary, true)
	local prevHit = CreatePanel(0, 0, btnW, btnH, self.prevBtn)
	prevHit:SetColor(0, 0, 0, 0)
	prevHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEDOWN, prevHit, function(ev)
		if ev.data == MOUSE_LEFT and self.page > 1 then
			self.page = self.page - 1
			if self.lastAssembler then self:Sync(self.lastAssembler) end
			return false
		end
		return true
	end)

	self.pageLabel = Theme.CreateShadowLabel("第 1 / 1 页", padX + btnW, pageY, innerW - btnW * 2, btnH, self.panel, LABEL_CENTER | LABEL_MIDDLE, 0.76, Theme.Colors.textGold, true)

	self.nextBtn = Theme.CreateStyledPanel(padX + innerW - btnW, pageY, btnW, btnH, self.panel, Theme.Colors.panelBgLight, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("下一页 ▶", 0, 0, btnW, btnH, self.nextBtn, LABEL_CENTER | LABEL_MIDDLE, 0.70, Theme.Colors.textPrimary, true)
	local nextHit = CreatePanel(0, 0, btnW, btnH, self.nextBtn)
	nextHit:SetColor(0, 0, 0, 0)
	nextHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEDOWN, nextHit, function(ev)
		if ev.data == MOUSE_LEFT and self.page < (self.totalPages or 1) then
			self.page = self.page + 1
			if self.lastAssembler then self:Sync(self.lastAssembler) end
			return false
		end
		return true
	end)

	Theme.CreateShadowLabel("操作: 左键点击未穿戴装备即穿戴 / 再次点击已穿装备即脱下", padX, pageY + btnH + S(8), innerW, S(20), self.panel, LABEL_CENTER | LABEL_MIDDLE, 0.64, Theme.Colors.cyanHighlight, false)

	return self
end

--- 刷新分类高亮、筛选列表、网格槽位与分页页码
---@param assembler table
function InventoryPanel:Sync(assembler)
	self.lastAssembler = assembler

	-- 更新分类按钮高亮
	for id, cb in pairs(self.catButtons) do
		if id == self.activeCat then
			cb.panel:SetColor(0.16, 0.24, 0.38, 0.96, WIDGETCOLOR_BACKGROUND)
			cb.panel:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
			cb.label:SetColor(Theme.Colors.textGold)
		else
			cb.panel:SetColor(Theme.Colors.panelBgDeep[1], Theme.Colors.panelBgDeep[2], Theme.Colors.panelBgDeep[3], 0.90, WIDGETCOLOR_BACKGROUND)
			cb.panel:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.85, WIDGETCOLOR_BORDER)
			cb.label:SetColor(Theme.Colors.textSecondary)
		end
	end

	-- 过滤当前类别
	self.filteredItems = {}
	for _, item in ipairs(AvatarConfig.Items) do
		if self.activeCat == "all" or item.slot == self.activeCat then
			table.insert(self.filteredItems, item)
		end
	end

	local total = #self.filteredItems
	self.totalPages = math.max(1, math.ceil(total / self.pageSize))
	if self.page > self.totalPages then self.page = self.totalPages end

	self.countLabel:SetText(string.format("共 %d 件", total))
	self.pageLabel:SetText(string.format("第 %d / %d 页", self.page, self.totalPages))

	local startIdx = (self.page - 1) * self.pageSize
	for i, slot in ipairs(self.gridSlots) do
		local item = self.filteredItems[startIdx + i]
		slot.item = item
		if item then
			local eqId = assembler.equipped[item.slot]
			local isEq = (eqId == item.id)
			slot.isEquipped = isEq
			local rar = AvatarConfig.Rarities[item.rarity] or AvatarConfig.Rarities.common
			local rc = rar.color

			slot.iconPanel:SetHidden(false)
			local tex = self.assets.Get(item.icon)
			if tex then slot.iconPanel:SetTexture(tex, PIXMAP_STRETCH) end
			slot.tagBg:SetHidden(false)
			slot.tagLbl:SetText(SLOT_BADGE[item.slot] or "")
			slot.eqBg:SetHidden(not isEq)
			slot.nameLbl:SetHidden(false)
			slot.nameLbl:SetText(ShortName(item.name))
			slot.nameLbl:SetColor(rc)
			slot.hit:SetCursor(CURSOR_HAND)

			if isEq then
				slot.box:SetColor(0.08, 0.16, 0.14, 0.94, WIDGETCOLOR_BACKGROUND)
				slot.box:SetColor(Theme.Colors.okGreen[1], Theme.Colors.okGreen[2], Theme.Colors.okGreen[3], 1.0, WIDGETCOLOR_BORDER)
			else
				slot.box:SetColor(Theme.Colors.panelBgDeep[1], Theme.Colors.panelBgDeep[2], Theme.Colors.panelBgDeep[3], 0.92, WIDGETCOLOR_BACKGROUND)
				slot.box:SetColor(rc[1], rc[2], rc[3], 0.85, WIDGETCOLOR_BORDER)
			end
		else
			slot.isEquipped = false
			slot.iconPanel:SetHidden(true)
			slot.tagBg:SetHidden(true)
			slot.eqBg:SetHidden(true)
			slot.nameLbl:SetHidden(true)
			slot.hit:SetCursor(CURSOR_DEFAULT)
			slot.box:SetColor(0.02, 0.03, 0.05, 0.55, WIDGETCOLOR_BACKGROUND)
			slot.box:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.35, WIDGETCOLOR_BORDER)
		end
	end
end

--- 设置显隐
---@param hide boolean
function InventoryPanel:SetHidden(hide)
	self.panel:SetHidden(hide)
end

return InventoryPanel

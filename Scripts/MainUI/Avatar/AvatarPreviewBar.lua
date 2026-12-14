--- 底部居中 3D 试衣控制条：
--- 提供待机/行走/奔跑/欢呼/挥砍/施法骨骼动画切换、一键套装预设测试、随机混搭与视角提示。
local Theme = import("../Theme.lua")
local AvatarConfig = import("../../Game/Avatar/AvatarConfig.lua")

local AvatarPreviewBar = {}
AvatarPreviewBar.__index = AvatarPreviewBar

--- 创建底部试衣动作与套装预设栏
---@param opts table { root, fbW, fbH, scale, leftEdge, rightEdge, onSelectAnim, onSelectPreset, onRandomize, onResetCamera }
---@return table
function AvatarPreviewBar.Create(opts)
	local self = setmetatable({}, AvatarPreviewBar)
	self.root = opts.root
	self.scale = opts.scale
	self.onSelectAnim = opts.onSelectAnim
	self.onSelectPreset = opts.onSelectPreset
	self.onRandomize = opts.onRandomize
	self.onResetCamera = opts.onResetCamera

	local S = function(v) return Theme.S(v, self.scale) end
	local availW = math.max(S(460), (opts.rightEdge - opts.leftEdge) - S(20))
	local barW = math.min(S(740), availW)
	local barH = S(96)
	local barX = math.floor((opts.leftEdge + opts.rightEdge - barW) * 0.5)
	local barY = opts.fbH - barH - S(16)

	self.bounds = { x = barX, y = barY, w = barW, h = barH }
	self.panel = Theme.CreateStyledPanel(barX, barY, barW, barH, self.root, Theme.Colors.dockBg, Theme.Colors.goldBorder)

	local padX = S(12)
	local innerW = barW - padX * 2

	-- 第 1 排：动作姿态切换 + 重置视角
	local row1Y = S(8)
	local row1H = S(26)
	local lblW = S(58)
	Theme.CreateShadowLabel("动作姿态", padX, row1Y, lblW, row1H, self.panel, LABEL_LEFT | LABEL_MIDDLE, 0.70, Theme.Colors.textGold, true)

	local animCount = #AvatarConfig.Animations + 1
	local gap = S(5)
	local btnAreaW = innerW - lblW
	local animBtnW = math.floor((btnAreaW - gap * (animCount - 1)) / animCount)

	self.animButtons = {}
	for i, anim in ipairs(AvatarConfig.Animations) do
		local ax = padX + lblW + (i - 1) * (animBtnW + gap)
		local ab = Theme.CreateStyledPanel(ax, row1Y, animBtnW, row1H, self.panel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
		local al = Theme.CreateShadowLabel(anim.label, 0, 0, animBtnW, row1H, ab, LABEL_CENTER | LABEL_MIDDLE, 0.66, Theme.Colors.textSecondary, true)
		local ah = CreatePanel(0, 0, animBtnW, row1H, ab)
		ah:SetColor(0, 0, 0, 0)
		ah:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEDOWN, ah, function(ev)
			if ev.data == MOUSE_LEFT and self.onSelectAnim then
				self.onSelectAnim(anim.id, anim.label)
				return false
			end
			return true
		end)
		self.animButtons[anim.id] = { panel = ab, label = al }
	end

	-- 第 1 排末尾：重置视角按钮
	local camX = padX + lblW + (#AvatarConfig.Animations) * (animBtnW + gap)
	local camBtn = Theme.CreateStyledPanel(camX, row1Y, animBtnW, row1H, self.panel, Theme.Colors.panelBgLight, Theme.Colors.cyanHighlight)
	Theme.CreateShadowLabel("重置视角", 0, 0, animBtnW, row1H, camBtn, LABEL_CENTER | LABEL_MIDDLE, 0.64, Theme.Colors.cyanHighlight, true)
	local camHit = CreatePanel(0, 0, animBtnW, row1H, camBtn)
	camHit:SetColor(0, 0, 0, 0)
	camHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEDOWN, camHit, function(ev)
		if ev.data == MOUSE_LEFT and self.onResetCamera then
			self.onResetCamera()
			return false
		end
		return true
	end)

	-- 第 2 排：一键套装预设 + 随机混搭
	local row2Y = row1Y + row1H + S(8)
	local row2H = S(28)
	Theme.CreateShadowLabel("快捷套装", padX, row2Y, lblW, row2H, self.panel, LABEL_LEFT | LABEL_MIDDLE, 0.70, Theme.Colors.textGold, true)

	local preCount = #AvatarConfig.Presets + 1
	local preBtnW = math.floor((btnAreaW - gap * (preCount - 1)) / preCount)
	self.presetButtons = {}
	for i, pr in ipairs(AvatarConfig.Presets) do
		local px = padX + lblW + (i - 1) * (preBtnW + gap)
		local isNaked = (pr.id == "naked")
		local bgCol = isNaked and { 0.28, 0.12, 0.14, 0.92 } or Theme.Colors.panelBgDeep
		local brdCol = isNaked and { 0.88, 0.36, 0.36, 0.92 } or Theme.Colors.goldBorder
		local pb = Theme.CreateStyledPanel(px, row2Y, preBtnW, row2H, self.panel, bgCol, brdCol)
		Theme.CreateShadowLabel(pr.name, 0, 0, preBtnW, row2H, pb, LABEL_CENTER | LABEL_MIDDLE, 0.64, Theme.Colors.textPrimary, true)
		local ph = CreatePanel(0, 0, preBtnW, row2H, pb)
		ph:SetColor(0, 0, 0, 0)
		ph:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEENTER, ph, function()
			pb:SetColor(0.20, 0.28, 0.42, 0.96, WIDGETCOLOR_BACKGROUND)
			return false
		end)
		ListenEvent(EVENT_MOUSELEAVE, ph, function()
			pb:SetColor(bgCol[1], bgCol[2], bgCol[3], bgCol[4], WIDGETCOLOR_BACKGROUND)
			return false
		end)
		ListenEvent(EVENT_MOUSEDOWN, ph, function(ev)
			if ev.data == MOUSE_LEFT and self.onSelectPreset then
				self.onSelectPreset(pr.id)
				return false
			end
			return true
		end)
		table.insert(self.presetButtons, pb)
	end

	-- 第 2 排末尾：随机混搭按钮
	local rndX = padX + lblW + (#AvatarConfig.Presets) * (preBtnW + gap)
	local rndBtn = Theme.CreateStyledPanel(rndX, row2Y, preBtnW, row2H, self.panel, { 0.20, 0.14, 0.32, 0.94 }, { 0.76, 0.44, 0.98, 0.96 })
	Theme.CreateShadowLabel("随机混搭", 0, 0, preBtnW, row2H, rndBtn, LABEL_CENTER | LABEL_MIDDLE, 0.64, Theme.Colors.textPrimary, true)
	local rndHit = CreatePanel(0, 0, preBtnW, row2H, rndBtn)
	rndHit:SetColor(0, 0, 0, 0)
	rndHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEDOWN, rndHit, function(ev)
		if ev.data == MOUSE_LEFT and self.onRandomize then
			self.onRandomize()
			return false
		end
		return true
	end)

	-- 第 3 排：操作指引文字
	local hintY = row2Y + row2H + S(4)
	Theme.CreateShadowLabel("中央拖拽旋转视角 | 滚轮缩放特写 | 1~6 切换动作 | R 重置视角 | H 显隐 UI", padX, hintY, innerW, S(18), self.panel, LABEL_CENTER | LABEL_MIDDLE, 0.62, Theme.Colors.textSecondary, false)

	return self
end

--- 同步当前激活的动画按钮高亮
---@param animId string
function AvatarPreviewBar:Sync(animId)
	for id, ab in pairs(self.animButtons) do
		if id == animId then
			ab.panel:SetColor(0.16, 0.26, 0.42, 0.96, WIDGETCOLOR_BACKGROUND)
			ab.panel:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
			ab.label:SetColor(Theme.Colors.textGold)
		else
			ab.panel:SetColor(Theme.Colors.panelBgDeep[1], Theme.Colors.panelBgDeep[2], Theme.Colors.panelBgDeep[3], 0.90, WIDGETCOLOR_BACKGROUND)
			ab.panel:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.85, WIDGETCOLOR_BORDER)
			ab.label:SetColor(Theme.Colors.textSecondary)
		end
	end
end

--- 设置显隐
---@param hide boolean
function AvatarPreviewBar:SetHidden(hide)
	self.panel:SetHidden(hide)
end

return AvatarPreviewBar

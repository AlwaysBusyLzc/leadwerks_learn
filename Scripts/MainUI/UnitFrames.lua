--- MMORPG 左上玩家框、左侧小队框与顶部目标状态框组件
local Theme = import("Theme.lua")

local UnitFrames = {}
UnitFrames.__index = UnitFrames

--- 创建玩家、目标与小队全部单位框架
---@param opts table { root, fbW, fbH, scale, assets, targets, party, onSwitchTarget }
---@return table
function UnitFrames.Create(opts)
	local self = setmetatable({}, UnitFrames)
	self.root = opts.root
	self.scale = opts.scale
	self.assets = opts.assets
	self.onSwitchTarget = opts.onSwitchTarget

	local S = function(v) return Theme.S(v, self.scale) end
	local margin = S(16)

	-- =========================================================================
	-- 1. 左上角：玩家状态框（头像 + 等级 + HP / MP / 护盾条 + 动态 Buff 栏）
	-- =========================================================================
	local pfW, pfH = S(322), S(96)
	self.playerBox = Theme.CreateStyledPanel(margin, margin, pfW, pfH, self.root, Theme.Colors.panelBg, Theme.Colors.goldBorder)

	local avaSz = S(66)
	local avaFrame = Theme.CreateStyledPanel(S(10), S(10), avaSz, avaSz, self.playerBox, Theme.Colors.panelBgDeep, Theme.Colors.goldBright)
	local avaImg = CreatePanel(2, 2, avaSz - 4, avaSz - 4, avaFrame)
	avaImg:SetColor(1, 1, 1, 1)
	local pTex = self.assets.Get("Materials/UI/Icons/portrait_player.dds")
	if pTex then avaImg:SetTexture(pTex, PIXMAP_STRETCH) end

	-- 战斗状态呼吸点（头像右上角）
	self.combatDot = Theme.CreateStyledPanel(avaSz - S(13), S(3), S(10), S(10), avaFrame, Theme.Colors.okGreen, Theme.Colors.panelBgDeep)

	-- 等级徽章（头像左下角）
	local lvBadge = Theme.CreateStyledPanel(S(6), S(60), S(36), S(20), self.playerBox, Theme.Colors.badgeBg, Theme.Colors.goldBright)
	self.playerLevelText = Theme.CreateShadowLabel("Lv.60", 0, 0, S(36), S(20), lvBadge, LABEL_CENTER | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)

	-- 玩家名与职业称号
	local barX = S(86)
	local barW = pfW - barX - S(12)
	self.playerNameText = Theme.CreateShadowLabel("凌霄 · 星穹秘法师", barX, S(8), barW, S(20), self.playerBox, LABEL_LEFT | LABEL_MIDDLE, 0.92, Theme.Colors.textPrimary, true)
	self.playerStateText = Theme.CreateShadowLabel("演武备战", barX, S(8), barW, S(20), self.playerBox, LABEL_RIGHT | LABEL_MIDDLE, 0.74, Theme.Colors.okGreen, true)

	-- 生命值与法力值条
	self.playerHpBar = Theme.CreateResourceBar(barX, S(31), barW, S(21), self.playerBox, Theme.Colors.hpFill, Theme.Colors.hpLag, Theme.Colors.steelBorder, 0.76)
	self.playerMpBar = Theme.CreateResourceBar(barX, S(55), barW, S(16), self.playerBox, Theme.Colors.mpFill, nil, Theme.Colors.steelBorder, 0.68)

	-- 护盾条（激活圣辉壁垒时显示）
	self.playerShieldBar = Theme.CreateResourceBar(barX, S(75), barW, S(12), self.playerBox, Theme.Colors.shieldFill, nil, Theme.Colors.goldBorder, 0.60)
	self.playerShieldBar.track:SetHidden(true)

	-- 玩家 Buff 状态栏（位于玩家框下方）
	self.buffSlots = {}
	local buffY = margin + pfH + S(6)
	local buffW, buffH = S(68), S(24)
	for i = 1, 4 do
		local bx = margin + (i - 1) * (buffW + S(6))
		local bp = Theme.CreateStyledPanel(bx, buffY, buffW, buffH, self.root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
		local dot = CreatePanel(S(4), S(6), S(10), S(12), bp)
		dot:SetColor(0.95, 0.8, 0.3, 1.0)
		local lbl = Theme.CreateShadowLabel("", S(17), 0, buffW - S(20), buffH, bp, LABEL_LEFT | LABEL_MIDDLE, 0.68, Theme.Colors.textPrimary, true)
		bp:SetHidden(true)
		table.insert(self.buffSlots, { panel = bp, dot = dot, label = lbl })
	end

	-- =========================================================================
	-- 2. 左侧中部：三人小队状态框架
	-- =========================================================================
	local partyX = margin
	local partyStartY = margin + pfH + S(44)
	local memW, memH = S(214), S(46)
	local partyHeader = Theme.CreateStyledPanel(partyX, partyStartY, memW, S(22), self.root, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
	Theme.CreateShadowLabel("小队成员 (4/4)", S(8), 0, memW - S(16), S(22), partyHeader, LABEL_LEFT | LABEL_MIDDLE, 0.74, Theme.Colors.textGold, true)

	self.partyWidgets = {}
	for i, mem in ipairs(opts.party) do
		local my = partyStartY + S(25) + (i - 1) * (memH + S(6))
		local card = Theme.CreateStyledPanel(partyX, my, memW, memH, self.root, Theme.Colors.panelBg, Theme.Colors.steelBorder)
		local pAvaSz = S(34)
		local pAva = Theme.CreateStyledPanel(S(6), S(6), pAvaSz, pAvaSz, card, Theme.Colors.panelBgDeep, mem.roleColor)
		local pImg = CreatePanel(1, 1, pAvaSz - 2, pAvaSz - 2, pAva)
		pImg:SetColor(1, 1, 1, 1)
		local mTex = self.assets.Get(mem.portrait)
		if mTex then pImg:SetTexture(mTex, PIXMAP_STRETCH) end

		local infoX = S(46)
		local infoW = memW - infoX - S(8)
		Theme.CreateShadowLabel(mem.name, infoX, S(4), infoW, S(16), card, LABEL_LEFT | LABEL_MIDDLE, 0.72, mem.roleColor, true)
		Theme.CreateShadowLabel(mem.role, infoX, S(4), infoW, S(16), card, LABEL_RIGHT | LABEL_MIDDLE, 0.66, Theme.Colors.textSecondary, false)
		local hpBar = Theme.CreateResourceBar(infoX, S(23), infoW, S(15), card, Theme.Colors.hpHeal, Theme.Colors.hpLag, Theme.Colors.steelBorder, 0.62)

		table.insert(self.partyWidgets, { card = card, hpBar = hpBar })
	end

	-- =========================================================================
	-- 3. 顶部中央：目标状态框（支持点击切换按钮 / Tab 切换目标）
	-- =========================================================================
	local tgtW, tgtH = S(356), S(86)
	local tgtX = math.floor((opts.fbW - tgtW) * 0.5)
	local tgtY = margin
	self.targetBox = Theme.CreateStyledPanel(tgtX, tgtY, tgtW, tgtH, self.root, Theme.Colors.panelBg, Theme.Colors.goldBorder)

	local tAvaSz = S(60)
	local tAvaFrame = Theme.CreateStyledPanel(tgtW - tAvaSz - S(10), S(12), tAvaSz, tAvaSz, self.targetBox, Theme.Colors.panelBgDeep, Theme.Colors.warnRed)
	self.targetAvaFrame = tAvaFrame
	self.targetAvaImg = CreatePanel(2, 2, tAvaSz - 4, tAvaSz - 4, tAvaFrame)
	self.targetAvaImg:SetColor(1, 1, 1, 1)

	local tLvBadge = Theme.CreateStyledPanel(tgtW - S(42), S(58), S(36), S(20), self.targetBox, Theme.Colors.badgeBg, Theme.Colors.goldBright)
	self.targetLevelText = Theme.CreateShadowLabel("Lv.62", 0, 0, S(36), S(20), tLvBadge, LABEL_CENTER | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)

	local tInfoW = tgtW - tAvaSz - S(28)
	self.targetNameText = Theme.CreateShadowLabel("", S(12), S(9), tInfoW, S(20), self.targetBox, LABEL_LEFT | LABEL_MIDDLE, 0.90, Theme.Colors.textPrimary, true)
	self.targetTitleText = Theme.CreateShadowLabel("", S(12), S(9), tInfoW, S(20), self.targetBox, LABEL_RIGHT | LABEL_MIDDLE, 0.70, Theme.Colors.textGold, true)
	self.targetHpBar = Theme.CreateResourceBar(S(12), S(33), tInfoW, S(22), self.targetBox, Theme.Colors.hpFill, Theme.Colors.hpLag, Theme.Colors.steelBorder, 0.76)

	-- 切换目标微按钮（底部右侧）
	local swW, swH = S(86), S(20)
	self.switchBtn = Theme.CreateStyledPanel(S(12), S(60), swW, swH, self.targetBox, Theme.Colors.panelBgLight, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("Tab 切换目标", 0, 0, swW, swH, self.switchBtn, LABEL_CENTER | LABEL_MIDDLE, 0.66, Theme.Colors.textGold, true)
	local swHit = CreatePanel(0, 0, swW, swH, self.switchBtn)
	swHit:SetColor(0, 0, 0, 0)
	swHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEENTER, swHit, function()
		self.switchBtn:SetColor(0.18, 0.24, 0.34, 0.95, WIDGETCOLOR_BACKGROUND)
		return false
	end)
	ListenEvent(EVENT_MOUSELEAVE, swHit, function()
		self.switchBtn:SetColor(Theme.Colors.panelBgLight[1], Theme.Colors.panelBgLight[2], Theme.Colors.panelBgLight[3], Theme.Colors.panelBgLight[4], WIDGETCOLOR_BACKGROUND)
		return false
	end)
	ListenEvent(EVENT_MOUSEDOWN, swHit, function(ev)
		if ev.data == MOUSE_LEFT and self.onSwitchTarget then
			self.onSwitchTarget()
			return false
		end
		return true
	end)

	-- 目标 Debuff 徽标槽（紧贴切换按钮右侧）
	self.debuffSlots = {}
	local debStartX = S(104)
	local debW = S(56)
	for i = 1, 3 do
		local dx = debStartX + (i - 1) * (debW + S(4))
		local dp = Theme.CreateStyledPanel(dx, S(60), debW, S(20), self.targetBox, Theme.Colors.panelBgDeep, Theme.Colors.warnRed)
		local dlbl = Theme.CreateShadowLabel("", S(2), 0, debW - S(4), S(20), dp, LABEL_CENTER | LABEL_MIDDLE, 0.62, Theme.Colors.textPrimary, true)
		dp:SetHidden(true)
		table.insert(self.debuffSlots, { panel = dp, label = dlbl })
	end

	return self
end

--- 同步刷新玩家、小队、目标与增益/减益状态
---@param state table
function UnitFrames:Sync(state)
	-- 玩家状态
	local hpStr = string.format("%s / %s  (%.0f%%)", Theme.FormatInt(state.hp), Theme.FormatInt(state.maxHp), state.hp / state.maxHp * 100)
	local mpStr = string.format("%s / %s", Theme.FormatInt(state.mp), Theme.FormatInt(state.maxMp))
	self.playerHpBar:SetRatio(state.hp / state.maxHp, state.hpLag / state.maxHp, hpStr)
	self.playerMpBar:SetRatio(state.mp / state.maxMp, nil, mpStr)

	if state.shield > 1 then
		self.playerShieldBar.track:SetHidden(false)
		self.playerShieldBar:SetRatio(state.shield / state.maxShield, nil, "护盾 " .. Theme.FormatInt(state.shield))
	else
		self.playerShieldBar.track:SetHidden(true)
	end

	if state.equippedWeapon then
		self.playerNameText:SetText("凌霄 · " .. state.equippedWeapon.name)
	end

	if state.inCombat then
		self.combatDot:SetColor(Theme.Colors.warnRed[1], Theme.Colors.warnRed[2], Theme.Colors.warnRed[3], 1.0)
		self.playerStateText:SetText("战斗中")
		self.playerStateText:SetColor(Theme.Colors.warnRed)
	else
		self.combatDot:SetColor(Theme.Colors.okGreen[1], Theme.Colors.okGreen[2], Theme.Colors.okGreen[3], 1.0)
		self.playerStateText:SetText("演武备战")
		self.playerStateText:SetColor(Theme.Colors.okGreen)
	end

	-- 玩家 Buff
	for i, slot in ipairs(self.buffSlots) do
		local b = state.buffs[i]
		if b then
			slot.panel:SetHidden(false)
			slot.dot:SetColor(b.color[1], b.color[2], b.color[3], 1.0)
			slot.panel:SetColor(b.color[1], b.color[2], b.color[3], 0.95, WIDGETCOLOR_BORDER)
			slot.label:SetText(string.format("%s %.0fs", string.sub(b.name, 1, 6), math.ceil(b.remain)))
		else
			slot.panel:SetHidden(true)
		end
	end

	-- 小队成员 HP
	for i, mem in ipairs(state.party) do
		local w = self.partyWidgets[i]
		if w then
			w.hpBar:SetRatio(mem.hp / mem.maxHp, (mem.hpLag or mem.hp) / mem.maxHp, string.format("%.0f%%", mem.hp / mem.maxHp * 100))
		end
	end

	-- 目标框
	local tgt = state.targets[state.targetIndex]
	if tgt then
		local tTex = self.assets.Get(tgt.portrait)
		if tTex then self.targetAvaImg:SetTexture(tTex, PIXMAP_STRETCH) end
		self.targetLevelText:SetText("Lv." .. tostring(tgt.level))
		self.targetNameText:SetText(tgt.name)
		self.targetTitleText:SetText("[" .. tgt.title .. "]")
		local bc = tgt.isHostile and Theme.Colors.warnRed or Theme.Colors.okGreen
		self.targetAvaFrame:SetColor(bc[1], bc[2], bc[3], 1.0, WIDGETCOLOR_BORDER)
		self.targetHpBar:SetFillColor(tgt.isHostile and Theme.Colors.hpFill or Theme.Colors.hpHeal)
		local tStr = string.format("%s / %s  (%.0f%%)", Theme.FormatInt(tgt.hp), Theme.FormatInt(tgt.maxHp), tgt.hp / tgt.maxHp * 100)
		self.targetHpBar:SetRatio(tgt.hp / tgt.maxHp, (tgt.hpLag or tgt.hp) / tgt.maxHp, tStr)

		for i, slot in ipairs(self.debuffSlots) do
			local d = state.targetDebuffs[i]
			if d then
				slot.panel:SetHidden(false)
				slot.panel:SetColor(d.color[1], d.color[2], d.color[3], 0.95, WIDGETCOLOR_BORDER)
				slot.label:SetText(string.format("%s %.0fs", string.sub(d.name, 1, 6), math.ceil(d.remain)))
			else
				slot.panel:SetHidden(true)
			end
		end
	end
end

--- 设置显隐（支持 H 键纯净观景截图切换）
---@param hide boolean
function UnitFrames:SetHidden(hide)
	self.playerBox:SetHidden(hide)
	self.targetBox:SetHidden(hide)
	for _, s in ipairs(self.buffSlots) do
		if hide then s.panel:SetHidden(true) end
	end
	for _, w in ipairs(self.partyWidgets) do
		w.card:SetHidden(hide)
	end
end

return UnitFrames

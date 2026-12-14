--- MMORPG 底部核心技能坞（主/副动作条 + 施法读条 + 星能充能 + 经验条 + Tooltip + 战斗日志 + 弹窗）
local Theme = import("Theme.lua")
local CooldownSlot = import("CooldownSlot.lua")

local BottomPanels = {}
BottomPanels.__index = BottomPanels

--- 创建底部动作条、施法条、经验条、Tooltip 与左下日志
---@param opts table { root, fbW, fbH, scale, assets, primarySkills, utilitySkills, onActivateSkill, onCloseModal }
---@return table
function BottomPanels.Create(opts)
	local self = setmetatable({}, BottomPanels)
	self.root = opts.root
	self.scale = opts.scale
	self.fbW = opts.fbW
	self.fbH = opts.fbH
	self.assets = opts.assets
	self.onActivateSkill = opts.onActivateSkill
	self.activeTab = "all"
	self.logEntries = {}
	self.toastTimer = 0.0
	self.hoveredSlot = nil
	self.modalMode = nil

	local S = function(v) return Theme.S(v, self.scale) end
	local margin = S(16)

	-- =========================================================================
	-- 1. 底部居中技能主坞（8 格主技能 + 上方 4 格辅助栏 + 5 颗星能珠 + 最底端经验条）
	-- =========================================================================
	local slotSz = S(62)
	local slotGap = S(7)
	local nPrim = #opts.primarySkills
	local primRowW = nPrim * slotSz + (nPrim - 1) * slotGap

	local utilSz = S(44)
	local utilGap = S(6)
	local nUtil = #opts.utilitySkills
	local utilRowW = nUtil * utilSz + (nUtil - 1) * utilGap

	local padX = S(14)
	local dockW = primRowW + padX * 2
	local expH = S(14)
	local topBandH = utilSz + S(8)
	local dockH = S(10) + topBandH + S(6) + slotSz + S(10) + expH + S(8)
	local dockX = math.floor((opts.fbW - dockW) * 0.5)
	local dockY = opts.fbH - dockH - S(12)

	self.dockX = dockX
	self.dockY = dockY
	self.dockW = dockW
	self.dockH = dockH

	self.dockPanel = Theme.CreateStyledPanel(dockX, dockY, dockW, dockH, self.root, Theme.Colors.dockBg, Theme.Colors.goldBorder)

	-- 顶部横排：左侧 4 格副辅助技能 + 右侧 5 颗星能充能晶球与状态提示
	local utilY = S(8)
	self.utilitySlots = {}
	self.slotByKey = {}
	self.allSlots = {}

	local function onSlotHover(slot, enter)
		if enter then
			self.hoveredSlot = slot
			self:ShowTooltip(slot)
		elseif self.hoveredSlot == slot then
			self.hoveredSlot = nil
			self.tooltipPanel:SetHidden(true)
		end
	end

	for i, sk in ipairs(opts.utilitySkills) do
		local sx = padX + (i - 1) * (utilSz + utilGap)
		local slot = CooldownSlot.Create({
			x = sx,
			y = utilY,
			size = utilSz,
			skill = sk,
			parent = self.dockPanel,
			assets = self.assets,
			scale = self.scale,
			isUltimate = false,
			onActivate = self.onActivateSkill,
			onHover = onSlotHover,
		})
		table.insert(self.utilitySlots, slot)
		table.insert(self.allSlots, slot)
		self.slotByKey[sk.keyCode] = slot
	end

	-- 右侧星能充能条（与副动作条对称平衡）
	local chargeBoxX = padX + utilRowW + S(16)
	local chargeBoxW = primRowW - utilRowW - S(16)
	self.chargeBox = Theme.CreateStyledPanel(chargeBoxX, utilY + S(4), chargeBoxW, utilSz - S(8), self.dockPanel, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
	self.chargeTitle = Theme.CreateShadowLabel("奥术星能", S(10), 0, S(78), utilSz - S(8), self.chargeBox, LABEL_LEFT | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)

	self.chargeOrbs = {}
	local orbSz = S(18)
	local orbGap = S(8)
	local orbStartX = chargeBoxW - (5 * orbSz + 4 * orbGap) - S(12)
	local orbY = math.floor((utilSz - S(8) - orbSz) * 0.5)
	for i = 1, 5 do
		local ox = orbStartX + (i - 1) * (orbSz + orbGap)
		local orb = Theme.CreateStyledPanel(ox, orbY, orbSz, orbSz, self.chargeBox, Theme.Colors.barTrack, Theme.Colors.steelBorder)
		table.insert(self.chargeOrbs, orb)
	end

	-- 核心主技能栏（1~6, R, F）
	local primY = utilY + utilSz + S(8)
	self.primarySlots = {}
	for i, sk in ipairs(opts.primarySkills) do
		local sx = padX + (i - 1) * (slotSz + slotGap)
		local slot = CooldownSlot.Create({
			x = sx,
			y = primY,
			size = slotSz,
			skill = sk,
			parent = self.dockPanel,
			assets = self.assets,
			scale = self.scale,
			isUltimate = sk.isUltimate,
			onActivate = self.onActivateSkill,
			onHover = onSlotHover,
		})
		table.insert(self.primarySlots, slot)
		table.insert(self.allSlots, slot)
		self.slotByKey[sk.keyCode] = slot
	end

	-- 底部横贯经验条 + 10 分格刻度线
	local expY = primY + slotSz + S(9)
	self.expBar = Theme.CreateResourceBar(padX, expY, primRowW, expH, self.dockPanel, Theme.Colors.expFill, nil, Theme.Colors.goldBorder, 0.62)
	for seg = 1, 9 do
		local lx = math.floor(primRowW * (seg / 10.0))
		local tick = CreatePanel(lx, 1, 1, expH - 2, self.expBar.track)
		tick:SetColor(0.05, 0.06, 0.10, 0.75)
	end

	-- =========================================================================
	-- 2. 施法读条（居中悬于技能坞上方）
	-- =========================================================================
	local castW, castH = S(320), S(26)
	local castX = math.floor((opts.fbW - castW) * 0.5)
	local castY = dockY - castH - S(12)
	self.castBar = Theme.CreateResourceBar(castX, castY, castW, castH, self.root, Theme.Colors.castFill, nil, Theme.Colors.goldBright, 0.78)
	self.castBar.track:SetHidden(true)

	-- =========================================================================
	-- 3. 浮动战斗反馈 Toast（施法条上方）
	-- =========================================================================
	local toastW, toastH = S(420), S(28)
	local toastX = math.floor((opts.fbW - toastW) * 0.5)
	local toastY = castY - toastH - S(10)
	self.toastPanel = Theme.CreateStyledPanel(toastX, toastY, toastW, toastH, self.root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	self.toastLabel = Theme.CreateShadowLabel("", S(8), 0, toastW - S(16), toastH, self.toastPanel, LABEL_CENTER | LABEL_MIDDLE, 0.82, Theme.Colors.textGold, true)
	self.toastPanel:SetHidden(true)

	-- =========================================================================
	-- 4. 技能详情悬浮 Tooltip（随鼠标悬停显示在技能坞右上方）
	-- =========================================================================
	local tipW, tipH = S(296), S(156)
	local tipX = math.min(opts.fbW - tipW - margin, dockX + dockW - tipW)
	local tipY = dockY - tipH - S(10)
	self.tooltipPanel = Theme.CreateStyledPanel(tipX, tipY, tipW, tipH, self.root, Theme.Colors.panelBgDeep, Theme.Colors.goldBright)
	self.tipTitle = Theme.CreateShadowLabel("", S(12), S(10), tipW - S(24), S(22), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.94, Theme.Colors.textGold, true)
	self.tipKey = Theme.CreateShadowLabel("", S(12), S(10), tipW - S(24), S(22), self.tooltipPanel, LABEL_RIGHT | LABEL_MIDDLE, 0.78, Theme.Colors.cyanHighlight, true)
	self.tipMeta = Theme.CreateShadowLabel("", S(12), S(34), tipW - S(24), S(18), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.72, Theme.Colors.arcaneBlue, false)
	self.tipCost = Theme.CreateShadowLabel("", S(12), S(54), tipW - S(24), S(18), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.72, Theme.Colors.textSecondary, true)
	self.tipDesc = Theme.CreateShadowLabel("", S(12), S(78), tipW - S(24), S(48), self.tooltipPanel, LABEL_LEFT | LABEL_TOP, 0.70, Theme.Colors.textPrimary, false)
	self.tipStatus = Theme.CreateShadowLabel("", S(12), tipH - S(26), tipW - S(24), S(18), self.tooltipPanel, LABEL_LEFT | LABEL_MIDDLE, 0.72, Theme.Colors.okGreen, true)
	self.tooltipPanel:SetHidden(true)

	-- =========================================================================
	-- 5. 左下角：多标签战斗与系统日志面板
	-- =========================================================================
	local chatW = math.max(S(260), math.min(S(350), dockX - margin - S(14)))
	local chatH = S(176)
	local chatX = margin
	local chatY = opts.fbH - chatH - S(12)
	self.chatBox = Theme.CreateStyledPanel(chatX, chatY, chatW, chatH, self.root, Theme.Colors.panelBg, Theme.Colors.steelBorder)

	local tabDefs = {
		{ id = "all",    text = "综合" },
		{ id = "combat", text = "战斗" },
		{ id = "system", text = "系统" },
	}
	self.tabBtns = {}
	local tW = S(58)
	local tH = S(22)
	for i, td in ipairs(tabDefs) do
		local tx = S(6) + (i - 1) * (tW + S(4))
		local tb = Theme.CreateStyledPanel(tx, S(6), tW, tH, self.chatBox, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
		local tl = Theme.CreateShadowLabel(td.text, 0, 0, tW, tH, tb, LABEL_CENTER | LABEL_MIDDLE, 0.68, Theme.Colors.textSecondary, true)
		local thit = CreatePanel(0, 0, tW, tH, tb)
		thit:SetColor(0, 0, 0, 0)
		thit:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEDOWN, thit, function(ev)
			if ev.data == MOUSE_LEFT then
				self.activeTab = td.id
				self:RefreshLogView()
				return false
			end
			return true
		end)
		self.tabBtns[td.id] = { panel = tb, label = tl }
	end

	self.logLines = {}
	for i = 1, 7 do
		local ly = S(32) + (i - 1) * S(19)
		local ll = Theme.CreateShadowLabel("", S(8), ly, chatW - S(16), S(18), self.chatBox, LABEL_LEFT | LABEL_MIDDLE, 0.68, Theme.Colors.textSecondary, false)
		table.insert(self.logLines, ll)
	end

	-- =========================================================================
	-- 6. 角色/技能信息弹窗面板（点击右上角微按钮打开）
	-- =========================================================================
	local modW, modH = S(360), S(246)
	self.modalPanel = Theme.CreateStyledPanel(margin, S(142), modW, modH, self.root, Theme.Colors.panelBgDeep, Theme.Colors.goldBright)
	self.modalTitle = Theme.CreateShadowLabel("角色属性面板", S(14), S(10), modW - S(64), S(24), self.modalPanel, LABEL_LEFT | LABEL_MIDDLE, 0.92, Theme.Colors.textGold, true)
	local closeBtn = Theme.CreateStyledPanel(modW - S(34), S(10), S(24), S(24), self.modalPanel, Theme.Colors.panelBg, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("X", 0, 0, S(24), S(24), closeBtn, LABEL_CENTER | LABEL_MIDDLE, 0.74, Theme.Colors.textPrimary, true)
	local closeHit = CreatePanel(0, 0, S(24), S(24), closeBtn)
	closeHit:SetColor(0, 0, 0, 0)
	closeHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEDOWN, closeHit, function(ev)
		if ev.data == MOUSE_LEFT then
			self.modalPanel:SetHidden(true)
			self.modalMode = nil
			return false
		end
		return true
	end)
	self.modalRows = {}
	for i = 1, 7 do
		local ry = S(44) + (i - 1) * S(26)
		local rl = Theme.CreateShadowLabel("", S(16), ry, modW - S(32), S(22), self.modalPanel, LABEL_LEFT | LABEL_MIDDLE, 0.74, Theme.Colors.textPrimary, false)
		table.insert(self.modalRows, rl)
	end
	self.modalPanel:SetHidden(true)

	self:RefreshLogView()
	return self
end

--- 追加一条日志并刷新可见列表
---@param channel string "combat" | "system"
---@param text string
---@param color table|nil
function BottomPanels:AddLog(channel, text, color)
	table.insert(self.logEntries, {
		channel = channel,
		text = text,
		color = color or Theme.Colors.textSecondary,
	})
	if #self.logEntries > 40 then
		table.remove(self.logEntries, 1)
	end
	self:RefreshLogView()
end

--- 刷新日志标签高亮与当前频道最近 7 条消息
function BottomPanels:RefreshLogView()
	for id, t in pairs(self.tabBtns) do
		if id == self.activeTab then
			t.panel:SetColor(0.16, 0.22, 0.34, 0.95, WIDGETCOLOR_BACKGROUND)
			t.panel:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
			t.label:SetColor(Theme.Colors.textGold)
		else
			t.panel:SetColor(Theme.Colors.panelBgDeep[1], Theme.Colors.panelBgDeep[2], Theme.Colors.panelBgDeep[3], 0.90, WIDGETCOLOR_BACKGROUND)
			t.panel:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.90, WIDGETCOLOR_BORDER)
			t.label:SetColor(Theme.Colors.textSecondary)
		end
	end

	local filtered = {}
	for _, entry in ipairs(self.logEntries) do
		if self.activeTab == "all" or entry.channel == self.activeTab then
			table.insert(filtered, entry)
		end
	end
	local count = #filtered
	local lineCount = #self.logLines
	local startIdx = math.max(1, count - lineCount + 1)
	for i = 1, lineCount do
		local entry = filtered[startIdx + i - 1]
		if entry then
			self.logLines[i]:SetText(entry.text)
			self.logLines[i]:SetColor(entry.color)
		else
			self.logLines[i]:SetText("")
		end
	end
end

--- 展示屏幕中央短暂提示横幅
---@param text string
---@param color table|nil
---@param duration number|nil
function BottomPanels:ShowToast(text, color, duration)
	self.toastPanel:SetHidden(false)
	self.toastLabel:SetText(text)
	self.toastLabel:SetColor(color or Theme.Colors.textGold)
	self.toastPanel:SetColor((color or Theme.Colors.goldBorder)[1], (color or Theme.Colors.goldBorder)[2], (color or Theme.Colors.goldBorder)[3], 0.95, WIDGETCOLOR_BORDER)
	self.toastTimer = duration or 1.6
end

--- 刷新悬停 Tooltip 内容
---@param slot table
function BottomPanels:ShowTooltip(slot)
	local sk = slot.skill
	self.tooltipPanel:SetHidden(false)
	self.tipTitle:SetText(sk.name)
	self.tipKey:SetText("[" .. sk.keyLabel .. "]")
	self.tipMeta:SetText(sk.category)
	local costStr = (sk.manaCost > 0) and string.format("法力消耗: %d   冷却时间: %.1fs", sk.manaCost, sk.cooldown) or string.format("无消耗   冷却时间: %.1fs", sk.cooldown)
	self.tipCost:SetText(costStr)
	self.tipDesc:SetText(sk.desc)
	self:UpdateTooltipStatus(slot)
end

--- 实时刷新 Tooltip 中的剩余冷却数字
---@param slot table
function BottomPanels:UpdateTooltipStatus(slot)
	if slot.cooldownRemain > 0.05 then
		self.tipStatus:SetText(string.format("冷却倒计时: %.1f 秒", slot.cooldownRemain))
		self.tipStatus:SetColor(Theme.Colors.warnRed)
	elseif slot.insufficientMana then
		self.tipStatus:SetText("法力值不足，无法施放")
		self.tipStatus:SetColor(Theme.Colors.arcaneBlue)
	else
		self.tipStatus:SetText("状态: 就绪（点击或按 [" .. slot.skill.keyLabel .. "] 释放）")
		self.tipStatus:SetColor(Theme.Colors.okGreen)
	end
end

--- 切换打开或关闭角色属性/技能说明弹窗
---@param mode string "char" | "skill"
---@param state table
function BottomPanels:ToggleModal(mode, state)
	if not self.modalPanel:GetHidden() and self.modalMode == mode then
		self.modalPanel:SetHidden(true)
		self.modalMode = nil
		return
	end
	self.modalMode = mode
	self.modalPanel:SetHidden(false)
	local rows
	if mode == "char" then
		self.modalTitle:SetText("角色面板 · 星穹秘法师")
		rows = {
			string.format("等级: Lv.%d   经验进度: %.1f%%", state.level, state.expPct),
			string.format("生命上限: %s   法力上限: %s", Theme.FormatInt(state.maxHp), Theme.FormatInt(state.maxMp)),
			"法术强度: 2,460   暴击几率: 28.5%",
			"冷却缩减: 12%    移动速度: 6.5 m/s",
			string.format("当前奥术星能: %d / 5 层", state.charges),
			string.format("累计演武施法: %d 次", state.castCount),
			"提示: 按 [5] 圣辉壁垒可全队回血并获护盾",
		}
	else
		self.modalTitle:SetText("技能机制与快捷键说明")
		rows = {
			"主技能条 [1~6, R, F]: 顺时针时钟冷却特效",
			"冷却扫掠: 12点方向顺时针旋转+流光指针",
			"就绪闪光: 冷却归零触发金环爆发脉冲",
			"公共冷却: 每次施法触发 0.65s 全栏位扫掠",
			"[C] 疾风祝福: 期间所有冷却流逝加速 50%",
			"[V] 时光沙漏: 一键清零全部技能冷却与回蓝",
			"[Tab] 切换演武目标 / [H] 隐藏或显示 HUD",
		}
	end
	for i, rl in ipairs(self.modalRows) do
		rl:SetText(rows[i] or "")
	end
end

--- 同步全底部元素（技能槽冷却、施法条、星能珠、经验条、Toast、Tooltip）
---@param dt number
---@param state table
function BottomPanels:Update(dt, state)
	local cdMult = state.cdSpeedMult or 1.0
	for _, slot in ipairs(self.allSlots) do
		slot:SetInsufficientMana(state.mp < (slot.skill.manaCost or 0))
		slot.isCastingThis = (state.castingSkill == slot.skill)
		slot:Update(dt, cdMult)
	end

	-- 刷新星能充能珠
	for i, orb in ipairs(self.chargeOrbs) do
		if i <= state.charges then
			orb:SetColor(0.28, 0.82, 1.0, 1.0, WIDGETCOLOR_BACKGROUND)
			orb:SetColor(0.95, 0.98, 1.0, 1.0, WIDGETCOLOR_BORDER)
		else
			orb:SetColor(Theme.Colors.barTrack[1], Theme.Colors.barTrack[2], Theme.Colors.barTrack[3], 0.94, WIDGETCOLOR_BACKGROUND)
			orb:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], 0.90, WIDGETCOLOR_BORDER)
		end
	end

	-- 刷新施法读条
	if state.castingSkill then
		self.castBar.track:SetHidden(false)
		local p = Clamp(state.castElapsed / state.castTotal, 0.0, 1.0)
		local txt = string.format("%s  %.1fs / %.1fs", state.castingSkill.name, state.castElapsed, state.castTotal)
		self.castBar:SetRatio(p, nil, txt)
	else
		self.castBar.track:SetHidden(true)
	end

	-- 刷新经验条
	self.expBar:SetRatio(state.expPct / 100.0, nil, string.format("Lv.%d   EXP %.1f%%", state.level, state.expPct))

	-- 刷新 Toast 自动消隐
	if self.toastTimer > 0 then
		self.toastTimer = self.toastTimer - dt
		if self.toastTimer <= 0 then
			self.toastPanel:SetHidden(true)
		end
	end

	-- 实时更新悬停 Tooltip 中的倒计时
	if self.hoveredSlot and not self.tooltipPanel:GetHidden() then
		self:UpdateTooltipStatus(self.hoveredSlot)
	end
end

--- 设置显隐
---@param hide boolean
function BottomPanels:SetHidden(hide)
	self.dockPanel:SetHidden(hide)
	self.chatBox:SetHidden(hide)
	if hide then
		self.castBar.track:SetHidden(true)
		self.toastPanel:SetHidden(true)
		self.tooltipPanel:SetHidden(true)
		self.modalPanel:SetHidden(true)
	end
end

return BottomPanels

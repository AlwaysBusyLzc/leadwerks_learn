--- 英雄联盟风格技能槽位组件：
--- 支持顺时针 12 点钟径向冷却扫掠遮罩、动态倒计时大字、冷却完成金光爆闪、
--- 触发按压闪光、法力不足蓝灰锁定态、悬浮高亮与点击/快捷键双交互。
local Theme = import("Theme.lua")

local CooldownSlot = {}
CooldownSlot.__index = CooldownSlot

--- 创建单个技能槽位 UI 与状态机
---@param opts table { x, y, size, skill, parent, assets, scale, isUltimate, onActivate, onHover }
---@return table
function CooldownSlot.Create(opts)
	local self = setmetatable({}, CooldownSlot)
	self.skill = opts.skill
	self.assets = opts.assets
	self.scale = opts.scale or 1.0
	self.baseX = opts.x
	self.baseY = opts.y
	self.size = opts.size
	self.onActivate = opts.onActivate
	self.onHover = opts.onHover

	-- 冷却与动效状态
	self.cooldownRemain = 0.0
	self.cooldownTotal = opts.skill.cooldown or 1.0
	self.gcdRemain = 0.0
	self.gcdTotal = 0.65
	self.readyFlashTimer = 0.0
	self.readyFlashDuration = 0.36
	self.castFlashTimer = 0.0
	self.castFlashDuration = 0.16
	self.shakeTimer = 0.0
	self.hovered = false
	self.insufficientMana = false
	self.isCastingThis = false
	self.lastSweepIdx = -1
	self.lastReadyIdx = -1
	self.lastCastIdx = -1
	self.lastCdText = ""

	local S = function(v) return Theme.S(v, self.scale) end
	local borderCol = opts.isUltimate and Theme.Colors.goldBright or Theme.Colors.goldBorder

	-- 1) 槽位外框容器（带金属/鎏金边框）
	self.root = Theme.CreateStyledPanel(opts.x, opts.y, opts.size, opts.size, opts.parent, Theme.Colors.panelBgDeep, borderCol)
	self.defaultBorder = borderCol

	local pad = math.max(2, S(2))
	local innerSz = opts.size - pad * 2

	-- 2) 底层技能图标面板（负责在冷却/缺蓝时切换明暗色彩）
	self.iconPanel = CreatePanel(pad, pad, innerSz, innerSz, self.root)
	self.iconPanel:SetColor(1.0, 1.0, 1.0, 1.0)
	local iconTex = self.assets.Get(opts.skill.iconPath)
	if iconTex then
		self.iconPanel:SetTexture(iconTex, PIXMAP_STRETCH)
	end

	-- 3) 英雄联盟风格顺时针扇形扫掠遮罩层
	self.sweepPanel = CreatePanel(pad, pad, innerSz, innerSz, self.root)
	self.sweepPanel:SetColor(0, 0, 0, 0)
	self.sweepPanel:SetHidden(true)

	-- 4) 施法按下瞬间闪光层
	self.castFlashPanel = CreatePanel(pad, pad, innerSz, innerSz, self.root)
	self.castFlashPanel:SetColor(0, 0, 0, 0)
	self.castFlashPanel:SetHidden(true)

	-- 5) 冷却完成瞬间爆闪扩散光环层（LoL 转好"叮"闪光）
	self.readyFlashPanel = CreatePanel(pad, pad, innerSz, innerSz, self.root)
	self.readyFlashPanel:SetColor(0, 0, 0, 0)
	self.readyFlashPanel:SetHidden(true)

	-- 6) 居中冷却倒计时大字（带 1px 暗影底衬确保高对比清晰）
	local cdFontScale = (opts.size >= S(54)) and 1.28 or 1.02
	self.cdText = Theme.CreateShadowLabel("", pad, pad, innerSz, innerSz, self.root, LABEL_CENTER | LABEL_MIDDLE, cdFontScale, Theme.Colors.textPrimary, true)
	self.cdText:SetHidden(true)

	-- 7) 左上角快捷键角标（1~6 / R / F / Q / E / C / V）
	local keyW = math.max(S(18), math.floor(opts.size * 0.34))
	local keyH = math.max(S(15), math.floor(opts.size * 0.28))
	self.keyBadge = Theme.CreateStyledPanel(pad, pad, keyW, keyH, self.root, Theme.Colors.badgeBg, Theme.Colors.steelBorder)
	self.keyLabel = Theme.CreateShadowLabel(opts.skill.keyLabel, 0, 0, keyW, keyH, self.keyBadge, LABEL_CENTER | LABEL_MIDDLE, 0.78, Theme.Colors.textGold, true)

	-- 8) 右下角法力消耗标签（蓝量不足时变绯红警示）
	if (opts.skill.manaCost or 0) > 0 then
		local mpW = math.max(S(24), math.floor(opts.size * 0.48))
		local mpH = math.max(S(14), math.floor(opts.size * 0.26))
		self.manaLabel = Theme.CreateShadowLabel(
			tostring(opts.skill.manaCost),
			opts.size - mpW - pad - 1,
			opts.size - mpH - pad,
			mpW, mpH, self.root,
			LABEL_RIGHT | LABEL_MIDDLE, 0.74, Theme.Colors.arcaneBlue, true
		)
	end

	-- 9) 顶层透明交互热区（防止子文本/纹理截断鼠标悬停与点击事件）
	self.hitOverlay = CreatePanel(0, 0, opts.size, opts.size, self.root)
	self.hitOverlay:SetColor(0, 0, 0, 0)
	self.hitOverlay:SetCursor(CURSOR_HAND)

	ListenEvent(EVENT_MOUSEENTER, self.hitOverlay, function()
		self.hovered = true
		self:RefreshVisualState()
		if self.onHover then self.onHover(self, true) end
		return false
	end)

	ListenEvent(EVENT_MOUSELEAVE, self.hitOverlay, function()
		self.hovered = false
		self:RefreshVisualState()
		if self.onHover then self.onHover(self, false) end
		return false
	end)

	ListenEvent(EVENT_MOUSEDOWN, self.hitOverlay, function(ev)
		if ev.data == MOUSE_LEFT and self.onActivate then
			self.onActivate(self)
			return false
		end
		return true
	end)

	self:RefreshVisualState()
	return self
end

--- 开始完整冷却倒计时
---@param duration number|nil
function CooldownSlot:StartCooldown(duration)
	local cd = duration or self.skill.cooldown or 1.0
	if cd <= 0.05 then return end
	self.cooldownTotal = cd
	self.cooldownRemain = cd
	self.readyFlashTimer = 0.0
	self.lastSweepIdx = -1
	self:TriggerCastFlash()
	self:RefreshVisualState()
end

--- 触发全局公共冷却（仅当独立冷却短于 GCD 时显示）
---@param gcd number
function CooldownSlot:TriggerGCD(gcd)
	if self.cooldownRemain >= gcd then return end
	self.gcdTotal = gcd
	self.gcdRemain = gcd
	self.lastSweepIdx = -1
end

--- 立即归零冷却并触发就绪完成光环闪光
function CooldownSlot:ResetCooldown(playFlash)
	local hadCd = (self.cooldownRemain > 0.05)
	self.cooldownRemain = 0.0
	self.gcdRemain = 0.0
	self.lastSweepIdx = -1
	self.lastCdText = ""
	if playFlash and hadCd then
		self.readyFlashTimer = self.readyFlashDuration
		self.lastReadyIdx = -1
	end
	self:RefreshVisualState()
end

--- 播放按下瞬间的白色/金色高光脉冲
function CooldownSlot:TriggerCastFlash()
	self.castFlashTimer = self.castFlashDuration
	self.lastCastIdx = -1
end

--- 冷却中或缺蓝被按下时的红框轻微震动反馈
function CooldownSlot:TriggerRejectFeedback()
	self.shakeTimer = 0.22
end

--- 设置当前是否因法力不足而被锁定
---@param oom boolean
function CooldownSlot:SetInsufficientMana(oom)
	if self.insufficientMana ~= oom then
		self.insufficientMana = oom
		if self.manaLabel then
			self.manaLabel:SetColor(oom and Theme.Colors.warnRed or Theme.Colors.arcaneBlue)
		end
		self:RefreshVisualState()
	end
end

--- 刷新底层图标明暗与边框高亮
function CooldownSlot:RefreshVisualState()
	local activeCd = math.max(self.cooldownRemain, self.gcdRemain)
	if activeCd > 0.001 then
		-- 冷却中图标微微压暗去饱和，让亮色扇区与暗色扇区边界更分明
		self.iconPanel:SetColor(0.84, 0.88, 0.94, 1.0)
	elseif self.insufficientMana then
		-- 蓝量不足时图标呈现深蓝锁定色调
		self.iconPanel:SetColor(0.28, 0.42, 0.72, 1.0)
	elseif self.hovered then
		self.iconPanel:SetColor(1.0, 1.0, 1.0, 1.0)
	else
		self.iconPanel:SetColor(0.95, 0.96, 0.98, 1.0)
	end

	-- 边框随悬停、拒绝反馈、就绪闪光或读条状态动态变色
	local bc = self.defaultBorder
	if self.shakeTimer > 0 then
		bc = Theme.Colors.warnRed
	elseif self.readyFlashTimer > 0 then
		bc = Theme.Colors.goldBright
	elseif self.isCastingThis then
		bc = Theme.Colors.cyanHighlight
	elseif self.hovered then
		bc = Theme.Colors.cyanHighlight
	end
	self.root:SetColor(bc[1], bc[2], bc[3], bc[4], WIDGETCOLOR_BORDER)
end

--- 格式化英雄联盟风格倒计时文本（>=2s 取整，0.1~1.9s 显示一位小数）
---@param sec number
---@return string
local function FormatCooldownText(sec)
	if sec >= 1.95 then
		return tostring(math.ceil(sec - 0.05))
	else
		return string.format("%.1f", math.max(0.1, sec))
	end
end

--- 每帧推进冷却计时器、扇形扫掠序列、完成爆闪与抖动动画
---@param dt number
---@param cdSpeedMult number|nil 疾风急速倍率（默认 1.0）
function CooldownSlot:Update(dt, cdSpeedMult)
	local mult = cdSpeedMult or 1.0
	local needVisualRefresh = false

	-- 1) 推进独立技能冷却
	if self.cooldownRemain > 0 then
		self.cooldownRemain = self.cooldownRemain - dt * mult
		if self.cooldownRemain <= 0 then
			self.cooldownRemain = 0.0
			self.readyFlashTimer = self.readyFlashDuration
			self.lastReadyIdx = -1
			needVisualRefresh = true
		end
	end

	-- 2) 推进公共冷却 GCD
	if self.gcdRemain > 0 then
		self.gcdRemain = math.max(0.0, self.gcdRemain - dt)
		if self.gcdRemain == 0.0 and self.cooldownRemain == 0.0 then
			needVisualRefresh = true
		end
	end

	-- 3) 确定当前驱动扇形扫掠的冷却比例 [0, 1]
	local activeRemain = 0.0
	local activeTotal = 1.0
	local showNumber = false
	if self.cooldownRemain > 0.001 then
		activeRemain = self.cooldownRemain
		activeTotal = math.max(0.1, self.cooldownTotal)
		showNumber = true
	elseif self.gcdRemain > 0.001 then
		activeRemain = self.gcdRemain
		activeTotal = math.max(0.1, self.gcdTotal)
		showNumber = false
	end

	local sweepFrames = self.assets.sweepFrames
	if activeRemain > 0.001 and #sweepFrames > 0 then
		local ratio = Clamp(activeRemain / activeTotal, 0.0, 1.0)
		-- idx=1 对应 progress=1.0（刚进入冷却全暗），idx=#sweepFrames 对应接近转好
		local idx = Clamp(math.floor((1.0 - ratio) * (#sweepFrames - 1) + 0.5) + 1, 1, #sweepFrames)
		self.sweepPanel:SetHidden(false)
		if idx ~= self.lastSweepIdx then
			self.lastSweepIdx = idx
			self.sweepPanel:SetTexture(sweepFrames[idx], PIXMAP_STRETCH)
		end

		if showNumber then
			local txt = FormatCooldownText(activeRemain)
			self.cdText:SetHidden(false)
			if txt ~= self.lastCdText then
				self.lastCdText = txt
				self.cdText:SetText(txt)
			end
			-- 剩余 <= 3 秒时倒计时转暖金色醒目提醒即将就绪
			if activeRemain <= 3.0 then
				self.cdText:SetColor(Theme.Colors.goldBright)
			else
				self.cdText:SetColor(Theme.Colors.textPrimary)
			end
		else
			self.cdText:SetHidden(true)
			self.lastCdText = ""
		end
	else
		if not self.sweepPanel:GetHidden() then
			self.sweepPanel:SetHidden(true)
			self.lastSweepIdx = -1
			needVisualRefresh = true
		end
		if not self.cdText.main:GetHidden() then
			self.cdText:SetHidden(true)
			self.lastCdText = ""
		end
	end

	-- 4) 冷却完成扩散金光动画（LoL 转好叮闪光）
	local readyFrames = self.assets.readyFrames
	if self.readyFlashTimer > 0 and #readyFrames > 0 then
		self.readyFlashTimer = math.max(0.0, self.readyFlashTimer - dt)
		if self.readyFlashTimer <= 0.0 then
			self.readyFlashPanel:SetHidden(true)
			self.lastReadyIdx = -1
			needVisualRefresh = true
		else
			local t = 1.0 - (self.readyFlashTimer / self.readyFlashDuration)
			local rIdx = Clamp(math.floor(t * (#readyFrames - 1) + 0.5) + 1, 1, #readyFrames)
			self.readyFlashPanel:SetHidden(false)
			if rIdx ~= self.lastReadyIdx then
				self.lastReadyIdx = rIdx
				self.readyFlashPanel:SetTexture(readyFrames[rIdx], PIXMAP_STRETCH)
			end
		end
	elseif not self.readyFlashPanel:GetHidden() then
		self.readyFlashPanel:SetHidden(true)
	end

	-- 5) 按下瞬发闪光动画
	local castFrames = self.assets.castFrames
	if self.castFlashTimer > 0 and #castFrames > 0 then
		self.castFlashTimer = math.max(0.0, self.castFlashTimer - dt)
		if self.castFlashTimer <= 0.0 then
			self.castFlashPanel:SetHidden(true)
			self.lastCastIdx = -1
		else
			local t = 1.0 - (self.castFlashTimer / self.castFlashDuration)
			local cIdx = Clamp(math.floor(t * (#castFrames - 1) + 0.5) + 1, 1, #castFrames)
			self.castFlashPanel:SetHidden(false)
			if cIdx ~= self.lastCastIdx then
				self.lastCastIdx = cIdx
				self.castFlashPanel:SetTexture(castFrames[cIdx], PIXMAP_STRETCH)
			end
		end
	elseif not self.castFlashPanel:GetHidden() then
		self.castFlashPanel:SetHidden(true)
	end

	-- 6) 冷却中误按轻微左右晃动反馈
	if self.shakeTimer > 0 then
		self.shakeTimer = math.max(0.0, self.shakeTimer - dt)
		if self.shakeTimer <= 0.0 then
			self.root:SetShape(self.baseX, self.baseY, self.size, self.size)
			needVisualRefresh = true
		else
			local offset = math.floor(math.sin(self.shakeTimer * 70.0) * math.max(2, self.scale * 3.0) + 0.5)
			self.root:SetShape(self.baseX + offset, self.baseY, self.size, self.size)
		end
	end

	if needVisualRefresh then
		self:RefreshVisualState()
	end
end

return CooldownSlot

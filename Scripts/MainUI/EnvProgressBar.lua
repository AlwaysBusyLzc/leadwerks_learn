--- 环形昼夜环境进度条组件（真·圆环星盘仪表，支持沿圆环任意角度点击跳转、连续旋转拖拽、滚轮微调与步进调节）
local Theme = import("Theme.lua")

local EnvProgressBar = {}
EnvProgressBar.__index = EnvProgressBar

--- 根据环境进度 [0, 1] 获取时段名称、虚拟时钟字符串与对应光谱色调
---@param p number
---@return string, string, table
local function GetPhaseInfo(p)
	local totalHours = 6.0 + p * 18.0 -- 0% = 06:00 拂晓 -> 100% = 24:00 深夜
	local h = math.floor(totalHours) % 24
	local m = math.floor((totalHours - math.floor(totalHours)) * 60.0 + 0.5) % 60
	local clockStr = string.format("%02d:%02d", h, m)

	if p < 0.22 then
		return "拂晓黎明", clockStr, { 0.98, 0.64, 0.32, 1.0 }
	elseif p < 0.58 then
		return "晴昼正午", clockStr, { 0.34, 0.80, 1.00, 1.0 }
	elseif p < 0.80 then
		return "暮色黄昏", clockStr, { 0.96, 0.46, 0.24, 1.0 }
	else
		return "星夜极光", clockStr, { 0.56, 0.48, 0.98, 1.0 }
	end
end

--- 创建位于右上小地图左侧的环形昼夜环境星盘进度条
---@param opts table { root, fbW, scale, assets, initialProgress, onChange, onCommit }
---@return table
function EnvProgressBar.Create(opts)
	local self = setmetatable({}, EnvProgressBar)
	self.root = opts.root
	self.scale = opts.scale
	self.assets = opts.assets
	self.onChange = opts.onChange
	self.onCommit = opts.onCommit
	self.progress = Clamp(opts.initialProgress or 0.34, 0.0, 1.0)
	self.isDragging = false
	self.hovered = false
	self.dragLastRaw = self.progress

	local S = function(v) return Theme.S(v, self.scale) end

	-- 置于右上小地图左侧上方天区，与中央目标框及右侧小地图均保持充足留白
	local mapBoxW = S(212)
	local margin = S(16)
	local mapX = opts.fbW - mapBoxW - margin
	local ringSz = S(152)
	local footerH = S(24)
	local boxX = mapX - ringSz - S(18)
	local boxY = margin

	self.ringSz = ringSz
	self.trackRadius = ringSz * 0.387 -- 与 env_ring_bg / env_arc_sheet 中圆弧轨道半径严格对齐
	self.centerX = boxX + ringSz * 0.5
	self.centerY = boxY + ringSz * 0.5
	self.localCx = ringSz * 0.5
	self.localCy = ringSz * 0.5

	self.box = CreatePanel(boxX, boxY, ringSz, ringSz + S(4) + footerH, self.root)
	self.box:SetColor(0, 0, 0, 0)

	-- 1) 环形星盘表体底盘（背景矩形设为全透明，仅渲染圆形表盘纹理）
	self.ringBg = CreatePanel(0, 0, ringSz, ringSz, self.box)
	self.ringBg:SetColor(0, 0, 0, 0)
	local bgTex = self.assets and self.assets.Get("Materials/UI/env_ring_bg.dds") or nil
	if bgTex then
		self.ringBg:SetTexture(bgTex, PIXMAP_STRETCH)
	end

	-- 2) 101 帧顺时针环形进度全彩光谱发光圆弧层
	self.arcPanel = CreatePanel(0, 0, ringSz, ringSz, self.box)
	self.arcPanel:SetColor(0, 0, 0, 0)
	self.arcPanel:SetHidden(true)

	-- 3) 圆心实时时间与环境状态读数
	local hubPad = math.floor(ringSz * 0.22)
	local hubW = ringSz - hubPad * 2
	self.titleLabel = Theme.CreateShadowLabel("环境进度", hubPad, math.floor(ringSz * 0.27), hubW, S(14), self.box, LABEL_CENTER | LABEL_MIDDLE, 0.54, Theme.Colors.textGold, true)
	self.clockLabel = Theme.CreateShadowLabel("12:18", hubPad, math.floor(ringSz * 0.38), hubW, S(24), self.box, LABEL_CENTER | LABEL_MIDDLE, 0.94, Theme.Colors.textPrimary, true)
	self.phaseLabel = Theme.CreateShadowLabel("晴昼正午", hubPad, math.floor(ringSz * 0.55), hubW, S(15), self.box, LABEL_CENTER | LABEL_MIDDLE, 0.58, Theme.Colors.cyanHighlight, true)
	self.pctLabel = Theme.CreateShadowLabel("34%", hubPad, math.floor(ringSz * 0.67), hubW, S(14), self.box, LABEL_CENTER | LABEL_MIDDLE, 0.56, Theme.Colors.textSecondary, true)

	-- 4) 沿圆环轨道滑动的拖拽金珠手柄（背景全透明，仅显圆形宝石手柄）
	local thumbSz = S(22)
	self.thumbSz = thumbSz
	self.thumb = CreatePanel(0, 0, thumbSz, thumbSz, self.box)
	self.thumb:SetColor(0, 0, 0, 0)
	local thumbTex = self.assets and self.assets.Get("Materials/UI/Icons/env_thumb.dds") or nil
	if thumbTex then
		self.thumb:SetTexture(thumbTex, PIXMAP_STRETCH)
	end

	-- 5) 覆盖圆环区域的透明鼠标热区（支持点击跳转与绕圆拖动）
	self.hitRing = CreatePanel(0, 0, ringSz, ringSz, self.box)
	self.hitRing:SetColor(0, 0, 0, 0)
	self.hitRing:SetCursor(CURSOR_HAND)

	ListenEvent(EVENT_MOUSEENTER, self.hitRing, function()
		self.hovered = true
		self.footerBar:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
		return false
	end)

	ListenEvent(EVENT_MOUSELEAVE, self.hitRing, function()
		self.hovered = false
		if not self.isDragging then
			self.footerBar:SetColor(Theme.Colors.goldBorder[1], Theme.Colors.goldBorder[2], Theme.Colors.goldBorder[3], Theme.Colors.goldBorder[4], WIDGETCOLOR_BORDER)
		end
		return false
	end)

	ListenEvent(EVENT_MOUSEDOWN, self.hitRing, function(ev)
		if ev.data == MOUSE_LEFT then
			local win = ActiveWindow()
			local mx = (ev.position and ev.position.x) or (win and win:GetMousePosition().x) or self.centerX
			local my = (ev.position and ev.position.y) or (win and win:GetMousePosition().y) or self.centerY
			self.isDragging = true
			local raw = self:PointToRawProgress(mx, my)
			self.dragLastRaw = raw
			self:SetProgress(raw, true, false)
			return false
		end
		return true
	end)

	-- 6) 圆盘下方紧凑微调控制条（[-]、操作提示、[+]）
	local footY = ringSz + S(4)
	local btnSz = footerH
	local lblW = ringSz - btnSz * 2 - S(8)
	self.footerBar = Theme.CreateStyledPanel(0, footY, ringSz, footerH, self.box, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("沿环拖动昼夜", btnSz + S(4), 0, lblW, footerH, self.footerBar, LABEL_CENTER | LABEL_MIDDLE, 0.56, Theme.Colors.textSecondary, false)

	local function createStepBtn(bx, labelText, delta)
		local bp = Theme.CreateStyledPanel(bx, 0, btnSz, btnSz, self.footerBar, Theme.Colors.panelBgLight, Theme.Colors.steelBorder)
		Theme.CreateShadowLabel(labelText, 0, 0, btnSz, btnSz, bp, LABEL_CENTER | LABEL_MIDDLE, 0.78, Theme.Colors.textGold, true)
		local hit = CreatePanel(0, 0, btnSz, btnSz, bp)
		hit:SetColor(0, 0, 0, 0)
		hit:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEENTER, hit, function()
			bp:SetColor(0.20, 0.28, 0.42, 0.96, WIDGETCOLOR_BACKGROUND)
			bp:SetColor(Theme.Colors.goldBright[1], Theme.Colors.goldBright[2], Theme.Colors.goldBright[3], 1.0, WIDGETCOLOR_BORDER)
			return false
		end)
		ListenEvent(EVENT_MOUSELEAVE, hit, function()
			bp:SetColor(Theme.Colors.panelBgLight[1], Theme.Colors.panelBgLight[2], Theme.Colors.panelBgLight[3], Theme.Colors.panelBgLight[4], WIDGETCOLOR_BACKGROUND)
			bp:SetColor(Theme.Colors.steelBorder[1], Theme.Colors.steelBorder[2], Theme.Colors.steelBorder[3], Theme.Colors.steelBorder[4], WIDGETCOLOR_BORDER)
			return false
		end)
		ListenEvent(EVENT_MOUSEDOWN, hit, function(ev)
			if ev.data == MOUSE_LEFT then
				self:SetProgress(self.progress + delta, true, true)
				return false
			end
			return true
		end)
	end

	createStepBtn(0, "-", -0.05)
	createStepBtn(ringSz - btnSz, "+", 0.05)

	self:RefreshVisual()
	return self
end

--- 将屏幕坐标 (mx, my) 换算为以 12 点钟为 0 的顺时针圆弧角度比例 [0, 1)
---@param mx number
---@param my number
---@return number
function EnvProgressBar:PointToRawProgress(mx, my)
	local dx = mx - self.centerX
	local dy = my - self.centerY
	if dx * dx + dy * dy < 16.0 then
		return self.progress
	end
	local rad = math.atan(dx, -dy)
	if rad < 0.0 then rad = rad + 2.0 * math.pi end
	return Clamp(rad / (2.0 * math.pi), 0.0, 1.0)
end

--- 按鼠标位置连续增量更新圆环进度（跨越 12 点钟零点时平滑钳制在 0% / 100% 不跳变）
---@param mouseX number
---@param mouseY number
---@param notify boolean
---@param commit boolean
function EnvProgressBar:UpdateFromDragPoint(mouseX, mouseY, notify, commit)
	local raw = self:PointToRawProgress(mouseX, mouseY)
	local delta = raw - (self.dragLastRaw or raw)
	if delta > 0.5 then
		delta = delta - 1.0
	elseif delta < -0.5 then
		delta = delta + 1.0
	end
	self.dragLastRaw = raw
	self:SetProgress(Clamp(self.progress + delta, 0.0, 1.0), notify, commit)
end

--- 显式设置环境进度 [0, 1] 并刷新圆环弧段、手柄坐标与中心文字读数
---@param p number
---@param notify boolean|nil
---@param commit boolean|nil
function EnvProgressBar:SetProgress(p, notify, commit)
	self.progress = Clamp(p or 0.0, 0.0, 1.0)
	self:RefreshVisual()
	if notify and self.onChange then
		self.onChange(self.progress)
	end
	if commit and self.onCommit then
		self.onCommit(self.progress)
	end
end

--- 刷新圆环进度弧帧索引、手柄位置与中心标签
function EnvProgressBar:RefreshVisual()
	local phaseName, clockStr, col = GetPhaseInfo(self.progress)
	local pct = math.floor(self.progress * 100.0 + 0.5)

	self.clockLabel:SetText(clockStr)
	self.phaseLabel:SetText(phaseName)
	self.phaseLabel:SetColor(col)
	self.pctLabel:SetText(string.format("%d%%", pct))

	local arcFrames = self.assets and self.assets.envArcFrames or nil
	if arcFrames and #arcFrames > 0 then
		local idx = Clamp(pct + 1, 1, #arcFrames)
		if pct <= 0 then
			self.arcPanel:SetHidden(true)
		else
			self.arcPanel:SetHidden(false)
			self.arcPanel:SetTexture(arcFrames[idx], PIXMAP_STRETCH)
			self.arcPanel:SetColor(0, 0, 0, 0)
		end
	end

	local theta = self.progress * 2.0 * math.pi
	local kx = math.floor(self.localCx + math.sin(theta) * self.trackRadius - self.thumbSz * 0.5 + 0.5)
	local ky = math.floor(self.localCy - math.cos(theta) * self.trackRadius - self.thumbSz * 0.5 + 0.5)
	self.thumb:SetShape(kx, ky, self.thumbSz, self.thumbSz)
end

--- 处理全局鼠标移动/松开与滚轮微调
---@param e Event
---@return boolean
function EnvProgressBar:HandleGlobalEvent(e)
	if self.box:GetHidden() then return false end

	if self.isDragging then
		if e.id == EVENT_MOUSEMOVE then
			local win = ActiveWindow()
			local mx = (e.position and e.position.x) or (win and win:GetMousePosition().x) or self.centerX
			local my = (e.position and e.position.y) or (win and win:GetMousePosition().y) or self.centerY
			self:UpdateFromDragPoint(mx, my, true, false)
			return true
		elseif e.id == EVENT_MOUSEUP and e.data == MOUSE_LEFT then
			self.isDragging = false
			local win = ActiveWindow()
			local mx = (e.position and e.position.x) or (win and win:GetMousePosition().x) or self.centerX
			local my = (e.position and e.position.y) or (win and win:GetMousePosition().y) or self.centerY
			self:UpdateFromDragPoint(mx, my, true, true)
			if not self.hovered then
				self.footerBar:SetColor(Theme.Colors.goldBorder[1], Theme.Colors.goldBorder[2], Theme.Colors.goldBorder[3], Theme.Colors.goldBorder[4], WIDGETCOLOR_BORDER)
			end
			return true
		end
	elseif self.hovered and e.id == EVENT_MOUSEWHEEL then
		self:SetProgress(self.progress + (e.data > 0 and 0.02 or -0.02), true, true)
		return true
	end
	return false
end

--- 控制显隐
---@param hide boolean
function EnvProgressBar:SetHidden(hide)
	self.box:SetHidden(hide)
	if hide then
		self.isDragging = false
		self.hovered = false
	end
end

return EnvProgressBar

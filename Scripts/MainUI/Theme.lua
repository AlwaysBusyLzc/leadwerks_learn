--- MMORPG 主界面统一视觉主题、色板与自适应排版辅助工具
local Theme = {}

--- 暗曜石 & 鎏金色彩规范（RGBA 0~1）
Theme.Colors = {
	panelBg        = { 0.055, 0.075, 0.118, 0.88 },
	panelBgDeep    = { 0.035, 0.048, 0.082, 0.94 },
	panelBgLight   = { 0.095, 0.125, 0.185, 0.86 },
	dockBg         = { 0.042, 0.056, 0.092, 0.92 },

	goldBorder     = { 0.72, 0.56, 0.28, 0.92 },
	goldBright     = { 0.96, 0.82, 0.46, 1.0 },
	steelBorder    = { 0.22, 0.30, 0.42, 0.90 },
	cyanHighlight  = { 0.36, 0.84, 1.00, 1.0 },

	textPrimary    = { 0.95, 0.96, 0.98, 1.0 },
	textSecondary  = { 0.72, 0.78, 0.86, 1.0 },
	textMuted      = { 0.52, 0.58, 0.68, 1.0 },
	textGold       = { 0.98, 0.84, 0.46, 1.0 },
	textShadow     = { 0.02, 0.02, 0.04, 0.95 },

	hpFill         = { 0.78, 0.14, 0.18, 1.0 },
	hpLag          = { 0.96, 0.72, 0.35, 0.90 },
	hpHeal         = { 0.18, 0.78, 0.46, 1.0 },
	mpFill         = { 0.14, 0.48, 0.92, 1.0 },
	shieldFill     = { 0.92, 0.78, 0.32, 0.92 },
	expFill        = { 0.62, 0.28, 0.88, 1.0 },
	castFill       = { 0.94, 0.68, 0.22, 1.0 },
	barTrack       = { 0.02, 0.03, 0.06, 0.94 },

	warnRed        = { 0.96, 0.30, 0.28, 1.0 },
	okGreen        = { 0.28, 0.86, 0.54, 1.0 },
	arcaneBlue     = { 0.32, 0.80, 1.00, 1.0 },
	badgeBg        = { 0.03, 0.04, 0.08, 0.88 },
}

--- 根据当前屏幕像素尺寸计算统一自适应缩放系数（以 1600x900 为 1.0 基准）
---@param fbW number
---@param fbH number
---@return number
function Theme.ComputeScale(fbW, fbH)
	local s = math.min(fbW / 1600.0, fbH / 900.0)
	return Clamp(s, 0.72, 1.60)
end

--- 缩放并取整像素值，确保 UI 边缘锐利不发虚
---@param val number
---@param scale number
---@return integer
function Theme.S(val, scale)
	return math.floor(val * scale + 0.5)
end

--- 创建带自定义背景与边框色的 Panel
---@param x integer
---@param y integer
---@param w integer
---@param h integer
---@param parent Widget
---@param bgColor table
---@param borderColor table|nil
---@return Widget
function Theme.CreateStyledPanel(x, y, w, h, parent, bgColor, borderColor)
	local style = borderColor and PANEL_BORDER or PANEL_DEFAULT
	local p = CreatePanel(x, y, w, h, parent, style)
	if bgColor then
		p:SetColor(bgColor[1], bgColor[2], bgColor[3], bgColor[4], WIDGETCOLOR_BACKGROUND)
	else
		p:SetColor(0, 0, 0, 0, WIDGETCOLOR_BACKGROUND)
	end
	if borderColor then
		p:SetColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4], WIDGETCOLOR_BORDER)
	end
	return p
end

--- 创建带 1px 暗影底衬的高对比文本组件，返回容器操作接口
---@param text string
---@param x integer
---@param y integer
---@param w integer
---@param h integer
---@param parent Widget
---@param align integer
---@param fontScale number
---@param color table
---@param bold boolean|nil
---@return table
function Theme.CreateShadowLabel(text, x, y, w, h, parent, align, fontScale, color, bold)
	local shCol = Theme.Colors.textShadow
	local shadow = CreateLabel(text, x + 1, y + 1, w, h, parent, align)
	shadow:SetColor(shCol[1], shCol[2], shCol[3], shCol[4], WIDGETCOLOR_FOREGROUND)
	if fontScale then shadow:SetFontScale(fontScale) end
	if bold then shadow:SetFontBold(true) end

	local main = CreateLabel(text, x, y, w, h, parent, align)
	main:SetColor(color[1], color[2], color[3], color[4], WIDGETCOLOR_FOREGROUND)
	if fontScale then main:SetFontScale(fontScale) end
	if bold then main:SetFontBold(true) end

	local obj = { shadow = shadow, main = main }

	function obj:SetText(str)
		self.shadow:SetText(str)
		self.main:SetText(str)
	end

	function obj:SetColor(c)
		self.main:SetColor(c[1], c[2], c[3], c[4], WIDGETCOLOR_FOREGROUND)
	end

	function obj:SetFontScale(fs)
		self.shadow:SetFontScale(fs)
		self.main:SetFontScale(fs)
	end

	function obj:SetHidden(hide)
		self.shadow:SetHidden(hide)
		self.main:SetHidden(hide)
	end

	function obj:SetShape(nx, ny, nw, nh)
		self.shadow:SetShape(nx + 1, ny + 1, nw, nh)
		self.main:SetShape(nx, ny, nw, nh)
	end

	return obj
end

--- 创建带底层轨槽、延迟残影层、主填充条与文字读数的 RPG 状态条
---@param x integer
---@param y integer
---@param w integer
---@param h integer
---@param parent Widget
---@param fillColor table
---@param lagColor table|nil
---@param borderColor table|nil
---@param fontScale number|nil
---@return table
function Theme.CreateResourceBar(x, y, w, h, parent, fillColor, lagColor, borderColor, fontScale)
	local track = Theme.CreateStyledPanel(x, y, w, h, parent, Theme.Colors.barTrack, borderColor or Theme.Colors.steelBorder)
	local innerW = math.max(2, w - 2)
	local innerH = math.max(2, h - 2)

	local lagPanel = nil
	if lagColor then
		lagPanel = CreatePanel(1, 1, innerW, innerH, track)
		lagPanel:SetColor(lagColor[1], lagColor[2], lagColor[3], lagColor[4])
	end

	local fillPanel = CreatePanel(1, 1, innerW, innerH, track)
	fillPanel:SetColor(fillColor[1], fillColor[2], fillColor[3], fillColor[4])

	-- 顶部高光细条，增强玻璃管质感
	local gloss = CreatePanel(1, 1, innerW, math.max(1, math.floor(innerH * 0.28)), track)
	gloss:SetColor(1.0, 1.0, 1.0, 0.14)

	local textObj = nil
	if fontScale and fontScale > 0 then
		textObj = Theme.CreateShadowLabel("", 4, 0, w - 8, h, track, LABEL_CENTER | LABEL_MIDDLE, fontScale, Theme.Colors.textPrimary, true)
	end

	local bar = {
		track = track,
		lagPanel = lagPanel,
		fillPanel = fillPanel,
		gloss = gloss,
		textObj = textObj,
		maxW = innerW,
		innerH = innerH,
		ratio = 1.0,
		lagRatio = 1.0,
	}

	--- 刷新填充比例与延迟残影比例
	function bar:SetRatio(r, lagR, textStr)
		local cr = Clamp(r or 0.0, 0.0, 1.0)
		self.ratio = cr
		local fw = math.floor(self.maxW * cr + 0.5)
		self.fillPanel:SetHidden(fw <= 0)
		if fw > 0 then
			self.fillPanel:SetShape(1, 1, fw, self.innerH)
			self.gloss:SetHidden(false)
			self.gloss:SetShape(1, 1, fw, math.max(1, math.floor(self.innerH * 0.28)))
		else
			self.gloss:SetHidden(true)
		end
		if self.lagPanel then
			local lr = Clamp(lagR or cr, cr, 1.0)
			self.lagRatio = lr
			local lw = math.floor(self.maxW * lr + 0.5)
			self.lagPanel:SetHidden(lw <= 0)
			if lw > 0 then
				self.lagPanel:SetShape(1, 1, lw, self.innerH)
			end
		end
		if self.textObj and textStr ~= nil then
			self.textObj:SetText(textStr)
		end
	end

	--- 更新填充颜色（例如切换敌对红/友方绿）
	function bar:SetFillColor(c)
		self.fillPanel:SetColor(c[1], c[2], c[3], c[4])
	end

	return bar
end

--- 千分位整数格式化（例如 12480 -> "12,480"）
---@param n number
---@return string
function Theme.FormatInt(n)
	local s = tostring(math.floor(n + 0.5))
	local pos = #s % 3
	if pos == 0 then pos = 3 end
	local parts = { string.sub(s, 1, pos) }
	for i = pos + 1, #s, 3 do
		table.insert(parts, string.sub(s, i, i + 2))
	end
	return table.concat(parts, ",")
end

return Theme

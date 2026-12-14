--- GTA V / 荒野大镖客2 风格环形选择界面（按 O 键呼出）：
--- 支持「长按 O 滑动松开选中」与「轻按 O 常驻开关 + 鼠标悬停/左键点击或 1~8 选中」双模式；
--- 采用电影级全屏暗角渐晕、8 瓣独立弧形扇块、中心战隼方向指针、无框金属武器立体剪影与中心罗盘信息面板。
local Theme = import("Theme.lua")

local RadialWheel = {}
RadialWheel.__index = RadialWheel

--- 创建 RDR2 / GTA5 风格 8 扇区武器环形选择界面
---@param opts table { root, fbW, fbH, scale, assets, items, initialIndex, onSelect }
---@return table
function RadialWheel.Create(opts)
	local self = setmetatable({}, RadialWheel)
	self.root = opts.root
	self.scale = opts.scale
	self.fbW = opts.fbW
	self.fbH = opts.fbH
	self.assets = opts.assets
	self.items = opts.items or {}
	self.equippedIndex = Clamp(opts.initialIndex or 1, 1, math.max(1, #self.items))
	self.hoveredIndex = self.equippedIndex
	self.onSelect = opts.onSelect
	self.isOpen = false
	self.openTimeMs = 0

	local S = function(v) return Theme.S(v, self.scale) end

	-- 1) 电影级全屏径向渐晕暗角背景层（背景色块设为全透明，由 radial_vignette.dds 透出暗角）
	self.backdrop = CreatePanel(0, 0, opts.fbW, opts.fbH, self.root)
	local vigTex = self.assets and self.assets.Get("Materials/UI/radial_vignette.dds") or nil
	if vigTex then
		self.backdrop:SetColor(0, 0, 0, 0)
		self.backdrop:SetTexture(vigTex, PIXMAP_STRETCH)
	else
		self.backdrop:SetColor(0.02, 0.025, 0.04, 0.58)
	end
	self.backdrop:SetHidden(true)

	-- 2) 居中大尺寸轮盘主容器（1600x900 基准下 580x580 黄金视角比例）
	local wheelSz = S(580)
	local wx = math.floor((opts.fbW - wheelSz) * 0.5)
	local wy = math.floor((opts.fbH - wheelSz) * 0.5)
	self.wheelSz = wheelSz
	self.centerX = wx + wheelSz * 0.5
	self.centerY = wy + wheelSz * 0.5

	self.wheelRoot = CreatePanel(wx, wy, wheelSz, wheelSz, self.backdrop)
	self.wheelRoot:SetColor(0, 0, 0, 0)

	-- 8 独立黑曜石鎏金扇瓣底盘（带裂隙分割与机械刻度护圈，背景透明不遮挡缝隙）
	self.bgPanel = CreatePanel(0, 0, wheelSz, wheelSz, self.wheelRoot)
	self.bgPanel:SetColor(0, 0, 0, 0)
	local bgTex = self.assets and self.assets.Get("Materials/UI/radial_wheel_bg.dds") or nil
	if bgTex then
		self.bgPanel:SetTexture(bgTex, PIXMAP_STRETCH)
	end

	-- 当前已装备扇区鎏金内弧标记（鼠标滑向其他扇区时依然可辨认当前持有装备）
	self.equippedPanel = CreatePanel(0, 0, wheelSz, wheelSz, self.wheelRoot)
	self.equippedPanel:SetColor(0, 0, 0, 0)
	self.equippedPanel:SetHidden(true)

	-- RDR2 赤焰琥珀金动态选区高光 + 中心战隼指向箭头覆层（切换径向扇区纹理）
	self.wedgePanel = CreatePanel(0, 0, wheelSz, wheelSz, self.wheelRoot)
	self.wedgePanel:SetColor(0, 0, 0, 0)
	self.wedgePanel:SetHidden(true)

	-- 3) 8 枚零边框立体武器剪影直接悬浮于扇瓣正中（无方框、选中时动态放大）
	self.slotWidgets = {}
	local ringRadius = wheelSz * 0.342
	local baseIconSz = S(86)
	local hoverIconSz = S(106)
	local nameW = S(86)
	local nameH = S(16)

	for i = 1, math.min(8, #self.items) do
		local item = self.items[i]
		local theta = (i - 1) * (math.pi / 4.0)
		local cx = wheelSz * 0.5 + math.sin(theta) * ringRadius
		local cy = wheelSz * 0.5 - math.cos(theta) * ringRadius - S(6)

		-- 纯净透明底高精武器剪影（必须设为 SetColor(0,0,0,0) 确保无背景矩形块）
		local img = CreatePanel(math.floor(cx - baseIconSz * 0.5 + 0.5), math.floor(cy - baseIconSz * 0.5 + 0.5), baseIconSz, baseIconSz, self.wheelRoot)
		img:SetColor(0, 0, 0, 0)
		local tex = self.assets and self.assets.Get(item.iconPath) or nil
		if tex then img:SetTexture(tex, PIXMAP_STRETCH) end

		-- 极简无框扇区名称（位于武器轮廓正下方，不外溢跨过扇瓣边界）
		local lx = math.floor(cx - nameW * 0.5 + 0.5)
		local ly = math.floor(cy + baseIconSz * 0.5 - S(4) + 0.5)
		local nameLbl = Theme.CreateShadowLabel(item.name, lx, ly, nameW, nameH, self.wheelRoot, LABEL_CENTER | LABEL_MIDDLE, 0.58, Theme.Colors.textSecondary, true)

		-- 靠内弧一侧的极小数字编号暗示（1~8）
		local numR = wheelSz * 0.236
		local nx = math.floor(wheelSz * 0.5 + math.sin(theta) * numR - S(9) + 0.5)
		local ny = math.floor(wheelSz * 0.5 - math.cos(theta) * numR - S(8) + 0.5)
		local numLbl = Theme.CreateShadowLabel(tostring(i), nx, ny, S(18), S(16), self.wheelRoot, LABEL_CENTER | LABEL_MIDDLE, 0.52, Theme.Colors.textMuted, false)

		table.insert(self.slotWidgets, {
			img = img,
			cx = cx,
			cy = cy,
			baseSz = baseIconSz,
			hoverSz = hoverIconSz,
			nameLbl = nameLbl,
			numLbl = numLbl,
			item = item,
		})
	end

	-- 4) 中心罗盘无边框详情圆盘（纯净大作排版：悬停剪影预览 + 主标题 + 属性定位 + 快捷提示）
	local hubSz = math.floor(wheelSz * 0.365)
	local hubX = math.floor((wheelSz - hubSz) * 0.5)
	local hubY = math.floor((wheelSz - hubSz) * 0.5)
	self.hubPanel = CreatePanel(hubX, hubY, hubSz, hubSz, self.wheelRoot)
	self.hubPanel:SetColor(0, 0, 0, 0)

	local cIconSz = S(58)
	self.hubIconImg = CreatePanel(math.floor((hubSz - cIconSz) * 0.5), S(16), cIconSz, cIconSz, self.hubPanel)
	self.hubIconImg:SetColor(0, 0, 0, 0)

	self.hubName = Theme.CreateShadowLabel("", S(10), S(76), hubSz - S(20), S(24), self.hubPanel, LABEL_CENTER | LABEL_MIDDLE, 0.96, Theme.Colors.goldBright, true)
	self.hubTag = Theme.CreateShadowLabel("", S(10), S(100), hubSz - S(20), S(18), self.hubPanel, LABEL_CENTER | LABEL_MIDDLE, 0.68, Theme.Colors.cyanHighlight, true)
	self.hubBonus = Theme.CreateShadowLabel("", S(12), S(122), hubSz - S(24), S(20), self.hubPanel, LABEL_CENTER | LABEL_MIDDLE, 0.58, Theme.Colors.textPrimary, false)

	-- 细分割装饰线（左右柔淡鎏金细线）
	local sepLine = CreatePanel(math.floor(hubSz * 0.24), hubSz - S(48), math.floor(hubSz * 0.52), 1, self.hubPanel)
	sepLine:SetColor(0.86, 0.68, 0.36, 0.45)

	self.hubHint = Theme.CreateShadowLabel("左键/松O装备 · 右键取消", S(16), hubSz - S(42), hubSz - S(32), S(18), self.hubPanel, LABEL_CENTER | LABEL_MIDDLE, 0.52, Theme.Colors.textMuted, false)

	-- 5) 顶层全屏交互热区：确保轮盘打开时 100% 捕获鼠标指针移动与左/右键点击
	self.hitArea = CreatePanel(0, 0, opts.fbW, opts.fbH, self.backdrop)
	self.hitArea:SetColor(0, 0, 0, 0)
	self.hitArea:SetCursor(CURSOR_HAND)

	ListenEvent(EVENT_MOUSEMOVE, self.hitArea, function(ev)
		if self.isOpen then
			self:UpdateSelectionFromEvent(ev)
			return false
		end
		return true
	end)

	ListenEvent(EVENT_MOUSEDOWN, self.hitArea, function(ev)
		if not self.isOpen then return true end
		self:UpdateSelectionFromEvent(ev)
		if ev.data == MOUSE_LEFT then
			self:ConfirmAndClose()
			return false
		elseif ev.data == MOUSE_RIGHT then
			self:Close(false)
			return false
		end
		return false
	end)

	self:RefreshVisual()
	return self
end

--- 打开环形选择界面
function RadialWheel:Open()
	if self.isOpen then return end
	self.isOpen = true
	self.openTimeMs = Millisecs()
	self.hoveredIndex = self.equippedIndex
	self.backdrop:SetHidden(false)

	local win = ActiveWindow()
	if win then
		win:SetCursor(CURSOR_DEFAULT)
		local mp = win:GetMousePosition()
		self:UpdateSelectionFromPoint(mp.x, mp.y)
	end
	self:RefreshVisual()
end

--- 关闭环形选择界面（confirm=true 时确认选中 hoveredIndex）
---@param confirm boolean
function RadialWheel:Close(confirm)
	if not self.isOpen then return end
	self.isOpen = false
	self.backdrop:SetHidden(true)
	if confirm and self.hoveredIndex and self.items[self.hoveredIndex] then
		self.equippedIndex = self.hoveredIndex
		if self.onSelect then
			self.onSelect(self.items[self.hoveredIndex], self.equippedIndex)
		end
	end
end

--- 确认当前高亮扇区并关闭
function RadialWheel:ConfirmAndClose()
	self:Close(true)
end

--- 从事件中提取鼠标位置并计算指向扇区
---@param ev Event
function RadialWheel:UpdateSelectionFromEvent(ev)
	local win = ActiveWindow()
	local mx = (ev and ev.position and ev.position.x) or (win and win:GetMousePosition().x) or self.centerX
	local my = (ev and ev.position and ev.position.y) or (win and win:GetMousePosition().y) or self.centerY
	self:UpdateSelectionFromPoint(mx, my)
end

--- 根据鼠标到轮盘中心的极角判定 8 扇区索引（12 点钟为扇区 1，顺时针 1~8）
---@param mx number
---@param my number
function RadialWheel:UpdateSelectionFromPoint(mx, my)
	local dx = mx - self.centerX
	local dy = my - self.centerY
	local dist = math.sqrt(dx * dx + dy * dy)
	local deadZone = Theme.S(28, self.scale)

	local newIdx = self.hoveredIndex
	if dist >= deadZone then
		-- Lua 5.4: math.atan(y, x) -> 以 12 点钟方向 (0, -1) 为 0 度顺时针递增
		local rad = math.atan(dx, -dy)
		local deg = math.deg(rad)
		if deg < 0.0 then deg = deg + 360.0 end
		newIdx = (math.floor(((deg + 22.5) % 360.0) / 45.0) % 8) + 1
	else
		newIdx = self.equippedIndex
	end

	if newIdx ~= self.hoveredIndex then
		self.hoveredIndex = newIdx
		self:RefreshVisual()
	end
end

--- 刷新选区高亮覆层、已装备内弧标识、武器剪影大小与中心罗盘信息
function RadialWheel:RefreshVisual()
	local activeIdx = self.hoveredIndex or self.equippedIndex

	local eqTexs = self.assets and self.assets.radialEquipped or nil
	if eqTexs and eqTexs[self.equippedIndex] then
		self.equippedPanel:SetHidden(false)
		self.equippedPanel:SetTexture(eqTexs[self.equippedIndex], PIXMAP_STRETCH)
	else
		self.equippedPanel:SetHidden(true)
	end

	local wedges = self.assets and self.assets.radialWedges or nil
	if wedges and wedges[activeIdx] then
		self.wedgePanel:SetHidden(false)
		self.wedgePanel:SetTexture(wedges[activeIdx], PIXMAP_STRETCH)
	else
		self.wedgePanel:SetHidden(true)
	end

	for i, sw in ipairs(self.slotWidgets) do
		local isHov = (i == activeIdx)
		local isEq = (i == self.equippedIndex)
		local sz = isHov and sw.hoverSz or sw.baseSz
		sw.img:SetShape(math.floor(sw.cx - sz * 0.5 + 0.5), math.floor(sw.cy - sz * 0.5 + 0.5), sz, sz)

		if isHov then
			sw.nameLbl:SetColor(Theme.Colors.textPrimary)
			sw.numLbl:SetColor(Theme.Colors.goldBright)
		elseif isEq then
			sw.nameLbl:SetColor(Theme.Colors.goldBright)
			sw.numLbl:SetColor(Theme.Colors.goldBright)
		else
			sw.nameLbl:SetColor(Theme.Colors.textSecondary)
			sw.numLbl:SetColor(Theme.Colors.textMuted)
		end
	end

	local item = self.items[activeIdx]
	if item then
		local tex = self.assets and self.assets.Get(item.iconPath) or nil
		if tex then self.hubIconImg:SetTexture(tex, PIXMAP_STRETCH) end
		self.hubIconImg:SetColor(0, 0, 0, 0)
		self.hubName:SetText(item.name)
		local eqMark = (activeIdx == self.equippedIndex) and " · 已装备" or ""
		self.hubTag:SetText(item.tag .. eqMark)
		self.hubTag:SetColor(item.color or Theme.Colors.cyanHighlight)
		self.hubBonus:SetText(item.bonus)
	end
end

--- 处理键盘 O 键（短按开关 / 长按松开选中）与 ESC 关闭以及 1~8 快选
---@param e Event
---@return boolean 若事件被轮盘消费返回 true
function RadialWheel:HandleKeyEvent(e)
	if e.id == EVENT_KEYDOWN then
		if e.data == KEY_O then
			if self.isOpen then
				self:ConfirmAndClose()
			else
				self:Open()
			end
			return true
		elseif self.isOpen then
			if e.data == KEY_ESCAPE then
				self:Close(false)
				return true
			elseif e.data >= KEY_D1 and e.data <= KEY_D8 then
				local idx = (e.data - KEY_D1) + 1
				if idx <= #self.items then
					self.hoveredIndex = idx
					self:ConfirmAndClose()
				end
				return true
			end
		end
	elseif e.id == EVENT_KEYUP then
		if e.data == KEY_O and self.isOpen then
			local heldMs = Millisecs() - (self.openTimeMs or 0)
			-- 按住超过 260ms 再松开时视为 GTA/RDR2 式长按选定；快速轻按则保持显示等待鼠标点击
			if heldMs >= 260 then
				self:ConfirmAndClose()
			end
			return true
		end
	end
	return false
end

return RadialWheel

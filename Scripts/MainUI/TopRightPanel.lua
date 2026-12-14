--- MMORPG 右上角区域雷达小地图、系统功能微按钮与演武任务追踪面板
local Theme = import("Theme.lua")

local TopRightPanel = {}
TopRightPanel.__index = TopRightPanel

--- 创建右上角小地图与系统坞
---@param opts table { root, fbW, fbH, scale, assets, onAction }
---@return table
function TopRightPanel.Create(opts)
	local self = setmetatable({}, TopRightPanel)
	self.root = opts.root
	self.scale = opts.scale
	self.assets = opts.assets
	self.onAction = opts.onAction
	self.questCollapsed = false

	local S = function(v) return Theme.S(v, self.scale) end
	local margin = S(16)
	local mapBoxW = S(212)
	local mapX = opts.fbW - mapBoxW - margin

	-- 1. 区域标题栏
	local titleH = S(24)
	self.headerPanel = Theme.CreateStyledPanel(mapX, margin, mapBoxW, titleH, self.root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	self.zoneLabel = Theme.CreateShadowLabel("试炼演武场 · ui_test", S(8), 0, mapBoxW - S(62), titleH, self.headerPanel, LABEL_LEFT | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)
	self.pingLabel = Theme.CreateShadowLabel("16ms", S(8), 0, mapBoxW - S(16), titleH, self.headerPanel, LABEL_RIGHT | LABEL_MIDDLE, 0.66, Theme.Colors.okGreen, true)

	-- 2. 雷达小地图主体
	local radarY = margin + titleH + S(2)
	local radarSz = mapBoxW
	self.radarPanel = Theme.CreateStyledPanel(mapX, radarY, radarSz, radarSz, self.root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	local radarImg = CreatePanel(2, 2, radarSz - 4, radarSz - 4, self.radarPanel)
	radarImg:SetColor(1, 1, 1, 1)
	local mapTex = self.assets.Get("Materials/UI/Icons/minimap_arena.dds")
	if mapTex then radarImg:SetTexture(mapTex, PIXMAP_STRETCH) end

	-- 小地图方位与左下/右下坐标/FPS悬浮条
	Theme.CreateShadowLabel("N", 0, S(4), radarSz, S(16), self.radarPanel, LABEL_CENTER | LABEL_TOP, 0.72, Theme.Colors.textGold, true)
	self.coordBar = Theme.CreateStyledPanel(2, radarSz - S(22), radarSz - 4, S(20), self.radarPanel, Theme.Colors.badgeBg, nil)
	self.coordLabel = Theme.CreateShadowLabel("(0.0, -1.5)", S(6), 0, radarSz - S(68), S(20), self.coordBar, LABEL_LEFT | LABEL_MIDDLE, 0.64, Theme.Colors.textSecondary, false)
	self.fpsLabel = Theme.CreateShadowLabel("60 FPS", S(6), 0, radarSz - S(16), S(20), self.coordBar, LABEL_RIGHT | LABEL_MIDDLE, 0.64, Theme.Colors.cyanHighlight, true)

	-- 3. 小地图下方快捷功能按钮栏（角色 / 技能 / 满血 / 清CD / 隐藏）
	local barY = radarY + radarSz + S(6)
	local btnSpecs = {
		{ id = "char",  text = "角色" },
		{ id = "skill", text = "说明" },
		{ id = "heal",  text = "回满" },
		{ id = "reset", text = "清CD" },
		{ id = "hide",  text = "隐UI" },
	}
	local gap = S(4)
	local btnW = math.floor((mapBoxW - gap * (#btnSpecs - 1)) / #btnSpecs)
	local btnH = S(24)
	self.sysButtons = {}
	for i, bs in ipairs(btnSpecs) do
		local bx = mapX + (i - 1) * (btnW + gap)
		local bp = Theme.CreateStyledPanel(bx, barY, btnW, btnH, self.root, Theme.Colors.panelBg, Theme.Colors.goldBorder)
		Theme.CreateShadowLabel(bs.text, 0, 0, btnW, btnH, bp, LABEL_CENTER | LABEL_MIDDLE, 0.66, Theme.Colors.textPrimary, true)
		local hit = CreatePanel(0, 0, btnW, btnH, bp)
		hit:SetColor(0, 0, 0, 0)
		hit:SetCursor(CURSOR_HAND)
		ListenEvent(EVENT_MOUSEENTER, hit, function()
			bp:SetColor(0.16, 0.24, 0.36, 0.96, WIDGETCOLOR_BACKGROUND)
			bp:SetColor(Theme.Colors.cyanHighlight[1], Theme.Colors.cyanHighlight[2], Theme.Colors.cyanHighlight[3], 1.0, WIDGETCOLOR_BORDER)
			return false
		end)
		ListenEvent(EVENT_MOUSELEAVE, hit, function()
			bp:SetColor(Theme.Colors.panelBg[1], Theme.Colors.panelBg[2], Theme.Colors.panelBg[3], Theme.Colors.panelBg[4], WIDGETCOLOR_BACKGROUND)
			bp:SetColor(Theme.Colors.goldBorder[1], Theme.Colors.goldBorder[2], Theme.Colors.goldBorder[3], Theme.Colors.goldBorder[4], WIDGETCOLOR_BORDER)
			return false
		end)
		ListenEvent(EVENT_MOUSEDOWN, hit, function(ev)
			if ev.data == MOUSE_LEFT and self.onAction then
				self.onAction(bs.id)
				return false
			end
			return true
		end)
		table.insert(self.sysButtons, bp)
	end

	-- 4. 演武任务追踪卡（可点击折叠）
	local qY = barY + btnH + S(10)
	local qHdrH = S(24)
	self.questHeader = Theme.CreateStyledPanel(mapX, qY, mapBoxW, qHdrH, self.root, Theme.Colors.panelBgDeep, Theme.Colors.steelBorder)
	self.questTitle = Theme.CreateShadowLabel("▼ 演武试炼指南", S(8), 0, mapBoxW - S(16), qHdrH, self.questHeader, LABEL_LEFT | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)
	local qHit = CreatePanel(0, 0, mapBoxW, qHdrH, self.questHeader)
	qHit:SetColor(0, 0, 0, 0)
	qHit:SetCursor(CURSOR_HAND)
	ListenEvent(EVENT_MOUSEDOWN, qHit, function(ev)
		if ev.data == MOUSE_LEFT then
			self.questCollapsed = not self.questCollapsed
			self.questBody:SetHidden(self.questCollapsed)
			self.questTitle:SetText((self.questCollapsed and "▶ " or "▼ ") .. "演武试炼指南")
			return false
		end
		return true
	end)

	local qBodyH = S(154)
	self.questBody = Theme.CreateStyledPanel(mapX, qY + qHdrH + 1, mapBoxW, qBodyH, self.root, Theme.Colors.panelBg, Theme.Colors.steelBorder)
	local lines = {
		{ text = "[主线] 演武与 UI 交互测试", col = Theme.Colors.textGold, bold = true },
		{ text = "• 1~6 / R / F：释放主技能", col = Theme.Colors.textPrimary },
		{ text = "• Q / E / C / V：药剂与清CD", col = Theme.Colors.textPrimary },
		{ text = "• O 键：武器环形轮盘(GTA/RDR)", col = Theme.Colors.cyanHighlight },
		{ text = "• 右上星盘：沿圆环拖动调昼夜", col = Theme.Colors.cyanHighlight },
		{ text = "• Tab 切换目标 / 右键旋转", col = Theme.Colors.textSecondary },
		{ text = "• WASD 移动 / H 隐藏UI", col = Theme.Colors.textSecondary },
	}
	self.questGoalLabel = nil
	for idx, ln in ipairs(lines) do
		local ly = S(6) + (idx - 1) * S(20)
		local lbl = Theme.CreateShadowLabel(ln.text, S(8), ly, mapBoxW - S(16), S(18), self.questBody, LABEL_LEFT | LABEL_MIDDLE, 0.66, ln.col, ln.bold)
		if idx == 1 then self.questGoalLabel = lbl end
	end

	return self
end

--- 同步实时坐标、FPS 与施法计次
---@param px number
---@param pz number
---@param fps integer
---@param castCount integer
function TopRightPanel:Sync(px, pz, fps, castCount)
	self.coordLabel:SetText(string.format("(%.1f, %.1f)", px, pz))
	self.fpsLabel:SetText(tostring(fps) .. " FPS")
	if self.questGoalLabel then
		self.questGoalLabel:SetText(string.format("[主线] 演武施法测试 (%d 次)", castCount))
	end
end

--- 整体显隐
---@param hide boolean
function TopRightPanel:SetHidden(hide)
	self.headerPanel:SetHidden(hide)
	self.radarPanel:SetHidden(hide)
	for _, b in ipairs(self.sysButtons) do b:SetHidden(hide) end
	self.questHeader:SetHidden(hide)
	self.questBody:SetHidden(hide or self.questCollapsed)
end

return TopRightPanel

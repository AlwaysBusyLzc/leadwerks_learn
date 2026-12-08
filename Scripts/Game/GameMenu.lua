import "CustomEvents.lua"

---@param event Event
function LinkButton_ProcessEvent(event, extra)
	if event.id == EVENT_MOUSEENTER then
		local widget = Widget(event.source)
		widget:SetColor(1,1,1,1, WIDGETCOLOR_FOREGROUND, 100)
		return false		
	elseif event.id == EVENT_MOUSELEAVE then
		local widget = Widget(event.source)
		widget:SetColor(1,1,1,0.8, WIDGETCOLOR_FOREGROUND, 500)
		return false
	elseif event.id == EVENT_MOUSEDOWN then
		EmitEvent(EVENT_WIDGETACTION, Widget(event.source))
		return false
	end
	return true
end

--EVENT_CHANGELEVEL = 10001

---@param name string
---@param x integer
---@param y integer
---@param width integer
---@param height integer
---@param parent Widget
---@param style integer
function CreateLinkButton(name, x, y, width, height, parent, style)	
	if style == nil then style = LABEL_DEFAULT end
	local widget = CreateLabel(name, x, y, width, height, parent, style)
	widget:SetColor(1,1,1,0.8, WIDGETCOLOR_FOREGROUND)
	ListenEvent(EVENT_MOUSEENTER, widget, LinkButton_ProcessEvent)
	ListenEvent(EVENT_MOUSELEAVE, widget, LinkButton_ProcessEvent)	
	ListenEvent(EVENT_MOUSEDOWN, widget, LinkButton_ProcessEvent)
	return widget
end

---@param event Event
function ScrollPanel_ProcessEvent(event, scrollpanel)
	if event.id == EVENT_WIDGETACTION then
		if event.source == scrollpanel.slider then
			scrollpanel.innerpanel:SetShape(scrollpanel.innerpanel.position.x, -event.data, scrollpanel.innerpanel.size.x, scrollpanel.innerpanel.size.y)
		end
		return false
	end
	return true
end

---@param name string
---@param x integer
---@param y integer
---@param width integer
---@param height integer
---@param parent Widget
function CreateScrollPanel(x, y, width, height, parent)	
	local sw = 20
	local base = CreatePanel(x, y, width, height, parent)
	base:SetColor(0,0,0,0)
	local widget = CreatePanel(0,0, width - sw + 1, height, base, PANEL_BORDER)
	widget:SetColor((widget:GetColor(WIDGETCOLOR_SUNKEN) + widget:GetColor(WIDGETCOLOR_BACKGROUND)) * 0.5)--Darker, but not too dark
	widget:SetLayout(1,1,1,1)
	local slider = CreateSlider(width - sw, 0, sw, height, base, SLIDER_SCROLLBAR | SLIDER_VERTICAL)
	slider:SetLayout(0,1,1,1)
	local size = widget:ClientSize()
	local child = CreatePanel(0, 0, size.x, size.y, widget)
	child:SetLayout(1,1,1,0)
	child:SetColor(0,0,0,0)
	local scrollpanel = {}
	scrollpanel.base = base
	scrollpanel.slider = slider
	scrollpanel.innerpanel = child
	scrollpanel.frame = widget
	ListenEvent(EVENT_WIDGETACTION, slider, ScrollPanel_ProcessEvent, scrollpanel)
	
	--Resets the scrolling state of the panel
	function scrollpanel:Reset()
		self.slider:SetValue(0)
		EmitEvent(EVENT_WIDGETACTION, self.slider, 0)
	end
	
	--Adjusts the layout and range of the slider and frame panel
	function scrollpanel:UpdateHeight()
		local n
		local indent
		local maxy
		for n = 1, #self.innerpanel.kids do
			if n == 1 then
				indent = self.innerpanel.kids[n].position.y
				maxy = self.innerpanel.kids[n].position.y + self.innerpanel.kids[n].size.y
			else
				indent = Min(indent, self.innerpanel.kids[n].position.y)
				maxy = Max(maxy, self.innerpanel.kids[n].position.y + self.innerpanel.kids[n].size.y)
			end
		end
		indent = 0
		local framey = self.frame:ClientSize().y
		local h = maxy + indent + 4 * self.base:GetInterface():GetScale()
		local inc = 10 * self.frame:GetInterface():GetScale()
		local w = self.base:ClientSize().x
		if h > framey then
			self.slider:SetRange(framey, h, inc)
			self.slider:SetHidden(false)
			w = self.slider.position.x + 1
			self.frame:SetShape(0, 0, self.slider.position.x + 1, self.slider.size.y)
		else
			self.frame:SetShape(0, 0, self.base:ClientSize().x, self.base:ClientSize().y)
			self.slider:SetHidden(true)
		end
		self.innerpanel:SetShape(self.innerpanel.position.x, self.innerpanel.position.y, self.innerpanel.size.x, h)
	end
	
	return scrollpanel
end

-- The game parameter must be a table with the fields window, framebuffer, and world
---@param game table
function CreateGameMenu(game)
	
	---@class menu GameMenu
	local menu = {}
	local sz = 14
	local h = 24
	local lh = 16
	local x = 8
	local y = 8
	local bw = 72
	local bh = 32
	local cw = 160
	local spacing = 40
	local videopanel 
	local font = LoadFont("Fonts/arial.ttf")
	if font == nil then return nil end	
	local lw = 150
	local linkbuttonscale = 1.75
	
	menu.game = game
	menu.posteffects = {}
	menu.ui = CreateInterface(game.world, font, game.framebuffer.size)	
	menu.ui.background:SetColor(0,0,0,0.5)
	menu.defaultdpiscale = game.window.display.scale
	
	--Menu logo
    local logopath = "Icons/menulogo.svg"
    local icon = LoadIcon(logopath)
    if icon then
        local size = 220
        local scale = size / icon.size.x
        menu.logopanel = CreatePanel(0, 0, size, 100, menu.ui.background)
        menu.logopanel:SetColor(0, 0, 0, 0)
        menu.logopanel:SetIcon(icon, PIXMAP_CENTER, scale)
    end
	
	--Main buttons
	menu.newgamebutton = CreateLinkButton("New Game", 0, 0, lw, 40, menu.ui.background, LABEL_MIDDLE)
	menu.newgamebutton:SetFontScale(linkbuttonscale)
	menu.optionsbutton = CreateLinkButton("Options", 0, 50, lw, 40, menu.ui.background, LABEL_MIDDLE)
	menu.optionsbutton:SetFontScale(linkbuttonscale)
	menu.quitbutton = CreateLinkButton("Quit", 0, 100, lw, 40, menu.ui.background, LABEL_MIDDLE)
	menu.quitbutton:SetFontScale(linkbuttonscale)
	
	--Quit Dialog
	menu.quitpanel = CreatePanel(0,0,300,120,menu.ui.background,PANEL_BORDER)
	local label = CreateLabel("Are you sure you want to quit?", 0, 20, menu.quitpanel:ClientSize().x, 30, menu.quitpanel, LABEL_CENTER)
	label:SetLayout(1,1,1,0)
	menu.okquitbutton = CreateButton("Yes", menu.quitpanel:ClientSize().x * 0.5 - bw - 12, 70, bw, bh, menu.quitpanel, BUTTON_OK)
	menu.cancelquitbutton = CreateButton("No", menu.quitpanel:ClientSize().x * 0.5 + 12, 70, bw, bh, menu.quitpanel, BUTTON_CANCEL)
	
	--Options Dialog
	menu.optionspanel = CreatePanel(0, 0, 430, 522, menu.ui.background, PANEL_BORDER)
	sz = menu.optionspanel:ClientSize()
	menu.tabber = CreateTabber(8, 8, sz.x - 16, sz.y - 16 - 38, menu.optionspanel)
	menu.tabber:SetLayout(1,1,1,1)
	menu.tabber:AddItem("Options", true)
	
	menu.okbutton = CreateButton("Apply", sz.x - bw * 2 - 4 - 8, sz.y - bh - 4, bw, bh, menu.optionspanel, BUTTON_OK)
	menu.okbutton:SetLayout(0,1,0,1)
	
	menu.cancelbutton = CreateButton("Close", sz.x - bw - 8, sz.y - bh - 4, bw, bh, menu.optionspanel)
	menu.cancelbutton:SetLayout(0,1,0,1)
	
	sz = menu.tabber:ClientSize()
	
	y = x
	local scrollpanel = CreateScrollPanel(8,8,sz.x - 16, sz.y - 16, menu.tabber)
	scrollpanel.base:SetLayout(1,1,1,1)
	scrollpanel.frame:SetLayout(1,1,1,1)
	menu.videopanel = scrollpanel.innerpanel
	menu.optionsscrollpanel = scrollpanel
	
	sz = menu.videopanel:ClientSize()
	
	CreateLabel("Screen Resolution", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	--y = y + 22
	menu.resolutionlist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.resolutionlist:SetLayout(1,1,1,0)
	
	local n
	for n = 1, #game.window.display.graphicsmodes do
		menu.resolutionlist:AddItem(tostring(game.window.display.graphicsmodes[n].x).." x "..tostring(game.window.display.graphicsmodes[n].y))
	end
	menu.resolutionlist:SelectItem(1)
	y = y + spacing
	
	CreateLabel("Fullscreen", x, y, sz.x - 2 * x, h, menu.videopanel)
	menu.fullscreenbutton = CreateButton("Disabled", x + cw, y, sz.x - 2 * x - cw, h, menu.videopanel, BUTTON_CHECKBOX)
	y = y + 32
	
	CreateLabel("Display Scale", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.dpilist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.dpilist:SetLayout(1,1,1,0)
	menu.dpilist:AddItem("Auto", true)
	menu.dpilist:AddItem("100%")
	menu.dpilist:AddItem("125%")
	menu.dpilist:AddItem("150%")
	menu.dpilist:AddItem("175%")
	menu.dpilist:AddItem("200%")
	y = y + spacing
	
	CreateLabel("MSAA", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.msaalist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.msaalist:SetLayout(1,1,1,0)
	menu.msaalist:AddItem("Disabled", true)
	menu.msaalist:AddItem("2x")
	menu.msaalist:AddItem("4x")
	menu.msaalist:AddItem("8x")
	--menu.msaalist:AddItem("16x")
	--menu.msaalist:AddItem("32x")
	y = y + spacing
	
	CreateLabel("Texture Anisotropy", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.anisotropylist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.anisotropylist:SetLayout(1,1,1,0)
	menu.anisotropylist:AddItem("1x", true)
	menu.anisotropylist:AddItem("2x")
	menu.anisotropylist:AddItem("4x")
	menu.anisotropylist:AddItem("8x")
	--menu.anisotropylist:AddItem("16x")
	--menu.anisotropylist:AddItem("32x")
	y = y + spacing + 4
	
	CreateLabel("Shadow Quality", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.shadowqualitylist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.shadowqualitylist:SetLayout(1,1,1,0)
	menu.shadowqualitylist:AddItem("Low")
	menu.shadowqualitylist:AddItem("Medium", true)
	menu.shadowqualitylist:AddItem("High")
	y = y + spacing + 4
	
	CreateLabel("Tessellation", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.tessellationlist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.tessellationlist:SetLayout(1,1,1,0)
	menu.tessellationlist:AddItem("Disabled", true)
	menu.tessellationlist:AddItem("Low")
	menu.tessellationlist:AddItem("Medium")
	menu.tessellationlist:AddItem("High")
	y = y + spacing + 4
	
	CreateLabel("Screen-space Reflection", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.ssrbutton = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.ssrbutton:AddItem("Disabled", true)
	menu.ssrbutton:AddItem("Low")
	menu.ssrbutton:AddItem("Medium")
	menu.ssrbutton:AddItem("High")
	y = y + spacing + 4
	
	CreateLabel("Terrain resolution", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.terrainresolutionlist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.terrainresolutionlist:SetLayout(1,1,1,0)
	menu.terrainresolutionlist:AddItem("512x512")
	menu.terrainresolutionlist:AddItem("1024x1024", true)
	menu.terrainresolutionlist:AddItem("2048x2048")
	--menu.terrainresolutionlist:AddItem("4096x4096")
	y = y + spacing + 4

	CreateLabel("Terrain clipmaps", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.clipmapcountlist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.clipmapcountlist:SetLayout(1,1,1,0)
	menu.clipmapcountlist:AddItem("3")
	menu.clipmapcountlist:AddItem("4", true)
	menu.clipmapcountlist:AddItem("5")
	menu.clipmapcountlist:AddItem("6")
	y = y + spacing + 4

	CreateLabel("Clipmap area", x, y, sz.x - 2 * x, h, menu.videopanel, LABEL_MIDDLE)
	menu.clipmaparealist = CreateComboBox(x + cw, y, sz.x - 2 * x - cw, 32, menu.videopanel)
	menu.clipmaparealist:SetLayout(1,1,1,0)
	menu.clipmaparealist:AddItem("2 meters")
	menu.clipmaparealist:AddItem("4 meters")
	menu.clipmaparealist:AddItem("8 maters", true)
	menu.clipmaparealist:AddItem("16 maters")
	y = y + spacing + 4
	
	CreateLabel("Terrain Shadows", x, y, sz.x - 2 * x, lh, menu.videopanel)
	menu.terrainshadowsbutton = CreateButton("Disabled", x + cw, y, bw, lh, menu.videopanel, BUTTON_CHECKBOX)
	y = y + 32
	
	CreateLabel("Vertical Sync", x, y, sz.x - 2 * x, h, menu.videopanel)
	menu.vsyncbutton = CreateButton("Disabled", x + cw, y, sz.x - 2 * x - cw, h, menu.videopanel, BUTTON_CHECKBOX)
	y = y + 32
	
	CreateLabel("Refraction", x, y, sz.x - 2 * x, lh, menu.videopanel)
	menu.refractionbutton = CreateButton("Disabled", x + cw, y, bw, lh, menu.videopanel, BUTTON_CHECKBOX)
	y = y + 32
	
	menu.maxy = y
	
	scrollpanel:UpdateHeight()
	menu.optionspanel:SetHidden(true)
	menu.quitpanel:SetHidden(true)
	menu.optionspanelsize = menu.optionspanel.size

	function menu:SetHidden(hide)
		self.ui.background:SetHidden(hide)
		if hide then
			self.optionspanel:SetHidden(true)
		end
	end
	
	function menu:GetHidden()
		return self.ui.background:GetHidden()
	end
	
	function menu:AddPostEffect(name, file, default)
		local t = {}
		t.name = name
		t.file = file
		
		if istable(self.game.settings.video) == false then self.game.settings.video = {} end
		if istable(self.game.settings.video.posteffects) == false then self.game.settings.video.posteffects = {} end
		
		if isboolean(default) and default == true then
			if isboolean(self.game.settings.video.posteffects[name]) == false then
				self.game.settings.video.posteffects[name] = true
			end
		end
		
		local scale = self.ui:GetScale()
		local x = 8 * scale
		local y = 0
		for n = 1, #self.videopanel.kids do
			y = Max(y, self.videopanel.kids[n].position.y + self.videopanel.kids[n].size.y)
		end
		y = y + 16 * scale
		
		CreateLabel(t.name, x, y, sz.x - 2 * x, lh * scale, menu.videopanel)
		t.widget = CreateButton("Disabled", x + cw * scale, y, bw * scale, lh * scale, self.videopanel, BUTTON_CHECKBOX)
		self.maxy = self.maxy + 32 * scale
		
		ListenEvent(EVENT_WIDGETACTION, t.widget, self.EvaluateEvent, self)
		
		table.insert(self.posteffects, t)
		
		self.optionsscrollpanel:UpdateHeight()
	end			
	
	---@param event Event
	function menu:UpdateLayout()
		local scale = self.ui:GetScale()
		
		--Position options dialog
		local x,y,w,h
		local parent = self.optionspanel.parent
		w = self.optionspanelsize.x * scale
		h = self.optionspanelsize.y * scale
		w = Min(w, self.ui.background.size.x)
		h = Min(h, self.ui.background.size.y)
		x = (parent.size.x - w) / 2
		y = (parent.size.y - h) / 2
		self.optionspanel:SetShape(x, y, w, h)
		
		--Position quit dialog
		w = self.quitpanel.size.x
		h = self.quitpanel.size.y
		x = (parent.size.x - w) / 2
		y = (parent.size.y - h) / 2
		self.quitpanel:SetShape(x, y, w, h)
		
		--Position link buttons
		local sz = self.newgamebutton.size
		local spacing = 40 * scale
		x = self.ui.background.size.x * 0.1
		y = self.ui.background.size.y * 0.5 - sz.y * 0.5 - spacing	
		if self.logopanel then
			self.logopanel:SetShape(x, y - self.logopanel.size.y, self.logopanel.size.x, self.logopanel.size.y)
		end
		self.newgamebutton:SetShape(x, y, sz.x, sz.y)
		y = y + spacing
		self.optionsbutton:SetShape(x, y, sz.x, sz.y)
		y = y + spacing
		self.quitbutton:SetShape(x, y, sz.x, sz.y)
		
		return true
	end
	
	function menu.PassEvent(event, menu)
		if event.id == EVENT_KEYDOWN and event.data == KEY_ESCAPE then
			if menu:GetHidden() then
				menu:SetHidden(false)
				menu.game.world:Pause()
			else
				menu:SetHidden(true)				
				menu.game.world:Resume()
			end
		end
		menu.ui:ProcessEvent(event)
		return true
	end
	
	function menu:UpdateSettings()
		
		--Get window resolution
		local w = self.game.window.size.x
		local h = self.game.window.size.y
		local s = tostring(w).." x "..tostring(h)
		local n
		self.resolutionlist:SelectItem(0)
		for n = 1, #self.resolutionlist.items do
			if self.resolutionlist.items[n].text == s then
				self.resolutionlist:SelectItem(n)
				break
			end
		end
		if (self.game.window.style & WINDOW_FULLSCREEN) ~= 0 then
			self.fullscreenbutton:SetState(true)
			self.fullscreenbutton:SetText("Enabled")
		else
			self.fullscreenbutton:SetState(false)
			self.fullscreenbutton:SetText("Disabled")			
		end
		
		self.vsyncbutton:SetState(true)
		if istable(self.game.settings) then			
			if istable(self.game.settings.video) then
				
				if isboolean(self.game.settings.video.vsync) then self.vsyncbutton:SetState(self.game.settings.video.vsync) end
				if isboolean(self.game.settings.video.refraction) then self.refractionbutton:SetState(self.game.settings.video.refraction) end
				if isnumber(self.game.settings.video.ssr) and self.game.settings.video.ssr >= 0 and self.game.settings.video.ssr < 3 then self.ssrbutton:SelectItem(self.game.settings.video.ssr + 1) end
				if isboolean(self.game.settings.video.terrainshadows) then self.terrainshadowsbutton:SetState(self.game.settings.video.terrainshadows) end					
				if isnumber(self.game.settings.video.tessellation) then self.tessellationlist:SelectItem(self.game.settings.video.tessellation) end
				
				local dpiscale = self.game.settings.video.dpiscale
				if isuserdata(self.game.commandline) and isboolean(self.game.commandline.devmode) and self.game.commandline.devmode == true then dpiscale = nil end-- Set to nil if in devmode
				if isnumber(dpiscale) then
					if dpiscale == 1 then
						self.dpilist:SelectItem(2)
					elseif dpiscale == 1.25 then
						self.dpilist:SelectItem(3)
					elseif piscale == 1.5 then
						self.dpilist:SelectItem(4)
					elseif dpiscale == 1.75 then
						self.dpilist:SelectItem(5)
					elseif dpiscale == 2 then
						self.dpilist:SelectItem(6)
					end
				end
				
				if isnumber(self.game.settings.video.msaa) then
					if self.game.settings.video.msaa == 1 then
						self.msaalist:SelectItem(Min(1, #self.msaalist.items))
					elseif self.game.settings.video.msaa == 2 then
						self.msaalist:SelectItem(Min(2, #self.msaalist.items))
					elseif self.game.settings.video.msaa == 4 then
						self.msaalist:SelectItem(Min(3, #self.msaalist.items))
					elseif self.game.settings.video.msaa == 8 then
						self.msaalist:SelectItem(Min(4, #self.msaalist.items))
					elseif self.game.settings.video.msaa == 16 then
						self.msaalist:SelectItem(Min(5, #self.msaalist.items))
					elseif self.game.settings.video.msaa == 32 then
						self.msaalist:SelectItem(Min(6, #self.msaalist.items))	
					end
				end
				
				if isnumber(self.game.settings.video.textureanisotropy) then
					if self.game.settings.video.textureanisotropy == 1 then
						self.anisotropylist:SelectItem(Min(1, #self.anisotropylist.items))
					elseif self.game.settings.video.textureanisotropy == 2 then
						self.anisotropylist:SelectItem(Min(2, #self.anisotropylist.items))
					elseif self.game.settings.video.textureanisotropy == 4 then
						self.anisotropylist:SelectItem(Min(3, #self.anisotropylist.items))
					elseif self.game.settings.video.textureanisotropy == 8 then
						self.anisotropylist:SelectItem(Min(4, #self.anisotropylist.items))
					elseif self.game.settings.video.textureanisotropy == 16 then
						self.anisotropylist:SelectItem(Min(5, #self.anisotropylist.items))
					elseif self.game.settings.video.textureanisotropy == 32 then
						self.anisotropylist:SelectItem(Min(6, #self.anisotropylist.items))	
					end
				end
				
				if isnumber(self.game.settings.video.shadowquality) then
					if self.game.settings.video.shadowquality == 0.5 then
						self.shadowqualitylist:SelectItem(1)
					elseif self.game.settings.video.shadowquality == 1 then
						self.shadowqualitylist:SelectItem(2)
					elseif self.game.settings.video.shadowquality == 2 then
						self.shadowqualitylist:SelectItem(3)	
					end
				end
				
			end
		end
		
		if istable(self.game.settings.video) and istable(self.game.settings.video.posteffects) then
			local n, k, v
			for n = 1, #self.posteffects do
				self.posteffects[n].widget:SetState(false)
				self.posteffects[n].widget:SetText("Disabled")
				for k, v in pairs(self.game.settings.video.posteffects) do
					if v == true and k == self.posteffects[n].name then
						self.posteffects[n].widget:SetState(true)
						self.posteffects[n].widget:SetText("Enabled")
						break
					end
				end
			end
		end
		
		if self.vsyncbutton:GetState() == WIDGETSTATE_SELECTED then self.vsyncbutton:SetText("Enabled") else self.vsyncbutton:SetText("Disabled") end
		if self.refractionbutton:GetState() == WIDGETSTATE_SELECTED then self.refractionbutton:SetText("Enabled") else self.refractionbutton:SetText("Disabled") end
		if self.terrainshadowsbutton:GetState() == WIDGETSTATE_SELECTED then self.terrainshadowsbutton:SetText("Enabled") else self.terrainshadowsbutton:SetText("Disabled") end
		if self.fullscreenbutton:GetState() == WIDGETSTATE_SELECTED then self.fullscreenbutton:SetText("Enabled") else self.fullscreenbutton:SetText("Disabled") end	
	end
	
	function menu:ApplySettings()
		if not istable(self.game.settings) then self.game.settings = {} end
		if not istable(self.game.settings.video) then self.game.settings.video = {} end
		
		self.game.settings.video.vsync = self.vsyncbutton:GetState() == WIDGETSTATE_SELECTED
		
		--Texture anisotropy
		local i = self.anisotropylist:GetSelectedItem()
		if i > 0 then
			self.game.settings.video.textureanisotropy = 2 ^ (i - 1)
			SetAnisotropicFilter(self.game.settings.video.textureanisotropy)
		end
		
		--MSAA
		local i = self.msaalist:GetSelectedItem()
		if i > 0 then
			self.game.settings.video.msaa = 2 ^ (i - 1)
		end
		
		--Refraction
		self.game.settings.video.refraction = self.refractionbutton:GetState() == WIDGETSTATE_SELECTED
		
		--SSR
		self.game.settings.video.ssr = self.ssrbutton:GetSelectedItem() - 1
		
		--Terrain clipmap resolution
		i = self.terrainresolutionlist:GetSelectedItem()
		if i == 1 then self.game.settings.video.clipmapsize = 512 end
		if i == 2 then self.game.settings.video.clipmapsize = 1024 end
		if i == 3 then self.game.settings.video.clipmapsize = 2048 end
		if i == 4 then self.game.settings.video.clipmapsize = 4096 end
		
		--Terrain clipmap area
		i = self.clipmaparealist:GetSelectedItem()
		if i == 1 then self.game.settings.video.clipmaparea = 2 end
		if i == 2 then self.game.settings.video.clipmaparea = 4 end
		if i == 3 then self.game.settings.video.clipmaparea = 8 end
		if i == 4 then self.game.settings.video.clipmaparea = 16 end
		
		--Terrain clipmap count
		i = self.clipmapcountlist:GetSelectedItem()
		if i == 1 then self.game.settings.video.clipmapcount = 3 end
		if i == 2 then self.game.settings.video.clipmapcount = 4 end
		if i == 3 then self.game.settings.video.clipmapcount = 5 end
		if i == 4 then self.game.settings.video.clipmapcount = 6 end
		
		--Terrain shadows
		self.game.settings.video.terrainshadows = self.terrainshadowsbutton:GetState() == WIDGETSTATE_SELECTED
		local entities = menu.game.world:GetEntities()
		local n
		for n = 1, #entities do
			local terrain = Terrain(entities[n])
			if terrain then terrain:SetShadows(self.game.settings.video.terrainshadows) end
		end
		
		--Shadow quality
		i = self.shadowqualitylist:GetSelectedItem()
		if i == 1 then
			self.game.settings.video.shadowquality = 0.5
		elseif i == 2 then
			self.game.settings.video.shadowquality = 1
		elseif i == 3 then
			self.game.settings.video.shadowquality = 2
		end
		if isnumber(self.game.settings.video.shadowquality) then self.game.world:SetShadowQuality(self.game.settings.video.shadowquality) end
		
		--Tessellation
		i = self.tessellationlist:GetSelectedItem()
		self.game.settings.video.tessellation = i
		
		--Change window resolution
		if self.resolutionlist:GetSelectedItem() > 0 then
			local newfullscreenmode = self.fullscreenbutton:GetState() == WIDGETSTATE_SELECTED
			local oldfullscreenmode = (self.game.window.style & WINDOW_FULLSCREEN) ~= 0
			local i = self.resolutionlist:GetSelectedItem()
			local s = self.resolutionlist.items[i].text
			local sarr = Split(s, " x ")
			local w = tonumber(sarr[1])
			local h = tonumber(sarr[2])
			if w ~= self.game.window.size.x or h ~= self.game.window.size.y or newfullscreenmode ~= oldfullscreenmode then
				local style = WINDOW_CENTER | WINDOW_TITLEBAR
				if self.fullscreenbutton:GetState() == WIDGETSTATE_SELECTED then style = style | WINDOW_FULLSCREEN end
				local newwindow = CreateWindow(self.game.window.text, self.game.window.position.x, self.game.window.position.y, w, h, self.game.window.display, style)
				if newwindow then
					self.game.window:SetHidden(true)
					self.game.window = newwindow
					self.game.framebuffer = CreateFramebuffer(self.game.window)
					self.ui:SetSize(self.game.framebuffer.size)				
					self.game.settings.video.windowsize = {}
					self.game.settings.video.windowsize[1] = self.game.window.size.x
					self.game.settings.video.windowsize[2] = self.game.window.size.y
					self.game.settings.video.fullscreen = (self.game.window.style & WINDOW_FULLSCREEN) ~= 0
				end
			end
		end
		
		--DPI Scaling
		i = self.dpilist:GetSelectedItem()
		self.game.settings.video.dpiscale = i
		if i == 1 then
			self.game.settings.video.dpiscale = nil
		elseif i == 2 then
			self.game.settings.video.dpiscale = 1
		elseif i == 3 then
			self.game.settings.video.dpiscale = 1.25
		elseif i == 4 then
			self.game.settings.video.dpiscale = 1.5
		elseif i == 5 then
			self.game.settings.video.dpiscale = 1.75			
		elseif i == 6 then
			self.game.settings.video.dpiscale = 2
		end		
		if isnumber(self.game.settings.video.dpiscale) then
			self.ui:SetScale(self.game.settings.video.dpiscale)
		else
			self.ui:SetScale(self.defaultdpiscale)
		end
		
		self:UpdateLayout()
		self.optionsscrollpanel:UpdateHeight()
		
		local n
		self.game.settings.video.posteffects = {}
		for n = 1, #self.posteffects do
			self.game.settings.video.posteffects[self.posteffects[n].name] = (self.posteffects[n].widget:GetState() == WIDGETSTATE_SELECTED)
		end
		
		self:ApplyCameraSettings()
	end
	
	--Apply settings to scene cameras
	function menu:ApplyCameraSettings()
		local n
		local entities = self.game.world:GetEntities()
		for n = 1, #entities do
			local camera = Camera(entities[n])
			if camera then
				if camera:GetRenderTarget() == nil and not camera:GetHidden() and camera:GetProjectionMode() == PROJECTION_PERSPECTIVE then
					
					if istable(self.game.settings) and istable(self.game.settings.video) then
						
						if isnumber(self.game.settings.video.msaa) then
							camera:SetMsaa(self.game.settings.video.msaa)
						end
						
						if isnumber(self.game.settings.video.clipmapsize) and isnumber(self.game.settings.video.clipmapcount) and isnumber(self.game.settings.video.clipmaparea) then
							camera:SetTerrainClipmaps(self.game.settings.video.clipmapsize, self.game.settings.video.clipmaparea, self.game.settings.video.clipmapcount)
						end
						
						if isnumber(self.game.settings.video.tessellation) then
							local tess = 0
							if self.game.settings.video.tessellation == 2 then
								tess = 8
							elseif self.game.settings.video.tessellation == 3 then
								tess = 4
							elseif self.game.settings.video.tessellation == 4 then
								tess = 2
							end
							camera:SetTessellation(tess)
						end
						
						if isboolean(self.game.settings.video.refraction) then
							camera:SetRefraction(self.game.settings.video.refraction)
						end
						
						if isnumber(self.game.settings.video.ssr) then							
							if self.game.settings.video.ssr == 1 then
								camera:SetSsr(true, 0.5 * camera:GetUpscaling(), 0.02, 1.2, 50, false)
							elseif self.game.settings.video.ssr == 2 then
								camera:SetSsr(true, 0.75 * camera:GetUpscaling(), 0.01, 1.1, 100, false)
							elseif self.game.settings.video.ssr == 3 then
								camera:SetSsr(true, 1.0 * camera:GetUpscaling(), 0.005, 1.05, 200, true)
							else
								camera:SetSsr(false)
							end							
						end
						
						camera:ClearPostEffects()
						if istable(self.game.settings.video.posteffects) then							
							local k, v
							for k, v in pairs(self.game.settings.video.posteffects) do
								if isstring(k) and isboolean(v) and v == true then
									local n
									for n = 1, #self.posteffects do
										if self.posteffects[n].name == k then
											local fx = LoadPostEffect(self.posteffects[n].file)
											if fx then
												camera:AddPostEffect(fx)
											end
										end
									end
								end
							end
						end
					
					end
				end
			end
		end
	end
	
	function menu.EvaluateEvent(event, menu)
		if event.id == EVENT_WIDGETACTION then
			
			if event.source == menu.fullscreenbutton or event.source == menu.vsyncbutton or event.source == menu.ssrbutton or event.source == menu.vsyncbutton or event.source == menu.terrainshadowsbutton or event.source == menu.refractionbutton then
				local widget = Widget(event.source)
				if event.data == 1 then
					widget:SetText("Enabled")
				else
					widget:SetText("Disabled")					
				end
				return false
				
			elseif event.source == menu.okbutton then
				menu.optionspanel:SetHidden(true)
				menu:ApplySettings()
				return false
				
			elseif event.source == menu.cancelbutton then
				menu.optionspanel:SetHidden(true)
				return false
				
			elseif event.source == menu.optionsbutton then
				menu.optionsscrollpanel:Reset()
				menu:UpdateSettings()
				menu.optionspanel:SetHidden(false)
				menu.quitpanel:SetHidden(true)
				return false
				
			elseif event.source == menu.newgamebutton then
				menu.ui.background:SetHidden(true)
				menu.optionspanel:SetHidden(true)
				menu.quitpanel:SetHidden(true)				
				menu.newgamebutton:SetColor(1,1,1,0.8)
				if menu.newgamebutton.text == "New Game" then
					EmitEvent(EVENT_CHANGELEVEL)
				else
					menu.game.world:Resume()
				end
				return false
				
			elseif event.source == menu.quitbutton then
				menu.optionspanel:SetHidden(true)
				menu.quitpanel:SetHidden(false)
				return false
				
			elseif event.source == menu.okquitbutton then
				EmitEvent(EVENT_QUIT)
				return false
			
			elseif event.source == menu.cancelquitbutton then
				menu.quitpanel:SetHidden(true)
				return false
				
			elseif event.source == menu.quitbutton then
				menu.quitpanel:SetHidden(false)
				return false
				
			end
		end
		local n
		for n = 1, #menu.posteffects do
			if event.source == menu.posteffects[n].widget then
				if event.data == 1 then
					menu.posteffects[n].widget:SetText("Enabled")
				else
					menu.posteffects[n].widget:SetText("Disabled")					
				end
			end
		end
		return true
	end
	
	--Update the interface when any of these events occur
	ListenEvent(EVENT_MOUSEMOVE, nil, menu.PassEvent, menu)
	ListenEvent(EVENT_MOUSEDOWN, nil, menu.PassEvent, menu)
	ListenEvent(EVENT_MOUSEUP, nil, menu.PassEvent, menu)
	ListenEvent(EVENT_MOUSEWHEEL, nil, menu.PassEvent, menu)
	ListenEvent(EVENT_KEYDOWN, nil, menu.PassEvent, menu)
	ListenEvent(EVENT_KEYUP, nil, menu.PassEvent, menu)
	--ListenEvent(EVENT_KEYREPEAT, nil, menu.ProcessEvent, menu)
	
	--Update the UI layout each frame, if needed
	--ListenEvent(EVENT_WORLDRENDER, nil, menu.UpdateLayout, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.fullscreenbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.bloombutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.ssaobutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.ssrbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.volumetriclightingbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.refractionbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.okbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.cancelbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.newgamebutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.optionsbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.quitbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.okquitbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.cancelquitbutton, menu.EvaluateEvent, menu)
	ListenEvent(EVENT_WIDGETACTION, menu.terrainshadowsbutton, menu.EvaluateEvent, menu)
	
	if isuserdata(game.commandline) == false or isboolean(game.commandline.devmode) == false or game.commandline.devmode == false then-- Ignore window settings when dev mode is active
		if istable(game.settings) and istable(game.settings.video) and isnumber(game.settings.video.dpiscale) then
			menu.ui:SetScale(game.settings.video.dpiscale)
		else
			menu.ui:SetScale(game.window.display.scale)
		end
	else
		menu.ui:SetScale(game.window.display.scale)
	end
	menu:UpdateLayout()
	
	return menu
end
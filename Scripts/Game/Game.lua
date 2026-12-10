Game = {}
Game.name = "test3"

--You can change this file path if you like
Game.settingspath = GetPath(PATH_PROGRAMDATA).."/Leadwerks/Games/"..Game.name.."/settings.json"

----------------------------------------------------------
-- Load game settings from JSON file
----------------------------------------------------------

function Game:LoadSettings()
	
	--Reset all settings if commandline switch is found
	if isboolean(self.commandline["reset"]) and self.commandline["reset"] == true then
		self.settings = {}
		return true
	end
	
	self.settings = LoadTable(self.settingspath)
	if istable(self.settings) then		
		return true
	else
		self.settings = {}
		self.settings.video = {}
		self.settings.video.posteffects = {}
		return false
	end
	
end

----------------------------------------------------------
-- Save game settings to JSON file
----------------------------------------------------------

function Game:SaveSettings()
	if not istable(self.settings) then
		return false
	end
	local dir = ExtractDir(self.settingspath)
	if FileType(dir) ~= 2 then
		if not CreateDir(dir, true) then
			Print("Error: Failed to create folder \""..dir.."\"")
			return false
		end
	end
	return SaveTable(self.settings, self.settingspath)			
end

function Game:Initialize()

	self.commandline = CommandLine()
	
	self:LoadSettings()
	
	----------------------------------------------------------
	-- Create window
	----------------------------------------------------------
	
	local displays = GetDisplays()
	if #displays == 0 then
		Print("Error: No displays detected")
		return nil
	end
	
	local devmode = isboolean(self.commandline.devmode) == true and self.commandline.devmode == true
	local w
	local h
	local style = WINDOW_CENTER | WINDOW_TITLEBAR
	
	if devmode then
		w = 1280 * displays[1].scale
		h = 720 * displays[1].scale
	else
		if istable(self.settings.video) then
			if isboolean(self.settings.video.fullscreen) == false or self.settings.video.fullscreen == true then style = style | WINDOW_FULLSCREEN end
			if istable(self.settings.video.windowsize) and #self.settings.video.windowsize >= 2 then
				w = self.settings.video.windowsize[1]
				h = self.settings.video.windowsize[2]
			end
		else
			style = style | WINDOW_FULLSCREEN
		end
		
		--Default to 1080p if supported
		if w == nil then
			local n
			for n = 1, #displays[1].graphicsmodes do
				if displays[1].graphicsmodes[n].x == 1920 and displays[1].graphicsmodes[n].y == 1080 then
					w = 1920
					h = 1080
				end
			end
		end
		
		--Otherwise use native resolution
		if w == nil then
			local count = #displays[1].graphicsmodes
			w = displays[1].graphicsmodes[count].x
			h = displays[1].graphicsmodes[count].y
		end	
		
	end
	
	self.window = CreateWindow(self.name, 0, 0, w, h, displays[1], style)
	-- 当非原生分辨率全屏窗口创建失败时，依次回退至显示器原生分辨率全屏与居中窗口模式
	if not self.window then
		self.window = CreateWindow(self.name, 0, 0, displays[1].size.x, displays[1].size.y, displays[1], style)
	end
	if not self.window then
		local fallbackStyle = WINDOW_TITLEBAR | WINDOW_CENTER | WINDOW_RESIZABLE
		local fw = math.min(w or 1280, math.floor(displays[1].size.x * 0.85))
		local fh = math.min(h or 720, math.floor(displays[1].size.y * 0.85))
		self.window = CreateWindow(self.name, 0, 0, fw, fh, displays[1], fallbackStyle)
	end
	if not self.window then return false end
	self.window:Activate()
	
	----------------------------------------------------------
	-- Create framebuffer
	----------------------------------------------------------
	
	self.framebuffer = CreateFramebuffer(self.window)
	
	----------------------------------------------------------
	-- Create world
	----------------------------------------------------------
	
	self.world = CreateWorld()
	
	----------------------------------------------------------
	-- Create main menu
	----------------------------------------------------------
	
	--self.mainmenu = CreateMainMenu(self)
	
	return true
end

Game:Initialize()

return Game
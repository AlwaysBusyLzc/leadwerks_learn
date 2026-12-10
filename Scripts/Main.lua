local game = import("Game/Game.lua")
if not game then return end

import "Game/GameMenu.lua"

--Initialze Steam (optional)
Steamworks.Initialize()

--Create game menu
local mainmenu = CreateGameMenu(game)

-- 初始化默认最高画质配置（仅在首次未设置时写入）
if type(game.settings.video) ~= "table" then game.settings.video = {} end
if game.settings.video.kuban_quality_preset ~= true then
	game.settings.video.kuban_quality_preset = true
	game.settings.video.msaa = 4
	game.settings.video.textureanisotropy = 16
	game.settings.video.shadowquality = 2
	game.settings.video.tessellation = 4
	game.settings.video.ssr = 3
	game.settings.video.refraction = true
	game.settings.video.terrainshadows = false
	game.settings.video.clipmapsize = 2048
	game.settings.video.clipmaparea = 16
	game.settings.video.clipmapcount = 6
end
if SetAnisotropicFilter then SetAnisotropicFilter(game.settings.video.textureanisotropy or 16) end
if game.world and game.settings.video.shadowquality then
	game.world:SetShadowQuality(game.settings.video.shadowquality)
end

-- 按渲染顺序在选项菜单中注册高清后处理效果（默认全部启用最高画质）
mainmenu:AddPostEffect("SSAO HD", "Effects/SSAO HD.fx", true)
mainmenu:AddPostEffect("God Rays HD", "Effects/God Rays HD.fx", true)
mainmenu:AddPostEffect("Bloom", "Effects/Bloom.fx", true)
mainmenu:AddPostEffect("FXAA", "Effects/FXAA.fx", true)

--Load a map
if isstring(game.commandline["map"]) then
	local mapname = game.commandline["map"]
	if mapname ~= "" then
		game.scene = LoadScene(game.world, mapname)
		if game.scene then
			mainmenu:ApplyCameraSettings()
			mainmenu:SetHidden(true)
			game.window:SetCursor(CURSOR_NONE)
			mainmenu.newgamebutton:SetText("Resume Game")
		end
	end
end

--Start VR session if headset has been initialized
local hmd = GetHmd()
if hmd then hmd:Start(game.framebuffer) end

--Main loop
while true do
    
	--Check if any events are available
	while PeekEvent() do
		
		--Get the next event
		local event = WaitEvent()
		
		-- 切换场景（默认进入 20km kuban 海岛场景）
		if event.id == EVENT_CHANGELEVEL then
			local mapfile = "Maps/kuban.map"
			if #event.text > 0 then mapfile = event.text end
			game.scene = LoadScene(game.world, mapfile)
			if game.scene then
				mainmenu:ApplyCameraSettings()
				mainmenu:SetHidden(true)
				mainmenu.newgamebutton:SetText("Resume Game")
				game.world:Resume()
				game.window:FlushKeys()
				game.window:FlushMouse()
				game.window:SetCursor(CURSOR_NONE)
				hmd = GetHmd()
				if hmd ~= nil and hmd:GetState() == VRDEVICESTATE_INACTIVE then hmd:Start(game.framebuffer) end
			else
				mainmenu:SetHidden(false)
				game.window:SetCursor(CURSOR_DEFAULT)
			end
		
		--Exit the program if Alt + F4 is pressed
		elseif event.id == EVENT_QUIT then
			goto Exit
		
		--Exit the program when window is closed
		elseif event.id == EVENT_WINDOWCLOSE and event.source == game.window then
			goto Exit
		
		--Pause the game
		elseif event.id == EVENT_WORLDPAUSE then
			game.window:SetCursor(CURSOR_DEFAULT)
			
		--Resume the game
		elseif event.id == EVENT_WORLDRESUME then
			game.window:SetCursor(CURSOR_NONE)
			game.window:FlushKeys()
			game.window:FlushMouse()
			
		--Detect first rendered frame
		elseif event.id == EVENT_STARTRENDERER then
			if event.data == 1 then
				
				--Renderer initialized successfully
				Print(event.text)
				game.window:SetHidden(false)
				game.window:Activate()
				
			else
				
				--Renderer failed to initialize
				Print("Error: Failed to initialize renderer")
				Print(event.text)
				return
				
			end
		end
		
	end
	
    --Update the world
	if hmd ~= nil then
		game.world:SetAsyncPhysicsMode(false)
		game.world:Update(60, 0, 0, 4)--high-precision physics: exact solver with 4 substeps
	else
		game.world:Update()
	end
	
	--Update Steamworks (optional)
	Steamworks.Update()
	
    --Garbage collection step
    collectgarbage()
	
    --Render the world to the framebuffer
	local vsync = true
	if istable(game.settings.video) and isboolean(game.settings.video.vsync) then vsync = game.settings.video.vsync end
    game.world:Render(game.framebuffer, vsync)
end

::Exit::

game:SaveSettings()

Steamworks.Shutdown()
local game = import("Game/Game.lua")
if not game then return end

import "Game/GameMenu.lua"

--Initialze Steam (optional)
Steamworks.Initialize()

--Create game menu
local mainmenu = CreateGameMenu(game)

--Defien the post-processing effects we want to make visible in the options menu, in the order they should be added to the camera
mainmenu:AddPostEffect("Bloom", "Effects/Bloom.fx", false)
mainmenu:AddPostEffect("SSAO", "Effects/SSAO.fx", false)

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
		
		--Change the scene
		if event.id == EVENT_CHANGELEVEL then
			local mapfile = "Maps/start.map"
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
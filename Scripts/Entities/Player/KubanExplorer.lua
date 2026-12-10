---@class KubanExplorer : Entity
--- Kuban 海域场景主相机控制器：负责应用最高画质渲染管线配置、海空光照环境与自由航行/贴地探索控制。
KubanExplorer = {}

KubanExplorer.mousesmoothing = 1.2--"鼠标平滑"
KubanExplorer.mouselookspeed = 1.0--"视角灵敏度"
KubanExplorer.movespeed = 60.0--"基础移动速度（米/秒）"
KubanExplorer.walkmode = false--"贴地步行模式"
KubanExplorer.msaa = 4--"MSAA 采样倍率"

--- 6 座岛屿及全景的预设观景机位（位置与朝向点，海平面 y = 0）
local ISLAND_PRESETS = {
	-- 0: 20km 全海域高空俯瞰（同时覆盖 6 座岛屿）
	[0] = { pos = Vec3(0, 2600, -7800), target = Vec3(0, 60, 0), name = "20km 全海域全景" },
	-- 1: 1号岛 库班主岛（~5km，东南海湾上空俯瞰海浪、沙滩、椰林林坡与双峰）
	[1] = { pos = Vec3(-560, 62, -2640), target = Vec3(-1420, 75, -1720), name = "1号岛·库班主岛（5km）" },
	-- 2: 2号岛 塔曼长岛（~3.6km，西南沙嘴与梯田林坡）
	[2] = { pos = Vec3(2750, 52, 1650), target = Vec3(4300, 90, 2700), name = "2号岛·塔曼长岛（3.6km）" },
	-- 3: 3号岛 蓝湾双峰岛（~2.4km，马蹄形浅滩泻湖与双峰）
	[3] = { pos = Vec3(-3450, 45, 3150), target = Vec3(-4700, 75, 4100), name = "3号岛·蓝湾双峰岛（2.4km）" },
	-- 4: 4号岛 翠林台地岛（~1.5km，海崖台地与松林冠层）
	[4] = { pos = Vec3(3850, 42, -5250), target = Vec3(4800, 65, -4400), name = "4号岛·翠林台地岛（1.5km）" },
	-- 5: 5号岛 珊瑚沙洲岛（~950m，白金沙滩与椰林浅滩）
	[5] = { pos = Vec3(1050, 28, -1720), target = Vec3(1650, 22, -1100), name = "5号岛·珊瑚沙洲岛（950m）" },
	-- 6: 6号岛 灯塔岩礁屿（~500m，避风沙滩与岩礁山脊）
	[6] = { pos = Vec3(-1280, 24, 1520), target = Vec3(-1650, 22, 1950), name = "6号岛·灯塔岩礁屿（500m）" },
}

--- 应用最高画质世界环境、阴影、相机参数与高清后处理链
---@param self KubanExplorer
function KubanExplorer:ApplyHighestQuality()
	local world = self.world
	if not world then return end

	-- 纹理各向异性过滤与世界阴影倍率
	if SetAnisotropicFilter then SetAnisotropicFilter(16) end
	world:SetShadowQuality(2)
	world:SetIblIntensity(1.0)

	-- 绑定 Kuban 晴空海岸 HDR 立方体贴图与 IBL 环境光
	local sky = LoadTexture("Materials/Environment/KubanSky/skybox.dds")
	local diff = LoadTexture("Materials/Environment/KubanSky/diffuse.dds")
	local spec = LoadTexture("Materials/Environment/KubanSky/specular.dds")
	if sky then world:SetEnvironmentMap(sky, ENVIRONMENTMAP_BACKGROUND) end
	if diff then world:SetEnvironmentMap(diff, ENVIRONMENTMAP_DIFFUSE) end
	if spec then world:SetEnvironmentMap(spec, ENVIRONMENTMAP_SPECULAR) end

	-- 遍历场景实体：定位地形并开启地形阴影，校准方向光级联阴影距离
	local entities = world:GetEntities()
	for i = 1, #entities do
		local ent = entities[i]
		local terr = Terrain(ent)
		if terr then
			self.terrain = terr
			-- Leadwerks LoadScene 会将 Y 缩放烘焙进高度数据并把 Terrain:Scale 重置为 (1,1,1)，此处恢复 20km 水平尺度
			local tsc = terr:GetScale(true)
			if tsc.x < 2.0 then
				terr:SetScale(10.0, 1.0, 10.0)
			end
			-- 大地形采用地形法线精确自荫，关闭易在大尺度级联边缘产生硬块的 Terrain 自身投射阴影，保留树木/岩石精细投影
			terr:SetShadows(false)
			terr:SetLayerTextureMapping(4, 2)
		else
			local light = Light(ent)
			if light then
				light:SetShadowmapSize(2048)
				light:SetShadowCascadeDistance(60, 240, 900, 3200)
				light:SetRange(-2500, 2500)
			end
		end
	end

	-- 配置相机最高画质渲染特性
	local cam = Camera(self)
	if cam then
		cam:SetRange(1.2, 28000)
		cam:SetFov(65)
		local msaaSamples = tonumber(self.msaa) or 4
		cam:SetMsaa(msaaSamples)
		cam:SetTessellation(2)
		cam:SetTerrainClipmaps(2048, 16, 6)
		cam:SetSsr(true, 1.0, 0.005, 1.05, 200, true)
		cam:SetRefraction(true)
		cam:SetToneMapping(TONEMAPPING_ACES)
		cam:SetSkybox(true)

		-- 大气海平面距离雾，保持 20km 岛屿群轮廓清晰并自然衔接天际
		cam:SetFog(true)
		cam:SetFogColor(0.56, 0.73, 0.89, 1.0)
		cam:SetFogRange(6500, 44000)
		cam:SetFogAngle(0, 4.5)

		-- 按规范顺序挂载高清后处理：SSAO HD -> God Rays HD -> Bloom -> FXAA
		cam:ClearPostEffects()
		local fxSsao = LoadPostEffect("Effects/SSAO HD.fx")
		if fxSsao then cam:AddPostEffect(fxSsao) end

		local fxGod = LoadPostEffect("Effects/God Rays HD.fx")
		if fxGod then
			local grIdx = cam:AddPostEffect(fxGod)
			cam:SetUniform(grIdx, "Exposure", 0.008)
			cam:SetUniform(grIdx, "Weight", 0.14)
		end

		local fxBloom = LoadPostEffect("Effects/Bloom.fx")
		if fxBloom then
			local blIdx = cam:AddPostEffect(fxBloom)
			cam:SetUniform(blIdx, "Threshold", 0.92)
			cam:SetUniform(blIdx, "BloomEffect", 0.25)
		end

		local fxFxaa = LoadPostEffect("Effects/FXAA.fx")
		if fxFxaa then cam:AddPostEffect(fxFxaa) end
	end
end

--- 传送相机至指定编号的岛屿预设视角（0=全海景，1~6=六座岛屿）
---@param self KubanExplorer
---@param idx integer
function KubanExplorer:JumpToPreset(idx)
	local preset = ISLAND_PRESETS[idx]
	if not preset then return end
	self:SetPosition(preset.pos, true)
	self:Point(preset.target)
	self.freelookrotation = self:GetRotation(true)
	self.lookchange = Vec2(0, 0)
	if idx == 0 then
		self.walkmode = false
	end
	Print("切换视角: " .. preset.name)
end

---@param self KubanExplorer
function KubanExplorer:Start()
	self.freelookstarted = false
	self.freelookrotation = self:GetRotation(true)
	self.lookchange = Vec2(0, 0)
	self.qualitySyncCounter = 0

	self:ListenEvent(EVENT_WORLDPAUSE, self.world)
	self:ListenEvent(EVENT_WORLDRESUME, self.world)
	self:ListenEvent(EVENT_KEYDOWN, nil)
	self:ListenEvent(EVENT_MOUSEWHEEL, nil)

	self:ApplyHighestQuality()
	local p = self:GetPosition(true)
	if math.abs(p.x + 680) < 1.0 and math.abs(p.z + 2520) < 1.0 then
		self:JumpToPreset(1)
	end
end

---@param self KubanExplorer
---@param e Event
function KubanExplorer:ProcessEvent(e)
	if e.id == EVENT_WORLDPAUSE then
		local camera = Camera(self)
		if camera then camera:SetMouseLook(false) end
	elseif e.id == EVENT_WORLDRESUME then
		local window = ActiveWindow()
		if window then
			local size = window:ClientSize()
			window:SetMousePosition(Round(size.x * 0.5), Round(size.y * 0.5))
		end
	elseif e.id == EVENT_MOUSEWHEEL then
		if self.world and not self.world:GetPaused() then
			if e.data > 0 then
				self.movespeed = Clamp(self.movespeed * 1.25, 2.0, 1200.0)
			elseif e.data < 0 then
				self.movespeed = Clamp(self.movespeed * 0.8, 2.0, 1200.0)
			end
		end
	elseif e.id == EVENT_KEYDOWN then
		if self.world and self.world:GetPaused() then return true end
		if e.data == KEY_V then
			self.walkmode = not self.walkmode
			Print(self.walkmode and "模式切换: 贴地步行探索" or "模式切换: 自由飞翔巡航")
		elseif e.data == KEY_D0 then
			self:JumpToPreset(0)
		elseif e.data == KEY_D1 then
			self:JumpToPreset(1)
		elseif e.data == KEY_D2 then
			self:JumpToPreset(2)
		elseif e.data == KEY_D3 then
			self:JumpToPreset(3)
		elseif e.data == KEY_D4 then
			self:JumpToPreset(4)
		elseif e.data == KEY_D5 then
			self:JumpToPreset(5)
		elseif e.data == KEY_D6 then
			self:JumpToPreset(6)
		end
	end
	return true
end

---@param self KubanExplorer
function KubanExplorer:Update()
	-- 主菜单加载场景后会调用一次 ApplyCameraSettings()，首帧自动补齐后处理与海洋画质参数
	if self.qualitySyncCounter ~= nil and self.qualitySyncCounter < 2 then
		self.qualitySyncCounter = self.qualitySyncCounter + 1
		if self.qualitySyncCounter == 2 then
			self:ApplyHighestQuality()
		end
	end

	if self.world and self.world:GetPaused() then return end

	local window = ActiveWindow()
	if window == nil then return end

	local center = window:ClientSize()
	center.x = Round(center.x * 0.5)
	center.y = Round(center.y * 0.5)

	local firstMouseFrame = (self.freelookstarted ~= true)
	if firstMouseFrame then
		self.freelookstarted = true
		self.freelookrotation = self:GetRotation(true)
		window:SetMousePosition(center.x, center.y)
	end

	local newmousepos = firstMouseFrame and center or window:GetMousePosition()
	window:SetMousePosition(center.x, center.y)

	local smoothfactor = 0
	if self.mousesmoothing > 0 then
		smoothfactor = 1.0 - 1.0 / (1.0 + self.mousesmoothing)
	end
	self.lookchange.x = self.lookchange.x * smoothfactor + (newmousepos.y - center.y) * 0.1 * self.mouselookspeed * (1.0 - smoothfactor)
	self.lookchange.y = self.lookchange.y * smoothfactor + (newmousepos.x - center.x) * 0.1 * self.mouselookspeed * (1.0 - smoothfactor)

	if math.abs(self.lookchange.x) < 0.001 then self.lookchange.x = 0.0 end
	if math.abs(self.lookchange.y) < 0.001 then self.lookchange.y = 0.0 end

	if self.lookchange.x ~= 0.0 or self.lookchange.y ~= 0.0 then
		self.freelookrotation.x = Clamp(self.freelookrotation.x + self.lookchange.x, -89.0, 89.0)
		self.freelookrotation.y = self.freelookrotation.y + self.lookchange.y
		self:SetRotation(self.freelookrotation, true)
	end

	local baseSpeed = self.walkmode and 8.0 or self.movespeed
	local speed = baseSpeed / 60.0
	if window:KeyDown(KEY_SHIFT) then
		speed = speed * (self.walkmode and 2.5 or 6.0)
	elseif window:KeyDown(KEY_CONTROL) then
		speed = speed * 0.2
	end

	if not self.walkmode then
		if window:KeyDown(KEY_E) or window:KeyDown(KEY_SPACE) then
			self:Translate(0, speed, 0)
		end
		if window:KeyDown(KEY_Q) or window:KeyDown(KEY_C) then
			self:Translate(0, -speed, 0)
		end
	end

	if window:KeyDown(KEY_D) then self:Move(speed, 0, 0) end
	if window:KeyDown(KEY_A) then self:Move(-speed, 0, 0) end
	if window:KeyDown(KEY_W) then self:Move(0, 0, speed) end
	if window:KeyDown(KEY_S) then self:Move(0, 0, -speed) end

	-- 限制在 20km 海域活动范围内，并在贴地步行模式下跟随地形高程
	local pos = self:GetPosition(true)
	pos.x = Clamp(pos.x, -10100.0, 10100.0)
	pos.z = Clamp(pos.z, -10100.0, 10100.0)
	if self.terrain then
		local groundY = self.terrain:GetElevation(pos.x, 0, pos.z) + self.terrain:GetPosition(true).y
		if self.walkmode then
			pos.y = math.max(groundY + 1.85, 1.2)
		else
			pos.y = Clamp(pos.y, math.max(groundY + 1.2, 0.8), 6500.0)
		end
	end
	self:SetPosition(pos, true)
end

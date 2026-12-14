---@class AvatarTestController : Entity
--- avatar_test 场景主控制器：负责渲染画质与三点展示布光、试衣舞台场景搭建、
--- 模块化角色换装系统（AvatarAssembler）初始化以及装备/背包 UI（AvatarHud）联动。
AvatarTestController = {}

local AvatarAssembler = import("../../Game/Avatar/AvatarAssembler.lua")
local AvatarHud = import("../../MainUI/Avatar/AvatarHud.lua")

--- 应用清晰细腻的角色展示级渲染管线配置（规避强逆光泛白后处理）
---@param self AvatarTestController
function AvatarTestController:ApplySceneRenderQuality()
	local world = self.world
	if not world then return end

	if SetAnisotropicFilter then SetAnisotropicFilter(16) end
	world:SetShadowQuality(2)
	world:SetIblIntensity(0.62)

	local sky = LoadTexture("Materials/Environment/KubanSky/skybox.dds")
	local diff = LoadTexture("Materials/Environment/KubanSky/diffuse.dds")
	local spec = LoadTexture("Materials/Environment/KubanSky/specular.dds")
	if sky then world:SetEnvironmentMap(sky, ENVIRONMENTMAP_BACKGROUND) end
	if diff then world:SetEnvironmentMap(diff, ENVIRONMENTMAP_DIFFUSE) end
	if spec then world:SetEnvironmentMap(spec, ENVIRONMENTMAP_SPECULAR) end

	local entities = world:GetEntities()
	for i = 1, #entities do
		local light = Light(entities[i])
		if light then
			light:SetShadowmapSize(2048)
			light:SetShadowCascadeDistance(6.0, 18.0, 50.0, 120.0)
			light:SetRange(-60.0, 60.0)
		end
	end

	local cam = Camera(self)
	if cam then
		cam:SetRange(0.2, 600.0)
		cam:SetFov(44.0)
		cam:SetMsaa(4)
		cam:SetToneMapping(TONEMAPPING_ACES)
		cam:SetSkybox(true)
		cam:SetFog(true)
		cam:SetFogColor(0.48, 0.64, 0.82, 1.0)
		cam:SetFogRange(90.0, 500.0)
		cam:SetFogAngle(0.0, 12.0)

		-- 挂载 SSAO HD、轻度 Bloom 与 FXAA，不挂载刺眼的 God Rays 以突出角色装备轮廓与纹理
		cam:ClearPostEffects()
		local fxSsao = LoadPostEffect("Effects/SSAO HD.fx")
		if fxSsao then cam:AddPostEffect(fxSsao) end

		local fxBloom = LoadPostEffect("Effects/Bloom.fx")
		if fxBloom then
			local idx = cam:AddPostEffect(fxBloom)
			cam:SetUniform(idx, "Threshold", 0.96)
			cam:SetUniform(idx, "BloomEffect", 0.16)
		end

		local fxFxaa = LoadPostEffect("Effects/FXAA.fx")
		if fxFxaa then cam:AddPostEffect(fxFxaa) end
	end
end

--- 搭建 3D 角色换装展示圆台、秘法灯柱、背景松林与三点照明
---@param self AvatarTestController
function AvatarTestController:BuildShowcaseStage()
	local w = self.world
	-- 保留所有动态创建实体的强引用，防止 Main.lua 每帧 collectgarbage() 销毁
	self.stageEntities = {}
	local function track(ent)
		if ent then table.insert(self.stageEntities, ent) end
		return ent
	end

	local rockMat = LoadMaterial("Materials/Nature/coastal_rock.mat")
	local grassMat = LoadMaterial("Materials/Ground/grass01.mat")

	-- 外围大片草地基座
	local ground = track(CreateCylinder(w, 120.0, 0.6, 36))
	ground:SetPosition(0, -0.45, 0)
	if grassMat then ground:SetMaterial(grassMat) end
	ground:SetColor(0.36, 0.50, 0.34)
	ground:SetCollisionType(0)

	-- 外圈石质阶梯圆台
	local outerBase = track(CreateCylinder(w, 5.8, 0.24, 16))
	outerBase:SetPosition(0, -0.05, 0)
	if rockMat then outerBase:SetMaterial(rockMat) end
	outerBase:SetColor(0.42, 0.46, 0.54)
	outerBase:SetCollisionType(0)

	-- 中层暗曜石展台
	local innerBase = track(CreateCylinder(w, 3.6, 0.28, 16))
	innerBase:SetPosition(0, 0.02, 0)
	if rockMat then innerBase:SetMaterial(rockMat) end
	innerBase:SetColor(0.20, 0.24, 0.32)
	innerBase:SetCollisionType(0)

	-- 中心鎏金镶边与深邃黑曜石承台（角色脚底位置 y ≈ 0.18）
	local goldTrim = track(CreateCylinder(w, 1.66, 0.30, 24))
	goldTrim:SetPosition(0, 0.015, 0)
	goldTrim:SetColor(0.76, 0.60, 0.28)
	goldTrim:SetCollisionType(0)

	local runeDisc = track(CreateCylinder(w, 1.54, 0.32, 24))
	runeDisc:SetPosition(0, 0.02, 0)
	if rockMat then runeDisc:SetMaterial(rockMat) end
	runeDisc:SetColor(0.14, 0.19, 0.28)
	runeDisc:SetEmissionColor(0.02, 0.06, 0.12)
	runeDisc:SetCollisionType(0)

	-- 4 根环绕石柱与浮空水晶灯
	self.orbs = {}
	for i = 0, 3 do
		local ang = math.rad(i * 90 + 45)
		local px = math.cos(ang) * 4.55
		local pz = math.sin(ang) * 4.55

		local pillar = track(CreateBox(w, 0.52, 2.8, 0.52))
		pillar:SetPosition(px, 1.4, pz)
		pillar:SetRotation(0, -i * 90 - 45, 0)
		if rockMat then pillar:SetMaterial(rockMat) end
		pillar:SetColor(0.48, 0.52, 0.60)
		pillar:SetCollisionType(0)

		local cap = track(CreateBox(w, 0.72, 0.22, 0.72))
		cap:SetPosition(px, 2.88, pz)
		cap:SetRotation(0, -i * 90 - 45, 0)
		cap:SetColor(0.76, 0.62, 0.34)
		cap:SetCollisionType(0)

		local orb = track(CreateSphere(w, 0.20, 14))
		orb:SetPosition(px, 3.35, pz)
		orb:SetColor(0.32, 0.80, 1.0)
		orb:SetEmissionColor(0.28, 0.72, 0.96)
		orb:SetCollisionType(0)
		table.insert(self.orbs, { entity = orb, baseY = 3.35, phase = i * 1.1 })
	end

	-- 后景景观松林与海石剪影（布置于后方弧线以免旋转近观时遮挡）
	for i = 0, 11 do
		local ang = math.rad(i * 30 + 15)
		local dist = 16.0 + (i % 3) * 5.0
		local tx = math.cos(ang) * dist
		local tz = math.sin(ang) * dist
		local tree = track(LoadModel(w, "Models/Nature/pine_tree.mdl"))
		if tree then
			tree:SetPosition(tx, -0.15, tz)
			tree:SetRotation(0, i * 47, 0)
			local sc = 0.95 + (i % 3) * 0.2
			tree:SetScale(sc, sc, sc)
			tree:SetCollisionType(0)
		end
	end
	for i = 0, 7 do
		local ang = math.rad(i * 45 + 22)
		local rx = math.cos(ang) * 11.5
		local rz = math.sin(ang) * 11.5
		local rock = track(LoadModel(w, "Models/Nature/coastal_rock_a.mdl"))
		if rock then
			rock:SetPosition(rx, -0.2, rz)
			rock:SetRotation(0, i * 63, 0)
			rock:SetScale(1.1, 1.0, 1.1)
			rock:SetCollisionType(0)
		end
	end

	-- 展示级三点布光：正面暖主补光 + 背后冷轮廓光
	local keyLight = track(CreatePointLight(w, 14.0))
	if keyLight then
		keyLight:SetPosition(1.8, 2.7, -3.2)
		keyLight:SetColor(0.95, 0.90, 0.82)
	end
	local rimLight = track(CreatePointLight(w, 12.0))
	if rimLight then
		rimLight:SetPosition(-2.0, 2.6, 2.8)
		rimLight:SetColor(0.55, 0.78, 1.15)
	end
end

--- 重置展示相机至默认最佳角度
---@param self AvatarTestController
function AvatarTestController:ResetCamera()
	self.orbitYaw = 18.0
	self.orbitPitch = 11.0
	self.orbitDist = 4.35
	self:UpdateCameraTransform()
end

--- 根据轨道参数刷新相机朝向角色中央
---@param self AvatarTestController
function AvatarTestController:UpdateCameraTransform()
	local target = Vec3(0.0, 1.30, 0.0)
	local yawRad = math.rad(self.orbitYaw)
	local pitchRad = math.rad(self.orbitPitch)
	local cx = target.x + math.sin(yawRad) * math.cos(pitchRad) * self.orbitDist
	local cy = target.y + math.sin(pitchRad) * self.orbitDist
	local cz = target.z - math.cos(yawRad) * math.cos(pitchRad) * self.orbitDist
	self:SetPosition(cx, cy, cz, true)
	self:Point(target.x, target.y, target.z)
end

---@param self AvatarTestController
function AvatarTestController:Start()
	self.qualitySyncCounter = 0
	self.isOrbiting = false
	self.lastMouse = nil
	self.lastUpdateMs = Millisecs()

	self:ApplySceneRenderQuality()
	self:BuildShowcaseStage()

	-- 创建模块化换装角色实例（初始穿戴圣殿骑士套装，支持在 UI 一键脱光还原素体或自由混搭）
	self.assembler = AvatarAssembler.Create(self.world, Vec3(0.0, 0.18, 0.0), 180.0)
	self.assembler:ApplyPreset("knight")

	self:ResetCamera()

	self:ListenEvent(EVENT_MOUSEMOVE, nil)
	self:ListenEvent(EVENT_MOUSEDOWN, nil)
	self:ListenEvent(EVENT_MOUSEUP, nil)
	self:ListenEvent(EVENT_MOUSEWHEEL, nil)
	self:ListenEvent(EVENT_KEYDOWN, nil)
	self:ListenEvent(EVENT_KEYUP, nil)
	self:ListenEvent(EVENT_WINDOWSIZE, nil)
	self:ListenEvent(EVENT_WINDOWDPICHANGED, nil)
	self:ListenEvent(EVENT_WORLDPAUSE, self.world)
	self:ListenEvent(EVENT_WORLDRESUME, self.world)

	local win = ActiveWindow()
	if win then win:SetCursor(CURSOR_DEFAULT) end

	if AvatarHud and AvatarHud.Create then
		self.hud = AvatarHud.Create(self)
	end
end

---@param self AvatarTestController
---@param e Event
function AvatarTestController:ProcessEvent(e)
	if e.id == EVENT_WORLDRESUME then
		local win = ActiveWindow()
		if win and not self.isOrbiting then
			win:SetCursor(CURSOR_DEFAULT)
		end
	elseif e.id == EVENT_MOUSEDOWN and (e.data == MOUSE_RIGHT or e.data == MOUSE_LEFT) then
		local win = ActiveWindow()
		if win and self.world and not self.world:GetPaused() then
			local m = win:GetMousePosition()
			local overUI = self.hud and self.hud.IsPointOverUI and self.hud:IsPointOverUI(m.x, m.y)
			if not overUI then
				self.isOrbiting = true
				self.orbitButton = e.data
				self.lastMouse = m
				win:SetCursor(CURSOR_NONE)
			end
		end
	elseif e.id == EVENT_MOUSEUP and (e.data == MOUSE_RIGHT or e.data == MOUSE_LEFT) then
		if self.isOrbiting and e.data == self.orbitButton then
			self.isOrbiting = false
			self.orbitButton = nil
			local win = ActiveWindow()
			if win then win:SetCursor(CURSOR_DEFAULT) end
		end
	elseif e.id == EVENT_MOUSEMOVE and self.isOrbiting then
		local win = ActiveWindow()
		if win then
			local m = win:GetMousePosition()
			if self.lastMouse then
				local dx = m.x - self.lastMouse.x
				local dy = m.y - self.lastMouse.y
				self.orbitYaw = self.orbitYaw - dx * 0.42
				self.orbitPitch = Clamp(self.orbitPitch + dy * 0.28, -5.0, 52.0)
				self:UpdateCameraTransform()
			end
			self.lastMouse = m
		end
	elseif e.id == EVENT_MOUSEWHEEL then
		if self.world and not self.world:GetPaused() then
			local win = ActiveWindow()
			local m = win and win:GetMousePosition()
			local overUI = m and self.hud and self.hud.IsPointOverUI and self.hud:IsPointOverUI(m.x, m.y)
			if not overUI then
				self.orbitDist = Clamp(self.orbitDist - e.data * 0.35, 2.15, 6.8)
				self:UpdateCameraTransform()
			end
		end
	end

	if self.hud and self.hud.ProcessEvent then
		self.hud:ProcessEvent(e)
	end
	return true
end

---@param self AvatarTestController
function AvatarTestController:Update()
	-- 第 2 帧再次同步场景渲染参数与鼠标指针，防止 GameMenu:ApplyCameraSettings() 覆盖设置
	if self.qualitySyncCounter ~= nil and self.qualitySyncCounter < 3 then
		self.qualitySyncCounter = self.qualitySyncCounter + 1
		if self.qualitySyncCounter == 2 then
			self:ApplySceneRenderQuality()
			if self.assembler then
				self.assembler:PlayAnimation(self.assembler.currentAnim)
			end
			local win = ActiveWindow()
			if win and not self.isOrbiting then win:SetCursor(CURSOR_DEFAULT) end
		end
	end

	if self.world and self.world:GetPaused() then return end

	local nowMs = Millisecs()
	local dt = Clamp((nowMs - (self.lastUpdateMs or nowMs)) / 1000.0, 0.001, 0.05)
	self.lastUpdateMs = nowMs
	local timeSec = nowMs / 1000.0

	-- 舞台四周灯柱水晶轻轻浮动旋转
	if self.orbs then
		for _, o in ipairs(self.orbs) do
			local p = o.entity:GetPosition(true)
			o.entity:SetPosition(p.x, o.baseY + math.sin(timeSec * 2.0 + o.phase) * 0.12, p.z)
			o.entity:Turn(0, 40.0 * dt, 0)
		end
	end

	-- 支持 A / D 键微调绕角色旋转观察
	local win = ActiveWindow()
	if win then
		local yawDelta = 0.0
		if win:KeyDown(KEY_A) then yawDelta = yawDelta - 75.0 * dt end
		if win:KeyDown(KEY_D) then yawDelta = yawDelta + 75.0 * dt end
		if yawDelta ~= 0.0 then
			self.orbitYaw = self.orbitYaw + yawDelta
			self:UpdateCameraTransform()
		end
	end

	if self.hud and self.hud.Update then
		self.hud:Update(dt)
	end
end

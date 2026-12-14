---@class UITestController : Entity
--- ui_test 演武场场景控制器：负责构建 3D 试炼演武场舞台、响应技能施法视觉反馈，并将全套 UI 生命周期委托给 Scripts/MainUI/MMORPGHud.lua。
UITestController = {}

local MMORPGHud = import("../../MainUI/MMORPGHud.lua")

--- 安全加载并应用环境光照与相机后处理（规避默认过曝泛白参数）
---@param self UITestController
function UITestController:ApplySceneRenderQuality()
	local world = self.world
	if not world then return end

	if SetAnisotropicFilter then SetAnisotropicFilter(16) end
	world:SetShadowQuality(2)
	world:SetIblIntensity(0.75)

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
			self.sunLight = light
			light:SetShadowmapSize(2048)
			light:SetShadowCascadeDistance(15, 45, 120, 320)
			light:SetRange(-120, 120)
		end
	end

	local cam = Camera(self)
	if cam then
		cam:SetRange(0.3, 1200.0)
		cam:SetFov(58)
		cam:SetMsaa(4)
		cam:SetToneMapping(TONEMAPPING_ACES)
		cam:SetSkybox(true)
		cam:SetFog(true)
		cam:SetFogColor(0.45, 0.60, 0.78, 1.0)
		cam:SetFogRange(180.0, 1200.0)
		cam:SetFogAngle(0.0, 10.0)

		cam:ClearPostEffects()
		local fxSsao = LoadPostEffect("Effects/SSAO HD.fx")
		if fxSsao then cam:AddPostEffect(fxSsao) end

		local fxGod = LoadPostEffect("Effects/God Rays HD.fx")
		if fxGod then
			local idx = cam:AddPostEffect(fxGod)
			cam:SetUniform(idx, "Exposure", 0.006)
			cam:SetUniform(idx, "Weight", 0.10)
		end

		local fxBloom = LoadPostEffect("Effects/Bloom.fx")
		if fxBloom then
			local idx = cam:AddPostEffect(fxBloom)
			cam:SetUniform(idx, "Threshold", 0.94)
			cam:SetUniform(idx, "BloomEffect", 0.22)
		end

		local fxFxaa = LoadPostEffect("Effects/FXAA.fx")
		if fxFxaa then cam:AddPostEffect(fxFxaa) end
	end
end

--- 构建 3D 试炼演武场（平台、符文石柱、周边松林山石、玩家化身与三个演武目标体）
---@param self UITestController
function UITestController:BuildArenaScene()
	local w = self.world
	-- 保留所有动态创建实体的强引用，防止 Main.lua 中每帧 collectgarbage() 将局部实体回收销毁
	self.arenaEntities = {}
	local function track(ent)
		if ent then table.insert(self.arenaEntities, ent) end
		return ent
	end

	-- 注意：primitive 几何体须使用 tessellation=false 的材质，避免地形曲面细分材质渲染异常
	local rockMat = LoadMaterial("Materials/Nature/coastal_rock.mat")
	local grassMat = LoadMaterial("Materials/Ground/grass01.mat")

	-- 外围大草原地面基座，防止相机向下穿空
	local ground = track(CreateCylinder(w, 160.0, 0.6, 36))
	ground:SetPosition(0, -0.55, 0)
	if grassMat then ground:SetMaterial(grassMat) end
	ground:SetColor(0.44, 0.60, 0.38)
	ground:SetCollisionType(0)

	-- 试炼演武场主石台
	local arenaOuter = track(CreateCylinder(w, 18.0, 0.5, 16))
	arenaOuter:SetPosition(0, -0.15, 2.0)
	if rockMat then arenaOuter:SetMaterial(rockMat) end
	arenaOuter:SetColor(0.62, 0.66, 0.74)
	arenaOuter:SetCollisionType(0)

	local arenaInner = track(CreateCylinder(w, 11.5, 0.55, 16))
	arenaInner:SetPosition(0, -0.08, 2.0)
	arenaInner:SetColor(0.16, 0.20, 0.28)
	arenaInner:SetCollisionType(0)

	-- 中央发光秘法阵环座
	local runeRing = track(CreateCylinder(w, 4.2, 0.58, 24))
	runeRing:SetPosition(0, -0.05, 0.0)
	runeRing:SetColor(0.18, 0.45, 0.75)
	runeRing:SetCollisionType(0)

	-- 8 根环绕演武场的符文石柱与顶部浮空奥术晶球
	self.crystals = {}
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local px = math.cos(ang) * 15.2
		local pz = 2.0 + math.sin(ang) * 15.2
		local pillar = track(CreateBox(w, 1.15, 5.4, 1.15))
		pillar:SetPosition(px, 2.7, pz)
		pillar:SetRotation(0, -i * 45, 0)
		if rockMat then pillar:SetMaterial(rockMat) end
		pillar:SetColor(0.55, 0.60, 0.68)
		pillar:SetCollisionType(0)

		local cap = track(CreateBox(w, 1.55, 0.4, 1.55))
		cap:SetPosition(px, 5.5, pz)
		cap:SetRotation(0, -i * 45, 0)
		cap:SetColor(0.75, 0.65, 0.42)
		cap:SetCollisionType(0)

		local orb = track(CreateSphere(w, 0.34, 16))
		orb:SetPosition(px, 6.35, pz)
		orb:SetColor(0.28, 0.78, 1.0)
		orb:SetEmissionColor(0.28, 0.78, 1.0)
		orb:SetCollisionType(0)
		table.insert(self.crystals, { entity = orb, baseY = 6.35, phase = i * 0.75 })
	end

	-- 外围景观松林与海岸石块环绕剪影，增强演武场纵深氛围
	for i = 0, 11 do
		local ang = math.rad(i * 30 + 12)
		local dist = 29.0 + (i % 3) * 7.5
		local tx = math.cos(ang) * dist
		local tz = 2.0 + math.sin(ang) * dist
		local tree = track(LoadModel(w, "Models/Nature/pine_tree.mdl"))
		if tree then
			tree:SetPosition(tx, -0.25, tz)
			tree:SetRotation(0, i * 47, 0)
			local sc = 1.15 + (i % 3) * 0.22
			tree:SetScale(sc, sc, sc)
			tree:SetCollisionType(0)
		end
	end
	for i = 0, 7 do
		local ang = math.rad(i * 45 + 22)
		local rx = math.cos(ang) * 23.0
		local rz = 2.0 + math.sin(ang) * 23.0
		local rock = track(LoadModel(w, "Models/Nature/coastal_rock_a.mdl"))
		if rock then
			rock:SetPosition(rx, -0.35, rz)
			rock:SetRotation(0, i * 63, 0)
			rock:SetScale(1.6, 1.4, 1.6)
			rock:SetCollisionType(0)
		end
	end

	-- 玩家角色化身（星穹秘法师占位模型，支持 WASD 移动与施法光效反馈）
	self.playerRoot = track(CreatePivot(w))
	self.playerRoot:SetPosition(0, 0.2, -1.5)

	local body = track(CreateCylinder(w, 0.42, 1.5, 14))
	body:SetParent(self.playerRoot)
	body:SetPosition(0, 0.85, 0)
	body:SetColor(0.18, 0.36, 0.78)
	body:SetCollisionType(0)

	local head = track(CreateSphere(w, 0.28, 16))
	head:SetParent(self.playerRoot)
	head:SetPosition(0, 1.82, 0)
	head:SetColor(0.88, 0.84, 0.78)
	head:SetCollisionType(0)

	local staffOrb = track(CreateSphere(w, 0.18, 14))
	staffOrb:SetParent(self.playerRoot)
	staffOrb:SetPosition(0.65, 1.65, 0.3)
	staffOrb:SetColor(0.35, 0.88, 1.0)
	staffOrb:SetEmissionColor(0.45, 0.92, 1.0)
	staffOrb:SetCollisionType(0)
	self.staffOrb = staffOrb

	local playerAura = track(CreateCylinder(w, 1.05, 0.06, 20))
	playerAura:SetParent(self.playerRoot)
	playerAura:SetPosition(0, 0.06, 0)
	playerAura:SetColor(0.25, 0.72, 1.0)
	playerAura:SetEmissionColor(0.18, 0.55, 0.90)
	playerAura:SetCollisionType(0)
	self.playerAura = playerAura

	-- 演武场三个可切换目标实体（1: 深渊熔岩巨像 Boss；2: 雷霆构造体精英；3: 圣殿友方训练师）
	self.targetActors = {}
	local targetSpecs = {
		{ x = 0.0, z = 7.5, radius = 0.85, height = 2.6, col = Vec3(0.82, 0.22, 0.14), glow = Vec3(0.95, 0.32, 0.10) },
		{ x = 5.4, z = 5.2, radius = 0.60, height = 1.9, col = Vec3(0.86, 0.54, 0.16), glow = Vec3(0.95, 0.65, 0.18) },
		{ x = -5.4, z = 5.2, radius = 0.52, height = 1.85, col = Vec3(0.22, 0.76, 0.48), glow = Vec3(0.24, 0.85, 0.52) },
	}
	for idx, spec in ipairs(targetSpecs) do
		local ped = track(CreateCylinder(w, spec.radius * 1.45, 0.3, 12))
		ped:SetPosition(spec.x, 0.35, spec.z)
		ped:SetColor(0.22, 0.25, 0.30)
		ped:SetCollisionType(0)

		local torso = track(CreateCylinder(w, spec.radius, spec.height, 14))
		torso:SetPosition(spec.x, 0.5 + spec.height * 0.5, spec.z)
		torso:SetColor(spec.col.x, spec.col.y, spec.col.z)
		torso:SetEmissionColor(spec.glow.x * 0.25, spec.glow.y * 0.25, spec.glow.z * 0.25)
		torso:SetCollisionType(0)

		local crown = track(CreateSphere(w, spec.radius * 0.55, 16))
		crown:SetPosition(spec.x, 0.55 + spec.height + spec.radius * 0.45, spec.z)
		crown:SetColor(spec.col.x, spec.col.y, spec.col.z)
		crown:SetEmissionColor(spec.glow.x * 0.65, spec.glow.y * 0.65, spec.glow.z * 0.65)
		crown:SetCollisionType(0)

		self.targetActors[idx] = {
			basePos = Vec3(spec.x, 0.5 + spec.height * 0.5, spec.z),
			torso = torso,
			crown = crown,
			baseCol = spec.col,
			baseGlow = spec.glow,
			hitTimer = 0.0,
		}
	end

	-- 场内辅助点光源，强化立体金属与石台阴影层次
	local centerLight = track(CreatePointLight(w, 28.0))
	if centerLight then
		centerLight:SetPosition(0, 5.2, 2.0)
		centerLight:SetColor(0.75, 0.88, 1.15)
		self.centerLight = centerLight
	end

	-- 施法飞弹特效池
	self.projectiles = {}
end

--- 多关键帧插值辅助（用于平滑过渡昼夜环境光影）
local function EvalEnvStops(stops, p)
	local clamped = Clamp(p or 0.34, 0.0, 1.0)
	for i = 1, #stops - 1 do
		local a = stops[i]
		local b = stops[i + 1]
		if clamped <= b.t or i == #stops - 1 then
			local span = math.max(0.0001, b.t - a.t)
			local u = Clamp((clamped - a.t) / span, 0.0, 1.0)
			return a, b, u
		end
	end
	return stops[1], stops[1], 0.0
end

local ENV_STOPS = {
	-- 0%: 拂晓黎明
	{ t = 0.00, pitch = 14.0, yaw = -55.0, sun = { 2.25, 1.42, 0.88 }, amb = { 0.06, 0.05, 0.09 }, ibl = 0.52, fog = { 0.68, 0.56, 0.58 }, fogStart = 120.0, fogEnd = 860.0, glow = 0.55, skybox = true, clear = { 0.42, 0.38, 0.48 } },
	-- 35%: 晴昼正午
	{ t = 0.35, pitch = 54.0, yaw = 25.0,  sun = { 2.10, 1.95, 1.65 }, amb = { 0.05, 0.06, 0.09 }, ibl = 0.80, fog = { 0.45, 0.62, 0.82 }, fogStart = 180.0, fogEnd = 1200.0, glow = 0.28, skybox = true, clear = { 0.35, 0.55, 0.80 } },
	-- 70%: 暮色黄昏
	{ t = 0.70, pitch = 12.0, yaw = 115.0, sun = { 2.55, 1.08, 0.45 }, amb = { 0.08, 0.04, 0.06 }, ibl = 0.46, fog = { 0.72, 0.42, 0.32 }, fogStart = 110.0, fogEnd = 780.0, glow = 0.80, skybox = true, clear = { 0.38, 0.22, 0.24 } },
	-- 100%: 星夜极光
	{ t = 1.00, pitch = 38.0, yaw = 165.0, sun = { 0.40, 0.56, 0.98 }, amb = { 0.03, 0.05, 0.13 }, ibl = 0.14, fog = { 0.04, 0.07, 0.16 }, fogStart = 42.0,  fogEnd = 360.0, glow = 1.45, skybox = false, clear = { 0.03, 0.05, 0.13 } },
}

--- 根据 UI 环境进度条 [0.0, 1.0] 实时更新 3D 太阳角度、光照、雾效与符文晶体亮度
---@param self UITestController
---@param progress number
function UITestController:ApplyEnvironmentProgress(progress)
	self.currentEnvProgress = Clamp(progress or 0.34, 0.0, 1.0)
	local a, b, u = EvalEnvStops(ENV_STOPS, self.currentEnvProgress)

	local pitch = Mix(a.pitch, b.pitch, u)
	local yaw = Mix(a.yaw, b.yaw, u)
	local sr = Mix(a.sun[1], b.sun[1], u)
	local sg = Mix(a.sun[2], b.sun[2], u)
	local sb = Mix(a.sun[3], b.sun[3], u)
	local ar = Mix(a.amb[1], b.amb[1], u)
	local ag = Mix(a.amb[2], b.amb[2], u)
	local ab = Mix(a.amb[3], b.amb[3], u)
	local ibl = Mix(a.ibl, b.ibl, u)
	local fr = Mix(a.fog[1], b.fog[1], u)
	local fg = Mix(a.fog[2], b.fog[2], u)
	local fb = Mix(a.fog[3], b.fog[3], u)
	local fStart = Mix(a.fogStart, b.fogStart, u)
	local fEnd = Mix(a.fogEnd, b.fogEnd, u)
	local glowScale = Mix(a.glow, b.glow, u)

	if self.world then
		self.world:SetAmbientLight(ar, ag, ab)
		self.world:SetIblIntensity(ibl)
	end

	if self.sunLight then
		self.sunLight:SetRotation(pitch, yaw, 0.0, true)
		self.sunLight:SetColor(sr, sg, sb)
	end

	local cam = Camera(self)
	if cam then
		cam:SetFog(true)
		cam:SetFogColor(fr, fg, fb, 1.0)
		cam:SetFogRange(fStart, fEnd)
		local cr = Mix(a.clear[1], b.clear[1], u)
		local cg = Mix(a.clear[2], b.clear[2], u)
		local cb = Mix(a.clear[3], b.clear[3], u)
		cam:SetClearColor(cr, cg, cb, 1.0)
		cam:SetSkybox(self.currentEnvProgress < 0.86)
	end

	if self.crystals then
		for _, c in ipairs(self.crystals) do
			c.entity:SetEmissionColor(0.28 * glowScale, 0.78 * glowScale, 1.0 * glowScale)
		end
	end

	if self.centerLight then
		self.centerLight:SetColor(0.65 * glowScale + 0.2, 0.80 * glowScale + 0.2, 1.10 * glowScale + 0.2)
	end
end

--- 响应来自环形选择轮盘的武器/姿态切换，同步角色 3D 法球与地面光环配色
---@param self UITestController
---@param weapon table
function UITestController:OnWeaponEquipped(weapon)
	if not weapon or not weapon.color then return end
	local col = weapon.color
	if self.staffOrb then
		self.staffOrb:SetColor(col[1], col[2], col[3])
		self.staffOrb:SetEmissionColor(col[1] * 1.2, col[2] * 1.2, col[3] * 1.2)
	end
	if self.playerAura then
		self.playerAura:SetColor(col[1], col[2], col[3])
		self.playerAura:SetEmissionColor(col[1] * 0.85, col[2] * 0.85, col[3] * 0.85)
	end
end

--- 响应来自 MainUI 的技能施法事件，在 3D 演武场产生飞弹/光环反馈
---@param self UITestController
---@param skill table
---@param targetIdx integer
function UITestController:OnSkillCast(skill, targetIdx)
	if not self.world or not self.playerRoot then return end
	local actor = self.targetActors and self.targetActors[targetIdx or 1]
	local pPos = self.playerRoot:GetPosition(true)

	local col = skill.fxColor or { 0.35, 0.85, 1.0 }
	if self.staffOrb then
		self.staffOrb:SetColor(col[1], col[2], col[3])
		self.staffOrb:SetEmissionColor(col[1], col[2], col[3])
	end

	if skill.isBuff or skill.isPotion or skill.isUtility then
		if self.playerAura then
			self.playerAura:SetColor(col[1], col[2], col[3])
			self.playerAura:SetEmissionColor(col[1] * 0.9, col[2] * 0.9, col[3] * 0.9)
		end
		return
	end

	if actor then
		local orb = CreateSphere(self.world, skill.id == "R" and 0.45 or 0.24, 14)
		local startPos = Vec3(pPos.x, pPos.y + 1.5, pPos.z + 0.4)
		local endPos = Vec3(actor.basePos.x, actor.basePos.y + 0.4, actor.basePos.z)
		if skill.id == "R" or skill.id == "F" then
			startPos = Vec3(endPos.x, endPos.y + 9.0, endPos.z)
		end
		orb:SetPosition(startPos)
		orb:SetColor(col[1], col[2], col[3])
		orb:SetEmissionColor(col[1] * 1.4, col[2] * 1.4, col[3] * 1.4)
		orb:SetCollisionType(0)
		table.insert(self.projectiles, {
			entity = orb,
			startPos = startPos,
			endPos = endPos,
			t = 0.0,
			duration = (skill.id == "R" or skill.id == "F") and 0.36 or 0.26,
			target = actor,
			col = col,
		})
	end
end

---@param self UITestController
function UITestController:Start()
	self.qualitySyncCounter = 0
	self.orbitYaw = 0.0
	self.orbitPitch = 20.0
	self.orbitDist = 11.5
	self.isOrbiting = false
	self.lastMouse = nil
	self.lastUpdateMs = Millisecs()

	self:ApplySceneRenderQuality()
	self:BuildArenaScene()

	-- 监听鼠标、键盘与世界暂停恢复事件，确保界面交互与右键视角旋转同时可用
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

	if MMORPGHud and MMORPGHud.Create then
		self.hud = MMORPGHud.Create(self)
	end
end

---@param self UITestController
---@param e Event
function UITestController:ProcessEvent(e)
	-- 优先由 MainUI 处理（拖拽环境进度条、环形选择轮盘时拦截透传相机操作）
	if self.hud and self.hud.ProcessEvent then
		local keepGoing = self.hud:ProcessEvent(e)
		if keepGoing == false then
			return true
		end
	end

	if e.id == EVENT_WORLDRESUME then
		local win = ActiveWindow()
		if win and not self.isOrbiting then
			win:SetCursor(CURSOR_DEFAULT)
		end
	elseif e.id == EVENT_MOUSEDOWN and e.data == MOUSE_RIGHT then
		local win = ActiveWindow()
		if win and self.world and not self.world:GetPaused() then
			self.isOrbiting = true
			self.lastMouse = win:GetMousePosition()
			win:SetCursor(CURSOR_NONE)
		end
	elseif e.id == EVENT_MOUSEUP and e.data == MOUSE_RIGHT then
		if self.isOrbiting then
			self.isOrbiting = false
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
				self.orbitYaw = self.orbitYaw + dx * 0.28
				self.orbitPitch = Clamp(self.orbitPitch + dy * 0.22, 8.0, 58.0)
			end
			self.lastMouse = m
		end
	elseif e.id == EVENT_MOUSEWHEEL then
		if self.world and not self.world:GetPaused() then
			self.orbitDist = Clamp(self.orbitDist - e.data * 0.9, 6.5, 22.0)
		end
	end

	return true
end

---@param self UITestController
function UITestController:Update()
	if self.qualitySyncCounter ~= nil and self.qualitySyncCounter < 3 then
		self.qualitySyncCounter = self.qualitySyncCounter + 1
		if self.qualitySyncCounter == 2 then
			self:ApplySceneRenderQuality()
			if self.currentEnvProgress ~= nil then
				self:ApplyEnvironmentProgress(self.currentEnvProgress)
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

	-- 符文柱水晶浮动呼吸
	if self.crystals then
		for i = 1, #self.crystals do
			local c = self.crystals[i]
			local p = c.entity:GetPosition(true)
			c.entity:SetPosition(p.x, c.baseY + math.sin(timeSec * 2.2 + c.phase) * 0.18, p.z)
			c.entity:Turn(0, 45.0 * dt, 0)
		end
	end

	-- WASD 移动玩家演武化身（不与 1~6 / Q / E / R / F / C / V 技能键冲突）
	local win = ActiveWindow()
	if win and self.playerRoot then
		local moveSpeed = 6.5 * dt
		local fwd = 0
		local right = 0
		if win:KeyDown(KEY_W) then fwd = fwd + 1 end
		if win:KeyDown(KEY_S) then fwd = fwd - 1 end
		if win:KeyDown(KEY_D) then right = right + 1 end
		if win:KeyDown(KEY_A) then right = right - 1 end

		if fwd ~= 0 or right ~= 0 then
			local yawRad = math.rad(self.orbitYaw)
			local fx = math.sin(yawRad)
			local fz = math.cos(yawRad)
			local rx = math.cos(yawRad)
			local rz = -math.sin(yawRad)
			local len = math.sqrt(fwd * fwd + right * right)
			local dx = (fx * fwd + rx * right) / len * moveSpeed
			local dz = (fz * fwd + rz * right) / len * moveSpeed
			local pos = self.playerRoot:GetPosition(true)
			pos.x = Clamp(pos.x + dx, -13.0, 13.0)
			pos.z = Clamp(pos.z + dz, -11.0, 15.0)
			self.playerRoot:SetPosition(pos, true)
		end

		-- 第三人称平滑跟随演武相机
		local pPos = self.playerRoot:GetPosition(true)
		local yawRad = math.rad(self.orbitYaw)
		local pitchRad = math.rad(self.orbitPitch)
		local camX = pPos.x - math.sin(yawRad) * math.cos(pitchRad) * self.orbitDist
		local camY = pPos.y + 1.8 + math.sin(pitchRad) * self.orbitDist
		local camZ = pPos.z - math.cos(yawRad) * math.cos(pitchRad) * self.orbitDist
		self:SetPosition(camX, camY, camZ, true)
		self:Point(pPos.x, pPos.y + 1.4, pPos.z + 1.2)
	end

	-- 更新技能飞弹与目标受击反馈
	if self.projectiles then
		for i = #self.projectiles, 1, -1 do
			local pr = self.projectiles[i]
			pr.t = pr.t + dt / pr.duration
			if pr.t >= 1.0 then
				pr.entity:SetHidden(true)
				if pr.target then
					pr.target.hitTimer = 0.25
					pr.target.torso:SetEmissionColor(pr.col[1], pr.col[2], pr.col[3])
				end
				table.remove(self.projectiles, i)
			else
				local u = pr.t
				local x = Mix(pr.startPos.x, pr.endPos.x, u)
				local y = Mix(pr.startPos.y, pr.endPos.y, u) + math.sin(u * math.pi) * 0.65
				local z = Mix(pr.startPos.z, pr.endPos.z, u)
				pr.entity:SetPosition(x, y, z, true)
			end
		end
	end

	if self.targetActors then
		for _, act in ipairs(self.targetActors) do
			if act.hitTimer > 0 then
				act.hitTimer = math.max(0.0, act.hitTimer - dt)
				local j = math.sin(act.hitTimer * 55.0) * 0.08
				act.torso:SetPosition(act.basePos.x + j, act.basePos.y, act.basePos.z, true)
				if act.hitTimer <= 0 then
					act.torso:SetPosition(act.basePos, true)
					act.torso:SetEmissionColor(act.baseGlow.x * 0.25, act.baseGlow.y * 0.25, act.baseGlow.z * 0.25)
				end
			end
		end
	end

	if self.hud and self.hud.Update then
		self.hud:Update(dt)
	end
end

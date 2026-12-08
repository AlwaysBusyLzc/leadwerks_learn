---@class Bullet : Entity
Bullet = {}

Bullet.damage = 10--"Damage"
Bullet.speed = 10--"Speed"
Bullet.impactprefab0 = ""--"Impact prefab 1" PREFAB
Bullet.impactprefab1 = ""--"Impact prefab 2" PREFAB
Bullet.impactprefab2 = ""--"Impact prefab 3" PREFAB
Bullet.impactsound0 = "Sound/Richochet/dirt1.wav"--"Impact sound 1" SOUND
Bullet.impactsound1 = "Sound/Richochet/dirt2.wav"--"Impact sound 2" SOUND
Bullet.impactsound2 = "Sound/Richochet/dirt3.wav"--"Impact sound 3" SOUND

--Global table of all bullet and visual effect instances
Bullet.instances = {}

---@param entity Entity
---@@param extra Object
function Bullet.PickFilter(entity, extra)
    local ctype = entity:GetCollisionType()
    if ctype == COLLISION_PROP or ctype == COLLISION_PLAYER or ctype == COLLISION_SCENE then
        return entity ~= extra
    else
        return false
    end
end

---@param self Bullet
function Bullet:Start()
	
	table.insert(self.instances, self)
	
	self:Disable()

    self:SetNavObstacle(false)
    self:SetGravityMode(false)
    self:SetMass(0)
    self:SetCollisionType(COLLISION_NONE)
    self:SetPickMode(PICK_NONE)

    self.decal = CreateDecal(self.world)
    self.decal:SetMaterial(LoadMaterial("Materials/Decals/Bullet Holes/Concrete/bullethole_concrete.mat"))
    self.decal:SetScale(0.08)
	self.decal:SetHidden(true)

    self.emitters = {}
    self.emitters[1] = CreateParticleEmitter(self.world, 10)
    self.emitters[1]:SetEmissionQuantity(10)
    self.emitters[1]:SetEmissionFrequency(800)
    self.emitters[1]:SetParticleScale(0.2, 1.0)
    self.emitters[1]:SetParticleColor(Vec4(1, 1, 1, 1), Vec4(1, 1, 1, 0))
    self.emitters[1]:SetParticleRandomVelocity(0.5, 0.5, 0.5)
    self.emitters[1]:SetLooping(false)
    self.emitters[1]:SetMaterial(LoadMaterial("Materials/Particles/smoke.mat"))
    self.emitters[1]:Pause()
    self.emitters[1]:SetHidden(true)

    -- TODO - Ricochet debris particles
    --[[
    self.emitters[2] = CreateParticleEmitter(world, 10)
    self.emitters[2]:SetEmissionQuantity(10)
    self.emitters[2]:SetEmissionFrequency(500)
    self.emitters[2]:SetParticleTurbulence(0)
    self.emitters[2]:SetParticleRadius(0.25, 0.25)
    self.emitters[2]:SetParticleColor(Vec4(1, 1, 1, 1), Vec4(1, 1, 1, 0))
    self.emitters[2]:SetParticleAcceleration(0, -9.8, 0)
    self.emitters[2]:SetParticleRandomVelocity(3, 3, 3)
    self.emitters[2]:SetLooping(false)
    self.emitters[2]:SetMaterial(LoadMaterial("Materials/Particles/bulletfragments.mat"))
    self.emitters[2]:Pause()
    self.emitters[2]:SetHidden(true)
    ]]
end

---@param self Bullet
function Bullet:Load(properties, binstream, scene, flags, extra)
    self.impactsounds = {}
    for n = 1, 3 do
        local key = "impactsound" .. tostring(n)
        if properties[key] and type(properties[key]) == "string" then
            local impactsoundpath = properties[key]
            if impactsoundpath ~= "" then
                local sound = LoadSound(impactsoundpath)
                if sound then
                    table.insert(self.impactsounds, sound)
                end
            end
        end
    end
    return true
end

---@param self Bullet
function Bullet:Save(properties, binstream, scene, flags, extra)
	for n = 1, #self.impactsounds do
		if self.impactsounds[n] then
			local key = "impactsound" .. tostring(n)
			properties[key] = self.impactsounds[n].path
		end
	end
    return true
end

---@param self Bullet
function Bullet:Cleanup()
	self.decal:SetParent(nil)
	self.Update = nil
	local n
	for n = 1, #self.instances do
		if self.instances[n] == self then
			table.remove(self.instances, n)
			return
		end
	end
end

---@param self Bullet
function Bullet:Update()
    if not self.world then return end
	
	if not self.decal:GetHidden() then
		local c = self.decal:GetColor()
		c.a = c.a - 0.002
		if c.a <= 0 then
			self:Cleanup()
		else
			self.decal:SetColor(c)
		end
		return
	end
	
	local now = self.world:GetTime()
	if self.starttime == nil then
		self.starttime = now
	end
	
	--If bullet is too old, just delete it
	if now - self.starttime > 3000 then
		self:Cleanup()
		return
	end
	
    local pos = self:GetPosition(true)
    local nextpos = pos + TransformNormal(0, 0, 1, self, nil) * self.speed / 60.0
	
	local temp = 0
	if isuserdata(self.owner) then
		temp = self.owner:GetPickMode()
		self.owner:SetPickMode(0)
	end
    local pickinfo = self.world:Pick(pos, nextpos, 0.0, true, Bullet.PickFilter, self.owner)
	if isuserdata(self.owner) then self.owner:SetPickMode(temp) end
	
    if pickinfo.entity then
		
        if pickinfo.entity:GetMass() > 0.0 then
            local force = 200.0
            pickinfo.entity:AddPointForce((nextpos - pos):Normalize() * force, pickinfo.position)
        end

		if isnumber(pickinfo.entity.health) then
			if isfunction(pickinfo.entity.Damage) then
				pickinfo.entity:Damage(self.damage, self.owner)
			end
		end
        
        self:SetPosition(pickinfo.position)
        self:SetHidden(true)
		
        -- Bullet hole decal
        self.decal:SetPosition(pickinfo.position, true)
        local scale = self.decal.scale
        scale = scale * TransformVector(1, 0, 0, nil, pickinfo.entity):Length()
		if GetHmd() ~= nil then scale = scale * 0.35 end-- This needs to be much smaller in VR
        self.decal:SetParent(pickinfo.entity)
        self.decal:SetScale(scale)
        self.decal:SetHidden(false)
        self.decal:AlignToVector(pickinfo.normal)
        self.decal:Turn(0.0, 0.0, Random(360.0))
		self.decal:SetHidden(false)

        -- Smoke particles
        self.emitters[1]:SetPosition(pickinfo.position)
        self.emitters[1]:SetParticleVelocity(pickinfo.normal)
		if GetHmd() ~= nil then
			-- Adjust appearance for VR
			self.emitters[1]:SetParticleSize(0.02, 0.02)
			self.emitters[1]:SetParticleScale(0.05, 0.2)
			self.emitters[1]:SetParticleVelocity(pickinfo.normal * 2)
			self.emitters[1]:SetEmissionFrequency(100)
		end
        self.emitters[1]:SetHidden(false)
        self.emitters[1]:Play()
		
        --[[
        --TODO: Add ricochet / chunks
        self.emitters[2]:SetPosition(pickinfo.position)
        self.emitters[2]:SetParticleVelocity(pickinfo.normal * 4.0)
        self.emitters[2]:SetHidden(false)
        self.emitters[2]:Play()
        ]]
		
        if #self.impactsounds > 0 then
            local index = Floor(Random(1, #self.impactsounds))
            local sound = self.impactsounds[index]
            if sound then self:EmitSound(sound, 10, 1, 1, false) end
        end
    else
        self:SetPosition(nextpos)
    end
end
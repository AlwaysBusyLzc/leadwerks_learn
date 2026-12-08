---@class Monster : Entity
Monster = {}

Monster.health = 100--"Health"
Monster.enabled = true--"Enabled"
Monster.team = 2--"Team" ["Good", "Bad", "Neutral"]
Monster.alertsound = ""--"Alert sound" SOUND
Monster.attacksound1 = ""--"Attack sound 1" SOUND
Monster.attacksound2 = ""--"Attack sound 2" SOUND
Monster.target = nil--"Target"
Monster.alive = true
Monster.nextscanfortargettime = 0
Monster.scanrange = 100
Monster.eyeheight = 1.65
Monster.sound_attack = {}
Monster.navmeshindex = 1
Monster.damage = 20
Monster.meleedamage = 20

---@param self Monster
function Monster:Enable()--in
    if self.sound_alert then self.sound_alert:Play() end
    Entity(self):Enable()
end

---@param self Monster
function Monster:Start()

    local model = Model(self)

    if model then
        local seq = model:FindAnimation("attack1")
        if seq ~= 0 then
            local count = model:CountAnimationFrames(seq)
            model.skeleton:AddHook(seq, count - 1, Monster.EndAttackHook, self)
        end
        
        seq = model:FindAnimation("attack2")
        if seq ~= 0 then
            local count = model:CountAnimationFrames(seq)
            model.skeleton:AddHook(seq, count - 1, Monster.EndAttackHook, self)
        end
    end
    
    if self.navmesh then
        self.agent = CreateNavAgent(self.navmesh, 0.5, 1.8)
        self.agent:SetPosition(self:GetPosition(true))
        self.agent:SetRotation(self:GetRotation(true).y)
        self:SetPosition(0, 0, 0)
        self:SetRotation(0, 180, 0)
        self:Attach(self.agent)
    end
    
    self:SetNavObstacle(false)
    self:SetCollisionType(COLLISION_PLAYER)
    self:SetMass(0)
    self:SetPhysicsMode(PHYSICS_RIGIDBODY)

    --entity:AddTag("player")
end

---@param self Monster
function Monster:Load(properties, binstream, scene, flags, extra)

	if isboolean(properties.enabled) and properties.enabled == false then
		self:Disable()
	end

    if type(properties.alertsound) == "string" then
        self.sound_alert = LoadSound(properties.alertsound)
    end

    for n = 1, 2 do
        local key = "attacksound" .. tostring(n)
        if type(properties[key]) == "string" then
            self.sound_attack[n] = LoadSound(properties[key])
        end
    end

    self.navmesh = nil
    if #scene.navmeshes > 0 then
        self.navmesh = scene.navmeshes[self.navmeshindex]
    end

    return true
end

---@param skeleton Skeleton
---@param monster Monster
function Monster.EndAttackHook(skeleton, monster)  
    -- Uncomment the following block if you want to implement the attack logic
    -- if not monster.attackfinished then
    --     monster.attackfinished = true
    --     local target = monster.target:lock()
    --     local entity = monster:GetEntity()
    --     local attackrange = 2.5
    --     if entity:GetDistance(target) < attackrange then
    --         for _, c in ipairs(target.components) do
    --             local base = c:As("BaseComponent")
    --             if base then base:Damage(1, entity) end
    --         end
    --     end
    -- end
    monster.attacking = false
end

---@param self Monster
---@param amount number
---@param attacker Entity
function Monster:Damage(amount, attacker)
    if self.health <= 0 then return end
	self.health = self.health - amount
    if self.health <= 0 then
        self:Kill()
	else
		if self.target == nil and attacker ~= self then self.target = attacker end --Make him angry if someone hurts him!    
	end
end

---@param self Monster
function Monster:Kill()
    if not self.alive then return end
    local model = Model(self)
    self.alive = false
    if model then model:Animate("death", 1, 250, ANIMATION_ONCE) end
    if self.agent then
        self.agent:Stop()
        self:Detach()
        self.agent = nil
    end
    self:SetCollisionType(COLLISION_NONE)
    self:SetPickMode(PICK_NONE)
    self:Disable()
end

---@param self Monster
function Monster:Update()
    if self.health <= 0 then
        self:Disable()
        return
    end    
    
    local model = Model(self)

    -- Stop attacking if target is dead
    if self.target then
        if self.target.health ~= nil and type(self.target.health) == "number" and self.target.health <= 0 then
            self.target = nil
            if self.agent then self.agent:Stop() end
        end
    end

    if self.attacking and self.target then
        if self.agent then
            local a = ATan(self.matrix.t.x - self.target.matrix.t.x, self.matrix.t.z - self.target.matrix.t.z)
            self.agent:SetRotation(a + 180)
        end
        if not self.attackfinished then
            local world = self:GetWorld()
            if world then
                if world:GetTime() - self.meleeattacktime > 300 then
                    self.attackfinished = true
                    local pos = self:GetPosition(true)
                    local dest = self.target:GetPosition(true) + self.target:GetVelocity()
                    local attackrange = 3.0
                    if pos:DistanceToPoint(dest) < attackrange then
						if isfunction(self.target.Damage) then
							self.target:Damage(self.meleedamage, self)
						end
                        if self.target.health <= 0 then self.target = nil end
                    end
                end
            end
        end
        return
    end
    
    if not self.target then self:ScanForTarget() end

    if self.target then
        if self.attacking == false and self:GetDistance(self.target) > 3.0 then
            if self.agent then
                self.agent:Navigate(self.target:GetPosition(true))
                self.agent:SetMaxSpeed(6)
            end
            if model then
                model:Animate("run")
            end
        else
            if self.agent then self.agent:Stop() end
            if not self.attacking then
                if self.world then self.meleeattacktime = self.world:GetTime() end
                local index = Ceil(math.random(1, 2))
                if model then model:Animate("attack" .. tostring(index), 1, 100, ANIMATION_ONCE) end
                if Ceil(Random(0, 2)) == 0 then
                    index = Ceil(Random(1, 2))
                    if self.sound_attack[index] then self:EmitSound(self.sound_attack[index]) end
                end
                self.attacking = true
                self.attackfinished = false
            end
        end
    else
        if model then model:Animate("idle", 1.0, 250, ANIMATION_LOOP, math.random(1000)) end
    end
end

---@param entity Entity
---@param extra Object
function Monster.RayFilter(entity, extra)
    local ctype = entity:GetCollisionType()
    return ctype == COLLISION_SCENE or ctype == COLLISION_PROP
end

---@param self Monster
function Monster:ScanForTarget()
    if self.world then
        -- We only want to perform this about twice each second, staggering the operation between different entities
        local now = self.world:GetTime()
        if now < self.nextscanfortargettime then
            return
        end
        self.nextscanfortargettime = now + math.random(300, 500)

        local temp = self:GetPickMode()
        self:SetPickMode(PICK_NONE)

        local players = self.world:GetEntities("health", ">", 0, "team", "~=", self.team, "team", "~=", nil)
        local dist
        for n = 1, #players do
			local player = players[n]              
			dist = player:GetDistance(self)
			if dist < self.scanrange then             
				local temp2 = player:GetPickMode()
				player:SetPickMode(PICK_NONE)
				local A = self:GetPosition(true) + Vec3(0, self.eyeheight, 0)
				local B =  player:GetPosition(true)
				B.y = B.y + 0.5
				local pick = self.world:Pick(A, B, 0, false)
				player:SetPickMode(temp2)
				if not pick.success then
					self.target = player
					if self.sound_alert then self:EmitSound(self.sound_alert, 50) end
					break
				end
            end
        end
        self:SetPickMode(temp)
    end
end

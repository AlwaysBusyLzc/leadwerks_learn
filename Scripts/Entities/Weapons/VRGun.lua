---@class VRGun : Entity
VRGun = {}
VRGun.equipped = -1
VRGun.firing = false
VRGun.kickback = 0
VRGun.bullets = {}
VRGun.projectile = "Models/Weapons/Bullet/bullet.pfb"--"Projectile" PREFAB

---@param self VRGun
function VRGun:Start()
    	
	self.muzzlelight = CreatePointLight(self.world)
    self.muzzlelight:SetShadows(false)
    self.muzzlelight:SetColor(1.0, 0.9, 0.4)
    self.muzzlelight:SetHidden(true)
    self.muzzlelight:SetRange(3)

	self.sound_fire = {}
    self.sound_fire[1] = LoadSound("Sound/Weapons/Pistol/shoot1.wav")
    self.sound_fire[2] = LoadSound("Sound/Weapons/Pistol/shoot2.wav")
    self.sound_fire[3] = LoadSound("Sound/Weapons/Pistol/shoot3.wav")
    self.sound_fire[4] = LoadSound("Sound/Weapons/Pistol/shoot4.wav")
    
    self.muzzle = self:FindChild("muzzle", false)
    if self.muzzle ~= nil then self.muzzle:SetHidden(true) end

    if self:GetMass() == 0 then self:SetMass(1) end

    self.attachmentpoints = {}
	self.attachorientation = {}
	self.attachmentpoints[1] = self:FindChild("attach_left", false)
    self.attachmentpoints[2] = self:FindChild("attach_right", false)
	local n
	for n = 1,2 do
        if self.attachmentpoints[n] ~= nil then
            self.attachmentpoints[n]:SetHidden(true)
            self.attachorientation[n] = self.matrix:Inverse() * self.attachmentpoints[n].matrix
		end
	end
end

---@param self VRGun
function VRGun:Update()
    self:UpdateBullets()
end

---@param self VRGun
---@param hand number
function VRGun:Equip(hand)
    self.firing = true-- This prevents accidentally firing when picking up, which happens a lot
    self.equipped = hand
end

function VRGun:Unequip()
    self.firing = false
    self.equipped = -1
	self.muzzlelight:SetHidden(true)
end

function VRGun:Animate(player)
    if self.equipped == -1 then return end
	
    if not self.muzzlelight:GetHidden() then
        local c = self.muzzlelight.color
        c = c * (1.0 - 0.2 * self.world:GetSpeed())
        if c.r < 0.001 and c.g < 0.001 and c.b <= 0.001 then self.muzzlelight:SetHidden(true) end
        self.muzzlelight:SetColor(c)
    end

    local trigger = player.hmd.controllers[self.equipped]:GetAxis(VRAXIS_TRIGGER).x
    if self.firing then
        if trigger < 0.25 then self.firing = false end
    elseif trigger > 0.5 then
        self.firing = true
        if self.muzzle ~= nil then
            self.muzzlelight:SetPosition(self.muzzle:GetPosition(true))
        else
            self.muzzlelight:SetPosition(self:GetPosition(true))
		end
        self.muzzlelight:SetHidden(false)
        self.muzzlelight:SetColor(Vec4(1, 0.7, 0.4, 0.5) * 2.0)
        local sound = self.sound_fire[Round(Random(1, 4))]
        if sound ~= nil then self:EmitSound(sound) end
        player.hmd.controllers[self.equipped]:Rumble(50, 1, 200)
        self.kickback = 1
        if self.muzzle ~= nil then
			if self.projectile ~= nil then
				local bullet = self.projectile:Instantiate(self.world)
				bullet:SetHidden(false)
				bullet:SetPosition(self.muzzle:GetPosition(true))
				bullet:SetRotation(self.muzzle:GetQuaternion(true))
				bullet:Enable()
				table.insert(self.bullets, bullet)
			end
        end
    end
	
    -- Display gun kickback when firing
	local rmat = Mat4(Vec3(0), Vec3(-self.kickback * 15, 0, 0), Vec3(1))
    local m = player.hands[self.equipped].defaultorientation * rmat
    player.hands[self.equipped].model:SetAttachmentMatrix(m)
    if player.hands[self.equipped].grabbedentity ~= nil then
        local gm = player.hands[self.equipped].defaultorientation:Inverse() * player.hands[self.equipped].grabattachorientation
        gm = m * gm;
        player.hands[self.equipped].grabbedentity:SetAttachmentMatrix(gm)
	end
	
    if self.kickback > 0 then self.kickback = self.kickback * (1 - 0.5 * self.world:GetSpeed()) end
end

function VRGun:UpdateBullets()
    local i = 1
    while i <= #self.bullets do
        if self.bullets[i]:GetHidden() then
            table.remove(self.bullets, i)
        else
            i = i + 1
        end
    end
end

---@param self VRGun
function VRGun:Load(properties, binstream, scene, flags, extra)	
	self.projectile = nil
	if type(properties.projectile) == "string" then
		self.projectile = LoadPrefab(self.world, properties.projectile);
		if self.projectile then
            local n
            for n = 1, #self.projectile.components do
                self.projectile.components[n]:Disable()
            end
        end
	end
	if self.projectile == nil then Print("Error: VRGun projectile is nil") end
	return true
end
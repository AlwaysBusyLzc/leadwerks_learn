---@class LaserPointer : Entity
LaserPointer = {}
LaserPointer.equipped = -1

---@param self LaserPointer
function LaserPointer:Start()

    self.sprite = CreateSprite(self.world, 1, 1)
	self.sprite:SetScale(0.0005, 1, 1)
    self.sprite:SetColor(0, 1, 0)
    self.sprite:SetViewMode(SPRITEVIEW_ZROTATION)
    self.sprite:SetHidden(true)
    self.sprite:SetParent(self, false)

    self.decal = CreateDecal(self.world)
    self.decal:SetMaterial(LoadMaterial("Materials/Effects/laser.mat"))
    self.decal:SetColor(0, 1, 0)
    self.decal:SetEmissionColor(0, 1, 0)
    self.decal:SetHidden(true)
    self.decal:SetScale(0.025)
    self.decal:SetParent(self, false)
	
    self.attachmentpoints = {}
	self.attachorientation = {}
	self.attachmentpoints[1] = self:FindChild("attach_left", false)
    self.attachmentpoints[2] = self:FindChild("attach_right", false)
	local n
	for n = 1, 2 do
        if self.attachmentpoints[n] ~= nil then
            self.attachmentpoints[n]:SetHidden(true)
            self.attachorientation[n] = self.matrix:Inverse() * self.attachmentpoints[n].matrix
		end
	end
	
	if self:GetMass() == 0 then self:SetMass(1) end
end

---@param self LaserPointer
function LaserPointer:Equip(hand)
    self.equipped = hand
end

---@param self LaserPointer
function LaserPointer:Unequip()
    self.sprite:SetHidden(true)
    self.decal:SetHidden(true)
    self.equipped = -1
end

---@param self LaserPointer
---@param player VRPlayer
function LaserPointer:Animate(player)

    if self.equipped == -1 then return end
	
    self.sprite:SetHidden(false)

    local p0 = self:GetPosition(true)
    local p1 = TransformPoint(0, 0, 100, self, nil)

    local temp = self:GetPickMode()
    self:SetPickMode(PICK_NONE)
    local pickinfo = self.world:Pick(p0, p1, 0, true)
    self:SetPickMode(temp)

    if pickinfo.entity ~= nil then p1 = pickinfo.position end
    local delta = p1 - p0
    self.sprite:AlignToVector(delta, 2)
    self.sprite:SetPosition((p0 + p1) * 0.5, true)
    self.sprite:SetScale(0.0005, delta:Length(), 1)
	self.sprite:Sync()
	
    if pickinfo.entity ~= nil then
        self.decal:SetPosition(p1, true)
        self.decal:SetHidden(false)
    else
        self.decal:SetHidden(true)
    end
end

---@class CollisionTrigger : Entity
CollisionTrigger = {}

CollisionTrigger.once = false--"Only once"
CollisionTrigger.enabled = true--"Enabled"

---@param self CollisionTrigger
function CollisionTrigger:Start()
	if self.enabled == false then self:Disable() end
	self.enabled = nil--this is only needed as a hint to the editor to display the property
    if self:GetCollisionType() == COLLISION_TRIGGER then
        self:SetRenderLayers(0)
        self:SetShadows(false)
        self:SetPickMode(PICK_NONE)
    end
end

---@param self CollisionTrigger
function CollisionTrigger:Collide(collidedEntity, position, normal, speed)--out
    if not self:GetEnabled() then return end
    if self.once then
        self:Disable()
    end
end

---@param self CollisionTrigger
function CollisionTrigger:Disable()
    Entity(self):Disable()
end

---@param self CollisionTrigger
function CollisionTrigger:Enable()
    Entity(self):Enable()
end
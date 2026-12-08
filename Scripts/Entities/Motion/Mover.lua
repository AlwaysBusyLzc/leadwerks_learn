---@class Mover : Entity
Mover = {}

Mover.movementspeed = Vec3(0)--"Movement"
Mover.rotationspeed = Vec3(0,1,0)--"Rotation"
Mover.globalcoords = false--"World space"

---@param self Mover
function Mover:Update()
    if self.globalcoords then
        self:Translate(self.movementspeed / 60, true)
    else
        self:Move(self.movementspeed / 60)
    end	
    self:Turn(self.rotationspeed / 60, self.globalcoords)
end
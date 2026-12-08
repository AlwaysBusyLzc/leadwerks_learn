---@class SlidingDoor : Entity
SlidingDoor = {}

SlidingDoor.movement = Vec3(128,0,0)--"Movement"
SlidingDoor.movespeed = 100--"Speed"
SlidingDoor.maxforce = 1000.0--"Max force"
SlidingDoor.openstate = false--"Start opened"
SlidingDoor.enabled = true --"Enabled" 
SlidingDoor.closedelay = 3000--"Delay"
SlidingDoor.offset = Vec3(0)
SlidingDoor.storedmass = 0
SlidingDoor.fullyopened = false
SlidingDoor.fullyclosed = false
SlidingDoor.distance = 1

---@param self SlidingDoor
function SlidingDoor:Enable()--in
     Entity(self):Enable()
end

---@param self SlidingDoor
function SlidingDoor:BuildJoint()
    if not self.joint then
        self.storedmass = self:GetMass()
        
        if self.storedmass == 0.0 then
            self.storedmass = 10
            self:SetMass(self.storedmass)
        end
        
        self.startposition = self:GetPosition(true)
        local parent = self:GetParent()
        
        if not parent or parent:GetMass() == 0.0 then
            self:SetGravityMode(false)
        end
        
        local position = self:GetPosition() + self.offset
        local translate = TransformNormal(self.movement.x, self.movement.y, self.movement.z, self, nil)
        self.joint = CreateSliderJoint(position, translate, parent, self)
        self.joint:SetMaxForce(0.0)
        self.joint:SetMotorSpeed(self.movespeed)
    end
end

---@param self SlidingDoor
function SlidingDoor:Start()
    self.storedmass = self:GetMass();
    if self.storedmass == 0 then self.storedmass = 10 end
    self:SetMass(0)
end

---@param self SlidingDoor
function SlidingDoor:Update()

	if self.closedelay > 0 and self.fullyopened == true then
		if type(self.opentime) == "number" then
			local now = self.world:GetTime()
			if now - self.opentime >= self.closedelay then
					self:Close()					
			end
		end
	end

    if self:GetMass() > 0 then
        local o = math.abs(self.joint:GetOffset())
        
        if self.openstate then
            if o ~= 0.0 then
                local dis = math.abs(o - self.distance)
                if dis == 0.0 then return end
                
                if dis < 0.01 then
                    if not self.fullyopened then
                        self:FireOutputs("FullyOpened")
                        self.joint:SetMaxForce(0)
                        self:SetMass(0)
                        self.fullyopened = true
						if self.closedelay > 0 then
							self.opentime = self.world:GetTime() + self.closedelay
						end
                    end
                end
            end
        else
            if o ~= 0.0 then
                if o < 0.01 then
                    if not self.fullyclosed then
                        self:FireOutputs("FullyClosed")
                        self:SetMass(0)
                        self.joint:SetMaxForce(0)
                        self.fullyclosed = true
                    end
                end
            end
        end
    end
end

---@param self SlidingDoor
function SlidingDoor:Open()--inout

	if self.closedelay > 0 then
		self.opentime = self.world:GetTime() + self.closedelay
	end

    if self.openstate then return end
    if not self:GetEnabled() then return end
    
    self:SetMass(self.storedmass)
    
    if not self.joint then 
        self:BuildJoint() 
    end
    
    self.fullyopened = false
    self.fullyclosed = false
    self.openstate = true
    
    local pos = self.position
    -- entity:SetPosition(pos + Vec3(1, 0, 0)) -- Triggers light refreshing early
    -- entity:SetPosition(pos)
    
    self.joint:SetMaxForce(self.maxforce)
    self.joint:SetPose(self.distance)
    
end

---@param self SlidingDoor
function SlidingDoor:Close()--inout
   	self.opentime = nil
    if not self.openstate then return end
    if not self:GetEnabled() then return end

    self:SetMass(self.storedmass)
    
    if not self.joint then 
        self:BuildJoint() 
    end
    
    self.fullyopened = false
    self.fullyclosed = false
    self.openstate = false
    
    -- self.joint:SetPose(0) -- Uncomment if needed
    local pos = self.position
    self.joint:SetMaxForce(self.maxforce)
    self.joint:SetPose(0)
    
    -- entity:SetPosition(pos + Vec3(1, 0, 0)) -- Triggers light refreshing early
    -- entity:SetPosition(pos)
    
end

---@param self SlidingDoor
function SlidingDoor:ToggleDoor()
    if self:GetEnabled() then
        if not self.openstate then
            self:Open()
        else
            self:Close()
        end
    end
end

---@param self SlidingDoor
function SlidingDoor:Use(user)
    if self:GetEnabled() then
        if self.openstate then
            self:Close()
        else
            self:Open()
        end
    end
end

---@param self SlidingDoor
function SlidingDoor:Save(properties, binstream, scene, flags, extra)
    properties.movement = self.movement * self.distance
    properties.movespeed = self.movespeed * 100
    return true
end

---@param self SlidingDoor
function SlidingDoor:Load(properties, binstream, scene, flags, extra)
    if type(properties.movement) == "table" and #properties.movement >= 3 then
        self.movement = Vec3(properties.movement[1], properties.movement[2], properties.movement[3])
        self.distance = self.movement:Length()
        self.distance = self.distance / 100
        self.movement = self.movement:Normalize()
    end
    if type(properties.movespeed) == "number" then
        self.movespeed = properties.movespeed / 100
    end
    if type(properties.openstate) == "boolean" then    
        self.openstate = properties.openstate
        if self.joint then
            if self.openstate then
                self:Open()
            else
                self:Close()
            end
        end
    end
    return true
end
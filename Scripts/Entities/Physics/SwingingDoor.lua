---@class SwingingDoor : Entity
SwingingDoor = {}

SwingingDoor.pin = Vec3(0,90,0)--"Rotation"
SwingingDoor.offset = Vec3(0)--"Offset"
SwingingDoor.movespeed = 60.0--"Speed"
SwingingDoor.maxforce = 60.0--"Max force"
SwingingDoor.openstate = false--"Start opened"
SwingingDoor.enabled = true--"Enabled"
SwingingDoor.closedelay = 3000--"Delay"
SwingingDoor.storedmass = 0
SwingingDoor.fullyopened = false
SwingingDoor.fullyclosed = false
SwingingDoor.distance = 90

---@param self SwingingDoor
function SwingingDoor:Enable()--in
     Entity(self):Enable()
end

---@param self SwingingDoor
function SwingingDoor:BuildJoint()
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
        
        local position = self:GetPosition() + self.offset / 100
        local translate = TransformNormal(self.pin.x, self.pin.y, self.pin.z, self, nil)
        self.joint = CreateHingeJoint(position, translate, parent, self)
        self.joint:SetMaxTorque(0.0)
        self.joint:SetMotorSpeed(self.movespeed)
    end
end

---@param self SwingingDoor
function SwingingDoor:Start()
    self.storedmass = self:GetMass();
    if self.storedmass == 0 then self.storedmass = 10 end
    self:SetMass(0)
end

---@param self SwingingDoor
function SwingingDoor:Update()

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
                
                if dis < 0.02 then
                    if not self.fullyopened then
                        self:FireOutputs("FullyOpened")
                        self.joint:SetMaxTorque(0)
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
                        self.joint:SetMaxTorque(0)
                        self.fullyclosed = true
                    end
                end
            end
        end
    end
end

---@param self SwingingDoor
function SwingingDoor:Open()--inout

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
    
    self.joint:SetMaxTorque(self.maxforce)
    self.joint:SetPose(self.distance)
    
end

---@param self SwingingDoor
function SwingingDoor:Close()--inout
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
    self.joint:SetMaxTorque(self.maxforce)
    self.joint:SetPose(0)
    
    -- entity:SetPosition(pos + Vec3(1, 0, 0)) -- Triggers light refreshing early
    -- entity:SetPosition(pos)
    
end

---@param self SwingingDoor
function SwingingDoor:ToggleDoor()
    if self:GetEnabled() then
        if not self.openstate then
            self:Open()
        else
            self:Close()
        end
    end
end

---@param self SwingingDoor
function SwingingDoor:Use(user)
    if self:GetEnabled() then
        if self.openstate then
            self:Close()
        else
            self:Open()
        end
    end
end

---@param self SwingingDoor
function SwingingDoor:Load(properties, binstream, scene, flags, extra)
	
    if isboolean(properties.enabled) then
		if not properties.enabled then self:Disable() end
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
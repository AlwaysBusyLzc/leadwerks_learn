---@class CameraControls : Entity
CameraControls = {}

CameraControls.freelookrotation = Vec3(0, 0, 0)
CameraControls.lookchange = Vec2(0, 0)
CameraControls.mousesmoothing = 1.0--"Mouse smoothing"
CameraControls.mouselookspeed = 1.0--"Look speed"
CameraControls.movespeed = 4.0--"Move speed"

---@param self CameraControls
function CameraControls:Start()
	self:ListenEvent(EVENT_WORLDPAUSE, self.world)
	self:ListenEvent(EVENT_WORLDRESUME, self.world)
end

---@param self CameraControls
function CameraControls:ProcessEvent(e)
	if e.id == EVENT_WORLDPAUSE then
		local camera = Camera(self)
		if camera then camera:SetMouseLook(false) end
	elseif e.id == EVENT_WORLDRESUME then
		local window = ActiveWindow()
		if window then
			local size = window:ClientSize()
			window:SetMousePosition(Round(size.x / 2), Round(size.y) / 2)
		end			
	end
end

---@param self CameraControls
function CameraControls:Update()
    local window = ActiveWindow()
    if window == nil then
        return
    end
    
	local center = window:ClientSize()
	center.x = Round(center.x * 0.5)
	center.y = Round(center.y * 0.5)
	
    if self.freelookstarted ~= true then
        self.freelookstarted = true
        self.freelookrotation = self:GetRotation(true)
    end
    
    local newmousepos = window:GetMousePosition()
	window:SetMousePosition(center.x, center.y)
	
	local smoothfactor = 0
	if self.mousesmoothing > 0 then
		smoothfactor = 1.0 - 1.0 / (1.0 + self.mousesmoothing);
	end
    self.lookchange.x = self.lookchange.x * smoothfactor + (newmousepos.y - center.y) * 0.1 * self.mouselookspeed * (1.0 - smoothfactor)
    self.lookchange.y = self.lookchange.y * smoothfactor + (newmousepos.x - center.x) * 0.1 * self.mouselookspeed * (1.0 - smoothfactor)
    
    if math.abs(self.lookchange.x) < 0.001 then
        self.lookchange.x = 0.0
    end
    
    if math.abs(self.lookchange.y) < 0.001 then
        self.lookchange.y = 0.0
    end
    
    if self.lookchange.x ~= 0.0 or self.lookchange.y ~= 0.0 then
        self.freelookrotation.x = self.freelookrotation.x + self.lookchange.x
        self.freelookrotation.y = self.freelookrotation.y + self.lookchange.y
        self:SetRotation(self.freelookrotation, true)
    end
    
    local speed = self.movespeed / 60.0
    
    if window:KeyDown(KEY_SHIFT) then
        speed = speed * 10.0
    elseif window:KeyDown(KEY_CONTROL) then
        speed = speed * 0.25
    end
    
    if window:KeyDown(KEY_E) then
        self:Translate(0, speed, 0)
    end
    
    if window:KeyDown(KEY_Q) then
        self:Translate(0, -speed, 0)
    end
    
    if window:KeyDown(KEY_D) then
        self:Move(speed, 0, 0)
    end
    
    if window:KeyDown(KEY_A) then
        self:Move(-speed, 0, 0)
    end
    
    if window:KeyDown(KEY_W) then
        self:Move(0, 0, speed)
    end
    
    if window:KeyDown(KEY_S) then
        self:Move(0, 0, -speed)
    end
end
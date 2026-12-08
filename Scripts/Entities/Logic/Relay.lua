---@class Relay : Entity
Relay = {}

Relay.signaltime = 0
Relay.delay = 0--"Delay"
Relay.enabled = true--"Enabled"
Relay.fastrefiring = true--"Fast refire"
Relay.once = false--"Only once"

---@param self Relay
function Relay:Start()
    self.Signal = Relay.Signal-- This is a bit of a hack to prevent the Signal outputs from automatically being fired immediately
end

---@param self Relay
function Relay:Update()
    if self.signaltime > 0 then
        local now = self.entity.world:GetTime() 
        if now > self.signaltime then
            self:FireOutputs("Signal")
            self.signaltime = 0
        end
    end
end

---@param self Relay
function Relay:Signal()--inout
    if not self:GetEnabled() then return end    
    if self.delay > 0 then
        local now = self.entity.world:GetTime() 
        self.signaltime = now + self.delay * 1000
        if self.once then
            self:Disable()
        end
    else
        self:FireOutputs("Signal")
        self.signaltime = 0
    end
end
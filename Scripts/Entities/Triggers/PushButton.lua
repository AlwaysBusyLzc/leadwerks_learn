---@class PushButton : Entity
PushButton = {}

PushButton.enabled = true--"Enabled"
PushButton.once = true--"Only once"
PushButton.soundfile = ""--"Sound" SOUND
PushButton.soundvolume = 100--"Sound volume"
PushButton.soundrange = 1000--"Sound range"

---@param self PushButton
function PushButton:Start()
	if self.enabled == false then self:Disable() end
	if self.soundfile ~= "" then
		self.sound = LoadSound(self.soundfile)
	end
end

---@param self PushButton
function PushButton:Use(user)--out
	if self:GetEnabled() == false then return end
	if self.sound then self:EmitSound(self.sound, self.soundrange * 0.01, self.soundvolume * 0.01) end
	self:SetEmissionColor(0,1,0)
	if self.once then self:Disable() end
end
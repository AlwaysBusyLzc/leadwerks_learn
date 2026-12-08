---@class ChangeVisibility : Entity
ChangeVisibility = {}

ChangeVisibility.soundfile = ""--"Sound" SOUND
ChangeVisibility.soundvolume = 100--"Sound volume"
ChangeVisibility.soundrange = 1000--"Sound range"

---@param self ChangeVisibility
function ChangeVisibility:Start()
	if self.soundfile ~= "" then
		self.sound = LoadSound(self.soundfile)
	end
end

---@param self ChangeVisibility
function ChangeVisibility:Show()--inout
    self:SetHidden(false)
	if self.sound then self:EmitSound(self.sound, self.soundrange * 0.01, self.soundvolume * 0.01) end
end

---@param self ChangeVisibility
function ChangeVisibility:Hide()--inout
    self:SetHidden(true)
	if self.sound then self:EmitSound(self.sound, self.soundrange * 0.01, self.soundvolume * 0.01) end
end
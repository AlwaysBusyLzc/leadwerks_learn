---@class ChangeEmission : Entity
ChangeEmission = {}

ChangeEmission.color1 = Vec3(0)--"Color 1" COLOR
ChangeEmission.color2 = Vec3(0)--"Color 2" COLOR
ChangeEmission.color3 = Vec3(0)--"Color 3" COLOR
ChangeEmission.soundfile = ""--"Sound" SOUND
ChangeEmission.soundvolume = 100--"Sound volume"
ChangeEmission.soundrange = 1000--"Sound range"

---@param self ChangeEmission
function ChangeEmission:Start()
	if self.soundfile ~= "" then
		self.sound = LoadSound(self.soundfile)
	end
end

---@param self ChangeEmission
function ChangeEmission:SetColor1()--in
    self:SetEmissionColor(self.color1.r, self.color1.g, self.color1.b)
	if self.sound then self:EmitSound(self.sound, self.soundrange * 0.01, self.soundvolume * 0.01) end
end

---@param self ChangeEmission
function ChangeEmission:SetColor2()--in
    self:SetEmissionColor(self.color2.r, self.color2.g, self.color2.b)
	if self.sound then self:EmitSound(self.sound, self.soundrange * 0.01, self.soundvolume * 0.01) end
end

---@param self ChangeEmission
function ChangeEmission:SetColor3()--in
    self:SetEmissionColor(self.color3.r, self.color3.g, self.color3.b)
	if self.sound then self:EmitSound(self.sound, self.soundrange * 0.01, self.soundvolume * 0.01) end
end
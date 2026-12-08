---@class AmbientNoise : Entity
AmbientNoise = {}

AmbientNoise.enabled = true--"Enabled"
AmbientNoise.play = true--"Start playing"
AmbientNoise.loop = true--"Loop"
AmbientNoise.soundfile = ""--"Sound" SOUND
AmbientNoise.volume = 100--"Volume"
AmbientNoise.pitch = 100--"Pitch"
AmbientNoise.range = 1000--"Range"

AmbientNoise.targetvolume = 1
AmbientNoise.modulatedvolume = 1

---@param self AmbientNoise
function AmbientNoise:Enable()--in
     Entity(self):Enable()
end

---@param self AmbientNoise
function AmbientNoise:Start()
	if isstring(self.soundfile) and self.soundfile ~= "" then
		self.sound = LoadSound(self.soundfile)
		if self.sound and self:GetEnabled() and self.play then
			-- This will give us a small delay so the listener will be positioned before sounds start playing
			self.timer = CreateTimer(1000)
			self:ListenEvent(EVENT_TIMERTICK, self.timer)
		end
	end
end

---@param self AmbientNoise
function AmbientNoise:ProcessEvent(e)
    if e.id == EVENT_TIMERTICK then
        self.timer:Stop()
        self.timer = nil
        self:Play()
    end
    return false;
end

---@param self AmbientNoise
function AmbientNoise:Update()    
    self.modulatedvolume = MoveTowards(self.modulatedvolume, self.targetvolume, 0.01)
    if self.speaker then
        if self.modulatedvolume == 0.0 then
            self.speaker = nil
        else
            self.speaker:SetVolume(self.volume * 0.01 * self.modulatedvolume);
        end
    end
end

---@param self AmbientNoise
function AmbientNoise:FadeIn()--in
    self.targetvolume = 1
end

---@param self AmbientNoise
function AmbientNoise:FadeOut()--in
    self.targetvolume = 0
end

---@param self AmbientNoise
function AmbientNoise:EndLoop()--in
    if self.speaker then self.speaker:SetLooping(false) end
    self.speaker = nil
end

---@param self AmbientNoise
function AmbientNoise:Stop()
    self:FadeOut()
end

---@param self AmbientNoise
function AmbientNoise:Play()--in
    if not isuserdata(self.sound) then return end
    if not self:GetEnabled() then return end
	
    self.targetvolume = 1.0
    if not self.speaker then self.modulatedvolume = 1.0 end

    -- If a looping sound is already being played, don't play it again
    if self.loop and self.speaker and self.speaker:GetState() == SPEAKER_PLAYING then
        self.speaker:SetVolume(self.volume * self.modulatedvolume * 0.01)
        self.speaker:SetPitch(self.pitch * 0.01)
        self.speaker:SetRange(self.range * 0.01)
        return
    end

    self.speaker = self:EmitSound(self.sound, self.range * 0.01, self.volume * 0.01, self.pitch * 0.01, self.loop)
    if not self.loop then self.speaker = nil end
end
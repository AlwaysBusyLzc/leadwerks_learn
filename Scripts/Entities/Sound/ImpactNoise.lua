---@class ImpactNoise : Entity
ImpactNoise = {}

ImpactNoise.sounds = {}
ImpactNoise.lastplaytime = 0
ImpactNoise.MaxSounds = 3
ImpactNoise.minspeed = 2
ImpactNoise.range = 10--"Range"
ImpactNoise.sound1 = ""--"Sound 1" SOUND
ImpactNoise.sound2 = ""--"Sound 2" SOUND
ImpactNoise.sound3 = ""--"Sound 3" SOUND
ImpactNoise.force = Vec3(0,0,0)--"Force"

---@param self ImpactNoise
function ImpactNoise:ApplyForce()--in
	self:AddForce(self.force)
end

---@param self ImpactNoise
function ImpactNoise:Collide(collidedentity, position, normal, speed)
    if speed < self.minspeed then return end
    if #self.sounds == 0 then return end
    local now = self.world:GetTime()
    if now - self.lastplaytime < 200 then return end
    self.lastplaytime = now
    local index = Round(Random(1, #self.sounds))
    if self.sounds[index] then
		self:EmitSound(self.sounds[index])
	end
end

---@param self ImpactNoise
function ImpactNoise:Load(properties, binstream, scene, flags, extra)
    if type(properties.range) == "number" then
        self.range = properties.range / 100
    end

    local n
    for n = 1, self.MaxSounds do
        local key = "sound" .. tostring(n)
        if type(properties[key]) == "string" then
            if properties[key] ~= "" then
                local sound = LoadSound(properties[key])
                if sound then table.insert(self.sounds, sound) end
            end
        end
    end

    return true
end

---@param self ImpactNoise
function ImpactNoise:Save(properties, binstream, scene, flags, extra)
    properties.range = self.range * 100

    local n
    for n = 1, #self.sounds do
        if self.sounds[n] then
            local key = "sound" .. tostring(n);
            properties[key] = RelativePath(self.sounds[n].path)
        end
    end

    return true
end
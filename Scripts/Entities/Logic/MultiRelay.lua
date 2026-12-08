---@class MultiRelay : Entity
MultiRelay = {}

MultiRelay.delay1 = 0--"Delay 1"
MultiRelay.delay2 = 0--"Delay 2"
MultiRelay.delay3 = 0--"Delay 3"
MultiRelay.delay4 = 0--"Delay 4"
MultiRelay.delay5 = 0--"Delay 5"
MultiRelay.delay6 = 0--"Delay 6"
MultiRelay.delay7 = 0--"Delay 7"
MultiRelay.delay8 = 0--"Delay 8"

---@param self MultiRelay
function MultiRelay:Output1()--out
end

---@param self MultiRelay
function MultiRelay:Output2()--out
end

---@param self MultiRelay
function MultiRelay:Output3()--out
end

---@param self MultiRelay
function MultiRelay:Output4()--out
end

---@param self MultiRelay
function MultiRelay:Output5()--out
end

---@param self MultiRelay
function MultiRelay:Output6()--out
end

---@param self MultiRelay
function MultiRelay:Output7()--out
end

---@param self MultiRelay
function MultiRelay:Output8()--out
end

---@param self MultiRelay
function MultiRelay:Update()
	if self.queue ~= nil and #self.queue > 0 then
		local time = self.world:GetTime()
		local n = 1
		while n <= #self.queue do
			if time > self.queue[n].time then
				self.queue[n].func(self)
				table.remove(self.queue, n)
			else
				n = n + 1
			end
		end
	end
end

---@param self MultiRelay
function MultiRelay:Signal()--in
	if not self:GetEnabled() then return end
	if self.queue == nil then self.queue = {} end
	local time = self.world:GetTime()
	if self.delay1 == 0 then
		self:Output1()
	else
		local t = {}
		t.time = time + self.delay1 * 1000
		t.func = self.Output1
		table.insert(self.queue, t)
	end
	if self.delay2 == 0 then
		self:Output2()
	else
		local t = {}
		t.time = time + self.delay2 * 1000
		t.func = self.Output2
		table.insert(self.queue, t)
	end
	if self.delay3 == 0 then
		self:Output3()
	else
		local t = {}
		t.time = time + self.delay3 * 1000
		t.func = self.Output3
		table.insert(self.queue, t)
	end
	if self.delay4 == 0 then
		self:Output4()
	else
		local t = {}
		t.time = time + self.delay4 * 1000
		t.func = self.Output4
		table.insert(self.queue, t)
	end
	if self.delay5 == 0 then
		self:Output5()
	else
		local t = {}
		t.time = time + self.delay5 * 1000
		t.func = self.Output5
		table.insert(self.queue, t)
	end
	if self.delay6 == 0 then
		self:Output6()
	else
		local t = {}
		t.time = time + self.delay6 * 1000
		t.func = self.Output6
		table.insert(self.queue, t)
	end
	if self.delay7 == 0 then
		self:Output7()
	else
		local t = {}
		t.time = time + self.delay7 * 1000
		t.func = self.Output7
		table.insert(self.queue, t)
	end
	if self.delay8 == 0 then
		self:Output8()
	else
		local t = {}
		t.time = time + self.delay8 * 1000
		t.func = self.Output8
		table.insert(self.queue, t)
	end
end
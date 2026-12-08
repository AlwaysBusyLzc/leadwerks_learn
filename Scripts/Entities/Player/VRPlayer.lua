---@class VRPlayer : Entity
VRPlayer = {}
VRHand = {}

-- New collision types
COLLISION_LEFTHAND = 100
COLLISION_RIGHTHAND = 101
--COLLISION_BOTHHANDS = 102
COLLISION_VRBODY = 103

VRPlayer.playerradius = 0.2
VRPlayer.playerheight = 1.8
VRPlayer.stepheight = 0.5
VRPlayer.stickthreshold = 0.95
VRPlayer.offsetposition = Vec3(0)
VRPlayer.offsetrotation = 0
VRPlayer.health = 100
VRPlayer.team = 0

---@param self SwingingDoor
function VRPlayer:Start()
	
	self.thumbstickpushed = {}
	
	self:SetHidden(true)
	local world = self.world
	
	SetHrtf(true)
	
	-- Custom collision responses for VR collision types
	world:SetCollisionResponse(COLLISION_LEFTHAND, COLLISION_SCENE, COLLISION_COLLIDE)
	world:SetCollisionResponse(COLLISION_LEFTHAND, COLLISION_PROP, COLLISION_COLLIDE)
	world:SetCollisionResponse(COLLISION_RIGHTHAND, COLLISION_SCENE, COLLISION_COLLIDE)
	world:SetCollisionResponse(COLLISION_RIGHTHAND, COLLISION_PROP, COLLISION_COLLIDE)
	--world:SetCollisionResponse(COLLISION_BOTHHANDS, COLLISION_SCENE, COLLISION_COLLIDE)
	--world:SetCollisionResponse(COLLISION_BOTHHANDS, COLLISION_PROP, COLLISION_COLLIDE)
	--world:SetCollisionResponse(COLLISION_BOTHHANDS, COLLISION_LEFTHAND, COLLISION_COLLIDE)
	--world:SetCollisionResponse(COLLISION_BOTHHANDS, COLLISION_RIGHTHAND, COLLISION_COLLIDE)
	--world:SetCollisionResponse(COLLISION_BOTHHANDS, COLLISION_BOTHHANDS, COLLISION_COLLIDE)
	world:SetCollisionResponse(COLLISION_VRBODY, COLLISION_PROP, COLLISION_COLLIDE)
	world:SetCollisionResponse(COLLISION_VRBODY, COLLISION_SCENE, COLLISION_COLLIDE)
	world:SetCollisionResponse(COLLISION_VRBODY, COLLISION_PLAYER, COLLISION_COLLIDE)
	
	-- Used for collision testing
	self.body = CreateCylinder(world, self.playerradius, self.playerheight - self.stepheight)
	self.body:SetCollisionType(COLLISION_NONE)
	self.body:SetHidden(true)
	
	self.teleporterbase = CreateDecal(world)
	self.teleporterbase:SetMaterial(LoadMaterial("Materials/Effects/teleport.mat"))
	self.teleporterbase:SetScale(0.5, 0.5, 0.1)
	self.teleporterbase:SetRotation(90, 0, 0)
	self.teleporterbase:SetProjectionMode(DECALPROJECTION_PLANAR)
	self.teleporterbase:SetPickMode(PICK_NONE)
	self.teleporterbase:SetCollider(nullptr)
	self.teleporterbase:SetCollisionType(COLLISION_NONE)
	self.teleporterbase:SetHidden(true)

	self.teleporterbeam = CreateSprite(world, 1, 1)
	self.teleporterbeam:SetViewMode(SPRITEVIEW_ZROTATION)
	self.teleporterbeam:SetHidden(true)

	self.hmd = GetHmd(world)
	if self.hmd == nil then
		Print("Error: Failed to initialize HMD")
		return
	end
	
	self.offsetposition = self:GetPosition(true)
	self.offsetrotation = self:GetRotation(true).y
	self.hmd:SetOffset(self.offsetposition, Vec3(0, self.offsetrotation, 0))
	
	self.hmd.cameras[1]:ClearPostEffects()
	self.hmd.cameras[2]:ClearPostEffects()

	self:LoadHands()
end

function VRPlayer:LoadHands()
	local world = self.world
	
	local offset = Vec3(-0.04, 0.04, -0.01)
	local pitch = 70
	local yaw = 10
	local roll = 5

	self.hands = {}
	self.hands[1] = {}
	self.hands[2] = {}
	
	self.hands[1].model = LoadModel(world, "Models/VR/Hands/left.mdl");
	if self.hands[1].model == nil then self.hands[1].model = CreateModel(world) end
	if self.hands[1].model ~= nil then
		self.hands[1].model:SetMatrix(Mat4(1.0))
		self.hands[1].model:SetRotation(5, 0, 0)
		self.hands[1].model:Move(offset)
		self.hands[1].model:Turn(pitch, 0, 0)
		self.hands[1].model:Turn(0, yaw, 0)
		self.hands[1].model:Turn(0, 0, roll)
		self.hands[1].collider = CreateCylinderCollider(0.05, 0.045, -0.026, -0.015, 0.015, 0, 0, 90)
	end
	
	self.hands[2].model = LoadModel(world, "Models/VR/Hands/right.mdl");
	if self.hands[2].model == nil then self.hands[2].model = CreateModel(world) end
	if self.hands[2].model ~= nil then
		self.hands[2].model:SetMatrix(Mat4(1.0))
		self.hands[2].model:SetRotation(5, 0, 0)
		self.hands[2].model:Move(-offset.x, offset.y, offset.z)
		self.hands[2].model:Turn(pitch, 0, 0)
		self.hands[2].model:Turn(0, -yaw, 0)
		self.hands[2].model:Turn(0, 0, -roll)
		self.hands[2].collider = CreateCylinderCollider(0.05, 0.045, 0.026, -0.015, 0.015, 0, 0, 90)
	end
	
	local suffix = {}
	suffix[1] = "l"
	suffix[2] = "r"
	for n = 1, 2 do
		
		local k,v
		for k,v in pairs(VRHand) do
			self.hands[n][k] = v
		end
		
		self.hands[n].frameswithnocollision = 0
		self.hands[n].collisionposition = Vec3(0)
		self.hands[n].offsetposition = Vec3(0)
		self.hands[n].offsetrotation = 0
		self.hands[n].attachmentstrength = 1
		self.hands[n].lastcollisionrumble = 0
		
		self.hands[n].recentlycollidedentities = {}
		self.hands[n].grabbedobjecttrackedorientation = {}
		
		self.hands[n].jointposition = Vec3(0)
		self.hands[n].jointrotation = Quat(0,0,0,1)
		
		self.hands[n].maxforce = 100
		self.hands[n].maxtorque = 10
		
		self.hands[n].fingerbones = {}
		self.hands[n].fingerrotation = {}
		self.hands[n].smoothfingerangle = {}
		self.hands[n].fingerangle = {}
		
		local k, f
		for f = 1, 5 do
			self.hands[n].fingerbones[f] = {}
			self.hands[n].smoothfingerangle[f] = {}
			self.hands[n].fingerangle[f] = {}
			self.hands[n].fingerrotation[f] = {}
			for k = 1, 3 do
				self.hands[n].smoothfingerangle[f][k] = 0
			end
		end
		
		self.hands[n].index = n;
		self.hands[n].defaultorientation = self.hands[n].model.matrix

		self.hands[n].model:Attach(self.hmd.controllers[n], VRPOSE_GRIP)
		self.hands[n].model:SetPickMode(PICK_NONE)
		self.hands[n].model:SetShadows(false)
		self.hands[n].model:SetHidden(true)
		self.hands[n].model:SetGravityMode(false)
		self.hands[n].model:RecordCollisions(true)
		self.hands[n].offsetposition = self.hands[n].model.position
		self.hands[n].offsetrotation = self.hands[n].model.quaternion
		
		self.hands[n].attachmentpoint = CreatePivot(world)
		self.hands[n].attachmentpoint:Attach(self.hmd.controllers[n], VRPOSE_GRIP)
		
		self.hands[n].physicsentity = CreatePivot(world)
		self.hands[n].physicsentity:SetCollider(self.hands[n].collider)
		self.hands[n].physicsentity:SetShadows(false)
		self.hands[n].physicsentity:SetCollisionType(COLLISION_LEFTHAND + n - 1)
		self.hands[n].physicsentity:SetMass(1)
		self.hands[n].physicsentity:SetGravityMode(false)
		self.hands[n].physicsentity:SetSweptCollision(true)
		self.hands[n].physicsentity:RecordCollisions(true)
		self.hands[n].physicsentity:SetSoftness(0)
		self.hands[n].physicsentity:SetElasticity(0)
		self.hands[n].physicsentity:SetFriction(0.2, 0.2)
		
		self.hands[n].model:SetCollisionType(COLLISION_NONE)
		self.hands[n].model:SetCollider(nil)
		
		self.hands[n].joint = CreateKinematicJoint(Vec3(0), self.hands[n].physicsentity)
		self.hands[n].joint:SetMaxForce(self.hands[n].maxforce)
		self.hands[n].joint:SetMaxTorque(self.hands[n].maxtorque)
		
		local skeleton = self.hands[n].model.skeleton
		if skeleton ~= nil then
			self.hands[n].fingerbones[1][1] = skeleton:FindBone("finger_thumb_0_" .. suffix[n])
			self.hands[n].fingerbones[1][2] = skeleton:FindBone("finger_thumb_1_" .. suffix[n])
			self.hands[n].fingerbones[1][3] = skeleton:FindBone("finger_thumb_2_" .. suffix[n])
			self.hands[n].fingerbones[2][1] = skeleton:FindBone("finger_index_0_" .. suffix[n])
			self.hands[n].fingerbones[2][2] = skeleton:FindBone("finger_index_1_" .. suffix[n])
			self.hands[n].fingerbones[2][3] = skeleton:FindBone("finger_index_2_" .. suffix[n])
			self.hands[n].fingerbones[3][1] = skeleton:FindBone("finger_middle_0_" .. suffix[n])
			self.hands[n].fingerbones[3][2] = skeleton:FindBone("finger_middle_1_" .. suffix[n])
			self.hands[n].fingerbones[3][3] = skeleton:FindBone("finger_middle_2_" .. suffix[n])
			self.hands[n].fingerbones[4][1] = skeleton:FindBone("finger_ring_0_" .. suffix[n])
			self.hands[n].fingerbones[4][2] = skeleton:FindBone("finger_ring_1_" .. suffix[n])
			self.hands[n].fingerbones[4][3] = skeleton:FindBone("finger_ring_2_" .. suffix[n])
			self.hands[n].fingerbones[5][1] = skeleton:FindBone("finger_pinky_0_" .. suffix[n])
			self.hands[n].fingerbones[5][2] = skeleton:FindBone("finger_pinky_1_" .. suffix[n])
			self.hands[n].fingerbones[5][3] = skeleton:FindBone("finger_pinky_2_" .. suffix[n])
		end
		
		-- Get starting rotations
		local i, k
		for i = 1, #self.hands[n].fingerbones do
			for k = 1, #self.hands[n].fingerbones[i] do
				self.hands[n].smoothfingerangle[i][k] = 0
				if self.hands[n].fingerbones[i][k] ~= nil then
					self.hands[n].fingerrotation[i][k] = self.hands[n].fingerbones[i][k]:GetQuaternion()
				end
			end
		end
		
	end
end

function VRHand:Transform(src, dst)

	local isrc = src:Inverse()
	local m
	
	m = isrc * self.physicsentity.matrix
	self.physicsentity:SetMatrix(dst * m)
	self.physicsentity:Sync()
	
	m = isrc * self.model.matrix
	self.model:SetMatrix(dst * m)
	self.model:Sync()
	
	m = isrc * self.attachmentpoint.matrix
	self.attachmentpoint:SetMatrix(dst * m)
	self.attachmentpoint:Sync()

	if self.grabbedentity ~= nil then
		m = isrc * self.grabbedentity.matrix
		self.grabbedentity:SetMatrix(dst * m)
		self.grabbedentity:Sync()
	end
	
	local jointpose = Mat4(self.jointposition, self.jointrotation, Vec3(1))
	m = isrc * jointpose;
	m = dst * m;
	self.jointposition = m[3].xyz
	self.jointrotation = m:GetQuaternion()
	self.joint:SetPose(self.jointposition, self.jointrotation)
end

function VRPlayer:GetHmdPose(adjusted)
	if adjusted == nil then adjusted = true end
	local eyepose = {}
	eyepose[1] = self.hmd:GetPose(VRPOSE_EYELEFT)
	eyepose[2] = self.hmd:GetPose(VRPOSE_EYERIGHT)
	local hmdpos = (self.hmd:GetPose(VRPOSE_EYELEFT, adjusted).t + self.hmd:GetPose(VRPOSE_EYELEFT, adjusted).t).xyz * 0.5-- Point between eyes
	hmdpos = hmdpos - eyepose[1][2].xyz * 0.14-- Move back a bit to approximate the spine position
	local m = eyepose[1]
	m[3].x = hmdpos.x; m[3].y = hmdpos.y; m[3].z = hmdpos.z
	return m
end

function VRPlayer:MoveSpace(distance)
	local m = self.hmd:GetPose(VRPOSE_EYELEFT)
	local z = m[2].xyz
	z.y = 0
	if z.x ~= 0 or z.z ~= 0 then
		local prev = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))

		local delta = z:Normalize() * distance
		
		-- Collision test
		local headpos = m.t.xyz
		self.body:SetPosition(headpos - Vec3(0, self.playerheight * 0.5, 0))
		self.body:SetCollisionType(COLLISION_VRBODY)
		local collisions = self.body:CollisionTest(headpos + delta, Vec3(0))
		if #collisions > 0 then delta = delta * collisions[1].time end
		self.body:SetCollisionType(COLLISION_NONE)
		
		self.offsetposition = self.offsetposition + delta
		self.hmd:SetOffset(self.offsetposition, Vec3(0, self.offsetrotation, 0))

		local current = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))
		self.hands[1]:Transform(prev, current)
		self.hands[2]:Transform(prev, current)
	end
end

function VRPlayer:TranslateSpace(translation)
	if translation.x == 0 and translation.y == 0 and translation.z == 0 then return end
	
	local prev = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))
	
	local delta = translation
	self.offsetposition = self.offsetposition + delta
	self.hmd:SetOffset(self.offsetposition, Vec3(0, self.offsetrotation, 0))
	 
	local current = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))
	self.hands[1]:Transform(prev, current)
	self.hands[2]:Transform(prev, current)
end

function VRPlayer:RotateSpace(angle)
	if angle == 0 then return end

	local prev = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))

	-- We need to rotate around the headset position, not around the space center
	local playerheight = self.offsetposition.y--Don't change this
	local m = self:GetHmdPose()
	local hmdpos = m[3].xyz
	local offsetmatrix = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))

	-- Recenter the offset space around the headset
	local identity = Mat4(1)
	local relativeoffset = TransformPoint(hmdpos, identity, offsetmatrix)

	-- Rotate the offset space
	offsetmatrix.t.x = hmdpos.x; offsetmatrix.t.z = hmdpos.z;
	local rmat = Mat4(Vec3(0), Vec3(0, angle,0), Vec3(1))
	offsetmatrix = offsetmatrix * rmat
	offsetmatrix.t.x = hmdpos.x; offsetmatrix.t.z = hmdpos.z
	
	-- Shift the offset space away from the headset
	relativeoffset = TransformVector(relativeoffset, offsetmatrix, identity)
	offsetmatrix.t.x = offsetmatrix.t.x - relativeoffset.x; offsetmatrix.t.z = offsetmatrix.t.z - relativeoffset.z
	offsetposition = offsetmatrix.t.xyz
	offsetposition.y = playerheight

	self.offsetrotation = self.offsetrotation + angle
	self.hmd:SetOffset(self.offsetposition, Vec3(0, self.offsetrotation, 0))
	
	local current = Mat4(self.offsetposition, Vec3(0, self.offsetrotation, 0), Vec3(1))
	self.hands[1]:Transform(prev, current)
	self.hands[2]:Transform(prev, current)
end

-- Dash and turn
function VRPlayer:UpdateDash(hand)
	if self.hmd.controllers[hand]:GetActive() then
		local v = self.hmd.controllers[hand]:GetAxis(VRAXIS_THUMBSTICK)
		if self.thumbstickpushed[hand] == false then
			if v:Length() > self.stickthreshold then
				self.thumbstickpushed[hand] = true
				local a = Mod(ATan(v.y, v.x), 360)
				if a > 45 and a < 135 then
					self:MoveSpace(1)
				elseif a >= 135 and a <= 225 then
					self:RotateSpace(-45)
				elseif (a <= 45 and a >= 0) or (a >= 315 and a <= 360) then
					self:RotateSpace(45)
				elseif a > 225 and a < 315 then
					self:MoveSpace(-1)
				end
			end
		else
			if v:Length() < 0.01 then self.thumbstickpushed[hand] = false end
		end
	end
end

-- Teleportation controls
function VRPlayer:UpdateTeleport(hand)
	if self.hmd.controllers[hand]:GetActive() then
		local v = self.hmd.controllers[hand]:GetAxis(VRAXIS_THUMBSTICK)
		if not self.thumbstickpushed[hand] then
			if v:Length() > self.stickthreshold then
				local a = Mod(ATan(v.y, v.x), 360)
				if a > 45 and a < 135 then
					self.thumbstickpushed[hand] = true
					self.teleportallowed = false
				end
			end
		else
			if v:Length() < 0.01 then
				self.thumbstickpushed[hand] = false
				if self.teleportallowed then
					self.teleportallowed = false
					local target = self.teleporterbase.position
					local hmdpose = self:GetHmdPose(true)-- Game space
					local rawpose = self:GetHmdPose(false)-- Real space, for player height
					target.y = target.y + rawpose[3].y
					self:TranslateSpace(target - hmdpose[3].xyz)
				end
			end
		end
	else
		self.thumbstickpushed[hand] = false
		self.teleportallowed = false
	end

	-- Update teleporter
	if self.thumbstickpushed[hand] then
		self.teleporterbase:SetHidden(false)
		local identity = Mat4(1)
		local aim = self.hmd.controllers[hand]:GetPose(VRPOSE_AIM)
		local p0 = aim[3].xyz
		local p1 = TransformPoint(0, 0, 10, aim, identity)
		local pickinfo = self.teleporterbase.world:Pick(p0, p1, 0, true)
		self.teleportallowed = true
		if pickinfo.entity ~= nil then
			if pickinfo.normal.y > 0.707 then
				p1 = pickinfo.position
				local cpos = Vec3(pickinfo.position.x, pickinfo.position.y, pickinfo.position.z)
				cpos.y = cpos.y + self.stepheight + (self.playerheight - self.stepheight) * 0.5
				self.body:SetPosition(cpos)
				self.body:SetCollisionType(COLLISION_VRBODY)
				local hits = self.body:CollisionTest()
				self.body:SetCollisionType(COLLISION_NONE)
				if #hits > 0 then self.teleportallowed = false end
			else
				self.teleportallowed = false
			end
		else
			self.teleportallowed = false
		end
		self.teleporterbase:SetPosition(p1)
	else
		self.teleporterbase:SetHidden(true)
	end
	if self.teleportallowed then
		self.teleporterbase:SetEmissionColor(0, 1, 0)
		self.teleporterbeam:SetColor(0, 1, 0)
	else
		self.teleporterbase:SetEmissionColor(1, 0, 0)
		self.teleporterbeam:SetColor(1, 0, 0)
	end
	self.teleporterbeam:SetHidden(self.teleporterbase:GetHidden())
	if not self.teleporterbeam:GetHidden() then
		local p0 = self.hmd.controllers[hand]:GetPose(VRPOSE_AIM)[3].xyz
		local p1 = self.teleporterbase.position
		self.teleporterbeam:SetPosition((p0 + p1) * 0.5)
		self.teleporterbeam:AlignToVector(p1 - p0, 2)
		self.teleporterbeam:SetScale(0.02, (p1 - p0):Length(), 1)
	end
	self.teleporterbeam:Sync()
	self.teleporterbase:Sync()
end

function VRPlayer:Update()
	if self.hmd == nil then return end
	local world = self:GetWorld()

	self.hands[1]:Update(world, self.hmd)
	self.hands[2]:Update(world, self.hmd)
	
	self:UpdateTeleport(1)
	self:UpdateDash(2)
	
	local hmdpose = self:GetHmdPose()
	self:SetPosition(hmdpose.t.xyz - Vec3(0, self.playerheight, 0));
	
	if self.hands[1].weapon ~= nil and isfunction(self.hands[1].weapon.Animate) then self.hands[1].weapon:Animate(self) end
	if self.hands[2].weapon ~= nil and isfunction(self.hands[2].weapon.Animate) then self.hands[2].weapon:Animate(self) end
end

function VRHand:Drop()
	if self.grabbedentity then
		if self.weapon and self.weapon.entity == self.grabbedentity then
			self.weapon:Unequip()
			self.weapon = nil
		end
		
		self.grabbedentity:Detach()
		self.grabbedentity:SetCollisionType(self.grabbedobjectcollisiontype)
		self.grabbedentity:SetMass(self.grabbedobjectmass)
		self.physicsentity:SetCollider(self.collider)
		self.physicsentity:SetCollisionType(COLLISION_LEFTHAND + self.index - 1)
		
		-- Calculate velocity to release the object at
		if #self.grabbedobjecttrackedorientation > 1 then
			local world = self.physicsentity.world
			local prevpos = Vec3(0)
			local first = true
			local vv = Vec3(0)
			local count = 0
			local k,v,m
			for k,m in pairs(self.grabbedobjecttrackedorientation) do
				if first then
					first = false
					prevpos = m.t.xyz
				else
					local t = m.t.xyz
					vv = vv + prevpos - t
					prevpos = t
					count = count + 1				
				end
			end
			vv = vv / count-- Take the average velocity of the set of recent samples
			vv = vv * 60 / world:GetSpeed()-- Multiply to get the velocity
			self.grabbedentity:SetVelocity(vv * 1.5)
		end
		
		self.grabbedobjecttrackedorientation = {}
		self.grabbedentity = nil
	end
end

function VRHand:Grab(e, hmd)
	local vrweapon
	if isfunction(e.Equip) then
		vrweapon = e
		if e.equipped ~= -1 then return end
		if self.weapon ~= nil then self.weapon.equipped = -1 end
		self.weapon = vrweapon
		self.weapon:Equip(self.index)
		e:SetMatrix(self.model.matrix * self.weapon.attachorientation[self.index]:Inverse())
	end
	
	self.grabbedobjectmass = e:GetMass()
	self.grabbedobjectcollisiontype = e:GetCollisionType()
	e:SetCollisionType(COLLISION_NONE)
	e:SetMass(0)
	local temp = e.matrix;
	self.grabattachorientation = self.attachmentpoint.matrix:Inverse() * e.matrix
	self.graborientation = self.physicsentity.matrix:Inverse() * e.matrix
	self.grabattachorientation = self.physicsentity.matrix:Inverse() * e.matrix
	e:SetMatrix(self.grabattachorientation)
	e:Attach(hmd.controllers[self.index], VRPOSE_GRIP)
	e:SetMatrix(temp)
	self.grabbedentity = e;
	local part = e:GetCollider()
	if part ~= nil then
		-- Create a new assembly of the hand collider combined with the grabbed object collider
		local parts = {}
		local matrices = {}
		if #part.parts == 0 then
			parts[1] = part
			matrices[1] = self.graborientation
		else
			local n
			for n = 1, #part.parts do
				table.insert(parts, part.parts[n])
				table.insert(matrices, self.graborientation)
			end
		end
		self.physicsentity:SetCollider(CreateCompoundCollider(parts, matrices))
		--self.physicsentity:SetCollisionType(COLLISION_LEFTHAND + self.index - 1)
		--self.physicsentity:SetCollisionType(COLLISION_BOTHHANDS)-- We want the other hand to collide with this assembly
	end
end

function VRHand:Update(world, hmd)
	
	local smoothing = 0.35 * world:GetSpeed()
	if self.model == nil then return end

	if not hmd.controllers[self.index]:GetActive() then
		self.model:SetHidden(true)
		return
	end
	self.model:SetHidden(false)

	-- Grab objects
	if self.grabbedentity then
		table.insert(self.grabbedobjecttrackedorientation, 1, self.grabbedentity.matrix)
		while #self.grabbedobjecttrackedorientation > 8 do table.remove(self.grabbedobjecttrackedorientation, #self.grabbedobjecttrackedorientation) end
	end
	
	local nearbydetectionrange = 0.04
	local anythingnearby = false
	local testrange = Max(0.25, self.physicsentity:GetDistance(model))
	local neighbors = world:GetEntitiesInArea(self.physicsentity.position - testrange, self.physicsentity.position + testrange)
	local n, e
	for n = 1, #neighbors do
		e = neighbors[n]
		if e ~= self.physicsentity and e ~= self.model then
			if e:GetMass() > 0 then
				if world:GetCollisionResponse(self.physicsentity:GetCollisionType(), e:GetCollisionType()) == COLLISION_COLLIDE then
					if e:CollisionDistance(self.physicsentity) < nearbydetectionrange then
						anythingnearby = true
						break
					end
				end
			end
		end
	end
	
	if hmd.controllers[self.index]:GetAxis(VRAXIS_GRIP).x >= 1.0 then
		if not self.fingersclosed then
			self.fingersclosed = true
			local n
			local closest
			local grabentity
			local grabrange = 0.045
			for n = 1, #neighbors do
				e = neighbors[n]
				if e ~= self.model and e ~= self.physicsentity then
					if world:GetCollisionResponse(self.physicsentity:GetCollisionType(), e:GetCollisionType()) == COLLISION_COLLIDE then
						if e:GetMass() > 0.0 and e:GetMass() < 20.0 then
							if e:GetBounds():IntersectsAabb(self.physicsentity:GetBounds(), grabrange) then								
								local d = e:CollisionDistance(self.physicsentity)
								if d < grabrange then
									if closest == nil or d < closest then
										closest = d
										grabentity = e
									end
								end
							end
						end
					end
				end
			end
			if grabentity ~= nil then self:Grab(grabentity, hmd) end
		end
	else
		self.fingersclosed = false
		self:Drop()
	end

	----------------------------------------------------
	-- Update collision between hands and world
	----------------------------------------------------

	-- Allow physics rumble to occur again only if distance from hand to entity is > 1.5 cm
	local entity,v
	for entity, v in pairs(self.recentlycollidedentities) do
		if entity:CollisionDistance(self.physicsentity) > 0.015 then
			self.recentlycollidedentities[entity] = nil
		end
	end
	
	local collisionoccurred = false
	local collided;
	local prev = self.collidedobject
	local c
	for n = 1, #world.collisions do
		c = world.collisions[n]
		if c.entity[1] == self.physicsentity or c.entity[2] == self.physicsentity then
			collisionoccurred = true
			if c.entity[1] == self.physicsentity then
				self.collidedobject = c.entity[2]
			else
				self.collidedobject = c.entity[1]
			end
			if self.recentlycollidedentities[self.collidedobject] == nil then
				self.recentlycollidedentities[self.collidedobject] = true
				local now = world:GetTime()
				if now - self.lastcollisionrumble > 500 then
					hmd.controllers[self.index]:Rumble(10, 0.1)
					self.lastcollisionrumble = now
				end
			end
			self.collisionposition = TransformPoint(self.physicsentity.position, nil, self.collidedobject)
		end
	end
	if self.collidedobject ~= nil and collisionoccurred == false then
		if (self.collisionposition - TransformPoint(self.physicsentity.position, nil, self.collidedobject)):Length() > 0.05 then
			self.collidedobject = nil
		end
	end
	
	----------------------------------------------------
	----------------------------------------------------

	local identity = Mat4(1)
	local pose = hmd.controllers[self.index]:GetPose(VRPOSE_GRIP)
	local position = pose:GetTranslation()
	local rotation = pose:GetQuaternion()
	
	local maxjointdistance = 0.02
	self.jointposition = position
	self.jointrotation = rotation
	local delta = self.jointposition - self.physicsentity.position

	-- Force into place if to far
	if self.started ~= true then
		self.started = true
		self.physicsentity:SetPosition(position);
		self.physicsentity:SetRotation(rotation);
	end

	-- Smooth out the reconvergence of physics and VR poses
	if self.frameswithnocollision < 30 then
		local m = Max(0.5, self.frameswithnocollision / 30)
		self.jointposition = Mix(self.physicsentity.position, self.jointposition, m)
		self.jointrotation = self.physicsentity:GetQuaternion():Slerp(self.jointrotation, m)
	end
	
	local attach = false

	-- Check if clear line of sight between current and target orientations
	delta = self.jointposition - self.physicsentity.position
	
	if collisionoccurred == false and anythingnearby == false then
		local collisions = self.physicsentity:CollisionTest(position, rotation, 1)
		if #collisions > 0 then
			if collisions[1].entity[1]:GetHidden() then
				collisions = {}
			end
		end
		if #collisions == 0 then
			attach = true
		else
			collisionoccurred = true
		end
	end
	
	self.joint:SetPose(self.jointposition, self.jointrotation)

	-- Force the hand to move if it gets stuck behind something
	local maxhandrange = 1.0
	local posedistance = (pose:GetTranslation() - self.physicsentity.position):Length()
	if self.returningtohand then
		if posedistance < 0.02 then
			self.returningtohand = false
			self.physicsentity:SetCollisionType(COLLISION_LEFTHAND + self.index - 1)
		end
	elseif posedistance > maxhandrange then
		self.returningtohand = true
		attach = false
		self.physicsentity:SetCollisionType(COLLISION_NONE)
		self:Drop()
	end
	
	if self.returningtohand then
		self.physicsentity:SetPosition(Mix(self.physicsentity.position, pose:GetTranslation(), 0.05 * world:GetSpeed()))
		self.physicsentity:SetRotation(self.physicsentity:GetQuaternion():Slerp(pose:GetQuaternion(), 0.05 * world:GetSpeed()))
		attach = false
	end
	
	-- Only return to VR pose when a number of frames have occurred with no collision
	if collisionoccurred then
		self.frameswithnocollision = 0
	else
		self.frameswithnocollision = self.frameswithnocollision + 1
	end
	if attach and self.frameswithnocollision < 30 then attach = false end
	
	if self.frameswithnocollision > 10 and anythingnearby == false then
		self.joint:SetMaxForce(1000)
		self.joint:SetMaxTorque(1000)
	else
		self.joint:SetMaxForce(self.maxforce)
		self.joint:SetMaxTorque(self.maxtorque)
	end

	self.attachmentpoint:SetMatrix(self.physicsentity.matrix)
	self.model:SetMatrix(self.physicsentity.matrix * self.defaultorientation)

	if self.frameswithnocollision >= 10 and not anythingnearby then
		self.attachmentstrength = Clamp(self.attachmentstrength + 0.1, 0.0, 1.0)
	else
		self.attachmentstrength = Clamp(self.attachmentstrength - 0.3, 0.0, 1.0)
	end
	
	self.attachmentpoint:SetAttachmentStrength(self.attachmentstrength)
	self.model:SetAttachmentStrength(self.attachmentstrength)
	if self.grabbedentity ~= nil then
		self.grabbedentity:SetMatrix(self.physicsentity.matrix * self.graborientation)
		self.grabbedentity:SetAttachmentStrength(self.attachmentstrength)
	end

	----------------------------------------------
	-- Index finger / trigger
	----------------------------------------------

	local fingerrange = Vec3(35, 60, 80)
	local f
	local angle = Vec3(0)

	self.fingerangle[2][1] = 0
	self.fingerangle[2][2] = 0
	self.fingerangle[2][3] = 0
	f = hmd.controllers[self.index]:GetAxis(VRAXIS_TRIGGER).x;
	self.fingerangle[2][2] = -f * fingerrange[1];
	if f > 0.3333 then self.fingerangle[2][3] = -((f - 0.3333) / 0.6666) * fingerrange[2] end
	if f > 0.6666 then self.fingerangle[2][1] = -((f - 0.6666) / 0.3333) * fingerrange[0] end
	
	if f == 0 and not hmd.controllers[self.index]:GetTouch(VRTOUCH_TRIGGER) then
		if hmd.controllers[self.index]:GetAxis(VRAXIS_GRIP) == 1 then
			self.fingerangle[2][1] = 15.0
			self.fingerangle[2][2] = 20.0
			self.fingerangle[2][3] = 10.0
		else
			self.fingerangle[2][1] = 7.5
			self.fingerangle[2][2] = 12.5
			self.fingerangle[2][3] = 5.0
		end
	end
	
	local k
	for k = 1, 3 do
		self.smoothfingerangle[2][k] = Mix(self.smoothfingerangle[2][k], self.fingerangle[2][k], smoothing)
		if self.fingerbones[2][k] then
			self.fingerbones[2][k]:SetRotation(self.fingerrotation[2][k])
			self.fingerbones[2][k]:Turn(0, 0, self.smoothfingerangle[2][k])
		end
	end
	
	----------------------------------------------
	-- Other fingers / grip
	----------------------------------------------

	f = Max(hmd.controllers[self.index]:GetAxis(VRAXIS_GRIP).x, f * 0.5)
	self.fingerangle[3][1] = 0.0
	self.fingerangle[3][2] = 0.0
	self.fingerangle[3][3] = 0.0
	
	self.fingerangle[3][2] = -f * fingerrange[1]
	if f > 0.3333 then self.fingerangle[3][3] = -((f - 0.3333) / 0.6666) * fingerrange[2] end
	if f > 0.6666 then self.fingerangle[3][1] = -((f - 0.6666) / 0.3333) * fingerrange[0] end
	
	-- Extend all fingers if hand appears to be open
	if f == 0 and hmd.controllers[self.index]:GetTouch(VRTOUCH_TRIGGER) == false then
		self.fingerangle[3][1] = 7.5
		self.fingerangle[3][2] = 12.5
		self.fingerangle[3][3] = 5
	end
	local i
	for i = 3, 5 do
		for k = 1, 3 do
			self.fingerangle[i][k] = self.fingerangle[3][k]
		end
	end
	
	for i = 3, 5 do
		for k = 1, 3 do
			local m1 = self.smoothfingerangle[i][k]
			local m2 = self.fingerangle[i][k]
			if isnumber(m1) == false or isnumber(m2) == false or isnumber(smoothing) == false then
				g = 3
			end
			self.smoothfingerangle[i][k] = Mix(m1, m2, smoothing);
			if self.fingerbones[i][k] then
				self.fingerbones[i][k]:SetRotation(self.fingerrotation[i][k])
				self.fingerbones[i][k]:Turn(0, 0, self.smoothfingerangle[i][k])
			end
		end
	end

	----------------------------------------------
	-- Thumbs
	----------------------------------------------
	
	self.fingerangle[1][1] = 10.0
	self.fingerangle[1][2] = 10.0
	self.fingerangle[1][3] = 10.0
	if hmd.controllers[self.index]:GetTouch(VRTOUCH_THUMBSTICK) or hmd.controllers[self.index]:GetTouch(VRTOUCH_PRIMARY) or hmd.controllers[self.index]:GetTouch(VRTOUCH_SECONDARY) then
		self.fingerangle[1][1] = -3.0
		self.fingerangle[1][2] = -3.0
		self.fingerangle[1][3] = -3.0
	end
	for k = 1, 3 do
		self.smoothfingerangle[1][k] = Mix(self.smoothfingerangle[1][k], self.fingerangle[1][k], smoothing)
		if self.fingerbones[1][k] ~= nil then
			self.fingerbones[1][k]:SetRotation(self.fingerrotation[1][k])
			self.fingerbones[1][k]:Turn(0, 0, self.smoothfingerangle[1][k])
		end
	end
	
end
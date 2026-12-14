--- MMORPG 主界面核心控制器：
--- 统一编排左上角色框、左侧小队框、顶部目标框、右上雷达小地图与底部双技能条；
--- 负责键盘快捷键响应、英雄联盟风格冷却状态机、战斗数值与演武场 3D 联动。
local Theme = import("Theme.lua")
local SkillConfig = import("SkillConfig.lua")
local SkillAssets = import("SkillAssets.lua")
local UnitFrames = import("UnitFrames.lua")
local TopRightPanel = import("TopRightPanel.lua")
local BottomPanels = import("BottomPanels.lua")
local EnvProgressBar = import("EnvProgressBar.lua")
local RadialWheel = import("RadialWheel.lua")

local MMORPGHud = {}
MMORPGHud.__index = MMORPGHud

--- 深度拷贝辅助，确保演武场每次重新加载都有独立初始状态
local function CopyList(src)
	local dst = {}
	for i, v in ipairs(src) do
		local item = {}
		for k, val in pairs(v) do item[k] = val end
		item.hpLag = item.hp
		table.insert(dst, item)
	end
	return dst
end

--- 创建并挂载整套 MMORPG 主界面
---@param controller UITestController
---@return table
function MMORPGHud.Create(controller)
	local self = setmetatable({}, MMORPGHud)
	self.controller = controller
	self.world = controller.world
	self.hudHidden = false
	self.keyHeld = {}
	self.fpsTimer = 0.0
	self.fpsFrames = 0
	self.currentFps = 60

	-- 载入中文字体（优先 Fonts/Deng.ttf，回退 Fonts/arial.ttf）
	self.font = LoadFont("Fonts/Deng.ttf") or LoadFont("Fonts/arial.ttf")
	self.assets = SkillAssets.LoadAll(SkillConfig)

	-- 初始化 MMORPG 演武场战斗与角色状态
	self.state = {
		level = 60,
		expPct = 68.4,
		hp = 10860,
		hpLag = 10860,
		maxHp = 12480,
		mp = 4450,
		maxMp = 4800,
		shield = 0,
		maxShield = 3000,
		charges = 2,
		inCombat = false,
		combatTimer = 0.0,
		cdSpeedMult = 1.0,
		castCount = 0,
		castingSkill = nil,
		castElapsed = 0.0,
		castTotal = 0.0,
		buffs = {
			{ name = "奥术专注", remain = 18.0, color = { 0.32, 0.80, 1.0, 1.0 } },
		},
		targetIndex = 1,
		targets = CopyList(SkillConfig.Targets),
		targetDebuffs = {},
		party = CopyList(SkillConfig.PartyMembers),
		envProgress = 0.34,
		equippedIndex = 1,
		equippedWeapon = SkillConfig.RadialWeapons and SkillConfig.RadialWeapons[1] or nil,
	}

	self:BuildInterface()
	self:SyncAllPanels(0.0)
	if self.controller and self.controller.ApplyEnvironmentProgress then
		self.controller:ApplyEnvironmentProgress(self.state.envProgress)
	end

	-- 添加初始引导日志
	self.bottomPanels:AddLog("system", "[系统] 已进入 ui_test 试炼演武场，MMORPG 主界面就绪。", Theme.Colors.textGold)
	self.bottomPanels:AddLog("system", "[提示] 右上「环形环境星盘」可沿圆环拖动调节昼夜；按 O 键呼出 GTA/RDR 风格武器轮盘。", Theme.Colors.cyanHighlight)
	self.bottomPanels:AddLog("combat", "[战斗] 当前锁定目标：深渊熔岩巨像 (Lv.62)。", Theme.Colors.textSecondary)

	return self
end

--- 按当前窗口分辨率构建全套界面部件
function MMORPGHud:BuildInterface()
	local win = ActiveWindow()
	local fb = win and win:GetFramebuffer() or nil
	local size = fb and fb.size or iVec2(1280, 720)
	self.fbSize = iVec2(size.x, size.y)
	self.scale = Theme.ComputeScale(size.x, size.y)

	self.ui = CreateInterface(self.world, self.font, size)
	self.ui:SetScale(self.scale)
	self.ui.background:SetColor(0, 0, 0, 0)

	local root = self.ui.background

	self.unitFrames = UnitFrames.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		assets = self.assets,
		targets = self.state.targets,
		party = self.state.party,
		onSwitchTarget = function() self:CycleTarget() end,
	})

	self.topRight = TopRightPanel.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		assets = self.assets,
		onAction = function(actId) self:HandleTopRightAction(actId) end,
	})

	self.bottomPanels = BottomPanels.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		assets = self.assets,
		primarySkills = SkillConfig.PrimarySkills,
		utilitySkills = SkillConfig.UtilitySkills,
		onActivateSkill = function(slot) self:TryActivateSlot(slot) end,
	})

	-- 顶部手动可调节环境进度条（实时联动 3D 日照、天空雾效与发光晶体）
	self.envBar = EnvProgressBar.Create({
		root = root,
		fbW = size.x,
		scale = self.scale,
		assets = self.assets,
		initialProgress = self.state.envProgress,
		onChange = function(p)
			self.state.envProgress = p
			if self.controller and self.controller.ApplyEnvironmentProgress then
				self.controller:ApplyEnvironmentProgress(p)
			end
		end,
		onCommit = function(p)
			local pct = math.floor(p * 100.0 + 0.5)
			self.bottomPanels:AddLog("system", string.format("[环境] 环境进度已手动调整至 %d%%。", pct), Theme.Colors.cyanHighlight)
		end,
	})

	-- GTA 风格环形选择界面（按 O 键呼出，置于根界面最顶层）
	self.radialWheel = RadialWheel.Create({
		root = root,
		fbW = size.x,
		fbH = size.y,
		scale = self.scale,
		assets = self.assets,
		items = SkillConfig.RadialWeapons,
		initialIndex = self.state.equippedIndex,
		onSelect = function(item, idx)
			self.state.equippedIndex = idx
			self.state.equippedWeapon = item
			self.unitFrames:Sync(self.state)
			if self.controller and self.controller.OnWeaponEquipped then
				self.controller:OnWeaponEquipped(item)
			end
			self.bottomPanels:ShowToast(string.format("已切换装备：%s (%s)", item.name, item.tag), item.color, 1.6)
			self.bottomPanels:AddLog("system", string.format("[轮盘] 切换姿态为「%s」— %s", item.name, item.bonus), item.color)
		end,
	})

	-- 默认在左上/右上之间添加简洁的 HUD 状态浮标（当 HUD 隐藏时提示按 H 恢复）
	local S = function(v) return Theme.S(v, self.scale) end
	self.hiddenHint = Theme.CreateStyledPanel(math.floor((size.x - S(220)) * 0.5), S(14), S(220), S(26), root, Theme.Colors.panelBgDeep, Theme.Colors.goldBorder)
	Theme.CreateShadowLabel("HUD 已隐藏（按 H 键恢复）", 0, 0, S(220), S(26), self.hiddenHint, LABEL_CENTER | LABEL_MIDDLE, 0.72, Theme.Colors.textGold, true)
	self.hiddenHint:SetHidden(true)
end

--- 切换目标木桩（Tab 键或点击目标框切换按钮）
function MMORPGHud:CycleTarget()
	self.state.targetIndex = (self.state.targetIndex % #self.state.targets) + 1
	self.state.targetDebuffs = {}
	local tgt = self.state.targets[self.state.targetIndex]
	self.bottomPanels:AddLog("combat", string.format("[目标] 已切换目标为：%s (%s)", tgt.name, tgt.title), Theme.Colors.textGold)
	self.bottomPanels:ShowToast("切换目标：" .. tgt.name, Theme.Colors.cyanHighlight, 1.3)
	self.unitFrames:Sync(self.state)
end

--- 处理小地图下方系统微按钮点击
---@param actId string
function MMORPGHud:HandleTopRightAction(actId)
	if actId == "char" or actId == "skill" then
		self.bottomPanels:ToggleModal(actId, self.state)
	elseif actId == "heal" then
		self.state.hp = self.state.maxHp
		self.state.hpLag = self.state.maxHp
		self.state.mp = self.state.maxMp
		for _, m in ipairs(self.state.party) do
			m.hp = m.maxHp
			m.hpLag = m.maxHp
		end
		for _, t in ipairs(self.state.targets) do
			t.hp = t.maxHp
			t.hpLag = t.maxHp
		end
		self.bottomPanels:ShowToast("已补满全队状态与演武目标生命值", Theme.Colors.okGreen, 1.5)
		self.bottomPanels:AddLog("system", "[演武] 角色、小队及目标木桩状态已全部恢复。", Theme.Colors.okGreen)
	elseif actId == "reset" then
		self:ResetAllSkillCooldowns()
	elseif actId == "hide" then
		self:ToggleHudHidden()
	end
end

--- 切换隐藏/显示主界面
function MMORPGHud:ToggleHudHidden()
	self.hudHidden = not self.hudHidden
	self.unitFrames:SetHidden(self.hudHidden)
	self.topRight:SetHidden(self.hudHidden)
	self.bottomPanels:SetHidden(self.hudHidden)
	if self.envBar then self.envBar:SetHidden(self.hudHidden) end
	if self.hudHidden and self.radialWheel and self.radialWheel.isOpen then
		self.radialWheel:Close(false)
	end
	self.hiddenHint:SetHidden(not self.hudHidden)
end

--- 一键清空全部技能槽位冷却与补满法力
function MMORPGHud:ResetAllSkillCooldowns()
	for _, slot in ipairs(self.bottomPanels.allSlots) do
		if slot.skill.id ~= "V" then
			slot:ResetCooldown(true)
		end
	end
	self.state.mp = self.state.maxMp
	self.bottomPanels:ShowToast("时光沙漏：所有技能冷却已重置就绪！", Theme.Colors.cyanHighlight, 1.6)
	self.bottomPanels:AddLog("system", "[时光沙漏] 已重置全技能冷却并回满法力值。", Theme.Colors.cyanHighlight)
end

--- 添加或刷新状态 Buff/Debuff
local function ApplyTimedEffect(list, name, duration, color)
	for _, item in ipairs(list) do
		if item.name == name then
			item.remain = duration
			return
		end
	end
	table.insert(list, { name = name, remain = duration, color = color })
end

--- 尝试释放指定技能槽位（响应快捷键或鼠标点击）
---@param slot table
function MMORPGHud:TryActivateSlot(slot)
	local sk = slot.skill
	if not sk then return end

	-- 时光沙漏（一键重置 CD 测试技）可打断吟唱并立即刷新全部技能
	if sk.resetAllCooldowns then
		if self.state.castingSkill ~= nil then
			self.state.castingSkill = nil
			self.state.castingSlot = nil
			self.state.castElapsed = 0.0
			self.state.castTotal = 0.0
		end
		if slot.cooldownRemain <= 0.05 then
			self:ExecuteSkillEffect(slot)
		end
		return
	end

	-- 正在读条时阻止重复读条
	if self.state.castingSkill ~= nil then
		slot:TriggerRejectFeedback()
		self.bottomPanels:ShowToast("正在施放 " .. self.state.castingSkill.name .. "，请稍候...", Theme.Colors.warnRed, 1.1)
		return
	end

	-- 冷却中反馈
	if slot.cooldownRemain > 0.05 then
		slot:TriggerRejectFeedback()
		local msg = string.format("「%s」冷却中（剩余 %.1f 秒）", sk.name, slot.cooldownRemain)
		self.bottomPanels:ShowToast(msg, Theme.Colors.warnRed, 1.2)
		self.bottomPanels:AddLog("system", "[冷却] " .. msg, Theme.Colors.warnRed)
		return
	end

	-- 法力不足反馈
	if self.state.mp < (sk.manaCost or 0) then
		slot:TriggerRejectFeedback()
		local msg = string.format("法力不足！释放「%s」需要 %d 法力", sk.name, sk.manaCost)
		self.bottomPanels:ShowToast(msg, Theme.Colors.arcaneBlue, 1.4)
		self.bottomPanels:AddLog("system", "[消耗] " .. msg, Theme.Colors.arcaneBlue)
		return
	end

	-- 需要吟唱读条的技能先进入读条状态，读条结束再结算并进入冷却
	if (sk.castTime or 0) > 0.05 then
		slot:TriggerCastFlash()
		self.state.castingSkill = sk
		self.state.castingSlot = slot
		self.state.castElapsed = 0.0
		self.state.castTotal = sk.castTime
		self.bottomPanels:AddLog("combat", string.format("[吟唱] 开始引导「%s」（%.1fs）...", sk.name, sk.castTime), Theme.Colors.textGold)
		return
	end

	self:ExecuteSkillEffect(slot)
end

--- 正式结算技能消耗、伤害/治疗效果、进入 LoL 冷却动画与触发 GCD
---@param slot table
function MMORPGHud:ExecuteSkillEffect(slot)
	local sk = slot.skill
	self.state.mp = math.max(0, self.state.mp - (sk.manaCost or 0))
	self.state.castCount = self.state.castCount + 1

	-- 开启本技能 LoL 顺时针扇形冷却，并同步全动作条 0.65s 公共冷却
	slot:StartCooldown(sk.cooldown)
	if not sk.isUtility then
		for _, other in ipairs(self.bottomPanels.allSlots) do
			if other ~= slot then
				other:TriggerGCD(0.65)
			end
		end
	end

	-- 通知 3D 演武场释放投射物/光环特效
	if self.controller and self.controller.OnSkillCast then
		self.controller:OnSkillCast(sk, self.state.targetIndex)
	end

	-- 处理不同类型技能的战斗反馈
	if sk.resetAllCooldowns then
		self:ResetAllSkillCooldowns()
	elseif sk.healSelf then
		self.state.hp = math.min(self.state.maxHp, self.state.hp + sk.healSelf)
		self.bottomPanels:ShowToast(string.format("%s  恢复 +%s 生命", sk.name, Theme.FormatInt(sk.healSelf)), Theme.Colors.okGreen, 1.5)
		self.bottomPanels:AddLog("combat", string.format("[恢复] 饮用「%s」，生命 +%s。", sk.name, Theme.FormatInt(sk.healSelf)), Theme.Colors.okGreen)
	elseif sk.restoreMana then
		self.state.mp = math.min(self.state.maxMp, self.state.mp + sk.restoreMana)
		self.bottomPanels:ShowToast(string.format("%s  回复 +%s 法力", sk.name, Theme.FormatInt(sk.restoreMana)), Theme.Colors.arcaneBlue, 1.5)
		self.bottomPanels:AddLog("combat", string.format("[恢复] 使用「%s」，法力 +%s。", sk.name, Theme.FormatInt(sk.restoreMana)), Theme.Colors.arcaneBlue)
	elseif sk.isBuff then
		if sk.shieldAmount then
			self.state.shield = math.min(self.state.maxShield, self.state.shield + sk.shieldAmount)
		end
		if sk.healParty then
			for _, m in ipairs(self.state.party) do
				m.hp = math.min(m.maxHp, m.hp + sk.healParty)
			end
			self.state.hp = math.min(self.state.maxHp, self.state.hp + math.floor(sk.healParty * 0.6))
		end
		if sk.buff then
			ApplyTimedEffect(self.state.buffs, sk.buff.name, sk.buff.duration, sk.buff.color)
		end
		self.bottomPanels:ShowToast(sk.name .. " 已激活！", Theme.Colors.goldBright, 1.5)
		self.bottomPanels:AddLog("combat", string.format("[增益] 施放「%s」，获得状态强化。", sk.name), Theme.Colors.goldBright)
	else
		-- 攻击技能结算与暴击判定
		self.state.inCombat = true
		self.state.combatTimer = 5.0

		local tgt = self.state.targets[self.state.targetIndex]
		local dmg = math.random(sk.damageMin or 400, sk.damageMax or 550)
		local critChance = 0.25 + (sk.critBonus or 0.0)
		local isCrit = (math.random() < critChance)
		if sk.isUltimate then
			local bonus = 1.0 + self.state.charges * 0.18
			dmg = math.floor(dmg * bonus)
			self.state.charges = 0
		else
			self.state.charges = math.min(5, self.state.charges + 1)
		end
		if isCrit then
			dmg = math.floor(dmg * 1.65)
		end

		if tgt then
			if tgt.isHostile then
				tgt.hp = math.max(0, tgt.hp - dmg)
				if sk.debuff then
					ApplyTimedEffect(self.state.targetDebuffs, sk.debuff.name, sk.debuff.duration, sk.debuff.color)
				end
				local tag = isCrit and "暴击! " or "命中 "
				local msg = string.format("%s%s  -%s", tag, sk.name, Theme.FormatInt(dmg))
				self.bottomPanels:ShowToast(msg, isCrit and Theme.Colors.goldBright or Theme.Colors.textPrimary, 1.4)
				self.bottomPanels:AddLog("combat", string.format("[伤害] 「%s」对 %s 造成 %s 点%s伤害。", sk.name, tgt.name, Theme.FormatInt(dmg), isCrit and "暴击" or ""), isCrit and Theme.Colors.goldBright or Theme.Colors.textPrimary)
				if tgt.hp <= 0 then
					tgt.hp = tgt.maxHp
					tgt.hpLag = tgt.maxHp
					self.bottomPanels:AddLog("system", string.format("[演武] %s 耐久耗尽，演武阵自动重铸其生命值！", tgt.name), Theme.Colors.okGreen)
				end
			else
				tgt.hp = math.min(tgt.maxHp, tgt.hp + dmg)
				self.bottomPanels:ShowToast(string.format("演武治疗 %s  +%s", tgt.name, Theme.FormatInt(dmg)), Theme.Colors.okGreen, 1.4)
				self.bottomPanels:AddLog("combat", string.format("[治疗] 「%s」使 %s 恢复 %s 生命。", sk.name, tgt.name, Theme.FormatInt(dmg)), Theme.Colors.okGreen)
			end
		end

		-- 演武模拟掉血（让血条残影与生命药剂更有测试感）
		if self.state.shield > 0 then
			self.state.shield = math.max(0, self.state.shield - 180)
		else
			self.state.hp = math.max(math.floor(self.state.maxHp * 0.35), self.state.hp - 220)
		end
	end

	-- 经验增长与升级模拟
	if (sk.expGain or 0) > 0 then
		self.state.expPct = self.state.expPct + sk.expGain
		if self.state.expPct >= 100.0 then
			self.state.expPct = self.state.expPct - 100.0
			self.state.level = self.state.level + 1
			self.unitFrames.playerLevelText:SetText("Lv." .. tostring(self.state.level))
			self.bottomPanels:ShowToast("等级提升！当前 Lv." .. tostring(self.state.level), Theme.Colors.goldBright, 2.2)
			self.bottomPanels:AddLog("system", "[升级] 演武突破至 Lv." .. tostring(self.state.level) .. "！", Theme.Colors.goldBright)
		end
	end

	self:SyncAllPanels(0.0)
end

--- 同步全 UI 面板状态
---@param dt number
function MMORPGHud:SyncAllPanels(dt)
	self.unitFrames:Sync(self.state)
	self.bottomPanels:Update(dt, self.state)

	if self.controller and self.controller.playerRoot then
		local p = self.controller.playerRoot:GetPosition(true)
		self.topRight:Sync(p.x, p.z, self.currentFps, self.state.castCount)
	end
end

--- 响应引擎输入事件（快捷键、鼠标交互与窗口缩放）
---@param e Event
function MMORPGHud:ProcessEvent(e)
	local win = ActiveWindow()
	-- 过滤由 Interface 子控件自身冒泡抛出的次级鼠标/键盘事件，防止重入 UI 或误触发 3D 相机旋转/缩放
	if e.source ~= nil and win ~= nil and e.source ~= win then
		if e.id == EVENT_MOUSEMOVE or e.id == EVENT_MOUSEDOWN or e.id == EVENT_MOUSEUP
			or e.id == EVENT_MOUSEWHEEL or e.id == EVENT_KEYDOWN or e.id == EVENT_KEYUP then
			return false
		end
	end

	local wheelWasOpen = self.radialWheel and self.radialWheel.isOpen
	if self.ui then
		self.ui:ProcessEvent(e)
	end

	-- 暂停打开主菜单时自动收起环形轮盘
	if e.id == EVENT_WORLDPAUSE then
		if self.radialWheel and self.radialWheel.isOpen then
			self.radialWheel:Close(false)
		end
		return true
	end

	-- 处理 GTA / RDR 风格环形选择界面的按键（O 键呼出/松开或再按确认）与鼠标指向
	if self.radialWheel then
		if self.radialWheel:HandleKeyEvent(e) then
			if self.radialWheel.isOpen then
				if self.envBar then self.envBar.isDragging = false end
				if self.controller and self.controller.isOrbiting then
					self.controller.isOrbiting = false
					local curWin = ActiveWindow()
					if curWin then curWin:SetCursor(CURSOR_DEFAULT) end
				end
			end
			return false
		end
		-- 只要事件开始前或当前环形轮盘处于打开状态，即拦截所有鼠标移动/点击/滚轮，
		-- 防止右键关闭轮盘或左键选中时透传触发 3D 相机旋转与缩放
		if wheelWasOpen or self.radialWheel.isOpen then
			if e.id == EVENT_MOUSEMOVE then
				if self.radialWheel.isOpen then
					self.radialWheel:UpdateSelectionFromEvent(e)
				end
				return false
			elseif e.id == EVENT_MOUSEDOWN or e.id == EVENT_MOUSEUP or e.id == EVENT_MOUSEWHEEL then
				return false
			end
		end
	end

	-- 优先处理环形环境进度条拖拽与滚轮微调
	if self.envBar and self.envBar:HandleGlobalEvent(e) then
		return false
	end

	if e.id == EVENT_KEYDOWN then
		if self.world and self.world:GetPaused() then return true end
		if self.keyHeld[e.data] then return true end
		self.keyHeld[e.data] = true

		if e.data == KEY_TAB then
			self:CycleTarget()
			return false
		elseif e.data == KEY_H then
			self:ToggleHudHidden()
			return false
		elseif self.bottomPanels and self.bottomPanels.slotByKey[e.data] then
			self:TryActivateSlot(self.bottomPanels.slotByKey[e.data])
			return false
		end
	elseif e.id == EVENT_KEYUP then
		self.keyHeld[e.data] = nil
	elseif e.id == EVENT_WINDOWSIZE or e.id == EVENT_WINDOWDPICHANGED then
		local win = ActiveWindow()
		local fb = win and win:GetFramebuffer() or nil
		if fb and (fb.size.x ~= self.fbSize.x or fb.size.y ~= self.fbSize.y) then
			self:BuildInterface()
			self:SyncAllPanels(0.0)
			if self.controller and self.controller.ApplyEnvironmentProgress then
				self.controller:ApplyEnvironmentProgress(self.state.envProgress)
			end
		end
	end

	return true
end

--- 每帧推进冷却、读条、增益倒计时、血条残影与自然回复
---@param dt number
function MMORPGHud:Update(dt)
	dt = dt or (1.0 / 60.0)

	-- 统计 FPS
	self.fpsTimer = self.fpsTimer + dt
	self.fpsFrames = self.fpsFrames + 1
	if self.fpsTimer >= 0.5 then
		self.currentFps = math.floor(self.fpsFrames / self.fpsTimer + 0.5)
		self.fpsTimer = 0.0
		self.fpsFrames = 0
	end

	-- 窗口尺寸变动保底检测（防止切换分辨率后 HUD 未自适应）
	local win = ActiveWindow()
	local fb = win and win:GetFramebuffer() or nil
	if fb and (fb.size.x ~= self.fbSize.x or fb.size.y ~= self.fbSize.y) then
		self:BuildInterface()
	end

	-- 推进施法读条
	if self.state.castingSkill then
		self.state.castElapsed = self.state.castElapsed + dt
		if self.state.castElapsed >= self.state.castTotal then
			local finishedSlot = self.state.castingSlot
			self.state.castingSkill = nil
			self.state.castingSlot = nil
			self.state.castElapsed = 0.0
			self.state.castTotal = 0.0
			if finishedSlot then
				self:ExecuteSkillEffect(finishedSlot)
			end
		end
	end

	-- 推进玩家 Buff 与疾风急速倍率
	local hasHaste = false
	for i = #self.state.buffs, 1, -1 do
		local b = self.state.buffs[i]
		b.remain = b.remain - dt
		if b.name == "疾风祝福" and b.remain > 0 then
			hasHaste = true
		end
		if b.remain <= 0 then
			table.remove(self.state.buffs, i)
		end
	end
	self.state.cdSpeedMult = hasHaste and 1.5 or 1.0

	-- 推进目标 Debuff
	for i = #self.state.targetDebuffs, 1, -1 do
		local d = self.state.targetDebuffs[i]
		d.remain = d.remain - dt
		if d.remain <= 0 then
			table.remove(self.state.targetDebuffs, i)
		end
	end

	-- 脱战倒计时与缓慢自动回蓝回血
	if self.state.combatTimer > 0 then
		self.state.combatTimer = self.state.combatTimer - dt
		if self.state.combatTimer <= 0 then
			self.state.inCombat = false
		end
	end
	local mpRegen = self.state.inCombat and 42.0 or 120.0
	self.state.mp = math.min(self.state.maxMp, self.state.mp + mpRegen * dt)
	if not self.state.inCombat then
		self.state.hp = math.min(self.state.maxHp, self.state.hp + 95.0 * dt)
	end

	-- 血条延迟残影平滑追赶
	local function smoothLag(cur, lag)
		if lag > cur then
			return math.max(cur, lag - (lag - cur) * math.min(1.0, dt * 4.5) - 18.0 * dt)
		end
		return cur
	end
	self.state.hpLag = smoothLag(self.state.hp, self.state.hpLag)
	for _, t in ipairs(self.state.targets) do
		t.hpLag = smoothLag(t.hp, t.hpLag or t.hp)
	end
	for _, m in ipairs(self.state.party) do
		m.hpLag = smoothLag(m.hp, m.hpLag or m.hp)
	end

	self:SyncAllPanels(dt)
end

return MMORPGHud

--- 统一加载与缓存 MainUI 所需的全部纹理序列、技能图标、头像与小地图资产
local SkillAssets = {}

--- 从横向/网格精灵图切片生成 Texture 数组（避免硬盘存放几十个散碎小图）
---@param path string
---@param cellW integer
---@param cellH integer
---@param cols integer
---@param totalFrames integer
---@return Texture[]
local function SliceSpriteSheet(path, cellW, cellH, cols, totalFrames)
	local frames = {}
	local sheet = LoadPixmap(path)
	if not sheet then
		Print("MainUI 警告: 无法加载序列纹理 " .. tostring(path))
		return frames
	end
	for i = 0, totalFrames - 1 do
		local x = (i % cols) * cellW
		local y = math.floor(i / cols) * cellH
		local sub = sheet:Extract(x, y, cellW, cellH)
		if sub then
			local tex = CreateTexture(TEXTURE_2D, cellW, cellH, sub.format, { sub })
			if tex then
				table.insert(frames, tex)
			end
		end
	end
	return frames
end

--- 加载并缓存全部 MainUI 资产，返回共享资产表
---@param skillConfig table
---@return table
function SkillAssets.LoadAll(skillConfig)
	local cache = {
		sweepFrames    = SliceSpriteSheet("Materials/UI/cooldown_sweep_sheet.dds", 96, 96, 10, 90),
		readyFrames    = SliceSpriteSheet("Materials/UI/cooldown_flash_sheet.dds", 96, 96, 8, 8),
		castFrames     = SliceSpriteSheet("Materials/UI/cast_flash_sheet.dds", 96, 96, 4, 4),
		envArcFrames   = SliceSpriteSheet("Materials/UI/env_arc_sheet.dds", 144, 144, 11, 101),
		radialWedges   = SliceSpriteSheet("Materials/UI/radial_wedge_sheet.dds", 512, 512, 4, 8),
		radialEquipped = SliceSpriteSheet("Materials/UI/radial_equipped_sheet.dds", 384, 384, 4, 8),
		textures       = {},
	}

	local function loadCached(path)
		if not path or path == "" then return nil end
		if cache.textures[path] then return cache.textures[path] end
		local tex = LoadTexture(path)
		if tex then
			cache.textures[path] = tex
		else
			Print("MainUI 警告: 无法加载贴图 " .. tostring(path))
		end
		return tex
	end

	cache.Get = function(path)
		return loadCached(path)
	end

	-- 预加载所有主/副技能图标、头像、小地图、环形环境星盘与武器轮盘贴图
	for _, sk in ipairs(skillConfig.PrimarySkills) do
		loadCached(sk.iconPath)
	end
	for _, sk in ipairs(skillConfig.UtilitySkills) do
		loadCached(sk.iconPath)
	end
	for _, tgt in ipairs(skillConfig.Targets) do
		loadCached(tgt.portrait)
	end
	for _, mem in ipairs(skillConfig.PartyMembers) do
		loadCached(mem.portrait)
	end
	loadCached("Materials/UI/Icons/portrait_player.dds")
	loadCached("Materials/UI/Icons/minimap_arena.dds")
	loadCached("Materials/UI/Icons/env_thumb.dds")
	loadCached("Materials/UI/env_ring_bg.dds")
	loadCached("Materials/UI/radial_vignette.dds")
	loadCached("Materials/UI/radial_wheel_bg.dds")

	if skillConfig.RadialWeapons then
		for _, wp in ipairs(skillConfig.RadialWeapons) do
			loadCached(wp.iconPath)
		end
	end

	return cache
end

return SkillAssets

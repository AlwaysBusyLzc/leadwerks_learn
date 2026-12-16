---@class AvatarBaker : Entity
--- Leadwerks 5 角色换装资产批量烘焙组件脚本：
--- 配合 Tools/Avatar/run_leadwerks_bake.ps1 在引擎无头运行期间读取 Models/Avatar/_staging/baker_tasks.lua，
--- 将 PNG 贴图与图标转换为 DDS，并将拆分后的 GLB 模型批量导入并保存为引擎原生 .mdl。
AvatarBaker = {}

local LOG_PATH = "Models/Avatar/_staging/baker_log.txt"

--- 写入烘焙日志
---@param msg string
local function Log(msg)
	local f = io.open(LOG_PATH, "a")
	if f then
		f:write(tostring(msg) .. "\n")
		f:close()
	end
end

--- 将源 PNG 像素图转换并保存为 .dds 纹理
---@param src string 源纹理路径
---@param dst string 目标 .dds 路径
---@param compress boolean true 时生成 Mipchain 并压缩为 DXT5，false 时保留无损 RGBA
---@return boolean
local function BakePixmapToDDS(src, dst, compress)
	local pm = LoadPixmap(src)
	if not pm then
		Log("ERR LoadPixmap: " .. tostring(src))
		return false
	end
	if pm.blocksize > 1 then
		pm = pm:Convert(TEXTURE_RGBA)
	end
	if compress then
		local mip = pm:BuildMipchain()
		local mip2 = {}
		for i = 1, #mip do
			if mip[i].size.x < 4 or mip[i].size.y < 4 then break end
			mip2[i] = mip[i]:Convert(TEXTURE_DXT5)
		end
		return SaveTexture(dst, TEXTURE_2D, mip2)
	else
		return SaveTexture(dst, TEXTURE_2D, { pm })
	end
end

--- 场景启动时顺序执行纹理、UI 图标与模型的批量转换烘焙
---@param self AvatarBaker
function AvatarBaker:Start()
	local f = io.open(LOG_PATH, "w")
	if f then
		f:write("Baker started\n")
		f:close()
	end

	local tasks = import("../../../Models/Avatar/_staging/baker_tasks.lua")
	local okTex, okIcon, okMdl = 0, 0, 0

	for _, t in ipairs(tasks.textures) do
		if BakePixmapToDDS(t.src, t.dst, t.compress) then okTex = okTex + 1 end
	end
	Log("Baked textures: " .. okTex .. "/" .. #tasks.textures)

	for _, t in ipairs(tasks.icons) do
		if BakePixmapToDDS(t.src, t.dst, t.compress) then okIcon = okIcon + 1 end
	end
	Log("Baked icons: " .. okIcon .. "/" .. #tasks.icons)

	for _, m in ipairs(tasks.models) do
		local ent = LoadModel(self.world, m.src)
		if ent then
			if ent:Save(m.dst) then
				okMdl = okMdl + 1
			else
				Log("ERR Save: " .. tostring(m.dst))
			end
			ent:SetHidden(true)
		else
			Log("ERR LoadModel: " .. tostring(m.src))
		end
	end
	Log("Baked models: " .. okMdl .. "/" .. #tasks.models)
	self.done = true
end

--- 烘焙完成后向引擎发送退出事件
---@param self AvatarBaker
function AvatarBaker:Update()
	if self.done then
		EmitEvent(EVENT_QUIT)
	end
end

--!strict
-- StarterPlayerScripts/Controllers/MeshBaker.luau
-- Membuat MeshPart dari EditableMesh TANPA menghabiskan jatah memori EditableMesh.
--   Roblox hanya mengizinkan beberapa EditableMesh hidup bersamaan di client. Karena itu setiap mesh yang selesai
--   disusun langsung dibekukan (CreateDataModelContentAsync) lalu EditableMesh-nya dihancurkan, sehingga pada satu
--   waktu hanya ada satu yang hidup, berapa pun jumlah modelnya.

local AssetService = game:GetService("AssetService")

local MeshBaker = {}

local RETRY_SECONDS = 0.25
local MAX_RETRIES = 40

local busy = false
local stats = { Baked = 0, Live = 0, Failed = 0 }

local function createEmpty(): EditableMesh
	for _ = 1, MAX_RETRIES do
		local mesh = AssetService:CreateEditableMesh()
		if mesh then
			return mesh
		end
		task.wait(RETRY_SECONDS) -- jatah sedang penuh; tunggu yang lain dilepas
	end
	error("jatah EditableMesh perangkat habis")
end

local function toMeshPart(content: Content): MeshPart
	return AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
end

-- `fill` mengisi titik & segitiga. `needsBones` = hasilnya harus mengenali tulang (dipakai TANIRO).
function MeshBaker.Build(fill: (mesh: EditableMesh) -> (), needsBones: boolean?): MeshPart
	while busy do
		task.wait()
	end
	busy = true
	local mesh: EditableMesh? = nil
	local ok, result = pcall(function(): MeshPart
		local editable = createEmpty()
		mesh = editable
		fill(editable)

		local bakedOk, _, content = pcall(function()
			return AssetService:CreateDataModelContentAsync(Content.fromObject(editable))
		end)
		if bakedOk and content and content.SourceType ~= Enum.ContentSourceType.None then
			local part = toMeshPart(content)
			if not needsBones or part.HasSkinnedMesh then
				stats.Baked += 1
				return part
			end
			part:Destroy()
		end

		-- Tidak bisa dibekukan: pakai EditableMesh-nya langsung, jadi jangan dihancurkan
		local part = toMeshPart(Content.fromObject(editable))
		if needsBones and not part.HasSkinnedMesh then
			part:Destroy()
			error("mesh tidak mengenali tulang")
		end
		mesh = nil
		stats.Live += 1
		return part
	end)
	if mesh then
		(mesh :: EditableMesh):Destroy()
	end
	busy = false
	if not ok then
		stats.Failed += 1
		error(result, 0)
	end
	return result
end

function MeshBaker.GetStats(): { Baked: number, Live: number, Failed: number }
	return stats
end

return MeshBaker

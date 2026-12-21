---@id c03f6b9a-dca5-4434-a440-ea44612f3c7b
---@referenceName theatre-seating.lua

---@displayName 西区剧院座椅统一面向舞台
local U = CS.UnityEngine
local applied = false
local benchCount = 0

local function apply()
  local theatre = U.GameObject.Find("西区剧院之夜")
  if theatre == nil then return false end
  local model = theatre.transform:Find("雾夜街道/剧院/Model")
  if model == nil then return false end
  local benches = model:Find("Auditorium/Benches")
  if benches == nil then return false end
  local rows = {}
  for row = 0, benches.childCount - 1 do
    local group = benches:GetChild(row)
    for i = 0, group.childCount - 1 do
      rows[#rows + 1] = group:GetChild(i)
    end
  end
  if #rows ~= 12 then return false end

  -- 匹配网格名和顶点数，避免替换名称相同的其他构件。
  local sources = {}
  local donors = self.gameObject:GetComponentsInChildren(typeof(U.MeshFilter), true)
  for i = 0, donors.Length - 1 do
    local filter = donors[i]
    local slot = string.match(filter.name, "^椅排修正_(%d+)$")
    if slot and filter.sharedMesh ~= nil then sources[slot] = filter.sharedMesh end
  end
  local changes = {}
  for i = 0, model.childCount - 1 do
    local child = model:GetChild(i)
    local slot = string.match(child.name, "^__optimized_merged_material_(%d+)$")
    local source = slot and sources[slot]
    if source then
      local filter = child:GetComponent(typeof(U.MeshFilter))
      if filter and filter.sharedMesh and filter.sharedMesh.vertexCount == source.vertexCount then
        changes[#changes + 1] = {filter, source}
      end
    end
  end
  if #changes ~= 4 then return false end
  for _, entry in ipairs(changes) do
    local original = entry[1].sharedMesh
    entry[1].sharedMesh = entry[2]
    local colliders = entry[1]:GetComponents(typeof(U.MeshCollider))
    for i = 0, colliders.Length - 1 do
      if colliders[i].sharedMesh == original then colliders[i].sharedMesh = entry[2] end
    end
  end
  for _, bench in ipairs(rows) do
    bench.localRotation = bench.localRotation * U.Quaternion.Euler(0, 180, 0)
  end
  benchCount = #rows
  return true
end

function Start()
  local renderers = self.gameObject:GetComponentsInChildren(typeof(U.Renderer), true)
  for i = 0, renderers.Length - 1 do renderers[i].enabled = false end
  local colliders = self.gameObject:GetComponentsInChildren(typeof(U.Collider), true)
  for i = 0, colliders.Length - 1 do colliders[i].enabled = false end
  applied = apply()
end

function GetSeatingRepairState()
  return applied and benchCount or 0
end

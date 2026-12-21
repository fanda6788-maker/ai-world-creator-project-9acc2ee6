---@id 101fcf86-e1ff-4695-a89e-23bd30beaed4
---@referenceName wall-fixture-repair.lua

---@displayName 事务所后厅挂板贴墙修正
local U = CS.UnityEngine
local applied = false

local function apply()
  local room = U.GameObject.Find("侦探事务所内部")
  if room == nil then return false end
  local replacement = {}
  local sourceFilters = self.gameObject:GetComponentsInChildren(typeof(U.MeshFilter), true)
  for i = 0, sourceFilters.Length - 1 do
    local filter = sourceFilters[i]
    local slot = string.match(filter.name, "^修正网格_(%d+)$")
    if slot and filter.sharedMesh ~= nil then
      replacement[slot] = filter.sharedMesh
    end
  end
  local targetFilters = room:GetComponentsInChildren(typeof(U.MeshFilter), true)
  local changes = {}
  for i = 0, targetFilters.Length - 1 do
    local target = targetFilters[i]
    local slot = string.match(target.name, "^__optimized_merged_material_(%d+)$")
    if slot and replacement[slot] and target.sharedMesh ~= nil then
      changes[#changes + 1] = {target, replacement[slot]}
    end
  end
  if #changes ~= 2 then return false end
  for _, entry in ipairs(changes) do
    local original = entry[1].sharedMesh
    entry[1].sharedMesh = entry[2]
    local colliders = entry[1]:GetComponents(typeof(U.MeshCollider))
    for i = 0, colliders.Length - 1 do
      if colliders[i].sharedMesh == original then colliders[i].sharedMesh = entry[2] end
    end
  end
  return true
end
function Start()
  local renderers = self.gameObject:GetComponentsInChildren(typeof(U.Renderer), true)
  for i = 0, renderers.Length - 1 do renderers[i].enabled = false end
  local colliders = self.gameObject:GetComponentsInChildren(typeof(U.Collider), true)
  for i = 0, colliders.Length - 1 do colliders[i].enabled = false end
  applied = apply()
end
function GetRepairState()
  return applied
end

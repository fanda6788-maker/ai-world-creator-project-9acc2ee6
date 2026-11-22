---@id c265d4e3-a81e-4370-a7b8-8d59c7d115a1
---@sourceScriptId dc473fac-4e18-4da5-b8db-ac077ed4d12d
---@referenceName trigger-bridge.lua
---@displayName 吊床触发区
-- 吊床触发区：本地玩家走进范围后通知船屋收尾演出开始

local RuntimeScope = require("official.core.runtime_scope")

local runtimeScope = RuntimeScope.from(self)
local inside = false
local notified = false

local function notifyHost()
  if runtimeScope == nil then return false end
  local flow = runtimeScope:GetRuntimeHostScript("flow.lua")
  if flow == nil then return false end
  if type(flow.BeginReveal) ~= "function" then return false end
  flow.BeginReveal()
  return true
end

function OnActorTriggerEnter(actor)
  if actor == nil or actor.isLocal ~= true then return end
  inside = true
  if not notified then
    notified = notifyHost()
  end
end

function OnActorTriggerExit(actor)
  if actor == nil or actor.isLocal ~= true then return end
  inside = false
end

function Update()
  if inside and not notified then
    notified = notifyHost()
  end
end

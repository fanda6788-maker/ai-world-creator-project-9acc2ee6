---@id 6524cbdd-59be-416a-b33d-b9a8e169f32d
---@sourceScriptId e362f720-550e-4129-a352-d8dd2cbdc98b
---@referenceName scripts_case_prologue-zone.lua
-- 出生委托触发器：本地主角本局首次出生时上报案件总控。
---@displayName 出生委托触发器

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("prologue-zone")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local host = nil
local localBirthHandled = false
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("scripts_case_agency-case.lua")
end

-- 只响应本地主角的首次出生；死亡重生、重复生成或远端玩家均不重复播放。
function OnActorSpawned(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  if localBirthHandled then
    return
  end
  localBirthHandled = true
  if host == nil or type(host.NotifyPrologueArrived) ~= "function" then
    logger:warnOnce("no-host", "案件总控不可用", runtimeScopeReason)
    return
  end
  host.NotifyPrologueArrived()
end

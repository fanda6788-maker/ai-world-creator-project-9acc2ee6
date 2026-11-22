---@id 4e7aefad-eea5-4c03-bc04-a7fd45dd9a3a
---@sourceScriptId e362f720-550e-4129-a352-d8dd2cbdc98b
---@referenceName scripts_case_prologue-zone.lua
-- 序幕触发区：玩家首次抵达事务所内部落点时上报案件总控。
---@displayName 序幕触发区

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("prologue-zone")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local host = nil
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("scripts_case_agency-case.lua")
end

function OnActorTriggerEnter(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  if host == nil or type(host.NotifyPrologueArrived) ~= "function" then
    logger:warnOnce("no-host", "案件总控不可用", runtimeScopeReason)
    return
  end
  host.NotifyPrologueArrived()
end

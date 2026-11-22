---@id bace8e40-4dab-4eba-9a03-cbfae8a2f60f
---@sourceScriptId 12e11a1d-aa84-41f8-be78-1b66e1c28647
---@referenceName exit_trigger.lua
-- 本地玩家在门内区域时显示「回到雾巷」按钮
---@displayName 餐厅返回提示
---@start
---@var PromptText:string="回到雾巷"
---@name 提示文字
---@desc 玩家站在门内时显示的按钮文字
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")
local logger = Logger.create("chop-house-exit")

local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local localActor = nil
local interactionButton = nil
local hostScript = nil

local function getHostScript()
  if hostScript ~= nil then
    return hostScript
  end
  if runtimeScope == nil then
    return nil
  end
  local script, reason = runtimeScope:GetRuntimeHostScript("chop_house_host.lua")
  if script == nil then
    logger:warnOnce("host-missing", "进出协调脚本不可用", reason)
    return nil
  end
  hostScript = script
  return hostScript
end

local function setButtonText(button)
  if button == nil then
    return
  end
  local label = button:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text), true)
  if label ~= nil then
    label.text = PromptText
  end
end

local function clearButton()
  if interactionButton ~= nil then
    self:RemoveInteractorButton(interactionButton)
    interactionButton = nil
  end
end

function OnActorTriggerEnter(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  localActor = actor
  self:EnableInteraction()
end

function OnActorTriggerExit(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  self:DisableInteraction()
  clearButton()
  localActor = nil
end

function OnFocus(handType)
  if localActor == nil then
    return
  end
  clearButton()
  interactionButton = self:AddInteractorButton()
  setButtonText(interactionButton)
end

function OnLostFocus(handType)
  clearButton()
end

function OnInteractorButtonClick(index)
  if index ~= 1 or localActor == nil then
    return
  end
  local host = getHostScript()
  if host == nil or type(host.RequestExit) ~= "function" then
    return
  end
  local accepted = host.RequestExit(localActor)
  if accepted then
    self:DisableInteraction()
    clearButton()
  end
end

function OnDisable()
  clearButton()
  localActor = nil
  if runtimeScopeReason ~= nil then
    logger:info("返回触发作用域不可用", runtimeScopeReason)
  end
end

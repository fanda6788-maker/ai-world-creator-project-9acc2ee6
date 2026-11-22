---@id 17db3fcf-dfe9-4424-aef4-d685e1abe7ba
---@sourceScriptId fc1add6a-d888-4835-a828-cd84b688e91b
---@referenceName entrance_trigger.lua
-- 本地玩家进入餐厅门口区域时显示「进入餐厅」按钮
---@displayName 餐厅入口提示
---@start
---@var PromptText:string="进入餐厅"
---@name 提示文字
---@desc 玩家走到门口时显示的按钮文字
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")
local logger = Logger.create("chop-house-entrance")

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
  if host == nil or type(host.RequestEnter) ~= "function" then
    return
  end
  local accepted = host.RequestEnter(localActor)
  if accepted then
    self:DisableInteraction()
    clearButton()
  end
end

function OnDisable()
  clearButton()
  localActor = nil
  if runtimeScopeReason ~= nil then
    logger:info("入口触发作用域不可用", runtimeScopeReason)
  end
end

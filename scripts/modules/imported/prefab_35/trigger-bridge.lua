---@id dc473fac-4e18-4da5-b8db-ac077ed4d12d
---@referenceName trigger-bridge.lua
---@displayName 吊床触发区
-- 帆布触发区：玩家进入破屋且靠近帆布后显示查看按钮，点击才开始收尾演出。

local RuntimeScope = require("official.core.runtime_scope")

local runtimeScope = RuntimeScope.from(self)
local localActor = nil
local interactorButton = nil

local function getFlow()
  if runtimeScope == nil then return nil end
  return runtimeScope:GetRuntimeHostScript("flow.lua")
end

local function clearButton()
  if interactorButton ~= nil then
    self:RemoveInteractorButton(interactorButton)
    interactorButton = nil
  end
end

local function setButtonText()
  if interactorButton == nil then return end
  local label = interactorButton:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text), true)
  if label ~= nil then label.text = "查看帆布后的动静" end
end

local function notifyHost()
  local flow = getFlow()
  if flow == nil then return false end
  if type(flow.BeginReveal) ~= "function" then return false end
  return flow.BeginReveal() == true
end

function OnActorTriggerEnter(actor)
  if actor == nil or actor.isLocal ~= true then return end
  local flow = getFlow()
  if flow == nil or type(flow.NotifyBoathouseEntered) ~= "function" then return end
  if not flow.NotifyBoathouseEntered() then return end
  if type(flow.CanInspectCurtain) ~= "function" or not flow.CanInspectCurtain() then return end
  localActor = actor
  self:EnableInteraction()
end

function OnActorTriggerExit(actor)
  if actor == nil or actor.isLocal ~= true then return end
  localActor = nil
  self:DisableInteraction()
  clearButton()
end

function OnFocus(handType)
  if localActor == nil or interactorButton ~= nil then return end
  interactorButton = self:AddInteractorButton()
  setButtonText()
end

function OnLostFocus(handType)
  clearButton()
end

function OnInteractorButtonClick(index)
  if index ~= 1 or localActor == nil then return end
  if notifyHost() then
    self:DisableInteraction()
    clearButton()
  end
end

function OnDisable()
  localActor = nil
  clearButton()
end

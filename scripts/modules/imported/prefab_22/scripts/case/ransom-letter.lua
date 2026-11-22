---@id 24424b51-a591-4cbd-b0ef-e23fefcaa711
---@sourceScriptId 1bce5787-81cc-462a-bf1a-55cee255164b
---@referenceName scripts_case_ransom-letter.lua
-- 勒索信查看点：事务所写字桌上的第一件证物。
---@displayName 勒索信查看点

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("ransom-letter")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local host = nil
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("scripts_case_agency-case.lua")
end

local localActor = nil
local interactorButton = nil

local function clearButton()
  if interactorButton ~= nil then
    self:RemoveInteractorButton(interactorButton)
    interactorButton = nil
  end
end

local function refreshButtonText()
  if interactorButton == nil then
    return
  end
  local label = interactorButton:GetComponentInChildren(
    typeof(CS.UnityEngine.UI.Text), true)
  if label ~= nil then
    local act = nil
    if host ~= nil and type(host.GetCaseAct) == "function" then
      act = host.GetCaseAct()
    end
    if act == "prologue" then
      label.text = "先听完委托"
    elseif act == "agency_letter" then
      label.text = "查看勒索信"
    else
      label.text = "重看勒索信"
    end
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
  localActor = nil
  self:DisableInteraction()
  clearButton()
end

function OnFocus(handType)
  if localActor == nil or interactorButton ~= nil then
    return
  end
  interactorButton = self:AddInteractorButton()
  refreshButtonText()
end

function OnLostFocus(handType)
  clearButton()
end

function OnInteractorButtonClick(index)
  if index ~= 1 or localActor == nil then
    return
  end
  if host == nil or type(host.NotifyLetterInspect) ~= "function" then
    logger:warnOnce("no-host", "案件总控不可用", runtimeScopeReason)
    return
  end
  host.NotifyLetterInspect()
end

function OnDisable()
  localActor = nil
  clearButton()
end

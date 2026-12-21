---@id 85de5c4a-371a-4325-aa87-9fa1376269c4
---@sourceScriptId 1bce5787-81cc-462a-bf1a-55cee255164b
---@referenceName scripts_case_ransom-letter.lua
-- 勒索信查看点：恩肖船长带到事务所、放在一层入口正前方圆桌上的第一件证物。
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
local letterAnchor = nil
local nextCheck = 0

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
      label.text = "查看勒索信"
    elseif act == "agency_letter" then
      label.text = "查看勒索信"
    else
      label.text = "重看勒索信"
    end
  end
end

local function isNearLetter(currentActor)
  if currentActor == nil or not currentActor.isLocal then
    return false
  end
  if letterAnchor == nil then
    letterAnchor = self.transform:Find("维多利亚式勒索信") or self.transform
  end
  local actorPosition = currentActor.position
  local letterPosition = letterAnchor.position
  local dx = actorPosition.x - letterPosition.x
  local dz = actorPosition.z - letterPosition.z
  local heightOffset = actorPosition.y - letterPosition.y
  -- 信件在一楼桌面。保留同层靠近的范围，排除上方楼层。
  return dx * dx + dz * dz <= 6.25 and heightOffset >= -1.8 and heightOffset <= 1.0
end

function OnActorTriggerEnter(actor)
  if not isNearLetter(actor) then
    return
  end
  localActor = actor
  self:EnableInteraction()
  if interactorButton == nil then
    interactorButton = self:AddInteractorButton()
    refreshButtonText()
  end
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
  if interactorButton ~= nil or not isNearLetter(localActor) then
    return
  end
  interactorButton = self:AddInteractorButton()
  refreshButtonText()
end

function OnLostFocus(handType)
  -- 玩家仍在查看范围内时保留按钮，离开触发区后再移除。
end

function OnInteractorButtonClick(index)
  if index ~= 1 or not isNearLetter(localActor) then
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

-- 以现有信件模型为准，避免旧触发盒与模型分离后无法查看。
function Update()
  local now = CS.UnityEngine.Time.unscaledTime
  if now < nextCheck then return end
  nextCheck = now + 0.15
  local player = CS.DouyinPlayerService.GetLocalPlayer()
  local actor = player and player:GetActor()
  if isNearLetter(actor) then
    OnActorTriggerEnter(actor)
  elseif localActor ~= nil then
    OnActorTriggerExit(localActor)
  end
end

function OnPlayerTriggerEnter(actor)
  OnActorTriggerEnter(actor)
end

function OnPlayerTriggerExit(actor)
  OnActorTriggerExit(actor)
end

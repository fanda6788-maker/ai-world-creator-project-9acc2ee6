---@id 5af103bc-abf9-47c9-976f-c6183be93a13
---@sourceScriptId a325db1d-01f1-4df0-8f0f-4d21546bf263
---@referenceName scripts_case_housekeeper-dialogue.lua
-- 管家希金斯：两档证词。手册收录日记后再询问，他会说出深度证词。
---@displayName 管家希金斯

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("housekeeper")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local host = nil
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("investigation_investigation-host.lua")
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
    label.text = "询问管家"
  end
end

local function talk()
  if host == nil or type(host.ShowDialogue) ~= "function" then
    logger:warnOnce("no-dialogue", "对话界面不可用")
    return
  end
  local hasDiary = type(host.HasDiscovered) == "function" and host.HasDiscovered("diary") == true
  local lines = {
    "下午两点一刻，我看见小姐拎着一个蓝布小包袱从后门出去，神色很紧张。",
    "但我没看见马车，也没看见任何陌生人跟着。",
  }
  if hasDiary then
    table.insert(lines, "……您既然读到小姐的日记，老奴也不瞒您了。")
    table.insert(lines, "小姐这几天都睡不好，总问我寄宿学校是不是很远。")
    if type(host.SetTestimonyDepth) == "function" then
      host.SetTestimonyDepth()
    end
  else
    table.insert(lines, "（他欲言又止。或许有什么东西能让他放下戒心。）")
  end
  host.ShowDialogue("管家希金斯", lines)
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
  talk()
end

function OnDisable()
  localActor = nil
  clearButton()
end

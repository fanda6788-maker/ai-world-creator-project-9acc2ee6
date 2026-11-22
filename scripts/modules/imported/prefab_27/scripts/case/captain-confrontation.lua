---@id 13dfedf2-f0c6-4ac8-96e9-3179c81f27a6
---@sourceScriptId f4fc485e-029f-46e3-be0e-e849dda412b1
---@referenceName scripts_case_captain-confrontation.lua
-- 船长对质：完成手册撕痕比对后，船长的"外乡绑匪"叙事崩塌。
---@displayName 船长对质

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("captain")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local host = nil
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("investigation_investigation-host.lua")
end

local localActor = nil
local interactorButton = nil
local sequence = nil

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
    label.text = "与船长对质"
  end
end

local function advanceCaseAct()
  local state = rawget(_G, "AwcCase")
  if type(state) == "table" then
    state.act = "deduction_ready"
  end
end

local function startConfrontation()
  sequence = {
    index = 0,
    items = {
      { speaker = "侦探奎尔", lines = {
        "船长，请看这两处撕痕——完全吻合。勒索信的纸，来自梅自己的练习册。",
      } },
      { speaker = "恩肖船长", lines = {
        "……不可能。你的意思是，根本没有绑匪？",
      } },
      { speaker = "侦探奎尔", lines = {
        "没有外人进过这栋房子。窗台上的脚印朝里用力——她是自己踩着窗台出去的。",
      } },
      { speaker = "恩肖船长", lines = {
        "（沉默良久）……是我。是我把事办砸了。",
        "她父母在印度，我年纪大了，怕照顾不好青春期的女孩。听人说那所寄宿学校'最规矩'，就偷偷办了申请。",
        "我本来想等她生日再告诉她的。",
      } },
      { speaker = "侦探奎尔", lines = {
        "动机、手段、去向，现在都齐了。回事务所，把线索钉上推理板——我们去找她。",
      } },
    },
  }
end

local function talk()
  if host == nil or type(host.ShowDialogue) ~= "function" then
    logger:warnOnce("no-dialogue", "对话界面不可用")
    return
  end
  local compared = type(host.IsCompareDone) == "function" and host.IsCompareDone() == true
  if not compared then
    host.ShowDialogue("侦探奎尔", {
      "（还缺少决定性的证据。先打开手册，把勒索信和练习册的撕痕比对清楚，再来见船长。）",
    })
    return
  end
  startConfrontation()
end

function Update()
  if sequence == nil or host == nil then
    return
  end
  if sequence.index == 0 then
    sequence.index = 1
    local item = sequence.items[1]
    host.ShowDialogue(item.speaker, item.lines)
    return
  end
  if type(host.IsDialogueOpen) == "function" and host.IsDialogueOpen() then
    return
  end
  sequence.index = sequence.index + 1
  if sequence.index > #sequence.items then
    sequence = nil
    advanceCaseAct()
    return
  end
  local item = sequence.items[sequence.index]
  host.ShowDialogue(item.speaker, item.lines)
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

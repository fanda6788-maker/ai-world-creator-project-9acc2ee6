---@id ce4ab0e1-2f1e-46b5-b4b4-87b9020cf4e7
---@referenceName scripts_case_agency-case.lua
-- 案件总控（事务所侧）：维护全局案件状态，承接序幕与勒索信查看。
---@displayName 案件总控

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("agency-case")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

-- 全局案件状态：事务所写入，宅邸手册只读；惰性初始化保证加载顺序安全。
if rawget(_G, "AwcCase") == nil then
  rawset(_G, "AwcCase", {
    act = "prologue",
    ransomViewed = false,
    testimonyDepth = 0,
    compareDone = false,
    finalChoice = nil,
  })
end
local caseState = rawget(_G, "AwcCase")

local dialogueUi = nil
local dialogueUiResolved = false
local sequence = nil

local function resolveDialogueUi()
  if dialogueUiResolved then
    return dialogueUi
  end
  dialogueUiResolved = true
  local ok, result = pcall(function()
    if runtimeScope == nil then
      return nil
    end
    local uiObject = runtimeScope:GetGameObjectByPath("ui-dialogue")
    if uiObject == nil then
      return nil
    end
    return uiObject:GetDouyinScript("scripts_ui_dialogue-ui.lua")
  end)
  if ok then
    dialogueUi = result
  else
    logger:warnOnce("dialogue-resolve", "对话界面解析失败", tostring(result))
  end
  return dialogueUi
end

local function showDialogue(speaker, lines)
  local ui = resolveDialogueUi()
  if ui == nil then
    return false
  end
  local fn = ui["ShowDialogue"]
  if type(fn) ~= "function" then
    return false
  end
  local ok, result = pcall(fn, speaker, lines)
  return ok and result == true
end

local function isDialogueOpen()
  local ui = resolveDialogueUi()
  if ui == nil then
    return false
  end
  local fn = ui["IsDialogueOpen"]
  if type(fn) ~= "function" then
    return false
  end
  local ok, result = pcall(fn)
  return ok and result == true
end

local function startSequence(items, onComplete)
  sequence = { index = 0, items = items, onComplete = onComplete }
end

local PROLOGUE_ITEMS = {
  { speaker = "侦探奎尔", lines = {
    "你就是新来的见习调查员？我是奎尔，这间事务所往后也是你的落脚点。",
    "记住我们的规矩：只摆事实，不替任何人下道德判断。",
  } },
  { speaker = "恩肖船长", lines = {
    "奎尔先生！梅——我的孙女不见了！午饭后她说回房看书，下午茶时人就不在了！",
    "门窗都好好的，一定是外头的混混干的！这封信压在她桌上……求你们把她找回来！",
  } },
  { speaker = "侦探奎尔", lines = {
    "有意思。真正的绑匪，通常不希望孩子的家人太冷静地观察现场——而这封信，放得太'方便'了。",
    "（转向你）先去桌上看看那封信。手册拿好，从今天起，它替你记事。",
  } },
}

local LETTER_ITEMS = {
  { speaker = "勒索信", lines = {
    "「付两百英镑，午夜前放到黑衣修士桥下。不准告诉 pollice，否则再也见不到她。」",
    "字迹刻意歪斜，却掩不住稚气——'警察'拼成了 pollice。",
    "信纸边缘有不规则撕痕，像是从某本册子上匆匆撕下的。",
  } },
  { speaker = "侦探奎尔", lines = {
    "记下来，这是本案第一件证物。船长，宅邸的钥匙给我——我们去恩肖宅邸。",
  } },
}

-- 序幕触发：玩家首次进入事务所内部时由触发区上报。
function NotifyPrologueArrived()
  if caseState.act ~= "prologue" then
    return false
  end
  if sequence ~= nil then
    return false
  end
  startSequence(PROLOGUE_ITEMS, function()
    caseState.act = "agency_letter"
  end)
  return true
end

-- 勒索信查看：桌上交互点上报。
function NotifyLetterInspect()
  if sequence ~= nil then
    return false
  end
  startSequence(LETTER_ITEMS, function()
    caseState.ransomViewed = true
    caseState.act = "mansion_search"
  end)
  return true
end

function GetCaseAct()
  return caseState.act
end

function IsSequenceRunning()
  return sequence ~= nil
end

function Update()
  if sequence == nil then
    return
  end
  if sequence.index == 0 then
    sequence.index = 1
    local item = sequence.items[1]
    showDialogue(item.speaker, item.lines)
    return
  end
  if isDialogueOpen() then
    return
  end
  sequence.index = sequence.index + 1
  if sequence.index > #sequence.items then
    local onComplete = sequence.onComplete
    sequence = nil
    if type(onComplete) == "function" then
      pcall(onComplete)
    end
    return
  end
  local item = sequence.items[sequence.index]
  showDialogue(item.speaker, item.lines)
end

function OnDestroy()
  dialogueUi = nil
  dialogueUiResolved = false
  sequence = nil
end

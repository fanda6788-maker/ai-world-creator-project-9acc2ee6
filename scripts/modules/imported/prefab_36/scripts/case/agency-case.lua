---@id 4038eaae-0064-45f8-9558-72a300ef891f
---@sourceScriptId ce4ab0e1-2f1e-46b5-b4b4-87b9020cf4e7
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
    clue_count = 0,
    boathouseUnlocked = false,
    testimonyDepth = 0,
    compareDone = false,
    finalChoice = nil,
  })
end
local caseState = rawget(_G, "AwcCase")
caseState.act = caseState.act or "prologue"
if caseState.ransomViewed == nil then caseState.ransomViewed = false end
local reasoningAnchor = nil

function Start()
  if runtimeScope ~= nil then
    reasoningAnchor = runtimeScope:GetTransformByPath("恩肖船长带来的勒索信查看点/维多利亚式勒索信")
  end
end

local dialogueUi = nil
local sequence = nil

local function resolveDialogueUi()
  if dialogueUi ~= nil then
    return dialogueUi
  end
  local ok, result = pcall(function()
    if runtimeScope == nil then
      return nil
    end
    local uiObject = runtimeScope:GetGameObjectByPath("ui-dialogue")
    if uiObject == nil then
      return nil
    end
    local component = uiObject:GetDouyinScript("scripts_ui_dialogue-ui.lua")
    if component == nil then
      return nil
    end
    return component.script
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
  sequence = {
    index = 1,
    displayed = false,
    items = items,
    onComplete = onComplete,
  }
end

local PROLOGUE_ITEMS = {
  { speaker = "旁白", lines = {
    "伦敦，1888年。你是一名刚挂上铜牌的私家侦探，暂时与奎尔共用这间事务所。",
    "雨从午后一直下到黄昏。你正整理空白案卷，楼下忽然响起急促而沉重的敲门声。",
  } },
  { speaker = "侦探奎尔", lines = {
    "看来我们的第一位委托人，比壁炉里的火还要着急。",
    "记住：先听清事实，再相信结论。一个人的确信，往往只是他最害怕失去的东西。",
  } },
  { speaker = "恩肖船长", lines = {
    "奎尔先生！我的孙女梅不见了。午饭后她说回房看书，下午茶时房里只剩下这封信！",
    "门窗没有损坏，也没人听见呼救。绑匪要我在午夜前交出两百英镑……请你们把她找回来！",
  } },
  { speaker = "侦探奎尔", lines = {
    "门窗完好，勒索信却摆在最醒目的地方。真正的绑匪，通常不会把线索留得如此方便。",
    "船长已经把信放在进门正前方的一层圆桌上。你亲自看看——从现在起，每一个不起眼的细节，都可能比证词更诚实。",
  } },
  { speaker = "案件手册", lines = {
    "新案件：《雾灯下的赎金信》",
    "当前目标：前往侦探事务所一楼中间桌子附近，靠近勒索信后点击“查看”。",
  } },
}

local LETTER_ITEMS = {
  { speaker = "勒索信", lines = {
    "你的孙女在我们手上。备好两百英镑，用旧布包好。",
    "午夜，放在黑衣修士桥下的第三根桥桩旁。",
    "不许告诉 pollice，不许跟踪，否则你永远见不到她。",
  } },
  { speaker = "你的观察", lines = {
    "字迹被故意写得歪斜，却仍透着稚气；写信人把“警察”错拼成了 pollice。",
    "信纸一侧留着锯齿状撕痕，像是从某本练习册上匆忙扯下来的。",
  } },
  { speaker = "恩肖船长", lines = {
    "钱不是问题。只要梅平安回来，我什么都愿意付。宅邸的钥匙在这里，请立刻动身。",
  } },
  { speaker = "侦探奎尔", lines = {
    "我们接受委托。先查现场，再谈绑匪——这封信是第一件证物，也是第一个说谎的人。",
  } },
  { speaker = "案件手册", lines = {
    "已收录证物：勒索信。",
    "新目标：前往恩肖船长宅邸，搜索失踪现场的证据。",
  } },
}

local LETTER_REVIEW_ITEMS = {
  { speaker = "勒索信", lines = {
    "「付两百英镑，午夜前放到黑衣修士桥下。不准告诉 pollice，否则再也见不到她。」",
    "已记录疑点：稚气的伪装字迹、错误拼写，以及锯齿状撕痕。",
  } },
}

-- 序幕触发：本地主角本局首次出生时由出生委托触发器上报。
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
  -- 查看信件可直接承接委托，不再被未结束的出生序幕阻挡。
  if isDialogueOpen() then
    local ui = resolveDialogueUi()
    if ui ~= nil then ui.CloseDialogue() end
  end
  sequence = nil
  if caseState.ransomViewed then
    startSequence(LETTER_REVIEW_ITEMS, nil)
    return true
  end
  startSequence(LETTER_ITEMS, function()
    caseState.ransomViewed = true
    caseState.act = "mansion_search"
    caseState.objective = "前往恩肖船长家寻找证据（0 / 6）"
  end)
  return true
end

function GetCaseAct()
  return caseState.act
end

function GetObjectiveText()
  if caseState.reasoningComplete then
    return "前往河畔废弃木屋，揭开最后的真相"
  end
  if caseState.reasoningReady then
    return "六件证物已集齐：返回侦探事务所，开启推理时刻"
  end
  if caseState.act == "prologue" then
    return "前往侦探事务所一楼中间桌子附近，靠近勒索信后点击查看"
  end
  if caseState.act == "agency_letter" then
    return "前往侦探事务所一楼中间桌子附近，靠近勒索信后点击查看"
  end
  if caseState.act == "mansion_search" then
    local locations = {
      {"tin","一楼厨房：靠近饼干罐，点击查看"},
      {"letter","一楼书房：查看写字台文件架上的校方来信"},
      {"notebook","沿楼梯到二楼卧室：查看书桌上的练习册"},
      {"footprint","二楼卧室窗边：查看窗台上的小鞋印"},
      {"diary","二楼卧室书桌：查看梅的日记"},
      {"map","二楼卧室绘本旁：查看蜡笔画地图"},
    }
    for _, item in ipairs(locations) do
      if not (caseState.evidence or {})[item[1]] then
        return "恩肖宅邸搜证（" .. tostring(caseState.clue_count or 0) .. "/6）\n建议调查：" .. item[2] .. "\n靠近证物后点击查看；可自由选择搜证顺序。"
      end
    end
    return "证物已集齐，返回侦探事务所一楼中间桌子附近，开启推理时刻"
  end
  if caseState.act == "boathouse_search" then
    return "前往泰晤士河边的废弃船屋"
  end
  return "继续调查《雾灯下的赎金信》"
end

function IsSequenceRunning()
  return sequence ~= nil
end

function Update()
  caseState.objective = GetObjectiveText()
  if caseState.reasoningReady and not caseState.reasoningComplete then
    -- 推理由事务所入口实际完成传送时开启，靠近建筑或桌子均不触发。
    return
  end
  if sequence == nil then
    return
  end
  if not sequence.displayed then
    local item = sequence.items[sequence.index]
    if item ~= nil and showDialogue(item.speaker, item.lines) then
      sequence.displayed = true
    end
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
  sequence.displayed = false
end

function OnDestroy()
  dialogueUi = nil
  sequence = nil
end

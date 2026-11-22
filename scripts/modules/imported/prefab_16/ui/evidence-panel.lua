---@id 8c722770-b39e-4865-b5c0-ce92180c2593
---@referenceName ui_evidence-panel.lua
-- 证物详情界面：显示证物名称、特写图、解释与发现进度，并在打开期间锁定本地角色与镜头。
---@displayName 证物详情界面

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local Animation = require("official.ui.animation")
local logger = Logger.create("evidence-panel")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)
local Anim = Animation.create("evidence-panel-anim")

local ButtonType = typeof(CS.UnityEngine.UI.Button)
local TextType = typeof(CS.UnityEngine.UI.Text)
local CameraService = DouyinCameraService

local hostScriptId = "investigation_investigation-host.lua"
local host, hostReason
if runtimeScope ~= nil then
  host, hostReason = runtimeScope:GetRuntimeHostScript(hostScriptId)
end

local PANEL_PATH = "evidencePanel"
local DIM_PATH = "evidencePanel/dimMask"
local CONTENT_PATH = "evidencePanel/panel"
local TITLE_PATH = "evidencePanel/panel/titleText"
local EXPLAIN_PATH = "evidencePanel/panel/explainText"
local COUNT_PATH = "evidencePanel/panel/countText"
local STATUS_PATH = "evidencePanel/panel/statusText"
local CLOSE_PATH = "evidencePanel/panel/closeButton"
local CASE_CODE_PATH = "evidencePanel/panel/caseCodeText"
local EVIDENCE_CODE_PATH = "evidencePanel/panel/evidenceCodeText"
local NEW_STAMP_PATH = "evidencePanel/panel/newStamp"
local NEW_STAMP_TEXT_PATH = "evidencePanel/panel/newStamp/newStampText"
local MAGNIFIER_PATH = "evidencePanel/panel/magnifierIcon"
local IMAGE_PATHS = {
  notebook = "evidencePanel/panel/imageNotebook",
  footprint = "evidencePanel/panel/imageFootprint",
  diary = "evidencePanel/panel/imageDiary",
  map = "evidencePanel/panel/imageMap",
  tin = "evidencePanel/panel/imageTin",
  letter = "evidencePanel/panel/imageLetter",
}
local EVIDENCE_INDEX = { notebook = 1, footprint = 2, diary = 3, map = 4, tin = 5, letter = 6 }

local EVIDENCE = {
  notebook = {
    title = "梅的练习册",
    explain = "一本边角磨圆的习字练习册，扉页用铅笔写着梅的名字。内页是工整的抄写和算术，最后一页被撕掉了，只留下参差的纸根。",
  },
  footprint = {
    title = "窗台小鞋印",
    explain = "窗闩从内部打开，窗框没有撬痕。木窗台上留着儿童尺码的泥鞋印，鞋尖朝室内。它是接近窗边的痕迹，需结合其他证据判断，不能只凭朝向确定进出路线。",
  },
  diary = {
    title = "梅的日记",
    explain = "最后一篇没有写完：‘爷爷的桌上有那所学校的信，他不想要我了……’旁边画着一个在校门口哭泣的女孩。梅把寄宿安排理解成了被抛弃。",
  },
  map = {
    title = "蜡笔地图",
    explain = "地图画着河流、小船、骷髅旗和斜屋顶木屋，角落写着‘秘密基地’。船长辨认：这是他年轻时停船的河畔旧船屋。",
  },
  tin = {
    title = "厨房饼干罐",
    explain = "今早刚补满的饼干罐空了一格，正好少了一包油纸包好的硬饼干。有人提前为离家准备了干粮。",
  },
  letter = {
    title = "寄宿学校来信",
    explain = "信纸印着寄宿学校的抬头，正文写着：兹确认梅·恩肖小姐的入学名额，学期于九月一日开始，请于开学当日午前将学生送到校门。落款是校长的签名和日期。",
  },
}

local panelObject = nil
local dimObject = nil
local contentObject = nil
local titleText = nil
local explainText = nil
local countText = nil
local statusText = nil
local caseCodeText = nil
local evidenceCodeText = nil
local newStampObject = nil
local newStampText = nil
local magnifierObject = nil
local closeButton = nil
local imageObjects = {}
local closeListener = nil
local listeners = {}

local panelOpen = false
local lockedActor = nil
local savedYaw = nil
local savedPitch = nil

local function getObject(path)
  if runtimeScope == nil or type(path) ~= "string" then
    return nil
  end
  local go, reason = runtimeScope:GetGameObjectByPath(path)
  if go == nil then
    logger:warnOnce("missing-" .. path, "UI 节点不可用", path, tostring(reason))
  end
  return go
end

local function getText(path)
  local go = getObject(path)
  if go == nil then
    return nil
  end
  return go:GetComponent(TextType)
end

local function setActive(go, active)
  if go ~= nil then
    go:SetActive(active)
  end
end

local function setButtonText(button, text)
  if button == nil then
    return
  end
  local label = button:GetComponentInChildren(TextType, true)
  if label ~= nil then
    label.text = text
  end
end

local function applyLock()
  if lockedActor == nil then
    lockedActor = DouyinActorService.GetLocalActor()
  end
  if lockedActor ~= nil then
    lockedActor:Immobilize(true)
  end
  if CameraService ~= nil then
    savedYaw = CameraService.GetYaw()
    savedPitch = CameraService.GetPitch()
  end
end

local function releaseLock()
  if lockedActor ~= nil then
    lockedActor:Immobilize(false)
    lockedActor = nil
  end
  savedYaw = nil
  savedPitch = nil
end

local function hidePanel()
  panelOpen = false
  setActive(dimObject, false)
  setActive(contentObject, false)
  setActive(panelObject, false)
  releaseLock()
end

local function showEvidence(key, count, isNew, unlocked, complete)
  local data = EVIDENCE[key]
  if data == nil then
    logger:warnOnce("unknown-key-" .. tostring(key), "未知证物", tostring(key))
    return false
  end

  if titleText ~= nil then
    titleText.text = data.title
  end
  if evidenceCodeText ~= nil then
    local index = EVIDENCE_INDEX[key] or 0
    evidenceCodeText.text = string.format("EVIDENCE · %02d / 06", index)
  end
  if explainText ~= nil then
    explainText.text = data.explain
  end
  if countText ~= nil then
    countText.text = string.format("已发现 %d / 6", count or 0)
  end
  if statusText ~= nil then
    if complete then
      statusText.text = "六件证物已收录：返回侦探事务所，开启推理时刻"
    elseif unlocked then
      statusText.text = "继续搜索宅邸，集齐六件证物"
    else
      statusText.text = ""
    end
  end

  for imageKey, imageObject in pairs(imageObjects) do
    setActive(imageObject, imageKey == key)
  end

  -- 首次发现时盖上“NEW CLUE”印章，重复查看不出现。
  setActive(newStampObject, isNew == true)
  setActive(magnifierObject, true)

  local wasOpen = panelOpen
  if not panelOpen then
    applyLock()
    panelOpen = true
  end

  setActive(panelObject, true)
  setActive(dimObject, true)
  setActive(contentObject, true)

  if not wasOpen then
    -- 像翻开案卷一样让面板进入，遮罩淡入，新线索章随后落下。
    if dimObject ~= nil then
      Anim.fadeIn(dimObject, 0.20)
    end
    if contentObject ~= nil then
      Anim.scaleIn(contentObject, 0.28)
    end
    if newStampObject ~= nil and isNew == true then
      Anim.scaleIn(newStampObject, 0.22, 0.18)
    end
  elseif isNew == true and newStampObject ~= nil then
    Anim.pop(newStampObject, 1.08)
  end
  return true
end

local reasoningStep = 0
local reasoningShown = false
local reasoningNoticeShown = false
local reasoningSteps = {
  { title = "推论①：这封信是谁写的？", images = {"notebook"}, lines = {
    "勒索信：歪斜的字迹仍透着稚气，警察被拼成 pollice；这些疑点不足以单独定案。",
    "练习册：缺页纸根与勒索信的锯齿状撕痕完全吻合，说明信纸来自梅的练习册。",
    "结合字迹与用纸，最合理的解释是梅自己写了信，伪装出绑架的表象。",
  } },
  { title = "推论②：有没有外来绑匪？", images = {"footprint", "tin"}, lines = {
    "窗台脚印：儿童尺码，窗闩由内部打开，窗框没有撬痕；脚印朝向本身不能证明进出方向。",
    "饼干罐：少了一包干粮，说明离开前做过准备。管家曾看见梅拎着蓝布包袱独自出门，附近没有陌生马车。",
    "三条信息共同支持主动离家，而非外来者强行绑架；具体离开路线仍不能只凭脚印确定。",
  } },
  { title = "推论③：她为什么走？", images = {"diary", "letter"}, lines = {
    "日记：‘他不想要我了……’哭泣女孩与校门涂鸦，透露她害怕被送走、被爷爷抛弃。",
    "校方来信：上周寄到的入学确认函，证明寄宿安排确实存在，而船长尚未向梅解释。",
    "两件证物互相印证：这是一场有准备的出走，动机是逃避寄宿学校，而非贪玩。",
  } },
  { title = "推论④：她去了哪里？", images = {"map"}, lines = {
    "蜡笔地图：河流、小船、骷髅旗和‘秘密基地’是藏身地的定位线索。",
    "恩肖船长：‘这是我给她讲过的地方……我年轻时停船的旧船屋。’",
    "地点闭合：梅极可能躲在泰晤士河畔的废弃木屋。立即去那里确认她的安全。",
  } },
  { title = "奎尔：真相已经清楚了", images = {"map"}, lines = {
    "拼上了。没有绑匪，没有闯入者——一个吓坏了的孩子，用一封拼错字的信，给自己争取了一个躲起来的地方。",
    "而她把藏身之处，画在了只有她和爷爷才懂的地图里。泰晤士河，旧船屋。",
    "我们走——记住，我们是去找一个吓坏了的孩子，不是去抓一个犯人。",
  } },
  { title = "推理完成：梅就在废弃船屋", images = {"map"}, lines = {
    "四组推论全部闭合：信件伪装 → 主动离家 → 害怕寄宿 → 藏身旧船屋。",
    "当前目标：前往河畔废弃木屋，揭开最后的真相。",
  } },
}

local function showReasoning()
  local data = reasoningSteps[reasoningStep]
  if data == nil then return end
  panelOpen = true
  applyLock()
  setActive(panelObject, true)
  setActive(dimObject, true)
  setActive(contentObject, true)
  setActive(newStampObject, false)
  if titleText then titleText.text = data.title end
  if explainText then explainText.text = table.concat(data.lines, "\n\n") end
  if countText then countText.text = "宅邸证物 6 / 6 · 勒索信已纳入分析" end
  if evidenceCodeText then evidenceCodeText.text = "推理时刻" end
  if statusText then
    local slots = {}
    for index = 1, 4 do slots[index] = index <= reasoningStep and "●" or "○" end
    statusText.text = table.concat(slots, "  →  ")
  end
  for key, object in pairs(imageObjects) do
    setActive(object, key == data.images[1])
  end
  setButtonText(closeButton, reasoningStep < #reasoningSteps and "确认推论，继续" or "前往废弃木屋")
end

local function advanceReasoning()
  if reasoningStep == 0 then return false end
  if reasoningStep < #reasoningSteps then
    reasoningStep = reasoningStep + 1
    showReasoning()
  else
    local state = rawget(_G, "AwcCase")
    if state then
      state.reasoningComplete = true
      state.reasoningReady = false
      state.boathouseUnlocked = true
      state.act = "boathouse_search"
      state.objective = "前往河畔废弃木屋，揭开最后的真相"
    end
    reasoningStep = 0
    hidePanel()
    setButtonText(closeButton, "关闭")
  end
  return true
end

local function bindClose()
  if closeButton == nil then
    return
  end
  closeListener = function()
    if advanceReasoning() then return end
    hidePanel()
  end
  closeButton.onClick:AddListener(closeListener)
  table.insert(listeners, { button = closeButton, handler = closeListener })
end

local function clearListeners()
  for _, item in ipairs(listeners) do
    if item.button ~= nil and item.handler ~= nil then
      item.button.onClick:RemoveListener(item.handler)
    end
  end
  listeners = {}
  closeListener = nil
end

function Start()
  if runtimeScope == nil then
    logger:warn("界面资源作用域不可用", tostring(runtimeScopeReason))
    return
  end

  panelObject = getObject(PANEL_PATH)
  dimObject = getObject(DIM_PATH)
  contentObject = getObject(CONTENT_PATH)
  titleText = getText(TITLE_PATH)
  explainText = getText(EXPLAIN_PATH)
  countText = getText(COUNT_PATH)
  statusText = getText(STATUS_PATH)
  caseCodeText = getText(CASE_CODE_PATH)
  evidenceCodeText = getText(EVIDENCE_CODE_PATH)
  newStampObject = getObject(NEW_STAMP_PATH)
  newStampText = getText(NEW_STAMP_TEXT_PATH)
  magnifierObject = getObject(MAGNIFIER_PATH)

  local closeObject = getObject(CLOSE_PATH)
  if closeObject ~= nil then
    closeButton = closeObject:GetComponent(ButtonType)
  end

  imageObjects = {}
  for key, path in pairs(IMAGE_PATHS) do
    imageObjects[key] = getObject(path)
  end

  setActive(dimObject, false)
  setActive(contentObject, false)
  setActive(panelObject, false)
  setActive(newStampObject, false)

  if countText ~= nil then
    countText.text = "已发现 0 / 6"
  end
  if statusText ~= nil then
    statusText.text = ""
  end

  bindClose()

  if host ~= nil and type(host.RegisterUi) == "function" then
    host.RegisterUi({ Show = showEvidence })
  else
    logger:warnOnce("no-host", "调查协调脚本不可用，证物界面无法接收查看请求", hostReason)
  end
end

function Update()
  Anim.tick(CS.UnityEngine.Time.unscaledDeltaTime)

  local state = rawget(_G, "AwcCase")
  if host ~= nil and type(state) == "table" and host.GetCount() >= 6 then
    if state.act == "reasoning" and not reasoningShown then
      reasoningShown = true
      reasoningStep = 1
      showReasoning()
    elseif state.reasoningReady and not state.reasoningComplete and not panelOpen and not reasoningNoticeShown then
      reasoningNoticeShown = true
      showEvidence("map", 6, false, true, true)
      if titleText then titleText.text = "推理时刻已就绪" end
      if explainText then explainText.text = "六件证物已经集齐。\n\n返回侦探事务所，整理证物并完成四组推论。\n\n谁写了信？有没有绑匪？为什么离开？藏在哪里？" end
      setButtonText(closeButton, "收起手册，返回事务所")
    end
    if state.reasoningReady and reasoningStep == 0 and panelOpen and statusText then
      statusText.color = CS.UnityEngine.Color(1, 0.75, 0.25, 0.55 + 0.45 * math.abs(math.sin(CS.UnityEngine.Time.unscaledTime * 3)))
    end
  end

  if not panelOpen then
    return
  end

  -- 玩家可能晚于界面脚本生成，打开期间补齐本地角色与初始镜头角度。
  if lockedActor == nil then
    lockedActor = DouyinActorService.GetLocalActor()
    if lockedActor ~= nil then
      lockedActor:Immobilize(true)
    end
  end
  if CameraService ~= nil then
    if savedYaw == nil then
      savedYaw = CameraService.GetYaw()
    end
    if savedPitch == nil then
      savedPitch = CameraService.GetPitch()
    end
    if savedYaw ~= nil and savedPitch ~= nil then
      -- 面板打开期间持续锁定镜头角度，避免拖拽视角把角色转离证物。
      CameraService.SetYaw(savedYaw)
      CameraService.SetPitch(savedPitch)
    end
  end
end

function OnDisable()
  hidePanel()
end

function OnDestroy()
  clearListeners()
  releaseLock()
  Anim.clearAll()
  panelObject = nil
  dimObject = nil
  contentObject = nil
  titleText = nil
  explainText = nil
  countText = nil
  statusText = nil
  caseCodeText = nil
  evidenceCodeText = nil
  newStampObject = nil
  newStampText = nil
  magnifierObject = nil
  closeButton = nil
  imageObjects = {}
end

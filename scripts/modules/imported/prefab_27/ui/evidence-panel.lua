---@id b6e657b0-1582-4c6b-9a20-e89e084a2dea
---@sourceScriptId 8c722770-b39e-4865-b5c0-ce92180c2593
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

-- 手册总览：七格证物（含事务所勒索信）与撕痕比对。
local MANUAL_OPEN_PATH = "manualOpenButton"
local MANUAL_PANEL_PATH = "manualPanel"
local MANUAL_CLOSE_PATH = "manualPanel/manualBoard/manualCloseButton"
local COMPARE_BUTTON_PATH = "manualPanel/manualBoard/compareButton"
local COMPARE_LABEL_PATH = "manualPanel/manualBoard/compareButton/compareLabel"
local COMPARE_RESULT_PATH = "manualPanel/manualBoard/compareResultText"
local MANUAL_SLOTS = {
  { id = "ransom", title = "勒索信" },
  { id = "notebook", title = "练习册" },
  { id = "footprint", title = "窗台脚印" },
  { id = "diary", title = "梅的日记" },
  { id = "map", title = "蜡笔地图" },
  { id = "tin", title = "饼干罐" },
  { id = "letter", title = "校方来信" },
}
for slotIndex, slot in ipairs(MANUAL_SLOTS) do
  slot.statusPath = "manualPanel/manualBoard/slot" .. slotIndex .. "Status"
end

local EVIDENCE = {
  notebook = {
    title = "梅的练习册",
    explain = "一本边角磨圆的习字练习册，扉页用铅笔写着梅的名字。内页是工整的抄写和算术，最后一页被撕掉了，只留下参差的纸根。",
  },
  footprint = {
    title = "窗台小鞋印",
    explain = "木窗台上留着一枚小小的泥鞋印，尺码是儿童尺寸，鞋尖朝着房间里面。窗框上的灰被蹭掉了一道。",
  },
  diary = {
    title = "梅的日记",
    explain = "布面日记本，页边夹着几朵压平的干花。最近几页记着天气、码头上进港的船，还有一只每天落在窗台上的海鸥。",
  },
  map = {
    title = "蜡笔地图",
    explain = "一张用蜡笔画的儿童地图：蓝色蜿蜒的河流、一条小船、一栋画着斜屋顶的房子，角落里还画了一面带图案的小旗。",
  },
  tin = {
    title = "厨房饼干罐",
    explain = "玻璃饼干罐放在厨房柜面上，铁盖没有合严，里面还剩几包用油纸包好的硬饼干。罐底留着一圈饼干屑。",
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
local manualOpen = false
local lockedActor = nil
local savedYaw = nil
local savedPitch = nil

local manualOpenButton = nil
local manualPanelObject = nil
local manualCloseButton = nil
local compareButton = nil
local compareLabel = nil
local compareResultText = nil
local slotStatusTexts = {}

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
  if not manualOpen then
    releaseLock()
  end
end

-- 勒索信由事务所案件脚本写入全局案件状态；手册只读。
local function isRansomViewed()
  local state = rawget(_G, "AwcCase")
  return type(state) == "table" and state.ransomViewed == true
end

local function refreshManual()
  for index, slot in ipairs(MANUAL_SLOTS) do
    local statusText = slotStatusTexts[index]
    if statusText ~= nil then
      local found = false
      if slot.id == "ransom" then
        found = isRansomViewed()
      elseif host ~= nil and type(host.HasDiscovered) == "function" then
        found = host.HasDiscovered(slot.id) == true
      end
      statusText.text = found and "● 已收录" or "○ 未发现"
    end
  end
  if compareLabel ~= nil then
    local done = host ~= nil and type(host.IsCompareDone) == "function" and host.IsCompareDone() == true
    compareLabel.text = done and "撕痕比对：吻合 ✓" or "撕痕比对：勒索信 × 练习册"
  end
end

local function hideManual()
  manualOpen = false
  setActive(manualPanelObject, false)
  if not panelOpen then
    releaseLock()
  end
end

local function showManual()
  if manualOpen then
    return
  end
  hidePanel()
  refreshManual()
  if compareResultText ~= nil then
    compareResultText.text = ""
  end
  manualOpen = true
  applyLock()
  setActive(manualPanelObject, true)
end

local function onCompare()
  if compareResultText == nil then
    return
  end
  if host == nil then
    compareResultText.text = "调查协调不可用。"
    return
  end
  if host.IsCompareDone() == true then
    compareResultText.text = "撕痕完全吻合——勒索信的纸来自梅的练习册。信，是她自己写的。"
    return
  end
  local hasRansom = isRansomViewed()
  local hasNotebook = host.HasDiscovered("notebook") == true
  if hasRansom and hasNotebook then
    host.SetCompareDone()
    compareResultText.text = "撕痕完全吻合——勒索信的纸来自梅的练习册。信，是她自己写的。"
    refreshManual()
  else
    local missing = {}
    if not hasRansom then
      table.insert(missing, "勒索信（事务所·写字桌）")
    end
    if not hasNotebook then
      table.insert(missing, "练习册（宅邸·卧室）")
    end
    compareResultText.text = "证物不足，尚缺：" .. table.concat(missing, "、") .. "。"
  end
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
      statusText.text = "调查完成 · 前往泰晤士河边的废弃船屋"
    elseif unlocked then
      statusText.text = "新目标：前往泰晤士河边的废弃船屋"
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

local function bindClose()
  if closeButton == nil then
    return
  end
  closeListener = function()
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

  -- 手册控件：开关按钮常驻，总览初始隐藏。
  local manualOpenObject = getObject(MANUAL_OPEN_PATH)
  if manualOpenObject ~= nil then
    manualOpenButton = manualOpenObject:GetComponent(ButtonType)
  end
  manualPanelObject = getObject(MANUAL_PANEL_PATH)
  local manualCloseObject = getObject(MANUAL_CLOSE_PATH)
  if manualCloseObject ~= nil then
    manualCloseButton = manualCloseObject:GetComponent(ButtonType)
  end
  local compareObject = getObject(COMPARE_BUTTON_PATH)
  if compareObject ~= nil then
    compareButton = compareObject:GetComponent(ButtonType)
  end
  compareLabel = getText(COMPARE_LABEL_PATH)
  compareResultText = getText(COMPARE_RESULT_PATH)
  slotStatusTexts = {}
  for index, slot in ipairs(MANUAL_SLOTS) do
    slotStatusTexts[index] = getText(slot.statusPath)
  end
  setActive(manualPanelObject, false)
  setActive(manualOpenObject, true)
  if manualOpenButton ~= nil then
    local handler = function()
      showManual()
    end
    manualOpenButton.onClick:AddListener(handler)
    table.insert(listeners, { button = manualOpenButton, handler = handler })
  end
  if manualCloseButton ~= nil then
    local handler = function()
      hideManual()
    end
    manualCloseButton.onClick:AddListener(handler)
    table.insert(listeners, { button = manualCloseButton, handler = handler })
  end
  if compareButton ~= nil then
    local handler = function()
      onCompare()
    end
    compareButton.onClick:AddListener(handler)
    table.insert(listeners, { button = compareButton, handler = handler })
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

  if not panelOpen and not manualOpen then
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
  hideManual()
end

function OnDestroy()
  clearListeners()
  releaseLock()
  Anim.clearAll()
  manualOpenButton = nil
  manualPanelObject = nil
  manualCloseButton = nil
  compareButton = nil
  compareLabel = nil
  compareResultText = nil
  slotStatusTexts = {}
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

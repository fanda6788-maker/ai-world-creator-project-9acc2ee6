---@id 818105fc-5727-4884-8a78-fb8e3e7ba5db
---@sourceScriptId e942e2ce-cac1-4874-a17a-85cc293e644d
---@referenceName scripts_ui_dialogue-ui.lua
-- 剧情对话框：默认隐藏，只允许玩家点击按钮后推进到下一句。
---@displayName 剧情对话框

local ButtonType = typeof(CS.UnityEngine.UI.Button)
local TextType = typeof(CS.UnityEngine.UI.Text)
local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")

local logger = Logger.create("dialogue-ui")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local PANEL_PATH = "dialogueRoot"
local NAME_PATH = "dialogueRoot/nameLabel"
local TEXT_PATH = "dialogueRoot/textLabel"
local BUTTON_PATH = "dialogueRoot/nextButton"
local BUTTON_LABEL_PATH = "dialogueRoot/nextButton/nextButtonLabel"

local panelObject = nil
local nameComponent = nil
local textComponent = nil
local nextButton = nil
local buttonLabel = nil
local buttonHandler = nil
local lines = nil
local lineIndex = 0
local isOpen = false
local lastAdvanceFrame = -1
local lastAdvanceTime = -100

local function getComponent(path, componentType, label)
  if runtimeScope == nil then
    return nil
  end
  local node, reason = runtimeScope:GetGameObjectByPath(path)
  if node == nil then
    logger:warnOnce("ui-missing-" .. label, "对话框控件缺失", path, "reason=" .. tostring(reason))
    return nil
  end
  return node:GetComponent(componentType)
end

local function updateButtonLabel()
  if buttonLabel == nil or lines == nil then
    return
  end
  if lineIndex >= #lines then
    buttonLabel.text = "点击结束"
  else
    buttonLabel.text = "点击继续"
  end
end

function ShowDialogue(speaker, content)
  if type(content) ~= "table" or #content == 0 then
    return false
  end
  if panelObject == nil or textComponent == nil then
    return false
  end
  lines = content
  lineIndex = 1
  if nameComponent ~= nil then
    nameComponent.text = tostring(speaker or "")
  end
  textComponent.text = tostring(lines[1])
  updateButtonLabel()
  if not isOpen then
    panelObject:SetActive(true)
  end
  isOpen = true
  return true
end

function AdvanceDialogue()
  if not isOpen or lines == nil then
    return false
  end
  -- 同一次点击即使被重复监听，也只能在当前帧推进一句。
  local currentFrame = CS.UnityEngine.Time.frameCount
  local currentTime = CS.UnityEngine.Time.unscaledTime
  if currentFrame == lastAdvanceFrame or currentTime - lastAdvanceTime < 0.35 then
    return false
  end
  lastAdvanceFrame = currentFrame
  lastAdvanceTime = currentTime
  lineIndex = lineIndex + 1
  if lineIndex > #lines then
    CloseDialogue()
    return true
  end
  if textComponent ~= nil then
    textComponent.text = tostring(lines[lineIndex])
  end
  updateButtonLabel()
  return true
end

function CloseDialogue()
  if not isOpen then
    return true
  end
  isOpen = false
  lineIndex = 0
  lines = nil
  if panelObject ~= nil then
    panelObject:SetActive(false)
  end
  return true
end

function IsDialogueOpen()
  return isOpen
end

-- 提供只读状态，供案件流程确认对话是否仍在等待玩家点击。
function GetDialogueProgress()
  local count = 0
  if lines ~= nil then
    count = #lines
  end
  return { isOpen, lineIndex, count }
end

function Start()
  -- 重新启用或重复初始化前先解除旧监听，避免一次点击连续推进多句。
  if nextButton ~= nil and buttonHandler ~= nil then
    nextButton.onClick:RemoveListener(buttonHandler)
  end
  nextButton = nil
  buttonHandler = nil
  if runtimeScope == nil then
    logger:warnOnce("dialogue-no-scope", "对话框缺少运行作用域", runtimeScopeReason)
    return
  end
  panelObject = runtimeScope:GetGameObjectByPath(PANEL_PATH)
  nameComponent = getComponent(NAME_PATH, TextType, "name")
  textComponent = getComponent(TEXT_PATH, TextType, "text")
  buttonLabel = getComponent(BUTTON_LABEL_PATH, TextType, "button-label")
  nextButton = getComponent(BUTTON_PATH, ButtonType, "next-button")
  if panelObject == nil then
    logger:warnOnce("dialogue-no-panel", "对话框面板缺失", PANEL_PATH)
    return
  end
  panelObject:SetActive(false)
  isOpen = false
  lastAdvanceFrame = -1
  lastAdvanceTime = -100
  if nextButton ~= nil then
    -- 不使用计时器或自动播放；每次推进都来自玩家的真实按钮点击。
    buttonHandler = function()
      AdvanceDialogue()
    end
    nextButton.onClick:AddListener(buttonHandler)
  end
end

function OnDestroy()
  if nextButton ~= nil and buttonHandler ~= nil then
    nextButton.onClick:RemoveListener(buttonHandler)
  end
  nextButton = nil
  buttonHandler = nil
end

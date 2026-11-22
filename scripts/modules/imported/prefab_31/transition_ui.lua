---@id 4e6daaaf-d592-4a60-ac1c-29fbf00cf95a
---@sourceScriptId 3b213f0f-02f4-473c-b619-ff1c83f93393
---@referenceName transition_ui.lua
-- 过场黑场：控制全屏遮罩透明度并显示当前场景名
---@displayName 餐厅过场黑场
---@start
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")
local logger = Logger.create("chop-house-transition-ui")

local UnityEngine = CS.UnityEngine
local Color = UnityEngine.Color
local Mathf = UnityEngine.Mathf
local Time = UnityEngine.Time

local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local overlayImage = nil
local overlayCanvasGroup = nil
local overlayBaseColor = nil
local labelText = nil
local labelBaseColor = nil
local dividerImage = nil
local dividerBaseColor = nil

local currentAlpha = 0
local targetAlpha = 0
local fadeSpeed = 0

local function findGameObject(paths)
  if runtimeScope == nil then
    return nil
  end
  for _, path in ipairs(paths) do
    local go, reason = runtimeScope:GetGameObjectByPath(path)
    if go ~= nil then
      return go
    end
    logger:warnOnce("missing-" .. path, "找不到界面节点 " .. path, reason)
  end
  return nil
end

local function applyAlpha(alpha)
  local clamped = math.max(0, math.min(1, alpha))
  if overlayImage ~= nil and overlayBaseColor ~= nil then
    overlayImage.color = Color(overlayBaseColor.r, overlayBaseColor.g, overlayBaseColor.b, clamped)
  elseif overlayCanvasGroup ~= nil then
    overlayCanvasGroup.alpha = clamped
  end
  if labelText ~= nil and labelBaseColor ~= nil then
    labelText.color = Color(labelBaseColor.r, labelBaseColor.g, labelBaseColor.b, clamped)
  end
  if dividerImage ~= nil and dividerBaseColor ~= nil then
    dividerImage.color = Color(dividerBaseColor.r, dividerBaseColor.g, dividerBaseColor.b, clamped * 0.75)
  end
end

local function setLabel(text)
  if labelText ~= nil then
    labelText.text = text or ""
  end
end

function Start()
  local overlayGo = findGameObject({"transitionRoot/fadeOverlay", "fadeOverlay"})
  if overlayGo ~= nil then
    overlayImage = overlayGo:GetComponent(typeof(CS.UnityEngine.UI.Image))
    if overlayImage ~= nil then
      overlayImage.raycastTarget = false
      overlayBaseColor = overlayImage.color
    else
      overlayCanvasGroup = overlayGo:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
      if overlayCanvasGroup == nil then
        overlayCanvasGroup = overlayGo:AddComponent(typeof(CS.UnityEngine.CanvasGroup))
      end
      overlayCanvasGroup.blocksRaycasts = false
      overlayCanvasGroup.interactable = false
    end
  end

  local labelGo = findGameObject({"transitionRoot/transitionLabel", "transitionLabel"})
  if labelGo ~= nil then
    labelText = labelGo:GetComponent(typeof(CS.UnityEngine.UI.Text))
    if labelText ~= nil then
      labelText.raycastTarget = false
      labelBaseColor = labelText.color
      labelText.text = ""
    end
  end

  local dividerGo = findGameObject({"transitionRoot/transitionDivider", "transitionDivider"})
  if dividerGo ~= nil then
    dividerImage = dividerGo:GetComponent(typeof(CS.UnityEngine.UI.Image))
    if dividerImage ~= nil then
      dividerImage.raycastTarget = false
      dividerBaseColor = dividerImage.color
    end
  end

  currentAlpha = 0
  targetAlpha = 0
  applyAlpha(0)
end

-- 变黑：label 为黑场中央显示的一行场景名。
function BeginFade(label, duration)
  setLabel(label)
  targetAlpha = 1
  local seconds = tonumber(duration) or 0.4
  fadeSpeed = seconds > 0 and (1 / seconds) or 1000
  if currentAlpha >= 0.999 then
    currentAlpha = 1
    applyAlpha(1)
  end
end

-- 从黑场恢复。
function EndFade(duration)
  targetAlpha = 0
  local seconds = tonumber(duration) or 0.4
  fadeSpeed = seconds > 0 and (1 / seconds) or 1000
end

function IsBusy()
  return math.abs(currentAlpha - targetAlpha) > 0.001
end

function Update()
  if currentAlpha == targetAlpha then
    return
  end
  currentAlpha = Mathf.MoveTowards(currentAlpha, targetAlpha, fadeSpeed * Time.unscaledDeltaTime)
  applyAlpha(currentAlpha)
  if currentAlpha <= 0.001 and targetAlpha <= 0.001 then
    currentAlpha = 0
    applyAlpha(0)
    setLabel("")
  end
end

function OnDestroy()
  if runtimeScopeReason ~= nil then
    logger:info("过场界面作用域不可用", runtimeScopeReason)
  end
end

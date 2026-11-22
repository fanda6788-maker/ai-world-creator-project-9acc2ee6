---@id 40f7f5b2-eeb2-4908-8b13-1398df4eae13
---@referenceName shop-fade.lua
-- 全屏黑幕的淡出淡入，向过场协调脚本提供本地遮罩
---@displayName 裁缝店黑屏过场

local Color = CS.UnityEngine.Color
local Time = CS.UnityEngine.Time
local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")

local logger = Logger.create("shop-fade")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local image = nil
local alpha = 0
local targetAlpha = 0
local fadeSpeed = 0
local pendingCallback = nil

local function applyAlpha()
  if image == nil then
    return
  end
  image.color = Color(0, 0, 0, alpha)
end

-- 由过场协调脚本调用：淡到全黑，完成后执行一次回调。
function FadeOut(duration, onDone)
  if image == nil then
    if onDone ~= nil then
      onDone()
    end
    return
  end
  local seconds = duration or 0.45
  targetAlpha = 1
  fadeSpeed = seconds > 0 and (1 / seconds) or 1000
  pendingCallback = onDone
end

function FadeIn(duration)
  if image == nil then
    return
  end
  local seconds = duration or 0.55
  targetAlpha = 0
  fadeSpeed = seconds > 0 and (1 / seconds) or 1000
  pendingCallback = nil
end

function Start()
  if runtimeScope == nil then
    logger:warn("无法取得黑幕 UI 作用域", runtimeScopeReason)
    return
  end

  local veil, veilReason = runtimeScope:GetGameObjectByPath("fadeVeil")
  if veil == nil then
    logger:warn("找不到遮罩控件 fadeVeil", veilReason)
    return
  end
  local component = veil:GetComponent(typeof(CS.UnityEngine.UI.Image))
  if component == nil then
    logger:warn("遮罩控件不是 Image")
    return
  end
  image = component
  image.raycastTarget = false
  alpha = 0
  applyAlpha()

  local host, hostReason = runtimeScope:GetRuntimeHostScript("shop-flow.lua")
  if host == nil then
    logger:warn("找不到过场协调脚本", hostReason)
    return
  end
  if type(host.RegisterFader) ~= "function" then
    logger:warn("过场协调脚本缺少黑幕登记接口")
    return
  end
  host.RegisterFader({ FadeOut = FadeOut, FadeIn = FadeIn })
end

function Update()
  if image == nil or alpha == targetAlpha then
    return
  end
  local step = fadeSpeed * Time.unscaledDeltaTime
  if targetAlpha > alpha then
    alpha = math.min(targetAlpha, alpha + step)
  else
    alpha = math.max(targetAlpha, alpha - step)
  end
  applyAlpha()
  if alpha == targetAlpha and pendingCallback ~= nil then
    local callback = pendingCallback
    pendingCallback = nil
    callback()
  end
end

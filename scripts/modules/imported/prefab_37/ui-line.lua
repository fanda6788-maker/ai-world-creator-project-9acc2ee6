---@id aa054ce1-aeb5-41ed-b0b3-1585c0ea007a
---@sourceScriptId c6897720-5c3e-4bd8-a38b-393a6dc1275c
---@referenceName ui-line.lua
---@displayName 船屋剧情界面
-- 船屋剧情界面：对白层、目标提示、黑场遮罩与号外结算页
-- 界面只做本地表现，向 Runtime Host（flow.lua）上报点击请求，不直接修改场景、模型或灯光。

local UnityEngine = CS.UnityEngine
local Time = UnityEngine.Time
local Color = UnityEngine.Color
local Vector2 = UnityEngine.Vector2
local ButtonType = typeof(CS.UnityEngine.UI.Button)
local TextType = typeof(CS.UnityEngine.UI.Text)
local ImageType = typeof(CS.UnityEngine.UI.Image)
local RectTransformType = typeof(CS.UnityEngine.RectTransform)
local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local Animation = require("official.ui.animation")

local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)
local uiLogger = Logger.create("ui-line")
local Anim = Animation.create("ui-line-animation")

-- Host 脚本名固定为 flow.lua，通过 RuntimeScope 取得其对外接口表。
local HOST_SCRIPT_ID = "flow.lua"
local HOST_RETRY_INTERVAL = 0.5

-- 正文基础字号与自动缩小阈值（节点宽度固定，字号缩小保证 4 行内放得下）。
local DIALOGUE_BASE_FONT = 36
local NARRATOR_BASE_FONT = 36
local HINT_BOB_AMPLITUDE = 3
local HINT_BOB_SPEED = 2.2

local PATH = {
    dialogue = "dialogueRoot",
    bodyRoot = "dialogueRoot/dialogueBodyRoot",
    nameText = "dialogueRoot/dialogueBodyRoot/speakerNameText",
    bodyText = "dialogueRoot/dialogueBodyRoot/dialogueText",
    narratorRoot = "dialogueRoot/narratorRoot",
    narratorText = "dialogueRoot/narratorRoot/narratorText",
    continueHint = "dialogueRoot/continueHint",
    objectiveRoot = "objectiveRoot",
    objectiveText = "objectiveRoot/objectiveText",
    blackout = "blackoutMask"
}

local componentCache = {}
local listeners = {}
local chatInputState = nil

local uiApi = nil
local hostScript = nil
local hostRegistered = false
local hostRetryElapsed = 0

local dialogueVisible = false
local objectiveVisible = false

local hintGameObject = nil
local hintRect = nil
local hintBasePos = nil
local hintPulseTime = 0

local blackImage = nil
local blackGameObject = nil
local blackAlpha = 0
local blackTarget = 0
local blackSpeed = 0

-- 按路径取组件并缓存；componentType 必须是 typeof(...) 得到的 System.Type。
local function getUiComponent(nodePath, componentType, label)
    if runtimeScope == nil or type(nodePath) ~= "string" then
        return nil
    end
    local cached = componentCache[nodePath]
    if cached ~= nil and cached[componentType] ~= nil then
        return cached[componentType]
    end
    local go, reason = runtimeScope:GetGameObjectByPath(nodePath)
    local component = go ~= nil and go:GetComponent(componentType) or nil
    if component == nil then
        uiLogger:warnOnce("missing-" .. tostring(label) .. "-" .. nodePath,
            "UI component unavailable", nodePath, "reason=" .. tostring(reason or label))
    else
        componentCache[nodePath] = cached or {}
        componentCache[nodePath][componentType] = component
    end
    return component
end

local function setActive(nodePath, active)
    local go = runtimeScope ~= nil and runtimeScope:GetGameObjectByPath(nodePath) or nil
    if go ~= nil and go.activeSelf ~= active then
        go:SetActive(active)
    end
end

local function setText(nodePath, value)
    local text = getUiComponent(nodePath, TextType, "Text")
    if text ~= nil then
        text.text = tostring(value or "")
        return text
    end
    return nil
end

-- 中文按字符数统计；utf8.len 不可用时退回字节数估算。
local function charCount(value)
    local text = tostring(value or "")
    local ok, count = pcall(utf8.len, text)
    if ok and type(count) == "number" then
        return count
    end
    return #text
end

local function fitFontSize(textComponent, baseSize, count, singleLineLimit, doubleLimit)
    if textComponent == nil then
        return
    end
    local size = baseSize
    if count > doubleLimit then
        size = math.floor(baseSize * 0.78)
    elseif count > singleLineLimit then
        size = math.floor(baseSize * 0.9)
    end
    textComponent.fontSize = size
end

-- 官方聊天输入面板与对话层占用同一块底部区域，对话出现时临时让位并在结束时恢复。
-- 横屏运行时节点名为 MainInputPanelH(Clone)，竖屏为 MainInputPanel(Clone)，两种都兼容。
local CHAT_LAYER_PATHS = {
    "Canvas/UIRoot/Bottom/MainInputPanelH(Clone)/ObserverNotHideLayer",
    "Canvas/UIRoot/Bottom/MainInputPanel(Clone)/ObserverNotHideLayer"
}

local function findOfficialChatLayer()
    if UnityEngine.GameObject == nil then
        return nil
    end
    local uiRoot = UnityEngine.GameObject.Find("UISystem")
    if uiRoot == nil then
        return nil
    end
    for _, path in ipairs(CHAT_LAYER_PATHS) do
        local chat = uiRoot.transform:Find(path)
        if chat ~= nil and chat.gameObject ~= nil then
            return chat.gameObject
        end
    end
    return nil
end

local function setOfficialChatVisible(visible)
    local chat = findOfficialChatLayer()
    if chat == nil then
        return
    end
    if chatInputState == nil then
        if visible then
            return
        end
        chatInputState = { gameObject = chat, active = chat.activeSelf }
    end
    chat:SetActive(visible)
end

local function restoreOfficialChat()
    if chatInputState == nil then
        return
    end
    if chatInputState.gameObject ~= nil then
        chatInputState.gameObject:SetActive(chatInputState.active)
    end
    chatInputState = nil
end

local function resolveHost()
    if runtimeScope == nil then
        return nil
    end
    return runtimeScope:GetRuntimeHostScript(HOST_SCRIPT_ID)
end

local function tryRegisterHost()
    if hostRegistered then
        return true
    end
    local host = resolveHost()
    if host == nil then
        return false
    end
    if type(host.RegisterUi) ~= "function" then
        uiLogger:warnOnce("host-register-ui-missing", "flow.lua 未提供 RegisterUi 接口")
        return false
    end
    local ok, err = pcall(host.RegisterUi, uiApi)
    if not ok then
        uiLogger:warnOnce("host-register-ui-failed", "RegisterUi 调用失败: " .. tostring(err))
        return false
    end
    hostScript = host
    hostRegistered = true
    return true
end

-- 取不到 Host 时忽略本次点击，不缓存失败结果，下次点击或重试仍可恢复。
local function callHost(methodName)
    local host = hostScript
    if host == nil or type(host[methodName]) ~= "function" then
        host = resolveHost()
    end
    if host == nil or type(host[methodName]) ~= "function" then
        return false
    end
    hostScript = host
    local ok, err = pcall(host[methodName])
    if not ok then
        uiLogger:warnOnce("host-call-failed-" .. tostring(methodName),
            "Host 调用失败: " .. tostring(methodName) .. " " .. tostring(err))
        return false
    end
    return true
end

local function applyBlack()
    if blackImage == nil then
        return
    end
    blackImage.color = Color(0, 0, 0, blackAlpha)
    blackImage.raycastTarget = blackAlpha > 0.02
    if blackGameObject ~= nil then
        local wantActive = blackAlpha > 0.001 or blackTarget > 0
        if blackGameObject.activeSelf ~= wantActive then
            blackGameObject:SetActive(wantActive)
        end
    end
end

local function prepareBlack()
    if blackImage ~= nil then
        return
    end
    blackImage = getUiComponent(PATH.blackout, ImageType, "Image")
    if blackImage ~= nil then
        blackGameObject = blackImage.gameObject
    end
end

local function ensureDialogueNode()
    if runtimeScope == nil then
        return false
    end
    setActive(PATH.dialogue, true)
    return true
end

-- 对外接口：Runtime Host 通过接口表以点号调用，均为顶层函数。
function ShowLine(speakerId, speakerName, text, emotion, isNarrator)
    if not ensureDialogueNode() then
        return false
    end

    local body = tostring(text or "")
    local narrator = isNarrator == true
    dialogueVisible = true

    if narrator then
        setActive(PATH.narratorRoot, true)
        setActive(PATH.bodyRoot, false)
        local narratorText = setText(PATH.narratorText, body)
        fitFontSize(narratorText, NARRATOR_BASE_FONT, charCount(body), 160, 200)
    else
        setActive(PATH.bodyRoot, true)
        setActive(PATH.narratorRoot, false)

        local name = tostring(speakerName or "")
        local nameText = setText(PATH.nameText, name)
        if nameText ~= nil and nameText.gameObject ~= nil then
            nameText.gameObject:SetActive(name ~= "")
        end

        local bodyText = setText(PATH.bodyText, body)
        fitFontSize(bodyText, DIALOGUE_BASE_FONT, charCount(body), 150, 190)
    end

    setActive(PATH.continueHint, true)
    setOfficialChatVisible(false)
    return true
end

function HideDialogue()
    dialogueVisible = false
    setActive(PATH.dialogue, false)
    restoreOfficialChat()
    return true
end

function SetObjective(text)
    objectiveVisible = true
    setActive(PATH.objectiveRoot, true)
    local label = setText(PATH.objectiveText, text)
    local frame = getUiComponent(PATH.objectiveRoot, RectTransformType, "任务框")
    if label ~= nil and frame ~= nil then
        -- 固定安全宽度，按中文换行后的实际高度扩展底框。
        local width = math.min(760, math.max(520, frame.rect.width))
        frame:SetSizeWithCurrentAnchors(UnityEngine.RectTransform.Axis.Horizontal, width)
        local rect = label:GetComponent(RectTransformType)
        if rect ~= nil then
            rect.anchorMin = Vector2(0, 1)
            rect.anchorMax = Vector2(1, 1)
            rect.pivot = Vector2(0.5, 1)
            rect.anchoredPosition = Vector2(0, -16)
            rect.sizeDelta = Vector2(-40, 60)
        end
        label.horizontalOverflow = UnityEngine.HorizontalWrapMode.Wrap
        label.verticalOverflow = UnityEngine.VerticalWrapMode.Truncate
        label.resizeTextForBestFit = false
        label.fontSize = 30
        label.alignment = UnityEngine.TextAnchor.UpperLeft
        UnityEngine.Canvas.ForceUpdateCanvases()
        local height = math.max(44, label.preferredHeight + 4)
        if rect ~= nil then rect.sizeDelta = Vector2(-40, height) end
        frame:SetSizeWithCurrentAnchors(UnityEngine.RectTransform.Axis.Vertical, height + 32)
    end
    return true
end

function HideObjective()
    objectiveVisible = false
    setActive(PATH.objectiveRoot, false)
    return true
end

function FadeToBlack(seconds)
    prepareBlack()
    if blackImage == nil then
        return false
    end
    local duration = tonumber(seconds) or 1
    if duration <= 0.05 then
        duration = 0.05
    end
    blackSpeed = 1 / duration
    blackTarget = 1
    if blackGameObject ~= nil and not blackGameObject.activeSelf then
        blackGameObject:SetActive(true)
    end
    applyBlack()
    return true
end

function FadeFromBlack(seconds)
    prepareBlack()
    if blackImage == nil then
        return false
    end
    local duration = tonumber(seconds) or 1
    if duration <= 0.05 then
        duration = 0.05
    end
    blackSpeed = 1 / duration
    blackTarget = 0
    if blackAlpha <= 0.001 then
        blackAlpha = 0
        applyBlack()
        return true
    end
    applyBlack()
    return true
end

function ResetUi()
    dialogueVisible = false
    objectiveVisible = false

    setActive(PATH.dialogue, false)
    setActive(PATH.objectiveRoot, false)
    setText(PATH.nameText, "")
    setText(PATH.bodyText, "……")
    setText(PATH.narratorText, "……")

    blackTarget = 0
    blackSpeed = 0
    blackAlpha = 0
    applyBlack()

    restoreOfficialChat()
    return true
end

uiApi = {
    ShowLine = ShowLine,
    SetObjective = SetObjective,
    HideObjective = HideObjective,
    FadeToBlack = FadeToBlack,
    FadeFromBlack = FadeFromBlack,
    HideDialogue = HideDialogue,
    ResetUi = ResetUi
}

local function onDialogueClick()
    -- 黑场未退去时不推进对白，避免玩家在黑屏里连点跳过剧情。
    if blackAlpha > 0.05 then
        return
    end
    callHost("RequestNext")
end

local function bindButton(nodePath, handler)
    local button = getUiComponent(nodePath, ButtonType, "Button")
    if button == nil then
        return
    end
    button.onClick:AddListener(handler)
    listeners[#listeners + 1] = { button = button, handler = handler }
end

local function clearListeners()
    for _, item in ipairs(listeners) do
        if item.button ~= nil and item.handler ~= nil then
            item.button.onClick:RemoveListener(item.handler)
        end
    end
    listeners = {}
end

function Start()
    if runtimeScope == nil then
        uiLogger:warn("resource root unavailable", tostring(runtimeScopeReason))
        return
    end

    prepareBlack()

    local hintText = getUiComponent(PATH.continueHint, TextType, "Text")
    if hintText ~= nil then
        hintGameObject = hintText.gameObject
        hintRect = hintGameObject:GetComponent(RectTransformType)
        if hintRect ~= nil then
            hintBasePos = hintRect.anchoredPosition
        end
    end

    bindButton(PATH.dialogue, onDialogueClick)

    ResetUi()
    tryRegisterHost()
end

function Update()
    local dt = Time.unscaledDeltaTime
    Anim.tick(dt)

    if blackAlpha ~= blackTarget and blackSpeed > 0 then
        local step = blackSpeed * dt
        if blackTarget > blackAlpha then
            blackAlpha = math.min(blackTarget, blackAlpha + step)
        else
            blackAlpha = math.max(blackTarget, blackAlpha - step)
        end
        applyBlack()
    end

    if dialogueVisible and hintRect ~= nil and hintBasePos ~= nil then
        hintPulseTime = hintPulseTime + dt
        hintRect.anchoredPosition = Vector2(hintBasePos.x,
            hintBasePos.y + math.sin(hintPulseTime * HINT_BOB_SPEED) * HINT_BOB_AMPLITUDE)
    end

    if not hostRegistered then
        hostRetryElapsed = hostRetryElapsed + dt
        if hostRetryElapsed >= HOST_RETRY_INTERVAL then
            hostRetryElapsed = 0
            tryRegisterHost()
        end
    end
end

function OnDestroy()
    clearListeners()
    Anim.clearAll()
    restoreOfficialChat()
    componentCache = {}
    hostScript = nil
    hostRegistered = false
end

---@id 849cc80c-de09-48b3-bf3a-5d9978b4168b
---@referenceName dialogue-ui.lua
-- 对质对话框：渲染剧情协调脚本推送的一屏内容，并把继续与选项点击回传给剧情
---@displayName 对质对话框
---@start
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")

local ButtonType = typeof(CS.UnityEngine.UI.Button)
local TextType = typeof(CS.UnityEngine.UI.Text)

local uiLogger = Logger.create("dialogue-ui")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local uiId = "ui-confrontation-dialogue"
local hostScriptId = "story-host.lua"

-- 控件路径相对 Canvas 根，取自界面资源的真实控件结构。
local ROOT_PATH = "DialogueRoot"
local SPEAKER_PATH = "DialogueRoot/DialoguePanel/SpeakerName"
local TEXT_PATH = "DialogueRoot/DialoguePanel/DialogueText"
local HINT_PATH = "DialogueRoot/DialoguePanel/ContinueHint"
local CONTINUE_PATH = "DialogueRoot/DialoguePanel/ContinueArea"
local CHOICE_PANEL_PATH = "DialogueRoot/ChoicePanel"
local CHOICE_A_PATH = "DialogueRoot/ChoicePanel/ChoiceA"
local CHOICE_B_PATH = "DialogueRoot/ChoicePanel/ChoiceB"
local CHOICE_A_TEXT_PATH = "DialogueRoot/ChoicePanel/ChoiceA/ChoiceAText"
local CHOICE_B_TEXT_PATH = "DialogueRoot/ChoicePanel/ChoiceB/ChoiceBText"

local uiComponents = {}
local listeners = {}
local rootGameObject = nil
local choicePanelGameObject = nil
local hostScript = nil
local uiInterface = nil

local function getUiComponent(nodePath, componentType, label)
    if runtimeScope == nil or type(nodePath) ~= "string" then
        return nil
    end
    local cached = uiComponents[nodePath]
    if cached ~= nil and cached[componentType] ~= nil then
        return cached[componentType]
    end
    local go, reason = runtimeScope:GetGameObjectByPath(nodePath)
    local component = go ~= nil and go:GetComponent(componentType) or nil
    if component == nil then
        uiLogger:warnOnce("missing-" .. label .. "-" .. nodePath,
            "UI component unavailable", nodePath, "reason=" .. tostring(reason or label))
    else
        uiComponents[nodePath] = cached or {}
        uiComponents[nodePath][componentType] = component
    end
    return component
end

local function setText(nodePath, value)
    local text = getUiComponent(nodePath, TextType, "Text")
    if text ~= nil then
        text.text = tostring(value)
    end
end

local function bindButton(nodePath, handler)
    local button = getUiComponent(nodePath, ButtonType, "Button")
    if button == nil then
        return
    end
    button.onClick:AddListener(handler)
    table.insert(listeners, { button = button, handler = handler })
end

local function clearListeners()
    for _, item in ipairs(listeners) do
        if item.button ~= nil and item.handler ~= nil then
            item.button.onClick:RemoveListener(item.handler)
        end
    end
    listeners = {}
end

local function setRootVisible(visible)
    if rootGameObject ~= nil then
        rootGameObject:SetActive(visible)
    end
end

local function setChoiceVisible(visible)
    if choicePanelGameObject ~= nil then
        choicePanelGameObject:SetActive(visible)
    end
end

local function requestContinue()
    if hostScript == nil or type(hostScript.Continue) ~= "function" then
        return
    end
    hostScript.Continue()
end

local function requestChoice(index)
    if hostScript == nil or type(hostScript.Choose) ~= "function" then
        return
    end
    hostScript.Choose(index)
end

-- 剧情协调脚本通过这个接口推送一屏内容：mode 为 advance / choice / end，visible=false 表示收起。
function ApplyView(view)
    if view == nil or view.visible ~= true then
        setRootVisible(false)
        return
    end
    setRootVisible(true)
    setText(SPEAKER_PATH, view.speaker or "")
    setText(TEXT_PATH, view.text or "")

    local mode = view.mode or "advance"
    if mode == "choice" then
        local choices = view.choices or {}
        setText(CHOICE_A_TEXT_PATH, choices[1] or "")
        setText(CHOICE_B_TEXT_PATH, choices[2] or "")
        setText(HINT_PATH, "")
        setChoiceVisible(true)
    else
        setChoiceVisible(false)
        if mode == "end" then
            setText(HINT_PATH, "点击结束 ▸")
        else
            setText(HINT_PATH, "点击继续 ▸")
        end
    end
end

uiInterface = { ApplyView = ApplyView }

function Start()
    if runtimeScope == nil then
        uiLogger:warn("resource scope unavailable", uiId, "reason=" .. tostring(runtimeScopeReason))
        return
    end

    rootGameObject = runtimeScope:GetGameObjectByPath(ROOT_PATH)
    choicePanelGameObject = runtimeScope:GetGameObjectByPath(CHOICE_PANEL_PATH)

    -- 开场收起对话框与抉择面板，由剧情推进决定何时显示。
    setRootVisible(false)

    bindButton(CONTINUE_PATH, requestContinue)
    bindButton(CHOICE_A_PATH, function()
        requestChoice(1)
    end)
    bindButton(CHOICE_B_PATH, function()
        requestChoice(2)
    end)

    hostScript = runtimeScope:GetRuntimeHostScript(hostScriptId)
    if hostScript == nil then
        uiLogger:warn("story host unavailable", uiId)
        return
    end
    if type(hostScript.SetUi) ~= "function" then
        uiLogger:warn("story host SetUi missing", uiId)
        return
    end
    hostScript.SetUi(uiInterface)
end

function OnDestroy()
    clearListeners()
    uiComponents = {}
    rootGameObject = nil
    choicePanelGameObject = nil
    hostScript = nil
end

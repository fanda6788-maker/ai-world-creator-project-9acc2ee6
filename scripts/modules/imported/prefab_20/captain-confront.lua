---@id 0bbf70bd-e1ed-4b8b-8b77-ebbd313f905b
---@referenceName captain-confront.lua
-- 船长恩肖的对质交互入口：玩家靠近时出现按钮，点击后请求剧情协调脚本推进对白
---@displayName 船长对质交互
---@start
---@var ButtonLabel:string="与船长对质"
---@name 交互按钮文案
---@desc 玩家靠近船长时显示的交互按钮文字
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")

local logger = Logger.create("captain-confront")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)
local hostScriptId = "story-host.lua"

local TextType = typeof(CS.UnityEngine.UI.Text)

-- 本地焦点上下文：只在本地玩家进入 / 离开范围时变化。
local localActorId = nil
local interactionButton = nil
-- Host 脚本查询成功后会一直可用，缓存避免每次点击都重新查询。
local hostScript = nil

local function getHost()
    if hostScript ~= nil then
        return hostScript
    end
    if runtimeScope == nil then
        return nil
    end
    local script, reason = runtimeScope:GetRuntimeHostScript(hostScriptId)
    if script == nil then
        logger:warnOnce("host-missing", "story host unavailable, reason=" .. tostring(reason))
        return nil
    end
    hostScript = script
    return script
end

local function refreshButtonLabel()
    if interactionButton == nil then
        return
    end
    local label = interactionButton:GetComponentInChildren(TextType)
    if label ~= nil then
        label.text = ButtonLabel
    end
end

function Start()
    if runtimeScope == nil then
        logger:warn("resource scope unavailable, reason=" .. tostring(runtimeScopeReason))
    end
end

function OnActorTriggerEnter(actor)
    if actor == nil or not actor.isLocal then
        return
    end
    localActorId = actor.actorID
    self:EnableInteraction()
end

function OnActorTriggerExit(actor)
    if actor == nil or not actor.isLocal then
        return
    end
    self:DisableInteraction()
    localActorId = nil
end

function OnFocus(handType)
    interactionButton = self:AddInteractorButton()
    refreshButtonLabel()
end

function OnLostFocus(handType)
    if interactionButton ~= nil then
        self:RemoveInteractorButton(interactionButton)
    end
    interactionButton = nil
end

function OnInteractorButtonClick(index)
    if index ~= 1 or localActorId == nil then
        return
    end
    local host = getHost()
    if host == nil or type(host.RequestConfront) ~= "function" then
        logger:warnOnce("host-api-missing", "RequestConfront is unavailable")
        return
    end
    host.RequestConfront(localActorId)
end

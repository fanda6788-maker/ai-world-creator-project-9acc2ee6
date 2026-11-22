---@id 5a5f1318-110d-4750-b197-da2e0aaa8623
---@referenceName fountain-interact.lua
-- 维多利亚喷泉：玩家走近后开启或关闭喷水，水柱特效由房间共享状态驱动，所有玩家看到同一状态。
---@displayName 喷泉交互
---@start
---@var JetEffect:UnityEngine.GameObject=nil
---@name 喷水特效
---@desc 喷泉开启时循环播放的水柱特效
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@varSync isRunning:bool=false
---@hidden
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")
local Effect = require("official.effect.playback")

local logger = Logger.create("fountain")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local interactionButton = nil
local localActorId = nil
local jetHandle = nil
local jetAnchor = nil
local subscribed = false

local function reportOnce(key, message)
    if logger ~= nil then
        logger:warnOnce(key, message)
    end
end

local function cacheAnchor()
    if runtimeScope == nil then
        reportOnce("fountain-scope", "fountain scope unavailable: " .. tostring(runtimeScopeReason))
        return
    end
    jetAnchor = runtimeScope:GetTransformByPath("TieredPedestal/CherubStatue/JetAnchor")
end

local function refreshButtonText()
    if interactionButton == nil then
        return
    end
    local label = interactionButton:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text), true)
    if label == nil then
        return
    end
    if isRunning:GetValue() then
        label.text = "关闭喷水"
    else
        label.text = "开启喷水"
    end
end

local function startJet()
    if jetHandle ~= nil or JetEffect == nil then
        return
    end
    local position = self.transform.position
    if jetAnchor ~= nil then
        position = jetAnchor.position
    end
    local handle, reason = Effect.create(self, JetEffect, position, { parent = self.gameObject })
    if handle == nil then
        reportOnce("fountain-jet-" .. tostring(reason), "fountain jet effect not started: " .. tostring(reason))
        return
    end
    jetHandle = handle
end

local function stopJet()
    if jetHandle == nil then
        return
    end
    jetHandle:Stop(true)
    jetHandle:Release()
    jetHandle = nil
end

local function applyRunning(running)
    if running then
        startJet()
    else
        stopJet()
    end
    refreshButtonText()
end

local function subscribeState()
    if subscribed then
        return
    end
    subscribed = true
    isRunning:OnValueChange(function(currentValue)
        applyRunning(currentValue == true)
    end)
end

function Start()
    cacheAnchor()
    subscribeState()
    applyRunning(isRunning:GetValue() == true)
end

function OnEnable()
    if jetAnchor == nil then
        cacheAnchor()
    end
    subscribeState()
    applyRunning(isRunning:GetValue() == true)
end

function OnDisable()
    stopJet()
    if interactionButton ~= nil then
        self:RemoveInteractorButton(interactionButton)
        interactionButton = nil
    end
    localActorId = nil
end

function OnDestroy()
    stopJet()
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
    refreshButtonText()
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
    local actor = DouyinActorService.GetActorById(localActorId)
    if actor == nil then
        return
    end
    if not CS.DouyinNetService.isNetworkSettled then
        return
    end

    if self:HasOwnership() then
        isRunning:SetValue(not isRunning:GetValue())
        return
    end

    self:RequestOwnership(function(success)
        if success then
            isRunning:SetValue(not isRunning:GetValue())
        end
    end)
end

---@id ee358536-69b8-487a-b475-a5d1b9d8d0b9
---@referenceName investigation_evidence-hotspot.lua
-- 单件证物的查看热点：感应范围、独占提示与查看请求。
---@displayName 证物查看热点
---@start
---@var EvidenceKey:string="notebook"
---@name 证物标识
---@desc 该热点对应的证物，由装配参数设置，不由面板展示给玩家
---@group 证物
---@end

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("evidence-hotspot")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)
local Vector3 = CS.UnityEngine.Vector3
local Time = CS.UnityEngine.Time

local host = nil
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("investigation_investigation-host.lua")
end

local localActor = nil
local isPresent = false
local isAvailable = false
local interactorButton = nil
local probeElapsed = 0
local PROBE_INTERVAL = 0.2

local function clearButton()
  if interactorButton ~= nil then
    self:RemoveInteractorButton(interactorButton)
    interactorButton = nil
  end
end

-- 协调脚本通过这个接口表决定当前是否展示“查看证物”入口。
local function SetAvailable(available)
  isAvailable = available == true
  if isAvailable then
    if localActor ~= nil then
      self:EnableInteraction()
    end
  else
    self:DisableInteraction()
    clearButton()
  end
  return true
end

local hotspotApi = { SetAvailable = SetAvailable }
local registered = false

local function registerWithHost()
  if registered then
    return true
  end
  if host ~= nil and type(host.RegisterHotspot) == "function" then
    host.RegisterHotspot(EvidenceKey, hotspotApi)
    registered = true
    return true
  end
  logger:warnOnce("no-host", "调查协调脚本不可用，证物热点无法参与选择", runtimeScopeReason)
  return false
end

registerWithHost()

local function refreshButtonText()
  if interactorButton == nil then
    return
  end
  local label = interactorButton:GetComponentInChildren(
    typeof(CS.UnityEngine.UI.Text), true)
  if label ~= nil then
    local names = {notebook="练习册",footprint="窗台脚印",diary="梅的日记",map="蜡笔画地图",tin="饼干罐",letter="校方来信"}
    label.text = "查看：" .. (names[EvidenceKey] or "证物")
  end
end

local function reportPresence(present)
  if host == nil or type(host.UpdatePresence) ~= "function" then
    return
  end
  local distance = 0
  if present and localActor ~= nil then
    distance = Vector3.Distance(localActor.position, self.transform.position)
  end
  host.UpdatePresence(EvidenceKey, present, distance)
end

function Start()
  registerWithHost()
end

function OnActorTriggerEnter(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  localActor = actor
  isPresent = true
  probeElapsed = 0
  reportPresence(true)
end

function OnActorTriggerExit(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  isPresent = false
  localActor = nil
  reportPresence(false)
  self:DisableInteraction()
  clearButton()
end

function Update()
  if not isPresent or localActor == nil then
    return
  end
  probeElapsed = probeElapsed + Time.deltaTime
  if probeElapsed < PROBE_INTERVAL then
    return
  end
  probeElapsed = 0
  reportPresence(true)
end

function OnFocus(handType)
  if not isAvailable or localActor == nil then
    return
  end
  if interactorButton ~= nil then
    return
  end
  interactorButton = self:AddInteractorButton()
  refreshButtonText()
end

function OnLostFocus(handType)
  clearButton()
end

function OnInteractorButtonClick(index)
  if index ~= 1 or not isAvailable or localActor == nil then
    return
  end
  if host == nil or type(host.Inspect) ~= "function" then
    logger:warnOnce("inspect-unavailable", "无法发起证物查看")
    return
  end
  host.Inspect(EvidenceKey)
end

function OnDisable()
  isPresent = false
  localActor = nil
  clearButton()
  if host ~= nil and type(host.UpdatePresence) == "function" then
    host.UpdatePresence(EvidenceKey, false, 0)
  end
end

function OnDestroy()
  if host ~= nil and type(host.UnregisterHotspot) == "function" then
    host.UnregisterHotspot(EvidenceKey)
  end
end

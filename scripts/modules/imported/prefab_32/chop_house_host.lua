---@id 994de934-9de6-4c47-983a-453cd939d4ee
---@sourceScriptId e4025487-adce-4b69-95bf-674217392ccd
---@referenceName chop_house_host.lua
-- 协调餐厅门口的进入、离开、黑场过场、传送与共享门状态
---@displayName 雾巷餐厅进出协调
---@start
---@varSync isDoorOpen:bool=false
---@hidden
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")
local logger = Logger.create("chop-house-host")

local UnityEngine = CS.UnityEngine
local Vector3 = UnityEngine.Vector3
local Quaternion = UnityEngine.Quaternion
local Time = UnityEngine.Time

local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local FADE_OUT_DURATION = 0.45
local TELEPORT_DELAY = 0.7
local FADE_IN_DURATION = 0.5
local SETTLE_DELAY = 0.6
-- 餐厅门在首次开启后保持敞开，避免多人进出时共享门状态互相干扰，
-- 也避免第三人称相机被门板挡在室外。
local DOOR_CLOSE_DELAY = 0.0

local spawnInterior = nil
local spawnStreet = nil
local doorScript = nil
local doorScriptScope = nil
local uiScript = nil
local uiScriptScope = nil
local pendingDoorState = nil

local phase = "idle"
local phaseElapsed = 0
local localActor = nil
local insideRestaurant = false
local doorCloseTimer = 0
local netReady = false

local function warnHost(message, reason)
  logger:warnOnce("host-" .. tostring(reason), message, reason or "")
end

local function getSpawn(name)
  if runtimeScope == nil then
    return nil
  end
  local transform, reason = runtimeScope:GetTransformByPath(name)
  if transform == nil then
    warnHost("找不到出生点 " .. name, reason)
  end
  return transform
end

local function getDoorScript()
  if doorScript ~= nil then
    return doorScript
  end
  if runtimeScope == nil then
    return nil
  end
  local building, buildingReason = runtimeScope:GetGameObjectByPath("Building")
  if building == nil then
    warnHost("找不到建筑实例", buildingReason)
    return nil
  end
  if doorScriptScope == nil then
    doorScriptScope = RuntimeScope.from(building)
  end
  if doorScriptScope == nil then
    return nil
  end
  local script, scriptReason = doorScriptScope:GetScript("door_visual.lua")
  if script == nil then
    warnHost("门脚本尚未就绪", scriptReason)
    return nil
  end
  doorScript = script
  return doorScript
end

local function getUiScript()
  if uiScript ~= nil then
    return uiScript
  end
  if runtimeScope == nil then
    return nil
  end
  local uiRoot, uiReason = runtimeScope:GetGameObjectByPath("ui-transition")
  if uiRoot == nil then
    warnHost("找不到过场界面", uiReason)
    return nil
  end
  if uiScriptScope == nil then
    uiScriptScope = RuntimeScope.from(uiRoot)
  end
  if uiScriptScope == nil then
    return nil
  end
  local script, scriptReason = uiScriptScope:GetScript("transition_ui.lua")
  if script == nil then
    warnHost("过场界面脚本尚未就绪", scriptReason)
    return nil
  end
  uiScript = script
  return uiScript
end

local function applyDoorVisual(open)
  local door = getDoorScript()
  if door ~= nil and type(door.SetOpen) == "function" then
    door.SetOpen(open == true)
    pendingDoorState = nil
    return
  end
  pendingDoorState = open == true
end

-- 门是共享状态：只有主权端写入，所有端通过同步变量播放同一开合。
local function requestDoorState(open)
  local value = open == true
  if not CS.DouyinNetService.isNetworkSettled then
    return false
  end
  if self:HasOwnership() then
    isDoorOpen:SetValue(value)
    return true
  end
  self:RequestOwnership(function(success)
    if success then
      isDoorOpen:SetValue(value)
    end
  end)
  return false
end

local function setupNetwork()
  if netReady then
    return
  end
  if not CS.DouyinNetService.isNetworkSettled then
    return
  end
  netReady = true
  isDoorOpen:OnValueChange(function(currentValue, _)
    applyDoorVisual(currentValue == true)
  end)
  -- 同步变量的初始值不会触发 OnValueChange，需要手动读取一次。
  applyDoorVisual(isDoorOpen:GetValue() == true)
end

local function teleportActor(actor, spawnTransform)
  if actor == nil or spawnTransform == nil then
    return false
  end
  actor:Teleport(spawnTransform.position, spawnTransform.rotation)
  return true
end

local function beginFade(labelText, duration)
  local ui = getUiScript()
  if ui ~= nil and type(ui.BeginFade) == "function" then
    ui.BeginFade(labelText, duration)
    return true
  end
  return false
end

local function endFade(duration)
  local ui = getUiScript()
  if ui ~= nil and type(ui.EndFade) == "function" then
    ui.EndFade(duration)
    return true
  end
  return false
end

local function openDoorForTransition()
  applyDoorVisual(true)
  requestDoorState(true)
  doorCloseTimer = DOOR_CLOSE_DELAY
end

local function closeDoorIfOwned()
  if not CS.DouyinNetService.isNetworkSettled then
    return
  end
  if self:HasOwnership() and isDoorOpen:GetValue() == true then
    isDoorOpen:SetValue(false)
  end
  applyDoorVisual(false)
end

function Start()
  spawnInterior = getSpawn("Spawn_Interior")
  spawnStreet = getSpawn("Spawn_Street")
  setupNetwork()
end

function OnNetSpawned()
  setupNetwork()
end

-- 入口触发脚本在本地玩家按下「进入餐厅」后调用。
function RequestEnter(actor)
  if actor == nil or not actor.isLocal then
    return false
  end
  if phase ~= "idle" or insideRestaurant then
    return false
  end
  if spawnInterior == nil then
    spawnInterior = getSpawn("Spawn_Interior")
  end
  if spawnInterior == nil then
    return false
  end

  localActor = actor
  insideRestaurant = true
  phase = "enterFade"
  phaseElapsed = 0
  openDoorForTransition()
  beginFade("餐厅", FADE_OUT_DURATION)
  return true
end

-- 室内触发脚本在本地玩家按下「回到雾巷」后调用。
function RequestExit(actor)
  if actor == nil or not actor.isLocal then
    return false
  end
  if phase ~= "idle" or not insideRestaurant then
    return false
  end
  if spawnStreet == nil then
    spawnStreet = getSpawn("Spawn_Street")
  end
  if spawnStreet == nil then
    return false
  end

  localActor = actor
  insideRestaurant = false
  phase = "exitFade"
  phaseElapsed = 0
  openDoorForTransition()
  beginFade("雾巷", FADE_OUT_DURATION)
  return true
end

function Update()
  setupNetwork()

  if pendingDoorState ~= nil then
    applyDoorVisual(pendingDoorState)
  end

  if doorCloseTimer > 0 then
    doorCloseTimer = doorCloseTimer - Time.deltaTime
    if doorCloseTimer <= 0 then
      doorCloseTimer = 0
      closeDoorIfOwned()
    end
  end

  if phase == "idle" then
    return
  end

  phaseElapsed = phaseElapsed + Time.deltaTime

  if phase == "enterFade" and phaseElapsed >= TELEPORT_DELAY then
    teleportActor(localActor, spawnInterior)
    endFade(FADE_IN_DURATION)
    phase = "enterSettle"
    phaseElapsed = 0
  elseif phase == "enterSettle" and phaseElapsed >= SETTLE_DELAY then
    phase = "idle"
    phaseElapsed = 0
    localActor = nil
  elseif phase == "exitFade" and phaseElapsed >= TELEPORT_DELAY then
    teleportActor(localActor, spawnStreet)
    endFade(FADE_IN_DURATION)
    phase = "exitSettle"
    phaseElapsed = 0
  elseif phase == "exitSettle" and phaseElapsed >= SETTLE_DELAY then
    phase = "idle"
    phaseElapsed = 0
    localActor = nil
  end
end

function OnDestroy()
  doorScript = nil
  uiScript = nil
  pendingDoorState = nil
  if runtimeScopeReason ~= nil then
    logger:info("协调作用域不可用", runtimeScopeReason)
  end
end

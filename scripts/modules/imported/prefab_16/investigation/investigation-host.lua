---@id a5bef05f-dbd4-40a4-ae7f-35cae5fb2bf0
---@referenceName investigation_investigation-host.lua
-- 恩肖宅邸调查的本地协调：证物热点选择、发现进度、剧情解锁与传送冷却。
---@displayName 恩肖宅邸调查协调
---@start
---@var TeleportCooldown:number=1.5
---@name 传送冷却
---@desc 进入或离开宅邸后，再次触发传送所需的等待秒数
---@group 传送
---@end

local Logger = require("official.core.logger")
local logger = Logger.create("earnshaw-host")
local Time = CS.UnityEngine.Time

-- 调查进度按本地玩家各自维护，不做跨端同步；证物在场景中始终保留。
local discovered = {}
local discoveredCount = 0
local clueFlags = {}
local hotspots = {}
local uiHandler = nil
local teleportReadyAt = 0
local evidenceKeys = {notebook=true, footprint=true, diary=true, map=true, tin=true, letter=true}

-- 延续现有案件状态，六件宅邸证物与事务所勒索信分别记录。
local caseState = rawget(_G, "AwcCase")
if type(caseState) ~= "table" then
  caseState = {}
  rawset(_G, "AwcCase", caseState)
end
caseState.clue_count = caseState.clue_count or 0
caseState.reasoningReady = caseState.reasoningReady == true
caseState.reasoningComplete = caseState.reasoningComplete == true
caseState.evidence = caseState.evidence or {}
discovered = caseState.evidence
for key in pairs(evidenceKeys) do
  if discovered[key] then discoveredCount = discoveredCount + 1 end
end
caseState.clue_count = discoveredCount
caseState.boathouseUnlocked = caseState.reasoningComplete

local function callApi(api, method, ...)
  if api == nil then
    return false
  end
  local fn = api[method]
  if type(fn) ~= "function" then
    return false
  end
  local ok, result = pcall(fn, ...)
  if not ok then
    logger:warnOnce("api-" .. tostring(method), "调查接口调用失败", tostring(result))
    return false
  end
  return true
end

local function selectNearest()
  local bestKey = nil
  local bestDistance = nil
  for key, entry in pairs(hotspots) do
    if entry.present and entry.api ~= nil then
      if bestDistance == nil or entry.distance < bestDistance then
        bestKey = key
        bestDistance = entry.distance
      end
    end
  end

  for key, entry in pairs(hotspots) do
    local shouldEnable = (key == bestKey)
    if entry.available ~= shouldEnable then
      entry.available = shouldEnable
      callApi(entry.api, "SetAvailable", shouldEnable)
    end
  end
end

-- 证物热点脚本在自身资源作用域中登记，并提供一个可切换交互通道的接口表。
function RegisterHotspot(key, api)
  if type(key) ~= "string" or key == "" or type(api) ~= "table" then
    return nil
  end
  local entry = hotspots[key]
  if entry == nil then
    entry = { present = false, distance = 0, available = false, api = api }
    hotspots[key] = entry
  else
    entry.api = api
  end
  return key
end

function UpdatePresence(key, present, distance)
  local entry = hotspots[key]
  if entry == nil then
    return false
  end
  entry.present = present == true
  if type(distance) == "number" then
    entry.distance = distance
  end
  selectNearest()
  return true
end

function UnregisterHotspot(key)
  local entry = hotspots[key]
  if entry == nil then
    return false
  end
  if entry.available then
    callApi(entry.api, "SetAvailable", false)
  end
  hotspots[key] = nil
  selectNearest()
  return true
end

-- 界面脚本启动时登记自己的显示接口，后续所有查看请求都由这里统一结算。
function RegisterUi(api)
  if api == nil or type(api.Show) ~= "function" then
    return false
  end
  uiHandler = api
  return true
end

function GetCount()
  return discoveredCount
end

function HasDiscovered(key)
  return discovered[key] == true
end

function HasClue(name)
  return clueFlags[name] == true
end

function IsConfrontationUnlocked()
  return discoveredCount >= 6
end

function IsInvestigationComplete()
  return discoveredCount >= 6
end

-- 玩家点击查看证物：首次查看才计数，重复查看只重新显示界面。
function Inspect(key)
  if type(key) ~= "string" or not evidenceKeys[key] then
    return false
  end

  local entry = hotspots[key]
  if entry == nil or not entry.present then
    return false
  end

  if uiHandler == nil then
    logger:warnOnce("ui-unavailable", "证物详情界面尚未登记，无法显示")
    return false
  end

  local isNew = not discovered[key]
  if isNew then
    discovered[key] = true
    discoveredCount = discoveredCount + 1
    caseState.clue_count = discoveredCount
    if discoveredCount < 6 then
      caseState.objective = "前往恩肖船长家寻找证据（" .. tostring(discoveredCount) .. " / 6）"
    end
    if discoveredCount == 6 and not caseState.reasoningComplete then
      caseState.reasoningReady = true
      caseState.act = "reasoning_return"
      caseState.objective = "六件证物已集齐：返回侦探事务所，开启推理时刻"
    end
    if key == "diary" then
      clueFlags.school_letter = true
    elseif key == "map" then
      clueFlags.old_boathouse = true
    end
  end

  local ok = callApi(uiHandler, "Show", key, discoveredCount, isNew,
    IsConfrontationUnlocked(), IsInvestigationComplete())
  return ok
end

function CanTeleport()
  return Time.time >= teleportReadyAt
end

function BeginTeleportCooldown()
  teleportReadyAt = Time.time + TeleportCooldown
  return teleportReadyAt
end

function OnDestroy()
  hotspots = {}
  uiHandler = nil
end

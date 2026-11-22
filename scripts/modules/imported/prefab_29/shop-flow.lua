---@id ebd4445c-e61e-4490-8033-01f63aa095a8
---@referenceName shop-flow.lua
-- 协调店门与店内的本地过场：开门、黑屏、传送、关门
---@displayName 裁缝店过场协调

local DouyinActorService = CS.DouyinActorService
local Logger = require("official.core.logger")

local logger = Logger.create("shop-flow")

local fader = nil
local sites = {}
local busy = false

local function oppositeRole(role)
  if role == "exterior" then
    return "interior"
  end
  return "exterior"
end

local function moveLocalActor(target)
  local actor = DouyinActorService.GetLocalActor()
  if actor == nil then
    logger:warnOnce("flow-no-actor", "本地玩家不存在，跳过传送")
    return false
  end
  local position = target.GetSpawnPosition()
  local rotation = target.GetSpawnRotation()
  if position == nil or rotation == nil then
    logger:warnOnce("flow-no-spawn", "目标站点缺少出生点")
    return false
  end
  actor:Teleport(position, rotation)
  return true
end

-- 由过场黑幕脚本在 Start 中登记；不可用时退化为直接切换。
function RegisterFader(api)
  if api == nil or type(api.FadeOut) ~= "function" or type(api.FadeIn) ~= "function" then
    return false
  end
  fader = api
  return true
end

-- 由门面或店内脚本登记，提供开门、关门与到达站点。
function RegisterSite(role, api)
  if type(role) ~= "string" or api == nil then
    return false
  end
  if type(api.GetSpawnPosition) ~= "function" or type(api.GetSpawnRotation) ~= "function" then
    return false
  end
  sites[role] = api
  return true
end

function IsBusy()
  return busy
end

-- fromRole 为玩家当前所在站点：exterior 走进店内，interior 回到雾巷。
function RequestUse(fromRole)
  if busy then
    return false
  end
  local source = sites[fromRole]
  local target = sites[oppositeRole(fromRole)]
  if source == nil or target == nil then
    logger:warnOnce("flow-site-missing", "起止站点未登记", fromRole)
    return false
  end

  busy = true
  if type(source.OpenDoor) == "function" then
    source.OpenDoor()
  end

  local function arrive()
    local moved = moveLocalActor(target)
    if moved then
      if type(source.CloseDoor) == "function" then
        source.CloseDoor(0.8)
      end
      if fader ~= nil and type(fader.FadeIn) == "function" then
        fader.FadeIn(0.55)
      end
    end
    busy = false
  end

  if fader ~= nil and type(fader.FadeOut) == "function" then
    fader.FadeOut(0.45, arrive)
  else
    logger:warnOnce("flow-fader-missing", "黑屏遮罩未就绪，直接切换")
    arrive()
  end
  return true
end

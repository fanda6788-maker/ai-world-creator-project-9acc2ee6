---@id 7d9690d6-2f76-4c5f-93e3-9f61f8287f99
---@referenceName entrance_door-portal.lua
-- 宅邸进入 / 离开感应区域：只让本地玩家看到按钮并传送其本人。
---@displayName 宅邸传送门
---@start
---@var Mode:string="enter"
---@name 传送方向
---@desc enter 传送到室内入口内侧，leave 传送到正门台阶前庭院
---@enum enter=进入宅邸,leave=离开宅邸
---@var ButtonText:string="进入恩肖宅邸"
---@name 按钮文字
---@group 交互
---@end

local Logger = require("official.core.logger")
local RuntimeScope = require("official.core.runtime_scope")
local logger = Logger.create("door-portal")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local host = nil
if runtimeScope ~= nil then
  host = runtimeScope:GetRuntimeHostScript("investigation_investigation-host.lua")
end

-- 目标定位点按传送方向从当前感应区域所在资源根解析，避免写死世界坐标。
local targetPath = "InnerSpawnPoint"
if Mode == "leave" then
  targetPath = "OuterSpawnPoint"
end

local targetTransform = nil
if runtimeScope ~= nil then
  targetTransform = runtimeScope:GetTransformByPath(targetPath)
end

local localActorId = nil
local interactorButton = nil

function Start()
  -- 外观门扇使用进入传送交互，其碰撞不得堵住玩家靠近入口的路线。
  if Mode ~= "enter" or runtimeScope == nil then return end
  local door = runtimeScope:GetGameObjectByPath("EarnshawExterior/BuildingShell/EntranceDoorAssembly/DoorLeafPivot")
  if door == nil and self.transform.parent ~= nil and self.transform.parent.parent ~= nil then
    local node = self.transform.parent.parent:Find("EarnshawExterior/BuildingShell/EntranceDoorAssembly/DoorLeafPivot")
    if node ~= nil then door = node.gameObject end
  end
  if door ~= nil then
    local colliders = door:GetComponentsInChildren(typeof(CS.UnityEngine.Collider), true)
    for i = 0, colliders.Length - 1 do colliders[i].enabled = false end
  end
end

local function refreshButtonText()
  if interactorButton == nil then
    return
  end
  local label = interactorButton:GetComponentInChildren(
    typeof(CS.UnityEngine.UI.Text), true)
  if label ~= nil then
    label.text = ButtonText
  end
end

local function clearButton()
  if interactorButton ~= nil then
    self:RemoveInteractorButton(interactorButton)
    interactorButton = nil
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
  clearButton()
  localActorId = nil
end

function OnFocus(handType)
  if localActorId == nil then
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
  if index ~= 1 or localActorId == nil then
    return
  end

  local actor = DouyinActorService.GetActorById(localActorId)
  if actor == nil or not actor.isLocal then
    return
  end
  if targetTransform == nil then
    logger:warnOnce("no-target", "缺少传送目标定位点", runtimeScopeReason or targetPath)
    return
  end
  if host == nil or type(host.CanTeleport) ~= "function"
      or type(host.BeginTeleportCooldown) ~= "function" then
    logger:warnOnce("no-host", "调查协调脚本不可用，无法传送")
    return
  end
  if not host.CanTeleport() then
    return
  end

  host.BeginTeleportCooldown()
  actor:Teleport(targetTransform.position, targetTransform.rotation)
  self:DisableInteraction()
  clearButton()
end

function OnDisable()
  clearButton()
  localActorId = nil
end

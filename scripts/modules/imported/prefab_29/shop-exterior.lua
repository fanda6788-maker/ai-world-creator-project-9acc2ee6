---@id d97fa4b8-045c-4d0c-9b6a-695439ff77e2
---@referenceName shop-exterior.lua
-- 店门外触发区：显示进入提示、开门并请求黑屏过场
---@displayName 店门进入交互
---@start
---@var EnterText:string="进入裁缝店"
---@name 进入提示文字
---@desc 玩家走到店门口时显示的交互按钮文案
---@end

local Vector3 = CS.UnityEngine.Vector3
local Quaternion = CS.UnityEngine.Quaternion
local Time = CS.UnityEngine.Time
local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")

local logger = Logger.create("shop-exterior")
local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)
local host = nil
local hostReason = nil
if runtimeScope ~= nil then
  host, hostReason = runtimeScope:GetRuntimeHostScript("shop-flow.lua")
end

local button = nil
local door = nil
local doorBase = nil
local doorAngle = 0
local doorTarget = 0
local closeDelay = -1
local doorSpeed = 260

local function rootTransform()
  if runtimeScope == nil then
    return nil
  end
  local rootGameObject = runtimeScope:GetResourceRoot()
  if rootGameObject == nil then
    return nil
  end
  return rootGameObject.transform
end

local function applyDoorAngle()
  if door == nil or doorBase == nil then
    return
  end
  door.localEulerAngles = Vector3(doorBase.x, doorBase.y + doorAngle, doorBase.z)
end

-- 供过场协调脚本调用：向内开门，并取消未执行的关门计划。
function OpenDoor()
  doorTarget = 100
  closeDelay = -1
end

function CloseDoor(delaySeconds)
  closeDelay = delaySeconds or 0.6
end

-- 玩家从店内返回时落在这里：门前空位，面朝店门。
function GetSpawnPosition()
  local root = rootTransform()
  if root == nil then
    return Vector3(0, 0.12, 0)
  end
  return root:TransformPoint(Vector3(0, 0.12, 1.9))
end

function GetSpawnRotation()
  local root = rootTransform()
  if root == nil then
    return Quaternion.identity
  end
  return root.rotation * Quaternion.Euler(0, 180, 0)
end

function Start()
  if runtimeScope == nil then
    logger:warn("无法取得门面资源作用域", runtimeScopeReason)
    return
  end

  local doorNode, doorReason = runtimeScope:GetTransformByPath("DoorLeafPivot")
  if doorNode == nil then
    logger:warn("找不到门扇节点", doorReason)
  else
    door = doorNode
    doorBase = doorNode.localEulerAngles
    doorAngle = 0
    applyDoorAngle()
  end

  if host == nil then
    logger:warn("找不到过场协调脚本", hostReason)
    return
  end
  if type(host.RegisterSite) ~= "function" then
    logger:warn("过场协调脚本缺少站点登记接口")
    return
  end
  host.RegisterSite("exterior", {
    OpenDoor = OpenDoor,
    CloseDoor = CloseDoor,
    GetSpawnPosition = GetSpawnPosition,
    GetSpawnRotation = GetSpawnRotation,
  })
end

function Update()
  if door == nil then
    return
  end
  if closeDelay > 0 then
    closeDelay = closeDelay - Time.deltaTime
    if closeDelay <= 0 then
      closeDelay = -1
      doorTarget = 0
    end
  end
  if doorAngle == doorTarget then
    return
  end
  local step = doorSpeed * Time.deltaTime
  if doorTarget > doorAngle then
    doorAngle = math.min(doorTarget, doorAngle + step)
  else
    doorAngle = math.max(doorTarget, doorAngle - step)
  end
  applyDoorAngle()
end

function OnActorTriggerEnter(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  self:EnableInteraction()
end

function OnActorTriggerExit(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  self:DisableInteraction()
end

function OnFocus(handType)
  if button ~= nil then
    return
  end
  button = self:AddInteractorButton()
  if button == nil then
    return
  end
  local label = button:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text))
  if label ~= nil then
    label.text = EnterText
  end
end

function OnLostFocus(handType)
  if button == nil then
    return
  end
  self:RemoveInteractorButton(button)
  button = nil
end

function OnInteractorButtonClick(index)
  if index ~= 1 then
    return
  end
  if host == nil or type(host.RequestUse) ~= "function" then
    logger:warnOnce("exterior-no-flow", "过场协调脚本不可用")
    return
  end
  host.RequestUse("exterior")
end

---@id 11b0d4dd-cb01-42eb-847f-eece375e151c
---@sourceScriptId 6e7c60e5-339b-41de-a676-9b5825f85253
---@referenceName door_visual.lua
-- 控制建筑门扇绕左侧铰链开合，并播放门轴音效
---@displayName 餐厅门开合
---@start
---@var DoorCreakSound:UnityEngine.AudioClip=nil
---@name 门轴音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var DoorCreakVolume:number=0.8
---@name 音量
---@desc 0–1，0 表示静音
---@var DoorCreakMaxDistance:number=8
---@name 最大作用范围
---@desc 距门口的可听半径，单位米；小于等于 0 时不播放
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")
local logger = Logger.create("chop-house-door")

local UnityEngine = CS.UnityEngine
local Vector3 = UnityEngine.Vector3
local Mathf = UnityEngine.Mathf
local Time = UnityEngine.Time
local AudioRolloffMode = UnityEngine.AudioRolloffMode

local runtimeScope, runtimeScopeReason = RuntimeScope.from(self)

local OPEN_ANGLE = 95
local OPEN_SPEED = 150

local doorPivot = nil
local audioSource = nil
local currentClip = nil
local currentAngle = 0
local targetAngle = 0
local isOpen = false
-- 模型导入到运行态后沿 X 轴镜像，门扇可能从铰链向 -X 展开；
-- 按实际门扇方向决定旋转正负，保证两种情况下都向室内开启。
local openSign = 1

local function applySoundSettings()
  if audioSource == nil then
    return false
  end
  if currentClip ~= DoorCreakSound then
    audioSource:Stop()
    currentClip = DoorCreakSound
  end
  audioSource.volume = math.max(0, math.min(1, DoorCreakVolume))
  local distance = DoorCreakMaxDistance
  if currentClip == nil or audioSource.volume == 0 or distance <= 0 then
    audioSource:Stop()
    return false
  end
  audioSource.minDistance = math.min(1, distance * 0.1)
  audioSource.maxDistance = distance
  return true
end

local function playCreak()
  if applySoundSettings() then
    audioSource:PlayOneShot(currentClip)
  end
end

local openSignReady = false

-- 依据门扇网格相对铰链的展开方向判断开启符号：
-- 门扇在 +X 侧时绕 Y 正向旋转向室内，镜像到 -X 侧时改用负向。
local function resolveOpenSign()
  if openSignReady or doorPivot == nil then
    return
  end
  local leaf = doorPivot:Find("DoorLeaf")
  if leaf == nil or leaf.childCount == 0 then
    return
  end
  local sum = 0
  for index = 0, leaf.childCount - 1 do
    sum = sum + leaf:GetChild(index).localPosition.x
  end
  openSignReady = true
  if sum < 0 then
    openSign = -1
  end
end

function Start()
  if runtimeScope ~= nil then
    local pivot, reason = runtimeScope:GetTransformByPath("Exterior/Entrance/DoorPivot")
    if pivot == nil then
      pivot, reason = runtimeScope:GetTransformByPath("ChopHouse/Exterior/Entrance/DoorPivot")
    end
    if pivot == nil then
      logger:warnOnce("pivot-missing", "找不到门轴节点", reason)
    else
      doorPivot = pivot
      doorPivot.localEulerAngles = Vector3(0, 0, 0)
      resolveOpenSign()
    end
  else
    logger:warnOnce("scope-missing", "门脚本作用域不可用", runtimeScopeReason)
  end

  audioSource = self.gameObject:AddComponent(typeof(CS.UnityEngine.AudioSource))
  audioSource.playOnAwake = false
  audioSource.loop = false
  audioSource.spatialBlend = 1
  audioSource.rolloffMode = AudioRolloffMode.Linear
  applySoundSettings()
end

function SetOpen(open)
  local nextOpen = open == true
  if nextOpen == isOpen then
    return
  end
  isOpen = nextOpen
  resolveOpenSign()
  targetAngle = nextOpen and (OPEN_ANGLE * openSign) or 0
  if nextOpen then
    playCreak()
  end
end

function IsOpen()
  return isOpen
end

function Update()
  if doorPivot == nil then
    return
  end
  currentAngle = Mathf.MoveTowards(currentAngle, targetAngle, OPEN_SPEED * Time.deltaTime)
  doorPivot.localEulerAngles = Vector3(0, currentAngle, 0)
  if audioSource ~= nil and audioSource.isPlaying then
    applySoundSettings()
  end
end

function OnDisable()
  if audioSource ~= nil then
    audioSource:Stop()
  end
end

function OnDestroy()
  if audioSource ~= nil then
    audioSource:Stop()
    CS.UnityEngine.Object.Destroy(audioSource)
    audioSource = nil
  end
end

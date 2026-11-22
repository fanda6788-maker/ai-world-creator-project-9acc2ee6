---@id 4d4ddaae-0848-4378-82c3-8ad0891dc9a7
---@referenceName beggar-idle-sway.lua
-- 让跪坐乞讨的乞丐缓慢轻晃身体，营造呼吸与讨钱的细微动态
---@displayName 乞丐待机轻晃
---@start
---@var SwayAngle:number=0.8
---@name 轻晃角度
---@desc 身体前后轻晃的幅度，单位为度，数值越大动作越明显
---@group 待机动作
---@var SwayPeriod:number=6
---@name 轻晃周期
---@desc 完成一次完整轻晃循环所需的秒数
---@group 待机动作
---@end

local UnityEngine = CS.UnityEngine
local Time = CS.UnityEngine.Time

-- target 为脚本挂载对象的 Transform，basePosition/baseRotation 保存初始局部姿态用于叠加。
local target = nil
local basePosition = nil
local baseRotation = nil
local elapsed = 0

function Start()
  target = self.transform
  if target == nil then return end
  basePosition = target.localPosition
  baseRotation = target.localRotation
  elapsed = 0
end

function Update()
  if target == nil or basePosition == nil or baseRotation == nil then return end
  if SwayPeriod <= 0 then return end

  elapsed = elapsed + Time.deltaTime
  local phase = (elapsed / SwayPeriod) * math.pi * 2
  -- 前后轻晃：绕局部 X 轴小幅俯仰，幅度很小以免脚膝穿地。
  local pitch = math.sin(phase) * SwayAngle
  -- 呼吸起伏：只向上浮动，避免身体陷入地面。
  local lift = (1 - math.cos(phase)) * 0.5 * 0.004

  target.localRotation = baseRotation * UnityEngine.Quaternion.Euler(pitch, 0, 0)
  target.localPosition = UnityEngine.Vector3(basePosition.x, basePosition.y + lift, basePosition.z)
end

function OnDisable()
  -- 结束或隐藏时恢复初始姿态，避免带着偏移再次启用。
  if target == nil or basePosition == nil or baseRotation == nil then return end
  target.localPosition = basePosition
  target.localRotation = baseRotation
end

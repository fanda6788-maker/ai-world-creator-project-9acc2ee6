---@id e23818c7-768c-4322-a1c8-581ee4c5d190
---@sourceScriptId e4025487-adce-4b69-95bf-674217392ccd
---@referenceName chop_house_host.lua
---@displayName 餐馆独立空间传送
-- 外壳保持关闭，点击门口交互后将玩家送到独立室内。
local RuntimeScope=require("official.core.runtime_scope")
local U=CS.UnityEngine
local scope=RuntimeScope.from(self)
local enterPoint,exitPoint,ui=nil,nil,nil
local phase="idle"
local elapsed=0
local actor=nil
local inside=false
local function resolve()
 if scope==nil then return false end
 enterPoint=enterPoint or scope:GetTransformByPath("Spawn_Interior")
 exitPoint=exitPoint or scope:GetTransformByPath("Spawn_Street")
 if ui==nil then
  local root=scope:GetGameObjectByPath("ui-transition")
  if root~=nil then
   local s=RuntimeScope.from(root)
   if s~=nil then ui=s:GetScript("transition_ui.lua") end
  end
 end
 return enterPoint~=nil and exitPoint~=nil
end
local function begin(a,enter)
 if a==nil or not a.isLocal or phase~="idle" then return false end
 if enter==inside or not resolve() then return false end
 actor=a
 phase=enter and "enter" or "exit"
 elapsed=0
 if ui~=nil and type(ui.BeginFade)=="function" then ui.BeginFade(enter and "雾巷餐馆" or "回到街道",.25) end
 return true
end
function Start() resolve() end
function RequestEnter(a) return begin(a,true) end
function RequestExit(a) return begin(a,false) end
function IsInside() return inside end
function GetTransitionState() return {phase=phase,inside=inside,ready=resolve()} end
function Update()
 if phase=="idle" then return end
 elapsed=elapsed+U.Time.deltaTime
 if (phase=="enter" or phase=="exit") and elapsed>=.35 then
  local entering=phase=="enter"
  local point=entering and enterPoint or exitPoint
  if actor~=nil and point~=nil then
   actor:Teleport(point.position,point.rotation)
   inside=entering
  end
  if ui~=nil and type(ui.EndFade)=="function" then ui.EndFade(.3) end
  phase="settle";elapsed=0
 elseif phase=="settle" and elapsed>=.65 then
  phase="idle";elapsed=0;actor=nil
 end
end
function OnDestroy() actor=nil;ui=nil end

---@id c265d4e3-a81e-4370-a7b8-8d59c7d115a1
---@sourceScriptId dc473fac-4e18-4da5-b8db-ac077ed4d12d
---@referenceName trigger-bridge.lua
---@displayName 帆布查看交互
-- 靠近只显示按钮，玩家点击后才揭开帆布并开始终幕。
local RuntimeScope=require("official.core.runtime_scope")
local scope=RuntimeScope.from(self)
local actorId=nil
local button=nil
local started=false
local function ready()
 local state=rawget(_G,"AwcCase")
 return type(state)=="table" and state.reasoningComplete==true
end
local function clear()
 if button~=nil then self:RemoveInteractorButton(button);button=nil end
end
function OnActorTriggerEnter(actor)
 if actor==nil or not actor.isLocal then return end
 actorId=actor.actorID
 if ready() and not started then self:EnableInteraction() end
end
function OnActorTriggerExit(actor)
 if actor==nil or not actor.isLocal then return end
 actorId=nil;clear();self:DisableInteraction()
end
function OnFocus()
 if actorId==nil or started or not ready() or button~=nil then return end
 button=self:AddInteractorButton()
 if button~=nil then
  local label=button:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text),true)
  if label~=nil then label.text="掀开帆布，揭开真相" end
 end
end
function OnLostFocus() clear() end
function OnInteractorButtonClick(index)
 if index~=1 or actorId==nil or started or not ready() or scope==nil then return end
 local flow=scope:GetRuntimeHostScript("flow.lua")
 if flow~=nil and type(flow.BeginReveal)=="function" and flow.BeginReveal()==true then
  started=true;clear();self:DisableInteraction()
 end
end
function Update()
 if actorId~=nil and not started and ready() then self:EnableInteraction() end
end
function OnDisable() clear();actorId=nil end
function OnDestroy() clear() end

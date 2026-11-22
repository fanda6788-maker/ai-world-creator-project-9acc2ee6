---@id 09e8dc1e-90f2-4f57-97d8-231cbf7a8960
---@referenceName model_SeatAnchor05_pi-seat.lua
-- 石凳 05 的坐下、起身与多人占座同步
---@start
---@var TriggerRangeScale:number=1
---@name 触发范围倍率
---@desc 基于初始触发范围等比放大
---@group 交互
---@var enterSeatText:string="坐下"
---@name 坐下文案
---@desc 石凳空闲时交互按钮显示的文字
---@group 交互
---@var exitSeatText:string="起身"
---@name 起身文案
---@desc 本地玩家已坐下时交互按钮显示的文字
---@group 交互
---@var occupiedSeatText:string="已有人坐"
---@name 占用文案
---@desc 石凳已被其他玩家占用时显示的文字
---@group 交互
---@varSync seatTaken:boolean
---@end

local UnityEngine = CS.UnityEngine
local Trigger = require("official.interaction.trigger")
Trigger.applyRangeScale(self, TriggerRangeScale)

local standUpAnchorName = "StandUpAnchor05"
local interactionButton = nil
local localActor = nil
local currentPlayer = nil
local hasPassenger = false
local ownershipPending = false
local netSpawned = false
local JoyStickControlMain = nil
local standUpTrans = nil
local savedBoardOffset = nil
local savedBoardRotation = nil
local seatedActors = {}
local savedScale = {}

local function vectorSub(a, b)
  return UnityEngine.Vector3(a.x - b.x, a.y - b.y, a.z - b.z)
end

local function vectorAdd(a, b)
  return UnityEngine.Vector3(a.x + b.x, a.y + b.y, a.z + b.z)
end

local function safeDivScale(orig, p)
  local px = p.x
  local py = p.y
  local pz = p.z
  if px == 0 then px = 1 end
  if py == 0 then py = 1 end
  if pz == 0 then pz = 1 end
  return UnityEngine.Vector3(orig.x / px, orig.y / py, orig.z / pz)
end

local function isSeatTaken()
  if not netSpawned or seatTaken == nil then
    return false
  end
  return seatTaken:GetValue() == true
end

local function setButtonText(text)
  if interactionButton == nil then
    return
  end
  local label = interactionButton:GetComponentInChildren(typeof(UnityEngine.UI.Text))
  if label ~= nil then
    label.text = text
  end
end

local function refreshButtonText()
  if hasPassenger then
    setButtonText(exitSeatText)
  elseif isSeatTaken() then
    setButtonText(occupiedSeatText)
  else
    setButtonText(enterSeatText)
  end
end

local function ensureOwnership(action)
  if action == nil then
    return
  end
  if not DouyinNetService.isNetworkSettled then
    return
  end
  if self:HasOwnership() then
    action()
    return
  end
  if ownershipPending then
    return
  end
  ownershipPending = true
  self:RequestOwnership(function(bSucceed)
    ownershipPending = false
    if bSucceed then
      action()
    end
  end)
end

local function setSeatTaken(value)
  if not netSpawned or seatTaken == nil then
    return
  end
  ensureOwnership(function()
    if seatTaken:GetValue() ~= value then
      seatTaken:SetValue(value)
    end
  end)
end

function resolveSeatTrans()
  return self.transform
end

local function alignActorHipsToSeat(actor, target)
  target = target or resolveSeatTrans()
  if actor == nil or actor.gameObject == nil or target == nil then return end
  local trans = actor.gameObject.transform
  trans:SetParent(target)
  trans.localPosition = UnityEngine.Vector3.zero
  trans.localRotation = UnityEngine.Quaternion.identity
  local orig = savedScale[actor] or UnityEngine.Vector3.one
  trans.localScale = safeDivScale(orig, target.lossyScale)

  local animator = actor.gameObject:GetComponentInChildren(typeof(UnityEngine.Animator))
  if animator == nil then return end
  local hips = animator:GetBoneTransform(UnityEngine.HumanBodyBones.Hips)
  if hips == nil then return end
  local hipsPos = hips.position
  local transPos = trans.position
  trans.position = UnityEngine.Vector3(
    transPos.x - (hipsPos.x - transPos.x),
    transPos.y - (hipsPos.y - transPos.y),
    transPos.z - (hipsPos.z - transPos.z)
  )
end

local function setActorColliderEnabled(actor, enabled)
  if actor == nil or actor.gameObject == nil then return end
  local collider = actor.gameObject:GetComponent(typeof(UnityEngine.Collider))
  if collider == nil then
    collider = actor.gameObject:GetComponentInChildren(typeof(UnityEngine.Collider))
  end
  if collider ~= nil then
    collider.enabled = enabled
  end
end

local function placeActorAtStandPoint(actor)
  if actor == nil or actor.gameObject == nil then return end
  actor.gameObject.transform:SetParent(nil)
  if savedScale[actor] ~= nil then
    actor.gameObject.transform.localScale = savedScale[actor]
    savedScale[actor] = nil
  end
  if standUpTrans ~= nil then
    actor.position = standUpTrans.position
    actor.rotation = standUpTrans.rotation
  elseif savedBoardOffset ~= nil then
    actor.position = vectorAdd(self.transform.position, savedBoardOffset)
    actor.rotation = savedBoardRotation
    savedBoardOffset = nil
    savedBoardRotation = nil
  else
    local forward = self.transform.forward
    actor.position = UnityEngine.Vector3(
      self.transform.position.x - forward.x * 0.55,
      self.transform.position.y,
      self.transform.position.z - forward.z * 0.55
    )
    actor.rotation = self.transform.rotation
  end
end

function Start()
  if self.transform.parent ~= nil then
    standUpTrans = self.transform.parent:Find(standUpAnchorName)
  end
  JoyStickControlMain = CS.DouyinUIService.GetJoyStickControl(CS.UIType.MoveJoyStick)
  if JoyStickControlMain ~= nil then
    JoyStickControlMain:OnUIDrag(OnUIDragMainMoveUI)
  end
end

function OnNetSpawned()
  netSpawned = true
  seatTaken:OnValueChange(function(curVal, preVal)
    refreshButtonText()
  end)
  refreshButtonText()
end

function OnActorTriggerEnter(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  localActor = actor
  self:EnableInteraction()
end

function OnActorTriggerExit(actor)
  if actor == nil or not actor.isLocal then
    return
  end
  if localActor == actor then
    localActor = nil
  end
  self:DisableInteraction()
end

function OnFocus(handType)
  interactionButton = self:AddInteractorButton()
  refreshButtonText()
end

function OnInteractorButtonClick(index)
  local actorForAction = currentPlayer or localActor
  if index ~= 1 or actorForAction == nil then
    return
  end
  ensureOwnership(function()
    if currentPlayer ~= nil then
      currentPlayer:StandUp(self.gameObject)
      return
    end
    if isSeatTaken() then
      refreshButtonText()
      return
    end
    actorForAction:SitDown(self.gameObject)
  end)
end

function OnLostFocus(handType)
  if interactionButton ~= nil then
    self:RemoveInteractorButton(interactionButton)
  end
  interactionButton = nil
end

function OnSeatEntered(actor, handType)
  if actor == nil then return end
  local target = resolveSeatTrans()
  if target == nil then
    setActorColliderEnabled(actor, true)
    if actor.isLocal then
      hasPassenger = false
      refreshButtonText()
    end
    return
  end
  if actor.isLocal then
    savedBoardOffset = vectorSub(actor.gameObject.transform.position, self.transform.position)
    savedBoardRotation = actor.gameObject.transform.rotation
    hasPassenger = true
    currentPlayer = actor
    refreshButtonText()
    setSeatTaken(true)
  end
  savedScale[actor] = actor.gameObject.transform.localScale
  alignActorHipsToSeat(actor, target)
  seatedActors[actor] = target
  setActorColliderEnabled(actor, false)
end

function OnSeatExited(actor)
  if actor == nil then return end
  seatedActors[actor] = nil
  placeActorAtStandPoint(actor)
  setActorColliderEnabled(actor, true)
  if actor.isLocal then
    hasPassenger = false
    currentPlayer = nil
    setSeatTaken(false)
    refreshButtonText()
  end
end

function LateUpdate()
  for actor, target in pairs(seatedActors) do
    alignActorHipsToSeat(actor, target)
  end
end

function OnUIDragMainMoveUI(eventData)
  local currentLocalActor = CS.DouyinActorService.GetLocalActor()
  if currentLocalActor == nil or currentPlayer ~= currentLocalActor then return end
  currentLocalActor:StandUp(self.gameObject)
end

function OnDisable()
  if JoyStickControlMain ~= nil then
    JoyStickControlMain:OffUIDrag(OnUIDragMainMoveUI)
    JoyStickControlMain = nil
  end
  if interactionButton ~= nil then
    self:RemoveInteractorButton(interactionButton)
    interactionButton = nil
  end
end
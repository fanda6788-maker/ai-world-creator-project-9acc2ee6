---@id 98c30303-0e1e-448d-be5e-28296364beb6
---@referenceName agency-return-and-stairs.lua
---@displayName 事务所楼梯与返场推理
local engine = CS.UnityEngine
local arrival = nil
local sawOutside = false
local nextCheck = 0

function Start()
  local stairs = self.gameObject:GetComponentsInChildren(typeof(engine.MeshCollider), true)
  local count = 0
  for i = 0, stairs.Length - 1 do
    local surface = stairs[i]
    if surface.enabled and string.find(surface.name, "事务所楼梯通行面", 1, true) then
      count = count + 1
      local renderer = surface:GetComponent(typeof(engine.Renderer))
      if renderer then renderer.enabled = false end
    end
  end
  if count == 4 then
    local room = engine.GameObject.Find("侦探事务所内部")
    if room then
      local previous = room:GetComponentsInChildren(typeof(engine.Collider), true)
      for i = 0, previous.Length - 1 do
        local shape = previous[i]
        if string.find(shape.name, "^COL_StairRamp_") then shape.enabled = false end
      end
    end
  end
end

function Update()
  local now = engine.Time.unscaledTime
  if now < nextCheck then return end
  nextCheck = now + 0.10
  local state = rawget(_G, "AwcCase")
  if not state or state.reasoningComplete or not state.reasoningReady
      or state.act ~= "reasoning_return" or (state.clue_count or 0) < 6 then
    sawOutside = false
    return
  end
  if not arrival then
    local anchor = engine.GameObject.Find("事务所内部落点")
    if not anchor then return end
    arrival = anchor.transform
  end
  local actor = CS.DouyinActorService.GetLocalActor()
  if not actor then return end
  local p, q = actor.position, arrival.position
  local dx, dz = math.abs(p.x - q.x), p.z - q.z
  local onGroundFloor = math.abs(p.y - q.y) <= 1.05
  local inside = onGroundFloor and dx <= 1.85 and dz >= -2.2 and dz <= 1.6
  if inside and sawOutside then
    state.act = "reasoning"
    state.objective = "推理时刻：逐一确认四组推论"
    sawOutside = false
  elseif dx > 5 or math.abs(dz) > 5 or not onGroundFloor then
    sawOutside = true
  end
end

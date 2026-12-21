---@id 956b8fad-b5e4-41e4-992a-104165765285
---@referenceName bedroom-door.lua
---@displayName 梅房间房门开关
-- 房门默认向房内完全打开；点击开关，经过门口时不自动关闭。
local U = CS.UnityEngine
local door, closedRotation, openedRotation, actor, button
local opened = true
local elapsed = 1
local fromRotation, targetRotation
local function clearButton()
  if button then self:RemoveInteractorButton(button); button = nil end
end
local function setText(text)
  if button then
    local label = button:GetComponentInChildren(typeof(U.UI.Text), true)
    if label then label.text = text end
  end
end
local function refreshText()
  setText(opened and "关上梅房间房门" or "打开梅房间房门")
end
local function collision(enabled)
  if not door then return end
  local list = door:GetComponentsInChildren(typeof(U.Collider), true)
  for i = 0, list.Length - 1 do list[i].enabled = enabled end
end
function Start()
  local root = self.transform.parent.gameObject
  local transforms = root:GetComponentsInChildren(typeof(U.Transform), true)
  for i = 0, transforms.Length - 1 do
    if transforms[i].name == "Door_Bedroom_Pivot" then door = transforms[i] end
  end
  local renderers = root:GetComponentsInChildren(typeof(U.Renderer), true)
  for i = 0, renderers.Length - 1 do
    if string.find(renderers[i].name, "楼梯通行辅助", 1, true) then renderers[i].enabled = false end
  end
  if door then
    closedRotation = door.localRotation
    openedRotation = closedRotation * U.Quaternion.Euler(0, -100, 0)
    door.localRotation = openedRotation
    collision(false)
  end
end
function OnActorTriggerEnter(value)
  if not value or not value.isLocal then return end
  actor = value
  self:EnableInteraction()
end
function OnActorTriggerExit(value)
  if not value or not value.isLocal then return end
  actor = nil; clearButton(); self:DisableInteraction()
end
function OnFocus()
  if actor and door and not button then button = self:AddInteractorButton(); refreshText() end
end
function OnLostFocus() clearButton() end
function OnInteractorButtonClick(index)
  if index ~= 1 or not actor or not door or elapsed < 1 then return end
  if opened then
    local p = actor.position
    local threshold = door.position
    local dx, dz = p.x - threshold.x - .48, p.z - threshold.z
    if dx * dx + dz * dz < .55 * .55 then setText("请先离开门口，再关门"); return end
  end
  opened = not opened
  fromRotation = door.localRotation
  targetRotation = opened and openedRotation or closedRotation
  elapsed = 0
  collision(false)
  refreshText()
end
function Update()
  if not door or elapsed >= 1 then return end
  elapsed = math.min(1, elapsed + U.Time.deltaTime / .35)
  door.localRotation = U.Quaternion.Slerp(fromRotation, targetRotation, elapsed)
  if elapsed >= 1 then collision(not opened) end
end
function OnDisable() clearButton(); actor = nil end
function OnDestroy() clearButton() end

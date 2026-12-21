---@id c997ac6f-3292-403b-b3b3-893dd310b56e
---@referenceName agency-return-and-hud.lua
---@displayName 事务所返场推理与任务提示
local engine = CS.UnityEngine
local arrival, objective
local sawOutside = false
local nextCheck = 0
local lastText, lastWidth, lastLeft

local function refreshObjective()
  if not objective then
    objective = engine.GameObject.Find("objectiveRoot")
  end
  if not objective then return end
  local frame = objective:GetComponent(typeof(engine.RectTransform))
  local labelNode = frame and frame:Find("objectiveText")
  local label = labelNode and labelNode:GetComponent(typeof(engine.UI.Text))
  local parent = frame and frame.parent
  if not parent or not label then return end
  local parentSize = parent.rect
  if not parentSize or parentSize.width < 200 then return end
  local width = math.min(710, parentSize.width - 88)
  local left = math.min(148, parentSize.width - width - 40)
  if lastText == label.text and lastWidth == width and lastLeft == left then return end
  frame.anchorMin = engine.Vector2(0, 1)
  frame.anchorMax = engine.Vector2(0, 1)
  frame.pivot = engine.Vector2(0, 1)
  frame.anchoredPosition = engine.Vector2(left, -math.max(140, parentSize.height * .14))
  frame:SetSizeWithCurrentAnchors(engine.RectTransform.Axis.Horizontal, width)
  label.horizontalOverflow = engine.HorizontalWrapMode.Wrap
  label.verticalOverflow = engine.VerticalWrapMode.Overflow
  local rect = label.rectTransform
  rect.sizeDelta = engine.Vector2(-44, 60)
  engine.Canvas.ForceUpdateCanvases()
  local height = math.max(48, label.preferredHeight + 8)
  rect.sizeDelta = engine.Vector2(-44, height)
  frame:SetSizeWithCurrentAnchors(engine.RectTransform.Axis.Vertical, height + 34)
  lastText, lastWidth, lastLeft = label.text, width, left
end

local function shortenCanvasButton()
  local labels = engine.Object.FindObjectsOfType(typeof(engine.UI.Text))
  for i = 0, labels.Length - 1 do
    local label = labels[i]
    if label.text == "掀开帆布，揭开真相" then
      label.text = "掀开帆布"
      label.resizeTextForBestFit = true
      label.resizeTextMinSize = 15
      label.resizeTextMaxSize = label.fontSize
    end
  end
end

function Update()
  local now = engine.Time.unscaledTime
  if now < nextCheck then return end
  nextCheck = now + .15
  refreshObjective()
  local state = rawget(_G, "AwcCase")
  if not state then return end
  if state.boathouseUnlocked and state.act == "boathouse_search" then
    shortenCanvasButton()
  end
  if state.reasoningComplete or not state.reasoningReady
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

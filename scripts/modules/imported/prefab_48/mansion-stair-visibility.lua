---@id e404b92b-5c08-49dc-a304-cd0e0396d32a
---@referenceName mansion-stair-visibility.lua
---@displayName 宅邸楼梯通行面显示设置
function Start()
  local engine = CS.UnityEngine
  local renderers = self.gameObject:GetComponentsInChildren(typeof(engine.Renderer), true)
  for i = 0, renderers.Length - 1 do
    local item = renderers[i]
    if string.find(item.name, "楼梯通行辅助", 1, true) then item.enabled = false end
  end
end

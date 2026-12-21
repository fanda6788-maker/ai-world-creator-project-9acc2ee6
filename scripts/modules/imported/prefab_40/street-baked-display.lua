---@id e10483fb-f2ab-417f-919e-45ada530fa41
---@sourceScriptId 9a322d71-0c69-4347-ae66-efb32921a65a
---@referenceName street-baked-display.lua
---@displayName 街面烘焙照明显示
-- 仅处理本更新层内的街面烘焙贴图，保留路灯和隐蔽基础的实时受光。
local U = CS.UnityEngine
local entries = {}
local records = {}
local unsupported = 0

local function supports(m)
  if m.shader.name ~= "Douyin/AI/PBR/EnvLit_AI" then return false end
  for _, key in ipairs({"_BaseTex","_BaseColor","_ColorPower","_UseVertexColor","_RimPower","_EmissionTex","_EmissionMask","_EmissionColor","_EmissionPower","_ORM","_Metallic","_Smoothness","_AOIntensity"}) do
    if not m:HasProperty(key) then return false end
  end
  return true
end

function Start()
  local list = self.gameObject:GetComponentsInChildren(typeof(U.Renderer),true)
  for i=0,list.Length-1 do
    local renderer = list[i]
    local original = renderer.sharedMaterials
    local changed = renderer.sharedMaterials
    local touched = false
    for j=0,original.Length-1 do
      local mat = original[j]
      local texture = mat ~= nil and mat:HasProperty("_BaseTex") and mat:GetTexture("_BaseTex") or nil
      -- 本更新层只有六块烘焙街面使用图像纹理；灯具与隐蔽基础使用常量材质。
      if texture ~= nil and texture.width >= 64 and texture.height >= 64 then
        if supports(mat) then
          local copy = U.Material(mat)
          copy:SetTexture("_EmissionTex",mat:GetTexture("_BaseTex"))
          copy:SetTextureScale("_EmissionTex",mat:GetTextureScale("_BaseTex"))
          copy:SetTextureOffset("_EmissionTex",mat:GetTextureOffset("_BaseTex"))
          copy:SetTexture("_EmissionMask",U.Texture2D.whiteTexture)
          copy:SetColor("_EmissionColor",U.Color.white)
          copy:SetFloat("_EmissionPower",1)
          copy:EnableKeyword("_EMISSION")
          copy:SetColor("_BaseColor",U.Color.black)
          copy:SetFloat("_ColorPower",0)
          copy:SetFloat("_UseVertexColor",0)
          copy:SetFloat("_RimPower",0)
          copy:SetTexture("_ORM",U.Texture2D.whiteTexture)
          copy:SetFloat("_Metallic",1)
          copy:SetFloat("_Smoothness",0)
          copy:SetFloat("_AOIntensity",0)
          changed[j] = copy
          entries[#entries+1] = copy
          touched = true
        else
          unsupported = unsupported + 1
        end
      end
    end
    if touched then
      records[#records+1] = {renderer=renderer,original=original}
      renderer.sharedMaterials=changed
    end
  end
end

function GetDisplayState()
  return {materials=#entries,unsupported=unsupported}
end

function OnDestroy()
  for _,record in ipairs(records) do
    if record.renderer ~= nil then record.renderer.sharedMaterials=record.original end
  end
  for _,mat in ipairs(entries) do U.Object.Destroy(mat) end
  entries,records={},{}
end

---@id 5045209e-19aa-405c-95cd-519865396d45
---@referenceName 局部烘焙显示.lua

-- 让本修复层的烘焙贴图与既有街道使用相同的显示方式。
local U=CS.UnityEngine
local records={}
function Start()
 local list=self.gameObject:GetComponentsInChildren(typeof(U.Renderer),true)
 for i=0,list.Length-1 do
  local renderer=list[i]
  local original=renderer.sharedMaterials
  local changed=renderer.sharedMaterials
  for j=0,original.Length-1 do
   local m=original[j]
   if m and m:HasProperty('_BaseTex') and m:HasProperty('_EmissionPower') then
    local tex=m:GetTexture('_BaseTex')
    if tex and tex.width>=64 then
     local copy=U.Material(m)
     copy:SetTexture('_EmissionTex',tex)
     copy:SetTextureScale('_EmissionTex',m:GetTextureScale('_BaseTex'))
     copy:SetTextureOffset('_EmissionTex',m:GetTextureOffset('_BaseTex'))
     copy:SetTexture('_EmissionMask',U.Texture2D.whiteTexture)
     copy:SetColor('_EmissionColor',U.Color.white)
     copy:SetFloat('_EmissionPower',1)
     copy:EnableKeyword('_EMISSION')
     copy:SetColor('_BaseColor',U.Color.black)
     copy:SetFloat('_ColorPower',0)
     copy:SetFloat('_UseVertexColor',0)
     copy:SetFloat('_RimPower',0)
     copy:SetTexture('_ORM',U.Texture2D.whiteTexture)
     copy:SetFloat('_Metallic',1)
     copy:SetFloat('_Smoothness',0)
     copy:SetFloat('_AOIntensity',0)
     changed[j]=copy
     records[#records+1]=copy
    end
   end
  end
  renderer.sharedMaterials=changed
 end
end
function OnDestroy()
 for _,m in ipairs(records) do U.Object.Destroy(m) end
end

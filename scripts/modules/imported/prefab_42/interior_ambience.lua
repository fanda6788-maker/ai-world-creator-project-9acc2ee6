---@id 4b89be36-bff3-4343-a25d-3100f9ec7c32
---@sourceScriptId e3c02ce8-41ac-4624-9493-43d6823f981a
---@referenceName interior_ambience.lua
-- 在室内门厅位置循环播放餐馆环境声
---@displayName 餐馆室内环境声
---@start
---@var AmbienceSound:UnityEngine.AudioClip=nil
---@name 环境音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var AmbienceVolume:number=0.45
---@name 音量
---@desc 0–1，0 表示静音
---@var AmbienceMaxDistance:number=14
---@name 最大作用范围
---@desc 距室内声源的可听半径，单位米；小于等于 0 时不播放
---@end

local UnityEngine = CS.UnityEngine
local AudioRolloffMode = UnityEngine.AudioRolloffMode

local audioSource = nil
local currentClip = nil

local function applySoundSettings()
  if audioSource == nil then
    return false
  end
  if currentClip ~= AmbienceSound then
    audioSource:Stop()
    currentClip = AmbienceSound
    if currentClip ~= nil then
      audioSource.clip = currentClip
    end
  end
  audioSource.volume = math.max(0, math.min(1, AmbienceVolume))
  local distance = AmbienceMaxDistance
  if currentClip == nil or audioSource.volume == 0 or distance <= 0 then
    audioSource:Stop()
    return false
  end
  audioSource.minDistance = math.min(2, distance * 0.2)
  audioSource.maxDistance = distance
  return true
end

function Start()
  audioSource = self.gameObject:AddComponent(typeof(CS.UnityEngine.AudioSource))
  audioSource.playOnAwake = false
  audioSource.loop = true
  audioSource.spatialBlend = 1
  audioSource.rolloffMode = AudioRolloffMode.Linear
  if applySoundSettings() then
    audioSource:Play()
  end
end

function Update()
  if audioSource == nil then
    return
  end
  local canPlay = applySoundSettings()
  if canPlay and not audioSource.isPlaying then
    audioSource:Play()
  elseif not canPlay and audioSource.isPlaying then
    audioSource:Stop()
  end
end

function OnDisable()
  if audioSource ~= nil then
    audioSource:Stop()
  end
end

function OnDestroy()
  if audioSource ~= nil then
    audioSource:Stop()
    CS.UnityEngine.Object.Destroy(audioSource)
    audioSource = nil
  end
end

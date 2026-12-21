---@id 1e781da1-0b87-4837-81bd-3dd1534a52cc
---@referenceName entrance-door.lua
---@displayName 报社大门固定封闭
-- 使用正式闭合门扇模型，不再生成临时挡板或提供开门交互。
function Start() self:DisableInteraction() end
function OnActorTriggerEnter() end
function OnActorTriggerExit() end
function OnFocus() end
function OnLostFocus() end
function OnInteractorButtonClick() end

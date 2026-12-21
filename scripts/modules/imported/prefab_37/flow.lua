---@id 4205d645-1243-408f-a609-0bb2c9d44e07
---@sourceScriptId 7f94a733-425a-4a30-8d87-e01bcd8f77fd
---@referenceName flow.lua
---@displayName 船屋收尾演出
-- 船屋收尾演出：走近吊床 → 自动掀开帆布 → 三人登场 → 点击推进对白 → 撕信转暖 → 号外结算

---@start
---@var TriggerHint:string="走近吊床"
---@name 初始目标提示
---@desc 玩家进入场景时左上角显示的目标文本
---@var CurtainDuration:number=0.6
---@name 掀帘时长
---@desc 帆布帘滑开到一侧所用的秒数
---@var DoorCreakSound:UnityEngine.AudioClip=nil
---@name 门轴音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var DoorCreakVolume:number=0.8
---@name 门轴音量
---@desc 0–1，0 表示静音
---@var DoorCreakMaxDistance:number=14
---@name 门轴最大作用范围
---@desc 距声源的可听半径，单位米
---@var SobbingSound:UnityEngine.AudioClip=nil
---@name 抽泣音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var SobbingVolume:number=0.7
---@name 抽泣音量
---@desc 0–1，0 表示静音
---@var SobbingMaxDistance:number=8
---@name 抽泣最大作用范围
---@desc 距声源的可听半径，单位米
---@var FootstepSound:UnityEngine.AudioClip=nil
---@name 脚步音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var FootstepVolume:number=0.75
---@name 脚步音量
---@desc 0–1，0 表示静音
---@var FootstepMaxDistance:number=14
---@name 脚步最大作用范围
---@desc 距声源的可听半径，单位米
---@var PaperTearSound:UnityEngine.AudioClip=nil
---@name 撕纸音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var PaperTearVolume:number=0.9
---@name 撕纸音量
---@desc 0–1，0 表示静音
---@var PaperTearMaxDistance:number=10
---@name 撕纸最大作用范围
---@desc 距声源的可听半径，单位米
---@var BellSound:UnityEngine.AudioClip=nil
---@name 钟声音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var BellVolume:number=0.85
---@name 钟声音量
---@desc 0–1，0 表示静音
---@var BellMaxDistance:number=18
---@name 钟声最大作用范围
---@desc 距声源的可听半径，单位米
---@end

local RuntimeScope = require("official.core.runtime_scope")
local Logger = require("official.core.logger")

local Vector3 = CS.UnityEngine.Vector3
local Quaternion = CS.UnityEngine.Quaternion
local Color = CS.UnityEngine.Color
local Time = CS.UnityEngine.Time
local AudioRolloffMode = CS.UnityEngine.AudioRolloffMode
local LightType = typeof(CS.UnityEngine.Light)

local runtimeScope = RuntimeScope.from(self)
local flowLogger = Logger.create("flow")

-- 场景内参与演出的对象按 Host 作用域路径取得，避免依赖世界坐标或运行时查找顺序
local PATH_CURTAIN = "map-boathouse/Environment/Node-1/HammockCurtain"
local PATH_MEI = "Characters/Mei"
local PATH_CAPTAIN = "Characters/Captain"
local PATH_QUILL = "Characters/Quill"
local PATH_FOG_GLOW = "Light_FogGlow"

-- 站位使用预制体自身坐标（角色的父节点与 Host 均为单位变换）
local MEI_POS = Vector3(1.40, 0.58, 1.55)
local MEI_YAW = 160.0
local CAPTAIN_TO = Vector3(2.95, 0.0, 0.62)
local CAPTAIN_YAW = -59.0
local QUILL_TO = Vector3(0.95, 0.0, 0.92)
local QUILL_YAW = 36.0
local CURTAIN_OFFSET = Vector3(1.22, 0.06, 0.03)
local CURTAIN_YAW = 9.0
local CURTAIN_SCALE_X = 0.16
local CURTAIN_SCALE_Y = 0.92
local COOL_COLOR = Color(0.62, 0.78, 0.92, 1)
local WARM_COLOR = Color(1.0, 0.66, 0.32, 1)
local COOL_INTENSITY = 1.2
local WARM_INTENSITY = 2.6

-- 18 个对话节点（speaker 对应界面立绘 id，emotion 对应表情差分）
local LINES = {
  { speaker = "narrator", name = "旁白", emotion = "", narrator = true,
    text = "双开木门发出一声漫长的吱呀。河雾贴着地面涌进来，煤油灯的影子在板墙上轻轻摇晃。" },
  { speaker = "captain", name = "船长恩肖", emotion = "anxious", narrator = false,
    text = "梅！梅在——" },
  { speaker = "quill", name = "侦探奎尔", emotion = "calm", narrator = false,
    text = "等等，船长。您现在走过去，只会再吓着她一次。让调查员先去。" },
  { speaker = "narrator", name = "旁白", emotion = "", narrator = true,
    text = "你放轻脚步走到吊床前。帆布帘已经被掀到一边，里面传来压抑的、一下一下的抽泣声。" },
  { speaker = "mei", name = "梅", emotion = "tense", narrator = false,
    text = "别、别过来！你们是来抓我回去的吗……" },
  { speaker = "player", name = "调查员", emotion = "", narrator = false,
    text = "不是来抓你的。我只是在你房间里，读到了一本日记。" },
  { speaker = "mei", name = "梅", emotion = "cry", narrator = false,
    text = "……你看到那幅画了？那个校门。我听同学们说，被送去寄宿学校的孩子，就是家里不想要了。然后我又在爷爷桌上看到了那封信……我不敢问他。" },
  { speaker = "player", name = "调查员", emotion = "", narrator = false,
    text = "能告诉我，那扇校门后面，你最怕的是什么吗？" },
  { speaker = "mei", name = "梅", emotion = "cry", narrator = false,
    text = "我怕家里没有我的房间了！怕爷爷的故事只讲到船屋为止，以后没人给我讲了！信是我写的，字是我故意写歪的，我知道这样不对，可是我没有别的办法……" },
  { speaker = "narrator", name = "旁白", emotion = "", narrator = true,
    text = "门口一声沉重的呼吸。船长一直站在雾里，听完了每一个字。" },
  { speaker = "captain", name = "船长恩肖", emotion = "tear", narrator = false,
    text = "傻孩子……你怎么会这么想。" },
  { speaker = "captain", name = "船长恩肖", emotion = "tear", narrator = false,
    text = "你爹娘在印度，一年回不来一趟。我六十七了，手开始抖，夜里咳嗽能把自己咳醒。我是怕哪天我照顾不动你了，你连个能落脚的地方都没有。我去问了学校，签了信——可我没问过你。是爷爷错了。" },
  { speaker = "mei", name = "梅", emotion = "cry", narrator = false,
    text = "爷爷……？" },
  { speaker = "captain", name = "船长恩肖", emotion = "smile", narrator = false,
    text = "看着。" },
  { speaker = "narrator", name = "旁白", emotion = "", narrator = true,
    text = "他双手捏着那封入学信，缓缓撕成两半。" },
  { speaker = "captain", name = "船长恩肖", emotion = "smile", narrator = false,
    text = "学校可以不去，家不能不回。你的房间在，船屋在，爷爷的故事也在——以后每晚都讲。" },
  { speaker = "quill", name = "侦探奎尔", emotion = "approve", narrator = false,
    text = "看见了吗？侦探的工作到真相为止。真相之后怎么办，得由活人自己决定。而他们今天，选择了把话说出口。" },
  { speaker = "narrator", name = "旁白", emotion = "", narrator = true,
    text = "午夜的大本钟远远敲了十二下，这一次，钟声里没有赎金，也没有别离。" }
}

local state = "idle"
local lineIndex = 0
local advanceGuardUntil = 0
local uiApi = nil

local curtainObject = nil
local meiObject = nil
local captainObject = nil
local quillObject = nil
local fogGlowObject = nil

local curtainT = nil
local curtainStartPos = nil
local curtainStartRot = nil
local curtainStartScale = nil
local meiT = nil
local captainT = nil
local quillT = nil
local fogGlow = nil

local doorSource = nil
local sobSource = nil
local stepSource = nil
local tearSource = nil
local bellSource = nil

local delayedList = {}
local tweenList = {}

local function now()
  return Time.time
end

local function resolveObject(path)
  if runtimeScope == nil then return nil end
  local gameObject = runtimeScope:GetGameObjectByPath(path)
  return gameObject
end

local function delayed(seconds, fn)
  delayedList[#delayedList + 1] = { at = now() + seconds, fn = fn }
end

local function tween(duration, applyFn, doneFn)
  tweenList[#tweenList + 1] = { elapsed = 0, duration = math.max(0.01, duration), apply = applyFn, done = doneFn }
end

local function easeInOut(k)
  if k < 0 then k = 0 elseif k > 1 then k = 1 end
  return k * k * (3 - 2 * k)
end

local function callUi(fnName, ...)
  if uiApi == nil then return end
  local fn = uiApi[fnName]
  if type(fn) ~= "function" then return end
  pcall(fn, ...)
end

local function makeSource(loop)
  local source = self.gameObject:AddComponent(typeof(CS.UnityEngine.AudioSource))
  source.playOnAwake = false
  source.loop = loop and true or false
  source.spatialBlend = 1
  source.rolloffMode = AudioRolloffMode.Linear
  return source
end

local function applySourceRange(source, volume, maxDistance)
  if source == nil then return false end
  source.volume = math.max(0, math.min(1, volume))
  local distance = maxDistance
  if distance <= 0 or source.volume <= 0 then
    source:Stop()
    return false
  end
  source.minDistance = math.min(1, distance * 0.1)
  source.maxDistance = distance
  return true
end

local function playOneShot(source, clip, volume, maxDistance)
  if source == nil or clip == nil then return end
  if applySourceRange(source, volume, maxDistance) then
    source:PlayOneShot(clip)
  end
end

local function startLoop(source, clip, volume, maxDistance)
  if source == nil or clip == nil then return end
  if not applySourceRange(source, volume, maxDistance) then return end
  if source.clip ~= clip then
    source:Stop()
    source.clip = clip
  end
  if not source.isPlaying then
    source:Play()
  end
end

local function stopLoop(source)
  if source ~= nil and source.isPlaying then
    source:Stop()
  end
end

local function setVisible(target, visible)
  if target ~= nil then
    target:SetActive(visible and true or false)
  end
end

local function setLocalPose(targetTransform, position, yaw)
  if targetTransform == nil then return end
  targetTransform.localPosition = Vector3(position.x, position.y, position.z)
  targetTransform.localEulerAngles = Vector3(0, yaw, 0)
end

local function applyFogGlow(color, intensity)
  if fogGlow == nil then return end
  fogGlow.color = color
  fogGlow.intensity = intensity
end

local function restoreInitial()
  setVisible(meiObject, false)
  setVisible(captainObject, false)
  setVisible(quillObject, false)
  stopLoop(sobSource)
  if curtainT ~= nil and curtainStartPos ~= nil and curtainStartRot ~= nil then
    curtainT.localPosition = Vector3(curtainStartPos.x, curtainStartPos.y, curtainStartPos.z)
    curtainT.localRotation = curtainStartRot
    if curtainStartScale ~= nil then
      curtainT.localScale = Vector3(curtainStartScale.x, curtainStartScale.y, curtainStartScale.z)
    end
  end
  setLocalPose(captainT, CAPTAIN_TO, CAPTAIN_YAW)
  setLocalPose(quillT, QUILL_TO, QUILL_YAW)
  if meiT ~= nil then setLocalPose(meiT, MEI_POS, MEI_YAW) end
  applyFogGlow(COOL_COLOR, COOL_INTENSITY)
end

local function startCurtainOpen()
  if curtainT == nil then return end
  local fromPos = curtainT.localPosition
  local fromRot = curtainT.localRotation
  local fromScale = curtainT.localScale
  local toPos = Vector3(fromPos.x + CURTAIN_OFFSET.x, fromPos.y + CURTAIN_OFFSET.y, fromPos.z + CURTAIN_OFFSET.z)
  local toRot = fromRot * Quaternion.Euler(0, CURTAIN_YAW, 0)
  local toScale = Vector3(fromScale.x * CURTAIN_SCALE_X, fromScale.y * CURTAIN_SCALE_Y, fromScale.z)
  tween(CurtainDuration, function(k)
    curtainT.localPosition = Vector3(
      fromPos.x + (toPos.x - fromPos.x) * k,
      fromPos.y + (toPos.y - fromPos.y) * k,
      fromPos.z + (toPos.z - fromPos.z) * k
    )
    curtainT.localRotation = Quaternion.Slerp(fromRot, toRot, k)
    curtainT.localScale = Vector3(
      fromScale.x + (toScale.x - fromScale.x) * k,
      fromScale.y + (toScale.y - fromScale.y) * k,
      fromScale.z
    )
  end)
end

local function revealEntrance()
  setLocalPose(captainT, CAPTAIN_TO, CAPTAIN_YAW)
  setLocalPose(quillT, QUILL_TO, QUILL_YAW)
  setVisible(captainObject, true)
  setVisible(quillObject, true)
end

local function finishSequence()
  if state == "finale" or state == "done" then return end
  state = "finale"
  stopLoop(sobSource)
  callUi("HideDialogue")
  playOneShot(bellSource, BellSound, BellVolume, BellMaxDistance)
  callUi("FadeToBlack", 1.2)
  delayed(2.0, function()
    if state ~= "finale" then return end
    state = "done"
    callUi("FadeFromBlack", 0.8)
  end)
end

local function startWarmShift()
  tween(1.2, function(k)
    local r = COOL_COLOR.r + (WARM_COLOR.r - COOL_COLOR.r) * k
    local g = COOL_COLOR.g + (WARM_COLOR.g - COOL_COLOR.g) * k
    local b = COOL_COLOR.b + (WARM_COLOR.b - COOL_COLOR.b) * k
    local intensity = COOL_INTENSITY + (WARM_INTENSITY - COOL_INTENSITY) * k
    applyFogGlow(Color(r, g, b, 1), intensity)
  end)
end

local function showNextLine()
  lineIndex = lineIndex + 1
  local line = LINES[lineIndex]
  if line == nil then
    finishSequence()
    return
  end

  local guard = 0.25
  if lineIndex == 11 then
    stopLoop(sobSource)
  elseif lineIndex == 15 then
    guard = 1.0
    callUi("FadeToBlack", 0.3)
    delayed(0.35, function()
      playOneShot(tearSource, PaperTearSound, PaperTearVolume, PaperTearMaxDistance)
    end)
    delayed(0.55, function()
      callUi("FadeFromBlack", 0.6)
    end)
  elseif lineIndex == 16 then
    startWarmShift()
  end

  callUi("ShowLine", line.speaker, line.name, line.text, line.emotion, line.narrator == true)
  advanceGuardUntil = now() + guard
end

local function beginSequence()
  if state ~= "idle" then return end
  state = "reveal"
  lineIndex = 0
  callUi("HideObjective")
  playOneShot(doorSource, DoorCreakSound, DoorCreakVolume, DoorCreakMaxDistance)
  startCurtainOpen()

  delayed(0.35, function()
    if state ~= "reveal" then return end
    setVisible(meiObject, true)
    startLoop(sobSource, SobbingSound, SobbingVolume, SobbingMaxDistance)
  end)

  delayed(0.45, function()
    if state ~= "reveal" then return end
    revealEntrance()
  end)

  delayed(1.15, function()
    if state ~= "reveal" then return end
    state = "dialogue"
    showNextLine()
  end)
end

-- 触发区脚本调用：本地玩家进入吊床范围
function BeginReveal()
  if state ~= "idle" then return false end
  local caseState = rawget(_G, "AwcCase")
  if type(caseState) ~= "table" or caseState.reasoningComplete ~= true then
    callUi("SetObjective", "先集齐宅邸六件证物，并返回事务所完成推理")
    return false
  end
  beginSequence()
  return true
end

-- 界面调用：推进一条对白
function RequestNext()
  if state ~= "dialogue" then return end
  if now() < advanceGuardUntil then return end
  if lineIndex >= 18 then
    -- 第 18 条已显示，玩家再次点击表示读完；停留 1.0s 后进入收尾黑场。
    state = "finaleWait"
    advanceGuardUntil = now() + 1.0
    delayed(1.0, function()
      if state == "finaleWait" then
        finishSequence()
      end
    end)
    return
  end
  showNextLine()
end

-- 界面调用：登记界面接口表
function RegisterUi(api)
  if api == nil then return end
  uiApi = api
  if state == "idle" then
    local caseState = rawget(_G, "AwcCase")
    callUi("SetObjective", caseState and caseState.objective or "查看事务所桌上的勒索信")
  end
end

function Start()
  doorSource = makeSource(false)
  sobSource = makeSource(true)
  stepSource = makeSource(false)
  tearSource = makeSource(false)
  bellSource = makeSource(false)

  curtainObject = resolveObject(PATH_CURTAIN)
  meiObject = resolveObject(PATH_MEI)
  captainObject = resolveObject(PATH_CAPTAIN)
  quillObject = resolveObject(PATH_QUILL)
  fogGlowObject = resolveObject(PATH_FOG_GLOW)

  if runtimeScope == nil then
    flowLogger:warnOnce("scope-missing", "船屋收尾演出：未取得 RuntimeScope，场景对象不可用")
  end
  if curtainObject == nil then
    flowLogger:warnOnce("curtain-missing", "船屋收尾演出：未找到帆布帘节点 " .. PATH_CURTAIN)
  end
  if meiObject == nil then
    flowLogger:warnOnce("mei-missing", "船屋收尾演出：未找到梅 " .. PATH_MEI)
  end
  if captainObject == nil then
    flowLogger:warnOnce("captain-missing", "船屋收尾演出：未找到船长 " .. PATH_CAPTAIN)
  end
  if quillObject == nil then
    flowLogger:warnOnce("quill-missing", "船屋收尾演出：未找到奎尔 " .. PATH_QUILL)
  end
  if fogGlowObject == nil then
    flowLogger:warnOnce("fog-glow-missing", "船屋收尾演出：未找到雾灯光晕 " .. PATH_FOG_GLOW)
  end

  if curtainObject ~= nil then
    curtainT = curtainObject.transform
    curtainStartPos = curtainT.localPosition
    curtainStartRot = curtainT.localRotation
    curtainStartScale = curtainT.localScale
  end
  if meiObject ~= nil then meiT = meiObject.transform end
  if captainObject ~= nil then captainT = captainObject.transform end
  if quillObject ~= nil then quillT = quillObject.transform end
  if fogGlowObject ~= nil then
    fogGlow = fogGlowObject:GetComponent(LightType)
  end

  restoreInitial()
  state = "idle"
end

local lastCaseObjective = nil

function Update()
  if state == "idle" then
    local caseState = rawget(_G, "AwcCase")
    if caseState ~= nil then
      local objective = caseState.objective
      if objective == nil then
        if caseState.ransomViewed == true then
          objective = "前往恩肖船长家寻找证据（" .. tostring(caseState.clue_count or 0) .. " / 6）"
        else
          objective = "查看事务所桌上的勒索信"
        end
      end
      if objective ~= lastCaseObjective then
        lastCaseObjective = objective
        callUi("SetObjective", objective)
      end
    end
  end
  local current = now()
  local index = 1
  while index <= #delayedList do
    local task = delayedList[index]
    if current >= task.at then
      table.remove(delayedList, index)
      pcall(task.fn)
    else
      index = index + 1
    end
  end

  index = 1
  while index <= #tweenList do
    local task = tweenList[index]
    task.elapsed = task.elapsed + Time.deltaTime
    local raw = task.elapsed / task.duration
    if raw > 1 then raw = 1 end
    pcall(task.apply, easeInOut(raw))
    if raw >= 1 then
      table.remove(tweenList, index)
      if task.done ~= nil then pcall(task.done) end
    else
      index = index + 1
    end
  end
end

function OnDisable()
  stopLoop(sobSource)
end

function OnDestroy()
  if doorSource ~= nil then CS.UnityEngine.Object.Destroy(doorSource) end
  if sobSource ~= nil then CS.UnityEngine.Object.Destroy(sobSource) end
  if stepSource ~= nil then CS.UnityEngine.Object.Destroy(stepSource) end
  if tearSource ~= nil then CS.UnityEngine.Object.Destroy(tearSource) end
  if bellSource ~= nil then CS.UnityEngine.Object.Destroy(bellSource) end
  doorSource = nil
  sobSource = nil
  stepSource = nil
  tearSource = nil
  bellSource = nil
end

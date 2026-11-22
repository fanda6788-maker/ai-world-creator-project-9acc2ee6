---@id ac0cb979-a683-427e-b4f5-3ead9a792f7c
---@referenceName story-host.lua
-- 船屋门口对质剧情状态机：维护本地玩家的证据门控与对质进度，向对话框提供逐句内容与分支结果
---@displayName 对质剧情协调
---@start
---@end

local Logger = require("official.core.logger")
local logger = Logger.create("story-host")

-- 对话框脚本注册的接口表；剧情推进时由这里把最新一屏推给它。
local uiInterface = nil
-- 对话框脚本尚未注册时暂存的一屏，注册后补发。
local pendingView = nil

-- 演示片段按本地玩家各自推进，不跨端共享进度。
local state = {
    actorId = nil,
    evidenceReady = false,
    nodeId = nil,
}

local CLOSE_VIEW = { visible = false, mode = "close" }

-- 剧情节点：speaker 说话人，text 台词，mode（advance / choice / end），choices 选项文案，next 下一节点或选项分支
local NODES = {
    -- 门控：撕痕比对未完成时被奎尔拦下
    gate = {
        speaker = "奎尔",
        text = "先去手册里把信纸和练习册对上，再谈结论。",
        mode = "choice",
        choices = { "去比对信纸与练习册", "先算了" },
        next = { "compare_1", "close" },
    },
    compare_1 = {
        speaker = "旁白",
        text = "你把那封信纸摊在桌上，旁边是梅的练习册。撕口对着撕口。",
        next = "compare_2",
    },
    compare_2 = {
        speaker = "旁白",
        text = "纤维的断口严丝合缝。这封信，是从这本练习册上撕下来的。",
        next = "compare_3",
    },
    compare_3 = {
        speaker = "奎尔",
        text = "对上了。写信的人就在这座宅子里。去吧。",
        next = "close",
        unlock = true,
    },

    -- 第一段：出示撕痕吻合的证据
    q1_1 = { speaker = "你", text = "船长。这张信纸，是从梅的练习册上撕下来的。撕痕吻合。", next = "q1_2" },
    q1_2 = { speaker = "船长恩肖", text = "外乡绑匪。那帮人进过宅子，纸是从他们手里流出来的。", next = "q1_3" },
    q1_3 = { speaker = "船长恩肖", text = "别拿一张破纸来定我的罪。", next = "q2_1" },

    -- 第二段：补上脚尖朝内的脚印证据，叙事崩塌
    q2_1 = { speaker = "你", text = "还有这个。泥地上留着半枚脚印，脚尖朝内。", next = "q2_2" },
    q2_2 = { speaker = "你", text = "常年在船板上走的人，落步都是这样。外乡人不会。", next = "q2_3" },
    q2_3 = { speaker = "旁白", text = "船长盯着那半枚脚印。很久，他没有说话。", next = "q2_4" },
    q2_4 = { speaker = "船长恩肖", text = "……外乡人作案。就是这个说法。", next = "q2_5" },
    q2_5 = { speaker = "旁白", text = "这个说法塌下去一角。剩下的，只有沉默。", next = "q3_1" },

    -- 第三段：承认偷偷申请寄宿学校
    q3_1 = { speaker = "船长恩肖", text = "梅的父母在印度。信是他们捎回来的，说孩子到了该管教的年纪。", next = "q3_2" },
    q3_2 = { speaker = "船长恩肖", text = "我会打缆，会掌舵。就是不会照看一个十五岁的姑娘。", next = "q3_3" },
    q3_3 = { speaker = "船长恩肖", text = "我听说寄宿学校最规矩。规矩，就不会走歪。", next = "q3_4" },
    q3_4 = { speaker = "船长恩肖", text = "申请是我偷偷填的。我一个字都没跟她说。", next = "q4_1" },

    -- 第四段：关键台词
    q4_1 = { speaker = "船长恩肖", text = "我本来想等她生日再告诉她的。", next = "q5_1" },

    -- 第五段：奎尔收束
    q5_1 = { speaker = "奎尔", text = "回事务所，上推理板。", next = "act4_1" },

    -- 第四幕：船屋门口，船长是选项的承受者
    act4_1 = {
        speaker = "旁白",
        text = "夜里，船屋门口。梅站在你面前，那封入学信攥在她手里。船长站在她身后，灯下的影子比白天矮了一截。",
        next = "act4_2",
    },
    act4_2 = {
        speaker = "梅",
        text = "你们是不是都知道了？",
        mode = "choice",
        choices = { "先蹲下来听她说", "说破真相" },
        next = { "endS_1", "endA_1" },
    },

    -- S 结局：玩家示意船长别出声
    endS_1 = { speaker = "旁白", text = "你把手指竖在唇边，朝船长轻轻摇头。他张了张嘴，又闭上了。", next = "endS_2" },
    endS_2 = { speaker = "梅", text = "爷爷。你是不是……不想要我了。", next = "endS_3" },
    endS_3 = { speaker = "船长恩肖", text = "……我是不想要我自己。", next = "endS_4" },
    endS_4 = { speaker = "旁白", text = "他把信从梅手里抽出来，撕成两半，扔进脚边的潮水里。", next = "endS_5" },
    endS_5 = { speaker = "船长恩肖", text = "生日那天，我哪儿也不送你去。", next = "endS_6" },
    endS_6 = { speaker = "旁白", text = "祖孙俩抱在一起。你退开半步，把门廊留给他们。", next = "endS_result" },
    endS_result = {
        speaker = "结局",
        text = "S 结局 · 撕掉的信\n船长选择了留住她，这封信最后没有寄出。",
        mode = "end",
        next = "close",
    },

    -- A 结局：玩家说破真相
    endA_1 = {
        speaker = "你",
        text = "梅。你爷爷偷偷替你申请了寄宿学校。他知道你父母在印度，他怕自己照看不好你。",
        next = "endA_2",
    },
    endA_2 = { speaker = "船长恩肖", text = "住口！这是我家的事，轮不到一个外乡人插手！", next = "endA_3" },
    endA_3 = { speaker = "旁白", text = "他把梅拽到身后。声音在抖。", next = "endA_4" },
    endA_4 = { speaker = "梅", text = "那你为什么偷偷写信不要我？", next = "endA_5" },
    endA_5 = { speaker = "旁白", text = "船长张了张嘴，什么也没说出来。", next = "endA_result" },
    endA_result = {
        speaker = "结局",
        text = "A 结局 · 说不出口的话\n真相说破了，可谁也没有被说服。",
        mode = "end",
        next = "close",
    },
}

local function deliver(view)
    if uiInterface ~= nil and type(uiInterface.ApplyView) == "function" then
        uiInterface.ApplyView(view)
        return
    end
    pendingView = view
    logger:warnOnce("ui-unregistered", "dialogue ui is not registered, view queued")
end

local function buildView(nodeId)
    local node = NODES[nodeId]
    if node == nil then
        return CLOSE_VIEW
    end
    if node.unlock == true then
        state.evidenceReady = true
    end
    return {
        visible = true,
        speaker = node.speaker,
        text = node.text,
        mode = node.mode or "advance",
        choices = node.choices,
    }
end

local function goTo(nodeId)
    state.nodeId = nodeId
    local view = buildView(nodeId)
    if view.visible ~= true then
        state.nodeId = nil
        state.actorId = nil
        deliver(CLOSE_VIEW)
        return CLOSE_VIEW
    end
    deliver(view)
    return view
end

-- 对话框脚本在本 Scope 内查询 Host 后调用，把回调接口表交过来。
function SetUi(interface)
    uiInterface = interface
    if pendingView ~= nil then
        local queued = pendingView
        pendingView = nil
        if type(interface.ApplyView) == "function" then
            interface.ApplyView(queued)
        end
    end
    return true
end

function IsReady()
    return true
end

-- 玩家点击「与船长对质」时进入剧情；证据未比对时先走门控。
function RequestConfront(actorId)
    state.actorId = actorId
    if state.evidenceReady ~= true then
        return goTo("gate")
    end
    return goTo("q1_1")
end

-- 点击继续：普通台词推进一步，结局屏收起对话框。
function Continue()
    local node = NODES[state.nodeId]
    if node == nil then
        return goTo("close")
    end
    if node.mode == "choice" then
        return buildView(state.nodeId)
    end
    return goTo(node.next or "close")
end

-- 选择分支：index 为 1 或 2，只接受处于选项状态的节点。
function Choose(index)
    local node = NODES[state.nodeId]
    if node == nil or node.mode ~= "choice" or type(node.next) ~= "table" then
        return goTo("close")
    end
    local nextId = node.next[index]
    if nextId == nil then
        return buildView(state.nodeId)
    end
    return goTo(nextId)
end

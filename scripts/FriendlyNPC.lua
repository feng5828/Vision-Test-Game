-- ============================================================================
-- FriendlyNPC.lua - 友善几何守护者（重构版）
-- 设计：米黄色哑光陶瓷球体 + 凸出蓝眼睛 + 黑嘴 + 弹簧天线星星 + 彩色丝带
-- 机制：
--   1. 自然出场：从左/右前方斜向漂移到玩家面前 → 点头3次 → 转身带领
--   2. 驱逐出场：在超自然现象发生时 10% 概率介入，case-by-case驱逐
-- ============================================================================

local FriendlyNPC = {}

-- ============================================================================
-- 配置
-- ============================================================================
local CFG = {
    -- 出场
    INTERVENTION_CHANCE = 0.10,    -- 超自然现象触发时，NPC介入的概率
    APPROACH_DURATION = 4.0,       -- 从出现到抵达玩家面前的飘行时间
    APPROACH_DIST_Z = 18.0,        -- 从玩家前方多远开始接近
    APPROACH_OFFSET_X = 12.0,      -- 左/右侧偏移
    ARRIVE_DIST_Z = 4.0,           -- 最终停在玩家前方多远
    ARRIVE_Y = 1.8,                -- 到达后漂浮高度
    NOD_COUNT = 3,                 -- 点头次数
    NOD_DURATION = 0.4,            -- 每次点头时间
    NOD_ANGLE = 20.0,              -- 点头角度
    NOD_PAUSE = 0.25,              -- 点头间隔
    TURN_DURATION = 0.8,           -- 转身时间
    LEAD_DISTANCE = 35.0,          -- 带领玩家走的距离
    LEAD_SPEED_FACTOR = 1.1,       -- 带领速度相对玩家速度的倍率
    LEAD_Y = 1.8,                  -- 带领时漂浮高度
    LEAD_Z_AHEAD = 5.0,            -- 保持在玩家前方多远
    EXIT_DURATION = 2.5,           -- 退场渐隐时间
    EXIT_RISE_SPEED = 3.0,         -- 退场上升速度

    -- 驱逐-红龙
    DRAGON_NPC_OFFSET_Z = -8.0,    -- NPC出现在红龙后方多远
    DRAGON_FLEE_SPEED_MULT = 2.5,  -- 红龙逃窜速度倍率
    DRAGON_CHASE_DURATION = 4.0,   -- 追逐持续时间

    -- 驱逐-金属球
    SPHERE_SPIRAL_DURATION = 3.0,  -- 螺旋降落时间
    SPHERE_SPIRAL_RADIUS = 8.0,    -- 螺旋初始半径
    SPHERE_SPIRAL_ROTATIONS = 2.5, -- 螺旋圈数
    SPHERE_FLEE_DURATION = 1.5,    -- 灰球逃入地下时间

    -- 外观（保持不变）
    BODY_RADIUS = 0.5,
    BODY_COLOR = Color(0.92, 0.88, 0.78, 1.0),
    BODY_METALLIC = 0.0,
    BODY_ROUGHNESS = 0.7,
    EYE_RADIUS = 0.12,
    EYE_COLOR = Color(0.15, 0.3, 0.85, 1.0),
    EYE_OFFSET_X = 0.18,
    EYE_OFFSET_Y = 0.08,
    EYE_OFFSET_Z = -0.38,
    MOUTH_RADIUS_X = 0.12,
    MOUTH_RADIUS_Y = 0.08,
    MOUTH_COLOR = Color(0.08, 0.05, 0.05, 1.0),
    MOUTH_OFFSET_Y = -0.12,
    MOUTH_OFFSET_Z = -0.42,
    ANTENNA_SEGMENTS = 20,
    ANTENNA_RING_RADIUS = 0.03,
    ANTENNA_HEIGHT = 0.6,
    ANTENNA_SPIRAL_RADIUS = 0.12,   -- 螺旋圈半径（更大更明显）
    ANTENNA_COLOR = Color(0.7, 0.7, 0.7, 1.0),
    STAR_RADIUS = 0.1,
    STAR_COLOR = Color(0.95, 0.85, 0.2, 1.0),
    RIBBON_COUNT = 5,
    RIBBON_LENGTH = 1.2,
    RIBBON_WIDTH = 0.04,
    RIBBON_COLORS = {
        Color(0.9, 0.2, 0.15, 1.0),
        Color(0.2, 0.5, 0.9, 1.0),
        Color(0.95, 0.85, 0.1, 1.0),
        Color(0.2, 0.8, 0.3, 1.0),
        Color(0.7, 0.3, 0.9, 1.0),
    },
    BOB_SPEED = 1.2,
    BOB_AMP = 0.15,
    ROTATE_SPEED = 15.0,
    RIBBON_WAVE_SPEED = 2.5,

    -- 曲线漂移
    DRIFT_FREQ = 1.5,              -- 漂移频率
    DRIFT_AMP_X = 1.5,            -- X方向漂移幅度
    DRIFT_AMP_Y = 0.4,            -- Y方向漂移幅度
}

-- ============================================================================
-- 创建 3D 模型
-- ============================================================================
local function CreateModel(G)
    local root = G.scene_:CreateChild("FriendlyNPC")

    -- 主体（Sphere）
    local bodyNode = root:CreateChild("Body")
    local bodyScale = CFG.BODY_RADIUS * 2
    bodyNode.scale = Vector3(bodyScale, bodyScale, bodyScale)
    local bodyModel = bodyNode:CreateComponent("StaticModel")
    bodyModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
    local bodyMat = G.CreatePBRMaterial(CFG.BODY_COLOR, CFG.BODY_METALLIC, CFG.BODY_ROUGHNESS)
    bodyModel:SetMaterial(bodyMat)
    bodyModel.castShadows = true

    -- 眼睛（作为 root 的子节点，用绝对偏移，不受 body scale 影响）
    local eyeMat = G.CreatePBRMaterial(CFG.EYE_COLOR, 0.0, 0.3)
    for i = 1, 2 do
        local eyeNode = root:CreateChild("Eye" .. i)
        local xSign = (i == 1) and -1 or 1
        eyeNode.position = Vector3(
            xSign * CFG.EYE_OFFSET_X,
            CFG.EYE_OFFSET_Y,
            CFG.EYE_OFFSET_Z
        )
        local eyeD = CFG.EYE_RADIUS * 2
        eyeNode.scale = Vector3(eyeD, eyeD, eyeD)
        local eyeModel = eyeNode:CreateComponent("StaticModel")
        eyeModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
        eyeModel:SetMaterial(eyeMat)
        eyeModel.castShadows = false
    end

    -- 嘴巴（作为 root 的子节点）
    local mouthNode = root:CreateChild("Mouth")
    mouthNode.position = Vector3(0, CFG.MOUTH_OFFSET_Y, CFG.MOUTH_OFFSET_Z)
    mouthNode.scale = Vector3(CFG.MOUTH_RADIUS_X * 2, CFG.MOUTH_RADIUS_Y * 2, 0.06)
    local mouthMat = G.CreatePBRMaterial(CFG.MOUTH_COLOR, 0.0, 0.9)
    local mouthModel = mouthNode:CreateComponent("StaticModel")
    mouthModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
    mouthModel:SetMaterial(mouthMat)
    mouthModel.castShadows = false

    -- 弹簧天线（CustomGeometry 螺旋管状体）
    local antennaNode = root:CreateChild("AntennaSpring")
    antennaNode.position = Vector3(0, CFG.BODY_RADIUS, 0)
    local geom = antennaNode:CreateComponent("CustomGeometry")
    geom:BeginGeometry(0, TRIANGLE_LIST)

    local helixR = CFG.ANTENNA_SPIRAL_RADIUS    -- 螺旋半径
    local helixH = CFG.ANTENNA_HEIGHT           -- 螺旋总高度
    local helixTurns = 3.0                      -- 圈数
    local tubeR = CFG.ANTENNA_RING_RADIUS       -- 管壁截面半径
    local pathSteps = 60                        -- 路径细分数（越多越光滑）
    local tubeSegments = 6                      -- 截面圆的顶点数

    -- 预计算路径点和 Frenet 框架
    local pathPoints = {}
    local pathTangents = {}
    local pathNormals = {}
    local pathBinormals = {}

    for i = 0, pathSteps do
        local t = i / pathSteps
        local angle = t * helixTurns * math.pi * 2
        local px = math.sin(angle) * helixR
        local py = t * helixH
        local pz = math.cos(angle) * helixR
        pathPoints[i] = Vector3(px, py, pz)

        -- 切线（解析导数）
        local dAngle = helixTurns * math.pi * 2
        local tx = math.cos(angle) * helixR * dAngle / pathSteps
        local ty = helixH / pathSteps
        local tz = -math.sin(angle) * helixR * dAngle / pathSteps
        local tangent = Vector3(tx, ty, tz):Normalized()
        pathTangents[i] = tangent

        -- 简化的法线：径向方向（从轴心指向螺旋线上的点，投影到XZ平面）
        local radial = Vector3(px, 0, pz):Normalized()
        -- binormal = tangent × normal
        local binormal = tangent:CrossProduct(radial):Normalized()
        -- 修正 normal 使其正交
        local normal = binormal:CrossProduct(tangent):Normalized()

        pathNormals[i] = normal
        pathBinormals[i] = binormal
    end

    -- 生成三角形网格
    for i = 0, pathSteps - 1 do
        for j = 0, tubeSegments - 1 do
            local jNext = (j + 1) % tubeSegments

            -- 当前环和下一环上的4个顶点
            local function getVertex(pathIdx, segIdx)
                local theta = (segIdx / tubeSegments) * math.pi * 2
                local center = pathPoints[pathIdx]
                local n = pathNormals[pathIdx]
                local b = pathBinormals[pathIdx]
                local offset = n * (math.cos(theta) * tubeR) + b * (math.sin(theta) * tubeR)
                local pos = center + offset
                local norm = offset:Normalized()
                return pos, norm
            end

            local p00, n00 = getVertex(i, j)
            local p01, n01 = getVertex(i, jNext)
            local p10, n10 = getVertex(i + 1, j)
            local p11, n11 = getVertex(i + 1, jNext)

            -- 三角形 1: p00, p10, p01
            geom:DefineVertex(p00)
            geom:DefineNormal(n00)
            geom:DefineTexCoord(Vector2(0, 0))

            geom:DefineVertex(p10)
            geom:DefineNormal(n10)
            geom:DefineTexCoord(Vector2(1, 0))

            geom:DefineVertex(p01)
            geom:DefineNormal(n01)
            geom:DefineTexCoord(Vector2(0, 1))

            -- 三角形 2: p01, p10, p11
            geom:DefineVertex(p01)
            geom:DefineNormal(n01)
            geom:DefineTexCoord(Vector2(0, 1))

            geom:DefineVertex(p10)
            geom:DefineNormal(n10)
            geom:DefineTexCoord(Vector2(1, 0))

            geom:DefineVertex(p11)
            geom:DefineNormal(n11)
            geom:DefineTexCoord(Vector2(1, 1))
        end
    end

    geom:Commit()
    local antennaMat = G.CreatePBRMaterial(CFG.ANTENNA_COLOR, 0.3, 0.4)
    geom:SetMaterial(antennaMat)
    geom.castShadows = false

    -- 星星顶端（正面朝向玩家的星形：2个交叉板在XY平面，不转Y轴）
    local starNode = root:CreateChild("Star")
    starNode.position = Vector3(0, CFG.BODY_RADIUS + CFG.ANTENNA_HEIGHT + 0.1, 0)
    local starMat = G.CreatePBRMaterial(CFG.STAR_COLOR, 0.0, 0.3)
    -- 用2个交叉薄板组成星形（在面向玩家的平面上交叉）
    for si = 1, 2 do
        local slabNode = starNode:CreateChild("StarSlab" .. si)
        -- 绕Z轴旋转使得在正面(XY平面)交叉成星形
        slabNode.rotation = Quaternion((si - 1) * 45, Vector3.FORWARD)
        slabNode.scale = Vector3(CFG.STAR_RADIUS * 2, CFG.STAR_RADIUS * 0.6, CFG.STAR_RADIUS * 0.15)
        local slabModel = slabNode:CreateComponent("StaticModel")
        slabModel:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
        slabModel:SetMaterial(starMat)
        slabModel.castShadows = false
    end

    -- 彩色丝带
    local ribbonNodes = {}
    for i = 1, CFG.RIBBON_COUNT do
        local ribbonNode = root:CreateChild("Ribbon" .. i)
        local colorIdx = ((i - 1) % #CFG.RIBBON_COLORS) + 1
        local rMat = G.CreatePBRMaterial(CFG.RIBBON_COLORS[colorIdx], 0.0, 0.6)
        local ribbonAngle = (i / CFG.RIBBON_COUNT) * math.pi * 2
        local rx = math.sin(ribbonAngle) * 0.15
        local rz = math.cos(ribbonAngle) * 0.15
        ribbonNode.position = Vector3(rx, -CFG.BODY_RADIUS, rz)
        ribbonNode.scale = Vector3(CFG.RIBBON_WIDTH, CFG.RIBBON_LENGTH, CFG.RIBBON_WIDTH * 0.5)
        local ribbonModel = ribbonNode:CreateComponent("StaticModel")
        ribbonModel:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
        ribbonModel:SetMaterial(rMat)
        ribbonModel.castShadows = false
        ribbonNodes[i] = ribbonNode
    end

    return root, ribbonNodes
end

-- ============================================================================
-- smoothstep
-- ============================================================================
local function smoothstep(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

-- ============================================================================
-- 自然出场：从侧前方曲线漂移到玩家面前
-- ============================================================================
function FriendlyNPC.Spawn(G)
    if G.fnpcRoot_ ~= nil then return end

    local root, ribbons = CreateModel(G)

    -- 选择左或右前方
    local side = (math.random() > 0.5) and 1 or -1
    local startX = side * CFG.APPROACH_OFFSET_X
    local startZ = G.playerZ_ + CFG.APPROACH_DIST_Z
    local startY = CFG.ARRIVE_Y + 1.0  -- 从稍高处飘来

    root.position = Vector3(startX, startY, startZ)
    -- 面向玩家
    root.rotation = Quaternion(180, Vector3.UP)

    G.fnpcRoot_ = root
    G.fnpcRibbons_ = ribbons
    G.fnpcState_ = "approaching"
    G.fnpcTimer_ = 0.0
    G.fnpcTime_ = 0.0
    G.fnpcSide_ = side
    G.fnpcStartPos_ = Vector3(startX, startY, startZ)
    G.fnpcTargetPos_ = Vector3(0, CFG.ARRIVE_Y, G.playerZ_ + CFG.ARRIVE_DIST_Z)
    G.fnpcNodCount_ = 0
    G.fnpcNodPhase_ = "none"  -- "down", "up", "pause"
    G.fnpcLeadStartZ_ = 0
    G.fnpcLeadDist_ = 0
    G.fnpcHasMetPlayer_ = true  -- 标记已相遇过（用于成就）
    G.fnpcEncounterComplete_ = false  -- 完整出场+退场后才触发成就

    -- 随机曲线漂移种子
    G.fnpcDriftSeed_ = math.random() * 100.0

    print(string.format("[FRIENDLY_NPC] Spawning from %s side at Z=%.1f",
        side > 0 and "right" or "left", startZ))
end

-- ============================================================================
-- 驱逐出场：对红龙 - 从红龙后方出现，追逐红龙逃窜
-- ============================================================================
function FriendlyNPC.SpawnDragonChase(G)
    if G.fnpcRoot_ ~= nil then return end

    local root, ribbons = CreateModel(G)

    -- NPC出现在红龙后方（红龙的来源方向再后面）
    local dragonDir = G.creatureDir_ or 1
    local npcX = -dragonDir * (math.abs(G.creatureX_ or 0) + 8.0)
    local npcZ = G.playerZ_ + 2.0
    local npcY = 2.0

    root.position = Vector3(npcX, npcY, npcZ)
    -- 面向红龙移动方向
    local yaw = (dragonDir > 0) and 90 or -90
    root.rotation = Quaternion(yaw, Vector3.UP)

    G.fnpcRoot_ = root
    G.fnpcRibbons_ = ribbons
    G.fnpcState_ = "chase_dragon"
    G.fnpcTimer_ = 0.0
    G.fnpcTime_ = 0.0
    G.fnpcDragonDir_ = dragonDir
    G.fnpcStartPos_ = Vector3(npcX, npcY, npcZ)

    -- 加速红龙逃窜
    G.creatureFleeing_ = true
    G.creatureFleeSpeedMult_ = CFG.DRAGON_FLEE_SPEED_MULT

    print("[FRIENDLY_NPC] Dragon chase initiated!")
end

-- ============================================================================
-- 驱逐出场：对金属球 - 从天空螺旋降落
-- ============================================================================
function FriendlyNPC.SpawnSphereIntervene(G)
    if G.fnpcRoot_ ~= nil then return end

    local root, ribbons = CreateModel(G)

    -- 从左上方或右上方开始
    local side = (math.random() > 0.5) and 1 or -1
    local startX = side * CFG.SPHERE_SPIRAL_RADIUS
    local startY = 15.0  -- 高空
    local targetZ = G.msCenter_ and G.msCenter_.z or (G.playerZ_ + 12.0)
    local startZ = targetZ

    root.position = Vector3(startX, startY, startZ)

    G.fnpcRoot_ = root
    G.fnpcRibbons_ = ribbons
    G.fnpcState_ = "spiral_descend"
    G.fnpcTimer_ = 0.0
    G.fnpcTime_ = 0.0
    G.fnpcSide_ = side
    G.fnpcStartPos_ = Vector3(startX, startY, startZ)
    G.fnpcSpiralTarget_ = Vector3(0, 1.5, targetZ)  -- 公路中央

    print("[FRIENDLY_NPC] Sphere intervention - spiral descend!")
end

-- ============================================================================
-- 更新
-- ============================================================================
function FriendlyNPC.Update(G, dt)
    if G.fnpcRoot_ == nil then return end

    G.fnpcTimer_ = G.fnpcTimer_ + dt
    G.fnpcTime_ = G.fnpcTime_ + dt

    local root = G.fnpcRoot_
    local state = G.fnpcState_

    -- ====== 自然出场流程 ======
    if state == "approaching" then
        FriendlyNPC.UpdateApproaching(G, dt)
    elseif state == "nodding" then
        FriendlyNPC.UpdateNodding(G, dt)
    elseif state == "turning" then
        FriendlyNPC.UpdateTurning(G, dt)
    elseif state == "leading" then
        FriendlyNPC.UpdateLeading(G, dt)
    elseif state == "exiting" then
        FriendlyNPC.UpdateExiting(G, dt)

    -- ====== 驱逐流程 ======
    elseif state == "chase_dragon" then
        FriendlyNPC.UpdateChaseDragon(G, dt)
    elseif state == "spiral_descend" then
        FriendlyNPC.UpdateSpiralDescend(G, dt)
    elseif state == "sphere_flee" then
        FriendlyNPC.UpdateSphereFlee(G, dt)
    elseif state == "chase_exit" then
        FriendlyNPC.UpdateChaseExit(G, dt)
    end

    -- 星星始终面向玩家
    local starNode = root:GetChild("Star", false)
    if starNode then
        local starWorldPos = starNode.worldPosition
        local toPlayer = Vector3(0, starWorldPos.y, G.playerZ_) - starWorldPos
        if toPlayer:Length() > 0.01 then
            local yaw = math.deg(math.atan(toPlayer.x, toPlayer.z))
            -- 星星的本地旋转使其正面朝向玩家
            starNode.rotation = Quaternion(yaw - root.worldRotation:YawAngle(), Vector3.UP)
        end
    end

    -- 丝带摆动（所有状态通用）
    if G.fnpcRibbons_ then
        for i, ribbon in ipairs(G.fnpcRibbons_) do
            local phase = G.fnpcTime_ * CFG.RIBBON_WAVE_SPEED + i * 1.3
            local swingX = math.sin(phase) * 12.0
            local swingZ = math.cos(phase * 0.7) * 8.0
            ribbon.rotation = Quaternion(swingX, Vector3.FORWARD) * Quaternion(swingZ, Vector3.RIGHT)
        end
    end
end

-- ============================================================================
-- 自然出场：曲线漂移接近
-- ============================================================================
function FriendlyNPC.UpdateApproaching(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / CFG.APPROACH_DURATION, 1.0)
    local eased = smoothstep(progress)

    -- 更新目标位置（玩家在移动）
    G.fnpcTargetPos_ = Vector3(0, CFG.ARRIVE_Y, G.playerZ_ + CFG.ARRIVE_DIST_Z)

    -- 基础线性插值
    local baseX = G.fnpcStartPos_.x + (G.fnpcTargetPos_.x - G.fnpcStartPos_.x) * eased
    local baseY = G.fnpcStartPos_.y + (G.fnpcTargetPos_.y - G.fnpcStartPos_.y) * eased
    local baseZ = G.fnpcStartPos_.z + (G.fnpcTargetPos_.z - G.fnpcStartPos_.z) * eased

    -- 添加随机曲线漂移（S形+上下波动）
    local driftTime = G.fnpcTime_ * CFG.DRIFT_FREQ + G.fnpcDriftSeed_
    local driftX = math.sin(driftTime * 1.3) * CFG.DRIFT_AMP_X * (1.0 - eased)
    local driftY = math.sin(driftTime * 2.1) * CFG.DRIFT_AMP_Y * (1.0 - eased)

    root.position = Vector3(baseX + driftX, baseY + driftY, baseZ)

    -- 始终面向玩家
    local toPlayer = Vector3(0, 0, G.playerZ_) - root.position
    if toPlayer:Length() > 0.1 then
        local yaw = math.deg(math.atan(toPlayer.x, toPlayer.z))
        root.rotation = Quaternion(yaw, Vector3.UP)
    end

    if progress >= 1.0 then
        -- 到达，切换到点头状态
        G.fnpcState_ = "nodding"
        G.fnpcTimer_ = 0.0
        G.fnpcNodCount_ = 0
        G.fnpcNodPhase_ = "down"
        print("[FRIENDLY_NPC] Arrived, starting nod")
    end
end

-- ============================================================================
-- 自然出场：点头
-- ============================================================================
function FriendlyNPC.UpdateNodding(G, dt)
    local root = G.fnpcRoot_

    -- 保持面向玩家 + 上下浮动
    local bobY = CFG.ARRIVE_Y + math.sin(G.fnpcTime_ * CFG.BOB_SPEED) * CFG.BOB_AMP * 0.5
    root.position = Vector3(root.position.x, bobY, G.playerZ_ + CFG.ARRIVE_DIST_Z)

    -- 面向玩家
    root.rotation = Quaternion(180, Vector3.UP)

    -- 点头动画
    local bodyNode = root:GetChild("Body", false)
    if G.fnpcNodPhase_ == "down" then
        local t = math.min(G.fnpcTimer_ / (CFG.NOD_DURATION * 0.5), 1.0)
        local angle = smoothstep(t) * CFG.NOD_ANGLE
        if bodyNode then bodyNode.rotation = Quaternion(angle, Vector3.RIGHT) end
        if t >= 1.0 then
            G.fnpcNodPhase_ = "up"
            G.fnpcTimer_ = 0.0
        end
    elseif G.fnpcNodPhase_ == "up" then
        local t = math.min(G.fnpcTimer_ / (CFG.NOD_DURATION * 0.5), 1.0)
        local angle = CFG.NOD_ANGLE * (1.0 - smoothstep(t))
        if bodyNode then bodyNode.rotation = Quaternion(angle, Vector3.RIGHT) end
        if t >= 1.0 then
            G.fnpcNodCount_ = G.fnpcNodCount_ + 1
            if G.fnpcNodCount_ >= CFG.NOD_COUNT then
                -- 点完了，准备转身
                G.fnpcState_ = "turning"
                G.fnpcTimer_ = 0.0
                if bodyNode then bodyNode.rotation = Quaternion.IDENTITY end
                print("[FRIENDLY_NPC] Nods complete, turning around")
            else
                G.fnpcNodPhase_ = "pause"
                G.fnpcTimer_ = 0.0
            end
        end
    elseif G.fnpcNodPhase_ == "pause" then
        if bodyNode then bodyNode.rotation = Quaternion.IDENTITY end
        if G.fnpcTimer_ >= CFG.NOD_PAUSE then
            G.fnpcNodPhase_ = "down"
            G.fnpcTimer_ = 0.0
        end
    end
end

-- ============================================================================
-- 自然出场：转身（面向前方，准备带路）
-- ============================================================================
function FriendlyNPC.UpdateTurning(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / CFG.TURN_DURATION, 1.0)
    local eased = smoothstep(progress)

    -- 从面向玩家(180°) 转向面向前方(0°)
    local yaw = 180.0 * (1.0 - eased)
    root.rotation = Quaternion(yaw, Vector3.UP)

    -- 保持浮动
    local bobY = CFG.ARRIVE_Y + math.sin(G.fnpcTime_ * CFG.BOB_SPEED) * CFG.BOB_AMP
    root.position = Vector3(root.position.x, bobY, G.playerZ_ + CFG.ARRIVE_DIST_Z)

    if progress >= 1.0 then
        G.fnpcState_ = "leading"
        G.fnpcTimer_ = 0.0
        G.fnpcLeadStartZ_ = G.playerZ_
        G.fnpcLeadDist_ = 0
        print("[FRIENDLY_NPC] Leading player, suppressing hostiles")
    end
end

-- ============================================================================
-- 自然出场：带领玩家
-- ============================================================================
function FriendlyNPC.UpdateLeading(G, dt)
    local root = G.fnpcRoot_

    -- 在此期间压制所有超自然现象
    G.creatureSpawnTimer_ = math.max(G.creatureSpawnTimer_, 5.0)

    -- NPC保持在玩家前方
    local targetZ = G.playerZ_ + CFG.LEAD_Z_AHEAD
    local currentZ = root.position.z
    -- 平滑跟随
    local newZ = currentZ + (targetZ - currentZ) * math.min(dt * 3.0, 1.0)

    -- 轻微左右飘动
    local driftX = math.sin(G.fnpcTime_ * 0.8) * 0.5
    local bobY = CFG.LEAD_Y + math.sin(G.fnpcTime_ * CFG.BOB_SPEED) * CFG.BOB_AMP

    root.position = Vector3(driftX, bobY, newZ)
    root.rotation = Quaternion(0, Vector3.UP)  -- 面向前方

    -- 计算带领距离
    G.fnpcLeadDist_ = G.playerZ_ - G.fnpcLeadStartZ_

    if G.fnpcLeadDist_ >= CFG.LEAD_DISTANCE then
        G.fnpcState_ = "exiting"
        G.fnpcTimer_ = 0.0
        print("[FRIENDLY_NPC] Lead complete, exiting")
    end
end

-- ============================================================================
-- 退场（上升缩小消失）
-- ============================================================================
function FriendlyNPC.UpdateExiting(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / CFG.EXIT_DURATION, 1.0)

    -- 上升
    local riseY = root.position.y + CFG.EXIT_RISE_SPEED * dt
    root.position = Vector3(root.position.x, riseY, root.position.z)

    -- 缩小
    local scale = 1.0 - progress * 0.7
    root.scale = Vector3(scale, scale, scale)

    if progress >= 1.0 then
        -- 完成退场
        G.fnpcEncounterComplete_ = true
        FriendlyNPC.Destroy(G)
        G.creatureSpawnTimer_ = 8.0 + math.random() * 12.0
        print("[FRIENDLY_NPC] Exit complete")

        -- 解锁「孤魂」成就
        if G.UnlockAchievement and not G.fnpcAchUnlocked_ then
            G.fnpcAchUnlocked_ = true
            G.UnlockAchievement("lonely_soul")
        end
    end
end

-- ============================================================================
-- 驱逐红龙：NPC追逐红龙逃窜
-- ============================================================================
function FriendlyNPC.UpdateChaseDragon(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / CFG.DRAGON_CHASE_DURATION, 1.0)

    -- NPC跟着红龙方向移动（在红龙后面追）
    local dir = G.fnpcDragonDir_
    local speed = 5.0 * CFG.DRAGON_FLEE_SPEED_MULT * 0.9  -- 稍慢于红龙
    local npcX = G.fnpcStartPos_.x + dir * speed * G.fnpcTimer_
    local bobY = 2.0 + math.sin(G.fnpcTime_ * 3.0) * 0.2

    root.position = Vector3(npcX, bobY, root.position.z)

    -- NPC面向红龙方向
    local yaw = (dir > 0) and 90 or -90
    root.rotation = Quaternion(yaw, Vector3.UP)

    if progress >= 1.0 then
        -- 两者都消失在屏幕边缘
        G.fnpcState_ = "chase_exit"
        G.fnpcTimer_ = 0.0
    end
end

-- ============================================================================
-- 驱逐金属球：螺旋降落
-- ============================================================================
function FriendlyNPC.UpdateSpiralDescend(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / CFG.SPHERE_SPIRAL_DURATION, 1.0)
    local eased = smoothstep(progress)

    local target = G.fnpcSpiralTarget_
    local startPos = G.fnpcStartPos_

    -- 螺旋半径逐渐收缩
    local radius = CFG.SPHERE_SPIRAL_RADIUS * (1.0 - eased)
    local angle = progress * CFG.SPHERE_SPIRAL_ROTATIONS * math.pi * 2
    local side = G.fnpcSide_

    -- 螺旋轨迹
    local spiralX = target.x + math.sin(angle * side) * radius
    local spiralY = startPos.y + (target.y - startPos.y) * eased
    local spiralZ = target.z + math.cos(angle) * radius * 0.3  -- Z方向稍有偏移

    root.position = Vector3(spiralX, spiralY, spiralZ)

    -- 旋转跟随移动方向
    local rotAngle = math.deg(angle * side)
    root.rotation = Quaternion(rotAngle, Vector3.UP)

    if progress >= 1.0 then
        -- 着陆，触发灰球逃入地下
        G.fnpcState_ = "sphere_flee"
        G.fnpcTimer_ = 0.0
        -- 标记金属球开始逃窜
        G.msFleeingDown_ = true
        print("[FRIENDLY_NPC] Landed! Spheres fleeing underground")
    end
end

-- ============================================================================
-- 驱逐金属球：灰球逃入地下
-- ============================================================================
function FriendlyNPC.UpdateSphereFlee(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / CFG.SPHERE_FLEE_DURATION, 1.0)

    -- NPC 在原地轻微浮动
    local bobY = 1.5 + math.sin(G.fnpcTime_ * 2.0) * 0.1
    root.position = Vector3(root.position.x, bobY, root.position.z)

    -- 灰球沉入地面（由 MetalSpheres 模块检查 G.msFleeingDown_ 来处理动画）
    -- 这里只负责计时
    if progress >= 1.0 then
        -- 清理灰球
        local MetalSpheres = require "MetalSpheres"
        MetalSpheres.Destroy(G)
        G.creatureState_ = "idle"
        G.msFleeingDown_ = nil

        -- NPC退场
        G.fnpcState_ = "chase_exit"
        G.fnpcTimer_ = 0.0
        print("[FRIENDLY_NPC] Spheres destroyed, NPC exiting")
    end
end

-- ============================================================================
-- 驱逐通用退场（追完后快速上升消失）
-- ============================================================================
function FriendlyNPC.UpdateChaseExit(G, dt)
    local root = G.fnpcRoot_
    local progress = math.min(G.fnpcTimer_ / 1.5, 1.0)

    -- 快速上升并缩小
    root.position = Vector3(root.position.x, root.position.y + 5.0 * dt, root.position.z)
    local scale = 1.0 - progress
    root.scale = Vector3(scale, scale, scale)

    if progress >= 1.0 then
        FriendlyNPC.Destroy(G)
        G.creatureSpawnTimer_ = 8.0 + math.random() * 12.0
        -- 红龙逃窜状态清理
        G.creatureFleeing_ = nil
        G.creatureFleeSpeedMult_ = nil
        print("[FRIENDLY_NPC] Chase exit complete")

        -- 也解锁成就
        if G.UnlockAchievement and not G.fnpcAchUnlocked_ then
            G.fnpcAchUnlocked_ = true
            G.UnlockAchievement("lonely_soul")
        end
    end
end

-- ============================================================================
-- 销毁
-- ============================================================================
function FriendlyNPC.Destroy(G)
    if G.fnpcRoot_ ~= nil then
        G.fnpcRoot_:Remove()
        G.fnpcRoot_ = nil
    end
    G.fnpcRibbons_ = nil
    G.fnpcState_ = nil
    G.fnpcTimer_ = 0.0
end

-- ============================================================================
-- 重置
-- ============================================================================
function FriendlyNPC.Reset(G)
    FriendlyNPC.Destroy(G)
    G.fnpcAchUnlocked_ = nil
    G.fnpcHasMetPlayer_ = nil
    G.fnpcEncounterComplete_ = nil
    G.creatureFleeing_ = nil
    G.creatureFleeSpeedMult_ = nil
    G.msFleeingDown_ = nil
end

-- ============================================================================
-- 工具
-- ============================================================================
function FriendlyNPC.IsPresent(G)
    return G.fnpcRoot_ ~= nil
end

function FriendlyNPC.GetInterventionChance()
    return CFG.INTERVENTION_CHANCE
end

return FriendlyNPC

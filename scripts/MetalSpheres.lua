-- ============================================================================
-- MetalSpheres.lua - 金属球超自然现象模块
-- 一群银色金属球从地面冒出，按3D数学函数轨道旋转，阵型渐增
-- 若玩家不后退，球群包围摄像机，渐黑死亡
-- ============================================================================

local MetalSpheres = {}

-- ============================================================================
-- 配置常量
-- ============================================================================
local CFG = {
    -- 球体属性
    SPHERE_RADIUS = 0.15,          -- 每个球的半径（米）
    SPHERE_METALLIC = 0.15,        -- 低金属感，接近陶瓷/石头质感
    SPHERE_ROUGHNESS = 0.45,       -- 半哑光，柔和反光
    SPHERE_COLOR = Color(0.75, 0.78, 0.82, 1.0),  -- 浅灰白色，偏雾面

    -- 生成
    INITIAL_COUNT = 5,             -- 初始球数
    MAX_COUNT = 40,                -- 最大球数
    SPAWN_INTERVAL = 0.8,          -- 每隔多久新增一个球（秒）
    EMERGE_DURATION = 0.6,         -- 球从地面冒出的时间（秒）
    SPAWN_DIST_Z = 18.0,           -- 球群中心距玩家的Z距离

    -- 轨道参数
    ORBIT_RADIUS_MIN = 2.0,        -- 最小轨道半径
    ORBIT_RADIUS_MAX = 5.0,        -- 最大轨道半径
    ORBIT_HEIGHT_MIN = 0.5,        -- 轨道最低高度
    ORBIT_HEIGHT_MAX = 3.5,        -- 轨道最高高度
    ORBIT_SPEED = 1.2,             -- 基础旋转速度
    FUNC_TRANSITION_TIME = 4.0,    -- 函数切换渐变时间（秒）
    FUNC_HOLD_TIME = 3.0,          -- 函数保持时间（秒）

    -- 阵型增长
    GROW_RADIUS_RATE = 0.15,       -- 半径增长速率（米/秒）
    MAX_ORBIT_RADIUS = 8.0,        -- 阵型最大半径

    -- 危险判定
    SAFE_RETREAT_DIST = 12.0,      -- 玩家后退此距离后球群消散
    DANGER_TIME = 8.0,             -- 玩家原地不动超过此时间→包围
    SURROUND_DURATION = 3.0,       -- 包围动画持续时间（球围绕摄像机转）
    SURROUND_RADIUS = 1.5,        -- 包围时球距摄像机距离
    DEATH_FADE_DURATION = 2.0,     -- 包围后渐黑死亡时间

    -- 消散
    DISSOLVE_SPEED = 4.0,          -- 消散时球飞走速度
    DISSOLVE_DURATION = 1.5,       -- 消散总时长
}

-- ============================================================================
-- 3D 数学函数库（参数化轨道）
-- ============================================================================

-- Lissajous 3D 曲线
local function lissajous3D(t, params)
    local x = params.ax * math.sin(params.a * t + params.dx)
    local y = params.ay * math.sin(params.b * t + params.dy)
    local z = params.az * math.sin(params.c * t + params.dz)
    return x, y, z
end

-- 螺旋上升/下降
local function helix3D(t, params)
    local x = params.r * math.cos(params.freq * t)
    local z = params.r * math.sin(params.freq * t)
    local y = params.amp * math.sin(params.vy * t)
    return x, y, z
end

-- 玫瑰曲线 3D（极坐标玫瑰 + 高度振荡）
local function rose3D(t, params)
    local r = params.r * math.cos(params.k * t)
    local x = r * math.cos(t)
    local z = r * math.sin(t)
    local y = params.amp * math.sin(params.vy * t + params.phase)
    return x, y, z
end

-- 环面结（torus knot）
local function torusKnot3D(t, params)
    local p, q = params.p, params.q
    local r = params.r
    local R = params.R
    local cospt = math.cos(p * t)
    local sinpt = math.sin(p * t)
    local cosqt = math.cos(q * t)
    local sinqt = math.sin(q * t)
    local x = (R + r * cosqt) * cospt
    local z = (R + r * cosqt) * sinpt
    local y = r * sinqt
    return x, y, z
end

-- 函数配置生成器
local FUNC_GENERATORS = {
    function() -- Lissajous
        return {
            func = lissajous3D,
            params = {
                ax = 1.0, ay = 0.6, az = 1.0,
                a = 2 + math.random() * 2,
                b = 3 + math.random() * 2,
                c = 1 + math.random() * 3,
                dx = math.random() * math.pi * 2,
                dy = math.random() * math.pi * 2,
                dz = math.random() * math.pi * 2,
            }
        }
    end,
    function() -- Helix
        return {
            func = helix3D,
            params = {
                r = 1.0,
                freq = 2 + math.random() * 2,
                amp = 0.5 + math.random() * 0.5,
                vy = 1.5 + math.random() * 1.5,
            }
        }
    end,
    function() -- Rose
        return {
            func = rose3D,
            params = {
                r = 1.0,
                k = math.floor(2 + math.random() * 3),
                amp = 0.4 + math.random() * 0.4,
                vy = 2.0 + math.random() * 2.0,
                phase = math.random() * math.pi * 2,
            }
        }
    end,
    function() -- Torus Knot
        return {
            func = torusKnot3D,
            params = {
                p = math.floor(2 + math.random() * 2),
                q = math.floor(3 + math.random() * 2),
                r = 0.4 + math.random() * 0.3,
                R = 0.8 + math.random() * 0.3,
            }
        }
    end,
}

-- ============================================================================
-- 状态管理
-- ============================================================================

--- 生成金属球事件
---@param G table 游戏共享状态
function MetalSpheres.Spawn(G)
    G.supernaturalCount_ = G.supernaturalCount_ + 1
    G.metalSpheresCount_ = (G.metalSpheresCount_ or 0) + 1

    -- 球群中心位置（玩家前方）
    G.msCenter_ = Vector3(0, 0, G.playerZ_ + CFG.SPAWN_DIST_Z)
    G.msState_ = "growing"        -- growing → surrounding → killing
    G.msTime_ = 0.0               -- 全局时间
    G.msSpawnTimer_ = 0.0         -- 新球生成计时
    G.msSpheres_ = {}             -- 球实例列表
    G.msOrbitRadius_ = CFG.ORBIT_RADIUS_MIN
    G.msDangerTimer_ = 0.0        -- 玩家未后退的累计时间
    G.msPlayerStartZ_ = G.playerZ_  -- 记录玩家初始Z

    -- 函数切换系统
    G.msFuncA_ = FUNC_GENERATORS[math.random(1, #FUNC_GENERATORS)]()
    G.msFuncB_ = FUNC_GENERATORS[math.random(1, #FUNC_GENERATORS)]()
    G.msFuncTimer_ = 0.0
    G.msFuncPhase_ = "hold"  -- "hold" | "transition"
    G.msFuncBlend_ = 0.0

    -- 消散相关
    G.msDissolving_ = false
    G.msDissolveTimer_ = 0.0

    -- 包围相关
    G.msSurroundTimer_ = 0.0
    G.msDeathFadeTimer_ = 0.0

    -- 创建根节点
    G.msRoot_ = G.scene_:CreateChild("MetalSpheresRoot")

    -- 设置blur（与红龙类似的前兆）
    G.creatureState_ = "metal_spheres"
    G.blurTarget_ = 0.8
    G.blurFadeSpeed_ = 0.6

    -- 创建材质（共享）
    G.msMaterial_ = G.CreatePBRMaterial(CFG.SPHERE_COLOR, CFG.SPHERE_METALLIC, CFG.SPHERE_ROUGHNESS)

    -- 生成初始球
    for i = 1, CFG.INITIAL_COUNT do
        MetalSpheres.SpawnOneSphere(G)
    end

    print(string.format("[METAL_SPHERES] Spawned at Z=%.1f, initial=%d", G.msCenter_.z, CFG.INITIAL_COUNT))

    -- 10% 概率友善NPC从天空螺旋介入驱逐金属球
    if G.InterveneSpheres_ and G.fnpcRoot_ == nil and math.random() < 0.10 then
        G.InterveneSpheres_(G)
    end
end

--- 生成单个球（从地面冒出）
---@param G table
function MetalSpheres.SpawnOneSphere(G)
    if #G.msSpheres_ >= CFG.MAX_COUNT then return end

    local node = G.msRoot_:CreateChild("Sphere_" .. (#G.msSpheres_ + 1))
    local model = node:CreateComponent("StaticModel")
    model:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
    model:SetMaterial(G.msMaterial_)

    -- 每个球有自己的轨道相位偏移和参数微调
    local sphere = {
        node = node,
        phase = math.random() * math.pi * 2,  -- 轨道相位
        speedMult = 0.8 + math.random() * 0.4, -- 速度微调
        radiusMult = 0.7 + math.random() * 0.6, -- 半径微调
        heightOffset = math.random() * 1.0,     -- 高度微调
        emergeTimer = 0.0,                       -- 冒出动画计时
        emerged = false,                         -- 是否完成冒出
        scale = CFG.SPHERE_RADIUS * 2,           -- 直径
    }

    -- 初始位置（地面下方，球群中心附近随机偏移）
    local offsetX = (math.random() - 0.5) * 4.0
    local offsetZ = (math.random() - 0.5) * 4.0
    node.position = Vector3(
        G.msCenter_.x + offsetX,
        -CFG.SPHERE_RADIUS,  -- 地面以下
        G.msCenter_.z + offsetZ
    )
    node:SetScale(sphere.scale)

    table.insert(G.msSpheres_, sphere)
end

-- ============================================================================
-- 更新逻辑
-- ============================================================================

--- 主更新（每帧调用）
---@param G table
---@param dt number
function MetalSpheres.Update(G, dt)
    if G.msState_ == nil then return end

    -- 友善NPC驱逐：灰球沉入地面
    if G.msFleeingDown_ then
        MetalSpheres.UpdateFleeDown(G, dt)
        return
    end

    if G.msDissolving_ then
        MetalSpheres.UpdateDissolve(G, dt)
        return
    end

    G.msTime_ = G.msTime_ + dt

    -- 更新函数切换
    MetalSpheres.UpdateFuncTransition(G, dt)

    if G.msState_ == "growing" then
        MetalSpheres.UpdateGrowing(G, dt)
    elseif G.msState_ == "surrounding" then
        MetalSpheres.UpdateSurrounding(G, dt)
    elseif G.msState_ == "killing" then
        MetalSpheres.UpdateKilling(G, dt)
    end
end

-- ============================================================================
-- 友善NPC驱逐：灰球慌张沉入地下
-- ============================================================================
function MetalSpheres.UpdateFleeDown(G, dt)
    G.msFleeDownTimer_ = (G.msFleeDownTimer_ or 0) + dt
    local duration = 1.5
    local progress = math.min(G.msFleeDownTimer_ / duration, 1.0)

    -- 每个球各自加速沉入地面（稍有随机延迟）
    for i, sphere in ipairs(G.msSpheres_) do
        local delay = (i - 1) * 0.05  -- 错开下沉时间
        local localProgress = math.max(0, (G.msFleeDownTimer_ - delay) / (duration - delay))
        localProgress = math.min(localProgress, 1.0)

        -- 加速下落 + 水平抖动（恐慌感）
        local sinkY = -localProgress * localProgress * 3.0
        local shakeX = math.sin(G.msFleeDownTimer_ * 20 + i * 2.0) * 0.1 * (1.0 - localProgress)
        local shakeZ = math.cos(G.msFleeDownTimer_ * 18 + i * 1.5) * 0.1 * (1.0 - localProgress)

        local basePos = sphere.node.position
        sphere.node.position = Vector3(basePos.x + shakeX * dt * 10, sinkY, basePos.z + shakeZ * dt * 10)

        -- 缩小
        local scale = sphere.radius * 2 * (1.0 - localProgress * 0.5)
        sphere.node.scale = Vector3(scale, scale, scale)
    end

    -- 不在这里销毁 - 由 FriendlyNPC.UpdateSphereFlee 计时后统一销毁
end

--- 更新3D函数切换
function MetalSpheres.UpdateFuncTransition(G, dt)
    G.msFuncTimer_ = G.msFuncTimer_ + dt

    if G.msFuncPhase_ == "hold" then
        if G.msFuncTimer_ >= CFG.FUNC_HOLD_TIME then
            -- 开始切换到新函数
            G.msFuncPhase_ = "transition"
            G.msFuncTimer_ = 0.0
            G.msFuncA_ = G.msFuncB_
            G.msFuncB_ = FUNC_GENERATORS[math.random(1, #FUNC_GENERATORS)]()
            G.msFuncBlend_ = 0.0
        end
    elseif G.msFuncPhase_ == "transition" then
        G.msFuncBlend_ = math.min(G.msFuncTimer_ / CFG.FUNC_TRANSITION_TIME, 1.0)
        if G.msFuncBlend_ >= 1.0 then
            G.msFuncPhase_ = "hold"
            G.msFuncTimer_ = 0.0
            G.msFuncA_ = G.msFuncB_
        end
    end
end

--- 计算混合后的轨道位置
---@param G table
---@param sphere table
---@param time number
---@return number, number, number
function MetalSpheres.GetOrbitPosition(G, sphere, time)
    local t = time * CFG.ORBIT_SPEED * sphere.speedMult + sphere.phase
    local radius = G.msOrbitRadius_ * sphere.radiusMult

    -- 函数A的位置
    local ax, ay, az = G.msFuncA_.func(t, G.msFuncA_.params)
    -- 函数B的位置
    local bx, by, bz = G.msFuncB_.func(t, G.msFuncB_.params)

    -- 混合
    local blend = G.msFuncBlend_
    local x = ax * (1 - blend) + bx * blend
    local y = ay * (1 - blend) + by * blend
    local z = az * (1 - blend) + bz * blend

    -- 缩放到实际轨道尺寸
    x = x * radius
    z = z * radius
    y = y * (CFG.ORBIT_HEIGHT_MAX - CFG.ORBIT_HEIGHT_MIN) * 0.5 + 
        (CFG.ORBIT_HEIGHT_MIN + CFG.ORBIT_HEIGHT_MAX) * 0.5 + sphere.heightOffset

    return x, y, z
end

--- 增长阶段更新
function MetalSpheres.UpdateGrowing(G, dt)
    -- 生成新球
    G.msSpawnTimer_ = G.msSpawnTimer_ + dt
    if G.msSpawnTimer_ >= CFG.SPAWN_INTERVAL and #G.msSpheres_ < CFG.MAX_COUNT then
        G.msSpawnTimer_ = 0.0
        MetalSpheres.SpawnOneSphere(G)
    end

    -- 轨道半径增长
    G.msOrbitRadius_ = math.min(G.msOrbitRadius_ + CFG.GROW_RADIUS_RATE * dt, CFG.MAX_ORBIT_RADIUS)

    -- 更新每个球的位置
    for _, sphere in ipairs(G.msSpheres_) do
        if not sphere.emerged then
            -- 冒出动画
            sphere.emergeTimer = sphere.emergeTimer + dt
            local t = math.min(sphere.emergeTimer / CFG.EMERGE_DURATION, 1.0)
            -- 缓出
            local eased = 1.0 - (1.0 - t) * (1.0 - t)

            local ox, oy, oz = MetalSpheres.GetOrbitPosition(G, sphere, G.msTime_)
            local targetPos = Vector3(G.msCenter_.x + ox, oy, G.msCenter_.z + oz)
            local groundPos = Vector3(sphere.node.position.x, -CFG.SPHERE_RADIUS, sphere.node.position.z)

            -- 从地面位置插值到轨道位置
            sphere.node.position = Vector3(
                groundPos.x * (1 - eased) + targetPos.x * eased,
                groundPos.y * (1 - eased) + targetPos.y * eased,
                groundPos.z * (1 - eased) + targetPos.z * eased
            )

            if t >= 1.0 then
                sphere.emerged = true
            end
        else
            -- 正常轨道运动
            local ox, oy, oz = MetalSpheres.GetOrbitPosition(G, sphere, G.msTime_)
            sphere.node.position = Vector3(
                G.msCenter_.x + ox,
                oy,
                G.msCenter_.z + oz
            )
        end
    end

    -- 危险判定：玩家是否后退了足够距离
    local retreatDist = G.msPlayerStartZ_ - G.playerZ_
    if retreatDist >= CFG.SAFE_RETREAT_DIST then
        -- 安全后退，球群消散
        print("[METAL_SPHERES] Player retreated, dissolving")
        MetalSpheres.StartDissolve(G)
        return
    end

    -- 如果玩家没有在后退（前进或静止），累计危险时间
    local playerMove = 0
    if input:GetKeyDown(KEY_S) or input:GetKeyDown(KEY_DOWN) then
        playerMove = -1
    end
    if playerMove ~= -1 then
        G.msDangerTimer_ = G.msDangerTimer_ + dt
    else
        -- 后退但不够远，危险计时减缓
        G.msDangerTimer_ = math.max(0, G.msDangerTimer_ - dt * 0.3)
    end

    -- 超过危险时间→开始包围
    if G.msDangerTimer_ >= CFG.DANGER_TIME then
        G.msState_ = "surrounding"
        G.msSurroundTimer_ = 0.0
        G.blurTarget_ = 0.0   -- 去掉blur，让玩家看到包围
        G.blurFadeSpeed_ = 1.5
        print("[METAL_SPHERES] Surrounding player!")
    end
end

--- 包围阶段更新（球围绕摄像机旋转）
function MetalSpheres.UpdateSurrounding(G, dt)
    G.msSurroundTimer_ = G.msSurroundTimer_ + dt
    G.msTime_ = G.msTime_ + dt

    -- 球群向摄像机位置收缩
    local camPos = G.cameraNode_.position
    local progress = math.min(G.msSurroundTimer_ / CFG.SURROUND_DURATION, 1.0)
    -- 缓入
    local eased = progress * progress

    for i, sphere in ipairs(G.msSpheres_) do
        -- 围绕摄像机的环形轨道
        local angle = (i / #G.msSpheres_) * math.pi * 2 + G.msTime_ * 2.0 * sphere.speedMult
        local vertAngle = (i / #G.msSpheres_) * math.pi * 4 + G.msTime_ * 1.5

        local surroundR = CFG.SURROUND_RADIUS
        local tx = camPos.x + math.cos(angle) * surroundR
        local tz = camPos.z + math.sin(angle) * surroundR
        local ty = camPos.y + math.sin(vertAngle) * surroundR * 0.5

        -- 从当前位置插值到包围位置
        local curPos = sphere.node.position
        sphere.node.position = Vector3(
            curPos.x * (1 - eased) + tx * eased,
            curPos.y * (1 - eased) + ty * eased,
            curPos.z * (1 - eased) + tz * eased
        )
    end

    -- 包围完成→进入杀死状态
    if G.msSurroundTimer_ >= CFG.SURROUND_DURATION then
        G.msState_ = "killing"
        G.msDeathFadeTimer_ = 0.0
        print("[METAL_SPHERES] Killing player...")
    end
end

--- 杀死阶段（渐黑死亡）
function MetalSpheres.UpdateKilling(G, dt)
    G.msDeathFadeTimer_ = G.msDeathFadeTimer_ + dt
    G.msTime_ = G.msTime_ + dt

    -- 球继续围绕摄像机高速旋转
    local camPos = G.cameraNode_.position
    for i, sphere in ipairs(G.msSpheres_) do
        local angle = (i / #G.msSpheres_) * math.pi * 2 + G.msTime_ * 4.0 * sphere.speedMult
        local vertAngle = (i / #G.msSpheres_) * math.pi * 4 + G.msTime_ * 3.0
        local r = CFG.SURROUND_RADIUS * (1.0 - G.msDeathFadeTimer_ / CFG.DEATH_FADE_DURATION * 0.3)
        r = math.max(r, 0.8)

        sphere.node.position = Vector3(
            camPos.x + math.cos(angle) * r,
            camPos.y + math.sin(vertAngle) * r * 0.5,
            camPos.z + math.sin(angle) * r
        )
    end

    -- 渐黑完成→死亡
    if G.msDeathFadeTimer_ >= CFG.DEATH_FADE_DURATION then
        G.gameDead_ = true
        G.deathTimer_ = 0.0
        G.UnlockAchievement("metal_spheres")
        print("[METAL_SPHERES] Player killed!")
    end
end

--- 消散动画
function MetalSpheres.StartDissolve(G)
    G.msDissolving_ = true
    G.msDissolveTimer_ = 0.0

    -- 给每个球一个飞散方向
    for _, sphere in ipairs(G.msSpheres_) do
        local pos = sphere.node.position
        local dirX = pos.x - G.msCenter_.x
        local dirZ = pos.z - G.msCenter_.z
        local len = math.sqrt(dirX * dirX + dirZ * dirZ)
        if len < 0.1 then
            dirX = math.random() - 0.5
            dirZ = math.random() - 0.5
            len = math.sqrt(dirX * dirX + dirZ * dirZ)
        end
        sphere.dissolveDir = Vector3(dirX / len, -0.5 + math.random() * 0.3, dirZ / len)
    end
end

--- 消散更新
function MetalSpheres.UpdateDissolve(G, dt)
    G.msDissolveTimer_ = G.msDissolveTimer_ + dt

    -- 球沿飞散方向飞走并缩小
    local shrink = 1.0 - math.min(G.msDissolveTimer_ / CFG.DISSOLVE_DURATION, 1.0)
    for _, sphere in ipairs(G.msSpheres_) do
        local pos = sphere.node.position
        local dir = sphere.dissolveDir
        sphere.node.position = Vector3(
            pos.x + dir.x * CFG.DISSOLVE_SPEED * dt,
            pos.y + dir.y * CFG.DISSOLVE_SPEED * dt,
            pos.z + dir.z * CFG.DISSOLVE_SPEED * dt
        )
        sphere.node:SetScale(sphere.scale * shrink)
    end

    -- 消散完成
    if G.msDissolveTimer_ >= CFG.DISSOLVE_DURATION then
        MetalSpheres.Destroy(G)
        -- 重置spawn计时器
        G.creatureSpawnTimer_ = G.SPAWN_INTERVAL_MIN + math.random() * (G.SPAWN_INTERVAL_MAX - G.SPAWN_INTERVAL_MIN)
        G.blurTarget_ = 0.0
        G.blurFadeSpeed_ = 0.25
        print("[METAL_SPHERES] Dissolved, returning to idle")
    end
end

-- ============================================================================
-- NanoVG 渲染（包围期间渐黑）
-- ============================================================================

--- 绘制金属球事件的渐黑效果
---@param vg userdata
---@param w number
---@param h number
---@param G table
function MetalSpheres.DrawDeathFade(vg, w, h, G)
    if G.msState_ ~= "killing" then return end
    local t = math.min(G.msDeathFadeTimer_ / CFG.DEATH_FADE_DURATION, 1.0)
    local smooth = t * t * (3.0 - 2.0 * t)
    local alpha = math.floor(smooth * 255)
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, alpha))
    nvgFill(vg)
end

-- ============================================================================
-- 清理
-- ============================================================================

--- 销毁所有金属球节点和状态
---@param G table
function MetalSpheres.Destroy(G)
    if G.msRoot_ ~= nil then
        G.msRoot_:Remove()
        G.msRoot_ = nil
    end
    G.msSpheres_ = {}
    G.msState_ = nil
    G.msDissolving_ = false
    G.msDissolveTimer_ = 0.0
    G.msDangerTimer_ = 0.0
    G.msSurroundTimer_ = 0.0
    G.msDeathFadeTimer_ = 0.0
    G.msFleeDownTimer_ = nil
    G.msFleeingDown_ = nil
    G.msMaterial_ = nil

    -- 恢复生物状态为idle
    if G.creatureState_ == "metal_spheres" then
        G.creatureState_ = "idle"
    end
end

--- 重置（RestartGame调用）
---@param G table
function MetalSpheres.Reset(G)
    MetalSpheres.Destroy(G)
    G.metalSpheresCount_ = 0
end

return MetalSpheres

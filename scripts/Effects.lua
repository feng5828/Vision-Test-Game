-- ============================================================================
-- Effects.lua - 天空变红 / 血雨 / 模糊 / 暗角
-- ============================================================================
local SkyUtils = require "urhox-libs.Rendering.SkyUtils"

local Effects = {}

-- ============================================================================
-- 天空变红系统 - 直接重建渐变天空cubemap来改变颜色
-- ============================================================================

--- 重建渐变天空（修改cubemap颜色实现红色天空）
--- @param scene table
--- @param intensity number 0~1, 0=正常蓝色, 1=完全红色
function Effects.RebuildSky(scene, intensity)
    -- 删除旧天空节点
    local oldSky = scene:GetChild("Sky", false)
    if oldSky ~= nil then
        oldSky:Remove()
    end

    -- 正常天空颜色
    local normalZenith  = Color(0.08, 0.25, 0.7)
    local normalHorizon = Color(0.4, 0.58, 0.85)
    local normalGround  = Color(0.35, 0.5, 0.25)

    -- 红色天空颜色
    local redZenith  = Color(0.45, 0.04, 0.02)
    local redHorizon = Color(0.6, 0.12, 0.08)
    local redGround  = Color(0.35, 0.15, 0.08)

    -- 插值
    local t = intensity
    local zenith = Color(
        normalZenith.r * (1 - t) + redZenith.r * t,
        normalZenith.g * (1 - t) + redZenith.g * t,
        normalZenith.b * (1 - t) + redZenith.b * t
    )
    local horizon = Color(
        normalHorizon.r * (1 - t) + redHorizon.r * t,
        normalHorizon.g * (1 - t) + redHorizon.g * t,
        normalHorizon.b * (1 - t) + redHorizon.b * t
    )
    local ground = Color(
        normalGround.r * (1 - t) + redGround.r * t,
        normalGround.g * (1 - t) + redGround.g * t,
        normalGround.b * (1 - t) + redGround.b * t
    )

    SkyUtils.CreateGradientSky(scene, {
        zenith  = zenith,
        horizon = horizon,
        ground  = ground,
        skyExp  = 0.35,
        hdrBoost = 2.5,
    })
end

--- 更新天空变红逻辑
function Effects.UpdateRedSky(G, dt)
    if G.zone_ == nil then return end

    -- 保存正常环境光（只获取一次）
    if G.SKY_NORMAL_AMBIENT == nil then
        G.SKY_NORMAL_AMBIENT = G.zone_.ambientColor
    end

    local prevIntensity = G.redSkyIntensity_

    if G.redSkyFading_ then
        -- 渐退阶段
        G.redSkyFadeTimer_ = G.redSkyFadeTimer_ + dt
        local fadeProgress = math.min(G.redSkyFadeTimer_ / G.redSkyFadeDuration_, 1.0)
        local easedProgress = 1.0 - (1.0 - fadeProgress) * (1.0 - fadeProgress)
        G.redSkyIntensity_ = G.redSkyTarget_ * (1.0 - easedProgress)

        if fadeProgress >= 1.0 then
            G.redSkyFading_ = false
            G.redSkyIntensity_ = 0.0
            G.redSkyTarget_ = 0.0
            G.redSkyGazeAccum_ = 0
            print("[SKY] Fade complete, sky normal")
        end
    else
        -- 凝视中：向目标强度渐变（快速响应，让凝视期间就能看到红色变化）
        if G.redSkyIntensity_ < G.redSkyTarget_ then
            G.redSkyIntensity_ = math.min(G.redSkyIntensity_ + dt * 1.5, G.redSkyTarget_)
        end
    end

    -- 应用天空颜色（Zone fog颜色 + fog距离 + ambient + 重建天空cubemap）
    local t = G.redSkyIntensity_
    if t > 0.001 then
        -- fog 颜色插值
        local fogR = G.SKY_NORMAL_FOG.r * (1.0 - t) + G.SKY_RED_FOG.r * t
        local fogG = G.SKY_NORMAL_FOG.g * (1.0 - t) + G.SKY_RED_FOG.g * t
        local fogB = G.SKY_NORMAL_FOG.b * (1.0 - t) + G.SKY_RED_FOG.b * t
        G.zone_.fogColor = Color(fogR, fogG, fogB, 1.0)

        -- fog 距离插值（核心：把红色fog拉到近处，让3D场景被红色浸染）
        local fogStart = G.SKY_NORMAL_FOG_START * (1.0 - t) + G.SKY_RED_FOG_START * t
        local fogEnd = G.SKY_NORMAL_FOG_END * (1.0 - t) + G.SKY_RED_FOG_END * t
        G.zone_.fogStart = fogStart
        G.zone_.fogEnd = fogEnd

        -- 环境光插值
        local ambR = G.SKY_NORMAL_AMBIENT.r * (1.0 - t) + G.SKY_RED_AMBIENT.r * t
        local ambG = G.SKY_NORMAL_AMBIENT.g * (1.0 - t) + G.SKY_RED_AMBIENT.g * t
        local ambB = G.SKY_NORMAL_AMBIENT.b * (1.0 - t) + G.SKY_RED_AMBIENT.b * t
        G.zone_.ambientColor = Color(ambR, ambG, ambB, 1.0)
    else
        G.zone_.fogColor = G.SKY_NORMAL_FOG
        G.zone_.fogStart = G.SKY_NORMAL_FOG_START
        G.zone_.fogEnd = G.SKY_NORMAL_FOG_END
        if G.SKY_NORMAL_AMBIENT ~= nil then
            G.zone_.ambientColor = G.SKY_NORMAL_AMBIENT
        end
    end

    -- 平滑重建天空cubemap（每隔0.02的强度变化重建一次，视觉上接近连续）
    local prevStep = math.floor(prevIntensity * 50)
    local currStep = math.floor(G.redSkyIntensity_ * 50)
    if prevStep ~= currStep then
        Effects.RebuildSky(G.scene_, G.redSkyIntensity_)
    end
end

-- ============================================================================
-- 血雨系统 - 3D粒子版（雨滴+路面/草地溅射+飞溅碎粒）
-- ============================================================================
local BLOOD_RAIN_3D_COUNT = 350           -- 3D雨滴节点数量（更密）
local BLOOD_SPLASH_3D_COUNT = 90          -- 3D溅射节点数量
local BLOOD_SPATTER_COUNT = 120           -- 飞溅碎粒数量（落地弹起的小粒子）
local RAIN_FALL_SPEED = 22.0              -- 雨滴下落速度(m/s)
local RAIN_WIND_X = 2.5                   -- 风吹X偏移(m/s)
local RAIN_SPAWN_HEIGHT = 22.0            -- 雨滴生成高度(m)
local RAIN_AREA_XZ = 12.0                 -- 雨区半径(m)（缩小使密度更高）
local SPLASH_LIFETIME = 0.5              -- 溅射存活时间(s)
local SPATTER_LIFETIME = 0.6             -- 碎粒存活时间(s)
local SPATTER_GRAVITY = 12.0             -- 碎粒重力(m/s²)

--- 创建3D血雨系统
function Effects.InitBloodRain3D(G)
    -- 清理旧节点
    Effects.DestroyBloodRain3D(G)

    G.bloodRainRoot_ = G.scene_:CreateChild("BloodRain")
    G.bloodRain3DDrops_ = {}
    G.bloodRain3DSplashes_ = {}

    -- 雨滴材质（半透明红色发光细长条）
    local dropMat = Material:new()
    dropMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    dropMat:SetShaderParameter("MatDiffColor", Variant(Color(0.8, 0.05, 0.02, 0.7)))
    dropMat:SetShaderParameter("MatEmissiveColor", Variant(Color(0.4, 0.02, 0.01)))
    dropMat:SetShaderParameter("Roughness", Variant(0.2))
    dropMat:SetShaderParameter("Metallic", Variant(0.0))
    G.bloodRainDropMat_ = dropMat

    -- 溅射材质（路面上的扁平红色水花）
    local splashMat = Material:new()
    splashMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    splashMat:SetShaderParameter("MatDiffColor", Variant(Color(0.6, 0.03, 0.01, 0.6)))
    splashMat:SetShaderParameter("MatEmissiveColor", Variant(Color(0.3, 0.01, 0.005)))
    splashMat:SetShaderParameter("Roughness", Variant(0.1))
    splashMat:SetShaderParameter("Metallic", Variant(0.0))
    G.bloodRainSplashMat_ = splashMat

    -- 创建雨滴节点（细长的 Box 拉伸，更小更密）
    -- 初始位置以玩家当前位置为中心（世界坐标，root在原点）
    local initCamZ = G.playerZ_
    for i = 1, BLOOD_RAIN_3D_COUNT do
        local node = G.bloodRainRoot_:CreateChild("Drop" .. i)
        -- 15%概率为稍粗雨滴，视觉层次更丰富
        local thick = (math.random() < 0.15)
        local w = thick and (0.025 + math.random() * 0.025) or (0.012 + math.random() * 0.018)
        local h = thick and (0.35 + math.random() * 0.35) or (0.25 + math.random() * 0.5)
        node.scale = Vector3(w, h, w)
        local model = node:CreateComponent("StaticModel")
        model:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
        model:SetMaterial(dropMat)
        model.castShadows = false

        -- 初始位置（以玩家位置为中心的世界坐标）
        local px = (math.random() - 0.5) * RAIN_AREA_XZ * 2
        local py = math.random() * RAIN_SPAWN_HEIGHT
        local pz = initCamZ + (math.random() - 0.5) * RAIN_AREA_XZ * 2
        node.position = Vector3(px, py, pz)

        G.bloodRain3DDrops_[i] = {
            node = node,
            speed = RAIN_FALL_SPEED * (0.7 + math.random() * 0.6),
            height = h,
            thick = thick,
        }
    end

    -- 创建溅射节点（扁平的 Cylinder 模拟水花扩散）
    for i = 1, BLOOD_SPLASH_3D_COUNT do
        local node = G.bloodRainRoot_:CreateChild("Splash" .. i)
        node.scale = Vector3(0.01, 0.01, 0.01)
        local model = node:CreateComponent("StaticModel")
        model:SetModel(cache:GetResource("Model", "Models/Cylinder.mdl"))
        model:SetMaterial(splashMat)
        model.castShadows = false
        node.enabled = false

        G.bloodRain3DSplashes_[i] = {
            node = node,
            life = 0.0,
            maxLife = SPLASH_LIFETIME,
            active = false,
            maxRadius = 0.08 + math.random() * 0.18,
        }
    end

    -- 创建飞溅碎粒节点（落地后弹起的小球粒子，增强3D感）
    local spatterMat = Material:new()
    spatterMat:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTextureAlpha.xml"))
    spatterMat:SetShaderParameter("MatDiffColor", Variant(Color(0.9, 0.08, 0.03, 0.85)))
    spatterMat:SetShaderParameter("MatEmissiveColor", Variant(Color(0.5, 0.03, 0.01)))
    spatterMat:SetShaderParameter("Roughness", Variant(0.3))
    spatterMat:SetShaderParameter("Metallic", Variant(0.0))
    G.bloodRainSpatterMat_ = spatterMat

    G.bloodRain3DSpatters_ = {}
    for i = 1, BLOOD_SPATTER_COUNT do
        local node = G.bloodRainRoot_:CreateChild("Spatter" .. i)
        local sz = 0.012 + math.random() * 0.025
        node.scale = Vector3(sz, sz, sz)
        local model = node:CreateComponent("StaticModel")
        model:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
        model:SetMaterial(spatterMat)
        model.castShadows = false
        node.enabled = false

        G.bloodRain3DSpatters_[i] = {
            node = node,
            life = 0.0,
            maxLife = SPATTER_LIFETIME,
            active = false,
            vx = 0, vy = 0, vz = 0,  -- 速度
        }
    end

    print("[BLOOD_RAIN_3D] Initialized: " .. BLOOD_RAIN_3D_COUNT .. " drops, " .. BLOOD_SPLASH_3D_COUNT .. " splashes, " .. BLOOD_SPATTER_COUNT .. " spatters")
end

--- 销毁3D血雨
function Effects.DestroyBloodRain3D(G)
    if G.bloodRainRoot_ ~= nil then
        G.bloodRainRoot_:Remove()
        G.bloodRainRoot_ = nil
    end
    G.bloodRain3DDrops_ = {}
    G.bloodRain3DSplashes_ = {}
    G.bloodRain3DSpatters_ = {}
end

--- 触发飞溅碎粒（从溅射点弹起的小球）
local function TriggerSpatter3D(G, localX, localZ)
    -- 每次溅射触发2-4个碎粒
    local count = 2 + math.random(0, 2)
    local triggered = 0
    for i = 1, BLOOD_SPATTER_COUNT do
        if triggered >= count then break end
        local sp = G.bloodRain3DSpatters_[i]
        if sp and not sp.active then
            sp.active = true
            sp.life = 0.0
            sp.maxLife = SPATTER_LIFETIME * (0.6 + math.random() * 0.8)
            sp.node.enabled = true
            sp.node.position = Vector3(localX, 0.05, localZ)
            -- 随机弹射方向（向上+向外）
            local angle = math.random() * math.pi * 2
            local hSpeed = 1.5 + math.random() * 2.5
            sp.vx = math.cos(angle) * hSpeed
            sp.vy = 3.0 + math.random() * 4.0  -- 向上弹起
            sp.vz = math.sin(angle) * hSpeed
            triggered = triggered + 1
        end
    end
end

--- 触发一个溅射（local坐标，相对于bloodRainRoot_）+ 飞溅碎粒
local function TriggerSplash3D(G, localX, localZ)
    -- 溅射水花圆盘
    for i = 1, BLOOD_SPLASH_3D_COUNT do
        local sp = G.bloodRain3DSplashes_[i]
        if sp and not sp.active then
            sp.active = true
            sp.life = 0.0
            sp.maxLife = SPLASH_LIFETIME * (0.7 + math.random() * 0.6)
            sp.maxRadius = 0.15 + math.random() * 0.3
            sp.node.enabled = true
            sp.node.position = Vector3(localX, 0.02, localZ)
            sp.node.scale = Vector3(0.01, 0.005, 0.01)
            break
        end
    end

    -- 同时触发飞溅碎粒
    TriggerSpatter3D(G, localX, localZ)
end

function Effects.UpdateBloodRain(G, dt)
    if not G.bloodRainDecided_ then return end

    -- 计时
    if G.creatureState_ ~= "idle" then
        G.bloodRainSpawnElapsed_ = G.bloodRainSpawnElapsed_ + dt
    end

    -- 检查是否应该开始血雨
    if G.bloodRainWillHappen_ and not G.bloodRainStarted_ and G.bloodRainSpawnElapsed_ >= G.bloodRainStartTime_ then
        G.bloodRainStarted_ = true
        G.bloodRainActive_ = true
        G.bloodRainFadeOut_ = false
        G.bloodRainAlpha_ = 0.0
        Effects.InitBloodRain3D(G)
        print("[BLOOD_RAIN] Started! (3D mode)")
    end

    -- 血雨激活时：更新3D粒子
    if G.bloodRainActive_ and G.bloodRainRoot_ ~= nil then
        -- 淡入/淡出控制
        if not G.bloodRainFadeOut_ then
            G.bloodRainAlpha_ = math.min(G.bloodRainAlpha_ + dt * 0.5, 1.0)
        else
            G.bloodRainAlpha_ = G.bloodRainAlpha_ - dt * 0.3
            if G.bloodRainAlpha_ <= 0.0 then
                G.bloodRainAlpha_ = 0.0
                G.bloodRainActive_ = false
                Effects.DestroyBloodRain3D(G)
                print("[BLOOD_RAIN] Ended (3D)")
                return
            end
        end

        -- 雨区中心 = 玩家当前位置（用于重置雨滴，不移动root）
        local camX = 0
        local camZ = G.playerZ_

        -- 更新雨滴下落（世界坐标，root保持原点不动）
        for i = 1, BLOOD_RAIN_3D_COUNT do
            local drop = G.bloodRain3DDrops_[i]
            if drop and drop.node ~= nil then
                local pos = drop.node.position
                local newY = pos.y - drop.speed * dt
                local newX = pos.x + RAIN_WIND_X * dt

                -- 落到地面 → 触发溅射 → 重置到顶部（以玩家当前位置为中心）
                if newY <= 0.0 then
                    local localX = pos.x
                    local localZ = pos.z
                    TriggerSplash3D(G, localX, localZ)

                    -- 重置到玩家周围的随机位置
                    newY = RAIN_SPAWN_HEIGHT + math.random() * 3.0
                    newX = camX + (math.random() - 0.5) * RAIN_AREA_XZ * 2
                    local newZ = camZ + (math.random() - 0.5) * RAIN_AREA_XZ * 2
                    drop.node.position = Vector3(newX, newY, newZ)
                    drop.speed = RAIN_FALL_SPEED * (0.8 + math.random() * 0.4)
                else
                    -- 检查雨滴是否离玩家太远（超出雨区范围），是则回收重置
                    local dxFromCam = math.abs(newX - camX)
                    local dzFromCam = math.abs(pos.z - camZ)
                    if dxFromCam > RAIN_AREA_XZ * 1.5 or dzFromCam > RAIN_AREA_XZ * 1.5 then
                        -- 超出范围，回收到玩家附近顶部
                        newY = RAIN_SPAWN_HEIGHT + math.random() * 3.0
                        newX = camX + (math.random() - 0.5) * RAIN_AREA_XZ * 2
                        local newZ = camZ + (math.random() - 0.5) * RAIN_AREA_XZ * 2
                        drop.node.position = Vector3(newX, newY, newZ)
                    else
                        drop.node.position = Vector3(newX, newY, pos.z)
                    end
                end
            end
        end

        -- 更新溅射动画
        for i = 1, BLOOD_SPLASH_3D_COUNT do
            local sp = G.bloodRain3DSplashes_[i]
            if sp and sp.active then
                sp.life = sp.life + dt
                local progress = sp.life / sp.maxLife
                if progress >= 1.0 then
                    sp.active = false
                    sp.node.enabled = false
                else
                    -- 扩散 + 淡出（通过缩放模拟）
                    local radius = sp.maxRadius * (0.3 + progress * 0.7)
                    local heightFade = 0.015 * (1.0 - progress * 0.7)
                    sp.node.scale = Vector3(radius * 2, heightFade, radius * 2)
                end
            end
        end

        -- 更新飞溅碎粒物理动画（抛物线运动）
        for i = 1, BLOOD_SPATTER_COUNT do
            local sp = G.bloodRain3DSpatters_[i]
            if sp and sp.active then
                sp.life = sp.life + dt
                if sp.life >= sp.maxLife then
                    sp.active = false
                    sp.node.enabled = false
                else
                    -- 物理：速度 + 重力
                    sp.vy = sp.vy - SPATTER_GRAVITY * dt
                    local pos = sp.node.position
                    local nx = pos.x + sp.vx * dt
                    local ny = pos.y + sp.vy * dt
                    local nz = pos.z + sp.vz * dt
                    -- 碰地反弹（衰减）
                    if ny <= 0.02 then
                        ny = 0.02
                        sp.vy = math.abs(sp.vy) * 0.3
                        sp.vx = sp.vx * 0.5
                        sp.vz = sp.vz * 0.5
                        -- 如果速度太小就停下
                        if sp.vy < 0.5 then
                            sp.vy = 0
                        end
                    end
                    sp.node.position = Vector3(nx, ny, nz)
                    -- 随生命淡出（缩小）
                    local fadeProgress = sp.life / sp.maxLife
                    local sz = (0.02 + math.random() * 0.02) * (1.0 - fadeProgress * 0.6)
                    sp.node.scale = Vector3(sz, sz, sz)
                end
            end
        end

        -- 消退时机
        if G.redSkyFading_ and not G.bloodRainFadeOut_ then
            if G.redSkyFadeTimer_ > 5.0 then
                G.bloodRainFadeOut_ = true
                print("[BLOOD_RAIN] Fading out (3D)")
            end
        end
        if G.creatureState_ == "idle" and not G.redSkyFading_ and not G.bloodRainFadeOut_ then
            G.bloodRainFadeOut_ = true
        end
    end
end

-- ============================================================================
-- NanoVG 绘制
-- ============================================================================

--- 绘制红色天空叠层（NanoVG，DrawBlurTransition之后绘制）
function Effects.DrawRedSkyTint(vg, w, h, intensity)
    if intensity <= 0.005 then return end
    -- 增强alpha：最大120（之前55太淡）
    local alpha = math.floor(intensity * 120)
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(100, 5, 2, alpha))
    nvgFill(vg)

    -- 顶部更浓的渐变条
    local skyH = h * 0.5
    local skyPaint = nvgLinearGradient(vg, 0, 0, 0, skyH,
        nvgRGBA(140, 10, 3, math.floor(intensity * 80)),
        nvgRGBA(100, 5, 2, 0))
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, skyH)
    nvgFillPaint(vg, skyPaint)
    nvgFill(vg)
end

--- 绘制血雨氛围层（轻微红色雾气，3D雨滴已在场景中）
function Effects.DrawBloodRain(vg, w, h, G)
    if not G.bloodRainActive_ or G.bloodRainAlpha_ <= 0.01 then return end

    -- 轻微的红色雾气氛围（配合3D粒子增加沉浸感）
    local fogAlpha = math.floor(G.bloodRainAlpha_ * 25)
    if fogAlpha > 0 then
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, w, h)
        nvgFillColor(vg, nvgRGBA(80, 5, 2, fogAlpha))
        nvgFill(vg)
    end
end

--- 绘制视线模糊层（纯黑雾+视野收缩，模拟近视）
function Effects.DrawBlurTransition(vg, w, h, blurAmount)
    local t = blurAmount
    local smooth = t * t * (3.0 - 2.0 * t)

    -- 全屏雾（纯黑）
    local fogAlpha = math.floor(smooth * 180)
    if fogAlpha > 0 then
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, w, h)
        nvgFillColor(vg, nvgRGBA(0, 0, 0, fogAlpha))
        nvgFill(vg)
    end

    -- 径向雾（纯黑）
    if t > 0.05 then
        local cx = w / 2
        local cy = h / 2
        local minDim = math.min(w, h)
        local edgeT = math.min((t - 0.05) / 0.6, 1.0)
        local innerR = minDim * 0.15
        local outerR = minDim * 0.45
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, w, h)
        local paint = nvgRadialGradient(vg, cx, cy, innerR, outerR,
            nvgRGBA(0, 0, 0, math.floor(edgeT * 40)),
            nvgRGBA(0, 0, 0, math.floor(edgeT * 160)))
        nvgFillPaint(vg, paint)
        nvgFill(vg)
    end

    -- 视野收缩（纯黑）
    if t > 0.15 then
        local cx = w / 2
        local cy = h / 2
        local minDim = math.min(w, h)
        local shrinkT = (t - 0.15) / 0.85
        local shrinkSmooth = shrinkT * shrinkT
        local innerR = minDim * (0.34 - shrinkSmooth * 0.10)
        local outerR = minDim * (0.44 - shrinkSmooth * 0.08)
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, w, h)
        local paint = nvgRadialGradient(vg, cx, cy, innerR, outerR,
            nvgRGBA(0, 0, 0, 0), nvgRGBA(0, 0, 0, math.floor(shrinkSmooth * 150)))
        nvgFillPaint(vg, paint)
        nvgFill(vg)
    end
end

--- 绘制圆形暗角
function Effects.DrawCircularVignette(vg, w, h)
    local cx = w / 2
    local cy = h / 2
    local minDim = math.min(w, h)
    local innerR = minDim * 0.35
    local outerR = minDim * 0.46

    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    local paint = nvgRadialGradient(vg, cx, cy, innerR, outerR,
        nvgRGBA(0, 0, 0, 0), nvgRGBA(0, 0, 0, 255))
    nvgFillPaint(vg, paint)
    nvgFill(vg)
end

return Effects

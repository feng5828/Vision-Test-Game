-- ============================================================================
-- Player.lua - 场景创建、玩家移动、热气球、模糊控制
-- ============================================================================
local SkyUtils = require "urhox-libs.Rendering.SkyUtils"

local Player = {}

-- ============================================================================
-- 场景创建
-- ============================================================================

function Player.CreateScene(G)
    G.scene_ = Scene()
    G.scene_:CreateComponent("Octree")

    local lightGroupFile = cache:GetResource("XMLFile", "LightGroup/Daytime.xml")
    local lightGroup = G.scene_:CreateChild("LightGroup")
    lightGroup:LoadXML(lightGroupFile:GetRoot())

    local zone = lightGroup:GetComponent("Zone", true)
    zone.fogColor = Color(0.4, 0.6, 0.88, 1.0)
    zone.fogStart = 100.0
    zone.fogEnd = 380.0
    G.zone_ = zone

    SkyUtils.CreateGradientSky(G.scene_, {
        zenith  = Color(0.08, 0.25, 0.7),
        horizon = Color(0.4, 0.58, 0.85),
        ground  = Color(0.35, 0.5, 0.25),
        skyExp  = 0.35,
        hdrBoost = 2.5,
    })
end

function Player.SetupCamera(G)
    ---@type Scene
    local scene = G.scene_
    G.cameraNode_ = scene:CreateChild("Camera")
    G.cameraNode_.position = Vector3(0, G.PLAYER_HEIGHT, G.playerZ_)
    G.cameraNode_.rotation = Quaternion(0, 0, 0)

    local camera = G.cameraNode_:CreateComponent("Camera")
    camera.nearClip = G.CONFIG.CameraNearClip
    camera.farClip = G.CONFIG.CameraFarClip
    camera.fov = G.CONFIG.CameraFOV

    local viewport = Viewport:new(scene, camera)
    renderer:SetViewport(0, viewport)
    renderer.hdrRendering = true
end

function Player.CreateGameContent(G)
    Player.CreateGrassland(G)
    Player.CreateRoad(G)
    Player.CreateHotAirBalloon(G)
    Player.CreateRoadMarkings(G)
    print("[SCENE] Content created: Road, Grassland, Sky, Balloon")
end

function Player.CreateGrassland(G)
    local grassMat = G.CreatePBRMaterial(Color(0.22, 0.45, 0.12, 1.0), 0.0, 0.85)
    local grassFarMat = G.CreatePBRMaterial(Color(0.35, 0.45, 0.1, 1.0), 0.0, 0.9)

    -- 中心点和长度：覆盖 Z = -250 到 ROAD_LENGTH + 250（远端足够深入雾中）
    local centerZ = (G.ROAD_LENGTH - 200) / 2 + 100
    local spanZ = G.ROAD_LENGTH + 500

    local grassL = G.scene_:CreateChild("GrassLeft")
    grassL.position = Vector3(-29.05, -0.01, centerZ)
    grassL.scale = Vector3(50, 0.02, spanZ)
    local modelL = grassL:CreateComponent("StaticModel")
    modelL:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    modelL:SetMaterial(grassMat)
    modelL.castShadows = false

    local grassR = G.scene_:CreateChild("GrassRight")
    grassR.position = Vector3(29.05, -0.01, centerZ)
    grassR.scale = Vector3(50, 0.02, spanZ)
    local modelR = grassR:CreateComponent("StaticModel")
    modelR:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    modelR:SetMaterial(grassMat)
    modelR.castShadows = false

    local grassFarL = G.scene_:CreateChild("GrassFarLeft")
    grassFarL.position = Vector3(-80, -0.02, centerZ)
    grassFarL.scale = Vector3(100, 0.02, spanZ + 100)
    local modelFL = grassFarL:CreateComponent("StaticModel")
    modelFL:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    modelFL:SetMaterial(grassFarMat)
    modelFL.castShadows = false

    local grassFarR = G.scene_:CreateChild("GrassFarRight")
    grassFarR.position = Vector3(80, -0.02, centerZ)
    grassFarR.scale = Vector3(100, 0.02, spanZ + 100)
    local modelFR = grassFarR:CreateComponent("StaticModel")
    modelFR:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    modelFR:SetMaterial(grassFarMat)
    modelFR.castShadows = false
end

function Player.CreateRoad(G)
    local roadMat = G.CreatePBRMaterial(Color(0.18, 0.18, 0.2, 1.0), 0.0, 0.55)

    local road = G.scene_:CreateChild("Road")
    local roadCenterZ = (G.ROAD_LENGTH - 200) / 2 + 100
    road.position = Vector3(0, 0, roadCenterZ)
    road.scale = Vector3(6, 0.05, G.ROAD_LENGTH + 500)
    local roadModel = road:CreateComponent("StaticModel")
    roadModel:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    roadModel:SetMaterial(roadMat)
    roadModel.castShadows = false

    local lightBlueMat = G.CreatePBRMaterial(Color(0.4, 0.6, 0.9, 1.0), 0.0, 0.6)
    local grayMat = G.CreatePBRMaterial(Color(0.18, 0.18, 0.2, 1.0), 0.0, 0.55)
    local deepPurpleMat = G.CreatePBRMaterial(Color(0.18, 0.04, 0.28, 1.0), 0.0, 0.6)

    local STRIPE_W = 0.35
    local STRIPE_H = 0.06
    local STRIPE_LEN = G.ROAD_LENGTH + 500
    local stripeCenterZ = (G.ROAD_LENGTH - 200) / 2 + 100
    local innerX = 3.0 + STRIPE_W / 2
    local midX = innerX + STRIPE_W
    local outerX = midX + STRIPE_W

    local function CreateStripe(name, posX, mat)
        local nodeL = G.scene_:CreateChild(name .. "L")
        nodeL.position = Vector3(-posX, 0.015, stripeCenterZ)
        nodeL.scale = Vector3(STRIPE_W, STRIPE_H, STRIPE_LEN)
        local mL = nodeL:CreateComponent("StaticModel")
        mL:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
        mL:SetMaterial(mat)
        mL.castShadows = false

        local nodeR = G.scene_:CreateChild(name .. "R")
        nodeR.position = Vector3(posX, 0.015, stripeCenterZ)
        nodeR.scale = Vector3(STRIPE_W, STRIPE_H, STRIPE_LEN)
        local mR = nodeR:CreateComponent("StaticModel")
        mR:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
        mR:SetMaterial(mat)
        mR.castShadows = false
    end

    CreateStripe("StripeBlue", innerX, lightBlueMat)
    CreateStripe("StripeGray", midX, grayMat)
    CreateStripe("StripePurple", outerX, deepPurpleMat)
end

function Player.CreateRoadMarkings(G)
    local DASH_LENGTH = 3.0
    local GAP_LENGTH = 5.0
    local TOTAL_INTERVAL = DASH_LENGTH + GAP_LENGTH
    local markMat = G.CreatePBRMaterial(Color(0.9, 0.75, 0.1, 1.0), 0.0, 0.4)

    -- 从 -200 开始覆盖完整公路（含热气球后方区域，延伸到雾中）
    for z = -200, G.ROAD_LENGTH + 250, TOTAL_INTERVAL do
        local dash = G.scene_:CreateChild("Dash")
        dash.position = Vector3(0, 0.06, z + DASH_LENGTH / 2)
        dash.scale = Vector3(0.15, 0.02, DASH_LENGTH)
        local dashModel = dash:CreateComponent("StaticModel")
        dashModel:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
        dashModel:SetMaterial(markMat)
        dashModel.castShadows = false
    end
end

function Player.CreateHotAirBalloon(G)
    local balloonRoot = G.scene_:CreateChild("HotAirBalloon")
    balloonRoot.position = Vector3(0, G.balloonY_, G.BALLOON_Z)
    G.balloonNode_ = balloonRoot

    -- 气囊主体（一个纵向拉伸的球体，形成水滴形上宽下略窄的轮廓）
    local envelope = balloonRoot:CreateChild("Envelope")
    envelope.position = Vector3(0, 0, 0)
    envelope.scale = Vector3(8, 11, 8)  -- 纵向拉伸，形成椭圆梨形
    local envModel = envelope:CreateComponent("StaticModel")
    envModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
    local redMat = G.CreatePBRMaterial(Color(0.9, 0.15, 0.08, 1.0), 0.0, 0.5)
    redMat:SetShaderParameter("MatEmissiveColor", Variant(Color(1.2, 0.1, 0.04, 1.0)))
    envModel:SetMaterial(redMat)
    envModel.castShadows = true

    -- 气囊底部裙边/收口环（小圆柱，衔接气囊与绳索）
    local skirt = balloonRoot:CreateChild("Skirt")
    skirt.position = Vector3(0, -5.2, 0)
    skirt.scale = Vector3(3.5, 0.8, 3.5)
    local skirtModel = skirt:CreateComponent("StaticModel")
    skirtModel:SetModel(cache:GetResource("Model", "Models/Cylinder.mdl"))
    local skirtMat = G.CreatePBRMaterial(Color(0.7, 0.25, 0.05, 1.0), 0.0, 0.6)
    skirtModel:SetMaterial(skirtMat)
    skirtModel.castShadows = true

    local basket = balloonRoot:CreateChild("Basket")
    basket.position = Vector3(0, -7, 0)
    basket.scale = Vector3(2, 1.5, 2)
    local basketModel = basket:CreateComponent("StaticModel")
    basketModel:SetModel(cache:GetResource("Model", "Models/Box.mdl"))
    basketModel:SetMaterial(G.CreatePBRMaterial(Color(0.35, 0.2, 0.08, 1.0), 0.0, 0.75))
    basketModel.castShadows = true

    local ropePositions = {
        Vector3(-0.8, -3.5, -0.8), Vector3(0.8, -3.5, -0.8),
        Vector3(-0.8, -3.5, 0.8), Vector3(0.8, -3.5, 0.8),
    }
    for i, pos in ipairs(ropePositions) do
        local rope = balloonRoot:CreateChild("Rope" .. i)
        rope.position = pos
        rope.scale = Vector3(0.05, 7, 0.05)
        local ropeModel = rope:CreateComponent("StaticModel")
        ropeModel:SetModel(cache:GetResource("Model", "Models/Cylinder.mdl"))
        ropeModel:SetMaterial(G.CreatePBRMaterial(Color(0.3, 0.2, 0.1, 1.0), 0.0, 0.9))
        ropeModel.castShadows = false
    end
end

-- ============================================================================
-- 更新逻辑
-- ============================================================================

--- 更新视线模糊
function Player.UpdateBlur(G, dt)
    -- 热气球飘走期间强制视觉清晰
    if G.balloonFlewAway_ then
        G.blurAmount_ = 0.0
        G.blurTarget_ = 0.0
        if G.blurGaussActive_ and G.zone_ ~= nil then
            G.zone_:SetAttribute("Gaussian Blur Enable", Variant(false))
            G.blurGaussActive_ = false
        end
        return
    end

    if G.creatureState_ ~= "idle" then
        -- 生物激活时，模糊由生物系统控制
        if G.blurAmount_ < G.blurTarget_ then
            G.blurAmount_ = math.min(G.blurAmount_ + G.blurFadeSpeed_ * dt, G.blurTarget_)
        else
            G.blurAmount_ = math.max(G.blurAmount_ - G.blurFadeSpeed_ * dt, G.blurTarget_)
        end
    else
        -- 空闲时：随机模糊变化
        G.blurTimer_ = G.blurTimer_ - dt
        if G.blurTimer_ <= 0 then
            if G.blurTarget_ < 0.1 then
                if math.random() < 0.4 then
                    G.blurTarget_ = 0.5 + math.random() * 0.5
                    G.blurTimer_ = 2.0 + math.random() * 3.0
                else
                    G.blurTimer_ = 3.0 + math.random() * 4.0
                end
            else
                G.blurTarget_ = 0.0
                G.blurTimer_ = 4.0 + math.random() * 5.0
            end
        end

        if G.blurAmount_ < G.blurTarget_ then
            G.blurAmount_ = math.min(G.blurAmount_ + G.blurFadeSpeed_ * dt, G.blurTarget_)
        else
            G.blurAmount_ = math.max(G.blurAmount_ - G.blurFadeSpeed_ * dt, G.blurTarget_)
        end
    end

    -- GaussianBlur 滞后控制
    if G.zone_ ~= nil then
        if not G.blurGaussActive_ and G.blurAmount_ >= G.BLUR_GAUSS_ON then
            G.zone_:SetAttribute("Gaussian Blur Enable", Variant(true))
            G.blurGaussActive_ = true
        elseif G.blurGaussActive_ and G.blurAmount_ <= G.BLUR_GAUSS_OFF then
            G.zone_:SetAttribute("Gaussian Blur Enable", Variant(false))
            G.blurGaussActive_ = false
        end
    end
end

--- 更新热气球升降
function Player.UpdateBalloon(G, dt)
    G.balloonTimer_ = G.balloonTimer_ - dt
    if G.balloonTimer_ <= 0 then
        if G.balloonTargetY_ > 15.0 then
            if math.random() < 0.6 then
                G.balloonTargetY_ = G.BALLOON_MIN_Y + math.random() * 5.0
            else
                G.balloonTargetY_ = 15.0 + math.random() * 25.0
            end
        else
            if math.random() < 0.7 then
                G.balloonTargetY_ = 20.0 + math.random() * 20.0
            else
                G.balloonTargetY_ = G.BALLOON_MIN_Y + math.random() * 3.0
            end
        end
        G.balloonSpeed_ = 2.0 + math.random() * 3.0
        G.balloonTimer_ = 4.0 + math.random() * 6.0
        -- 确保目标高度不低于最小值
        if G.balloonTargetY_ < G.BALLOON_MIN_Y then
            G.balloonTargetY_ = G.BALLOON_MIN_Y
        end
    end

    if math.abs(G.balloonY_ - G.balloonTargetY_) > 0.1 then
        if G.balloonY_ < G.balloonTargetY_ then
            G.balloonY_ = math.min(G.balloonY_ + G.balloonSpeed_ * dt, G.balloonTargetY_)
        else
            G.balloonY_ = math.max(G.balloonY_ - G.balloonSpeed_ * dt, G.balloonTargetY_)
        end
    end

    -- 确保不低于最小高度（篮筐不沉入地面）
    if G.balloonY_ < G.BALLOON_MIN_Y then
        G.balloonY_ = G.BALLOON_MIN_Y
    end

    if G.balloonNode_ ~= nil and not G.balloonFlewAway_ then
        G.balloonNode_.position = Vector3(0, G.balloonY_, G.BALLOON_Z)
    end
end

return Player

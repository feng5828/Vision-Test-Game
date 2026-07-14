-- ============================================================================
-- 超现实恐怖游戏 - "近视测试"
-- 入口文件：初始化共享状态G，串联各模块
-- ============================================================================

require "LuaScripts/Utilities/Sample"
local UI = require("urhox-libs/UI")
local Effects = require "Effects"
local Creature = require "Creature"
local GameUI = require "GameUI"
local Player = require "Player"
local MetalSpheres = require "MetalSpheres"
local FriendlyNPC = require "FriendlyNPC"

-- ============================================================================
-- 共享状态表 G
-- ============================================================================
local G = {}

-- 场景/相机引用
G.scene_ = nil          ---@type Scene|nil
G.cameraNode_ = nil     ---@type Node|nil
G.zone_ = nil           ---@type Zone|nil
G.vg_ = nil

-- 游戏状态
G.gameStarted_ = false
G.gameWon_ = false
G.gameDead_ = false
G.deathTimer_ = 0.0
G.playerZ_ = 0.0

-- 常量
G.ROAD_LENGTH = 300.0
G.BALLOON_Z = 280.0
G.PLAYER_SPEED = 4.0
G.PLAYER_HEIGHT = 1.6
G.BALLOON_MIN_Y = 9.0  -- 篮筐底部 = Y - 7.75，确保不沉入地面
G.BALLOON_MAX_Y = 40.0
G.BALLOON_BOARD_Y = 10.0
G.BALLOON_BOARD_DIST = 12.0

G.CONFIG = {
    Title = "Eye Test Horror",
    CameraFOV = 60.0,
    CameraNearClip = 0.1,
    CameraFarClip = 500.0,
}

-- UI 状态
G.gamePaused_ = false
G.showAchievements_ = false
G.achievementFading_ = false
G.achievementFadeIn_ = false
G.achievementFadeTimer_ = 0.0
G.ACHIEVEMENT_FADE_DURATION = 0.35
G.restartFading_ = false
G.restartFadeTimer_ = 0.0

-- 热气球
G.balloonNode_ = nil
G.balloonY_ = 25.0
G.balloonTargetY_ = 25.0
G.balloonSpeed_ = 0.0
G.balloonTimer_ = 0.0
G.balloonFlewAway_ = false       -- 热气球是否已飘走
G.balloonFlyAwayTimer_ = 0.0     -- 飘走动画计时

-- "融解"成就流程
G.dissolving_ = false            -- 是否正在融解过程
G.dissolveTimer_ = 0.0           -- 融解计时
G.DISSOLVE_FADE_DURATION = 3.0   -- 黑屏渐入时长（秒）
G.DISSOLVE_HOLD_DURATION = 1.5   -- 全黑后等待时长（秒）

-- 起始后退检测（热气球飘走触发）
G.retreatTimer_ = 0.0            -- 连续后退计时
G.retreatStartZ_ = 0.0           -- 开始后退时的Z位置
G.RETREAT_ZONE = 15.0            -- 起始区域范围（Z < 此值时才检测）
G.RETREAT_TIME_THRESHOLD = 20.0  -- 连续后退时间阈值（秒）
G.RETREAT_DIST_THRESHOLD = 60.0  -- 后退距离阈值（米）

-- 视线模糊
G.blurAmount_ = 0.0
G.blurTarget_ = 0.0
G.blurTimer_ = 0.0
G.blurFadeSpeed_ = 0.25
G.BLUR_GAUSS_ON = 0.35
G.BLUR_GAUSS_OFF = 0.20
G.blurGaussActive_ = false

-- 毛毛虫生物配置
G.CREATURE = {
    BODY_COUNT = 10,
    HEAD_RADIUS = 0.55,
    BODY_RADIUS_START = 0.48,
    BODY_RADIUS_END = 0.25,
    JOINT_RADIUS = 0.12,
    HORN_HEIGHT = 0.55,
    HORN_RADIUS = 0.14,
    TAIL_BALL_RADIUS = 0.18,
    TAIL_TIP_HEIGHT = 0.5,
    SPACING = 1.0,
    WAVE_AMP = 0.4,
    WAVE_SPEED = 3.5,
    MOVE_SPEED = 5.0,
    APPROACH_SPEED = 5.5,
    SPAWN_DIST_Z = 25.0,
    SPAWN_X = 30.0,
    BODY_Y = 1.2,
}

-- 生物运行时状态
G.creatureState_ = "idle"
G.creatureNodes_ = {}
G.creatureRoot_ = nil
G.creatureX_ = 0.0
G.creatureZ_ = 0.0
G.creatureDir_ = 1
G.creatureYaw_ = 0.0
G.creatureTargetYaw_ = 0.0
G.creatureTime_ = 0.0
G.creatureSpawnTimer_ = 0.0
G.creatureWaitTimer_ = 0.0
G.blurPreludeTimer_ = 0.0
G.stareTimer_ = 0.0
G.playerMoveDuringCross_ = 0
G.playerZAtCross_ = 0.0
G.approachWanderPhase_ = 0.0
G.approachWanderAmp_ = 0.0
G.approachBaseX_ = 0.0
G.approachBlendT_ = 0.0
G.lastGazeYaw_ = 0.0

-- 逐节转向
G.turnSegProgress_ = {}
G.turnElapsed_ = 0.0

-- 前冲惩罚（blur_prelude期间玩家往前冲的累计距离追踪）
G.rushAccum_ = 0.0              -- 累计前进距离（米）
G.RUSH_THRESHOLD_SIDE = 5.0    -- 5m → 侧边追逐
G.RUSH_THRESHOLD_BEHIND = 20.0 -- 20m → 从后绕前追逐
G.rushPunishState_ = "none"    -- "none" | "side_chase" | "behind_chase"
G.rushPunishTimer_ = 0.0       -- 惩罚动画计时
G.rushPunishDuration_ = 0.0    -- 惩罚动画总时长（1.5~2.5秒）
G.rushPunishVariant_ = 0       -- 从后绕前子变体：1=绕侧面到前方, 2=从侧边弧线到前方
G.rushPunishStartPos_ = nil    -- 惩罚开始时龙的起始位置 {x, z}
G.rushPunishPlayerZ_ = 0.0     -- 惩罚开始时玩家Z位置（用于路径计算）

-- 遭遇控制常量
G.FIRST_SPAWN_DELAY = 15.0
G.SPAWN_INTERVAL_MIN = 25.0
G.SPAWN_INTERVAL_MAX = 45.0
G.BLUR_PRELUDE_MIN = 1.5
G.BLUR_PRELUDE_MAX = 3.5
G.CROSS_PATIENCE = 3.0
G.STARE_DURATION = 2.5
G.KILL_DIST = 4.0
G.SAFE_RETREAT_DIST = 15.0
G.TURN_SPEED = 120.0
G.TURN_SEG_DELAY = 0.12
G.TURN_SEG_DURATION = 0.6
G.APPROACH_WANDER_AMP_MIN = 0.8
G.APPROACH_WANDER_AMP_MAX = 2.2
G.APPROACH_WANDER_FREQ = 1.8
G.ROAD_HALF_WIDTH = 2.8

-- CROSSING 子状态
G.crossSubState_ = "walk"
G.crossSubTimer_ = 0.0
G.crossGazeCount_ = 0
G.crossGazeMax_ = 1
G.crossWalkSegIndex_ = 0
G.crossGazeTriggeredChase_ = false
G.gazePlayerRetreated_ = false
G.gazeEndPositions_ = {}

G.CROSS_WALK_TIME_MIN = 2.0
G.CROSS_WALK_TIME_MAX = 3.0
G.CROSS_PAUSE_START_TIME = 0.5
G.CROSS_GAZE_TIME_MIN = 1.2
G.CROSS_GAZE_TIME_MAX = 2.0
G.CROSS_PAUSE_END_TIME = 0.5
G.CROSS_GAZE_SAFE_DIST = 28.0

-- 出场递进
G.supernaturalCount_ = 0
G.redDragonCount_ = 0

-- 天空变红
G.redSkyIntensity_ = 0.0
G.redSkyTarget_ = 0.0
G.redSkyFading_ = false
G.redSkyFadeTimer_ = 0.0
G.redSkyFadeDuration_ = 0.0
G.redSkyGazeAccum_ = 0
G.SKY_NORMAL_FOG = Color(0.4, 0.6, 0.88, 1.0)
G.SKY_NORMAL_AMBIENT = nil
G.SKY_RED_FOG = Color(0.7, 0.1, 0.04, 1.0)       -- 更亮更饱和的红色fog
G.SKY_RED_AMBIENT = Color(0.5, 0.06, 0.03, 1.0)   -- 强烈的红色环境光
G.SKY_NORMAL_FOG_START = 100.0
G.SKY_NORMAL_FOG_END = 380.0
G.SKY_RED_FOG_START = 1.0    -- 红色天空时fog从极近处开始
G.SKY_RED_FOG_END = 20.0     -- 红色天空时fog在20米处就完全覆盖

-- 血雨
G.bloodRainActive_ = false
G.bloodRainDecided_ = false
G.bloodRainWillHappen_ = false
G.bloodRainStartTime_ = 0.0
G.bloodRainStarted_ = false
G.bloodRainEndTime_ = 0.0
G.bloodRainFadeOut_ = false
G.bloodRainAlpha_ = 0.0
G.bloodRainSpawnElapsed_ = 0.0
G.bloodRainRoot_ = nil
G.bloodRain3DDrops_ = {}
G.bloodRain3DSplashes_ = {}
G.bloodRain3DSpatters_ = {}
G.bloodRainDropMat_ = nil
G.bloodRainSplashMat_ = nil
G.bloodRainSpatterMat_ = nil

-- 成就系统
G.achievements_ = {
    {
        id = "red_dragon",
        name = "红龙",
        desc1 = "红龙一直盘旋在公路上，不管你看不看得见。",
        desc2 = "它在等待着什么永远不会到来的存在。",
        icon = "image/achievement_red_dragon_20260612063332.png",
        unlocked = false,
    },
    {
        id = "balloon_left",
        name = "消失的热气球",
        desc1 = "你后退了太久，热气球飘走了。",
        desc2 = "你被永远地困在这片草原上。",
        icon = "image/achievement_balloon_20260612121305.png",
        unlocked = false,
    },
    {
        id = "escape",
        name = "逃离",
        desc1 = "你成功登上了热气球，离开了这片草原。",
        desc2 = "飞向了无边的天空。",
        icon = "",
        unlocked = false,
    },
    {
        id = "dissolve",
        name = "融解",
        desc1 = "你在公路上走了太远。",
        desc2 = "你平静地闭上眼，融解在了这片草原和天空。",
        icon = "",
        unlocked = false,
    },
    {
        id = "metal_spheres",
        name = "银色牢笼",
        desc1 = "它们从地面涌出，按照某种不可名状的规律旋转。",
        desc2 = "你被包围了，视野逐渐收缩为零。",
        icon = "",
        unlocked = false,
    },
    {
        id = "lonely_soul",
        name = "孤魂",
        desc1 = "在这片荒凉草原上少有的善意。",
        desc2 = "也许它也是某个被困在草原上的灵魂，把逃脱的希望寄托给了你。",
        icon = "",
        unlocked = false,
    },
}
G.achIconHandles_ = {}

-- 成就弹窗通知
G.achPopup_ = nil          -- 当前弹窗数据 { name, icon, timer }
G.ACH_POPUP_DURATION = 3.5 -- 弹窗显示总时长（秒）
G.ACH_POPUP_FADE_IN = 0.4  -- 淡入时长
G.ACH_POPUP_FADE_OUT = 0.5 -- 淡出时长

-- 胜利过场动画（登上热气球后的俯视上升镜头）
G.winCinematic_ = false         -- 是否正在播放胜利过场
G.winCinematicTimer_ = 0.0      -- 过场计时
G.WIN_CINEMATIC_DURATION = 6.0  -- 过场总时长（秒）
G.WIN_FADE_START = 4.5          -- 开始渐黑的时间点
G.winCamStartY_ = 0.0           -- 镜头起始高度
G.winCamStartZ_ = 0.0           -- 镜头起始Z位置

-- ============================================================================
-- 工具函数（挂到G上供模块调用）
-- ============================================================================

function G.CreatePBRMaterial(color, metallic, roughness)
    local material = Material:new()
    material:SetTechnique(0, cache:GetResource("Technique", "Techniques/PBR/PBRNoTexture.xml"))
    material:SetShaderParameter("MatDiffColor", Variant(color))
    material:SetShaderParameter("MatSpecColor", Variant(Color(0.4, 0.4, 0.4, 1.0)))
    material:SetShaderParameter("Metallic", Variant(metallic))
    material:SetShaderParameter("Roughness", Variant(roughness))
    return material
end

function G.UnlockAchievement(id)
    for _, ach in ipairs(G.achievements_) do
        if ach.id == id and not ach.unlocked then
            ach.unlocked = true
            -- 触发右上角弹窗通知
            G.achPopup_ = { name = ach.name, icon = ach.icon, timer = 0.0 }
            print("[ACHIEVEMENT] Unlocked: " .. ach.name)
        end
    end
end

function G.GetUnlockedCount()
    local count = 0
    for _, ach in ipairs(G.achievements_) do
        if ach.unlocked then count = count + 1 end
    end
    return count
end

-- ============================================================================
-- 生命周期
-- ============================================================================

function Start()
    SampleStart()
    graphics.windowTitle = G.CONFIG.Title

    G.vg_ = nvgCreate(1)
    if G.vg_ == nil then
        print("ERROR: Failed to create NanoVG context")
        return
    end
    nvgCreateFont(G.vg_, "sans", "Fonts/FusionPixel-12px-Prop-zh_hans.ttf")
    nvgCreateFont(G.vg_, "art", "Fonts/FusionPixel-12px-Prop-zh_hans-Bold.ttf")
    nvgCreateFont(G.vg_, "mono", "Fonts/FusionPixel-12px-Mono-zh_hans.ttf")

    -- PixelForge 像素风主题
    local PIXEL_SHADOW = {
        { x = 3, y = 3, blur = 0, color = {10, 10, 26, 204} },
        { x = -1, y = -1, blur = 0, color = {255, 255, 255, 48} },
    }
    local PixelForgeTheme = UI.Theme.ExtendTheme(UI.Theme.defaultTheme, {
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/FusionPixel-12px-Prop-zh_hans.ttf",
                bold = "Fonts/FusionPixel-12px-Prop-zh_hans-Bold.ttf",
            }},
            { family = "mono", weights = {
                normal = "Fonts/FusionPixel-12px-Mono-zh_hans.ttf",
            }},
        },
        colors = {
            primary = {200, 200, 200, 255},
            primaryHover = {240, 240, 240, 255},
            primaryPressed = {160, 160, 160, 255},
            secondary = {120, 120, 120, 255},
            secondaryHover = {150, 150, 150, 255},
            secondaryPressed = {90, 90, 90, 255},
            background = {10, 10, 10, 255},
            surface = {25, 25, 25, 255},
            surfaceHover = {40, 40, 40, 255},
            text = {220, 220, 220, 255},
            textSecondary = {140, 140, 140, 255},
            textDisabled = {70, 70, 70, 255},
            border = {100, 100, 100, 255},
            borderFocus = {200, 200, 200, 255},
            disabled = {40, 40, 40, 255},
            disabledText = {70, 70, 70, 255},
            overlay = {0, 0, 0, 180},
        },
        radius = { sm = 0, md = 0, lg = 0, xl = 0, full = 0 },
        componentDefaults = { borderRadius = 0 },
        components = {
            Button = { borderWidth = 2, boxShadow = PIXEL_SHADOW },
        },
    })

    UI.Init({
        theme = PixelForgeTheme,
        scale = UI.Scale.DEFAULT,
    })

    Player.CreateScene(G)
    Player.CreateGameContent(G)
    Player.SetupCamera(G)

    -- 初始化生物出现计时
    G.creatureSpawnTimer_ = G.FIRST_SPAWN_DELAY

    -- 注册金属球生成回调（避免循环依赖）
    G.SpawnMetalSpheres_ = function(g)
        MetalSpheres.Spawn(g)
    end

    -- 注册友善NPC生成回调（自然出场）
    G.SpawnFriendlyNPC_ = function(g)
        FriendlyNPC.Spawn(g)
    end

    -- 注册友善NPC驱逐回调（case-by-case）
    G.InterveneDragon_ = function(g)
        FriendlyNPC.SpawnDragonChase(g)
    end
    G.InterveneSpheres_ = function(g)
        FriendlyNPC.SpawnSphereIntervene(g)
    end

    -- 创建 UI 按钮
    CreateUIButtons()

    SubscribeToEvent("Update", "HandleUpdate")
    SubscribeToEvent(G.vg_, "NanoVGRender", "HandleNanoVGRender")

    print("=== Eye Test Horror - Game Started ===")
    print("Controls: W/Up = Forward, S/Down = Backward")
end

function Stop()
    UI.Shutdown()
    if G.vg_ ~= nil then
        nvgDelete(G.vg_)
        G.vg_ = nil
    end
end

-- ============================================================================
-- UI 按钮
-- ============================================================================

function CreateUIButtons()
    local btnSize = 28
    local btnGap = 4
    local btnMargin = 8

    local function PixelButton(props)
        return UI.Button {
            width = btnSize,
            height = btnSize,
            backgroundColor = { 20, 20, 20, 230 },
            borderWidth = 2,
            borderColor = { 140, 140, 140, 255 },
            justifyContent = "center",
            alignItems = "center",
            text = props.text,
            fontSize = 16,
            fontColor = { 200, 200, 200, 255 },
            onClick = props.onClick,
        }
    end

    local uiRoot = UI.Panel {
        width = "100%",
        height = "100%",
        children = {
            UI.Panel {
                position = "absolute",
                top = btnMargin,
                left = btnMargin,
                flexDirection = "row",
                gap = btnGap,
                children = {
                    PixelButton {
                        text = "↺",
                        onClick = function()
                            if G.gameStarted_ and not G.restartFading_ then
                                G.restartFading_ = true
                                G.restartFadeTimer_ = 0.0
                            end
                        end,
                    },
                    PixelButton {
                        text = "||",
                        onClick = function()
                            if G.gameStarted_ and not G.gameDead_ and not G.restartFading_ and not G.showAchievements_ then
                                G.gamePaused_ = true
                            end
                        end,
                    },
                    PixelButton {
                        text = "★",
                        onClick = function()
                            if G.gameStarted_ and not G.gameDead_ and not G.restartFading_ and not G.gamePaused_ and not G.achievementFading_ then
                                G.achievementFading_ = true
                                G.achievementFadeIn_ = true
                                G.achievementFadeTimer_ = 0.0
                                G.showAchievements_ = true
                            end
                        end,
                    },
                },
            },
        },
    }
    UI.SetRoot(uiRoot)
end

-- ============================================================================
-- 重新开始
-- ============================================================================

function RestartGame()
    G.gameDead_ = false
    G.deathTimer_ = 0.0
    G.playerZ_ = 0.0
    G.blurAmount_ = 0.0
    G.blurTarget_ = 0.0
    G.blurFadeSpeed_ = 0.25
    G.blurGaussActive_ = false

    Creature.Destroy(G)
    MetalSpheres.Reset(G)
    FriendlyNPC.Reset(G)
    G.creatureSpawnTimer_ = 10.0 + math.random() * 10.0

    -- 重置递进
    G.redDragonCount_ = 0
    G.supernaturalCount_ = 0

    -- 重置天空变红
    G.redSkyIntensity_ = 0.0
    G.redSkyTarget_ = 0.0
    G.redSkyFading_ = false
    G.redSkyFadeTimer_ = 0.0
    G.redSkyFadeDuration_ = 0.0
    G.redSkyGazeAccum_ = 0

    -- 重置血雨
    G.bloodRainActive_ = false
    G.bloodRainDecided_ = false
    G.bloodRainWillHappen_ = false
    G.bloodRainStarted_ = false
    G.bloodRainFadeOut_ = false
    G.bloodRainAlpha_ = 0.0
    G.bloodRainSpawnElapsed_ = 0.0
    G.bloodRainDrops_ = {}
    G.bloodSplashes_ = {}

    -- 重置天空颜色和fog距离
    if G.zone_ ~= nil then
        G.zone_:SetAttribute("Gaussian Blur Enable", Variant(false))
        G.zone_.fogColor = G.SKY_NORMAL_FOG
        G.zone_.fogStart = G.SKY_NORMAL_FOG_START
        G.zone_.fogEnd = G.SKY_NORMAL_FOG_END
        if G.SKY_NORMAL_AMBIENT ~= nil then
            G.zone_.ambientColor = G.SKY_NORMAL_AMBIENT
        end
    end

    -- 重建正常天空
    Effects.RebuildSky(G.scene_, 0.0)

    -- 重置热气球
    G.balloonFlewAway_ = false
    G.balloonFlyAwayTimer_ = 0.0
    G.balloonY_ = 25.0
    G.balloonTargetY_ = 25.0
    G.balloonSpeed_ = 0.0
    G.balloonTimer_ = 0.0
    if G.balloonNode_ ~= nil then
        G.balloonNode_.enabled = true
        G.balloonNode_.position = Vector3(0, G.balloonY_, G.BALLOON_Z)
    end

    -- 重置后退检测
    G.retreatTimer_ = 0.0
    G.retreatStartZ_ = 0.0

    -- 重置前冲惩罚
    G.rushAccum_ = 0.0
    G.rushPunishState_ = "none"
    G.rushPunishTimer_ = 0.0

    -- 重置胜利过场
    G.winCinematic_ = false
    G.winCinematicTimer_ = 0.0

    -- 重置融解状态
    G.dissolving_ = false
    G.dissolveTimer_ = 0.0

    if G.cameraNode_ ~= nil then
        G.cameraNode_.position = Vector3(0, G.PLAYER_HEIGHT, 0)
        G.cameraNode_.rotation = Quaternion(0, 0, 0)
    end

    print("=== RESTARTED ===")
end

-- ============================================================================
-- 主更新
-- ============================================================================

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    -- 点击开始
    if not G.gameStarted_ then
        if input:GetMouseButtonPress(MOUSEB_LEFT) then
            G.gameStarted_ = true
            input.mouseVisible = false
            print("Game started!")
        end
        return
    end

    local dt = eventData["TimeStep"]:GetFloat()

    -- 成就弹窗计时（独立于游戏状态，始终更新）
    if G.achPopup_ then
        G.achPopup_.timer = G.achPopup_.timer + dt
        if G.achPopup_.timer >= G.ACH_POPUP_DURATION then
            G.achPopup_ = nil
        end
    end

    -- 暂停
    if G.gamePaused_ then
        if input:GetMouseButtonPress(MOUSEB_LEFT) then
            G.gamePaused_ = false
        end
        return
    end

    -- 成就面板淡入淡出
    if G.achievementFading_ then
        G.achievementFadeTimer_ = G.achievementFadeTimer_ + dt
        if G.achievementFadeTimer_ >= G.ACHIEVEMENT_FADE_DURATION then
            G.achievementFadeTimer_ = G.ACHIEVEMENT_FADE_DURATION
            G.achievementFading_ = false
            if not G.achievementFadeIn_ then
                G.showAchievements_ = false
            end
        end
        return
    end

    -- 成就面板：点击淡出
    if G.showAchievements_ then
        if input:GetMouseButtonPress(MOUSEB_LEFT) then
            G.achievementFading_ = true
            G.achievementFadeIn_ = false
            G.achievementFadeTimer_ = 0.0
        end
        return
    end

    -- 重开渐黑
    if G.restartFading_ then
        G.restartFadeTimer_ = G.restartFadeTimer_ + dt
        if G.restartFadeTimer_ > 2.0 then
            G.restartFading_ = false
            G.restartFadeTimer_ = 0.0
            RestartGame()
        end
        return
    end

    -- 死亡
    if G.gameDead_ then
        G.deathTimer_ = G.deathTimer_ + dt
        -- 死亡期间继续更新红色天空效果（凝视→追逐→死亡后红色持续可见）
        Effects.UpdateRedSky(G, dt)
        if G.deathTimer_ > 3.5 then
            RestartGame()
        end
        return
    end

    -- 胜利过场动画：俯视草原和公路，逐渐上升远离
    if G.winCinematic_ then
        G.winCinematicTimer_ = G.winCinematicTimer_ + dt

        local t = math.min(G.winCinematicTimer_ / G.WIN_CINEMATIC_DURATION, 1.0)
        local easeT = t * t * (3.0 - 2.0 * t)

        -- 相机直接朝正下方看，从 20 米高度逐渐升到 150 米
        local camY = 20.0 + easeT * 130.0

        if G.cameraNode_ ~= nil then
            G.cameraNode_.position = Vector3(0, camY, G.winCamStartZ_)
            -- pitch +90 = 绕X轴正转90度 = 朝下看（Y-up左手系）
            G.cameraNode_.rotation = Quaternion(90.0, Vector3.RIGHT)
        end

        -- 时间到了之后重启
        if G.winCinematicTimer_ >= G.WIN_CINEMATIC_DURATION then
            G.winCinematic_ = false
            G.gameWon_ = true
            RestartGame()
        end
        return
    end

    if G.gameWon_ then return end

    -- 核心更新
    Player.UpdateBlur(G, dt)
    Player.UpdateBalloon(G, dt)
    Creature.UpdateEncounter(G, dt)
    Creature.UpdateAnimation(G, dt)
    MetalSpheres.Update(G, dt)
    FriendlyNPC.Update(G, dt)
    Effects.UpdateRedSky(G, dt)
    Effects.UpdateBloodRain(G, dt)

    -- 玩家移动
    local move = 0
    if input:GetKeyDown(KEY_W) or input:GetKeyDown(KEY_UP) then
        move = 1
    elseif input:GetKeyDown(KEY_S) or input:GetKeyDown(KEY_DOWN) then
        move = -1
    end

    -- 热气球飘走后完全冻结移动（玩家被困原地看着热气球消失）
    if G.balloonFlewAway_ then
        move = 0
    end

    -- 融解过程中逐渐冻结移动
    if G.dissolving_ and G.dissolveTimer_ > 1.0 then
        move = 0
    end

    if G.creatureState_ == "killing" then
        if move == -1 then
            G.playerZ_ = G.playerZ_ - G.PLAYER_SPEED * 0.8 * dt
        end
    elseif move ~= 0 then
        G.playerZ_ = G.playerZ_ + move * G.PLAYER_SPEED * dt
        G.playerZ_ = Clamp(G.playerZ_, -200.0, G.ROAD_LENGTH + 50.0)
    end

    -- 起始区域连续后退检测 → 热气球飘走
    if not G.balloonFlewAway_ and not G.gameDead_ and not G.gameWon_ then
        if move == -1 and G.playerZ_ < G.RETREAT_ZONE then
            -- 正在后退且在起始区域内
            if G.retreatTimer_ == 0.0 then
                G.retreatStartZ_ = G.playerZ_  -- 记录开始后退的位置
            end
            G.retreatTimer_ = G.retreatTimer_ + dt
            local retreatDist = G.retreatStartZ_ - G.playerZ_

            -- 时间或距离任一满足 → 触发热气球飘走
            if G.retreatTimer_ >= G.RETREAT_TIME_THRESHOLD or retreatDist >= G.RETREAT_DIST_THRESHOLD then
                G.balloonFlewAway_ = true
                G.balloonFlyAwayTimer_ = 0.0
                print("[BALLOON] Flew away! Player retreated too much.")
            end
        else
            -- 停止后退或离开起始区域 → 重置计时
            G.retreatTimer_ = 0.0
        end
    end

    -- "融解"成就：玩家选择不登上热气球，继续向前走太远 → 启动渐黑
    if not G.dissolving_ and not G.balloonFlewAway_ and not G.gameDead_ and not G.gameWon_ and not G.winCinematic_ then
        if G.playerZ_ > G.BALLOON_Z + 40.0 then
            G.dissolving_ = true
            G.dissolveTimer_ = 0.0
            print("[DISSOLVE] Player walked too far past balloon, starting dissolve")
        end
    end

    -- 融解过程更新：渐黑→成就→重开
    if G.dissolving_ then
        G.dissolveTimer_ = G.dissolveTimer_ + dt
        -- 黑屏完成后解锁成就并重开
        if G.dissolveTimer_ >= G.DISSOLVE_FADE_DURATION + G.DISSOLVE_HOLD_DURATION then
            G.UnlockAchievement("dissolve")
            G.dissolving_ = false
            G.dissolveTimer_ = 0.0
            RestartGame()
        end
    end

    -- 热气球飘走动画 → 缓慢升空后死亡
    if G.balloonFlewAway_ and not G.gameDead_ then
        G.balloonFlyAwayTimer_ = G.balloonFlyAwayTimer_ + dt
        -- 热气球缓慢垂直上升（加速度逐渐增大）
        local riseSpeed = 2.0 + G.balloonFlyAwayTimer_ * 1.5
        G.balloonY_ = G.balloonY_ + riseSpeed * dt
        if G.balloonNode_ ~= nil then
            G.balloonNode_.position = Vector3(0, G.balloonY_, G.BALLOON_Z)
        end
        -- 气球升高到足够高（离开屏幕）后触发成就和死亡
        if G.balloonY_ >= 120.0 then
            G.UnlockAchievement("balloon_left")
            G.gameDead_ = true
            G.deathTimer_ = 0.0
            print("[BALLOON] Player stranded - death triggered")
        end
    end

    -- 更新相机
    if G.cameraNode_ ~= nil then
        G.cameraNode_.position = Vector3(0, G.PLAYER_HEIGHT, G.playerZ_)
    end

    -- 登机检测
    if not G.balloonFlewAway_ and not G.winCinematic_ then
        local distZ = math.abs(G.playerZ_ - G.BALLOON_Z)
        if distZ < G.BALLOON_BOARD_DIST and G.balloonY_ < G.BALLOON_BOARD_Y then
            if input:GetKeyPress(KEY_E) then
                -- 触发胜利过场动画
                G.winCinematic_ = true
                G.winCinematicTimer_ = 0.0
                G.winCamStartY_ = G.PLAYER_HEIGHT
                G.winCamStartZ_ = G.playerZ_
                -- 立即隐藏热气球
                if G.balloonNode_ ~= nil then
                    G.balloonNode_.enabled = false
                end
                G.UnlockAchievement("escape")
                print("=== WIN CINEMATIC START ===")
            end
        end
    end
end

-- ============================================================================
-- NanoVG 渲染（修正渲染顺序：模糊→红色天空→血雨→暗角→UI）
-- ============================================================================

function HandleNanoVGRender(eventType, eventData)
    if G.vg_ == nil then return end

    local dpr = graphics:GetDPR()
    local physW = graphics:GetWidth()
    local physH = graphics:GetHeight()
    local w = physW / dpr
    local h = physH / dpr
    local vg = G.vg_

    nvgBeginFrame(vg, w, h, dpr)

    -- 1. 视线模糊层（最底层，纯黑雾+视野收缩）
    if G.gameStarted_ and not G.gameWon_ and not G.winCinematic_ and G.blurAmount_ > 0.01 then
        Effects.DrawBlurTransition(vg, w, h, G.blurAmount_)
    end

    -- 2. 红色天空效果完全通过3D Zone fog/skybox cubemap实现，无需NanoVG叠层

    -- 3. 血雨
    if G.bloodRainActive_ then
        Effects.DrawBloodRain(vg, w, h, G)
    end

    -- 4. 圆形暗角（过场动画期间不绘制，避免遮挡弹窗）
    if not G.winCinematic_ then
        Effects.DrawCircularVignette(vg, w, h)
    end

    -- 5. UI层
    if G.gameStarted_ and not G.gameWon_ and not G.gameDead_ and not G.balloonFlewAway_ and not G.winCinematic_ then
        local distZ = math.abs(G.playerZ_ - G.BALLOON_Z)
        if distZ < G.BALLOON_BOARD_DIST and G.balloonY_ < G.BALLOON_BOARD_Y then
            GameUI.DrawBoardPrompt(vg, w, h)
        end
    end

    -- 金属球包围渐黑
    if G.msState_ == "killing" then
        MetalSpheres.DrawDeathFade(vg, w, h, G)
    end

    if G.gameDead_ then
        GameUI.DrawDeathScreen(vg, w, h, G.deathTimer_)
    end

    if G.restartFading_ then
        GameUI.DrawRestartFade(vg, w, h, G.restartFadeTimer_)
    end

    if G.gamePaused_ then
        GameUI.DrawPauseOverlay(vg, w, h)
    end

    if G.showAchievements_ then
        GameUI.DrawAchievementPanel(vg, w, h, G)
    end

    -- 胜利过场渐黑
    if G.winCinematic_ and G.winCinematicTimer_ > G.WIN_FADE_START then
        local fadeT = (G.winCinematicTimer_ - G.WIN_FADE_START) / (G.WIN_CINEMATIC_DURATION - G.WIN_FADE_START)
        fadeT = math.min(fadeT, 1.0)
        local alpha = math.floor(fadeT * 255)
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, w, h)
        nvgFillColor(vg, nvgRGBA(0, 0, 0, alpha))
        nvgFill(vg)
    end

    -- "融解"渐白（非纯黑，使用暖白色表达"融化在草原和天空中"的意境）
    if G.dissolving_ then
        local fadeT = math.min(G.dissolveTimer_ / G.DISSOLVE_FADE_DURATION, 1.0)
        -- 缓入缓出
        local smooth = fadeT * fadeT * (3.0 - 2.0 * fadeT)
        local alpha = math.floor(smooth * 255)
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, w, h)
        nvgFillColor(vg, nvgRGBA(245, 248, 240, alpha))
        nvgFill(vg)
    end

    if not G.gameStarted_ then
        GameUI.DrawStartScreen(vg, w, h)
    end

    -- 成就解锁弹窗（最顶层，始终可见）
    GameUI.DrawAchievementPopup(vg, w, h, G)

    nvgEndFrame(vg)
end

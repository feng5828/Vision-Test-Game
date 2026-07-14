-- ============================================================================
-- Creature.lua - 毛毛虫生物创建、动画、遭遇状态机
-- ============================================================================

local Creature = {}

-- ============================================================================
-- 创建生物
-- ============================================================================

function Creature.Create(G)
    if G.creatureRoot_ ~= nil then
        G.creatureRoot_:Remove()
        G.creatureRoot_ = nil
        G.creatureNodes_ = {}
    end

    G.creatureRoot_ = G.scene_:CreateChild("Creature")

    local darkRedMat = G.CreatePBRMaterial(Color(0.6, 0.05, 0.05, 1.0), 0.0, 0.45)
    local orangeMat = G.CreatePBRMaterial(Color(0.9, 0.45, 0.05, 1.0), 0.0, 0.4)

    G.creatureNodes_ = {}
    local C = G.CREATURE
    local totalParts = C.BODY_COUNT

    for i = 1, totalParts do
        local t = (i - 1) / (totalParts - 1)
        local radius
        if i == 1 then
            radius = C.HEAD_RADIUS
        else
            radius = C.BODY_RADIUS_START + (C.BODY_RADIUS_END - C.BODY_RADIUS_START) * t
        end

        local bodyNode = G.creatureRoot_:CreateChild("Body" .. i)
        bodyNode.scale = Vector3(radius * 2, radius * 2, radius * 2)
        local bodyModel = bodyNode:CreateComponent("StaticModel")
        bodyModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
        bodyModel:SetMaterial(darkRedMat)
        bodyModel.castShadows = true

        G.creatureNodes_[i] = bodyNode

        if i < totalParts then
            local jointNode = G.creatureRoot_:CreateChild("Joint" .. i)
            local jr = C.JOINT_RADIUS
            jointNode.scale = Vector3(jr * 2, jr * 2, jr * 2)
            local jointModel = jointNode:CreateComponent("StaticModel")
            jointModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
            jointModel:SetMaterial(orangeMat)
            jointModel.castShadows = false
        end
    end

    -- 头部角
    local headNode = G.creatureNodes_[1]
    for hi = 1, 2 do
        local horn = headNode:CreateChild("Horn" .. hi)
        local hx = (hi == 1) and -0.28 or 0.28
        horn.position = Vector3(hx, 0.42, 0)
        local tiltOut = (hi == 1) and -12.0 or 12.0
        horn.rotation = Quaternion(tiltOut, Vector3.FORWARD)
        horn.scale = Vector3(
            C.HORN_RADIUS * 2 / (C.HEAD_RADIUS * 2),
            C.HORN_HEIGHT / (C.HEAD_RADIUS * 2),
            C.HORN_RADIUS * 2 / (C.HEAD_RADIUS * 2)
        )
        local hornModel = horn:CreateComponent("StaticModel")
        hornModel:SetModel(cache:GetResource("Model", "Models/Cone.mdl"))
        hornModel:SetMaterial(orangeMat)
        hornModel.castShadows = false
    end

    -- 尾巴
    local tailBall = G.creatureRoot_:CreateChild("TailBall")
    local tbr = C.TAIL_BALL_RADIUS
    tailBall.scale = Vector3(tbr * 2, tbr * 2, tbr * 2)
    local tbModel = tailBall:CreateComponent("StaticModel")
    tbModel:SetModel(cache:GetResource("Model", "Models/Sphere.mdl"))
    tbModel:SetMaterial(darkRedMat)
    tbModel.castShadows = false

    local tailTip = G.creatureRoot_:CreateChild("TailTip")
    tailTip.scale = Vector3(0.15, C.TAIL_TIP_HEIGHT, 0.15)
    tailTip.rotation = Quaternion(0, 0, 90)
    local tipModel = tailTip:CreateComponent("StaticModel")
    tipModel:SetModel(cache:GetResource("Model", "Models/Cone.mdl"))
    tipModel:SetMaterial(orangeMat)
    tipModel.castShadows = false

    print("[CREATURE] Created")
end

-- ============================================================================
-- 动画更新
-- ============================================================================

function Creature.UpdateAnimation(G, dt)
    if G.creatureRoot_ == nil then return end

    G.creatureTime_ = G.creatureTime_ + dt
    local C = G.CREATURE
    local totalParts = C.BODY_COUNT

    local isApproaching = (G.creatureState_ == "approaching" or G.creatureState_ == "killing" or G.creatureState_ == "rush_punish")
    local isTurning = (G.creatureState_ == "turning")

    if isTurning or isApproaching then
        local srcDirX = G.creatureDir_ * (-1.0)
        local srcDirZ = 0.0
        local tgtDirX = 0.0
        local tgtDirZ = 1.0

        local headBlend = isTurning and (G.turnSegProgress_[1] or 0.0) or 1.0
        local headYWave = math.sin(G.creatureTime_ * C.WAVE_SPEED) * C.WAVE_AMP * (0.6 + 0.4 * (1.0 - headBlend))
        local headXWave = math.sin(G.creatureTime_ * C.WAVE_SPEED * 1.2) * 0.15 * headBlend

        if G.creatureNodes_[1] ~= nil then
            G.creatureNodes_[1].position = Vector3(headXWave, C.BODY_Y + headYWave, 0)
        end

        for i = 2, totalParts do
            local blend = isTurning and (G.turnSegProgress_[i] or 0.0) or 1.0
            local dirX = srcDirX * (1.0 - blend) + tgtDirX * blend
            local dirZ = srcDirZ * (1.0 - blend) + tgtDirZ * blend
            local len = math.sqrt(dirX * dirX + dirZ * dirZ)
            if len > 0.001 then dirX = dirX / len; dirZ = dirZ / len end

            local segT = (i - 1) / (totalParts - 1)
            local waveAmp = (0.15 + segT * 0.45) * blend
            local wavePhase = G.creatureTime_ * C.WAVE_SPEED * 1.2 + (i - 1) * 0.9
            local waveOffset = math.sin(wavePhase) * waveAmp
            local perpX = -dirZ
            local perpZ = dirX

            local prevPos = G.creatureNodes_[i - 1].position
            local posX = prevPos.x + dirX * C.SPACING + perpX * waveOffset
            local posZ = prevPos.z + dirZ * C.SPACING + perpZ * waveOffset
            local yWave = math.sin(G.creatureTime_ * C.WAVE_SPEED + (i - 1) * 0.8) * C.WAVE_AMP * (0.6 + 0.4 * (1.0 - blend))

            if G.creatureNodes_[i] ~= nil then
                G.creatureNodes_[i].position = Vector3(posX, C.BODY_Y + yWave, posZ)
            end
        end

        -- 关节位置
        for i = 1, totalParts - 1 do
            local jointNode = G.creatureRoot_:GetChild("Joint" .. i, false)
            if jointNode ~= nil and G.creatureNodes_[i] ~= nil and G.creatureNodes_[i + 1] ~= nil then
                local p1 = G.creatureNodes_[i].position
                local p2 = G.creatureNodes_[i + 1].position
                jointNode.position = Vector3((p1.x + p2.x) * 0.5, (p1.y + p2.y) * 0.5, (p1.z + p2.z) * 0.5)
            end
        end

        -- 尾巴
        local tailBlend = isTurning and (G.turnSegProgress_[totalParts] or 0.0) or 1.0
        local lastBody = G.creatureNodes_[totalParts]
        local tailBallN = G.creatureRoot_:GetChild("TailBall", false)
        local tailTipN = G.creatureRoot_:GetChild("TailTip", false)
        if lastBody ~= nil and tailBallN ~= nil and tailTipN ~= nil then
            local tDirX = srcDirX * (1.0 - tailBlend) + tgtDirX * tailBlend
            local tDirZ = srcDirZ * (1.0 - tailBlend) + tgtDirZ * tailBlend
            local tLen = math.sqrt(tDirX * tDirX + tDirZ * tDirZ)
            if tLen > 0.001 then tDirX = tDirX / tLen; tDirZ = tDirZ / tLen end

            local lastPos = lastBody.position
            local tailYWave = math.sin(G.creatureTime_ * C.WAVE_SPEED + totalParts * 0.8) * C.WAVE_AMP * 0.7
            tailBallN.position = Vector3(lastPos.x + tDirX * C.SPACING * 0.6, C.BODY_Y + tailYWave, lastPos.z + tDirZ * C.SPACING * 0.6)
            tailTipN.position = Vector3(tailBallN.position.x + tDirX * C.SPACING * 0.5, tailBallN.position.y, tailBallN.position.z + tDirZ * C.SPACING * 0.5)

            if tailBlend > 0.5 then
                tailTipN.rotation = Quaternion(90, Vector3.RIGHT)
            else
                tailTipN.rotation = (G.creatureDir_ > 0) and Quaternion(0, 0, -90) or Quaternion(0, 0, 90)
            end
        end

        -- 头部朝向玩家
        local headNode = G.creatureNodes_[1]
        if headNode ~= nil then
            local hBlend = isTurning and (G.turnSegProgress_[1] or 0.0) or 1.0
            if hBlend > 0.1 then
                local dX = -G.creatureX_ - headNode.position.x
                local dZ = G.playerZ_ - G.creatureZ_ - headNode.position.z
                local yaw = math.atan(dX, dZ) * (180.0 / math.pi)
                headNode.rotation = Quaternion(yaw * hBlend, Vector3.UP)
            end
        end

        G.creatureRoot_.position = Vector3(G.creatureX_, 0, G.creatureZ_)
        G.creatureRoot_.rotation = Quaternion(0, Vector3.UP)
    else
        -- 横穿/入场/离场模式
        -- 计算凝视回弹系数（pause_end时从1渐退到0）
        local gazeReturnBlend = 0.0
        if G.creatureState_ == "crossing" and G.crossSubState_ == "pause_end" then
            gazeReturnBlend = 1.0 - math.min(G.crossSubTimer_ / G.CROSS_PAUSE_END_TIME, 1.0)
            gazeReturnBlend = gazeReturnBlend * gazeReturnBlend  -- ease-in
        end

        for i = 1, totalParts do
            local xOffset = (i - 1) * C.SPACING * G.creatureDir_ * (-1)
            local yWave = math.sin(G.creatureTime_ * C.WAVE_SPEED + (i - 1) * 0.8) * C.WAVE_AMP
            local node = G.creatureNodes_[i]
            if node ~= nil then
                local px = xOffset
                local pz = 0.0
                local nodeYaw = 0.0

                -- pause_end 中平滑回弹：从记录的凝视终态位置插值回直线
                if gazeReturnBlend > 0.01 and G.gazeEndPositions_ ~= nil and G.gazeEndPositions_[i] ~= nil then
                    local gep = G.gazeEndPositions_[i]
                    px = xOffset * (1.0 - gazeReturnBlend) + gep.x * gazeReturnBlend
                    pz = 0.0 * (1.0 - gazeReturnBlend) + gep.z * gazeReturnBlend
                    nodeYaw = (gep.yaw or 0.0) * gazeReturnBlend
                end

                node.position = Vector3(px, C.BODY_Y + yWave, pz)
                node.rotation = Quaternion(nodeYaw, Vector3.UP)
            end
        end

        -- 关节
        for i = 1, totalParts - 1 do
            local jointNode = G.creatureRoot_:GetChild("Joint" .. i, false)
            if jointNode ~= nil and G.creatureNodes_[i] ~= nil and G.creatureNodes_[i + 1] ~= nil then
                local p1 = G.creatureNodes_[i].position
                local p2 = G.creatureNodes_[i + 1].position
                jointNode.position = Vector3((p1.x + p2.x) * 0.5, (p1.y + p2.y) * 0.5, (p1.z + p2.z) * 0.5)
            end
        end

        -- 尾巴
        local lastBody = G.creatureNodes_[totalParts]
        local tailBallN = G.creatureRoot_:GetChild("TailBall", false)
        local tailTipN = G.creatureRoot_:GetChild("TailTip", false)
        if lastBody ~= nil and tailBallN ~= nil and tailTipN ~= nil then
            local lastPos = lastBody.position
            local tailOffset = C.SPACING * 0.6 * G.creatureDir_ * (-1)
            local tailYWave = math.sin(G.creatureTime_ * C.WAVE_SPEED + totalParts * 0.8) * C.WAVE_AMP * 0.7
            tailBallN.position = Vector3(lastPos.x + tailOffset, C.BODY_Y + tailYWave, 0)
            local tipOffset = C.SPACING * 0.5 * G.creatureDir_ * (-1)
            tailTipN.position = Vector3(tailBallN.position.x + tipOffset, tailBallN.position.y, 0)
            tailTipN.rotation = (G.creatureDir_ > 0) and Quaternion(0, 0, -90) or Quaternion(0, 0, 90)
        end

        -- 凝视时：前40%身体像转向一半那样猛烈扭向玩家（链式位置传递）
        if G.creatureState_ == "crossing" and G.crossSubState_ == "gaze" then
            local headNode = G.creatureNodes_[1]
            if headNode ~= nil then
                -- 计算朝向玩家的方向
                local relX = 0 - G.creatureX_
                local relZ = G.playerZ_ - G.creatureZ_
                local headYaw = math.atan(relX, relZ) * (180.0 / math.pi)

                -- 快速blend：0.15秒完成扭头
                local blendT = math.min(G.crossSubTimer_ / 0.15, 1.0)
                local smoothBlend = blendT * blendT * (3.0 - 2.0 * blendT)

                -- 记录凝视角度（供pause_end回弹）
                G.lastGazeYaw_ = headYaw * smoothBlend

                -- ===== 链式位置计算（仿转向系统，做到50%转向的效果） =====
                -- 原始行进方向（横穿马路）
                local srcDirX = G.creatureDir_ * (-1.0)
                local srcDirZ = 0.0
                -- 目标方向（朝玩家）
                local toPlayerLen = math.sqrt(relX * relX + relZ * relZ)
                local tgtDirX = (toPlayerLen > 0.1) and (relX / toPlayerLen) or 0.0
                local tgtDirZ = (toPlayerLen > 0.1) and (relZ / toPlayerLen) or (-1.0)

                -- 40%身体参与弯曲 = 前4节（含头）
                local gazeSegs = math.min(4, totalParts)

                -- 头部：完全转向玩家方向的50%（像转向转了一半）
                local headTurnAmount = smoothBlend * 0.5
                local headDirX = srcDirX * (1.0 - headTurnAmount) + tgtDirX * headTurnAmount
                local headDirZ = srcDirZ * (1.0 - headTurnAmount) + tgtDirZ * headTurnAmount

                -- 头部位置：沿转向方向前探
                local breathe = math.sin(G.creatureTime_ * 4.0) * 0.06
                local headPushX = headDirX * smoothBlend * 2.0
                local headPushZ = headDirZ * smoothBlend * 2.0
                local headYWave = math.sin(G.creatureTime_ * C.WAVE_SPEED) * C.WAVE_AMP + breathe
                headNode.position = Vector3(headPushX, C.BODY_Y + headYWave, headPushZ)
                headNode.rotation = Quaternion(headYaw * smoothBlend, Vector3.UP)

                -- 后续节用链式传递（每节朝前一节方向排列，逐渐减弱转向量）
                for si = 2, gazeSegs do
                    local segNode = G.creatureNodes_[si]
                    if segNode ~= nil then
                        -- 逐节延迟 blend
                        local segDelay = (si - 1) * 0.04
                        local segBlendRaw = math.min((G.crossSubTimer_ - segDelay) / 0.25, 1.0)
                        segBlendRaw = math.max(0.0, segBlendRaw)
                        local segSmooth = segBlendRaw * segBlendRaw * (3.0 - 2.0 * segBlendRaw)

                        -- 这节的转向量递减（越往后越接近原始方向）
                        local segTurnAmount = smoothBlend * 0.5 * (1.0 - (si - 1) / gazeSegs)
                        local segDirX = srcDirX * (1.0 - segTurnAmount * segSmooth) + tgtDirX * (segTurnAmount * segSmooth)
                        local segDirZ = srcDirZ * (1.0 - segTurnAmount * segSmooth) + tgtDirZ * (segTurnAmount * segSmooth)

                        -- 从前一节位置出发，沿方向排列
                        local prevPos = G.creatureNodes_[si - 1].position
                        local yWave = math.sin(G.creatureTime_ * C.WAVE_SPEED + (si - 1) * 0.8) * C.WAVE_AMP

                        -- 混合：segSmooth=0时在原始位置，=1时在链式位置
                        local chainX = prevPos.x + segDirX * C.SPACING
                        local chainZ = prevPos.z + segDirZ * C.SPACING
                        local origX = (si - 1) * C.SPACING * G.creatureDir_ * (-1)
                        local origZ = 0.0

                        local finalX = origX * (1.0 - segSmooth) + chainX * segSmooth
                        local finalZ = origZ * (1.0 - segSmooth) + chainZ * segSmooth

                        segNode.position = Vector3(finalX, C.BODY_Y + yWave, finalZ)
                        -- 旋转朝向下一个方向
                        local segYaw = math.atan(segDirX, segDirZ) * (180.0 / math.pi) - 90 * G.creatureDir_
                        segNode.rotation = Quaternion(segYaw * segSmooth, Vector3.UP)
                    end
                end

                -- 关节跟随
                for ji = 1, gazeSegs - 1 do
                    local jointNode = G.creatureRoot_:GetChild("Joint" .. ji, false)
                    if jointNode ~= nil and G.creatureNodes_[ji] ~= nil and G.creatureNodes_[ji + 1] ~= nil then
                        local p1 = G.creatureNodes_[ji].position
                        local p2 = G.creatureNodes_[ji + 1].position
                        jointNode.position = Vector3((p1.x + p2.x) * 0.5, (p1.y + p2.y) * 0.5, (p1.z + p2.z) * 0.5)
                    end
                end

                -- 每帧记录各节位置（供pause_end回弹使用）
                G.gazeEndPositions_ = {}
                for gi = 1, gazeSegs do
                    local gn = G.creatureNodes_[gi]
                    if gn ~= nil then
                        local gp = gn.position
                        G.gazeEndPositions_[gi] = { x = gp.x, z = gp.z, yaw = G.lastGazeYaw_ * (1.0 - (gi - 1) / gazeSegs) }
                    end
                end
            end
        end

        G.creatureRoot_.position = Vector3(G.creatureX_, 0, G.creatureZ_)
        G.creatureRoot_.rotation = Quaternion(G.creatureYaw_, Vector3.UP)
    end
end

-- ============================================================================
-- 前冲惩罚：侧边追逐 / 从后绕前追逐
-- ============================================================================

--- 触发惩罚追逐（从blur_prelude中断进入）
function Creature.TriggerRushPunishment(G, punishType)
    local C = G.CREATURE

    G.rushPunishState_ = punishType
    G.rushPunishTimer_ = 0.0
    G.rushPunishDuration_ = 1.5 + math.random() * 1.0  -- 1.5~2.5秒
    G.rushPunishPlayerZ_ = G.playerZ_

    -- 快速清除模糊（0.5秒渐清）
    G.blurTarget_ = 0.0
    G.blurFadeSpeed_ = 2.0  -- 1/0.5 = 2.0 → 0.5秒清除

    -- 创建生物实体
    Creature.Create(G)

    if punishType == "side_chase" then
        -- 侧边追逐：龙从侧面直接逼近（使用已有的creatureDir_方向）
        -- 起始位置：侧面15米（不需要30米那么远，因为只有1.5~2.5秒追逐时间）
        local sideX = -15.0 * G.creatureDir_
        -- 预补偿：玩家在动画期间可能继续前进，龙的Z应该考虑这个偏移
        local playerSpeedCompensation = G.PLAYER_SPEED * G.rushPunishDuration_ * 0.5
        local targetZ = G.playerZ_ + playerSpeedCompensation

        G.creatureX_ = sideX
        G.creatureZ_ = targetZ
        G.rushPunishStartPos_ = { x = sideX, z = targetZ }
        G.creatureState_ = "rush_punish"

        print(string.format("[CREATURE] RUSH PUNISH: side_chase, startX=%.1f, targetZ=%.1f, duration=%.1f",
            sideX, targetZ, G.rushPunishDuration_))

    elseif punishType == "behind_chase" then
        -- 从后绕前追逐：两种子变体 50/50
        G.rushPunishVariant_ = (math.random() > 0.5) and 1 or 2
        local behindDist = 12.0
        local startZ = G.playerZ_ - behindDist
        local startX

        if G.rushPunishVariant_ == 1 then
            -- 变体1：从身后出发，绕过可见侧面到前方
            startX = 0.0  -- 正后方
        else
            -- 变体2：从侧边飞入，弧线到正前方
            startX = -15.0 * G.creatureDir_
            startZ = G.playerZ_  -- 从侧面同Z开始
        end

        -- 预补偿玩家移动
        local playerSpeedCompensation = G.PLAYER_SPEED * G.rushPunishDuration_ * 0.5
        local endZ = G.playerZ_ + playerSpeedCompensation + 3.0  -- 终点在玩家前方3米

        G.creatureX_ = startX
        G.creatureZ_ = startZ
        G.rushPunishStartPos_ = { x = startX, z = startZ, endZ = endZ }
        G.creatureState_ = "rush_punish"

        print(string.format("[CREATURE] RUSH PUNISH: behind_chase variant=%d, start=(%.1f,%.1f), duration=%.1f",
            G.rushPunishVariant_, startX, startZ, G.rushPunishDuration_))
    end

    -- 更新root位置
    if G.creatureRoot_ ~= nil then
        G.creatureRoot_.position = Vector3(G.creatureX_, 0, G.creatureZ_)
    end
end

--- 更新惩罚追逐动画
function Creature.UpdateRushPunishment(G, dt)
    local C = G.CREATURE
    G.rushPunishTimer_ = G.rushPunishTimer_ + dt

    local t = math.min(G.rushPunishTimer_ / G.rushPunishDuration_, 1.0)
    -- ease-in-out 缓动
    local easeT = t * t * (3.0 - 2.0 * t)

    -- 玩家可能继续移动，实时获取玩家Z
    local currentPlayerZ = G.playerZ_

    if G.rushPunishState_ == "side_chase" then
        -- 从侧面直接逼近玩家（线性插值到玩家位置）
        local startX = G.rushPunishStartPos_.x
        local startZ = G.rushPunishStartPos_.z
        -- 终点：玩家当前位置
        local endX = 0.0
        local endZ = currentPlayerZ

        G.creatureX_ = startX * (1.0 - easeT) + endX * easeT
        G.creatureZ_ = startZ * (1.0 - easeT) + endZ * easeT

    elseif G.rushPunishState_ == "behind_chase" then
        local startX = G.rushPunishStartPos_.x
        local startZ = G.rushPunishStartPos_.z
        local endZ = currentPlayerZ + 3.0  -- 终点在玩家前方3米

        if G.rushPunishVariant_ == 1 then
            -- 变体1：从正后方绕侧面到前方（半圆弧）
            -- 弧线：从 (0, playerZ-12) 绕半圆到 (0, playerZ+3)
            -- 用角度参数化：angle 从 π(后方) 到 0(前方)
            local angle = math.pi * (1.0 - easeT)
            local arcRadius = (endZ - startZ) * 0.5
            local arcCenterZ = (startZ + endZ) * 0.5
            -- 弧线X偏移：sin(angle) * 侧偏距离
            local sideOffset = 10.0 * G.creatureDir_  -- 绕行时的侧向偏移
            G.creatureX_ = math.sin(angle) * sideOffset
            G.creatureZ_ = arcCenterZ - math.cos(angle) * arcRadius

        else
            -- 变体2：从侧边弧线到正前方
            -- 贝塞尔曲线近似：从侧面 → 弧线 → 正前方
            local endX = 0.0
            -- 二次贝塞尔：P0=start, P1=控制点, P2=end
            local ctrlX = startX * 0.5  -- 控制点在侧面一半处
            local ctrlZ = endZ  -- 控制点Z在终点

            -- B(t) = (1-t)²P0 + 2(1-t)tP1 + t²P2
            local oneMinusT = 1.0 - easeT
            G.creatureX_ = oneMinusT * oneMinusT * startX + 2 * oneMinusT * easeT * ctrlX + easeT * easeT * endX
            G.creatureZ_ = oneMinusT * oneMinusT * startZ + 2 * oneMinusT * easeT * ctrlZ + easeT * easeT * endZ
        end
    end

    -- 更新生物root位置
    if G.creatureRoot_ ~= nil then
        G.creatureRoot_.position = Vector3(G.creatureX_, 0, G.creatureZ_)
    end

    -- 检查是否在追逐过程中玩家还在继续冲（5m→20m升级）
    if G.rushPunishState_ == "side_chase" and G.rushAccum_ >= G.RUSH_THRESHOLD_BEHIND then
        -- 升级为从后绕前
        G.rushPunishState_ = "behind_chase"
        G.rushPunishTimer_ = 0.0
        G.rushPunishDuration_ = 1.5 + math.random() * 1.0
        G.rushPunishVariant_ = (math.random() > 0.5) and 1 or 2

        local behindDist = 12.0
        local startZ = G.playerZ_ - behindDist
        local startX
        if G.rushPunishVariant_ == 1 then
            startX = 0.0
        else
            startX = -15.0 * G.creatureDir_
            startZ = G.playerZ_
        end

        local playerSpeedCompensation = G.PLAYER_SPEED * G.rushPunishDuration_ * 0.5
        local endZ = G.playerZ_ + playerSpeedCompensation + 3.0
        G.creatureX_ = startX
        G.creatureZ_ = startZ
        G.rushPunishStartPos_ = { x = startX, z = startZ, endZ = endZ }

        if G.creatureRoot_ ~= nil then
            G.creatureRoot_.position = Vector3(G.creatureX_, 0, G.creatureZ_)
        end

        print(string.format("[CREATURE] RUSH PUNISH UPGRADE: behind_chase variant=%d", G.rushPunishVariant_))
        return
    end

    -- 继续追踪玩家前进（惩罚期间仍然累计）
    local playerMoveNow = 0
    if input:GetKeyDown(KEY_W) or input:GetKeyDown(KEY_UP) then
        playerMoveNow = 1
    end
    if playerMoveNow == 1 then
        G.rushAccum_ = G.rushAccum_ + G.PLAYER_SPEED * dt
    end

    -- 动画结束 → 触发死亡
    if t >= 1.0 then
        G.gameDead_ = true
        G.deathTimer_ = 0.0
        G.rushPunishState_ = "none"
        G.rushAccum_ = 0.0
        G.UnlockAchievement("red_dragon")
        print("[CREATURE] Rush punishment kill!")
    end
end

-- ============================================================================
-- 遭遇状态机
-- ============================================================================

function Creature.Destroy(G)
    if G.creatureRoot_ ~= nil then
        G.creatureRoot_:Remove()
        G.creatureRoot_ = nil
        G.creatureNodes_ = {}
    end
    G.creatureState_ = "idle"
    G.rushPunishState_ = "none"
    G.rushAccum_ = 0.0

    if G.redSkyGazeAccum_ > 0 and not G.redSkyFading_ then
        G.redSkyFading_ = true
        G.redSkyFadeTimer_ = 0.0
        G.redSkyFadeDuration_ = G.redSkyGazeAccum_ * (8.0 + math.random() * 4.0)
        print(string.format("[SKY] Fade started: duration=%.1fs (gazes=%d)", G.redSkyFadeDuration_, G.redSkyGazeAccum_))
    end

    print("[CREATURE] Destroyed")
end

local function CrossingFinishDecision(G, distZ)
    local retreated = (G.playerZ_ - G.playerZAtCross_) < -3.0

    if retreated then
        G.creatureState_ = "leaving"
        print("[CREATURE] CrossingFinish: LEAVING")
    elseif distZ > G.SAFE_RETREAT_DIST then
        G.creatureState_ = "staring"
        G.stareTimer_ = 0.0
        print("[CREATURE] CrossingFinish: STARING")
    else
        G.creatureState_ = "turning"
        G.creatureTargetYaw_ = (G.creatureDir_ > 0) and 90.0 or -90.0
        G.turnElapsed_ = 0.0
        G.turnSegProgress_ = {}
        for si = 1, G.CREATURE.BODY_COUNT do
            G.turnSegProgress_[si] = 0.0
        end
        print("[CREATURE] CrossingFinish: TURNING → CHASE")
    end
end

function Creature.Spawn(G)
    G.redDragonCount_ = G.redDragonCount_ + 1
    G.supernaturalCount_ = G.supernaturalCount_ + 1

    G.creatureDir_ = (math.random() > 0.5) and 1 or -1
    G.creatureZ_ = G.playerZ_ + G.CREATURE.SPAWN_DIST_Z
    G.creatureTime_ = 0.0
    G.creatureYaw_ = 0.0
    G.creatureTargetYaw_ = 0.0

    G.creatureState_ = "blur_prelude"
    G.blurPreludeTimer_ = G.BLUR_PRELUDE_MIN + math.random() * (G.BLUR_PRELUDE_MAX - G.BLUR_PRELUDE_MIN)
    G.blurTarget_ = 0.8
    G.blurFadeSpeed_ = 0.6

    -- 血雨决定
    G.bloodRainDecided_ = true
    G.bloodRainStarted_ = false
    G.bloodRainFadeOut_ = false
    G.bloodRainSpawnElapsed_ = 0.0
    if G.redDragonCount_ >= 2 and math.random() < 0.5 then
        G.bloodRainWillHappen_ = true
        G.bloodRainStartTime_ = 2.0 + math.random() * 1.0
    else
        G.bloodRainWillHappen_ = false
    end

    print(string.format("[CREATURE] BLUR_PRELUDE: %.1fs, dir=%d, #%d, bloodRain=%s",
        G.blurPreludeTimer_, G.creatureDir_, G.redDragonCount_, tostring(G.bloodRainWillHappen_)))
end

function Creature.UpdateEncounter(G, dt)
    if G.gameDead_ or G.gameWon_ then return end

    -- 安全区：热气球飘走期间或玩家在起点后方（Z < 0）时，不生成/不推进任何超现实事件
    if G.balloonFlewAway_ then return end
    if G.playerZ_ < 0.0 and G.creatureState_ == "idle" then
        -- 玩家在负Z区域且无活跃生物，冻结计时器不生成
        return
    end

    local C = G.CREATURE

    if G.creatureState_ == "idle" then
        -- 友善NPC正在带路时，压制所有敌对刷新
        if G.fnpcRoot_ ~= nil then
            return
        end

        G.creatureSpawnTimer_ = G.creatureSpawnTimer_ - dt
        if G.creatureSpawnTimer_ <= 0 then
            -- 先决定触发哪种超自然现象
            local chosenEvent  -- "dragon" or "spheres"
            if G.SpawnMetalSpheres_ and math.random() < 0.5 then
                chosenEvent = "spheres"
            else
                chosenEvent = "dragon"
            end

            -- 10% 概率友善NPC介入驱逐（自然出场形式）
            if G.SpawnFriendlyNPC_ and math.random() < 0.10 then
                G.SpawnFriendlyNPC_(G)
                G.creatureSpawnTimer_ = 10.0 + math.random() * 10.0
            elseif chosenEvent == "spheres" then
                G.SpawnMetalSpheres_(G)
            else
                Creature.Spawn(G)
            end
        end
        return
    end

    -- 金属球事件由 MetalSpheres 模块自行更新
    if G.creatureState_ == "metal_spheres" then
        return
    end

    if G.creatureState_ == "blur_prelude" then
        -- 追踪玩家前进距离（前冲惩罚）
        local playerMove = 0
        if input:GetKeyDown(KEY_W) or input:GetKeyDown(KEY_UP) then
            playerMove = 1
        end
        if playerMove == 1 then
            G.rushAccum_ = G.rushAccum_ + G.PLAYER_SPEED * dt
        end

        -- 检查惩罚阈值（分阶段：5m侧边追逐，20m从后绕前）
        if G.rushPunishState_ == "none" and G.rushAccum_ >= G.RUSH_THRESHOLD_SIDE then
            -- 触发侧边追逐惩罚
            Creature.TriggerRushPunishment(G, "side_chase")
            return
        end

        G.blurPreludeTimer_ = G.blurPreludeTimer_ - dt
        if G.blurPreludeTimer_ <= 0 then
            G.rushAccum_ = 0.0  -- 正常流程：清零累计
            G.creatureX_ = -C.SPAWN_X * G.creatureDir_
            Creature.Create(G)
            G.creatureState_ = "entering"
            print(string.format("[CREATURE] Spawned: dir=%d, x=%.1f, z=%.1f", G.creatureDir_, G.creatureX_, G.creatureZ_))

            -- 10% 概率友善NPC从后方介入驱逐红龙
            if G.InterveneDragon_ and G.fnpcRoot_ == nil and math.random() < 0.10 then
                G.InterveneDragon_(G)
            end
        end
        return
    end

    -- 惩罚追逐动画更新
    if G.rushPunishState_ ~= "none" then
        Creature.UpdateRushPunishment(G, dt)
        return
    end

    local playerMove = 0
    if input:GetKeyDown(KEY_W) or input:GetKeyDown(KEY_UP) then
        playerMove = 1
    elseif input:GetKeyDown(KEY_S) or input:GetKeyDown(KEY_DOWN) then
        playerMove = -1
    end

    local distZ = G.creatureZ_ - G.playerZ_

    if G.creatureState_ == "entering" then
        -- 友善NPC驱逐：红龙加速逃窜
        if G.creatureFleeing_ then
            local fleeSpeed = C.MOVE_SPEED * (G.creatureFleeSpeedMult_ or 2.5)
            G.creatureX_ = G.creatureX_ + fleeSpeed * G.creatureDir_ * dt
            local totalBodyLength = (C.BODY_COUNT + 2) * C.SPACING
            if math.abs(G.creatureX_) > C.SPAWN_X + totalBodyLength then
                Creature.Destroy(G)
                G.creatureFleeing_ = nil
                G.creatureFleeSpeedMult_ = nil
                G.creatureSpawnTimer_ = 999.0  -- NPC模块会处理退场
                print("[CREATURE] Dragon fled off screen!")
            end
            return
        end

        G.creatureX_ = G.creatureX_ + C.MOVE_SPEED * G.creatureDir_ * dt
        if math.abs(G.creatureX_) < 3.0 then
            G.creatureState_ = "crossing"
            G.creatureWaitTimer_ = 0.0
            G.playerZAtCross_ = G.playerZ_
            G.playerMoveDuringCross_ = 0
            G.crossSubState_ = "walk"
            G.crossSubTimer_ = 0.0
            G.crossGazeCount_ = 0
            G.crossWalkSegIndex_ = 0
            G.crossGazeTriggeredChase_ = false
            G.crossGazeMax_ = math.min(3, 1 + G.redDragonCount_)
            print(string.format("[CREATURE] CROSSING - gazeMax=%d", G.crossGazeMax_))
        end

    elseif G.creatureState_ == "crossing" then
        -- 友善NPC驱逐：强制切换为逃窜离场
        if G.creatureFleeing_ then
            G.creatureState_ = "entering"  -- 复用entering中的flee逻辑
            return
        end

        G.crossSubTimer_ = G.crossSubTimer_ + dt

        if playerMove == -1 then
            G.playerMoveDuringCross_ = -1
        elseif playerMove == 1 then
            G.playerMoveDuringCross_ = 1
        end

        if G.crossSubState_ == "walk" then
            G.creatureX_ = G.creatureX_ + C.MOVE_SPEED * 0.3 * G.creatureDir_ * dt
            local walkDuration = G.CROSS_WALK_TIME_MIN + math.random() * (G.CROSS_WALK_TIME_MAX - G.CROSS_WALK_TIME_MIN)
            if G.crossSubTimer_ >= walkDuration then
                if G.crossGazeCount_ < G.crossGazeMax_ then
                    G.crossSubState_ = "pause_start"
                    G.crossSubTimer_ = 0.0
                else
                    CrossingFinishDecision(G, distZ)
                end
            end
            if G.crossWalkSegIndex_ == 0 and G.playerMoveDuringCross_ == -1 and G.crossSubTimer_ < 1.5 then
                G.creatureState_ = "leaving"
                print("[CREATURE] LEAVING - early retreat")
            end

        elseif G.crossSubState_ == "pause_start" then
            local t = math.min(G.crossSubTimer_ / G.CROSS_PAUSE_START_TIME, 1.0)
            G.creatureX_ = G.creatureX_ + C.MOVE_SPEED * 0.3 * (1.0 - t) * G.creatureDir_ * dt
            if G.crossSubTimer_ >= G.CROSS_PAUSE_START_TIME then
                G.crossSubState_ = "gaze"
                G.crossSubTimer_ = 0.0
                G.crossGazeTriggeredChase_ = false
                G.gazePlayerRetreated_ = false
                G.gazeEndPositions_ = {}  -- 记录凝视结束时各节位置/旋转
                -- 凝视开始时立即设置红色天空目标，让效果从凝视一开始就渐变
                G.redSkyTarget_ = math.min(1.0, (G.redSkyGazeAccum_ + 1) / G.crossGazeMax_)
            end

        elseif G.crossSubState_ == "gaze" then
            -- 动态安全距离：随 dragonCount 递增变得更严格（玩家需要退更远）
            local dynamicSafeDist = G.CROSS_GAZE_SAFE_DIST + G.redDragonCount_ * 2.0

            -- 前0.6秒：只播回头动画，不判定（让玩家看到威胁）
            -- 0.6秒后：每帧检测距离，玩家太近且未后退 → 立即追逐
            if G.crossSubTimer_ >= 0.6 and playerMove ~= -1 and distZ < dynamicSafeDist then
                G.crossGazeTriggeredChase_ = true
                G.creatureState_ = "turning"
                G.creatureTargetYaw_ = (G.creatureDir_ > 0) and 90.0 or -90.0
                G.turnElapsed_ = 0.0
                G.turnSegProgress_ = {}
                for si = 1, C.BODY_COUNT do G.turnSegProgress_[si] = 0.0 end
                G.crossGazeCount_ = G.crossGazeCount_ + 1
                G.redSkyGazeAccum_ = G.redSkyGazeAccum_ + 1
                G.redSkyTarget_ = math.min(1.0, G.redSkyGazeAccum_ / G.crossGazeMax_)
                print(string.format("[CREATURE] GAZE→CHASE (distZ=%.1f < safeDist=%.1f)", distZ, dynamicSafeDist))
                return
            end

            -- 凝视时间到 → 玩家安全（已后退或距离够远），继续过马路
            local gazeDuration = G.CROSS_GAZE_TIME_MIN + math.random() * (G.CROSS_GAZE_TIME_MAX - G.CROSS_GAZE_TIME_MIN)
            if G.crossSubTimer_ >= gazeDuration then
                G.crossGazeCount_ = G.crossGazeCount_ + 1
                G.redSkyGazeAccum_ = G.redSkyGazeAccum_ + 1
                G.redSkyTarget_ = math.min(1.0, G.redSkyGazeAccum_ / G.crossGazeMax_)
                G.crossSubState_ = "pause_end"
                G.crossSubTimer_ = 0.0
                print("[CREATURE] GAZE→SAFE (player retreated)")
            end

        elseif G.crossSubState_ == "pause_end" then
            local t = math.min(G.crossSubTimer_ / G.CROSS_PAUSE_END_TIME, 1.0)
            G.creatureX_ = G.creatureX_ + C.MOVE_SPEED * 0.3 * t * G.creatureDir_ * dt
            if G.crossSubTimer_ >= G.CROSS_PAUSE_END_TIME then
                G.crossWalkSegIndex_ = G.crossWalkSegIndex_ + 1
                if G.crossGazeCount_ >= G.crossGazeMax_ then
                    CrossingFinishDecision(G, distZ)
                else
                    G.crossSubState_ = "walk"
                    G.crossSubTimer_ = 0.0
                end
            end
        end

    elseif G.creatureState_ == "leaving" then
        G.creatureX_ = G.creatureX_ + C.MOVE_SPEED * G.creatureDir_ * dt
        if math.abs(G.creatureX_) > C.SPAWN_X * 0.7 then
            G.blurTarget_ = 0.0
            G.blurFadeSpeed_ = 0.5
        end
        -- 尾部完全离开画面才销毁（头部位置 + 整条身体链长度）
        local totalBodyLength = (C.BODY_COUNT + 2) * C.SPACING
        if math.abs(G.creatureX_) > C.SPAWN_X + totalBodyLength then
            Creature.Destroy(G)
            G.creatureSpawnTimer_ = G.SPAWN_INTERVAL_MIN + math.random() * (G.SPAWN_INTERVAL_MAX - G.SPAWN_INTERVAL_MIN)
            G.blurFadeSpeed_ = 0.25
        end

    elseif G.creatureState_ == "turning" then
        G.turnElapsed_ = G.turnElapsed_ + dt
        local totalParts = C.BODY_COUNT
        local allDone = true
        for i = 1, totalParts do
            local segStart = (i - 1) * G.TURN_SEG_DELAY
            local localT = (G.turnElapsed_ - segStart) / G.TURN_SEG_DURATION
            localT = math.max(0.0, math.min(1.0, localT))
            G.turnSegProgress_[i] = localT * localT * (3.0 - 2.0 * localT)
            if G.turnSegProgress_[i] < 1.0 then allDone = false end
        end
        if allDone then
            G.creatureYaw_ = G.creatureTargetYaw_
            G.approachBaseX_ = G.creatureX_
            G.approachWanderPhase_ = math.random() * math.pi * 2
            G.approachWanderAmp_ = G.APPROACH_WANDER_AMP_MIN + math.random() * (G.APPROACH_WANDER_AMP_MAX - G.APPROACH_WANDER_AMP_MIN)
            G.approachBlendT_ = 1.0
            G.creatureState_ = "approaching"
            print(string.format("[CREATURE] APPROACHING - baseX=%.1f", G.approachBaseX_))
        end

    elseif G.creatureState_ == "approaching" then
        G.creatureZ_ = G.creatureZ_ - C.APPROACH_SPEED * dt
        local progress = 1.0 - math.max(0, (G.creatureZ_ - G.playerZ_) / C.SPAWN_DIST_Z)
        local driftX = G.approachBaseX_ * (1.0 - progress * 0.7)
        G.approachWanderPhase_ = G.approachWanderPhase_ + dt * 2.0
        local wobble = math.sin(G.approachWanderPhase_) * 0.25 + math.sin(G.approachWanderPhase_ * 1.7 + 1.3) * 0.12
        G.creatureX_ = math.max(-G.ROAD_HALF_WIDTH, math.min(G.ROAD_HALF_WIDTH, driftX + wobble))
        distZ = G.creatureZ_ - G.playerZ_
        if distZ <= G.KILL_DIST then
            G.creatureState_ = "killing"
            print("[CREATURE] KILLING")
        end

    elseif G.creatureState_ == "staring" then
        G.stareTimer_ = G.stareTimer_ + dt
        if playerMove == 1 then
            G.creatureState_ = "killing"
            G.blurTarget_ = 0.0
            G.blurFadeSpeed_ = 2.0
            return
        end
        if G.stareTimer_ >= G.STARE_DURATION then
            G.creatureState_ = "exiting"
        end

    elseif G.creatureState_ == "exiting" then
        G.creatureX_ = G.creatureX_ + C.MOVE_SPEED * 1.5 * G.creatureDir_ * dt
        G.blurTarget_ = 0.0
        G.blurFadeSpeed_ = 0.4
        if playerMove == 1 then
            G.creatureState_ = "killing"
            G.blurTarget_ = 0.0
            G.blurFadeSpeed_ = 2.0
            return
        end
        -- 尾部完全离开画面才销毁
        local totalBodyLength = (C.BODY_COUNT + 2) * C.SPACING
        if math.abs(G.creatureX_) > C.SPAWN_X + totalBodyLength then
            Creature.Destroy(G)
            G.creatureSpawnTimer_ = G.SPAWN_INTERVAL_MIN + math.random() * (G.SPAWN_INTERVAL_MAX - G.SPAWN_INTERVAL_MIN)
            G.blurFadeSpeed_ = 0.25
        end

    elseif G.creatureState_ == "killing" then
        G.creatureZ_ = G.creatureZ_ - C.APPROACH_SPEED * 1.3 * dt
        distZ = G.creatureZ_ - G.playerZ_
        if distZ <= 1.5 then
            G.gameDead_ = true
            G.deathTimer_ = 0.0
            G.UnlockAchievement("red_dragon")
            print("[CREATURE] Player killed!")
        end
    end
end

return Creature

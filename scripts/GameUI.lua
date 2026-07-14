-- ============================================================================
-- GameUI.lua - 所有NanoVG UI绘制函数
-- ============================================================================

local GameUI = {}

function GameUI.DrawStartScreen(vg, w, h)
    local cx = w / 2
    local cy = h / 2

    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 160))
    nvgFill(vg)

    nvgFontFace(vg, "art")
    nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFontSize(vg, 32)
    nvgFillColor(vg, nvgRGBA(220, 220, 220, 230))
    nvgText(vg, cx, cy - 16, "Click to Start")

    nvgFontSize(vg, 14)
    nvgFillColor(vg, nvgRGBA(140, 140, 140, 180))
    nvgText(vg, cx, cy + 20, "如果视线模糊，请后退")
end

function GameUI.DrawDeathScreen(vg, w, h, deathTimer)
    local fadeT = math.min(deathTimer / 1.5, 1.0)
    local alpha = math.floor(fadeT * 255)
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, alpha))
    nvgFill(vg)
end

function GameUI.DrawBoardPrompt(vg, w, h)
    nvgFontFace(vg, "art")
    nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFontSize(vg, 18)
    nvgFillColor(vg, nvgRGBA(220, 220, 200, 220))
    nvgText(vg, w / 2, h * 0.75, "按 E 登上热气球")
end

function GameUI.DrawWinScreen(vg, w, h)
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 180))
    nvgFill(vg)

    nvgFontFace(vg, "art")
    nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFontSize(vg, 36)
    nvgFillColor(vg, nvgRGBA(220, 220, 220, 240))
    nvgText(vg, w / 2, h / 2 - 20, "你逃出来了")

    nvgFontSize(vg, 14)
    nvgFillColor(vg, nvgRGBA(140, 140, 140, 180))
    nvgText(vg, w / 2, h / 2 + 20, "视线终于清晰了...")
end

function GameUI.DrawRestartFade(vg, w, h, timer)
    local fadeT = math.min(timer / 1.5, 1.0)
    local alpha = math.floor(fadeT * 255)
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, alpha))
    nvgFill(vg)
end

function GameUI.DrawPauseOverlay(vg, w, h)
    local cx = w / 2
    local cy = h / 2

    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 160))
    nvgFill(vg)

    nvgFontFace(vg, "art")
    nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFontSize(vg, 32)
    nvgFillColor(vg, nvgRGBA(220, 220, 220, 230))
    nvgText(vg, cx, cy - 16, "Click to Continue")

    nvgFontSize(vg, 14)
    nvgFillColor(vg, nvgRGBA(140, 140, 140, 180))
    nvgText(vg, cx, cy + 20, "如果视线模糊，请后退")
end

function GameUI.DrawAchievementPanel(vg, w, h, G)
    local cx = w / 2
    local cy = h / 2

    local fadeAlpha = 1.0
    if G.achievementFading_ then
        local t = G.achievementFadeTimer_ / G.ACHIEVEMENT_FADE_DURATION
        if G.achievementFadeIn_ then
            fadeAlpha = t
        else
            fadeAlpha = 1.0 - t
        end
    end
    local globalAlpha = math.floor(fadeAlpha * 255)

    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, w, h)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, math.floor(fadeAlpha * 255)))
    nvgFill(vg)

    local unlocked = G.GetUnlockedCount()
    local total = #G.achievements_

    -- 两列布局参数
    local iconSize = 48
    local cardH = 60
    local cardW = math.min(260, (w - 60) / 2)
    local cardGap = 10
    local colGap = 14
    local iconMargin = 6
    local textPadL = iconMargin + iconSize + 10

    local cols = 2
    local rows = math.ceil(total / cols)
    local totalW = cardW * cols + colGap * (cols - 1)
    local totalH = rows * (cardH + cardGap) - cardGap
    local titleGap = 36  -- 标题和卡片之间的间距

    -- 整体（标题+卡片）垂直居中
    local blockH = 20 + titleGap + totalH  -- 20 = 标题字号高度
    local blockTop = cy - blockH / 2
    local titleY = blockTop + 10
    local startX = cx - totalW / 2
    local startY = titleY + titleGap

    nvgFontFace(vg, "art")
    nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFontSize(vg, 20)
    nvgFillColor(vg, nvgRGBA(200, 200, 200, globalAlpha))
    nvgText(vg, cx, titleY, string.format("成就  %d / %d", unlocked, total))

    for i, ach in ipairs(G.achievements_) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local x = startX + col * (cardW + colGap)
        local y = startY + row * (cardH + cardGap)

        nvgBeginPath(vg)
        nvgRect(vg, x, y, cardW, cardH)
        nvgFillColor(vg, nvgRGBA(20, 20, 20, math.floor(fadeAlpha * 230)))
        nvgFill(vg)

        nvgBeginPath(vg)
        nvgRect(vg, x, y, cardW, cardH)
        nvgStrokeColor(vg, nvgRGBA(140, 140, 140, globalAlpha))
        nvgStrokeWidth(vg, 2)
        nvgStroke(vg)

        local iconX = x + iconMargin
        local iconY = y + (cardH - iconSize) / 2

        nvgBeginPath(vg)
        nvgRect(vg, iconX, iconY, iconSize, iconSize)
        nvgFillColor(vg, nvgRGBA(12, 12, 12, math.floor(fadeAlpha * 240)))
        nvgFill(vg)

        if ach.unlocked then
            local handle = G.achIconHandles_[ach.id]
            if handle == nil and ach.icon and ach.icon ~= "" then
                handle = nvgCreateImage(vg, ach.icon, 0)
                G.achIconHandles_[ach.id] = handle
            end
            if handle and handle > 0 then
                local imgPaint = nvgImagePattern(vg, iconX, iconY, iconSize, iconSize, 0, handle, fadeAlpha)
                nvgBeginPath(vg)
                nvgRect(vg, iconX, iconY, iconSize, iconSize)
                nvgFillPaint(vg, imgPaint)
                nvgFill(vg)
            else
                nvgFontFace(vg, "art")
                nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
                nvgFontSize(vg, 26)
                nvgFillColor(vg, nvgRGBA(220, 220, 220, globalAlpha))
                nvgText(vg, iconX + iconSize / 2, iconY + iconSize / 2, "★")
            end

            nvgBeginPath(vg)
            nvgRect(vg, iconX, iconY, iconSize, iconSize)
            nvgStrokeColor(vg, nvgRGBA(140, 140, 140, globalAlpha))
            nvgStrokeWidth(vg, 2)
            nvgStroke(vg)

            nvgFontFace(vg, "art")
            nvgTextAlign(vg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
            nvgFontSize(vg, 14)
            nvgFillColor(vg, nvgRGBA(220, 220, 220, globalAlpha))
            nvgText(vg, x + textPadL, y + 10, ach.name)

            nvgFontFace(vg, "sans")
            nvgFontSize(vg, 11)
            nvgFillColor(vg, nvgRGBA(150, 150, 150, math.floor(fadeAlpha * 200)))
            nvgText(vg, x + textPadL, y + 28, ach.desc1)
            nvgText(vg, x + textPadL, y + 44, ach.desc2)
        else
            nvgFontFace(vg, "sans")
            nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgFontSize(vg, 24)
            nvgFillColor(vg, nvgRGBA(80, 80, 80, math.floor(fadeAlpha * 180)))
            nvgText(vg, iconX + iconSize / 2, iconY + iconSize / 2, "?")

            nvgBeginPath(vg)
            nvgRect(vg, iconX, iconY, iconSize, iconSize)
            nvgStrokeColor(vg, nvgRGBA(70, 70, 70, math.floor(fadeAlpha * 160)))
            nvgStrokeWidth(vg, 2)
            nvgStroke(vg)

            nvgFontFace(vg, "art")
            nvgTextAlign(vg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)
            nvgFontSize(vg, 14)
            nvgFillColor(vg, nvgRGBA(80, 80, 80, math.floor(fadeAlpha * 180)))
            nvgText(vg, x + textPadL, y + 10, "???")

            nvgFontFace(vg, "sans")
            nvgFontSize(vg, 11)
            nvgFillColor(vg, nvgRGBA(70, 70, 70, math.floor(fadeAlpha * 160)))
            nvgText(vg, x + textPadL, y + 28, "等待解锁。")
            nvgText(vg, x + textPadL, y + 44, "")
        end
    end

    nvgFontFace(vg, "sans")
    nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFontSize(vg, 12)
    nvgFillColor(vg, nvgRGBA(120, 120, 120, math.floor(fadeAlpha * 160)))
    nvgText(vg, cx, h - 40, "点击任意处关闭")
end

-- ============================================================================
-- 成就解锁弹窗（右上角，像素风格）
-- ============================================================================
function GameUI.DrawAchievementPopup(vg, w, h, G)
    if not G.achPopup_ then return end

    local popup = G.achPopup_
    local timer = popup.timer
    local fadeIn = G.ACH_POPUP_FADE_IN
    local fadeOut = G.ACH_POPUP_FADE_OUT
    local duration = G.ACH_POPUP_DURATION

    -- 计算 alpha（淡入→保持→淡出）
    local alpha = 1.0
    if timer < fadeIn then
        alpha = timer / fadeIn
    elseif timer > duration - fadeOut then
        alpha = (duration - timer) / fadeOut
    end
    alpha = math.max(0, math.min(1, alpha))
    local globalAlpha = math.floor(alpha * 255)
    if globalAlpha <= 0 then return end

    -- 滑入动画（从右侧滑入）
    local slideOffset = 0
    if timer < fadeIn then
        slideOffset = (1.0 - timer / fadeIn) * 30
    end

    -- 弹窗尺寸与位置（右上角）
    local popW = 200
    local popH = 52
    local margin = 12
    local px = w - popW - margin + slideOffset
    local py = margin

    -- 背景（深色，像素风 2px 边框）
    nvgBeginPath(vg)
    nvgRect(vg, px, py, popW, popH)
    nvgFillColor(vg, nvgRGBA(16, 16, 16, math.floor(alpha * 240)))
    nvgFill(vg)

    -- 边框
    nvgBeginPath(vg)
    nvgRect(vg, px, py, popW, popH)
    nvgStrokeColor(vg, nvgRGBA(140, 140, 140, globalAlpha))
    nvgStrokeWidth(vg, 2)
    nvgStroke(vg)

    -- 左侧图标区域
    local iconSize = 36
    local iconX = px + 8
    local iconY = py + (popH - iconSize) / 2

    -- 图标背景+边框
    nvgBeginPath(vg)
    nvgRect(vg, iconX, iconY, iconSize, iconSize)
    nvgFillColor(vg, nvgRGBA(8, 8, 8, math.floor(alpha * 240)))
    nvgFill(vg)

    -- 图标图片
    local handle = G.achIconHandles_[popup.name]
    if handle == nil and popup.icon and popup.icon ~= "" then
        handle = nvgCreateImage(vg, popup.icon, 0)
        G.achIconHandles_[popup.name] = handle
    end
    if handle and handle > 0 then
        local imgPaint = nvgImagePattern(vg, iconX, iconY, iconSize, iconSize, 0, handle, alpha)
        nvgBeginPath(vg)
        nvgRect(vg, iconX, iconY, iconSize, iconSize)
        nvgFillPaint(vg, imgPaint)
        nvgFill(vg)
    end

    -- 图标边框
    nvgBeginPath(vg)
    nvgRect(vg, iconX, iconY, iconSize, iconSize)
    nvgStrokeColor(vg, nvgRGBA(100, 100, 100, globalAlpha))
    nvgStrokeWidth(vg, 2)
    nvgStroke(vg)

    -- 右侧文字
    local textX = iconX + iconSize + 10
    nvgFontFace(vg, "art")
    nvgTextAlign(vg, NVG_ALIGN_LEFT + NVG_ALIGN_TOP)

    -- "成就解锁" 小标题
    nvgFontSize(vg, 10)
    nvgFillColor(vg, nvgRGBA(160, 160, 160, math.floor(alpha * 180)))
    nvgText(vg, textX, py + 10, "成就解锁")

    -- 成就名称
    nvgFontSize(vg, 14)
    nvgFillColor(vg, nvgRGBA(220, 220, 220, globalAlpha))
    nvgText(vg, textX, py + 28, popup.name)
end

return GameUI

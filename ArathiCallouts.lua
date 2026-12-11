local _, ns = ...

local rowHeight = 26
local fields = {
    [529] = {
        feature = "arathiCalloutButtons", title = "Анонсы Арати",
        points = {
            { code = "ST", label = "Конюшни", icon = 37 },
            { code = "GM", label = "Золотой рудник", icon = 17 },
            { code = "FARM", label = "Ферма", icon = 34 },
            { code = "BS", label = "Кузница", icon = 27 },
            { code = "LM", label = "Лесопилка", icon = 24 },
        },
    },
    [2997] = {
        feature = "darkspearCalloutButtons", title = "Анонсы Чёрного Копья",
        -- The point order follows slots 2–5 of the Alliance half of widget 7860.
        points = {
            { code = "ruins", label = "ruins", atlas = "di_capPts-leftIcon2-state1" },
            { code = "camp", label = "camp", atlas = "di_capPts-leftIcon3-state1" },
            { code = "tower", label = "tower", atlas = "di_capPts-leftIcon4-state1" },
            { code = "cove", label = "cove", atlas = "di_capPts-leftIcon5-state1" },
        },
    },
}

function ns.GetBattleCalloutMap(map)
    local field = fields[map]
    if field and ns.Enabled(field.feature) then return map end
end

function ns.GetBattleCalloutHeight(map)
    return #fields[map].points * rowHeight
end

local calls = {
    { icon = "Interface\\Icons\\ability_stealth", format = "invis inc on %s" },
    { caption = "2", format = "2 inc on %s!" },
    { caption = "3", format = "3 inc on %s!" },
    { caption = "4+", format = "Big inc on %s!!" },
}
local buttons, buttonMap, clickShield, timerPanel, panelOffset, positionQueued
local activeMap, visibleRows
local buttonFrames = {}
local positioned = false
local function ShowCalloutTooltip(self)
    if not timerPanel or not timerPanel:IsVisible() then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("В чат поля боя")
    GameTooltip:AddLine(self.callout, 1, 1, 1)
    ns.StyleTooltipLines(GameTooltip)
    GameTooltip:Show()
end

local function SetTooltip(button, call, point)
    button.callout = call.format:format(point.code)
    button:SetMotionScriptsWhileDisabled(true)
    button:SetScript("OnEnter", ShowCalloutTooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)
end

local function AnchorButton(button, row, column)
    button:SetSize(32, 22)
    button:SetPoint("TOPLEFT", 142 + (column - 1) * 35, -(row - 1) * rowHeight - 1)
end

local function CreateCalloutRows(panel, map)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetSize(284, ns.GetBattleCalloutHeight(map))
    frame.controls = {}
    for row, point in ipairs(fields[map].points) do
        local y = -(row - 1) * rowHeight
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("TOPLEFT", 0, y - 3)
        if point.icon then
            icon:SetTexture(136441)
            icon:SetTexCoord(C_Minimap.GetPOITextureCoords(point.icon))
        elseif C_Texture.GetAtlasInfo(point.atlas) then
            icon:SetAtlas(point.atlas)
        else
            icon:SetTexture(134420)
        end
        icon:SetDesaturated(true)
        local title = ns.CreateText(frame, nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("LEFT", icon, "RIGHT", 5, 0)
        title:SetText(point.label)
        for column, call in ipairs(calls) do
            local button = ns.CreateTextButton(frame, "UIPanelButtonTemplate")
            AnchorButton(button, row, column)
            SetTooltip(button, call, point)
            frame.controls[#frame.controls + 1] = button
            if call.icon then
                local texture = button:CreateTexture(nil, "ARTWORK")
                texture:SetSize(17, 17)
                texture:SetPoint("CENTER")
                texture:SetTexture(call.icon)
                button.calloutIcon = texture
            else
                button:SetText(call.caption)
            end
        end
    end
    return frame
end

local function CreateClickTargets(map)
    -- The visible rows can move with the timers without making the timer panel protected in combat.
    local frame = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    frame:SetSize(284, ns.GetBattleCalloutHeight(map))
    frame:SetFrameStrata("FULLSCREEN")
    frame:Hide()
    frame.controls = {}
    for row, point in ipairs(fields[map].points) do
        for column, call in ipairs(calls) do
            local button = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
            AnchorButton(button, row, column)
            SetTooltip(button, call, point)
            button:EnableMouse(true)
            button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
            button:SetAttribute("type", "macro")
            button:SetAttribute("macrotext", "/i " .. button.callout)
            frame.controls[#frame.controls + 1] = button
        end
    end
    -- A player can dismiss the protected targets before combat ends.
    local dismiss = CreateFrame("Button", nil, frame, "SecureHandlerClickTemplate")
    dismiss:SetPoint("TOPLEFT", 142, 0)
    dismiss:SetSize(137, ns.GetBattleCalloutHeight(map))
    dismiss:SetFrameLevel(frame.controls[1]:GetFrameLevel() + 1)
    dismiss:EnableMouse(true)
    dismiss:RegisterForClicks("RightButtonUp")
    dismiss:SetPassThroughButtons("LeftButton")
    dismiss:SetMouseMotionEnabled(false)
    dismiss:SetAttribute("_onclick", "self:GetParent():Hide()")
    frame:SetScript("OnHide", function(self)
        if self ~= buttons or self:IsShown() then return end
        positioned = false
        if clickShield then clickShield:Hide() end
    end)
    return frame
end

local function UpdateCalloutAppearance(canSend)
    if clickShield then
        local pendingClose = positioned and not (visibleRows and visibleRows:IsVisible() and buttonMap == activeMap)
        clickShield.notice:SetShown(pendingClose)
        clickShield.playing:SetShown(canSend)
        clickShield.waiting:SetShown(positioned and not pendingClose and not canSend)
        clickShield:SetShown(positioned)
    end
    if not visibleRows then
        if buttons then
            for _, target in ipairs(buttons.controls) do
                if GameTooltip:IsOwned(target) then GameTooltip:Hide(); break end
            end
        end
        return
    end
    for i, button in ipairs(visibleRows.controls) do
        button:SetEnabled(canSend)
        if button.calloutIcon then button.calloutIcon:SetDesaturated(not canSend) end
        if GameTooltip:IsOwned(button) then ShowCalloutTooltip(button) end
        local target = buttonMap == activeMap and buttons and buttons.controls[i]
        if target and GameTooltip:IsOwned(target) then ShowCalloutTooltip(target) end
    end
end

local function PositionButtons()
    if not timerPanel and not buttons then return end
    local state = C_PvP and C_PvP.GetActiveMatchState and ns.Number(C_PvP.GetActiveMatchState())
    local canSend = timerPanel ~= nil and timerPanel:IsVisible() and state == 3
    if InCombatLockdown() then
        UpdateCalloutAppearance(canSend and positioned and buttonMap == activeMap)
        return
    end
    if not timerPanel or not timerPanel:IsVisible() then
        if buttons then buttons:Hide() end
        positioned = false
        UpdateCalloutAppearance(false)
        return
    end
    local left, top, scale = timerPanel:GetLeft(), timerPanel:GetTop(), timerPanel:GetEffectiveScale()
    if not left or not top then
        if buttons then buttons:Hide() end
        positioned = false
        UpdateCalloutAppearance(false)
        return false
    end
    if buttonMap ~= activeMap then
        if buttons then buttons:Hide() end
        buttonFrames[activeMap] = buttonFrames[activeMap] or CreateClickTargets(activeMap)
        buttons, buttonMap = buttonFrames[activeMap], activeMap
    end
    if not clickShield then
        -- Route left clicks to callouts during play and right clicks to dismissal during combat cleanup.
        clickShield = CreateFrame("Frame", nil, UIParent)
        clickShield:SetFrameStrata("FULLSCREEN_DIALOG")
        local function ClickLayer(passButton)
            local layer = CreateFrame("Frame", nil, clickShield)
            layer:SetAllPoints()
            layer:SetMouseClickEnabled(true)
            layer:SetMouseMotionEnabled(false)
            if passButton then layer:SetPassThroughButtons(passButton) end
            return layer
        end
        clickShield.playing = ClickLayer("LeftButton")
        clickShield.waiting = ClickLayer()
        local notice = ClickLayer("RightButton")
        local background = notice:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0.08, 0.08, 0.08, 0.95)
        local label = ns.CreateText(notice, nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("CENTER")
        clickShield.label = label
        clickShield.notice = notice
    end
    clickShield:SetSize(137, ns.GetBattleCalloutHeight(activeMap))
    clickShield.label:SetText(fields[activeMap].title .. "\nПКМ - закрыть")
    local parentScale = UIParent:GetEffectiveScale() / scale
    local x = left - (UIParent:GetLeft() or 0) * parentScale + 12
    local y = top - (UIParent:GetBottom() or 0) * parentScale - panelOffset
    buttons:SetScale(1 / parentScale)
    buttons:ClearAllPoints()
    buttons:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    clickShield:SetScale(1 / parentScale)
    clickShield:ClearAllPoints()
    clickShield:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x + 142, y)
    positioned = true
    UpdateCalloutAppearance(canSend)
    buttons:Show()
end

function ns.PositionBattleCallouts(panel, offset, map)
    if visibleRows and (timerPanel ~= panel or activeMap ~= map) then visibleRows:Hide() end
    timerPanel, panelOffset, activeMap = panel, offset, panel and map
    visibleRows = nil
    if panel then
        panel.calloutRows = panel.calloutRows or {}
        panel.calloutRows[map] = panel.calloutRows[map] or CreateCalloutRows(panel, map)
        visibleRows = panel.calloutRows[map]
        visibleRows:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -offset)
        visibleRows:Show()
    end
    if PositionButtons() == false and not positionQueued then
        positionQueued = true
        C_Timer.After(0, function()
            positionQueued = nil
            PositionButtons()
        end)
    end
end

function ns.BattleCalloutsLocked()
    return InCombatLockdown() and positioned
end

ns.AddSetting(fields[529].feature, "Арати: кнопки анонсов", function() ns.SyncBattleTimers() end,
    true, "pvp", { icon = function() return ns.GetBattlefieldCurrencyIcon(529) end,
        tooltip = "Показывает пять точек над таймерами. Нажатие отправляет указанный текст в чат поля боя." })
ns.AddSetting(fields[2997].feature, "Острова Чёрного Копья: кнопки анонсов", function() ns.SyncBattleTimers() end,
    true, "pvp", { icon = function() return ns.GetBattlefieldCurrencyIcon(2997) end, wrapTitle = true,
        tooltip = "Показывает четыре точки над таймерами. Нажатие отправляет указанный текст в чат поля боя." })
ns.On("PVP_MATCH_ACTIVE", PositionButtons)
ns.On("PVP_MATCH_STATE_CHANGED", PositionButtons)
ns.On("PLAYER_REGEN_ENABLED", PositionButtons)

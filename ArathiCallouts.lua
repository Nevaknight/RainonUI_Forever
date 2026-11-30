local _, ns = ...

local buttonFeature = "arathiCalloutButtons"
local rowHeight = 26
ns.ArathiCalloutPoints = {
    { code = "ST", label = "Конюшни", icon = 37 },
    { code = "GM", label = "Золотой рудник", icon = 17 },
    { code = "FARM", label = "Ферма", icon = 34 },
    { code = "BS", label = "Кузница", icon = 27 },
    { code = "LM", label = "Лесопилка", icon = 24 },
}
ns.ArathiCalloutHeight = #ns.ArathiCalloutPoints * rowHeight

local calls = {
    { icon = "Interface\\Icons\\ability_stealth", format = "invis inc on %s" },
    { caption = "2", format = "2 inc on %s!" },
    { caption = "3", format = "3 inc on %s!" },
    { caption = "4+", format = "Big inc on %s!!" },
}
local buttons, clickShield, timerPanel, panelOffset, positionQueued
local positioned = false
local function ShowCalloutTooltip(self)
    if not timerPanel or not timerPanel:IsVisible() then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("В чат поля боя")
    GameTooltip:AddLine(self.callout, 1, 1, 1)
    ns.StyleTooltipLines(GameTooltip)
    GameTooltip:Show()
end

local function SetTooltip(button, call, row)
    button.callout = call.format:format(ns.ArathiCalloutPoints[row].code)
    button:SetMotionScriptsWhileDisabled(true)
    button:SetScript("OnEnter", ShowCalloutTooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)
end

local function AnchorButton(button, row, column)
    button:SetSize(32, 22)
    button:SetPoint("TOPLEFT", 142 + (column - 1) * 35, -(row - 1) * rowHeight - 1)
end

local function CreateCalloutRows(panel)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetSize(284, ns.ArathiCalloutHeight)
    frame.controls = {}
    for row, point in ipairs(ns.ArathiCalloutPoints) do
        local y = -(row - 1) * rowHeight
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("TOPLEFT", 0, y - 3)
        icon:SetTexture(136441)
        icon:SetTexCoord(C_Minimap.GetPOITextureCoords(point.icon))
        icon:SetDesaturated(true)
        local title = ns.CreateText(frame, nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("LEFT", icon, "RIGHT", 5, 0)
        title:SetText(point.label)
        for column, call in ipairs(calls) do
            local button = ns.CreateTextButton(frame, "UIPanelButtonTemplate")
            AnchorButton(button, row, column)
            SetTooltip(button, call, row)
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

local function CreateClickTargets()
    -- The visible rows can move with the timers without making the timer panel protected in combat.
    local frame = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    frame:SetSize(284, ns.ArathiCalloutHeight)
    frame:SetFrameStrata("FULLSCREEN")
    frame:Hide()
    frame.controls = {}
    for row in ipairs(ns.ArathiCalloutPoints) do
        for column, call in ipairs(calls) do
            local button = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
            AnchorButton(button, row, column)
            SetTooltip(button, call, row)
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
    dismiss:SetSize(137, ns.ArathiCalloutHeight)
    dismiss:SetFrameLevel(frame.controls[1]:GetFrameLevel() + 1)
    dismiss:EnableMouse(true)
    dismiss:RegisterForClicks("RightButtonUp")
    dismiss:SetPassThroughButtons("LeftButton")
    dismiss:SetMouseMotionEnabled(false)
    dismiss:SetAttribute("_onclick", "self:GetParent():Hide()")
    frame:SetScript("OnHide", function(self)
        if self:IsShown() then return end
        positioned = false
        if clickShield then clickShield:Hide() end
    end)
    return frame
end

local function UpdateCalloutAppearance(canSend)
    if clickShield then
        local pendingClose = positioned and not (timerPanel and timerPanel:IsVisible())
        clickShield.notice:SetShown(pendingClose)
        clickShield.playing:SetShown(canSend)
        clickShield.waiting:SetShown(positioned and not pendingClose and not canSend)
        clickShield:SetShown(positioned)
    end
    if not timerPanel then
        if buttons then
            for _, target in ipairs(buttons.controls) do
                if GameTooltip:IsOwned(target) then GameTooltip:Hide(); break end
            end
        end
        return
    end
    for i, button in ipairs(timerPanel.arathiRows.controls) do
        button:SetEnabled(canSend)
        if button.calloutIcon then button.calloutIcon:SetDesaturated(not canSend) end
        if GameTooltip:IsOwned(button) then ShowCalloutTooltip(button) end
        local target = buttons and buttons.controls[i]
        if target and GameTooltip:IsOwned(target) then ShowCalloutTooltip(target) end
    end
end

local function PositionButtons()
    if not timerPanel and not buttons then return end
    local state = C_PvP and C_PvP.GetActiveMatchState and ns.Number(C_PvP.GetActiveMatchState())
    local canSend = timerPanel ~= nil and timerPanel:IsVisible() and state == 3
    if InCombatLockdown() then
        UpdateCalloutAppearance(canSend and positioned)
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
    if not buttons then
        buttons = CreateClickTargets()
        -- Route left clicks to callouts during play and right clicks to dismissal during combat cleanup.
        clickShield = CreateFrame("Frame", nil, UIParent)
        clickShield:SetFrameStrata("FULLSCREEN_DIALOG")
        clickShield:SetSize(137, ns.ArathiCalloutHeight)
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
        label:SetText("Анонсы Арати\nПКМ - закрыть")
        clickShield.notice = notice
    end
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

function ns.PositionArathiCallouts(panel, offset)
    if timerPanel and timerPanel ~= panel then timerPanel.arathiRows:Hide() end
    timerPanel, panelOffset = panel, offset
    if panel then
        panel.arathiRows = panel.arathiRows or CreateCalloutRows(panel)
        panel.arathiRows:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -offset)
        panel.arathiRows:Show()
    end
    if PositionButtons() == false and not positionQueued then
        positionQueued = true
        C_Timer.After(0, function()
            positionQueued = nil
            PositionButtons()
        end)
    end
end

function ns.ArathiCalloutsLocked()
    return InCombatLockdown() and positioned
end

ns.AddSetting(buttonFeature, "Арати: кнопки анонсов", function() ns.SyncBattleTimers() end,
    true, "pvp", { icon = 135650, tooltip = "Показывает пять точек над таймерами. Нажатие отправляет указанный текст в чат поля боя." })
ns.On("PVP_MATCH_ACTIVE", PositionButtons)
ns.On("PVP_MATCH_STATE_CHANGED", PositionButtons)
ns.On("PLAYER_REGEN_ENABLED", PositionButtons)

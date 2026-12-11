local _, ns = ...

local setting = "warsongFlagCarriers"
local barHeight, factionHeight, gap = 25, 17, 18
local rowHeight = barHeight + factionHeight
local units = {"arena1", "arena2"}
local factions = {
    Alliance = {"Альянс", .39, .68, 1},
    Horde = {"Орда", 1, .34, .31},
}
local classTexture = "Interface\\TargetingFrame\\UI-Classes-Circles"
local flagIcon = 134420
local stockParent, stockContainer, stockParking, stockPoints
local scores, scoresByGUID, factionTextures = {}, {}, {}
local visual, monitor, hasCarrier

ns.WarsongCarrierHeight = rowHeight

local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function PaintClass(row, class, stockPortrait)
    local coords = not IsSecret(class) and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        row.icon:SetTexture(classTexture)
        row.icon:SetTexCoord(unpack(coords))
        return
    end
    if stockPortrait then
        local texture = stockPortrait:GetTextureFileID()
        if not IsSecret(texture) and (not texture or texture == 0) then texture = stockPortrait:GetTexture() end
        if IsSecret(texture) or texture then
            local left, top, _, bottom, right = stockPortrait:GetTexCoord()
            -- Blizzard uses a rectangular crop in the class sheet. Forward its coordinates as display data.
            if IsSecret(left) or IsSecret(top) or IsSecret(bottom) or IsSecret(right)
                or (left and (left ~= 0 or right ~= 1 or top ~= 0 or bottom ~= 1)) then
                row.icon:SetTexture(texture)
                row.icon:SetTexCoord(left, right, top, bottom)
                return
            end
        end
    end
    row.icon:SetTexture(flagIcon)
    row.icon:SetTexCoord(0, 1, 0, 1)
end

local function BuildAppearance(row)
    row.faction = ns.CreateText(row, nil, "OVERLAY", "GameFontHighlight")
    ns.ApplyUIFont(row.faction, 12, "OUTLINE")
    row.faction:SetPoint("TOPLEFT", 2, -1)
    local bar = CreateFrame("StatusBar", nil, row)
    bar:SetPoint("TOPLEFT", 0, -factionHeight)
    bar:SetPoint("BOTTOMRIGHT")
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(.22, .55, .28)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:EnableMouse(false)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(.22, .09, .07, 1)
    row.bar = bar
    row.icon = bar:CreateTexture(nil, "OVERLAY")
    row.icon:SetSize(19, 19)
    row.icon:SetPoint("LEFT", 3, 0)
    row.name = ns.CreateText(bar, nil, "OVERLAY", "GameFontHighlight")
    ns.ApplyUIFont(row.name, 13, "OUTLINE")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetPoint("RIGHT", bar, "RIGHT", -5, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
end

local function HasName(name)
    return IsSecret(name) or (type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT)
end

local function PaintFaction(row, faction)
    local color = factions[faction]
    row.faction:SetText(color and color[1] or "")
    if color then row.faction:SetTextColor(color[2], color[3], color[4]) end
end

local function ReadScores()
    wipe(scores)
    wipe(scoresByGUID)
    if not (GetNumBattlefieldScores and C_PvP and C_PvP.GetScoreInfo) then return end
    local count = ns.Number(GetNumBattlefieldScores()) or 0
    for i = 1, count do
        local score = C_PvP.GetScoreInfo(i)
        local name, class = score and score.name, score and score.classToken
        if not IsSecret(name) and HasName(name) then
            local team = ns.Number(score.faction)
            local entry = {
                class = not IsSecret(class) and class or nil,
                faction = team == 1 and "Alliance" or (team == 0 and "Horde" or nil),
            }
            local guid = score.guid
            if not IsSecret(guid) and type(guid) == "string" then scoresByGUID[guid] = entry end
            scores[name] = entry
            local short = name:match("^([^-]+)")
            if short and short ~= name then
                local previous = scores[short]
                if previous == nil then
                    scores[short] = entry
                else
                    scores[short] = false
                end
            end
        end
    end
end

local function UpdateAppearance(holder)
    local present = false
    for i, row in ipairs(holder.rows) do
        local unit = units[i]
        local stock = _G["ArenaEnemyMatchFrame" .. i]
        if stock then
            local shown = not stock:IsForbidden() and stock:IsShown()
            if IsSecret(shown) or not shown then stock = nil end
        end
        local guid = UnitGUID(unit)
        local exists = not IsSecret(guid) and type(guid) == "string" and guid ~= ""
        local show = row:IsVisible()
        if IsSecret(show) then show = stock ~= nil or exists end
        if show then
            present = true
            local selected = UnitIsUnit(unit, "target")
            if IsSecret(selected) and row.selected.SetAlphaFromBoolean then
                row.selected:SetAlphaFromBoolean(selected, 1, 0)
            else
                row.selected:SetAlpha(not IsSecret(selected) and selected and 1 or 0)
            end
            local name, realm = UnitName(unit)
            if not HasName(name) then name = stock and stock.name and stock.name:GetText() end
            if not HasName(name) then name = "Флагоносец" end
            row.name:SetText(name)
            local _, class = UnitClass(unit)
            if (IsSecret(class) or not class) and UnitClassFromGUID and (exists or IsSecret(guid)) then
                _, class = UnitClassFromGUID(guid)
            end
            local score = exists and scoresByGUID[guid]
            if not score and not IsSecret(name) then
                local fullName = name
                if not IsSecret(realm) and type(realm) == "string" and realm ~= "" then
                    fullName = name .. "-" .. realm
                end
                score = scores[fullName] or scores[name]
            end
            if IsSecret(class) or not class then class = score and score.class end
            PaintClass(row, class, stock and stock.classPortrait)
            local faction = UnitFactionGroup(unit)
            if IsSecret(faction) or not factions[faction] then
                local icon = stock and _G[stock:GetName() .. "PVPIcon"]
                local texture = icon and icon:IsShown() and icon:GetTextureFileID()
                faction = not IsSecret(texture) and factionTextures[texture] or nil
                faction = faction or (score and score.faction)
            end
            PaintFaction(row, faction)

            -- Both forms of health data go straight to the bar, including restricted values.
            if stock and stock.healthbar then
                row.bar:SetMinMaxValues(stock.healthbar:GetMinMaxValues())
                row.bar:SetValue(stock.healthbar:GetValue())
            else
                local percent = UnitHealthPercent(unit, false)
                if not IsSecret(percent) and type(percent) ~= "number" then percent = 0 end
                row.bar:SetMinMaxValues(0, 1)
                row.bar:SetValue(percent)
            end
        end
    end
    return present
end

local function ParkBlizzardFrames(hidden)
    if InCombatLockdown() then return end
    if hidden then
        if stockContainer then return end
        local frame = ArenaEnemyMatchFramesContainer
        if not frame or frame:IsForbidden() then return end
        stockContainer, stockParent = frame, frame:GetParent()
        stockPoints = {}
        for i = 1, frame:GetNumPoints() do stockPoints[i] = {frame:GetPoint(i)} end
        if not stockParking then
            stockParking = CreateFrame("Frame", nil, UIParent)
            stockParking:SetSize(1, 1)
            stockParking:SetPoint("TOPLEFT", UIParent, "TOPRIGHT", 2048, -10)
            stockParking:SetAlpha(0)
        end
        -- Keep native visibility and updates active. Old controls live outside the screen.
        frame:SetParent(stockParking)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", stockParking, "TOPLEFT")
    elseif stockContainer then
        stockContainer:SetParent(stockParent)
        stockContainer:ClearAllPoints()
        for _, point in ipairs(stockPoints) do stockContainer:SetPoint(unpack(point, 1, 5)) end
        stockContainer, stockParent, stockPoints = nil, nil, nil
    end
end

function ns.WarsongHasCarriers()
    return hasCarrier == true
end

local function LayoutRows(holder, width)
    local cellWidth = (width - gap) / 2
    for index, row in ipairs(holder.rows) do
        row:SetPoint("TOPLEFT", holder, "TOPLEFT", (index - 1) * (cellWidth + gap), 0)
        row:SetSize(cellWidth, rowHeight)
    end
end

function ns.WarsongCarriersLocked()
    return visual and visual:IsShown() and InCombatLockdown()
end

local function CreateLiveAppearance()
    -- Keep protected unit buttons independent of the timer panel's combat layout.
    local holder = CreateFrame("Frame", "RainonUIForeverWarsongCarrierRows", UIParent)
    holder:SetFrameStrata("FULLSCREEN")
    holder:Hide()
    local probe = holder:CreateTexture()
    for faction in pairs(factions) do
        probe:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. faction)
        local file = probe:GetTextureFileID()
        if file and file ~= 0 then factionTextures[file] = faction end
    end
    probe:SetTexture(nil)
    holder.rows = {}
    for i = 1, #units do
        local row = CreateFrame("Button", nil, holder, "SecureUnitButtonTemplate")
        row:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
        row:SetAttribute("unit", units[i])
        row:SetAttribute("type1", "target")
        BuildAppearance(row)
        local highlight = row.bar:CreateTexture(nil, "OVERLAY")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, .14)
        highlight:Hide()
        row:SetScript("OnEnter", function() highlight:Show() end)
        row:SetScript("OnLeave", function() highlight:Hide() end)
        row.selected = row.bar:CreateTexture(nil, "OVERLAY")
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(1, .85, .4, .19)
        row.selected:SetAlpha(0)
        RegisterUnitWatch(row)
        holder.rows[i] = row
    end
    return holder
end

local function CreateMonitor()
    local frame = CreateFrame("Frame", nil, UIParent)
    local elapsed = 0
    frame:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    frame:SetScript("OnEvent", function(self)
        if self:IsShown() then ReadScores() end
    end)
    frame:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < .1 then return end
        elapsed = 0
        local present = UpdateAppearance(visual)
        if present ~= hasCarrier then
            hasCarrier = present
            if present and RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
            ns.RefreshWarsongCarrierVisibility()
        end
    end)
    return frame
end

function ns.PositionWarsongCarriers(panel, inset, offset, width)
    if InCombatLockdown() then
        -- Keep existing buttons and their artwork together until the game unlocks them.
        -- If replacement was requested during combat the native controls stay available.
        return
    end
    if panel then
        local left, top = panel:GetLeft(), panel:GetTop()
        if not left or not top then return end
        visual = visual or CreateLiveAppearance()
        local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
        visual:SetScale(scale)
        visual:ClearAllPoints()
        visual:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
            left + inset - UIParent:GetLeft() / scale, top - offset - UIParent:GetBottom() / scale)
        visual:SetSize(width, rowHeight)
        LayoutRows(visual, width)
        visual:Show()
        ParkBlizzardFrames(true)
        if not monitor or not monitor:IsShown() then
            monitor = monitor or CreateMonitor()
            ReadScores()
            if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
            monitor:Show()
        end
        hasCarrier = UpdateAppearance(visual)
    else
        ParkBlizzardFrames(false)
        if monitor then monitor:Hide() end
        if visual then visual:Hide() end
        hasCarrier = false
    end
end

function ns.DrawWarsongCarrierPreview(panel, inset, offset, width)
    local holder = panel.warsongCarrierPreview
    if not holder then
        holder = CreateFrame("Frame", nil, panel)
        holder.rows = {}
        for index, sample in ipairs({
            {"Светлый Страж", "PALADIN", .81, "Alliance"},
            {"Теневой Клык", "ROGUE", .42, "Horde"},
        }) do
            local row = CreateFrame("Frame", nil, holder)
            BuildAppearance(row)
            row.name:SetText(sample[1])
            PaintClass(row, sample[2])
            PaintFaction(row, sample[4])
            row.bar:SetValue(sample[3])
            holder.rows[index] = row
        end
        panel.warsongCarrierPreview = holder
    end
    holder:SetPoint("TOPLEFT", panel, "TOPLEFT", inset, -offset)
    holder:SetSize(width, rowHeight)
    LayoutRows(holder, width)
    holder:Show()
end

ns.AddSetting(setting, "Варсонг: фреймы флагоносцев", function() ns.SyncBattleTimers() end, true, "pvp", {
    icon = function() return ns.GetBattlefieldCurrencyIcon(489) end,
    tooltip = "Показывает имя, класс, фракцию и здоровье флагоносцев в окне Варсонга и скрывает стандартные фреймы Blizzard.",
})

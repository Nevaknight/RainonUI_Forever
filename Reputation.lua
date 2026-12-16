local _, ns = ...

local slotCount = 7
local reputation = {}
ns.Reputation = reputation
local media = "Interface\\AddOns\\RainonUI_Forever\\Media\\"
local fallbackIcon = "Interface\\Icons\\INV_SideTab_Reputation2_c60"
local iconPrefix = "Interface\\Icons\\"

-- A lookup by ID also reaches these factions when their Blizzard categories are collapsed.
local factionIcons = {
    [21] = "INV_Misc_Coin_01",            -- Booty Bay (fallback for Pix)
    [47] = "INV_Hammer_15",               -- Ironforge
    [54] = "INV_Gizmo_02",                -- Gnomeregan Exiles
    [59] = "INV_Misc_Note_06",            -- Thorium Brotherhood
    [68] = "Spell_Shadow_DeathCoil",      -- Undercity
    [69] = "Ability_Druid_Maul",          -- Darnassus
    [72] = "INV_BannerPVP_02",            -- Stormwind
    [76] = "INV_BannerPVP_01",            -- Orgrimmar
    [81] = "Spell_Nature_SpiritWolf",     -- Thunder Bluff
    [87] = "INV_Helmet_66",               -- Bloodsail Buccaneers
    [92] = "INV_Misc_Gear_01",            -- Gelkis Clan Centaur
    [93] = "INV_Weapon_ShortBlade_15",    -- Magram Clan Centaur
    [169] = "INV_Misc_Coin_02",           -- Steamwheedle Cartel
    [270] = "INV_Misc_Bandana_01",        -- Zandalar Tribe
    [349] = "INV_Gizmo_RocketBoot_01",    -- Ravenholdt
    [369] = "INV_Misc_EngGizmos_19",      -- Gadgetzan
    [470] = "INV_Misc_Bomb_05",           -- Ratchet
    [509] = "INV_BannerPVP_02",           -- League of Arathor
    [510] = "INV_BannerPVP_01",           -- The Defilers
    [529] = 133441,                       -- Argent Dawn
    [530] = "INV_Spear_08",               -- Darkspear Trolls
    [576] = "Spell_Nature_HealingTouch",   -- Timbermaw Hold
    [577] = "INV_Misc_Coin_03",           -- Everlook
    [589] = "INV_Misc_Note_01",           -- Wintersaber Trainers
    [609] = "Spell_Nature_Rejuvenation",  -- Cenarion Circle
    [729] = "INV_Misc_Rune_01",           -- Frostwolf Clan
    [730] = "INV_Misc_Rune_05",           -- Stormpike Guard
    [749] = "Spell_Fire_ElementalDevastation", -- Hydraxian Waterlords
    [809] = "INV_Misc_Book_11",           -- Shen'dralar
    [889] = "INV_Misc_Rune_07",           -- Warsong Outriders
    [890] = "INV_Misc_Rune_06",           -- Silverwing Sentinels
    [909] = "INV_Potion_25",              -- Darkmoon Faire
    [910] = "INV_Misc_Head_Dragon_Bronze", -- Brood of Nozdormu
    [2586] = 135725,                      -- Azeroth Commerce Authority
    [2798] = "INV_Spear_08",              -- Darkspear Islands, Horde
    [2799] = "INV_Shield_05",             -- Darkspear Islands, Alliance
    [2819] = 231178,                      -- The Watchers
}
local battlefieldMaps = {
    [889] = 489, [890] = 489, [509] = 529, [510] = 529,
    [729] = 30, [730] = 30, [2798] = 2997, [2799] = 2997,
}

local function CharacterTable(field, create)
    if not ns.db then return end
    local name, realm = ns.CharacterIdentity()
    if not (name and realm) then return end
    local key = name .. " - " .. realm
    local characters = ns.db[field]
    if create and not characters then
        characters = {}
        ns.db[field] = characters
    end
    if not characters then return end
    if create and not characters[key] then characters[key] = {} end
    return characters[key]
end

local function Slots(create)
    return CharacterTable("reputationSlots", create)
end

local function Goals(create)
    return CharacterTable("reputationGoals", create)
end

local function Readable(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

function reputation.FactionByID(id)
    local rep = C_Reputation
    if rep and rep.GetFactionDataByID then return Readable(rep.GetFactionDataByID(id)) end
end

local function FactionName(data)
    local name = data and Readable(data.name)
    if not (name and name ~= "") then return end
    if Readable(data.isHeader) and not Readable(data.isHeaderWithRep) then return end
    return name
end

local knownFactionIDs, iconFactionIDs = {}, {}
for id in pairs(factionIcons) do
    knownFactionIDs[id] = true
    iconFactionIDs[#iconFactionIDs + 1] = id
end
table.sort(iconFactionIDs)

function reputation.GetIconFactionIDs()
    return iconFactionIDs
end

local function AvailableFactions(slots)
    local rep = C_Reputation
    if rep and rep.GetNumFactions and rep.GetFactionDataByIndex then
        for index = 1, ns.Number(rep.GetNumFactions()) or 0 do
            local data = Readable(rep.GetFactionDataByIndex(index))
            local id = data and ns.Number(data.factionID)
            if id and id > 0 and FactionName(data) then knownFactionIDs[id] = true end
        end
    end
    for slot = 1, slotCount do
        if slots[slot] then knownFactionIDs[slots[slot]] = true end
    end
    local result = {}
    for id in pairs(knownFactionIDs) do
        local name = FactionName(reputation.FactionByID(id))
        if name then result[#result + 1] = {id = id, name = name} end
    end
    table.sort(result, function(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name < b.name
    end)
    return result
end

local function IsUsedElsewhere(slots, slot, id)
    if id then
        for other = 1, slotCount do
            if other ~= slot and slots[other] == id then return true end
        end
    end
    return false
end

local function ReadProgress(data)
    local reaction = ns.Number(data.reaction)
    local first = ns.Number(data.currentReactionThreshold)
    local last = ns.Number(data.nextReactionThreshold)
    local standing = ns.Number(data.currentStanding)
    local labelKey = reaction and "FACTION_STANDING_LABEL" .. reaction
    local label = labelKey and ((GetText and GetText(labelKey, UnitSex("player"))) or _G[labelKey])
    local points = first and standing and math.max(0, standing - first)
    if reaction == (MAX_REPUTATION_REACTION or 8) then
        local limit = points and last and last > first and last - first or nil
        return points, limit, 1, label
    end
    if points and first and last and last > first then
        local limit = last - first
        points = math.min(points, limit)
        return points, limit, points / limit, label
    end
    return nil, nil, 0, label
end

function reputation.SetFactionIcon(texture, id)
    texture:SetTexture(nil)
    texture:SetTexCoord(0, 1, 0, 1)
    if id == 21 and ns.SetPixIcon then
        ns.SetPixIcon(texture)
        if texture:GetTexture() or texture:GetAtlas() then return "Пикс Ксиззикс" end
    end
    local map, icon = battlefieldMaps[id], factionIcons[id]
    local battleIcon = map and ns.GetBattlefieldCurrencyIcon and ns.GetBattlefieldCurrencyIcon(map)
    texture:SetTexture(battleIcon or (type(icon) == "string" and (iconPrefix .. icon) or icon) or fallbackIcon)
    if not texture:GetTexture() then texture:SetTexture(fallbackIcon) end
    return tostring(texture:GetTexture() or fallbackIcon)
end

local function ProgressText(points, limit, rank)
    local amount = limit and ("%d/%d"):format(points, limit) or (points and tostring(points))
    return amount and (amount .. (rank and " " .. rank or "")) or rank
end

local function DescribeBadge(badge)
    GameTooltip:SetText(badge.factionName, 1, 0.82, 0)
    if badge.detail then GameTooltip:AddLine(badge.detail, 1, 1, 1) end
    if badge.exampleDetail then GameTooltip:AddLine(badge.exampleDetail, 1, 1, 1, true) end
    ns.StyleTooltipLines(GameTooltip)
    GameTooltip:Show()
end

function reputation.CreateBadge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:EnableMouse(true)

    local track = badge:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetTexture(media .. "ReputationTrack")
    badge.icon = badge:CreateTexture(nil, "ARTWORK")
    badge.icon:SetPoint("CENTER")
    local mask = badge:CreateMaskTexture()
    mask:SetAllPoints(badge.icon)
    mask:SetTexture(media .. "ReputationMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    badge.icon:AddMaskTexture(mask)
    badge.icon:SetVertexColor(0.82, 0.82, 0.82)

    badge.full = badge:CreateTexture(nil, "ARTWORK", nil, 1)
    badge.full:SetAllPoints()
    badge.full:SetTexture(media .. "ReputationSweep")
    badge.full:SetVertexColor(0.99, 0.74, 0.26)
    local sweep = CreateFrame("Cooldown", nil, badge)
    sweep:SetAllPoints()
    sweep:SetReverse(true)
    sweep:SetRotation(math.pi)
    sweep:SetHideCountdownNumbers(true)
    sweep:SetDrawEdge(false)
    sweep:SetDrawBling(false)
    sweep:SetSwipeTexture(media .. "ReputationSweep", 0.99, 0.74, 0.26, 1)
    sweep:Pause()

    local overlay = CreateFrame("Frame", nil, badge)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(sweep:GetFrameLevel() + 1)
    badge.points = ns.CreateText(overlay, nil, "OVERLAY", "GameFontHighlightSmall")
    badge.points:SetPoint("CENTER")
    badge.points:SetShadowOffset(0, -1)

    function badge:Fit(size)
        self:SetSize(size, size)
        local middle = size * 38 / 54
        self.icon:SetSize(middle, middle)
        local label = self.points
        local old = label:GetText()
        local fontSize = math.max(6, math.floor(middle * 0.42))
        ns.ApplyUIFont(label, fontSize, "OUTLINE")
        label:SetText("21000")
        local width = label:GetUnboundedStringWidth()
        label:SetText("99999")
        width = math.max(width, label:GetUnboundedStringWidth())
        if width > middle - 2 then
            ns.ApplyUIFont(label, math.max(6, math.floor(fontSize * (middle - 2) / width)), "OUTLINE")
        end
        label:SetText(old or "")
    end

    function badge:Draw(id, name, points, limit, ratio, rank)
        self.factionName = name
        self.detail = ProgressText(points, limit, rank)
        self.points:SetText(points and ("%d"):format(points) or "-")
        local icon = reputation.SetFactionIcon(self.icon, id)
        self.full:SetShown(ratio == 1)
        local hasSweep = ratio > 0 and ratio < 1 and CooldownFrame_SetDisplayAsPercentage
        sweep:SetShown(not not hasSweep)
        if hasSweep then CooldownFrame_SetDisplayAsPercentage(sweep, ratio) end
        self:Show()
        if GameTooltip:IsOwned(self) then DescribeBadge(self) end
        return icon
    end

    badge:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        DescribeBadge(self)
    end)
    local function HideTooltip(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    badge:SetScript("OnLeave", HideTooltip)
    badge:SetScript("OnHide", HideTooltip)
    return badge
end

local sheet, column, badgeSize, badgeStep
local badges, shownData = {}, {}

local function LayoutBadges()
    local height = sheet:GetHeight()
    if not height or height <= 0 then return end
    local gap = height * 0.008
    local diameter = (height - gap * (slotCount - 1)) / slotCount
    -- The painted diameter of ReputationTrack is 61.4 of its 64 pixels.
    badgeSize, badgeStep = diameter * 64 / 61.4, diameter + gap
    local tabs = sheet.ModeTabs
    local first = tabs and tabs.Tabs and tabs.Tabs[1]
    local inset = 8
    if first and tabs:GetHeight() >= 64 then
        local tabRight, sheetRight = first:GetRight(), sheet:GetRight()
        local extra = tabRight and sheetRight
            and tabRight * first:GetEffectiveScale() / sheet:GetEffectiveScale() - sheetRight
        inset = inset + math.max(0, extra or tabs:GetWidth())
    end
    column:SetSize(badgeSize, height)
    column:ClearAllPoints()
    column:SetPoint("TOPLEFT", sheet, "TOPRIGHT", inset, (badgeSize - diameter) / 2)
    for row, badge in ipairs(badges) do
        badge:ClearAllPoints()
        badge:SetPoint("TOPLEFT", column, "TOPLEFT", 0, (1 - row) * badgeStep)
        badge:Fit(badgeSize)
    end
end

local function DrawColumn(slots, changed, all)
    local used = 0
    for slot = 1, slotCount do
        local id = slots[slot]
        local data = shownData[id]
        local name = FactionName(data)
        if name then
            used = used + 1
            local badge = badges[used]
            if not badge then
                badge = reputation.CreateBadge(column)
                badges[used] = badge
                badge:SetPoint("TOPLEFT", column, "TOPLEFT", 0, (1 - used) * badgeStep)
                badge:Fit(badgeSize)
            end
            if badge.factionID ~= id or all or (changed and changed[id]) or not badge:IsShown() then
                badge.factionID = id
                badge:Draw(id, name, ReadProgress(data))
            end
        end
    end
    for row = used + 1, #badges do badges[row]:Hide() end
end

local reactionNames = {"Ненависть", "Враждебность", "Неприязнь", "Равнодушие", "Дружелюбие", "Уважение", "Почтение", "Превознесение"}
local reactionLimits = {36000, 3000, 3000, 3000, 6000, 12000, 21000, 0}
local noReminder = "Без напоминания"

function reputation.CreateNoticeStack()
    local stack = CreateFrame("Frame", nil, UIParent)
    stack:SetSize(390, 48)
    stack:SetClampedToScreen(true)
    stack:SetFrameStrata("HIGH")
    stack:SetMovable(true)
    stack:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -22, -90)
    local notices, available = {}, {}
    local function Layout()
        local width = math.min(390, UIParent:GetWidth() - 24)
        stack:SetSize(width, math.max(48, #notices * 52 - 4))
        for index, row in ipairs(notices) do
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", stack, "TOPLEFT", 0, (1 - index) * 52)
            row:SetWidth(width)
        end
        stack:SetShown(#notices > 0)
    end
    function stack:Add(id, name, detail)
        local row
        for _, notice in ipairs(notices) do
            if notice.factionID == id then row = notice; break end
        end
        if not row then
            row = table.remove(available)
            if not row then
                local label
                row, label = ns.CreateTimerBox()
                row:SetParent(stack)
                row:SetHeight(48)
                row:EnableMouse(true)
                row:RegisterForDrag("LeftButton")
                row:SetScript("OnDragStart", function() stack:StartMoving() end)
                row:SetScript("OnDragStop", function() stack:StopMovingOrSizing() end)
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(30, 30)
                row.icon:SetPoint("LEFT", 10, 0)
                row.label = label
                label:ClearAllPoints()
                label:SetPoint("TOPLEFT", 48, -7)
                label:SetPoint("TOPRIGHT", -35, -7)
                label:SetJustifyH("LEFT")
                label:SetWordWrap(false)
                label:SetMaxLines(1)
                ns.ApplyUIFont(label, 14, "OUTLINE")
                row.progress = ns.CreateText(row, nil, "OVERLAY", "GameFontHighlightSmall")
                ns.ApplyUIFont(row.progress, 12, "OUTLINE")
                row.progress:SetPoint("TOPLEFT", 48, -25)
                row.progress:SetPoint("TOPRIGHT", -35, -25)
                row.progress:SetJustifyH("LEFT")
                local close = CreateFrame("Button", nil, row, "UIPanelCloseButton")
                close:SetPoint("RIGHT", 1, 0)
                close:SetScript("OnClick", function()
                    for index, existing in ipairs(notices) do
                        if existing == row then table.remove(notices, index); break end
                    end
                    row:Hide()
                    available[#available + 1] = row
                    Layout()
                end)
            end
            notices[#notices + 1] = row
        end
        row.factionID = id
        reputation.SetFactionIcon(row.icon, id)
        row.label:SetText(name)
        row.progress:SetText(detail or "")
        row:Show()
        Layout()
    end
    stack:Hide()
    return stack
end

local noticeStack
function reputation.Notify(id, name, detail)
    noticeStack = noticeStack or reputation.CreateNoticeStack()
    noticeStack:Add(id, name, detail)
end

local eventFrame = CreateFrame("Frame")
local hasStandingEvent = C_EventUtils and C_EventUtils.IsEventValid
    and C_EventUtils.IsEventValid("FACTION_STANDING_CHANGED")
local pending, pendingAll, scheduled = {}, false, false
local refreshOptionRow
local function ActiveGoal(goal)
    return goal and goal.points ~= nil and not goal.done
end

local function UpdateSubscription()
    local slots, goals = Slots() or {}, Goals() or {}
    local visible = sheet and sheet:IsVisible()
    for slot = 1, slotCount do
        local id = slots[slot]
        if id and (visible or ActiveGoal(goals[id])) then
            if not eventFrame:IsEventRegistered("UPDATE_FACTION") then
                eventFrame:RegisterEvent("UPDATE_FACTION")
                if hasStandingEvent then eventFrame:RegisterEvent("FACTION_STANDING_CHANGED") end
            end
            return
        end
    end
    if eventFrame:IsEventRegistered("UPDATE_FACTION") then
        eventFrame:UnregisterEvent("UPDATE_FACTION")
        if hasStandingEvent then eventFrame:UnregisterEvent("FACTION_STANDING_CHANGED") end
    end
end

function reputation.OnUpdateFaction(id)
    id = ns.Number(id)
    if id and id <= 0 then id = nil end
    if pendingAll or (id and pending[id]) then return end
    local slots, goals = Slots() or {}, Goals() or {}
    local visible = sheet and sheet:IsVisible()
    for slot = 1, slotCount do
        local chosen = slots[slot]
        if chosen and (not id or chosen == id) and (visible or ActiveGoal(goals[chosen])) then
            if id then pending[id] = true else pendingAll = true end
            if not scheduled then
                scheduled = true
                C_Timer.After(0, function() reputation.Flush() end)
            end
            return
        end
    end
end

function reputation.Flush()
    local changed, all = pending, pendingAll
    pending, pendingAll, scheduled = {}, false, false
    local slots, goals = Slots() or {}, Goals() or {}
    local visible = sheet and sheet:IsVisible()
    local read = {}
    for slot = 1, slotCount do
        local id = slots[slot]
        if id and (all or changed[id]) and not read[id] and (visible or ActiveGoal(goals[id])) then
            read[id] = true
            local data = reputation.FactionByID(id)
            if visible then shownData[id] = data end
            local goal = goals[id]
            if ActiveGoal(goal) and FactionName(data) then
                local points, limit, _, rank = ReadProgress(data)
                local reaction = ns.Number(data.reaction)
                if reaction and (reaction > goal.reaction or (reaction == goal.reaction and (goal.points == 0
                    or (points and points >= goal.points)))) then
                    goal.done = true
                    reputation.Notify(id, data.name, ProgressText(points, limit, rank))
                    if refreshOptionRow then refreshOptionRow(slot, id, data) end
                end
            end
        end
    end
    if visible and badgeSize then DrawColumn(slots, changed, all) end
    UpdateSubscription()
end

local function RefreshTracking()
    UpdateSubscription()
    reputation.OnUpdateFaction()
    if sheet and sheet:IsVisible() and badgeSize then DrawColumn(Slots() or {}) end
end

local function AttachColumn()
    if sheet or not CharacterFrame then return end
    sheet = CharacterFrame
    column = CreateFrame("Frame", nil, sheet)
    if sheet.ModeTabs then sheet.ModeTabs:HookScript("OnSizeChanged", LayoutBadges) end
    sheet:HookScript("OnSizeChanged", LayoutBadges)
    sheet:HookScript("OnShow", function()
        LayoutBadges()
        RefreshTracking()
    end)
    sheet:HookScript("OnHide", function()
        shownData = {}
        UpdateSubscription()
    end)
    if sheet:IsVisible() then LayoutBadges() end
    RefreshTracking()
end

ns.On("PLAYER_LOGIN", AttachColumn)
ns.On("ADDON_LOADED", function()
    if not sheet and ns.db then AttachColumn() end
end)
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterUnitEvent("UNIT_NAME_UPDATE", "player")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "UPDATE_FACTION" or event == "FACTION_STANDING_CHANGED" then
        reputation.OnUpdateFaction(...)
    else
        if event == "PLAYER_ENTERING_WORLD" then self:UnregisterEvent(event) end
        local name, realm = ns.CharacterIdentity()
        if name and realm then
            self:UnregisterEvent("UNIT_NAME_UPDATE")
            RefreshTracking()
        end
    end
end)

local function CurrentReaction(data)
    return data and ns.Number(data.reaction)
end

local function GoalLimit(data, reaction)
    local current = CurrentReaction(data)
    if reaction == #reactionNames then return 0 end
    if current == reaction then
        local _, limit = ReadProgress(data)
        if limit then return limit end
    end
    return reactionLimits[reaction]
end

local function FullNameTooltip(dropdown)
    if not dropdown.fullName then return end
    GameTooltip:SetOwner(dropdown, "ANCHOR_CURSOR")
    GameTooltip:SetText(dropdown.fullName, 1, 0.82, 0)
    ns.StyleTooltipLines(GameTooltip)
    GameTooltip:Show()
end

local function BuildOptions(page, text)
    local hint = text(page, "SystemFont_Med1",
        "Выбери до семи фракций. Для напоминания укажи ступень и число очков на ней. Оставь поле пустым, если нужен только круг.")
    hint:SetPoint("TOPLEFT", 0, -64)
    hint:SetPoint("TOPRIGHT", 0, -64)
    hint:SetWordWrap(true)
    local factionHeading = text(page, "SystemFont_Med1", "Фракция")
    local reminderHeading = text(page, "SystemFont_Med1", "Напоминание")
    local status = text(page, "SystemFont_Med1", "")
    status:SetTextColor(0.65, 0.09, 0.05)
    status:SetWordWrap(true)
    local help = text(page, "SystemFont_Med1",
        "Если фракции нет в списке, раскрой её раздел в окне репутации и снова открой список.")
    help:SetWordWrap(true)
    local rows = {}

    local function UpdateRow(row, id, data)
        local goal = id and (Goals() or {})[id]
        local live = CurrentReaction(data)
        local past = goal and live and (goal.reaction < live or (goal.done and live == #reactionNames))
        row.faction.fullName = FactionName(data)
        row.faction:OverrideText(row.faction.fullName or (id and "Фракция пока недоступна" or "Не выбрано"))
        local choice = goal and reactionNames[goal.reaction]
        if past then choice = goal.done and "Достигнуто" or noReminder end
        row.rank:OverrideText(choice or (id and noReminder or "Выключено"))
        row.rank:SetEnabled(id ~= nil and live ~= nil)
        local mayEdit = goal ~= nil and live ~= nil and not past
        row.points:SetEnabled(mayEdit)
        row.points:SetAlpha(mayEdit and 1 or 0.45)
        if not row.points:HasFocus() then row.points:SetText(not past and goal and goal.points and tostring(goal.points) or "") end
    end

    refreshOptionRow = function(slot, id, data)
        if page:IsVisible() then UpdateRow(rows[slot], id, data) end
    end

    local function RefreshSelections()
        local slots = Slots() or {}
        for slot, row in ipairs(rows) do
            local id = slots[slot]
            UpdateRow(row, id, id and reputation.FactionByID(id))
        end
    end

    local function CommitPoints(slot, edit)
        local id = (Slots() or {})[slot]
        local goal = id and (Goals() or {})[id]
        if not goal then return end
        local input = edit:GetText():match("^%s*(.-)%s*$")
        if input == "" then
            goal.points, goal.done = nil, nil
            status:SetText("")
            RefreshTracking()
            return
        end
        local data = reputation.FactionByID(id)
        local live = CurrentReaction(data)
        local points = input:match("^%d+$") and tonumber(input)
        local limit = GoalLimit(data, goal.reaction)
        local earned = live and ReadProgress(data)
        if not live then
            status:SetText("Данные фракции пока недоступны.")
        elseif not points or points > limit then
            status:SetText(limit == 0 and "Укажи 0, чтобы получить напоминание при достижении этой ступени."
                or ("Введи целое число от 0 до %d для этой ступени."):format(limit))
        elseif live > goal.reaction or (live == goal.reaction and (points == 0 or (earned and earned >= points))) then
            status:SetText("Этот порог уже пройден. Укажи более высокую цель.")
        else
            if goal.points ~= points then goal.points, goal.done = points, nil end
            status:SetText("")
            RefreshTracking()
        end
        edit:SetText(goal.points and tostring(goal.points) or "")
    end

    for slot = 1, slotCount do
        local row = {}
        rows[slot] = row
        row.faction = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
        row.faction:HookScript("OnEnter", FullNameTooltip)
        row.faction:HookScript("OnLeave", function(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        row.rank = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
        row.points = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
        row.rank:SetEnabled(false)
        row.points:SetEnabled(false)
        row.points:SetAlpha(0.45)
        row.points:SetAutoFocus(false)
        row.points:SetMaxLetters(8)
        row.points:SetJustifyH("CENTER")
        ns.ApplyUIFont(row.points, 13, "")
        row.points:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        row.points:SetScript("OnEscapePressed", function(self)
            self.cancelEntry = true
            self:ClearFocus()
        end)
        row.points:SetScript("OnEditFocusLost", function(self)
            if self.cancelEntry then
                self.cancelEntry = nil
                local id = (Slots() or {})[slot]
                local goal = id and (Goals() or {})[id]
                self:SetText(goal and goal.points and tostring(goal.points) or "")
                status:SetText("")
            else
                CommitPoints(slot, self)
            end
        end)
        ns.SetupTextMenu(row.faction, function(_, menu)
            if not page:IsVisible() then return end
            local slots = Slots() or {}
            menu:SetMinimumWidth(300)
            local function AddChoice(name, id)
                menu:CreateRadio(name, function() return (Slots() or {})[slot] == id end, function()
                    local updated = Slots(id ~= nil)
                    if not updated or updated[slot] == id or IsUsedElsewhere(updated, slot, id) then return end
                    if row.points:HasFocus() then row.points:ClearFocus() end
                    local old = updated[slot]
                    local goals = Goals()
                    if old and goals then goals[old] = nil end
                    if old then shownData[old] = nil end
                    updated[slot] = id
                    status:SetText("")
                    RefreshSelections()
                    RefreshTracking()
                end)
            end
            AddChoice("Не выбрано", nil)
            local choices = AvailableFactions(slots)
            for _, choice in ipairs(choices) do
                if not IsUsedElsewhere(slots, slot, choice.id) then AddChoice(choice.name, choice.id) end
            end
            if #choices > 10 then menu:SetScrollMode(264) end
        end)
        ns.SetupTextMenu(row.rank, function(_, menu)
            if not page:IsVisible() then return end
            local id = (Slots() or {})[slot]
            local data = id and reputation.FactionByID(id)
            local live = CurrentReaction(data)
            if not live then return end
            local function AddRank(name, reaction)
                menu:CreateRadio(name, function()
                    local goal = (Goals() or {})[id]
                    return (goal and goal.reaction) == reaction
                end, function()
                    if (Slots() or {})[slot] ~= id then return end
                    if row.points:HasFocus() then row.points:ClearFocus() end
                    local goals = Goals(reaction ~= nil)
                    if not goals then return end
                    if not reaction then
                        goals[id] = nil
                    elseif not goals[id] or goals[id].reaction ~= reaction then
                        goals[id] = {reaction = reaction}
                    end
                    status:SetText(reaction == #reactionNames and "Укажи 0, чтобы получить напоминание при достижении этой ступени." or "")
                    UpdateRow(row, id, reputation.FactionByID(id))
                    RefreshTracking()
                end)
            end
            AddRank(noReminder, nil)
            local _, currentLimit = ReadProgress(data)
            if currentLimit and currentLimit > 0 and live < #reactionNames then AddRank(reactionNames[live], live) end
            for reaction = live + 1, #reactionNames do AddRank(reactionNames[reaction], reaction) end
        end)
    end

    local probe = ns.CreateText(page, nil, "OVERLAY", "GameFontHighlightSmall")
    probe:Hide()
    local function Layout()
        local width = page:GetWidth()
        if width <= 0 then return end
        local _, size, flags = rows[1].rank.Text:GetFont()
        ns.ApplyUIFont(probe, size or 12, flags)
        probe:SetText(noReminder)
        local rankWidth = probe:GetUnboundedStringWidth()
        for _, name in ipairs(reactionNames) do
            probe:SetText(name)
            rankWidth = math.max(rankWidth, probe:GetUnboundedStringWidth())
        end
        local pointsWidth, gap = 62, 8
        rankWidth = math.max(146, math.ceil(rankWidth) + 37)
        local factionWidth = width - rankWidth - pointsWidth - 2 * gap
        local top = -70 - math.ceil(hint:GetStringHeight()) - 17
        factionHeading:ClearAllPoints()
        factionHeading:SetPoint("TOPLEFT", 0, top)
        reminderHeading:ClearAllPoints()
        reminderHeading:SetPoint("TOPLEFT", factionWidth + gap, top)
        for index, row in ipairs(rows) do
            row.faction:ClearAllPoints()
            row.faction:SetPoint("TOPLEFT", 0, top - 22 - (index - 1) * 34)
            row.faction:SetSize(factionWidth, 26)
            row.rank:SetPoint("LEFT", row.faction, "RIGHT", gap, 0)
            row.rank:SetSize(rankWidth, 26)
            row.points:SetPoint("LEFT", row.rank, "RIGHT", gap, 0)
            row.points:SetSize(pointsWidth, 24)
        end
        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", 0, top - 263)
        status:SetWidth(width)
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", 0, top - 304)
        help:SetWidth(width)
    end
    page:HookScript("OnShow", function()
        Layout()
        RefreshSelections()
    end)
    page:HookScript("OnSizeChanged", Layout)
    hooksecurefunc(ns, "SetUIFontChoice", function()
        if page:IsVisible() then Layout() end
    end)
    Layout()
    if page:IsVisible() then RefreshSelections() end
end

hooksecurefunc(ns, "SetUIFontChoice", function()
    if sheet and sheet:IsVisible() then LayoutBadges() end
end)

ns.tabsAfterGeneral = ns.tabsAfterGeneral or {}
table.insert(ns.tabsAfterGeneral, {
    key = "reputation", title = "Репутация", icon = fallbackIcon, build = BuildOptions,
})

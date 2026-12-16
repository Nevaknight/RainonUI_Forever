local addon, ns = ...
ns.ADDON = addon

function ns.CharacterIdentity()
    local name, surname = UnitName("player")
    if not (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()) then return name, GetRealmName() end
    if surname and surname ~= "" then name = name .. " " .. surname end
    local isPvP = C_GameRules.IsGameRuleActive(Enum.GameRule.PvPRuleset)
    local isRP = C_GameRules.IsGameRuleActive(Enum.GameRule.RPRuleset)
    local isHC = C_GameRules.IsGameRuleActive(Enum.GameRule.HardcoreRuleset)
    return name, (isPvP and (isRP and "RPPvP" or "PvP")) or (isRP and "RP") or (isHC and "HC") or "PvE"
end

local events = CreateFrame("Frame")
local handlers = {}
function ns.On(event, callback)
    if not handlers[event] then
        handlers[event] = {}
        events:RegisterEvent(event)
    end
    table.insert(handlers[event], callback)
end
events:SetScript("OnEvent", function(_, event, ...)
    for _, callback in ipairs(handlers[event]) do callback(...) end
end)

function ns.Number(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return tonumber(value)
end

ns.CYRILLIC_FONT = "Fonts\\FRIZQT___CYR.TTF"
local sharedMedia = LibStub and LibStub("LibSharedMedia-3.0", true)
local ellesmereFolder = "interface\\addons\\ellesmereui\\media\\fonts\\"
local ellesmereFont
local fontProbe = events:CreateFontString()
local fonts = setmetatable({}, {__mode = "k"})
local menuFonts = {}
local function FontPathIsCyrillic(path)
    return path and path:lower():find("cyr", 1, true)
end

local function SetFace(region, path, size, flags)
    local ok, applied = pcall(region.SetFont, region, path, size, flags)
    return ok and applied ~= false
end

local function ResolveEllesmereFont()
    if not sharedMedia then return end
    local fontType = sharedMedia.MediaType.FONT
    local path = sharedMedia:HashTable(fontType).Expressway
    if type(path) == "string" and path:lower():sub(1, #ellesmereFolder) == ellesmereFolder
        and SetFace(fontProbe, path, 14, "") then
        return path
    end

    -- Ellesmere registers Expressway without a locale mask. LibSharedMedia can reject it on ruRU.
    local eui = _G.EllesmereUI
    local file = eui and eui.FONT_FILES and eui.FONT_FILES.Expressway
    if not (file and eui.MEDIA_PATH and eui.FONT_CYRILLIC and eui.FONT_CYRILLIC.Expressway) then return end
    path = eui.MEDIA_PATH .. "fonts\\" .. file
    if SetFace(fontProbe, path, 14, "") then return path end
end

function ns.HasEllesmereFont()
    ellesmereFont = ellesmereFont or ResolveEllesmereFont()
    return ellesmereFont ~= nil
end

function ns.UIFontChoice()
    return ns.db and ns.db.uiFont == "ellesmere" and ns.HasEllesmereFont() and "ellesmere" or "standard"
end

local function UIFont(standard)
    return ns.UIFontChoice() == "ellesmere" and ellesmereFont or standard
end

function ns.ApplyUIFont(region, size, flags)
    if not region then return end
    local path, currentSize, currentFlags = region:GetFont()
    if not (size or currentSize) then return end
    local original = fonts[region]
    local standard = size and ns.CYRILLIC_FONT or (original and original[1]) or path or ns.CYRILLIC_FONT
    -- Keep the stock parchment heading style, and use a Cyrillic face for normal text.
    if not size and not original and not FontPathIsCyrillic(standard)
        and not standard:lower():find("adobe", 1, true) then
        standard = ns.CYRILLIC_FONT
    end
    size, flags = size or currentSize, flags or currentFlags or ""
    fonts[region] = {standard, size, flags}
    if not SetFace(region, UIFont(standard), size, flags) then SetFace(region, standard, size, flags) end
    return region
end

function ns.CreateText(parent, ...)
    return ns.ApplyUIFont(parent:CreateFontString(...))
end

function ns.CreateTextButton(parent, template)
    local button = CreateFrame("Button", nil, parent, template)
    ns.ApplyUIFont(button:GetFontString())
    return button
end

function ns.ApplyMenuFont(region, size, flags)
    if not region then return end
    local _, currentSize, currentFlags = region:GetFont()
    size, flags = size or currentSize, flags or currentFlags or ""
    local path = UIFont(ns.CYRILLIC_FONT)
    local key = ("%s:%s:%s"):format(path, size, flags)
    local font = menuFonts[key]
    if not font then
        font = CreateFont("RainonUIForeverMenuFont" .. (#menuFonts + 1))
        if not SetFace(font, path, size, flags) then SetFace(font, ns.CYRILLIC_FONT, size, flags) end
        menuFonts[#menuFonts + 1] = font
        menuFonts[key] = font
    end
    region:SetFontObject(font)
    return font
end

function ns.SetupTextMenu(dropdown, generator)
    ns.ApplyUIFont(dropdown.Text)
    dropdown:SetupMenu(function(owner, menu)
        generator(owner, menu)
        local function StyleEntries(root)
            for _, entry in root:EnumerateElementDescriptions() do
                local region, original
                entry:AddInitializer(function(button)
                    region = button.fontString
                    if not region then return end
                    original = region:GetFontObject()
                    ns.ApplyMenuFont(region)
                end)
                entry:AddResetter(function()
                    if region and original then region:SetFontObject(original) end
                    region, original = nil, nil
                end)
                if entry.EnumerateElementDescriptions then StyleEntries(entry) end
            end
        end
        StyleEntries(menu)
    end)
end

function ns.SetUIFontChoice(choice)
    if choice == "ellesmere" and not ns.HasEllesmereFont() then return end
    ns.db.uiFont = choice
    for region, font in pairs(fonts) do
        if not SetFace(region, UIFont(font[1]), font[2], font[3]) then SetFace(region, unpack(font)) end
    end
    if ns.RefreshBattleTimerLayout then ns.RefreshBattleTimerLayout() end
    if ns.RefreshActivityReminderLayout then ns.RefreshActivityReminderLayout() end
    local notice = _G.RainonUIForeverUpdateNotice
    if notice and notice:IsShown() then notice:LayoutNotice() end
end

local tooltipFonts = setmetatable({}, { __mode = "k" })

local function RestoreTooltipFonts(tooltip)
    local fonts = tooltipFonts[tooltip]
    for line, font in pairs(fonts) do
        line:SetFont(unpack(font))
        fonts[line] = nil
    end
end

local function StyleTooltipLine(tooltip, line, referenceFont)
    if not line then return end
    local fonts = tooltipFonts[tooltip]
    if not fonts then
        fonts = {}
        tooltipFonts[tooltip] = fonts
        tooltip:HookScript("OnTooltipCleared", RestoreTooltipFonts)
    end
    local font, size, flags = line:GetFont()
    fonts[line] = fonts[line] or { font, size, flags }
    if referenceFont then font, size, flags = referenceFont:GetFont() end
    if not SetFace(line, UIFont(ns.CYRILLIC_FONT), size, flags) then
        SetFace(line, ns.CYRILLIC_FONT, size, flags)
    end
end

function ns.UseCyrillicTooltipFont(tooltip, referenceFont)
    local line = _G[tooltip:GetName() .. "TextLeft" .. tooltip:NumLines()]
    StyleTooltipLine(tooltip, line, referenceFont)
end

function ns.StyleTooltipLines(tooltip, first)
    local prefix = tooltip:GetName() .. "Text"
    for i = first or 1, tooltip:NumLines() do
        StyleTooltipLine(tooltip, _G[prefix .. "Left" .. i])
        StyleTooltipLine(tooltip, _G[prefix .. "Right" .. i])
    end
end

local settings = {}
local settingDefaults = {}
local extraOptions = {}
function ns.AddSetting(key, label, changed, optIn, tab, style)
    settings[#settings + 1] = { key = key, label = label, changed = changed, optIn = optIn, tab = tab, style = style }
    settingDefaults[key] = style and style.defaultEnabled
end

function ns.AddOptions(builder)
    extraOptions[#extraOptions + 1] = builder
end

function ns.Enabled(key)
    if not ns.db then return false end
    local value = ns.db.features[key]
    if value == nil and settingDefaults[key] then return settingDefaults[key]() == true end
    return value == true
end

local panel, minimapButton
local iconPath = "Interface\\AddOns\\RainonUI_Forever\\Media\\logo"

function ns.PrintCombatMessage(message, alwaysShow)
    if not DEFAULT_CHAT_FRAME then return end
    local _, instanceType = IsInInstance()
    -- Like Ellesmere, keep these combat notices out of chat in raids and PvP instances.
    if not alwaysShow and (instanceType == "raid" or instanceType == "pvp" or instanceType == "arena") then return end
    DEFAULT_CHAT_FRAME:AddMessage("|cffff6060[RainonUI]|r " .. message)
end

function ns.ToggleOptions(tab)
    if not ns.db then return end
    if InCombatLockdown() then
        ns.PrintCombatMessage("Настройки можно открыть после боя.")
        return
    end
    panel = panel or ns.BuildOptions(settings, extraOptions)
    if tab then
        panel:SelectTab(tab == "ellesmere" and "general" or tab)
        panel:Show()
        if tab == "ellesmere" and panel.ScrollToEllesmere then panel:ScrollToEllesmere() end
    else
        panel:SetShown(not panel:IsShown())
    end
end

ns.On("PLAYER_REGEN_DISABLED", function()
    if panel and panel:IsShown() then
        panel:Hide()
        ns.PrintCombatMessage("Настройки закрыты: начался бой.")
    end
end)

function ns.RefreshOptions()
    if panel and panel:IsShown() then panel:RefreshSettings() end
end

local function AddMinimapBinding(binding, description)
    GameTooltip:AddDoubleLine("|cff01b0e3" .. binding .. "|r", "|cfffbfdfe" .. description .. "|r")
end

ns.MinimapGestures = {
    { "LeftButton", "ЛКМ", "settings" },
    { "RightButton", "ПКМ", "dungeon" },
    { "MiddleButton", "Нажатие колеса" },
    { "Shift-LeftButton", "Shift + ЛКМ", "catalog" },
    { "Shift-RightButton", "Shift + ПКМ", "tab:itemNotes" },
    { "Alt-LeftButton", "Alt + ЛКМ", "battleJournal" },
    { "Alt-RightButton", "Alt + ПКМ", "lootTests" },
}

local defaultMinimapActions = {}
for _, gesture in ipairs(ns.MinimapGestures) do
    defaultMinimapActions[gesture[1]] = gesture[3]
end

local minimapWindows = {
    { key = "dungeon", title = "Добыча текущего подземелья", handler = "OpenCurrentDungeonLoot" },
    { key = "catalog", title = "Добыча всех подземелий", handler = "ToggleDungeonLootCatalog",
        feature = "dungeonLootCatalog" },
    { key = "battleJournal", title = "Журнал полей боя", handler = "OpenBattleJournal", feature = "pvp" },
    { key = "lootTests", title = "Тестовые окна", handler = "OpenLootTests" },
}

function ns.GetMinimapActions(includeLegacy)
    local actions = {
        { key = "none", title = "Не назначено" },
        { key = "settings", title = "Настройки", run = ns.ToggleOptions },
    }
    for _, tab in ipairs(ns.GetOptionsTabs()) do
        local key = tab.key
        actions[#actions + 1] = { key = "tab:" .. key, title = tab.title,
            run = ns.IsOptionsTabEnabled(tab) and function() ns.ToggleOptions(key) end or nil }
    end
    if includeLegacy then
        actions[#actions + 1] = { key = "tab:ellesmere", title = "Импорт EllesmereUI",
            run = function() ns.ToggleOptions("ellesmere") end }
    end
    for _, window in ipairs(minimapWindows) do
        local run = ns[window.handler]
        if run then
            actions[#actions + 1] = { key = window.key, title = window.title,
                run = (not window.feature or ns.Enabled(window.feature)) and run or nil }
        end
    end
    return actions
end

local function SavedMinimapAction(gesture)
    local bindings = ns.db.minimapBindings
    local action = type(bindings) == "table" and bindings[gesture]
    if type(action) == "string" then return action end
end

function ns.GetMinimapBinding(gesture)
    local saved = SavedMinimapAction(gesture)
    if saved then return saved end
    local default = defaultMinimapActions[gesture]
    if default == "lootTests" and not ns.OpenLootTests then return "none" end
    return default or "none"
end

function ns.SetMinimapBinding(gesture, action)
    local bindings = ns.db.minimapBindings
    if type(bindings) ~= "table" then bindings = {}; ns.db.minimapBindings = bindings end
    bindings[gesture] = action
end

local function MinimapActionMap()
    local map = {}
    for _, action in ipairs(ns.GetMinimapActions(true)) do map[action.key] = action end
    return map
end

local function SelectMinimapBinding(actions, button, shift, alt)
    if shift then
        local gesture = "Shift-" .. button
        local saved = SavedMinimapAction(gesture)
        if saved then return saved end
        local key = defaultMinimapActions[gesture]
        local action = actions[key]
        if action and action.run then return key end
    end
    if alt then
        return ns.GetMinimapBinding("Alt-" .. button)
    end
    return ns.GetMinimapBinding(button)
end

local function UpdateMinimapButton()
    if minimapButton then minimapButton:SetShown(ns.Enabled("minimap")) end
end

ns.AddSetting("minimap", "Иконка у миникарты", UpdateMinimapButton)

local function CreateMinimapButton()
    if not Minimap then return end

    local button = CreateFrame("Button", "RainonUIForeverMinimapButton", Minimap)
    minimapButton = button
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexture(iconPath)

    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function Place()
        local angle = math.rad(ns.Number(ns.db.minimapAngle) or 205)
        local x, y = math.cos(angle), math.sin(angle)
        if GetMinimapShape and GetMinimapShape() == "SQUARE" then
            local edge = math.max(math.abs(x), math.abs(y))
            x, y = x / edge, y / edge
        end
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + 5), y * (Minimap:GetHeight() / 2 + 5))
    end

    local function FollowCursor()
        local x, y = Minimap:GetCenter()
        local scale = Minimap:GetEffectiveScale()
        if not x or not scale or scale <= 0 then return end
        local cursorX, cursorY = GetCursorPosition()
        ns.db.minimapAngle = math.deg(math.atan2(cursorY / scale - y, cursorX / scale - x)) % 360
        Place()
    end

    local leftPressedAt, wasDragged
    button:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" then
            leftPressedAt, wasDragged = GetTime(), false
        end
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "LeftButton" and (wasDragged or (leftPressedAt and GetTime() - leftPressedAt >= 0.35)) then
            return
        end
        if mouseButton == "MiddleButton" and IsModifierKeyDown() then return end
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        if mouseButton == "LeftButton" and InCombatLockdown() then
            ns.PrintCombatMessage("Сначала закончи бой.", true)
            return
        end
        local actions = MinimapActionMap()
        local key = SelectMinimapBinding(actions, mouseButton, IsShiftKeyDown(), IsAltKeyDown())
        local action = actions[key]
        if action and action.run then
            if (key == "catalog" or key == "battleJournal") and InCombatLockdown() then
                ns.PrintCombatMessage("Сначала закончи бой.", true)
            else
                action.run()
            end
        end
    end)
    button:SetScript("OnDragStart", function(self)
        wasDragged = true
        GameTooltip:Hide()
        self:SetScript("OnUpdate", FollowCursor)
    end)
    local function StopDragging(self) self:SetScript("OnUpdate", nil) end
    button:SetScript("OnDragStop", StopDragging)
    button:SetScript("OnHide", StopDragging)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText("RainonUI - Forever")
        local actions = MinimapActionMap()
        for _, gesture in ipairs(ns.MinimapGestures) do
            local action = actions[ns.GetMinimapBinding(gesture[1])]
            if action and action.run then AddMinimapBinding(gesture[2], action.title) end
        end
        AddMinimapBinding("Перетаскивание", "Переместить значок")
        ns.StyleTooltipLines(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Minimap:HookScript("OnSizeChanged", Place)
    Place()
    UpdateMinimapButton()
end

ns.On("ADDON_LOADED", function(name)
    if name ~= addon then return end
    ns.isNewInstall = RainonUIForeverDB == nil
    RainonUIForeverDB = RainonUIForeverDB or {}
    ns.db = RainonUIForeverDB
    if ns.db.uiFont == "expressway" then ns.db.uiFont = "ellesmere" end
    ns.db.features = ns.db.features or {}
    ns.db.rest = ns.db.rest or {}
    ns.db.restCharacters = ns.db.restCharacters or {}
    for _, option in ipairs(settings) do
        if ns.db.features[option.key] == nil and not settingDefaults[option.key] then
            ns.db.features[option.key] = not option.optIn
        end
    end
end)

ns.On("PLAYER_LOGIN", CreateMinimapButton)

SLASH_RAINONUIFOREVER1 = "/rsf"
SLASH_RAINONUIFOREVER2 = "/rainon"
SlashCmdList.RAINONUIFOREVER = function(msg)
    ns.ToggleOptions(msg == "rest" and "characters" or nil)
end

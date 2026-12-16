local _, ns = ...

local profileName = "RAINON_FOREVER"
local reloadPending

local function Available()
    local eui = _G.EllesmereUI
    if not (eui and eui.ImportProfileInteractive and eui.GetProfileList and eui.ShowConfirmPopup) then
        return nil, "Включи EllesmereUI с поддержкой импорта профилей."
    end
    local options = "EllesmereUIOptions"
    if C_AddOns and C_AddOns.GetAddOnEnableState and not C_AddOns.IsAddOnLoaded(options)
        and (tonumber(C_AddOns.GetAddOnEnableState(options)) or 0) == 0 then
        return nil, "Для импорта установи и включи EllesmereUI Options."
    end
    if type(ns.EllesmereProfile) ~= "string" or ns.EllesmereProfile:sub(1, 5) ~= "!EUI_" then
        return nil, "В этой сборке нет профиля RAINON_FOREVER."
    end
    return eui
end

local function FreeProfileName(eui)
    local _, profiles = eui.GetProfileList()
    if type(profiles) ~= "table" then return end
    local names = {}
    for existing in pairs(profiles) do
        if type(existing) == "string" then names[existing:upper()] = true end
    end
    local name, suffix = profileName, 2
    while names[name] do
        name = profileName .. "_" .. suffix
        suffix = suffix + 1
    end
    return name
end

local function OfferReload(eui)
    if InCombatLockdown() then
        reloadPending = eui
        return
    end
    reloadPending = nil
    eui:ShowConfirmPopup({
        title = "Профиль EllesmereUI сохранён",
        message = "Перезагрузить интерфейс после импорта?",
        confirmText = "Перезагрузить",
        cancelText = "Позже",
        -- Use the popup's own click handler. Older versions need a direct click callback.
        reload = type(eui.RequestReload) == "function",
        onConfirm = not eui.RequestReload and function() ReloadUI() end or nil,
    })
end

ns.On("PLAYER_REGEN_ENABLED", function()
    if reloadPending then OfferReload(reloadPending) end
end)

function ns.BuildEllesmereImport(content, page, text, y)
    local note = text(content, "SystemFont_Med1",
        "Кнопка импорта открывает аддон EllesmereUI и импортирует в него мой актуальный профиль.")
    note:SetPoint("TOPLEFT", 0, y)
    note:SetPoint("TOPRIGHT", -8, y)
    note:SetWordWrap(true)

    local button = ns.CreateTextButton(content, "UIPanelButtonTemplate")
    button:SetSize(132, 26)
    button:SetPoint("TOPLEFT", 0, y - 46)
    button:SetText("Импорт")

    local date = text(content, "SystemFont_Med1", ns.EllesmereProfileDate or "")
    date:SetPoint("LEFT", button, "RIGHT", 12, 0)

    local status = text(content, "SystemFont_Med1", "")
    status:SetPoint("TOPLEFT", 0, y - 84)
    status:SetPoint("TOPRIGHT", -8, y - 84)
    status:SetWordWrap(true)

    local function RefreshButton()
        local eui, problem = Available()
        button:SetEnabled(eui ~= nil)
        status:SetText(problem or "")
    end
    page:HookScript("OnShow", RefreshButton)
    button:SetScript("OnClick", function()
        if InCombatLockdown() then
            status:SetText("Импорт можно открыть после боя.")
            return
        end
        local eui, problem = Available()
        if not eui then
            status:SetText(problem)
            return
        end
        local name = FreeProfileName(eui)
        if not name then
            status:SetText("Список профилей EllesmereUI пока недоступен.")
            return
        end
        status:SetText("")
        local started, reason = eui.ImportProfileInteractive({
            importString = ns.EllesmereProfile,
            profileName = name,
            source = "RainonUI_Forever",
            callback = function(accepted)
                if accepted then OfferReload(eui) end
            end,
        })
        if started then
            page:GetParent():Hide()
        elseif reason == "an interactive import is already pending" then
            status:SetText("Заверши или закрой текущий импорт в EllesmereUI.")
        elseif reason == "in combat" then
            status:SetText("Импорт можно открыть после боя.")
        else
            status:SetText("Не удалось открыть импорт EllesmereUI.")
        end
    end)
    RefreshButton()
    return y - 124
end

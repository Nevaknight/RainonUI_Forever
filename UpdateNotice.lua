local _, ns = ...
local feature = "updateNotice"

-- Use the release version as the ID and leave sections empty for a release without news.
local announcementID = "0.8.1"
local sections = {
    { title = "", text = "Исправлена отправка анонсов на полях боя через SHIFT + ЛКМ. Теперь при захвате точки в чате указана атакующая фракция.\n\nДаркспир полностью озвучен для обеих фракций." },
}
local window, checked
local function VisibleSections()
    local visible = {}
    for _, section in ipairs(sections) do
        if type(section.text) == "string" and section.text:find("%S")
            and (not section.localLoot or ns.DungeonLootRanks) then
            visible[#visible + 1] = section
        end
    end
    return visible
end

function ns.ShowUpdateNotice(preview)
    local visible = VisibleSections()
    local hasNews = #visible > 0
    if not hasNews and not preview then return false end
    window = window or ns.BuildUpdateNotice(visible, feature)
    window:RefreshSetting()
    window:Show()
    return hasNews
end

ns.AddSetting(feature, "Новые функции", function()
    if window then window:RefreshSetting() end
end)

ns.On("PLAYER_ENTERING_WORLD", function()
    if checked or #VisibleSections() == 0 then return end
    checked = true
    local seen = ns.db.seenUpdateNotices
    if type(seen) ~= "table" then
        seen = {}
        ns.db.seenUpdateNotices = seen
    end
    if seen[announcementID] then return end
    if ns.isNewInstall or not ns.Enabled(feature) then
        seen[announcementID] = true
        return
    end

    C_Timer.After(2, function()
        if ns.Enabled(feature) then ns.ShowUpdateNotice() end
        seen[announcementID] = true
    end)
end)

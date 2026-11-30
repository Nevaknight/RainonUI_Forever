local _, ns = ...
local feature = "updateNotice"

-- Use the release version as the ID and leave sections empty for a release without news.
local announcementID = "0.7.0"
local sections = {
    { title = "Кнопки анонсов в Низине Арати", text = "Во вкладке PvP включите «Арати: кнопки анонсов». Для каждой из пяти точек можно одним нажатием сообщить команде о противнике в скрытности или о подходе двух, трёх либо четырёх и более врагов. Наведите курсор на кнопку, чтобы увидеть точный текст сообщения. Панель работает и при скрытых таймерах." },
    { title = "Озвучка Арати", text = "Добавлены десять фраз для атак и захватов Альянса. Включите их через PvP / Выбрать звуки / Низина Арати. Озвучка точек теперь работает с первой секунды матча. Захват озвучивается, даже если аддон пропустил отметку атаки на карте." },
    { title = "Сигнал перед стартом", text = "За 10 секунд до начала матча звучит предупреждение. Оно работает на всех четырёх поддерживаемых полях боя при включённых PvP-функциях, даже если окно таймеров скрыто." },
    { title = "Клики по значку у миникарты", text = "В /rsf / Общие / Клики по значку можно назначить окна и вкладки на левую и правую кнопки, сочетания с Shift или Alt и нажатие колеса. Перетаскивание значка больше не открывает настройки. Вкладки «Общие» и PvP теперь прокручиваются, а значок PvP соответствует вашей фракции." },
    { title = "Напоминания о жетонах", text = "Если после траты осталось 20-24 жетона, зелёное напоминание появится, если вы ещё не видели его за этот вход. Число в открытом напоминании обновляется сразу, а время показа остаётся прежним - 30 секунд." },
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

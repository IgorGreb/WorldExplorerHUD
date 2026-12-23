local addonName, WE = ...

--[[
Explorer's Journal: zones grouped by continent on the left, details of the
selected zone on the right (what is left to find, secrets, what is found).
BuildModel() and BuildDetail() are pure data (unit-tested); the frame only
renders them.
]]

WE.Journal = {}
local Journal = WE.Journal
local Style = WE.Style
local C = Style.COLORS

local CONTINENT_ORDER = { ["Eastern Kingdoms"] = 1, ["Kalimdor"] = 2 }
local FILTERS = { "all", "incomplete", "visited" }
local LIST_W, DETAIL_W = 236, 372
local ROW_H = 36

---------------------------------------------------------------------------
-- Model
---------------------------------------------------------------------------

-- Search text matches the zone name (English or shown) or one of its places.
local function MatchesSearch(needle, meta, key, name)
    if needle == "" then return true end
    if name:lower():find(needle, 1, true) or key:lower():find(needle, 1, true) then return true end
    for _, pt in ipairs(meta and meta.discoveryPoints or {}) do
        if pt.name:lower():find(needle, 1, true)
            or WE:GetLocalizedPointName(pt):lower():find(needle, 1, true) then
            return true
        end
    end
    return false
end

-- filter: "all" | "incomplete" | "visited". Totals always cover every zone.
function Journal:BuildModel(accountScope, filter, search)
    filter = filter or "all"
    local needle = (search or ""):trim():lower()
    local sectionsByName, sections = {}, {}
    local model = { areasDone = 0, areasTotal = 0, secretsDone = 0, secretsTotal = 0, visited = 0, sections = sections, other = {} }

    for key, meta in pairs(WE.ZoneData) do
        local st = WE.Tracker:GetZoneStats(key, accountScope)
        local visited = st.status ~= "UNEXPLORED"
        local contKey = meta.continent or ""
        local sec = sectionsByName[contKey]
        if not sec then
            sec = { key = contKey, name = WE:GetContinentName(meta.continent), done = 0, total = 0, rows = {} }
            sectionsByName[contKey] = sec
            table.insert(sections, sec)
        end
        sec.done = sec.done + st.subFound
        sec.total = sec.total + (st.subTotal or 0)
        model.areasDone = model.areasDone + st.subFound
        model.areasTotal = model.areasTotal + (st.subTotal or 0)
        model.secretsDone = model.secretsDone + st.secretsDone
        model.secretsTotal = model.secretsTotal + st.secretsTotal
        if visited then model.visited = model.visited + 1 end

        local complete = st.status == "COMPLETE"
        local wanted = filter == "all" or (filter == "visited" and visited) or (filter == "incomplete" and not complete)
        if wanted and MatchesSearch(needle, meta, key, st.zoneName) then
            table.insert(sec.rows, {
                key = key,
                name = st.zoneName,
                isNew = meta.category == "FOREVER_NEW",
                levelMin = meta.levelRange and meta.levelRange[1],
                done = st.subFound, total = st.subTotal, pct = st.mapPct,
                complete = complete,
                visited = visited,
            })
        end
    end

    for _, sec in ipairs(sections) do
        table.sort(sec.rows, function(a, b)
            if (a.levelMin or 0) ~= (b.levelMin or 0) then return (a.levelMin or 0) < (b.levelMin or 0) end
            return a.name < b.name
        end)
    end
    table.sort(sections, function(a, b)
        local oa, ob = CONTINENT_ORDER[a.key] or 99, CONTINENT_ORDER[b.key] or 99
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)

    -- Visited zones the database does not know: nothing to complete there.
    for _, z in ipairs(WE.Tracker:GetExploredZonesList(accountScope)) do
        if not WE:GetZoneMeta(z.zoneKey) then
            model.visited = model.visited + 1
            if filter ~= "incomplete" and MatchesSearch(needle, nil, z.zoneKey, z.zoneName) then
                table.insert(model.other, { key = z.zoneKey, name = z.zoneName, subCount = z.subCount })
            end
        end
    end

    model.pct = model.areasTotal > 0 and math.floor(model.areasDone / model.areasTotal * 100 + 0.5) or 0
    return model
end

-- Everything the right-hand pane shows for one zone.
function Journal:BuildDetail(zoneKey, accountScope)
    local st = WE.Tracker:GetZoneStats(zoneKey, accountScope)
    local d = { key = zoneKey, stats = st, missing = {}, secrets = {}, found = {}, extra = {}, quests = {} }
    d.levelMin = st.meta and st.meta.levelRange and st.meta.levelRange[1]
    d.levelMax = st.meta and st.meta.levelRange and st.meta.levelRange[2]

    d.missing = WE.Tracker:GetMissingPlaces(zoneKey, accountScope)
    for _, place in ipairs(WE.MapPins:GetPlaces(zoneKey)) do
        if place.kind == "secret" then
            table.insert(d.secrets, place)
        elseif place.discovered then
            table.insert(d.found, place.title)
        elseif place.kind == "custom" then
            table.insert(d.missing, place)
        end
    end
    -- Secrets kept out of the list because hints are switched off.
    d.hiddenSecrets = st.secretsTotal - #d.secrets
    for name in pairs(st.source and st.source.extraSubzones or {}) do table.insert(d.extra, name) end
    for _, q in ipairs(WE.Tracker:GetCompletedQuestList(zoneKey, accountScope) or {}) do table.insert(d.quests, q.title) end
    table.sort(d.found)
    table.sort(d.extra)
    return d
end

---------------------------------------------------------------------------
-- Map helper
---------------------------------------------------------------------------

function Journal:GetZoneMapID(zoneKey)
    return WE:GetZoneMapID(zoneKey)
end

function Journal:OpenOnMap(zoneKey)
    local mapID = self:GetZoneMapID(zoneKey)
    if not mapID or not WorldMapFrame then return end
    if not WorldMapFrame:IsShown() then
        if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
    end
    if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(mapID) end
end

---------------------------------------------------------------------------
-- Zone list (left)
---------------------------------------------------------------------------

local frame
local searchText = ""
local rowPool, usedRows = {}, {}
local linePool, usedLines = {}, {}

local function Release(used, pool)
    for _, r in ipairs(used) do
        r:Hide()
        table.insert(pool, r)
    end
    wipe(used)
end

local function CreateRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(LIST_W, ROW_H)

    row.selected = row:CreateTexture(nil, "BACKGROUND")
    row.selected:SetAllPoints(true)
    row.selected:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.16)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(true)
    hl:SetColorTexture(1, 1, 1, 0.06)

    row.count = Style.Text(row, "GameFontHighlightSmall")
    row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -5)
    row.name = Style.Text(row, "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -4)
    row.name:SetPoint("TOPRIGHT", row.count, "TOPLEFT", -6, 1)

    row.bar = Style.CreateBar(row, 6)
    row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 9, 6)
    row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -9, 6)

    row:SetScript("OnClick", function(self)
        if self.zoneKey then Journal:SelectZone(self.zoneKey) end
    end)
    return row
end

local function AddRow(y, zoneKey, name, height)
    local row = table.remove(rowPool) or CreateRow(frame.list)
    row:SetHeight(height)
    row:SetPoint("TOPLEFT", frame.list, "TOPLEFT", 0, -y)
    row.zoneKey = zoneKey
    row.name:SetText(name)
    row.count:SetText("")
    row.bar:Hide()
    if zoneKey and zoneKey == WorldExplorerCharDB.journalZone then row.selected:Show() else row.selected:Hide() end
    row:Show()
    table.insert(usedRows, row)
    return row
end

local function SetColor(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

local function RenderList(model)
    Release(usedRows, rowPool)
    local y = 4
    frame.selectedY = nil

    local function Header(text, count)
        local row = AddRow(y, nil, text, 22)
        SetColor(row.name, C.gold)
        SetColor(row.count, C.quiet)
        row.count:SetText(count or "")
        y = y + 24
    end

    for _, sec in ipairs(model.sections) do
        if #sec.rows > 0 then
            Header(sec.name, string.format(WE:L("countOf"), sec.done, sec.total))
            for _, z in ipairs(sec.rows) do
                local row = AddRow(y, z.key, (z.isNew and (WE:L("foreverTag") .. " ") or "") .. z.name, ROW_H)
                SetColor(row.name, z.visited and C.text or C.quiet)
                SetColor(row.count, z.complete and C.gold or C.quiet)
                if z.total then
                    row.count:SetText(string.format(WE:L("countOf"), z.done, z.total))
                    row.bar:Show()
                    Style.SetBar(row.bar, z.pct)
                end
                if z.key == WorldExplorerCharDB.journalZone then frame.selectedY = y end
                y = y + ROW_H
            end
            y = y + 6
        end
    end

    if #model.other > 0 then
        Header(WE:L("journalOther"))
        for _, z in ipairs(model.other) do
            local row = AddRow(y, z.key, z.name, 22)
            SetColor(row.name, C.text)
            SetColor(row.count, C.quiet)
            row.count:SetText(tostring(z.subCount))
            if z.key == WorldExplorerCharDB.journalZone then frame.selectedY = y end
            y = y + 22
        end
    end

    if #usedRows == 0 then
        local row = AddRow(y, nil, WE:L("journalNothing"), 22)
        SetColor(row.name, C.quiet)
        y = y + 24
    end
    frame.list:SetHeight(y + 4)
end

---------------------------------------------------------------------------
-- Zone details (right)
---------------------------------------------------------------------------

-- One line of the details pane: text, optionally with a tracking button.
local function CreateLine(parent)
    local line = CreateFrame("Frame", nil, parent)
    line:SetWidth(DETAIL_W)
    line.text = Style.Text(line, "GameFontHighlightSmall")
    line.text:SetPoint("TOPLEFT", line, "TOPLEFT", 4, -5)
    line.text:SetWordWrap(true)
    line.btn = Style.CreateButton(line, 86, 20, function(self)
        local l = self.line
        WE.MapPins:Track(l.zoneKey, l.place)
    end)
    line.btn.line = line
    line.btn:SetPoint("TOPRIGHT", line, "TOPRIGHT", -4, -1)
    return line
end

local function RenderDetail(d)
    Release(usedLines, linePool)
    local st = d.stats
    local y = 0

    local function Add(text, font, color, place)
        local line = table.remove(linePool) or CreateLine(frame.detail)
        line:SetPoint("TOPLEFT", frame.detail, "TOPLEFT", 0, -y)
        line.text:SetFontObject(font)
        SetColor(line.text, color)
        line.text:SetWidth(place and (DETAIL_W - 100) or (DETAIL_W - 8))
        line.text:SetText(text)
        line.zoneKey, line.place = d.key, place
        if place then
            local tracked = WE.MapPins:IsTracked(d.key, place.kind, place.key)
            line.btn:SetText(WE:L(tracked and "btnStop" or "btnTrack"))
            line.btn:Show()
        else
            line.btn:Hide()
        end
        local h = math.max((line.text:GetStringHeight() or 12) + 10, 22)
        line:SetHeight(h)
        line:Show()
        table.insert(usedLines, line)
        y = y + h
    end
    local function Section(key, n)
        if y > 0 then y = y + 6 end
        Add(string.format(WE:L(key), n), "GameFontNormal", C.gold)
    end

    if not st.subTotal then
        Add(WE:L("noPlaceList"), "GameFontHighlightSmall", C.quiet)
    elseif st.subFound == st.subTotal then
        Add(WE:L("allFound"), "GameFontNormal", C.gold)
    end

    if #d.missing > 0 then
        Section("leftToFind", #d.missing)
        for _, place in ipairs(d.missing) do
            local text = place.title
            if place.yards then
                text = text .. "  |cffb5a88f" .. WE.MapPins:FormatDistanceText(place.yards, place.meters) .. "|r"
            end
            Add(text, "GameFontHighlightSmall", C.text, place)
        end
    end

    if st.secretsTotal > 0 then
        Section("secretsSection", st.secretsTotal)
        for _, sec in ipairs(d.secrets) do
            local text = (sec.discovered and "|cff1eff00" .. WE:L("secretFound") .. "|r " or "") .. sec.title
            local extra = sec.discovered and sec.description or (sec.hint and sec.hint ~= "" and sec.hint or sec.description)
            if extra and extra ~= "" then text = text .. "\n|cffb5a88f" .. extra .. "|r" end
            Add(text, "GameFontHighlightSmall", C.text, not sec.discovered and sec or nil)
        end
        if d.hiddenSecrets > 0 then
            Add(string.format(WE:L("secretsHidden"), d.hiddenSecrets), "GameFontHighlightSmall", C.quiet)
        end
    end

    local function TextList(key, list)
        if #list == 0 then return end
        Section(key, #list)
        Add(table.concat(list, ", "), "GameFontHighlightSmall", C.quiet)
    end
    TextList("foundSection", d.found)
    TextList("extraSection", d.extra)
    TextList("questsSection", d.quests)
    frame.detail:SetHeight(y + 8)

    frame.zoneName:SetText(st.zoneName)
    local parts = {}
    if d.levelMin then table.insert(parts, string.format(WE:L("journalLevels"), d.levelMin, d.levelMax or d.levelMin)) end
    if st.questsTotal then
        table.insert(parts, string.format(WE:L("statQuestsOf"), st.questsDone, st.questsTotal))
    else
        table.insert(parts, string.format(WE:L("statQuests"), st.questsTurnedIn))
    end
    frame.zoneMeta:SetText(table.concat(parts, "  •  "))
    if st.subTotal then
        frame.zoneBar:Show()
        Style.SetBar(frame.zoneBar, st.mapPct, string.format(WE:L("barPlaces"), st.subFound, st.subTotal))
    else
        frame.zoneBar:Hide()
    end
    if WE:GetZoneMapID(d.key) then frame.mapBtn:Show() else frame.mapBtn:Hide() end
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function CreateScroll(parent, name, width)
    local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 10)
    scroll:SetScrollChild(content)
    return scroll, content
end

local function CreateJournalFrame()
    local f = CreateFrame("Frame", "WorldExplorerJournal", UIParent, "BackdropTemplate")
    f:SetSize(720, 500)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    Style.ApplyPanel(f, 16, 0.97)
    Style.AddHeader(f, 28)
    Style.MakeMovable(f, "journalPos")
    Style.RestorePosition(f, "journalPos")
    table.insert(UISpecialFrames, "WorldExplorerJournal")

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("CENTER", f, "TOP", 0, -18)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() f:Hide() end)

    -- left: search, filter, scope, zone list
    local search = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    search:SetSize(272, 24)
    search:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -42)
    if search.SetBackdrop then
        search:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        search:SetBackdropColor(C.inset[1], C.inset[2], C.inset[3], 1)
        search:SetBackdropBorderColor(C.bronze[1], C.bronze[2], C.bronze[3], 0.8)
    end
    search:SetAutoFocus(false)
    search:SetFontObject("GameFontHighlight")
    search:SetTextInsets(8, 8, 0, 0)
    search:SetMaxLetters(40)
    search.placeholder = Style.Text(search, "GameFontHighlightSmall", C.quiet)
    search.placeholder:SetPoint("LEFT", search, "LEFT", 8, 0)
    search:SetScript("OnTextChanged", function(self)
        searchText = self:GetText() or ""
        if searchText == "" then self.placeholder:Show() else self.placeholder:Hide() end
        Journal:Refresh()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.search = search

    f.filter = Style.CreateDropdown(f, 133, function()
        local items = {}
        for _, v in ipairs(FILTERS) do table.insert(items, { value = v, text = WE:L("filter_" .. v) }) end
        return items
    end, function() return WorldExplorerCharDB.journalFilter end,
    function(v) WE.Options:Set("journalFilter", v) end)
    f.filter:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)

    f.scope = Style.CreateDropdown(f, 133, function()
        return { { value = false, text = WE:L("menuScopeChar") }, { value = true, text = WE:L("menuScopeAccount") } }
    end, function() return WorldExplorerCharDB.accountScope and true or false end,
    function(v) WE.Options:Set("accountScope", v) end)
    f.scope:SetPoint("LEFT", f.filter, "RIGHT", 6, 0)

    local left = Style.AddInset(f)
    left:SetPoint("TOPLEFT", f.filter, "BOTTOMLEFT", 0, -6)
    left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 36)
    left:SetWidth(272)
    f.listScroll, f.list = CreateScroll(left, "WorldExplorerJournalScroll", LIST_W)
    f.listScroll:SetPoint("TOPLEFT", left, "TOPLEFT", 4, -2)
    f.listScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -30, 2)

    f.summary = Style.Text(f, "GameFontHighlightSmall", C.quiet)
    f.summary:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 15)
    f.summary:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -190, 15)

    -- right: the selected zone
    local right = Style.AddInset(f)
    right:SetPoint("TOPLEFT", f, "TOPLEFT", 294, -42)
    right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 36)
    f.zoneName = Style.Text(right, "GameFontNormalLarge", C.gold)
    f.zoneName:SetPoint("TOPLEFT", right, "TOPLEFT", 10, -9)
    f.zoneName:SetPoint("TOPRIGHT", right, "TOPRIGHT", -10, -9)
    f.zoneMeta = Style.Text(right, "GameFontHighlightSmall", C.quiet)
    f.zoneMeta:SetPoint("TOPLEFT", f.zoneName, "BOTTOMLEFT", 0, -4)
    f.zoneMeta:SetPoint("TOPRIGHT", f.zoneName, "BOTTOMRIGHT", 0, -4)
    f.zoneBar = Style.CreateBar(right, 16)
    f.zoneBar:SetPoint("TOPLEFT", right, "TOPLEFT", 11, -48)
    f.zoneBar:SetPoint("TOPRIGHT", right, "TOPRIGHT", -11, -48)
    f.detailScroll, f.detail = CreateScroll(right, "WorldExplorerJournalDetailScroll", DETAIL_W)
    f.detailScroll:SetPoint("TOPLEFT", right, "TOPLEFT", 6, -72)
    f.detailScroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -30, 4)

    f.mapBtn = Style.CreateButton(f, 170, 22, function() Journal:OpenOnMap(WorldExplorerCharDB.journalZone) end)
    f.mapBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 9)

    f:Hide()
    return f
end

function Journal:Refresh()
    if not frame or not frame:IsShown() then return end
    local accountScope = WorldExplorerCharDB.accountScope
    local model = self:BuildModel(accountScope, WorldExplorerCharDB.journalFilter, searchText)

    frame.title:SetText(WE:L("journalTitle"))
    frame.search.placeholder:SetText(WE:L("searchPlaceholder"))
    frame.mapBtn:SetText(WE:L("btnOpenMap"))
    frame.filter:Sync()
    frame.scope:Sync()
    frame.summary:SetText(string.format(WE:L("journalTotal"), model.areasDone, model.areasTotal, model.pct,
        model.secretsDone, model.secretsTotal, model.visited))
    RenderList(model)
    RenderDetail(self:BuildDetail(WorldExplorerCharDB.journalZone, accountScope))
end

function Journal:SelectZone(zoneKey)
    WorldExplorerCharDB.journalZone = zoneKey
    if frame then frame.detailScroll:SetVerticalScroll(0) end
    self:Refresh()
end

-- The zone to open with: the asked one, else where the player is, else the last one.
local function PickZone(zoneKey)
    local ctx = WE:GetCurrentZone()
    local last = WorldExplorerCharDB.journalZone
    return zoneKey or (ctx and ctx.key) or last or "Elwynn Forest"
end

function Journal:OpenZone(zoneKey)
    if not frame then frame = CreateJournalFrame() end
    frame.search:SetText("")
    searchText = ""
    frame:Show()
    self:SelectZone(PickZone(zoneKey))
    -- bring the selected zone into view
    local view = frame.listScroll:GetHeight() or 0
    local maxScroll = math.max((frame.list:GetHeight() or 0) - view, 0)
    frame.listScroll:SetVerticalScroll(math.min(math.max((frame.selectedY or 0) - 80, 0), maxScroll))
end

function Journal:Toggle(forceShow)
    if frame and frame:IsShown() then
        if not forceShow then frame:Hide() end
        return
    end
    self:OpenZone()
end

function Journal:GetFrame() return frame end
function Journal:GetUsedRows() return usedRows end
function Journal:GetUsedLines() return usedLines end

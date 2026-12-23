local addonName, WE = ...

--[[
HUD: the current zone, one progress bar and the nearest place still to be found.
Long lists live in the Explorer's Journal.
]]

WE.UI = {}
local UI = WE.UI
local Style = WE.Style
local C = Style.COLORS

local WIDTH = 250
local PAD = 12
local TOOLTIP_PLACES = 8

local function OpenContextMenu(owner)
    local function toggle(key) return function() WE.Options:Toggle(key) end end
    local account = WorldExplorerCharDB.accountScope
    Style.ToggleMenu(owner, {
        { text = WE:L("menuScopeChar"), checked = not account, onClick = function() WE.Options:Set("accountScope", false) end },
        { text = WE:L("menuScopeAccount"), checked = account, onClick = function() WE.Options:Set("accountScope", true) end },
        { text = WE:L("optCompact"), checked = WorldExplorerCharDB.hudCompact, onClick = toggle("hudCompact") },
        { text = WE:L("optLocked"), checked = WorldExplorerCharDB.locked, onClick = toggle("locked") },
        { text = WE:L("btnJournal"), onClick = function() WE.Journal:Toggle(true) end },
        { text = WE:L("menuSettings"), onClick = function() WE.Settings:Open() end },
        { text = WE:L("menuHide"), onClick = function()
            WE.Options:Set("showHUD", false)
            DEFAULT_CHAT_FRAME:AddMessage(WE:L("hudHidden"))
        end },
    })
end

local function ShowTooltip(owner)
    local scope = WorldExplorerCharDB.accountScope
    local stats = WE.Tracker:GetZoneStats(nil, scope)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(stats.zoneName, 1, 0.82, 0)
    GameTooltip:AddDoubleLine(WE:L("scopeLabel"), WE:L(scope and "scopeValAccount" or "scopeValChar"), 0.7, 0.7, 0.7, 1, 1, 1)
    GameTooltip:AddLine(" ")

    if not stats.subTotal then
        GameTooltip:AddLine(WE:L("noPlaceList"), 0.8, 0.8, 0.8, true)
    else
        local missing = WE.Tracker:GetMissingPlaces(stats.zoneKey, scope)
        if #missing == 0 then
            GameTooltip:AddLine(WE:L("allFound"), 1, 0.82, 0)
        else
            GameTooltip:AddLine(string.format(WE:L("leftToFind"), #missing), 0.5, 0.85, 1)
            for i = 1, math.min(#missing, TOOLTIP_PLACES) do
                local m = missing[i]
                local dist = m.yards and WE.MapPins:FormatDistanceText(m.yards, m.meters) or " "
                GameTooltip:AddDoubleLine("  " .. m.title, dist, 0.94, 0.9, 0.82, 0.7, 0.7, 0.7)
            end
            if #missing > TOOLTIP_PLACES then
                GameTooltip:AddLine(string.format(WE:L("moreItems"), #missing - TOOLTIP_PLACES), 0.7, 0.7, 0.7)
            end
        end
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(WE:L("hudHintNearest"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(WE:L("hudHintClicks"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function HideTooltip() GameTooltip:Hide() end

local function OnMouseUp(self, button)
    if button == "RightButton" then
        HideTooltip()
        OpenContextMenu(self)
    elseif button == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() then
        WE.Journal:Toggle()
    end
end

function UI:Init()
    local f = CreateFrame("Frame", "WorldExplorerMiniWidget", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, 60)
    Style.ApplyPanel(f)
    Style.AddHeader(f, 24)
    Style.MakeMovable(f, "pos", true)
    f:SetScript("OnMouseUp", OnMouseUp)
    f:SetScript("OnEnter", ShowTooltip)
    f:SetScript("OnLeave", HideTooltip)

    f.settingsBtn = Style.CreateIconButton(f, 16, "Interface\\Icons\\INV_Misc_Gear_01", "menuSettings",
        function() WE.Settings:Open() end)
    f.settingsBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, -8)
    f.journalBtn = Style.CreateIconButton(f, 16, "Interface\\Icons\\INV_Misc_Book_09", "btnJournal",
        function() WE.Journal:Toggle() end)
    f.journalBtn:SetPoint("RIGHT", f.settingsBtn, "LEFT", -6, 0)

    f.title = Style.Text(f, "GameFontNormal", C.gold)
    f.title:SetPoint("LEFT", f, "TOPLEFT", PAD, -16)
    f.title:SetPoint("RIGHT", f.journalBtn, "LEFT", -6, 0)

    f.mapBar = Style.CreateBar(f, 16)
    f.mapBar:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -36)
    f.mapBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -36)

    -- Shown instead of the bar when the database has no place list for the zone.
    f.noList = Style.Text(f, "GameFontHighlightSmall", C.quiet)
    f.noList:SetPoint("LEFT", f.mapBar, "LEFT", 0, 0)
    f.noList:SetPoint("RIGHT", f.mapBar, "RIGHT", 0, 0)

    f.stats = Style.Text(f, "GameFontHighlightSmall", C.text)
    f.stats:SetPoint("TOPLEFT", f.mapBar, "BOTTOMLEFT", 0, -7)
    f.stats:SetPoint("TOPRIGHT", f.mapBar, "BOTTOMRIGHT", 0, -7)

    local n = CreateFrame("Button", nil, f)
    n:SetHeight(38)
    n:SetPoint("TOPLEFT", f, "TOPLEFT", PAD - 4, -76)
    n:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(PAD - 4), -76)
    n:RegisterForClicks("LeftButtonUp")
    f:EnableDragFrom(n)
    local line = n:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", n, "TOPLEFT", 4, 0)
    line:SetPoint("TOPRIGHT", n, "TOPRIGHT", -4, 0)
    line:SetHeight(1)
    line:SetColorTexture(C.bronze[1], C.bronze[2], C.bronze[3], 0.4)
    local hl = n:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(true)
    hl:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.08)
    n.label = Style.Text(n, "GameFontHighlightSmall", C.quiet)
    n.label:SetPoint("TOPLEFT", n, "TOPLEFT", 4, -6)
    n.arrow = Style.CreateArrow(n, 14)
    n.arrow:SetPoint("TOPLEFT", n, "TOPLEFT", 4, -21)
    n.dist = Style.Text(n, "GameFontNormalSmall", C.gold)
    n.dist:SetPoint("RIGHT", n, "TOPRIGHT", -4, -28)
    n.name = Style.Text(n, "GameFontHighlightSmall", C.text)
    n.name:SetPoint("LEFT", n, "TOPLEFT", 22, -28)
    n.name:SetPoint("RIGHT", n.dist, "LEFT", -6, 0)
    n:SetScript("OnClick", function(self)
        if self.place then WE.MapPins:Track(self.zoneKey, self.place) end
    end)
    n:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then OnMouseUp(f, button) end
    end)
    n:SetScript("OnEnter", ShowTooltip)
    n:SetScript("OnLeave", HideTooltip)
    n:Hide()
    f.nearest = n

    -- The arrow follows the camera smoothly; distances are updated by the 0.5 s tick.
    local acc = 0
    n:SetScript("OnUpdate", function(self, dt)
        acc = acc + dt
        if acc < 0.05 then return end
        acc = 0
        Style.UpdateArrow(self.arrow, self.bearing)
    end)

    self.frame = f
    self.scale = WorldExplorerCharDB.hudScale
    f:SetScale(self.scale)
    self:ResetPosition()
    Style.RestorePosition(f, "pos")
    self:ApplyAppearance()
    if WorldExplorerCharDB.showHUD == false then f:Hide() end
    self:Refresh()
end

-- Default place, or back to it after "pos" was cleared.
function UI:ResetPosition()
    if not self.frame then return end
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -220 / self.scale, -180 / self.scale)
end

-- Scale and background opacity. Offsets are measured in the frame's own scale,
-- so they are converted to keep the HUD where the player put it.
function UI:ApplyAppearance()
    local f = self.frame
    if not f then return end
    local scale = WorldExplorerCharDB.hudScale
    if scale ~= self.scale then
        local p = WorldExplorerCharDB.pos
        if p then
            local k = self.scale / scale
            p[3], p[4] = p[3] * k, p[4] * k
        end
        self.scale = scale
        f:SetScale(scale)
        if not Style.RestorePosition(f, "pos") then self:ResetPosition() end
    end
    Style.SetPanelAlpha(f, WorldExplorerCharDB.hudAlpha)
end

function UI:Layout()
    local f = self.frame
    if WorldExplorerCharDB.hudCompact then
        f.stats:Hide()
        f.nearest:Hide()
        f:SetHeight(62)
        return
    end
    f.stats:Show()
    if f.nearest.place then
        f.nearest:Show()
        f:SetHeight(120)
    else
        f.nearest:Hide()
        f:SetHeight(82)
    end
end

-- Called every 0.5 s: the nearest place changes as the player moves.
function UI:UpdateNearest()
    local f = self.frame
    if not f or not f:IsShown() or WorldExplorerCharDB.hudCompact then return end
    local place, zoneKey = WE.Tracker:GetNearestMissing(WorldExplorerCharDB.accountScope)
    local n = f.nearest
    local had = n.place ~= nil
    n.place, n.zoneKey = place, zoneKey
    if place then
        n.bearing = place.bearing
        n.name:SetText(place.title)
        n.dist:SetText(WE.MapPins:FormatDistanceText(place.yards, place.meters))
        Style.UpdateArrow(n.arrow, place.bearing)
    end
    if had ~= (place ~= nil) then self:Layout() end
end

function UI:Refresh()
    local f = self.frame
    if not f then return end
    local stats = WE.Tracker:GetZoneStats(nil, WorldExplorerCharDB.accountScope)

    local tag = (stats.meta and stats.meta.category == "FOREVER_NEW") and (WE:L("foreverTag") .. " ") or ""
    f.title:SetText(tag .. stats.zoneName)

    local parts = {}
    if stats.subTotal then
        f.mapBar:Show()
        f.noList:Hide()
        Style.SetBar(f.mapBar, stats.mapPct, string.format(WE:L("barPlaces"), stats.subFound, stats.subTotal))
    else
        f.mapBar:Hide()
        f.noList:Show()
        f.noList:SetText(WE:L("noPlaceListShort"))
        table.insert(parts, string.format(WE:L("statPlaces"), stats.subFound + stats.extraFound + stats.customFound))
    end
    if stats.questsTotal then
        table.insert(parts, string.format(WE:L("statQuestsOf"), stats.questsDone, stats.questsTotal))
    else
        table.insert(parts, string.format(WE:L("statQuests"), stats.questsTurnedIn))
    end
    if stats.secretsTotal > 0 then
        table.insert(parts, string.format(WE:L("statSecrets"), stats.secretsDone, stats.secretsTotal))
    end
    f.stats:SetText(table.concat(parts, " • "))
    f.nearest.label:SetText(WE:L("nearestLabel"))

    self:UpdateNearest()
    self:Layout()
end

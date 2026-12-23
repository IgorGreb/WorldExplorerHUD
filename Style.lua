local addonName, WE = ...

--[[
Shared look of every addon window: dark panel, bronze border, gold titles.
Only plain textures and the oldest Blizzard templates are used, so the windows
look the same on WoW Forever, Classic Era and TBC Anniversary.
]]

WE.Style = {}
local Style = WE.Style

local WHITE = "Interface\\Buttons\\WHITE8X8"
local BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local ARROW_TEXTURE = "Interface\\AddOns\\WorldExplorerHUD\\Media\\Arrow"

Style.COLORS = {
    gold = { 1.00, 0.82, 0.00 },
    bronze = { 0.72, 0.56, 0.28 },
    text = { 0.94, 0.90, 0.82 },
    quiet = { 0.71, 0.66, 0.56 },
    panel = { 0.09, 0.075, 0.06 },
    header = { 0.17, 0.13, 0.08 },
    inset = { 0.05, 0.04, 0.03 },
    progress = { 0.16, 0.50, 0.72 },
    complete = { 0.80, 0.58, 0.06 },
    unknown = { 0.40, 0.40, 0.40 },
}
local C = Style.COLORS

---------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------

function Style.ApplyPanel(f, edgeSize, alpha)
    if not f.SetBackdrop then return end
    f:SetBackdrop({
        bgFile = WHITE,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = edgeSize or 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropBorderColor(C.bronze[1], C.bronze[2], C.bronze[3], 1)
    Style.SetPanelAlpha(f, alpha or 0.95)
end

-- Only the background fades: text and bars stay readable.
function Style.SetPanelAlpha(f, alpha)
    if f.SetBackdropColor then f:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], alpha) end
    if f.header then f.header:SetAlpha(alpha) end
end

-- Title strip along the top edge of a panel.
function Style.AddHeader(f, height)
    local bg = f:CreateTexture(nil, "BORDER")
    bg:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
    bg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    bg:SetHeight(height)
    bg:SetColorTexture(C.header[1], C.header[2], C.header[3], 1)
    f.header = bg
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", bg, "BOTTOMLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", bg, "BOTTOMRIGHT", 0, 0)
    line:SetHeight(1)
    line:SetColorTexture(C.bronze[1], C.bronze[2], C.bronze[3], 0.8)
    f.headerLine = line
    return bg
end

function Style.AddInset(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        f:SetBackdropColor(C.inset[1], C.inset[2], C.inset[3], 0.9)
        f:SetBackdropBorderColor(C.bronze[1], C.bronze[2], C.bronze[3], 0.45)
    end
    return f
end

function Style.Text(parent, font, color, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    if width then fs:SetWidth(width) end
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

---------------------------------------------------------------------------
-- Bars and buttons
---------------------------------------------------------------------------

function Style.CreateBar(parent, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetHeight(height)
    bar:SetStatusBarTexture(BAR_TEXTURE)
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(0)

    local border = bar:CreateTexture(nil, "BACKGROUND", nil, -2)
    border:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(C.bronze[1], C.bronze[2], C.bronze[3], 0.8)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetAllPoints(true)
    bg:SetColorTexture(0.04, 0.035, 0.03, 1)

    bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.label:SetPoint("CENTER", bar, "CENTER", 0, 0)
    return bar
end

-- Blue while in progress, gold when everything is found.
function Style.SetBar(bar, pct, text)
    local c = pct >= 100 and C.complete or C.progress
    bar:SetValue(pct)
    bar:SetStatusBarColor(c[1], c[2], c[3])
    bar.label:SetText(text or "")
end

function Style.CreateButton(parent, width, height, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, height or 22)
    btn:SetScript("OnClick", onClick)
    return btn
end

function Style.CreateIconButton(parent, size, icon, tooltipKey, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(size, size)
    local border = btn:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(C.bronze[1], C.bronze[2], C.bronze[3], 1)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints(true)
    btn.icon:SetTexture(icon)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(true)
    hl:SetColorTexture(1, 1, 1, 0.25)
    btn:SetScript("OnClick", onClick)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(WE:L(tooltipKey), 1, 0.82, 0)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return btn
end

---------------------------------------------------------------------------
-- Direction arrow
---------------------------------------------------------------------------

function Style.CreateArrow(parent, size)
    local tex = parent:CreateTexture(nil, "OVERLAY")
    tex:SetSize(size, size)
    tex:SetTexture(ARROW_TEXTURE)
    tex:Hide()
    return tex
end

-- bearing: radians counterclockwise from north, or nil. The game gives no
-- facing in instances; the arrow is hidden there and the distance remains.
function Style.UpdateArrow(tex, bearing)
    local facing = bearing and GetPlayerFacing and GetPlayerFacing()
    if not facing then
        tex:Hide()
        return
    end
    tex:SetRotation(bearing - facing)
    tex:Show()
end

---------------------------------------------------------------------------
-- Popup menu (dropdowns and the HUD right-click menu)
---------------------------------------------------------------------------

local MENU_ROW = 20
local catcher, menu
local menuRows = {}

local function CloseMenu()
    if catcher then catcher:Hide() end
end
Style.CloseMenu = CloseMenu

local function CreateMenu()
    -- An invisible full-screen button behind the menu closes it on any click outside.
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    catcher:SetScript("OnClick", CloseMenu)
    -- ...and so does hiding the window it belongs to.
    catcher:SetScript("OnUpdate", function(self)
        if self.owner and not self.owner:IsVisible() then CloseMenu() end
    end)
    menu = CreateFrame("Frame", "WorldExplorerMenu", catcher, "BackdropTemplate")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    Style.ApplyPanel(menu, 12, 0.98)
    catcher:Hide()
end

local function GetMenuRow(i)
    local row = menuRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, menu)
    row:SetHeight(MENU_ROW)
    row:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6 - (i - 1) * MENU_ROW)
    row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -6, -6 - (i - 1) * MENU_ROW)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(true)
    hl:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.15)
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetSize(16, 16)
    row.check:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    row.text = Style.Text(row, "GameFontHighlightSmall", C.text)
    row.text:SetPoint("LEFT", row, "LEFT", 20, 0)
    row:SetScript("OnClick", function(self)
        local action = self.action
        CloseMenu()
        if action then action() end
    end)
    menuRows[i] = row
    return row
end

-- items: { { text = , checked = , onClick = }, ... }. Opening it again from the same owner closes it.
function Style.ToggleMenu(owner, items, minWidth)
    if not catcher then CreateMenu() end
    if catcher:IsShown() and catcher.owner == owner then
        CloseMenu()
        return
    end
    local width = minWidth or 0
    for i, item in ipairs(items) do
        local row = GetMenuRow(i)
        row.text:SetText(item.text)
        row.action = item.onClick
        if item.checked then row.check:Show() else row.check:Hide() end
        row:Show()
        width = math.max(width, (row.text:GetStringWidth() or 0) + 40)
    end
    for i = #items + 1, #menuRows do menuRows[i]:Hide() end
    catcher.owner = owner
    menu:SetSize(width, #items * MENU_ROW + 12)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    catcher:Show()
end

function Style.GetMenuRows() return menuRows end

-- Button that shows the current value and opens the list of choices.
-- getItems() -> { { text = , value = }, ... }
function Style.CreateDropdown(parent, width, getItems, getValue, setValue)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, 22)
    if btn.SetBackdrop then
        btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        btn:SetBackdropColor(C.inset[1], C.inset[2], C.inset[3], 1)
        btn:SetBackdropBorderColor(C.bronze[1], C.bronze[2], C.bronze[3], 0.8)
    end
    btn.text = Style.Text(btn, "GameFontHighlightSmall", C.text)
    btn.text:SetPoint("LEFT", btn, "LEFT", 8, 0)
    btn.text:SetPoint("RIGHT", btn, "RIGHT", -22, 0)
    local arrow = btn:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(20, 20)
    arrow:SetPoint("RIGHT", btn, "RIGHT", -1, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(true)
    hl:SetColorTexture(1, 1, 1, 0.06)
    btn:SetScript("OnClick", function(self)
        local items, current = {}, getValue()
        for _, it in ipairs(getItems()) do
            table.insert(items, {
                text = it.text, checked = it.value == current,
                onClick = function() setValue(it.value) end,
            })
        end
        Style.ToggleMenu(self, items, width)
    end)
    function btn:Sync()
        local current = getValue()
        for _, it in ipairs(getItems()) do
            if it.value == current then self.text:SetText(it.text) end
        end
    end
    return btn
end

---------------------------------------------------------------------------
-- Moving windows
---------------------------------------------------------------------------

-- Lets the player drag f (by itself or by one of its children) and stores the
-- position in WorldExplorerCharDB[key]. "locked" also applies when lockable.
function Style.MakeMovable(f, key, lockable)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    local function Start()
        if lockable and WorldExplorerCharDB.locked then return end
        f.isMoving = true
        f:StartMoving()
    end
    local function Stop()
        if not f.isMoving then return end
        f.isMoving = nil
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        WorldExplorerCharDB[key] = { point, relPoint, x, y }
    end
    f.EnableDragFrom = function(_, child)
        child:EnableMouse(true)
        child:RegisterForDrag("LeftButton")
        child:SetScript("OnDragStart", Start)
        child:SetScript("OnDragStop", Stop)
    end
    f:EnableDragFrom(f)
end

-- Returns true when a saved position was applied.
function Style.RestorePosition(f, key)
    local p = WorldExplorerCharDB and WorldExplorerCharDB[key]
    if not p then return false end
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    return true
end

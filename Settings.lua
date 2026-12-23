local addonName, WE = ...

--[[
Settings panel. Uses the modern Settings API (Settings.RegisterCanvasLayoutCategory)
when the client has it, and falls back to InterfaceOptions_AddCategory otherwise.
All widgets read/write through WE.Options, so the panel, minimap button and slash
commands always agree.
]]

WE.Settings = {}
local SettingsPanel = WE.Settings
local Style = WE.Style
local C = Style.COLORS

local PANEL_NAME = "World Explorer HUD"
local CONTENT_W = 560
local CONTROL_X = 250
local widgets = {}      -- every widget with a :Sync() method
local category = nil    -- Settings API category (modern clients)

-- Lays the options out from top to bottom; every option has a one-line explanation.
local function CreateBuilder(parent)
    local b = { y = 0 }

    local function Text(font, color, textKey, x)
        local fs = Style.Text(parent, font, color)
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -b.y)
        fs:SetWidth(CONTENT_W - x)
        function fs:Sync() self:SetText(WE:L(textKey)) end
        table.insert(widgets, fs)
        return fs
    end

    function b.Header(textKey)
        b.y = b.y + (b.y > 0 and 14 or 0)
        Text("GameFontNormal", C.gold, textKey, 0)
        local line = parent:CreateTexture(nil, "ARTWORK")
        line:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(b.y + 17))
        line:SetSize(CONTENT_W, 1)
        line:SetColorTexture(C.bronze[1], C.bronze[2], C.bronze[3], 0.6)
        b.y = b.y + 26
    end

    function b.Check(optionKey, textKey)
        local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        cb:SetSize(26, 26)
        cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -b.y)
        cb:SetScript("OnClick", function(self)
            WE.Options:Set(optionKey, self:GetChecked() and true or false)
        end)
        function cb:Sync() self:SetChecked(WE.Options:Get(optionKey) and true or false) end
        table.insert(widgets, cb)
        b.y = b.y + 3
        Text("GameFontHighlight", nil, textKey, 32)
        b.y = b.y + 16
        Text("GameFontHighlightSmall", C.quiet, textKey .. "Desc", 32)
        b.y = b.y + 21
        return cb
    end

    -- label and explanation on the left, control on the right
    local function Labeled(control, textKey)
        control:SetPoint("TOPLEFT", parent, "TOPLEFT", CONTROL_X, -(b.y + 3))
        Text("GameFontHighlight", nil, textKey, 4):SetWidth(CONTROL_X - 10)
        b.y = b.y + 16
        Text("GameFontHighlightSmall", C.quiet, textKey .. "Desc", 4):SetWidth(CONTROL_X - 10)
        b.y = b.y + 24
    end

    function b.Slider(optionKey, textKey, minV, maxV, step)
        local s = CreateFrame("Slider", nil, parent)
        s:SetSize(180, 18)
        s:SetOrientation("HORIZONTAL")
        s:EnableMouse(true)
        s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        s:SetMinMaxValues(minV, maxV)
        s:SetValueStep(step)
        s:SetObeyStepOnDrag(true)
        local track = s:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", s, "LEFT", 0, 0)
        track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
        track:SetHeight(4)
        track:SetColorTexture(C.bronze[1], C.bronze[2], C.bronze[3], 0.7)
        s.label = Style.Text(s, "GameFontHighlightSmall", C.gold)
        s.label:SetPoint("LEFT", s, "RIGHT", 10, 0)
        s:SetScript("OnValueChanged", function(self, value)
            value = math.floor(value / step + 0.5) * step
            self.label:SetText(string.format("%d%%", value * 100 + 0.5))
            if not self.syncing then WE.Options:Set(optionKey, value) end
        end)
        function s:Sync()
            local value = WE.Options:Get(optionKey)
            self.syncing = true
            self:SetValue(value)
            self.syncing = nil
            self.label:SetText(string.format("%d%%", value * 100 + 0.5))
        end
        table.insert(widgets, s)
        Labeled(s, textKey)
        return s
    end

    function b.Dropdown(textKey, getItems, getValue, setValue)
        local dd = Style.CreateDropdown(parent, 180, getItems, getValue, setValue)
        table.insert(widgets, dd)
        Labeled(dd, textKey)
        return dd
    end

    function b.Buttons(...)
        b.y = b.y + 2
        for i = 1, select("#", ...) do
            local def = select(i, ...)
            local btn = Style.CreateButton(parent, 200, 24, def.onClick)
            btn:SetPoint("TOPLEFT", parent, "TOPLEFT", (i - 1) * 208, -b.y)
            function btn:Sync() self:SetText(WE:L(def.textKey)) end
            table.insert(widgets, btn)
        end
        b.y = b.y + 32
    end
    return b
end

function SettingsPanel:Init()
    local panel = CreateFrame("Frame", "WorldExplorerSettingsPanel", UIParent)
    panel.name = PANEL_NAME
    panel:Hide()
    self.panel = panel

    local title = Style.Text(panel, "GameFontNormalLarge", C.gold)
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -14)
    title:SetText(PANEL_NAME)
    local subtitle = Style.Text(panel, "GameFontHighlightSmall", C.quiet)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    function subtitle:Sync() self:SetText(string.format(WE:L("settingsSubtitle"), WE.version)) end
    table.insert(widgets, subtitle)

    local scroll = CreateFrame("ScrollFrame", "WorldExplorerSettingsScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -56)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(content)
    local b = CreateBuilder(content)

    b.Header("secHUD")
    b.Check("showHUD", "optShowHUD")
    b.Check("hudCompact", "optCompact")
    b.Check("locked", "optLocked")
    self.scaleSlider = b.Slider("hudScale", "optScale", 0.7, 1.5, 0.05)
    self.alphaSlider = b.Slider("hudAlpha", "optAlpha", 0.2, 1, 0.05)
    b.Buttons({ textKey = "btnResetPositions", onClick = function() WE.Options:ResetPositions() end })

    b.Header("secMap")
    b.Check("showMapPins", "optMapPins")
    b.Check("showMinimapPins", "optMinimapPins")
    b.Check("minimapButton", "optMinimapButton")
    b.Check("showHints", "optHints")

    b.Header("secNotify")
    b.Check("toasts", "optToasts")
    b.Check("toastSound", "optToastSound")
    b.Check("chatMessages", "optChat")
    b.Buttons({ textKey = "btnTestToast", onClick = function()
        WE.Toast:Show("area", "Goldshire", WE:L("toastArea"), string.format(WE:L("toastProgress"), "Elwynn Forest", 3, 6), "Elwynn Forest")
    end })

    b.Header("secGeneral")
    b.Check("accountScope", "optAccountScope")
    self.langDropdown = b.Dropdown("optLang", function()
        return { { value = "enUS", text = "English" }, { value = "ukUA", text = "Українська" } }
    end, function() return WE.Locale:GetLang() end, function(v) WE.Options:Set("lang", v) end)
    self.unitDropdown = b.Dropdown("optDistance", function()
        local items = {}
        for _, u in ipairs(WE.Options.DISTANCE_UNITS) do table.insert(items, { value = u, text = WE:L("unit" .. u) }) end
        return items
    end, function() return WE.Options:Get("distanceUnit") end, function(v) WE.Options:Set("distanceUnit", v) end)
    b.Buttons({ textKey = "btnJournal", onClick = function() WE.Journal:Toggle(true) end })
    content:SetSize(CONTENT_W, b.y + 10)

    panel:SetScript("OnShow", function() SettingsPanel:Refresh() end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, PANEL_NAME)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
    self:Refresh()
end

function SettingsPanel:Refresh()
    for _, wdg in ipairs(widgets) do wdg:Sync() end
end

function SettingsPanel:Open()
    if category and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        -- Called twice: the first call may only open the frame on old clients.
        InterfaceOptionsFrame_OpenToCategory(self.panel)
        InterfaceOptionsFrame_OpenToCategory(self.panel)
    end
end

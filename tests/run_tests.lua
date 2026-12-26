-- Offline test harness: emulates the parts of the WoW API the addon uses.
-- Run from the repository root:  lua5.1 tests/run_tests.lua
local ADDON_DIR = arg[1] or "."
local chat = {}
local function noop() end

-- generic frame mock
local function NewFrame(name)
    local f = { scripts = {}, shown = true, w = 1000, h = 667 }
    local mt = { __index = function(t, k)
        if not k:match("^%u") then return nil end -- only methods; unset fields are nil as in the game
        return function(self, ...) return nil end
    end }
    setmetatable(f, mt)
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:HookScript(k, fn) self.scripts[k] = fn end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:GetFrameLevel() return 1 end
    function f:CreateTexture() return NewFrame() end
    function f:CreateFontString() local fs = NewFrame(); function fs:SetText(t) self.text = t end; return fs end
    function f:GetStatusBarTexture() return NewFrame() end
    function f:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
    function f:SetStatusBarColor(r, g, b) self.color = { r, g, b } end
    function f:SetValue(v) self.value = v end
    function f:SetText(t) self.text = t end
    function f:GetText() return self.text end
    function f:SetChecked(v) self.checked = v and true or false end
    function f:GetChecked() return self.checked end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetAlpha() return self.alpha or 1 end
    function f:SetParent(p) self.parent = p end
    if name then _G[name] = f end
    return f
end
CreateFrame = function(_, name) return NewFrame(name) end
UIParent = NewFrame()
Minimap = NewFrame("Minimap"); Minimap.w = 140
function Minimap:GetCenter() return 100, 100 end
function Minimap:GetEffectiveScale() return 1 end
GameTooltip = NewFrame()
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(chat, m) end }
string.trim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
PlaySound = function(id) Sounds = (Sounds or 0) + 1 end
UISpecialFrames = {}
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
time = os.time
securecallfunction = function(f, ...) return f(...) end
geterrorhandler = function() return function(e) error(e, 2) end end
ShiftDown = false
IsShiftKeyDown = function() return ShiftDown end
GetCursorPosition = function() return 0, 0 end
ShowUIPanel = function(f) f:Show() end
SettingsCalls = { registered = 0, opened = nil }
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
        return { panel = panel, name = name, GetID = function() return 4242 end }
    end,
    RegisterAddOnCategory = function() SettingsCalls.registered = SettingsCalls.registered + 1 end,
    OpenToCategory = function(id) SettingsCalls.opened = id end,
}
function InstallMockDBIcon()
    local lib = LibStub:NewLibrary("LibDBIcon-1.0", 1)
    MockDBIcon = { registered = {}, shown = {} }
    function lib:Register(name, obj, db) MockDBIcon.registered[name] = { obj = obj, db = db }; MockDBIcon.shown[name] = not db.hide end
    function lib:Show(name) MockDBIcon.shown[name] = true end
    function lib:Hide(name) MockDBIcon.shown[name] = false end
end
SlashCmdList = {}

-- world state
local state = { mapID = 1429, zoneText = "Елвінський ліс", subText = "", x = 0.5, y = 0.5, player = "Alice", completed = {} }
local maps = {
    [1429] = { name = "Елвінський ліс", mapType = 3, parentMapID = 1415 },
    [1415] = { name = "Східні королівства", mapType = 2, parentMapID = 947 },
    [9001] = { name = "Шахта Фарґодіп", mapType = 5, parentMapID = 1429 },
    [2001] = { name = "Isle of Zefris", mapType = 3, parentMapID = 1414 },
    [2002] = { name = "Острів Зефріс", mapType = 3, parentMapID = 1414 },
    [1453] = { name = "Stormwind City", mapType = 3, parentMapID = 1415 },
}
Enum = { UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 } }
C_Map = {
    GetBestMapForUnit = function() return state.mapID end,
    GetMapInfo = function(id) return maps[id] end,
    GetPlayerMapPosition = function(id)
        return { GetXY = function() return state.x, state.y end }
    end,
    GetMapWorldSize = function() return 3200, 2133 end,
}
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return state.completed[id] or false end,
    GetNumQuestLogEntries = function() return 3 end,
}
GetRealZoneText = function() return state.zoneText end
GetSubZoneText = function() return state.subText end
UnitName = function() return state.player end
GetRealmName = function() return "Forever" end
UnitClass = function() return "Mage", "MAGE" end
UnitRace = function() return "Human", "Human" end
UnitLevel = function() return 5 end
GetLocale = function() return "enUS" end
GetAddOnMetadata = function(_, f) if f == "Version" then return "0.5.0" end end
WorldMapFrame = NewFrame("WorldMapFrame")
WorldMapFrame.ScrollContainer = NewFrame(); WorldMapFrame.ScrollContainer.Child = NewFrame()
WorldMapFrame.shown = false
function WorldMapFrame:GetMapID() return state.viewMap or state.mapID end
function WorldMapFrame:SetMapID(id) state.viewMap = id end

-- Mock HereBeDragons(-Pins): records registered icons; a world icon is "visible"
-- when the world map shows exactly its uiMapID (showFlag 0 semantics).
MockPins = { world = {}, mini = {}, created = 0 }
function InstallMockHBD()
    if LibStub.libs["HereBeDragons-Pins-2.0"] then return end
    local hbd = LibStub:NewLibrary("HereBeDragons-2.0", 1)
    function hbd:GetZoneDistance(m1, x1, y1, m2, x2, y2)
        local dx, dy = (x2 - x1) * 3200, (y2 - y1) * 2133
        return math.sqrt(dx * dx + dy * dy)
    end
    local pins = LibStub:NewLibrary("HereBeDragons-Pins-2.0", 1)
    function pins:AddWorldMapIconMap(ref, icon, mapID, x, y, flag)
        assert(x >= 0 and x <= 1 and y >= 0 and y <= 1, "coords must be 0-1")
        assert(flag == 0, "pins must be limited to their own zone map")
        MockPins.world[icon] = { mapID = mapID, x = x, y = y }
        return true
    end
    function pins:RemoveWorldMapIcon(ref, icon) MockPins.world[icon] = nil end
    function pins:AddMinimapIconMap(ref, icon, mapID, x, y, parent, float)
        MockPins.mini[icon] = { mapID = mapID, x = x, y = y, float = float }
        return true
    end
    function pins:RemoveMinimapIcon(ref, icon) MockPins.mini[icon] = nil end
end
function WorldPins(filter)
    local out = {}
    for icon, d in pairs(MockPins.world) do
        if WorldMapFrame.shown and d.mapID == WorldMapFrame:GetMapID() and (not filter or filter(icon)) then
            table.insert(out, icon)
        end
    end
    return out
end
function MiniPins(filter)
    local out = {}
    for icon, d in pairs(MockPins.mini) do
        if not filter or filter(icon) then table.insert(out, icon) end
    end
    return out
end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- load addon in .toc order
local WE = {}
local function load(saved)
    WorldExplorerDB, WorldExplorerCharDB = saved, nil
    WE = {}
    LibStub = nil -- fresh library registry per load
    for line in io.lines(ADDON_DIR .. "/WorldExplorerHUD.toc") do
        line = line:gsub("\r$", "") -- packaged .toc files use CRLF
        if line:match("%.lua$") then
            local path = line:gsub("\\", "/")
            if path:match("^Libs/LibStub") or path:match("^Libs/CallbackHandler") or path:match("^Libs/LibDataBroker") then
                assert(loadfile(ADDON_DIR .. "/" .. path))() -- real libraries
                if path:match("^Libs/LibStub") then InstallMockHBD() end
            elseif path:match("^Libs/LibDBIcon") then
                if UseMockDBIcon then InstallMockDBIcon() end -- not in the repo (fetched by packager)
            elseif not path:match("^Libs/") then
                local chunk = assert(loadfile(ADDON_DIR .. "/" .. path))
                chunk("WorldExplorerHUD", WE)
            end
        end
    end
    -- fire ADDON_LOADED via the core event frame (last frame with OnEvent)
    return WE
end
local coreFrame
local realCreate = CreateFrame
CreateFrame = function(t, name, ...)
    if t == "Button" and name == nil and MockPins then MockPins.created = MockPins.created + 1 end
    local f = realCreate(t, name, ...)
    local orig = f.SetScript
    f.SetScript = function(self, k, fn) orig(self, k, fn); if k == "OnEvent" then coreFrame = self end end
    return f
end
local function fire(ev, ...) coreFrame.scripts.OnEvent(coreFrame, ev, ...) end
local function tick() coreFrame.scripts.OnUpdate(coreFrame, 0.6) end

local passed, failed = 0, 0
local function check(cond, msg)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end
local function goTo(mapID, x, y, sub, zoneText)
    state.mapID, state.x, state.y, state.subText = mapID, x, y, sub or ""
    state.zoneText = zoneText or (maps[mapID] and maps[mapID].name) or state.zoneText
    fire("ZONE_CHANGED")
end

---------------------------------------------------------------- 1. migration
local legacy = {
    account = { zones = {
        ["Mulgore"] = { discoveredSubzones = { ["Bloodhoof Village"] = true }, completedQuests = { [1] = true }, questTitles = {}, secretsFound = {}, learnedPins = {}, customPins = {} },
        ["Mul Gore"] = { discoveredSubzones = { ["thunder bluff"] = true, ["Some Hut"] = true }, completedQuests = { [2] = true }, questTitles = {}, secretsFound = {}, learnedPins = {}, customPins = {} },
        ["Zephras Isle"] = { discoveredSubzones = { ["Galecliff"] = true }, completedQuests = {}, questTitles = {}, secretsFound = {}, learnedPins = {}, customPins = { { name = "My Spot", x = 1, y = 1 } } },
        ["Elwynn Forest"] = { discoveredSubzones = { ["Goldshire"] = true, ["Lion's Pride Inn"] = true, ["My Spot2"] = true }, completedQuests = {}, questTitles = {}, secretsFound = {}, learnedPins = {}, customPins = { { name = "My Spot2", x = 10, y = 10 } } },
        ["Stormwind City"] = { discoveredSubzones = { ["Trade District"] = true }, completedQuests = {}, questTitles = {}, secretsFound = {} , learnedPins = {}, customPins = {} },
    } },
    characters = { ["Alice-Forever"] = { level = 5, zones = {
        ["Mul Gore"] = { discoveredSubzones = { ["Thunder Bluff"] = true }, completedQuests = { [2] = true }, questTitles = {}, secretsFound = {} },
        ["Elwynn Forest"] = { discoveredSubzones = { ["Goldshire"] = true, ["Lion's Pride Inn"] = true }, completedQuests = {}, questTitles = {}, secretsFound = {} },
        ["Stormwind City"] = { discoveredSubzones = { ["Trade District"] = true }, completedQuests = {}, questTitles = {}, secretsFound = {} },
    } } },
}
load(legacy)
fire("ADDON_LOADED", "WorldExplorerHUD")
local acc = WorldExplorerDB.account.zones
check(WorldExplorerDB.schemaVersion == WE.Tracker.SCHEMA_VERSION, "schema bumped")
check(acc["Mul Gore"] == nil and acc["Zephras Isle"] == nil, "alias keys removed")
check(acc["Mulgore"].discoveredSubzones["Bloodhoof Village"] and acc["Mulgore"].discoveredSubzones["Thunder Bluff"], "alias records merged, case normalized")
check(acc["Mulgore"].completedQuests[1] and acc["Mulgore"].completedQuests[2], "quests merged")
check(acc["Mulgore"].extraSubzones["Some Hut"] and not acc["Mulgore"].discoveredSubzones["Some Hut"], "non-DB subzone moved to extra")
check(acc["Isle of Zefris"].extraSubzones["Galecliff"] and #acc["Isle of Zefris"].customPins == 1, "Zephras -> Zefris")
check(acc["Elwynn Forest"].discoveredSubzones["My Spot2"], "custom pin kept as point")
check(acc["Elwynn Forest"].extraSubzones["Lion's Pride Inn"], "Elwynn extra")
check(WorldExplorerDB.characters["Alice-Forever"].zones["Mulgore"].discoveredSubzones["Thunder Bluff"], "char alias migrated")
check(acc["Stormwind City"].displayName == "Stormwind City", "unknown legacy zone keeps name")
local migratedMsg = false
for _, m in ipairs(chat) do if m:find("upgraded") then migratedMsg = true end end
check(migratedMsg, "migration message shown")

---------------------------------------------------------------- 2. localized client, mapID keys
fire("PLAYER_ENTERING_WORLD")
local st = WE.Tracker:GetZoneStats(nil, false)
check(st.zoneKey == "Elwynn Forest", "localized zone text resolves via mapID (got " .. tostring(st.zoneKey) .. ")")
check(st.subTotal == 12, "subTotal derived from points (12), got " .. tostring(st.subTotal))
check(st.subFound == 1 and st.extraFound == 1, "only DB points counted: found=" .. st.subFound .. " extra=" .. st.extraFound)
check(st.mapPct == 8, "pct 1/12 = 8, got " .. st.mapPct)
check(st.questsTotal == 33, "quest total = #quest list (33), got " .. tostring(st.questsTotal))
-- localized subzone text unknown to DB -> extra, not inflating %
goTo(1429, 0.30, 0.30, "Ферма Маклюра")
st = WE.Tracker:GetZoneStats(nil, false)
check(st.subFound == 1 and st.extraFound == 2, "localized subzone goes to extra")
-- proximity discovers Northshire (56.2, 37.9) regardless of locale
goTo(1429, 0.562, 0.379, "Долина Нортшир")
st = WE.Tracker:GetZoneStats(nil, false)
check(WE.Tracker:GetZoneRecords("Elwynn Forest").discoveredSubzones["Northshire Valley"], "proximity discovery")
check(st.subFound == 2 and st.mapPct == 17, "2/12 = 17%")
-- micro map (cave) resolves to parent zone, coords from zone map
goTo(9001, 0.5, 0.5, "")
check(WE:GetCurrentZone().key == "Elwynn Forest" and WE:GetCurrentZone().mapID == 1429, "micro map walks up to zone")
-- quest sync from client flags; turn-in outside list counted separately
state.completed[7] = true
WE.Tracker:SyncCompletedQuests("Elwynn Forest")
fire("QUEST_TURNED_IN", 99999, 450, 0) -- real event args: questID, xpReward, moneyReward
check(WE.Tracker:GetZoneRecords("Elwynn Forest").questTitles[99999] == nil, "XP reward is not stored as a quest title")
st = WE.Tracker:GetZoneStats("Elwynn Forest", false)
check(st.questsDone == 1 and st.questsTurnedIn == 2, "list quests vs all turned in: " .. st.questsDone .. "/" .. st.questsTurnedIn)
-- zone without quest list: no fake total
st = WE.Tracker:GetZoneStats("Westfall", false)
check(st.questsTotal == nil, "no fake quest total")
check(st.secretsTotal == 0 and st.secretsPct == 0, "no secrets -> 0%, not 100%")
-- unknown zone by mapID adopts legacy name record
goTo(1453, 0.5, 0.5, "Trade District", "Stormwind City")
check(acc["map:1453"] and acc["map:1453"].extraSubzones["Trade District"] and acc["Stormwind City"] == nil, "legacy unknown zone adopted into map:1453")
check(WE:GetZoneDisplayName("map:1453") == "Stormwind City", "display name for map key")

---------------------------------------------------------------- 3. custom zone learned by name, then localized
goTo(2001, 0.1, 0.1, "")
check(WE:GetCurrentZone().key == "Isle of Zefris", "custom zone by name")
check(WorldExplorerDB.mapIDCache[2001] == "Isle of Zefris", "mapID learned")
maps[2001].name = "Острів Зефріс"
check(WE:GetCurrentZone().key == "Isle of Zefris", "learned ID works with localized name")
maps[2001].name = "Isle of Zefris"

---------------------------------------------------------------- 4. account-scope unmark safety
-- Bob discovers Goldshire too; Alice unmarks in character scope -> account keeps it (Bob)
state.player = "Bob"; package.loaded = package.loaded
WE.Tracker.GetCharKey = function() return state.player .. "-Forever" end
goTo(1429, 0.418, 0.653, "")
check(WorldExplorerDB.characters["Bob-Forever"].zones["Elwynn Forest"].discoveredSubzones["Goldshire"], "Bob found Goldshire")
state.player = "Alice"
WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", "Goldshire", false, false)
check(not WorldExplorerDB.characters["Alice-Forever"].zones["Elwynn Forest"].discoveredSubzones["Goldshire"], "Alice unmarked")
check(acc["Elwynn Forest"].discoveredSubzones["Goldshire"], "account keeps Bob's discovery")
-- now Bob unmarks in char scope -> nobody has it -> account cleared
state.player = "Bob"
WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", "Goldshire", false, false)
check(not acc["Elwynn Forest"].discoveredSubzones["Goldshire"], "account cleared when no char has it")
-- account scope unmark clears all
WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", "Northshire Valley", true, false)
state.player = "Alice"
WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", "Northshire Valley", false, true)
check(not acc["Elwynn Forest"].discoveredSubzones["Northshire Valley"]
  and not WorldExplorerDB.characters["Bob-Forever"].zones["Elwynn Forest"].discoveredSubzones["Northshire Valley"], "account unmark clears every char")

---------------------------------------------------------------- 5. secret tracking auto-completes
state.player = "Alice"
goTo(1429, 0.70, 0.40, "")
WorldMapFrame.shown = true; state.viewMap = 1429
WE.MapPins:Refresh()
local secretPin = WorldPins(function(b) return b.kind == "secret" end)[1]
check(#WorldPins() == 14, "12 points + 1 secret + 1 migrated custom pin on Elwynn, got " .. #WorldPins())
check(secretPin ~= nil and secretPin.pointTitle == WE:L("secretPinPrefix") .. "Abandoned Camp", "secret pin placed with localized prefix")
secretPin.scripts.OnClick(secretPin, "LeftButton")
check(_G.WorldExplorerCompass.shown, "compass shown while tracking")
chat = {}
goTo(1429, 0.795, 0.582, "") -- walk onto the secret
tick()
local reachedMsg = false
for _, m in ipairs(chat) do if m:find("Target reached") then reachedMsg = true end end
check(reachedMsg and not _G.WorldExplorerCompass.shown, "secret tracking finished automatically")
-- right-click on a pin in char scope uses SetDiscoveryState (no account wipe)
WE.MapPins:Refresh()
local pointPin
pointPin = WorldPins(function(b) return b.pointKey == "Goldshire" end)[1]
pointPin.scripts.OnClick(pointPin, "RightButton")
check(WorldExplorerDB.characters["Alice-Forever"].zones["Elwynn Forest"].discoveredSubzones["Goldshire"], "right-click marks")
-- tracking an already-explored point ends on arrival, not instantly
WE.MapPins:Refresh()
pointPin = WorldPins(function(b) return b.pointKey == "Goldshire" end)[1]
pointPin.scripts.OnClick(pointPin, "LeftButton"); tick()
check(_G.WorldExplorerCompass.shown, "tracking explored point stays active until arrival")
local floatPin = MiniPins(function(b) return b.pointKey == "Goldshire" end)[1]
check(floatPin and MockPins.mini[floatPin].float == true, "tracked target floats on minimap edge")
check(#MiniPins(function(b) return b.isDiscovered and b.pointKey ~= "Goldshire" end) == 0, "minimap hides explored points (except target)")
goTo(1429, 0.418, 0.653, ""); tick()
check(not _G.WorldExplorerCompass.shown, "arrival ends tracking")
-- dungeon map viewed: no pins
maps[9100] = { name = "Deadmines", mapType = 4, parentMapID = 1436 }
state.viewMap = 9100; WE.MapPins:Refresh()
check(#WorldPins() == 0, "no pins on dungeon map")
-- continent map: nothing either
state.viewMap = 1415; WE.MapPins:Refresh()
check(#WorldPins() == 0, "no pins on continent map")
-- view another zone while standing in Elwynn: world pins for Westfall, minimap stays Elwynn
state.viewMap = 1436; WE.MapPins:Refresh()
check(#WorldPins() == 14, "Westfall world pins, got " .. #WorldPins())
check(#MiniPins(function(b) return b.zoneKey ~= "Elwynn Forest" end) == 0, "minimap pins only for current zone")
check(WE.MapPins._zonePins["Elwynn Forest"] and #WE.MapPins._zonePins["Elwynn Forest"].world == 0, "Elwynn world pins released")
-- close map: all world pins released
WorldMapFrame.shown = false; WE.MapPins:Refresh()
check(count(MockPins.world) == 0, "world pins released when map closed")
-- toggles
SlashCmdList["WORLDEXPLORER"]("minimap")
check(count(MockPins.mini) == 0, "/we minimap hides minimap pins")
SlashCmdList["WORLDEXPLORER"]("minimap")
check(count(MockPins.mini) > 0, "/we minimap shows them again")
WorldMapFrame.shown = true; state.viewMap = 1429
SlashCmdList["WORLDEXPLORER"]("pins")
check(#WorldPins() == 0, "/we pins hides world pins")
SlashCmdList["WORLDEXPLORER"]("pins")
check(#WorldPins() == 14, "/we pins shows them again")
-- frames are pooled, not leaked
local before = MockPins.created
for _ = 1, 50 do WE.MapPins:Refresh() end
check(MockPins.created == before, "no new frames on repeated refresh (" .. before .. " -> " .. MockPins.created .. ")")
-- custom pin shows up on both maps
WE.Tracker:AddCustomPin("Camp")
check(#WorldPins(function(b) return b.kind == "custom" end) == 2, "new custom pin added next to migrated one")
-- right-click in account scope from world map
WorldExplorerCharDB.accountScope = true
WE.MapPins:Refresh()
local nPin = WorldPins(function(b) return b.pointKey == "Goldshire" end)[1]
nPin.scripts.OnClick(nPin, "RightButton")
check(not acc["Elwynn Forest"].discoveredSubzones["Goldshire"], "account-scope right-click unmarks")
WorldExplorerCharDB.accountScope = false
WorldMapFrame.shown = false

---------------------------------------------------------------- 6. UI + slash commands don't error
state.viewMap = nil
WE.UI:Refresh()
WE.UI.frame.scripts.OnEnter(WE.UI.frame)
for _, c in ipairs({ "zones", "quests", "status", "lang ua", "status", "units", "pins", "pins", "", "toggle", "toggle" }) do
    local ok, err = pcall(SlashCmdList["WORLDEXPLORER"], c)
    check(ok, "/we " .. c .. ": " .. tostring(err))
end
check(WE.UI.frame.mapBar.label.text ~= nil, "bar rendered")

---------------------------------------------------------------- 8. settings panel
check(SettingsCalls.registered == 1, "settings category registered via Settings API")
SlashCmdList["WORLDEXPLORER"]("")
check(SettingsCalls.opened == 4242, "/we opens settings panel")
local panel = _G.WorldExplorerSettingsPanel
-- find the map-pins checkbox by its option key and click it
local function FindWidget(f, pred)
    -- widgets are created as children of the panel; we scan created frames via the Options keys
    return nil
end
local pinsBefore = WorldExplorerCharDB.showMapPins
WE.Options:Set("showMapPins", false)
check(WorldExplorerCharDB.showMapPins == false and WorldExplorerCharDB.showMapPins ~= pinsBefore, "Options:Set writes value")
WE.Options:Set("showMapPins", true)
WE.Options:Toggle("showHUD")
check(not WE.UI.frame:IsShown(), "showHUD=false hides HUD")
SlashCmdList["WORLDEXPLORER"]("toggle")
check(WE.UI.frame:IsShown(), "/we toggle shows HUD again (persisted option)")
check(WorldExplorerCharDB.showHUD == true, "showHUD persisted")
WE.Options:CycleDistanceUnit(); local u1 = WorldExplorerCharDB.distanceUnit
WE.Options:CycleDistanceUnit(); WE.Options:CycleDistanceUnit(); WE.Options:CycleDistanceUnit()
check(WorldExplorerCharDB.distanceUnit == u1, "distance unit cycles through 3 values")
WE.Settings:Refresh() -- all widgets sync without error
check(true, "settings widgets sync")

---------------------------------------------------------------- 9. minimap button (built-in fallback, no LibDBIcon in repo)
check(WE.MinimapButton:GetBackend() == "builtin", "fallback minimap button used without LibDBIcon")
local ldbObj = LibStub("LibDataBroker-1.1"):GetDataObjectByName("WorldExplorerHUD")
check(ldbObj and ldbObj.type == "launcher", "LDB launcher registered")
local mmb = _G.WorldExplorerMinimapButton
check(mmb and mmb:IsShown(), "minimap button shown")
WE.Options:Set("minimapButton", false)
check(not mmb:IsShown() and WorldExplorerDB.minimapIcon.hide == true, "minimap button hidden via option (LibDBIcon-compatible db)")
WE.Options:Set("minimapButton", true)
-- drag stores angle
GetCursorPosition = function() return 100, 200 end -- straight up from minimap centre
mmb.scripts.OnDragStart(mmb); mmb.scripts.OnUpdate(mmb, 0.1); mmb.scripts.OnDragStop(mmb)
check(math.abs(WorldExplorerDB.minimapIcon.minimapPos - 90) < 0.01, "drag stores angle (90°), got " .. WorldExplorerDB.minimapIcon.minimapPos)
-- clicks
SettingsCalls.opened = nil
mmb.scripts.OnClick(mmb, "RightButton")
check(SettingsCalls.opened == 4242, "right-click opens settings")
mmb.scripts.OnClick(mmb, "LeftButton")
check(WE.Journal:GetFrame() and WE.Journal:GetFrame():IsShown(), "left-click opens journal")
ShiftDown = true; mmb.scripts.OnClick(mmb, "LeftButton"); ShiftDown = false
check(not WE.UI.frame:IsShown(), "shift-click toggles HUD")
WE.Options:Set("showHUD", true)
local tt = { lines = {} }
function tt:AddLine(t) table.insert(self.lines, t) end
function tt:AddDoubleLine(a) table.insert(self.lines, a) end
ldbObj.OnTooltipShow(tt)
check(#tt.lines >= 4, "LDB tooltip has content")

---------------------------------------------------------------- 10. explorer's journal
local model = WE.Journal:BuildModel(false, "all")
local totalPts = 0
for _, m in pairs(WE.ZoneData) do totalPts = totalPts + #m.discoveryPoints end
check(model.areasTotal == totalPts, "journal total = all DB points (" .. totalPts .. ")")
check(model.sections[1].key == "Eastern Kingdoms" and model.sections[2].key == "Kalimdor", "continent order")
local elw
for _, r in ipairs(model.sections[1].rows) do if r.key == "Elwynn Forest" then elw = r end end
local st = WE.Tracker:GetZoneStats("Elwynn Forest", false)
check(elw and elw.done == st.subFound and elw.total == 12, "Elwynn row matches zone stats")
local ekCount = 0
for _, m in pairs(WE.ZoneData) do if m.continent == "Eastern Kingdoms" then ekCount = ekCount + 1 end end
check(#model.sections[1].rows == ekCount, "all EK zones listed when not hiding")
local hidden = WE.Journal:BuildModel(false, "visited")
local visibleRows = 0
for _, sec in ipairs(hidden.sections) do visibleRows = visibleRows + #sec.rows end
check(visibleRows > 0 and visibleRows < #model.sections[1].rows + #model.sections[2].rows, "hide-unvisited filters rows")
local otherKeys = {}
for _, o in ipairs(model.other) do otherKeys[o.key] = true end
check(otherKeys["map:1453"], "unknown visited zone listed under Other")
-- render + click a row opens the zone on the world map
WE.Journal:Refresh()
local rows = WE.Journal:GetUsedRows()
check(#rows > 40, "journal rendered rows: " .. #rows)
local westRow
for _, r in ipairs(rows) do if r.zoneKey == "Westfall" then westRow = r end end
WorldMapFrame.shown = false
westRow.scripts.OnClick(westRow)
check(WorldExplorerCharDB.journalZone == "Westfall" and not WorldMapFrame.shown, "row click selects the zone")
local mapBtn = WE.Journal:GetFrame().mapBtn
mapBtn.scripts.OnClick(mapBtn)
check(WorldMapFrame.shown and state.viewMap == 1436, "map button opens Westfall on the world map")
WorldMapFrame.shown = false; state.viewMap = nil
local poolBefore = #rows
for _ = 1, 5 do WE.Journal:Refresh() end
check(#WE.Journal:GetUsedRows() == poolBefore, "journal rows reused on refresh")

---------------------------------------------------------------- 11. toasts
local toast = _G.WorldExplorerToast
for _ = 1, 400 do if not WE.Toast:IsBusy() then break end toast.scripts.OnUpdate(toast, 0.5) end
check(not WE.Toast:IsBusy(), "toast queue drained")
-- reset Westfall discoveries for Alice and walk to a point
state.player = "Alice"
local wf = WE.ZoneData["Westfall"].discoveryPoints
maps[1436] = { name = "Westfall", mapType = 3, parentMapID = 1415 }
chat = {}; Sounds = 0
goTo(1436, wf[1].x / 100, wf[1].y / 100, "")
check(toast and toast:IsShown(), "toast shown on discovery")
check(toast.title.text == wf[1].name, "toast title = area name")
check(toast.sub.text:find("1/14", 1, true), "toast shows zone progress 1/14: " .. tostring(toast.sub.text))
check(Sounds > 0, "discovery sound played")
local chatLine = false
for _, m in ipairs(chat) do if m:find(wf[1].name, 1, true) then chatLine = true end end
check(chatLine, "chat message still printed")
local q0 = WE.Toast:QueueLength()
goTo(1436, wf[2].x / 100, wf[2].y / 100, "")
check(WE.Toast:QueueLength() == q0 + 1, "next discovery is queued behind the current toast")
local firstTitle = toast.title.text
for _ = 1, 30 do toast.scripts.OnUpdate(toast, 0.25) end
check(toast:IsShown() and toast.title.text ~= firstTitle, "queued toast shown after the first")
for _ = 1, 400 do if not WE.Toast:IsBusy() then break end toast.scripts.OnUpdate(toast, 0.5) end
check(not toast:IsShown() and not WE.Toast:IsBusy(), "toast fades out")
-- options off
WE.Options:Set("toasts", false); WE.Options:Set("chatMessages", false)
chat = {}
goTo(1436, wf[3].x / 100, wf[3].y / 100, "")
check(not toast:IsShown(), "no toast when disabled")
local anyChat = false
for _, m in ipairs(chat) do if m:find(wf[3].name, 1, true) then anyChat = true end end
check(not anyChat, "no chat line when disabled")
WE.Options:Set("toasts", true); WE.Options:Set("chatMessages", true)
-- complete the zone -> one "zone complete" toast
local zoneToasts = 0
local origShow = WE.Toast.Show
WE.Toast.Show = function(self, kind, ...) if kind == "zone" then zoneToasts = zoneToasts + 1 end return origShow(self, kind, ...) end
for i = 4, #wf do goTo(1436, wf[i].x / 100, wf[i].y / 100, "") end
check(zoneToasts == 1, "zone-complete toast exactly once, got " .. zoneToasts)
check(WorldExplorerDB.characters["Alice-Forever"].zones["Westfall"].completedAt, "completedAt stored")
WE.Tracker:SetDiscoveryState("Westfall", "discoveredSubzones", wf[1].name, false, false)
goTo(1436, wf[1].x / 100, wf[1].y / 100, "")
check(zoneToasts == 1, "no repeated zone-complete toast")
WE.Toast.Show = origShow

---------------------------------------------------------------- 12. custom pins
local accZ = WorldExplorerDB.account.zones
local savedPins = accZ["Westfall"].customPins
accZ["Westfall"].customPins = {}
goTo(1436, 0.777, 0.777, "")
WE.Tracker:AddCustomPin("Табір |cffff0000червоний|r")
check(accZ["Westfall"].customPins[1] and accZ["Westfall"].customPins[1].name == "Табір червоний", "/we addpin strips UI escape codes (Ukrainian text kept)")
check(WE.SanitizePinName("|TInterface\\Icons\\X:0|t|Hitem:1|h[Link]|h ok") == "[Link] ok", "textures/hyperlinks stripped")
check(#WE.SanitizePinName(string.rep("ї", 40)) == 60, "long UTF-8 name cut on a character boundary")
check(WE.PinShare == nil, "pin sharing module removed")
check(pcall(SlashCmdList.WORLDEXPLORER, "share"), "/we share no longer errors (falls back to help)")
-- shift+right-click deletes a custom pin on the world map
WorldMapFrame.shown = true; state.viewMap = 1436; WE.MapPins:Refresh()
local cp = WorldPins(function(b) return b.kind == "custom" and b.pointKey == "Табір червоний" end)[1]
check(cp ~= nil, "custom pin visible on map")
ShiftDown = true; cp.scripts.OnClick(cp, "RightButton"); ShiftDown = false
check(#accZ["Westfall"].customPins == 0 and #WorldPins(function(b) return b.kind == "custom" end) == 0, "shift+right-click deletes custom pin")
WorldMapFrame.shown = false
accZ["Westfall"].customPins = savedPins

---------------------------------------------------------------- 13. LibDBIcon backend when available
UseMockDBIcon = true
load(nil); fire("ADDON_LOADED", "WorldExplorerHUD")
check(WE.MinimapButton:GetBackend() == "LibDBIcon", "LibDBIcon used when present")
check(MockDBIcon.registered["WorldExplorerHUD"] and MockDBIcon.registered["WorldExplorerHUD"].db == WorldExplorerDB.minimapIcon, "registered with shared db table")
WE.Options:Set("minimapButton", false)
check(MockDBIcon.shown["WorldExplorerHUD"] == false, "LibDBIcon:Hide on option off")
UseMockDBIcon = false

-- Settings API missing -> legacy Interface Options fallback
local savedSettings = Settings
Settings = nil
local legacyAdded = false
InterfaceOptions_AddCategory = function(p) legacyAdded = (p.name == "World Explorer HUD") end
load(nil); fire("ADDON_LOADED", "WorldExplorerHUD")
check(legacyAdded, "legacy InterfaceOptions fallback")
Settings = savedSettings

---------------------------------------------------------------- 7. fresh install
chat = {}
load(nil)
coreFrame.scripts.OnUpdate(coreFrame, 1) -- before ADDON_LOADED must not error
fire("ADDON_LOADED", "WorldExplorerHUD")
check(WorldExplorerDB.schemaVersion == WE.Tracker.SCHEMA_VERSION, "fresh install schema")
local mig = false
for _, m in ipairs(chat) do if m:find("upgraded") then mig = true end end
check(not mig, "no migration message on fresh install")
state.mapID = 1429; fire("PLAYER_ENTERING_WORLD"); tick()

---------------------------------------------------------------- 13. 0.7.2 fixes
-- schema 2 -> 3: numeric quest "titles" (0.7.0 bug) dropped, colliding custom pins renamed
local v2 = {
    schemaVersion = 2,
    account = { zones = {
        ["Elwynn Forest"] = { discoveredSubzones = {}, extraSubzones = { ["Lion's Pride Inn"] = true },
            completedQuests = { [7] = true, [783] = true }, questTitles = { [7] = "Report to Goldshire", [783] = 450 },
            secretsFound = {}, learnedPins = {},
            customPins = { { name = "Goldshire", x = 10, y = 10 }, { name = "Camp", x = 30, y = 30 } } },
    } },
    characters = { ["Alice-Forever"] = { level = 5, zones = {
        ["Elwynn Forest"] = { discoveredSubzones = {}, extraSubzones = {}, completedQuests = { [783] = true },
            questTitles = { [783] = 0 }, secretsFound = {} },
    } } },
}
chat = {}
load(v2); fire("ADDON_LOADED", "WorldExplorerHUD")
local ez = WorldExplorerDB.account.zones["Elwynn Forest"]
check(WorldExplorerDB.schemaVersion == WE.Tracker.SCHEMA_VERSION, "schema 2 -> current")
check(ez.questTitles[783] == nil and ez.questTitles[7] == "Report to Goldshire", "numeric quest titles dropped, real ones kept")
check(WorldExplorerDB.characters["Alice-Forever"].zones["Elwynn Forest"].questTitles[783] == nil, "character numeric title dropped")
check(ez.customPins[1].name == "Goldshire *" and ez.customPins[2].name == "Camp", "colliding custom pin renamed, other kept")
check(ez.extraSubzones["Lion's Pride Inn"], "extra areas untouched by migration")
local upgradedMsg = false
for _, m in ipairs(chat) do if m:find("upgraded") then upgradedMsg = true end end
check(not upgradedMsg, "no zone-format notice for schema 2 -> 3")

-- mixed numeric/string titles no longer break the sorted quest list (HUD tooltip, /we quests)
ez.questTitles[999] = 1234 -- simulate a leftover bad entry
ez.completedQuests[999] = true
C_QuestLog.GetTitleForQuestID = function(id) if id == 783 then return "A Threat Within" end end
local okList, list = pcall(WE.Tracker.GetCompletedQuestList, WE.Tracker, "Elwynn Forest", true)
check(okList, "quest list with a bad stored title does not error")
local allStr = okList
for _, q in ipairs(okList and list or {}) do if type(q.title) ~= "string" then allStr = false end end
check(allStr, "all quest list titles are strings")
state.mapID = 1429
fire("QUEST_TURNED_IN", 783, 450, 0)
check(WE.Tracker:GetZoneRecords("Elwynn Forest").questTitles[783] == "A Threat Within", "turn-in title read from the client")
check(pcall(SlashCmdList.WORLDEXPLORER, "quests"), "/we quests works")
C_QuestLog.GetTitleForQuestID = nil

-- custom pins never complete a database point
chat = {}
goTo(1429, 0.10, 0.10, "")
WE.Tracker:AddCustomPin("goldshire")
local renamed
for _, p in ipairs(ez.customPins) do if p.name == "goldshire *" then renamed = p end end
check(renamed ~= nil, "/we addpin with a database point name gets a suffix (case-insensitive)")
check(chat[#chat] and chat[#chat]:find("goldshire *", 1, true), "rename notice printed")
goTo(1429, 0.20, 0.20, "")
WE.Tracker:AddCustomPin("Tower of Azora")
local azoraRenamed = false
for _, p in ipairs(ez.customPins) do if p.name == "Tower of Azora *" then azoraRenamed = true end end
check(azoraRenamed, "second colliding pin renamed")
goTo(1429, 0.20, 0.20, "")
tick()
local charZ = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(charZ.discoveredSubzones["Tower of Azora *"], "custom pin itself is discovered")
check(not charZ.discoveredSubzones["Tower of Azora"], "database point not completed by a custom pin")
goTo(1429, 0.10, 0.10, "")
tick()
check(not WE.Tracker:GetZoneRecords("Elwynn Forest").discoveredSubzones["Goldshire"], "database Goldshire not completed by 'goldshire *'")

---------------------------------------------------------------- 14. 0.7.4 fixes
-- #12: only zone-level maps are learned
load(nil); fire("ADDON_LOADED", "WorldExplorerHUD")
maps[3100] = { name = "Isle of Zefris", mapType = 2, parentMapID = 947 } -- continent with a zone's name
maps[3101] = { name = "Isle of Zefris", mapType = 5, parentMapID = 2001 } -- micro map with a zone's name
WE:ResolveZoneKeyByMapID(3100, true)
WE:ResolveZoneKeyByMapID(3101)
check(WorldExplorerDB.mapIDCache[3100] == nil, "continent map with a zone name is not learned")
check(WorldExplorerDB.mapIDCache[3101] == nil, "micro map with a zone name is not learned")
WE:ResolveZoneKeyByMapID(2001)
check(WorldExplorerDB.mapIDCache[2001] == "Isle of Zefris", "zone-level map still learned")

-- #12: schema 3 -> 4 drops suspicious cache entries, keeps valid ones
local v3 = {
    schemaVersion = 3,
    account = { zones = { ["Elwynn Forest"] = { discoveredSubzones = { ["Goldshire"] = true }, extraSubzones = {},
        completedQuests = {}, questTitles = {}, secretsFound = {}, learnedPins = {}, customPins = {} } } },
    characters = {},
    mapIDCache = { [2001] = "Isle of Zefris", [3100] = "Isle of Zefris", [3101] = "Isle of Zefris",
        [1415] = "Elwynn Forest", [7777] = "Mulgore", [2002] = "Mulgore", bogus = "Isle of Zefris" },
}
chat = {}
load(v3); fire("ADDON_LOADED", "WorldExplorerHUD")
local cache = WorldExplorerDB.mapIDCache
check(WorldExplorerDB.schemaVersion == WE.Tracker.SCHEMA_VERSION, "schema 3 -> current")
check(cache[2001] == "Isle of Zefris", "valid learned zone kept")
check(count(cache) == 1, "suspicious cache entries dropped (left " .. count(cache) .. ")")
check(WorldExplorerDB.account.zones["Elwynn Forest"].discoveredSubzones["Goldshire"], "progress untouched by cache cleanup")
local notice = false
for _, m in ipairs(chat) do if m:find("upgraded") then notice = true end end
check(not notice, "no zone-format notice for schema 3 -> 4")

-- #11: one GetZoneMapID that verifies static IDs by name
check(WE:GetZoneMapID("Elwynn Forest") == 1429, "static ID with a localized (unknown) name is kept")
maps[1453].name = "Stormwind City"
check(WE:GetZoneMapID("map:1453") == 1453, "map key unaffected")
maps[1415].name = "Elwynn Forest" -- a continent sharing the name never wins
check(WE:GetZoneMapID("Elwynn Forest") == 1429, "static zone ID still chosen")
maps[1415].name = "Східні королівства"
check(WE.Journal:GetZoneMapID("Elwynn Forest") == 1429, "Journal uses the shared resolver")
check(WE:GetZoneMapID("map:1453") == 1453, "map:<id> key")
check(WE:GetZoneMapID("Isle of Zefris") == 2001, "custom zone from learned cache")
check(WE:GetZoneMapID("Westfall") == 1436, "unverifiable static ID (no client info) still used")
maps[1436] = { name = "Westfall", mapType = 3, parentMapID = 1415 }
check(WE:GetZoneMapID("Westfall") == 1436, "static ID confirmed by name")
maps[1436] = { name = "Duskwood", mapType = 3, parentMapID = 1415 } -- static ID means another zone here
check(WE:GetZoneMapID("Westfall") == nil, "static ID naming another zone is rejected")
check(WE:GetZoneDisplayName("Westfall") == "Westfall", "display name does not show the wrong zone")
maps[3200] = { name = "Westfall", mapType = 3, parentMapID = 1415 }
WE:ResolveZoneKeyByMapID(3200)
check(WorldExplorerDB.mapIDCache[3200] == "Westfall", "real Westfall ID learned")
check(WE:GetZoneMapID("Westfall") == 3200, "learned ID preferred over a wrong static ID")
WE.Journal:OpenOnMap("Westfall")
check(state.viewMap == 3200, "Journal opens the right map")
maps[1436], maps[3100], maps[3101], maps[3200], state.viewMap = nil, nil, nil, nil, nil

-- flying over an area does not explore it (the game only opens it on the ground)
load(nil)
fire("ADDON_LOADED", "WorldExplorerHUD")
local flying, onTaxi = true, false
IsFlying = function() return flying end
UnitOnTaxi = function() return onTaxi end
goTo(1429, 0.562, 0.379, "Northshire Valley")
tick()
local fz = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(not (fz and fz.discoveredSubzones["Northshire Valley"]), "flying: point not marked")
goTo(1429, 0.30, 0.30, "Some Farm")
tick()
fz = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(not (fz and fz.extraSubzones["Some Farm"]), "flying: extra subzone not marked")
flying, onTaxi = false, true
goTo(1429, 0.562, 0.379, "Northshire Valley")
tick()
fz = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(not (fz and fz.discoveredSubzones["Northshire Valley"]), "flight path: point not marked")
onTaxi = false
state.x, state.y, state.subText = 0.30, 0.30, "Some Farm" -- landed, no zone event
tick()
fz = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(fz and fz.extraSubzones["Some Farm"], "after landing: extra subzone marked on the next tick")
state.x, state.y, state.subText = 0.562, 0.379, "Northshire Valley"
tick()
check(WE.Tracker:GetZoneRecords("Elwynn Forest").discoveredSubzones["Northshire Valley"], "on foot: point marked")
IsFlying, UnitOnTaxi = nil, nil

-- the game's own explored-map data decides; a nearby explored texture does not count
load(nil)
fire("ADDON_LOADED", "WorldExplorerHUD")
local exploredAt = {} -- "x,y" (0-1, 3 decimals) -> true
CreateVector2D = function(x, y) return { x = x, y = y } end
C_MapExplorationInfo = {
    GetExploredAreaIDsAtPosition = function(mapID, v)
        if mapID == 1429 and exploredAt[string.format("%.3f,%.3f", v.x, v.y)] then return { 87 } end
        return nil
    end,
    -- a huge hitRect over the whole map: the old check marked every point from this
    GetExploredMapTextures = function() return { { hitRect = { left = 0, right = 1002, top = 0, bottom = 668 } } } end,
}
exploredAt["0.418,0.653"] = true -- Goldshire is open in the game
goTo(1429, 0.10, 0.10, "")
local gz = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(gz.discoveredSubzones["Goldshire"], "game-explored point synced")
check(not gz.discoveredSubzones["Northshire Valley"], "point the game has not explored is not marked")
-- a mark left from an older version, the game still shows the area closed
WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", "Tower of Azora", true)
chat = {}
SlashCmdList.WORLDEXPLORER("recheck")
gz = WE.Tracker:GetZoneRecords("Elwynn Forest")
check(not gz.discoveredSubzones["Tower of Azora"], "recheck removes a mark the game does not confirm")
check(not WorldExplorerDB.account.zones["Elwynn Forest"].discoveredSubzones["Tower of Azora"], "recheck clears account flag too")
check(gz.discoveredSubzones["Goldshire"], "recheck keeps confirmed marks")
check(#chat == 1 and chat[1]:find("Tower of Azora", 1, true), "recheck names the removed mark")
chat = {}
SlashCmdList.WORLDEXPLORER("recheck")
check(#chat == 1 and chat[1]:find("match", 1, true), "second recheck: nothing to remove")
C_MapExplorationInfo, CreateVector2D = nil, nil
chat = {}
SlashCmdList.WORLDEXPLORER("recheck")
check(#chat == 1 and chat[1]:find("cannot tell", 1, true), "recheck without the API changes nothing")
check(gz.discoveredSubzones["Goldshire"], "marks kept without the API")

-- #13: one module failing in Init does not kill the addon
for _, mod in ipairs({ "UI", "MapPins", "Settings" }) do
    chat = {}
    load(nil)
    WE[mod].Init = function() error("boom-" .. mod) end
    local okLoad = pcall(fire, "ADDON_LOADED", "WorldExplorerHUD")
    check(okLoad, mod .. ": ADDON_LOADED survives a failing Init")
    check(WE.ready, mod .. ": addon still ready")
    local named = false
    for _, m in ipairs(chat) do if m:find(mod, 1, true) and m:find("boom-" .. mod, 1, true) then named = true end end
    check(named, mod .. ": chat error names the module")
    check(WE.failedModules[mod], mod .. ": marked as failed")
    chat = {}
    check(pcall(SlashCmdList.WORLDEXPLORER, "status"), mod .. ": /we status works")
    check(#chat > 0, mod .. ": /we status prints")
    check(pcall(SlashCmdList.WORLDEXPLORER, ""), mod .. ": bare /we does not error")
    check(pcall(goTo, 1429, 0.5, 0.5, ""), mod .. ": zone change does not error")
    check(pcall(tick), mod .. ": OnUpdate does not error")
    check(pcall(fire, "QUEST_TURNED_IN", 7, 0, 0), mod .. ": quest turn-in does not error")
end
load(nil)
WE.MinimapButton.Init = function() error("boom-minimap") end
check(pcall(fire, "ADDON_LOADED", "WorldExplorerHUD") and WE.ready, "failing minimap button does not break load")

-- Other clients: Forever-only zones are hidden on Classic Era / TBC Anniversary
WOW_PROJECT_CAMELOT, WOW_PROJECT_CLASSIC, WOW_PROJECT_BURNING_CRUSADE_CLASSIC = 99, 2, 5
for _, pid in ipairs({ 2, 5 }) do
    WOW_PROJECT_ID = pid
    load(nil)
    check(not WE.IsForeverClient(), pid .. ": not the Forever client")
    check(WE:GetZoneMeta("Isle of Zefris") == nil and WE:GetZoneMeta("Mount Hyjal") == nil, pid .. ": Forever zones hidden")
    check(WE:GetZoneMeta("Elwynn Forest") ~= nil, pid .. ": classic zones kept")
    check(WE.ZoneAliases["Zephras Isle"] == nil, pid .. ": alias to a hidden zone dropped")
    check(pcall(fire, "ADDON_LOADED", "WorldExplorerHUD") and WE.ready, pid .. ": addon loads")
    check(pcall(goTo, 1429, 0.5, 0.5, ""), pid .. ": zone change does not error")
    check(pcall(SlashCmdList.WORLDEXPLORER, "journal"), pid .. ": journal opens")
end
WOW_PROJECT_ID = 99
load(nil)
check(WE.IsForeverClient() and WE:GetZoneMeta("Isle of Zefris") ~= nil, "Forever client keeps its zones")
WOW_PROJECT_ID = nil

---------------------------------------------------------------- 15. 0.9.0: full place list
-- the generated data itself
load(nil)
local zoneCount, placeCount = 0, 0
for zone, data in pairs(WE.PlaceData) do
    zoneCount = zoneCount + 1
    check(WE.ZoneData[zone] ~= nil and WE.ZoneData[zone].mapIDs[1] == data.mapID, zone .. ": zone exists with the same map ID")
    local names, bad = {}, nil
    for _, p in ipairs(data.places) do
        placeCount = placeCount + 1
        if names[p.name:lower()] then bad = "repeated " .. p.name end
        names[p.name:lower()] = true
        if not (p.x > 0 and p.x < 100 and p.y > 0 and p.y < 100) then bad = "coordinates of " .. p.name end
        if #p.areas == 0 or not (p.left and p.top) then bad = "no area data for " .. p.name end
    end
    check(not bad, zone .. ": " .. tostring(bad))
end
check(zoneCount == 43 and placeCount == 549, "43 zones, 549 places, got " .. zoneCount .. ", " .. placeCount)
for zone, renames in pairs(WE.RenamedPlaces) do
    for old, new in pairs(renames) do
        check(not WE:FindDiscoveryPoint(WE.ZoneData[zone], old) and WE:FindDiscoveryPoint(WE.ZoneData[zone], new),
            zone .. ": rename " .. old .. " -> " .. new)
    end
end
for key, meta in pairs(WE.ZoneData) do
    check(#meta.discoveryPoints > 0 or key == "Isle of Zefris", key .. " has places")
end

-- schema 4 -> 5 keeps progress
local function record(discovered, extra, pins, more)
    local rec = { discoveredSubzones = discovered, extraSubzones = extra, completedQuests = {}, questTitles = {},
        secretsFound = {}, learnedPins = {}, customPins = pins }
    for k, v in pairs(more or {}) do rec[k] = v end
    return rec
end
load({
    schemaVersion = 4,
    account = { zones = {
        ["Western Plaguelands"] = record({ ["Andorhal"] = true, ["Hearthglen"] = true }, {}, {}),
        ["Hillsbrad Foothills"] = record({ ["Tower Point"] = true }, { ["Darrow Hill"] = true }, {}),
        ["Westfall"] = record({ ["Moonbrook"] = true, ["The Dead Acre"] = true, ["Camp"] = true }, {},
            { { name = "The Dead Acre", x = 1, y = 1 }, { name = "Camp", x = 2, y = 2 } }),
        ["Azshara"] = record({}, { ["Old mark"] = true }, {}),
        ["map:1447"] = record({}, { ["Ursolan"] = true, ["Timbermaw Hold"] = true }, {}, { displayName = "Azshara" }),
    } },
    characters = { ["Alice-Forever"] = { level = 60, zones = {
        ["Western Plaguelands"] = record({ ["Andorhal"] = true }, {}, nil, { completedAt = 5 }),
        ["Westfall"] = record({ ["The Dead Acre"] = true }, {}, nil),
        ["map:1447"] = record({}, { ["Ursolan"] = true }, nil),
    } } },
})
chat = {}
fire("ADDON_LOADED", "WorldExplorerHUD")
acc = WorldExplorerDB.account.zones
local alice = WorldExplorerDB.characters["Alice-Forever"].zones
check(WorldExplorerDB.schemaVersion == 5, "schema 4 -> 5")
check(acc["Western Plaguelands"].discoveredSubzones["Ruins of Andorhal"] and acc["Western Plaguelands"].discoveredSubzones["Hearthglen"]
    and not acc["Western Plaguelands"].discoveredSubzones["Andorhal"], "renamed place keeps its mark (account)")
check(alice["Western Plaguelands"].discoveredSubzones["Ruins of Andorhal"], "renamed place keeps its mark (character)")
check(alice["Western Plaguelands"].completedAt == nil, "zone with new places is no longer complete")
check(acc["Hillsbrad Foothills"].extraSubzones["Tower Point"], "place that left the database stays as an extra area")
check(acc["Hillsbrad Foothills"].discoveredSubzones["Darrow Hill"] and not acc["Hillsbrad Foothills"].extraSubzones["Darrow Hill"],
    "visited extra area that joined the database becomes discovered")
check(acc["map:1447"] == nil and alice["map:1447"] == nil and acc["Azshara"].discoveredSubzones["Ursolan"]
    and acc["Azshara"].extraSubzones["Old mark"], "record of a zone that joined the database moved and merged")
check(alice["Azshara"].discoveredSubzones["Ursolan"], "character record moved too")
check(acc["Westfall"].customPins[1].name == "The Dead Acre *" and acc["Westfall"].discoveredSubzones["The Dead Acre *"]
    and not acc["Westfall"].discoveredSubzones["The Dead Acre"] and acc["Westfall"].discoveredSubzones["Camp"],
    "custom pin named like a new place is renamed with its mark")
check(alice["Westfall"].discoveredSubzones["The Dead Acre *"] and not alice["Westfall"].discoveredSubzones["The Dead Acre"],
    "custom pin mark renamed for the character")

-- what the game has explored: own area, own map piece, achievement
load(nil); fire("ADDON_LOADED", "WorldExplorerHUD")
local openAreas, openPieces, earned = {}, {}, nil
CreateVector2D = function(x, y) return { x = x, y = y } end
C_MapExplorationInfo = {
    GetExploredAreaIDsAtPosition = function() return openAreas end,
    GetExploredMapTextures = function() return openPieces end,
}
GetAchievementInfo = function(id)
    return id, "Explore", 10, earned ~= nil, 1, 1, 26, "", 0, 0, "", false, earned
end
local function found(name) return WE.Tracker:GetZoneRecords("Elwynn Forest").discoveredSubzones[name] end
state.subText = ""
openAreas = { 12345 }
goTo(1429, 0.4184, 0.6526, "")
check(not found("Goldshire"), "a neighbouring area's ID does not count, even when standing close")
openAreas = { 87 }
chat = {}
fire("MAP_EXPLORATION_UPDATED")
check(found("Goldshire") and not found("Tower of Azora"), "own area ID counts, for that place only")
check(chat[1] and chat[1]:find("Goldshire", 1, true), "place the game has just opened is announced")
openAreas, openPieces = {}, { { offsetX = 548, offsetY = 295 }, { offsetX = 300, offsetY = 600 } }
fire("MAP_EXPLORATION_UPDATED")
check(found("Tower of Azora") and not found("Northshire Valley"), "own map piece counts within the tolerance")
earned = false
fire("MAP_EXPLORATION_UPDATED")
check(not found("Northshire Valley"), "achievement of another character does not count")
earned = true
chat = {}
fire("MAP_EXPLORATION_UPDATED")
check(WE.Tracker:GetZoneStats("Elwynn Forest", false).mapPct == 100, "earned achievement: zone fully explored")
check(#chat == 0, "map data that arrives in bulk is not announced")
C_MapExplorationInfo, CreateVector2D, GetAchievementInfo = nil, nil, nil

-- WoW Forever redrew Eastern Plaguelands: its map pieces are elsewhere than on Classic's map
local redrawnPieces, doneCriteria = {}, {}
CreateVector2D = function(x, y) return { x = x, y = y } end
C_MapExplorationInfo = {
    GetExploredAreaIDsAtPosition = function() return nil end,
    GetExploredMapTextures = function() return redrawnPieces end,
}
GetAchievementInfo = function(id)
    return id, "Explore", 10, earned ~= nil, 1, 1, 26, "", 0, 0, "", false, earned
end
GetAchievementCriteriaInfoByID = function(_, criteriaID) return "", 43, doneCriteria[criteriaID] or false end
WOW_PROJECT_CAMELOT = 99
maps[1423] = { name = "Eastern Plaguelands", mapType = 3, parentMapID = 1415 }
local function plaguelands(projectID)
    WOW_PROJECT_ID = projectID
    earned, redrawnPieces, doneCriteria = nil, {}, {}
    load(nil); fire("ADDON_LOADED", "WorldExplorerHUD")
    goTo(1423, 0.01, 0.01, "")
end
local function marked()
    local rec, names = WE.Tracker:GetZoneRecords("Eastern Plaguelands"), {}
    for name in pairs(rec and rec.discoveredSubzones or {}) do table.insert(names, name) end
    table.sort(names)
    return table.concat(names, ", ")
end

plaguelands(99)
redrawnPieces = { { offsetX = 542, offsetY = 366 }, { offsetX = 409, offsetY = 353 } }
fire("MAP_EXPLORATION_UPDATED")
check(marked() == "Lake Mereldar, Tyr's Hand", "Forever: redrawn pieces mark their own places, not the old neighbours")
redrawnPieces = {}
for _, corner in ipairs({ { 0, 112 }, { 86, 221 }, { 111, 399 }, { 218, 313 }, { 203, 186 }, { 213, 405 }, { 331, 299 },
    { 417, 259 }, { 409, 353 }, { 542, 366 }, { 644, 256 }, { 534, 247 }, { 609, 0 }, { 508, 160 }, { 352, 136 },
    { 544, 62 }, { 485, 0 }, { 386, 34 }, { 341, 0 }, { 11, 19 }, { 125, 28 }, { 18, 0 } }) do
    table.insert(redrawnPieces, { offsetX = corner[1], offsetY = corner[2] })
end
fire("MAP_EXPLORATION_UPDATED")
check(WE.Tracker:GetZoneStats("Eastern Plaguelands", false).mapPct == 100, "Forever: every redrawn piece has its place")
chat = {}
SlashCmdList.WORLDEXPLORER("recheck")
check(WE.Tracker:GetZoneStats("Eastern Plaguelands", false).mapPct == 100, "Forever: recheck keeps the redrawn zone's marks")

plaguelands(99)
doneCriteria = { [1091] = true }
fire("MAP_EXPLORATION_UPDATED")
check(marked() == "Light's Hope Chapel", "Forever: a place done in the Explore achievement is marked")
plaguelands(99)
earned, doneCriteria = false, { [1091] = true }
fire("MAP_EXPLORATION_UPDATED")
check(marked() == "", "Forever: places of an achievement earned by another character do not count")

plaguelands(2)
redrawnPieces, doneCriteria = { { offsetX = 537, offsetY = 367 } }, { [1091] = true }
fire("MAP_EXPLORATION_UPDATED")
check(marked() == "Corin's Crossing", "Classic: old positions, achievement places not used")
maps[1423], WOW_PROJECT_ID, GetAchievementCriteriaInfoByID = nil, nil, nil
C_MapExplorationInfo, CreateVector2D, GetAchievementInfo = nil, nil, nil

-- Classic Era: areas the client does not know are hidden, but only if it knows any
WOW_PROJECT_ID = 2
C_Map.GetAreaInfo = function(id) return id ~= 87 and "Area" or nil end
load(nil)
check(#WE.ZoneData["Elwynn Forest"].discoveryPoints == 11 and not WE:FindDiscoveryPoint(WE.ZoneData["Elwynn Forest"], "Goldshire"),
    "Classic: unknown area hidden")
check(WE.ZoneData["Riverglades"] == nil and WE.ZoneData["Shen'dralas"] == nil and WE.ZoneData["Azshara"] ~= nil, "Classic: new Forever zones hidden")
C_Map.GetAreaInfo = function() return nil end
load(nil)
check(#WE.ZoneData["Elwynn Forest"].discoveryPoints == 12, "Classic: nothing hidden when the client knows no areas")
C_Map.GetAreaInfo, WOW_PROJECT_ID = nil, nil

---------------------------------------------------------------- 0.10.0 windows
C_MapExplorationInfo, CreateVector2D = nil, nil
load(nil); fire("ADDON_LOADED", "WorldExplorerHUD")
state.player = "Alice"
goTo(1429, 0.10, 0.10, "")
local hud = WE.UI.frame
local elwynn = WE.ZoneData["Elwynn Forest"]
-- nearest place: really the closest one, with a distance
local bestPt, bestD
for _, pt in ipairs(elwynn.discoveryPoints) do
    local yd = WE.Tracker:CalculateDistance(1429, 10, 10, pt.x, pt.y)
    if not bestD or yd < bestD then bestPt, bestD = pt, yd end
end
check(hud.nearest:IsShown() and hud.nearest.place.key == bestPt.name, "HUD shows the nearest unexplored place")
check(hud.nearest.dist.text and hud.nearest.dist.text:find("%d"), "HUD shows the distance")
check(hud.mapBar.label.text == string.format(WE:L("barPlaces"), 0, #elwynn.discoveryPoints), "HUD bar text")
-- clicking it starts the compass, the Journal button turns into "Stop"
hud.nearest.scripts.OnClick(hud.nearest)
check(_G.WorldExplorerCompass.shown and WE.MapPins:IsTracked("Elwynn Forest", "point", bestPt.name), "click on the nearest place tracks it")
WE.Journal:OpenZone("Elwynn Forest")
local trackLine
for _, l in ipairs(WE.Journal:GetUsedLines()) do if l.place and l.place.key == bestPt.name then trackLine = l end end
check(trackLine and trackLine.btn.text == WE:L("btnStop"), "tracked place has a Stop button")
trackLine.btn.scripts.OnClick(trackLine.btn)
check(not _G.WorldExplorerCompass.shown, "Stop ends tracking")
-- bearing: counterclockwise from north
local function near(a, b) return math.abs(a - b) < 0.01 end
check(near(WE.Tracker:GetBearing(1429, 50, 50, 50, 40), 0), "north = 0")
check(near(WE.Tracker:GetBearing(1429, 50, 50, 40, 50), math.pi / 2), "west = 90 deg")
check(near(WE.Tracker:GetBearing(1429, 50, 50, 60, 50), -math.pi / 2), "east = -90 deg")
check(near(math.abs(WE.Tracker:GetBearing(1429, 50, 50, 50, 60)), math.pi), "south = 180 deg")
local rot
local tex = NewFrame(); function tex:SetRotation(r) rot = r end
WE.Style.UpdateArrow(tex, 1)
check(not tex:IsShown(), "no facing: arrow hidden")
GetPlayerFacing = function() return 0.25 end
WE.Style.UpdateArrow(tex, 1)
check(tex:IsShown() and near(rot, 0.75), "arrow turns relative to the player")
GetPlayerFacing = nil
-- details: missing + found cover the whole zone
WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", "Goldshire", true, false)
local det = WE.Journal:BuildDetail("Elwynn Forest", false)
check(#det.found == 1 and #det.missing == #elwynn.discoveryPoints - 1, "detail splits found and missing")
check(det.missing[1].yards <= det.missing[2].yards, "missing places: nearest first in the current zone")
check(#det.secrets == 1 and det.hiddenSecrets == 0, "secrets listed with hints on")
WE.Options:Set("showHints", false)
det = WE.Journal:BuildDetail("Elwynn Forest", false)
check(#det.secrets == 0 and det.hiddenSecrets == 1, "secrets not spoiled with hints off")
WE.Options:Set("showHints", true)
check(#WE.Journal:BuildDetail("Westfall", false).missing == #WE.ZoneData["Westfall"].discoveryPoints, "other zone: all missing")
check(pcall(WE.Journal.OpenZone, WE.Journal, "map:1453"), "unknown zone opens without error")
-- search and filters
local function rowsOf(m) local n = {} for _, s in ipairs(m.sections) do for _, r in ipairs(s.rows) do n[r.key] = true end end return n end
local byPlace = rowsOf(WE.Journal:BuildModel(false, "all", "goldsh"))
check(byPlace["Elwynn Forest"] and count(byPlace) == 1, "search finds a zone by its place")
check(rowsOf(WE.Journal:BuildModel(false, "all", " WESTF "))["Westfall"], "search ignores case and spaces")
check(count(rowsOf(WE.Journal:BuildModel(false, "all", "zzz"))) == 0, "search without a match")
check(rowsOf(WE.Journal:BuildModel(false, "visited"))["Westfall"] == nil, "visited filter")
for _, pt in ipairs(elwynn.discoveryPoints) do WE.Tracker:SetDiscoveryState("Elwynn Forest", "discoveredSubzones", pt.name, true, false) end
for _, sec in ipairs(elwynn.secrets) do WE.Tracker:SetDiscoveryState("Elwynn Forest", "secretsFound", sec.id, true, false) end
check(rowsOf(WE.Journal:BuildModel(false, "incomplete"))["Elwynn Forest"] == nil, "incomplete filter hides a finished zone")
check(WE.Tracker:GetZoneStats("Elwynn Forest", false).status == "COMPLETE", "status is a value, not a label")
WE.UI:Refresh()
check(not hud.nearest:IsShown(), "finished zone: no nearest place")
hud.scripts.OnEnter(hud)
-- zone without a place list
goTo(2001, 0.1, 0.1, "")
check(not hud.mapBar:IsShown() and hud.noList:IsShown(), "no empty bar without a place list")
hud.scripts.OnEnter(hud)
-- translated continents and tag
WE.Options:Set("lang", "ukUA")
check(WE:GetContinentName("Kalimdor") == "Калімдор" and WE:GetContinentName("X") == "X", "continent names translated, unknown kept")
check(hud.title.text:find("Нова", 1, true), "Forever tag translated")
WE.Options:Set("lang", "enUS")
-- compact mode, scale keeps the saved place, reset
goTo(1436, 0.1, 0.1, "")
SlashCmdList.WORLDEXPLORER("compact")
check(WorldExplorerCharDB.hudCompact and not hud.nearest:IsShown(), "/we compact")
SlashCmdList.WORLDEXPLORER("compact")
check(hud.nearest:IsShown(), "full HUD again")
WorldExplorerCharDB.pos = { "TOPLEFT", "TOPLEFT", 100, -50 }
WE.Settings.scaleSlider.scripts.OnValueChanged(WE.Settings.scaleSlider, 0.8)
check(near(WorldExplorerCharDB.hudScale, 0.8) and near(WorldExplorerCharDB.pos[3], 125), "scaled HUD stays where it was put")
WorldExplorerCharDB.compassPos, WorldExplorerCharDB.toastPos = { "TOP", "TOP", 0, 0 }, { "TOP", "TOP", 0, 0 }
WE.Options:ResetPositions()
check(not WorldExplorerCharDB.pos and not WorldExplorerCharDB.compassPos and not WorldExplorerCharDB.toastPos, "positions reset")
-- context menu and dropdowns
local function clickMenu(text)
    for _, r in ipairs(WE.Style.GetMenuRows()) do
        if r:IsShown() and r.text.text == text then r.scripts.OnClick(r); return true end
    end
end
hud.scripts.OnMouseUp(hud, "RightButton")
check(clickMenu(WE:L("menuScopeAccount")) and WorldExplorerCharDB.accountScope == true, "HUD menu switches scope")
WE.Settings.langDropdown.scripts.OnClick(WE.Settings.langDropdown)
check(clickMenu("Українська") and WorldExplorerCharDB.lang == "ukUA", "language dropdown")
WE.Options:Set("lang", "enUS"); WE.Options:Set("accountScope", false)
hud.scripts.OnMouseUp(hud, "RightButton")
check(clickMenu(WE:L("menuHide")) and not hud:IsShown(), "HUD menu hides the HUD")
WE.Options:Set("showHUD", true)
-- toast opens the zone in the Journal
WE.Journal:GetFrame():Hide()
WE.Toast:Show("area", "X", "h", "s", "Westfall")
local tst = _G.WorldExplorerToast
tst.scripts.OnUpdate(tst, 0.3)
tst.scripts.OnEnter(tst); tst.scripts.OnUpdate(tst, 60)
check(WE.Toast:IsBusy(), "toast waits under the mouse")
tst.scripts.OnClick(tst, "LeftButton")
check(WE.Journal:GetFrame():IsShown() and WorldExplorerCharDB.journalZone == "Westfall", "toast click opens the zone")
tst.scripts.OnUpdate(tst, 1)
check(not WE.Toast:IsBusy(), "clicked toast goes away")
-- old Journal checkbox is carried over
WorldExplorerCharDB.journalHideUnvisited = true
WE.Options:InitDefaults()
check(WorldExplorerCharDB.journalFilter == "visited" and WorldExplorerCharDB.journalHideUnvisited == nil, "old hide-unvisited option migrated")
-- #8: one redraw per frame
local queue = {}
C_Timer = { After = function(_, fn) table.insert(queue, fn) end }
local pinDraws, origPins = 0, WE.MapPins.Refresh
WE.MapPins.Refresh = function(...) pinDraws = pinDraws + 1; return origPins(...) end
goTo(1436, 0.2, 0.2, ""); fire("ZONE_CHANGED_NEW_AREA"); fire("ZONE_CHANGED_INDOORS")
check(pinDraws == 0 and #queue == 1, "redraw waits for the next frame")
queue[1]()
check(pinDraws == 1, "three zone events, one redraw")
C_Timer = nil

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)

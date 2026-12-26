local addonName, WE = ...

-- Legacy / alternative zone names that must resolve to a canonical ZoneData key.
-- Covers old duplicate entries and saved data recorded under them before v0.5.0.
WE.ZoneAliases = {
    ["Mul Gore"] = "Mulgore",
    ["Zephras Isle"] = "Isle of Zefris",
}

-- Zones added by WoW Forever do not exist in Classic Era or TBC Anniversary.
-- WOW_PROJECT_CAMELOT is the Forever client's project id. When the client does
-- not say which game it is (WOW_PROJECT_ID missing), keep every zone.
function WE.IsForeverClient()
    if WOW_PROJECT_ID == nil then return true end
    return WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end

if not WE.IsForeverClient() then
    for key, meta in pairs(WE.ZoneData) do
        if meta.category == "FOREVER_NEW" then
            WE.ZoneData[key] = nil
        end
    end
    for alias, key in pairs(WE.ZoneAliases) do
        if not WE.ZoneData[key] then
            WE.ZoneAliases[alias] = nil
        end
    end
end

-- Does this client know at least one of the place's areas? Classic Era and TBC
-- Anniversary lack the areas WoW Forever added to the old zones.
local function ClientKnowsPlace(place)
    for _, areaID in ipairs(place.areas) do
        local name = C_Map.GetAreaInfo(areaID)
        if name and name ~= "" then return true end
    end
    return false
end

-- Joins the generated places (Data/Places.lua) to their zones.
local function AttachPlaces()
    local isForever = WE.IsForeverClient()
    local checkAreas = not isForever and C_Map and C_Map.GetAreaInfo
    for key, meta in pairs(WE.ZoneData) do
        local data = WE.PlaceData[key]
        meta.achievement = data and data.achievement
        meta.discoveryPoints = {}
        for _, place in ipairs(data and data.places or {}) do
            -- WoW Forever redrew some maps, so the place's piece has another corner there.
            if isForever and place.forever then
                place.left, place.top = place.forever.left, place.forever.top
            end
            if not checkAreas or ClientKnowsPlace(place) then
                table.insert(meta.discoveryPoints, place)
            end
        end
        -- The client answered for none of them: it cannot tell, so hide nothing.
        if data and #meta.discoveryPoints == 0 then meta.discoveryPoints = data.places end
    end
end
AttachPlaces()

local mapIDIndex = nil   -- [uiMapID] = zoneKey, from static mapIDs
local nameIndex = nil    -- [lowercased name] = zoneKey, from keys, aliases and names_* fields

local function BuildIndexes()
    mapIDIndex, nameIndex = {}, {}
    for key, meta in pairs(WE.ZoneData) do
        nameIndex[key:lower()] = key
        for _, id in ipairs(meta.mapIDs or {}) do
            mapIDIndex[id] = key
        end
        for _, alt in ipairs(meta.altNames or {}) do
            nameIndex[alt:lower()] = key
        end
        -- Derived values: never hand-maintained totals.
        meta.totalSubzones = meta.discoveryPoints and #meta.discoveryPoints or 0
        meta.questSet = {}
        for _, qid in ipairs(meta.quests or {}) do
            meta.questSet[qid] = true
        end
        meta.pointByName = {}
        for _, pt in ipairs(meta.discoveryPoints or {}) do
            meta.pointByName[pt.name:lower()] = pt
            if pt.name_uk then meta.pointByName[pt.name_uk:lower()] = pt end
        end
    end
    for alias, key in pairs(WE.ZoneAliases) do
        nameIndex[alias:lower()] = key
    end
end

function WE:GetZoneMeta(zoneKey)
    if not zoneKey then return nil end
    return self.ZoneData[zoneKey]
end

-- Name -> canonical zone key (or nil if the zone is not in the database).
function WE:ResolveZoneKeyByName(name)
    if not name or name == "" then return nil end
    if not nameIndex then BuildIndexes() end
    return nameIndex[name:lower()]
end

-- Static uiMapID -> canonical zone key (or nil if the database has no such map).
function WE:GetStaticZoneKey(mapID)
    return mapIDIndex[mapID]
end

-- Learned uiMapID -> zoneKey cache (for custom zones without static IDs).
local function LearnedCache()
    if WorldExplorerDB then
        WorldExplorerDB.mapIDCache = WorldExplorerDB.mapIDCache or {}
        return WorldExplorerDB.mapIDCache
    end
    return nil
end

local function GetMapInfoSafe(mapID)
    if mapID and C_Map and C_Map.GetMapInfo then
        return C_Map.GetMapInfo(mapID)
    end
    return nil
end

-- Only zone-level maps may be learned: a continent, parent or micro map that
-- happens to share a zone's name must never end up in the account-wide cache,
-- or pins would be drawn with the wrong coordinates forever (issue #12).
local function IsLearnableMap(info)
    if not (info and Enum and Enum.UIMapType) then return false end
    return info.mapType == Enum.UIMapType.Zone
end
WE.IsLearnableMap = IsLearnableMap -- exposed for the schema 4 migration and tests

local function ResolveSingleMap(mapID, info)
    local byName = info and WE:ResolveZoneKeyByName(info.name) or nil
    local static = mapIDIndex[mapID]
    -- Name wins on conflict: protects against a static ID that means something
    -- else on this client/server.
    if byName then
        local cache = LearnedCache()
        if cache and not static and IsLearnableMap(info) then cache[mapID] = byName end
        return byName
    end
    if static then return static end
    local cache = LearnedCache()
    return cache and cache[mapID] or nil
end

-- uiMapID -> zoneKey. Walks up through micro-dungeon / sub-maps to the parent zone.
-- Returns zoneKey (canonical, or "map:<id>" for unknown zones), zone-level mapID, display name.
-- exact = true: do not walk up to parent maps (used for the map the player is *viewing*,
-- where pins must only be drawn on the zone map itself).
function WE:ResolveZoneKeyByMapID(mapID, exact)
    if not mapID then return nil end
    if not mapIDIndex then BuildIndexes() end

    local firstInfo = GetMapInfoSafe(mapID)
    local id, info, depth = mapID, firstInfo, 0
    while id and depth < 6 do
        local key = ResolveSingleMap(id, info)
        if key then
            return key, id, (info and info.name) or key
        end
        if exact then
            return "map:" .. tostring(mapID), mapID, firstInfo and firstInfo.name
        end
        local mt = info and info.mapType
        local isSubMap = Enum and Enum.UIMapType and mt and mt > Enum.UIMapType.Zone
        if not isSubMap or not info.parentMapID or info.parentMapID == 0 then break end
        id = info.parentMapID
        info = GetMapInfoSafe(id)
        depth = depth + 1
    end

    -- Unknown zone: key by the zone-level mapID so it is locale-independent.
    local zoneID, zoneInfo = mapID, firstInfo
    if Enum and Enum.UIMapType then
        local guard = 0
        while zoneInfo and zoneInfo.mapType and zoneInfo.mapType > Enum.UIMapType.Zone
            and zoneInfo.parentMapID and zoneInfo.parentMapID ~= 0 and guard < 6 do
            zoneID = zoneInfo.parentMapID
            zoneInfo = GetMapInfoSafe(zoneID)
            guard = guard + 1
        end
    end
    return "map:" .. tostring(zoneID), zoneID, (zoneInfo and zoneInfo.name) or nil
end

-- The player's current zone: { key, meta, mapID, name }.
function WE:GetCurrentZone()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local key, zoneMapID, name
    if mapID then
        key, zoneMapID, name = self:ResolveZoneKeyByMapID(mapID)
    end
    local realText = GetRealZoneText and GetRealZoneText() or nil
    if not key then
        -- Very old clients without C_Map: fall back to the zone text.
        key = self:ResolveZoneKeyByName(realText) or ((realText and realText ~= "") and realText or nil)
    end
    if not key then return nil end
    return {
        key = key,
        meta = self:GetZoneMeta(key),
        mapID = zoneMapID or mapID,
        name = (realText and realText ~= "") and realText or name or key,
    }
end

-- Does the client's map `mapID` really show the zone `zoneKey`?
--   true  - its name resolves to this zone;
--   false - it is not a zone-level map, or its name resolves to another zone;
--   nil   - cannot tell (no C_Map, unknown ID, or a localized name the database
--           does not know - normal on non-English clients).
local function MapMatchesZone(mapID, zoneKey)
    local info = GetMapInfoSafe(mapID)
    if not info then return nil end
    if Enum and Enum.UIMapType and info.mapType and info.mapType ~= Enum.UIMapType.Zone then
        return false
    end
    local byName = info.name and info.name ~= "" and WE:ResolveZoneKeyByName(info.name) or nil
    if byName == nil then return nil end
    return byName == zoneKey
end

-- The uiMapID to open or name for a stored zone key (issue #11).
-- A static ID is used only if this client confirms it by name; otherwise a
-- learned ID is preferred; "map:<id>" keys carry their own ID.
function WE:GetZoneMapID(zoneKey)
    if not zoneKey then return nil end
    local direct = tonumber(zoneKey:match("^map:(%d+)$"))
    if direct then return direct end

    local meta = self:GetZoneMeta(zoneKey)
    local statics = meta and meta.mapIDs or {}
    local unverified
    for _, id in ipairs(statics) do
        local ok = MapMatchesZone(id, zoneKey)
        if ok then return id end
        if ok == nil and not unverified then unverified = id end
    end

    local cache = WorldExplorerDB and WorldExplorerDB.mapIDCache
    local best
    for cachedID, k in pairs(cache or {}) do
        if k == zoneKey and MapMatchesZone(cachedID, zoneKey) ~= false then
            if not best or cachedID < best then best = cachedID end -- deterministic
        end
    end
    if best then return best end

    -- Nothing confirmed, nothing contradicted: trust the static ID.
    return unverified
end

-- Localized display name for a stored zone key.
function WE:GetZoneDisplayName(zoneKey)
    if not zoneKey then return "?" end
    local info = GetMapInfoSafe(self:GetZoneMapID(zoneKey))
    if info and info.name and info.name ~= "" then return info.name end
    local acc = WorldExplorerDB and WorldExplorerDB.account and WorldExplorerDB.account.zones and WorldExplorerDB.account.zones[zoneKey]
    if acc and acc.displayName then return acc.displayName end
    return zoneKey
end

-- Resolves a discovery point by any of its names (canonical English or localized).
function WE:FindDiscoveryPoint(meta, subZoneText)
    if not meta or not subZoneText or subZoneText == "" then return nil end
    if not meta.pointByName then BuildIndexes() end
    return meta.pointByName[subZoneText:lower()]
end

-- Current name of a place saved under a name used before 0.9.0 (or nil).
function WE:GetRenamedPlace(zoneKey, oldName)
    local renamed = self.RenamedPlaces[zoneKey]
    return renamed and renamed[oldName]
end

-- Continent names are stored in English (also the sorting key); translated for display only.
function WE:GetContinentName(continent)
    if not continent then return self:L("continentWorld") end
    local key = "continent_" .. continent
    local text = self:L(key)
    return text ~= key and text or continent
end

function WE:GetLocalizedPointName(pt)
    if not pt then return "" end
    if WE.Locale and WE.Locale:GetLang() == "ukUA" and pt.name_uk and pt.name_uk ~= "" then
        return pt.name_uk
    end
    return pt.name
end

function WE:GetLocalizedSecretField(sec, field)
    if not sec then return "" end
    if WE.Locale and WE.Locale:GetLang() == "ukUA" then
        local ukVal = sec[field .. "_uk"]
        if ukVal and ukVal ~= "" then
            return ukVal
        end
    end
    return sec[field] or ""
end

-- Build derived fields eagerly at load (ZoneData is static).
BuildIndexes()

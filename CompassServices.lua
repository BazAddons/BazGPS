-- SPDX-License-Identifier: GPL-2.0-or-later
local _, private = ...
local host = BazGPS
local types = private.CompassServiceTypes
local observed = private.ForeverServices or {}
local routesByMap

local function IndexRouteServices(engine)
    local maps = {}
    for _, node in ipairs(engine.Nodes.Pois or {}) do
        local kind = node.kind
        if kind == "trainer" then
            if engine.Professions[node.trainer] then kind = "profession"
            elseif engine.CLASS_TOKENS[node.trainer] then kind = "class" end
        end
        if types[kind] and node.mapID then
            local list = maps[node.mapID] or {}
            maps[node.mapID] = list
            list[#list + 1] = { kind = kind, node = node }
        end
    end
    return maps
end

local function HasAccess(engine, node, faction)
    if node.faction then return node.faction == faction end
    local settlement = engine.Cities[node.city] or engine.Towns[node.town]
    if settlement and settlement.faction and settlement.faction ~= faction then return false end
    if not node.npcs then return true end
    for _, npc in ipairs(node.npcs) do
        if not npc.faction or npc.faction == faction then return true end
    end
    return false
end

function host:CollectCompassServices(maps, enabled, faction, add)
    local engine = self.Routes and self.Routes.engine
    local class = UnitClass and select(2, UnitClass("player"))
    if engine and not routesByMap then routesByMap = IndexRouteServices(engine) end
    local side = faction == "Alliance" and "A" or faction == "Horde" and "H"
    for _, map in ipairs(maps) do
        for _, entry in ipairs(observed[map] or {}) do
            local kind, id, name, access, x, y = unpack(entry)
            if enabled[kind] and (access == "AH" or access == side) then
                add(map, { name = name, position = CreateVector2D(x, y) }, kind, id .. ":" .. map .. ":" .. x .. ":" .. y, true)
            end
        end
        for _, entry in ipairs(routesByMap and routesByMap[map] or {}) do
            local node, kind = entry.node, entry.kind
            local classAllowed = (node.trainer ~= "PET" or class == "HUNTER") and (node.trainer ~= "DEMON" or class == "WARLOCK")
            if enabled[kind] and classAllowed and HasAccess(engine, node, faction) then
                local name = engine:GetNodeName(node.id)
                if name then
                    add(map, { name = name, position = CreateVector2D(node.x, node.y),
                        classToken = kind == "class" and node.trainer or nil,
                        professionToken = kind == "profession" and node.trainer or nil }, kind, node.id, true)
                end
            end
        end
    end
end

local patterns = {
    { "mailbox", "mailbox" }, { "repair", "repair" }, { "auction", "auction" },
    { "bank", "bank" }, { "innkeeper", "inn" }, { "stable", "stable" },
    { "profession", "profession" }, { "tradeskill", "profession" },
    { "reagent", "reagent" }, { "battlemaster", "battlemaster" },
    { "classtrainer", "class" }, { "trainer", "trainer" }, { "vendor", "vendor" },
}
function host:CompassServiceKind(atlas)
    local lower = atlas:lower()
    for _, pattern in ipairs(patterns) do
        if lower:find(pattern[1], 1, true) then return pattern[2] end
    end
end

-- Some native class-trainer pins name the class, others only name the NPC.
-- A matching directory entry can identify the latter during deduplication.
function host:CompassTrainerClass(title, atlas)
    local words = " " .. title:lower():gsub("[%s%p]+", " ") .. " "
    local atlasWords = " " .. atlas:lower():gsub("[%s%p]+", " ") .. " "
    local best, length = nil, 0
    for token, male in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do
        if atlasWords:find(" " .. token:lower() .. " ", 1, true) then return token end
        local female = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[token]
        -- Prefer the full class name when two names overlap (e.g. Demon Hunter).
        for _, name in ipairs({male, female}) do
            if #name > length and words:find(" " .. name:lower() .. " ", 1, true) then
                best, length = token, #name
            end
        end
    end
    return best
end

-- Base skill lines identify professions across locales. Native trainer pins
-- can use the localized profession name in their title or the English name in their atlas.
local professionNames = {
    [171]="Alchemy", [164]="Blacksmithing", [185]="Cooking", [333]="Enchanting",
    [202]="Engineering", [129]="First Aid", [356]="Fishing", [182]="Herbalism",
    [165]="Leatherworking", [186]="Mining", [393]="Skinning", [197]="Tailoring",
    [755]="Jewelcrafting", [773]="Inscription", [794]="Archaeology",
}

local function NameKey(value)
    return value:lower():gsub("[%s%p]+", "")
end

local function LearnedProfessions()
    local learned = {}
    local function Record(name, skillLine)
        if name and name ~= "" then learned[NameKey(name)] = true end
        if professionNames[skillLine] then learned[NameKey(professionNames[skillLine])] = true end
    end
    if GetProfessions and GetProfessionInfo then
        -- Empty primary slots can precede learned secondary professions.
        for _, index in pairs({GetProfessions()}) do
            local name, _, _, _, _, _, skillLine = GetProfessionInfo(index)
            Record(name, skillLine)
        end
    elseif C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
        for index = 1, C_SkillInfo.GetNumSkillLines() or 0 do
            local skill = C_SkillInfo.GetSkillLineInfo(index)
            if skill and not skill.isHeader and professionNames[skill.skillID] then Record(skill.name, skill.skillID) end
        end
    end
    return learned
end

local function KnowsProfession(learned, point)
    if point.professionToken then return learned[NameKey(point.professionToken)] end
    local title, atlas = NameKey(point.title), NameKey(point.atlas or "")
    local description = point.trainerDescription and NameKey(point.trainerDescription)
    for name in pairs(learned) do
        if title:find(name, 1, true) or atlas:find(name, 1, true)
            or (description and description:find(name, 1, true)) then return true end
    end
end

function host:FilterCompassTrainers(points, ownClass, ownProfessions)
    if not ownClass and not ownProfessions then return points end
    local class = ownClass and select(2, UnitClass("player"))
    local learned = ownProfessions and LearnedProfessions()
    local filtered = {}
    for _, point in ipairs(points) do
        local keep = true
        if ownClass and point.placeKind == "class" then
            keep = class and point.classToken == class
        elseif ownProfessions and point.placeKind == "profession" then
            keep = KnowsProfession(learned, point)
        end
        if keep then filtered[#filtered + 1] = point end
    end
    return filtered
end

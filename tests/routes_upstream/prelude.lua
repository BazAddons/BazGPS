-- Mapzeroth tests, Copyright (c) 2026 tr0tsky, MIT. See Routes/Vendor/LICENSE.

function check(cond, msg)
    if not cond then error("CHECK FAILED: " .. tostring(msg), 2) end
end

-- A player context. overrides: faction, class, race, level, spells = {id, ...}
function makeCtx(overrides)
    overrides = overrides or {}
    local known, items, toys = {}, {}, {}
    for _, id in ipairs(overrides.spells or {}) do known[id] = true end
    for _, id in ipairs(overrides.items or {}) do items[id] = true end
    for _, id in ipairs(overrides.toys or {}) do toys[id] = true end
    local equippable, equipped = {}, {}
    for _, id in ipairs(overrides.equippable or {}) do equippable[id] = true end
    for _, id in ipairs(overrides.equipped or {}) do equipped[id] = true end
    local ctx = {
        faction = overrides.faction or "Alliance",
        class = overrides.class or "MAGE",
        race = overrides.race or "Human",
        raceID = overrides.raceID or 1,
        level = overrides.level or 20,
        knowsSpell = function(id) return known[id] or false end,
        professionSkill = function(token) return (overrides.skills or {})[token] end,   -- skills = { TAILORING = 76 }; absent: unknown
        talentRank = function(id) return (overrides.talents or {})[id] or 0 end,   -- talents = { [spellID] = points }
        hasItem = function(id) return items[id] or false end,
        hasToy = function(id) return toys[id] or false end,
        isEquippable = function(id) return equippable[id] or false end,
        isEquipped = function(id) return equipped[id] or false end,
        cooldownRemaining = function(id) return (overrides.cooldowns or {})[id] or 0 end,
        itemCooldownRemaining = function(id) return (overrides.itemCooldowns or {})[id] or 0 end,
        hearthNode = overrides.hearthNode or (overrides.hearthPlace and overrides.hearthPlace.id),
        hearthPlace = overrides.hearthPlace,       -- where the hearthstone lands when no inn is there (Hearth.lua)
        campPlace = overrides.campPlace,           -- where Return to Camp goes (Hearth.lua)
        questCompleted = function(id) return (overrides.quests or {})[id] or false end,
        reputationReaction = function(id) return (overrides.reps or {})[id] end,   -- reps = { [factionID] = reaction }
        holidayActive = function(key) return (overrides.holidays or {})[key] or false end,
        loadingScreenTax = overrides.loadingScreenTax or 15,
        reagentFree = overrides.reagentFree,       -- the Reagent Economy perk: spells need no reagents
        reagentSaving = overrides.reagentSaving,   -- seconds a reagent spent must save; nil: the default
        maxCooldown = overrides.maxCooldown,                 -- seconds; nil is no limit
        mapArtID = function(id) return (overrides.mapArt or {})[id] end,     -- which side of Zidormi's zones
    }
    setFlights(ctx, overrides.flights or "all", overrides.assumeFlights)
    return ctx
end

-- Which flight points a test character can fly to, as the game's context has them (both predicates, always):
-- "all" (the default) is every flight, no rule; a function id -> true / false / nil is the raw found fact,
-- used by FlightKnowledge.Usable's rule with `assume` standing for the assumeFlightsFound setting.
function setFlights(ctx, found, assume)
    local FK = addon.FlightKnowledge
    if found == "all" then
        ctx.flightNodeFound = function() return true end
        ctx.flightUsable = FK.AnyFlight
    else
        ctx.flightNodeFound = found
        ctx.flightUsable = function(id) return FK.Usable(found(id), assume) end
    end
end

-- Rough yards between nodes: no client here, so zone maps are treated as
-- 2500 x 1700 yards and unrelated maps as a flat 3000 yards apart.
function useTestDistances()
    addon.TravelGraph.DistanceProvider = function(a, b)
        if a.mapID == b.mapID then
            return math.sqrt(((a.x - b.x) * 2500) ^ 2 + ((a.y - b.y) * 1700) ^ 2)
        end
        return 3000
    end
    -- The shipped Geometry.lua was measured with the client's real distances: a test measuring with these instead
    -- computes its geometry with them too, or its walks and flights would mix the two.
    addon.Geometry, addon.GeometryMeta, addon.GeometryPacked = nil, nil, nil
end

-- Yards between places as the retail client measures them (--modern only): each map projected into its continent's
-- world coordinates by RETAIL_MAP_BOUNDS (map x runs east to west across world Y, map y north to south across world X);
-- places on two continents have no distance, as in the client. The shipped Geometry.lua was measured this way, so it
-- stays.
function useRetailDistances()
    local bounds = assert(RETAIL_MAP_BOUNDS, "useRetailDistances needs a --modern run")
    local function world(p)
        local b = bounds[p.mapID]
        if not b then return nil end
        return b.continent, b.maxY - p.x * (b.maxY - b.minY), b.maxX - p.y * (b.maxX - b.minX)
    end
    addon.TravelGraph.DistanceProvider = function(a, b)
        local ca, ay, ax = world(a)
        local cb, by, bx = world(b)
        if not ca or ca ~= cb then return nil end
        return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
    end
end

-- Route from startID to goalID as this player; returns the result or nil.
function route(ctx, startID, goalID)
    addon.World:Build()
    local graph = addon.TravelGraph:Build(ctx)
    return addon.Pathfinder:FindPath(graph, startID, goalID)
end

function methods(result)
    local out = {}
    for _, step in ipairs(result.steps) do out[#out + 1] = step.method end
    return table.concat(out, ",")
end

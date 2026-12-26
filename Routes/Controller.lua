-- SPDX-License-Identifier: MIT
local host, routes = BazGPS, BazGPS.Routes
if not routes then return end
local engine, gps = routes.engine, host:GetModule("GPS")

local defaults = { routesEnabled = true, routesFlights = true, routesTransport = true,
    routesPortals = true, routesSpells = true, routesHearth = true,
    routesLoadingTime = 10, routesHearthSaving = 90, routesRoads = 3, routeData = {} }
for key, value in pairs(defaults) do gps.config.defaults[key] = value end

engine.Options = {}
function engine.Options:Get(key)
    if key == "loadingScreenTax" then return gps:GetSetting("routesLoadingTime") end
    if key == "roadPreference" then return gps:GetSetting("routesRoads") end
    if key == "assumeFlightsFound" then return false end
    if key == "maxCooldown" then return 8 end
    if key == "reagentSaving" then return 120 end
end
function engine.Options:Range(key) if key == "maxCooldown" then return 0, 8 end end
engine.PlanningYield = function() if coroutine.running() then coroutine.yield() end end

-- Apply preferences to every graph, including the planner's diagnostic searches.
local BuildGraph = engine.TravelGraph.Build
function routes:Allows(edge)
    local method = edge.method
    if method == "taxi" then return gps:GetSetting("routesFlights") end
    if method == "ship" or method == "zeppelin" or method == "tram" then return gps:GetSetting("routesTransport") end
    if method == "portal" then return gps:GetSetting("routesPortals") end
    if method == "hearthstone" then return gps:GetSetting("routesHearth") end
    if method == "teleport" then return gps:GetSetting("routesSpells") end
    return true
end
function engine.TravelGraph:Build(ctx)
    local graph = BuildGraph(self, ctx)
    local function Filter(list)
        for i = #list, 1, -1 do if not routes:Allows(list[i]) then table.remove(list, i) end end
    end
    for _, list in pairs(graph.adjacency) do Filter(list) end
    Filter(graph.anywhere)
    return graph
end

local function Copy(t)
    local result = {}
    for key, value in pairs(t or {}) do result[key] = value end
    return result
end
local function Key(point)
    if not point or not point.map or type(point.x) ~= "number" or type(point.y) ~= "number" then return nil end
    return string.format("%s%s:%.5f:%.5f:%s", point.corpse and "corpse:" or "", point.map, point.x, point.y, point.title or "")
end

function routes:Stop()
    self.key, self.point, self.worker, self.plan, self.model, self.reason = nil, nil, nil, nil, nil, nil
    self.dirty, self.capabilities, self.retryAt = nil, nil, nil
    engine.Navigation:Stop()
end

function routes:Fail(message, detail)
    self.worker, self.plan, self.model = nil, nil, nil
    self.reason, self.lastError = message, detail
    self.retryAt = GetTime() + 30
    engine.Navigation:Stop()
end

-- Use the same local-travel rule for planning and periodic capability checks.
-- Walking toward an inn can retire a pending hearth without using the item.
local function RouteContext(start)
    local ctx = engine:GetPlayerContext()
    if start and ctx.hearthNode then
        local inn = ctx.hearthPlace or engine.World:GetNode(ctx.hearthNode)
        if inn then
            local sameCity = start.mapID == inn.mapID and engine.CityPaths and engine.CityPaths[start.mapID]
            local yards = not sameCity and engine.TravelGraph.DistanceProvider(start, inn)
            if sameCity or (yards and yards <= 500) then
                ctx.hearthNode, ctx.hearthPlace = nil, nil
            end
        end
    end
    return ctx
end

-- Only run the second search when the winning route spends the cooldown.
-- Compare the retimed routes, keeping the actual ETA and the same fare limit.
local function ChoosePlan(session, entry)
    if not session then return end
    local plan = engine.Journey:PlanEntry(session, entry)
    local first = plan and plan.steps[1]
    if not first or first.method ~= "hearthstone" then return plan end
    local saving = gps:GetSetting("routesHearthSaving")
    if saving <= 0 then return plan end
    local alternate = Copy(entry)
    alternate.banned = {}
    for _, edge in ipairs(session.graph.anywhere) do
        if edge.method == "hearthstone" then
            alternate.banned[engine.Pathfinder.AbilityKey(edge.source)] = true
        end
    end
    coroutine.yield()
    local other = engine.Journey:PlanEntry(session, alternate)
    if other and not other.unaffordable and other.cost - plan.cost < saving then return other end
    return plan
end

local BeyondGate
function routes:Request(point)
    self.key, self.point = Key(point), Copy(point)
    self.plan, self.model, self.reason, self.dirty = nil, nil, "Planning route...", nil
    self.lastPlanAt, self.bestDistance, self.stepIndex = GetTime(), nil, nil
    self.lastError = nil
    self.retryAt = nil
    engine.Navigation:Stop()
    self.worker = coroutine.create(function()
        local dest = engine:PlaceAt(point.map, point.x, point.y, "BAZGPS")
        local start = engine:GetPlayerStart()
        if not dest or not start then
            self:Fail("Direct guidance: route data unavailable for this location.")
            return
        end
        dest.name = point.title or "Destination"
        local entry = { nodeID = dest.id, dest = dest, name = dest.name }
        local ctx = RouteContext(start)
        self.capabilities = self:CapabilityKey(ctx)
        local function PlanFrom(origin)
            local session = engine.Journey:Build(ctx, origin, { dest })
            coroutine.yield()
            return ChoosePlan(session, entry)
        end
        local plan = PlanFrom(start)
        local outside = plan and BeyondGate(plan.steps[1], plan.steps[2], start)
        if outside then plan = PlanFrom(outside) or plan end
        if not plan or #plan.steps == 0 then
            self:Fail("Direct guidance: no route found. Visit a flight master to learn your flights.")
        elseif plan.unaffordable then
            self:Fail("Direct guidance: this route's flight fares exceed your money.")
        else
            -- Resolve road geometry in the planning coroutine, not on map open.
            local began = debugprofilestop and debugprofilestop()
            for _, step in ipairs(plan.steps) do
                engine.MapRoute:DrawnPath(step)
                if began and debugprofilestop()-began >= 4 then
                    coroutine.yield()
                    began = debugprofilestop()
                end
            end
            self.entry, self.plan, self.reason = entry, plan, nil
            if plan.steps[1].method == "hearthstone" then plan.hearthOrigin = start end
            engine.Navigation:Start(entry, plan)
            self.model = engine.Navigation:Update(engine.Navigation:Sample())
        end
    end)
end

-- Availability changes (cooldowns, reagents, ghost state, riding) invalidate a plan.
-- Check at most every five seconds, never once per arrow refresh.
function routes:CapabilityKey(ctx)
    local keys = { tostring(ctx.ghost), tostring(ctx.money), tostring(engine:GetGroundSpeed(nil, ctx)) }
    for _, entry in ipairs(engine:GetKnownTeleports(ctx)) do
        if self:Allows({ method = entry.method }) then
            local ability = entry.ability or {}
            keys[#keys + 1] = tostring(entry.to) .. ":" .. tostring(ability.spellID or ability.itemID)
        end
    end
    table.sort(keys)
    return table.concat(keys, "|")
end

function routes:Invalidate()
    self.dirty = true
end

-- A shortcut can reduce the distance to the destination while leaving the
-- trail behind. Compare against the same expanded road the maps draw.
local function TrailPosition(step, sample)
    if not sample.mapID or not step.path or #step.path < 2 then return false end
    local world = engine.TravelGraph.WorldPosition
    local x, y, continent = world(sample)
    if not x or not y or not continent then return false end
    local path = engine.MapRoute:DrawnPath(step)
    if step.trailSource ~= path then
        local points = {}
        for i, p in ipairs(path) do
            local px, py, id
            if p.world then
                px, py, id = p.world.x, p.world.y, p.world.continent
            else
                px, py, id = world(p)
            end
            if not px or not py or id ~= continent then return false end
            local prev = points[i-1]
            local along = prev and prev.along + math.sqrt((px-prev.x)^2 + (py-prev.y)^2) or 0
            points[i] = { x = px, y = py, along = along }
        end
        step.trailSource, step.trailPoints, step.trailContinent = path, points, continent
    end
    -- No previous progress here: Walked otherwise retains the last segment
    -- even when the player is outside the renderer's 60-yard corridor.
    if step.trailContinent ~= continent or #step.trailPoints < 2 then return end
    local i, t = engine.MapRoute.Walked(step.trailPoints, x, y)
    if not i then return true end
    local a, b = step.trailPoints[i], step.trailPoints[i+1]
    local dx, dy = x-a.x-t*(b.x-a.x), y-a.y-t*(b.y-a.y)
    return false, a.along+t*(b.along-a.along), dx*dx+dy*dy
end

-- City map bounds can extend down the road outside the walls. Only move
-- the start across a paired gate when already on its outgoing walk.
BeyondGate = function(walk, onward, sample)
    if not sample.mapID or not walk or not walk.nodeID or not onward
        or walk.method ~= "walk" or onward.method ~= "walk" then return end
    local inner = engine.World:GetNode(walk.nodeID)
    if not inner or inner.kind ~= "entrance" or not inner.city then return end
    local outer = engine.World:GetNode(onward.fromID)
    if not outer or outer.kind ~= "entrance" or outer.city ~= inner.city
        or outer.mapID == inner.mapID or engine.Cities[inner.city].mapID ~= inner.mapID then return end
    local _, along, offset2 = TrailPosition(onward, sample)
    if not along or along < 30 or along > 300 or offset2 > 20*20 then return end
    local continent, pos = C_Map.GetWorldPosFromMapPos(sample.mapID, CreateVector2D(sample.x, sample.y))
    if not continent or not pos then return end
    local id, projected = C_Map.GetMapPosFromWorldPos(continent, pos, outer.mapID)
    if id ~= outer.mapID or not projected then return end
    local x, y = projected:GetXY()
    if x < 0 or x > 1 or y < 0 or y > 1 then return end
    return { id = string.format("YOU_%d_%d_%d", id, math.floor(x*2000+.5), math.floor(y*2000+.5)),
        mapID = id, x = x, y = y }
end

function routes:Update()
    if not self.point or not gps:GetSetting("routesEnabled") then return end
    local now = GetTime()
    local onTaxi = UnitOnTaxi and UnitOnTaxi("player")
    local inTransit = onTaxi or (self.model and self.model.phase == "underway")
    if self.dirty and not inTransit and now - (self.lastPlanAt or 0) >= 2 then
        self:Request(self.point)
    end
    if self.worker then
        local worker = self.worker
        local ok, error = coroutine.resume(worker)
        if not ok then self:Fail("Direct guidance: route planning unavailable. Use /gps route for details.", tostring(error))
        elseif self.worker == worker and coroutine.status(worker) == "dead" then self.worker = nil end
        return
    end
    if engine.Navigation:IsActive() then
        local sample = engine.Navigation:Sample()
        self.model = engine.Navigation:Update(sample)
        local model = self.model
        if model and model.replan then self:Invalidate(); return end
        if model and model.kind == "walk" and model.distance then
            if self.stepIndex ~= model.index then self.bestDistance, self.stepIndex = model.distance, model.index end
            self.bestDistance = math.min(self.bestDistance or model.distance, model.distance)
            if model.distance > self.bestDistance + 150 and now - self.lastPlanAt >= 20 then self:Invalidate() end
            local step = model.step
            if not inTransit and not sample.onTaxi and step.method == "walk" and
                (BeyondGate(step, self.plan.steps[model.index+1], sample) or TrailPosition(step, sample)) then
                step.offTrailSince = step.offTrailSince or now
                if now - step.offTrailSince >= 1 and now - self.lastPlanAt >= 5 then self:Invalidate() end
            else
                step.offTrailSince = nil
            end
        end
    elseif self.retryAt and now >= self.retryAt then
        self:Invalidate()
    end
    if not inTransit and now >= (self.checkAt or 0) then
        self.checkAt = now + 5
        local start = engine:GetPlayerStart()
        local capabilities = self:CapabilityKey(RouteContext(start))
        -- Walking instead of hearthing can erase the time advantage while
        -- the item is still ready and the inn is still over 500 yards away.
        local origin = self.plan and self.plan.hearthOrigin
        if origin and start and self.model and self.model.index == 1 and not self.model.finished then
            local moved = engine.TravelGraph.DistanceProvider(origin, start)
            if moved and moved >= 100 then self:Invalidate() end
        end
        if self.capabilities and capabilities ~= self.capabilities then self:Invalidate() end
        self.capabilities = capabilities
    end
end

-- The destination remains the user's pin/quest. Only the display follows intermediate steps.
function routes:Target(point, fallback)
    if not self.ready or not gps:GetSetting("routesEnabled") or not Key(point) then
        if self.key then self:Stop() end
        return fallback
    end
    if self.key ~= Key(point) then self:Request(point) end
    local model = self.model
    if not model or model.replan then
        local target = Copy(fallback)
        target.status = self.reason or "Recalculating route..."
        return target
    end
    if model.finished then
        local target = Copy(fallback)
        target.status = "Arrived"
        return target
    end
    local step = model.step
    local target = { title = step.text or step.name or point.title, routeTitle = point.title,
        questID = fallback.questID, pinIcon = fallback.pinIcon, route = true }
    if model.kind == "walk" then
        target.distance, target.angle = engine.Navigation:Pointer()
    else
        -- Waiting at a dock/flight master is not an instruction to walk across the sea.
        local from = step.fromID and engine.World:GetNode(step.fromID)
        if from and model.phase ~= "flying" and model.phase ~= "underway" then
            target.bearing, target.distance = gps:VectorToPoint({ map = from.mapID, x = from.x, y = from.y })
        end
    end
    target.routeStep = "Step " .. model.index .. "/" .. model.total
    if model.phase == "flying" then target.status = "In flight"
    elseif model.phase == "underway" then target.status = "Aboard transport"
    elseif model.kind == "ability" then
        target.status = "Click to use"
        target.ability = step.source       -- the arrow becomes a button that uses it
    end
    if model.remaining then target.routeETA = "~" .. engine.Journey:FormatTime(model.remaining) end
    return target
end

function routes:Description()
    if not self.point then return "Select a saved pin, quest, or a place below to plan a route." end
    local lines = { self.point.title or "Destination", "" }
    if self.plan then
        lines[#lines + 1] = "Estimated travel time: " .. engine.Journey:FormatTime(self.plan.cost)
        if (self.plan.fare or 0) > 0 then lines[#lines + 1] = "Flight fares: " .. engine.Journey:FormatMoney(self.plan.fare) end
        lines[#lines + 1] = ""
        for i, step in ipairs(self.plan.steps) do
            local current = self.model and not self.model.finished and i == self.model.index
            lines[#lines + 1] = (current and "> " or "") .. i .. ". " .. (step.text or step.name or step.method)
        end
        if self.model and self.model.finished then lines[#lines + 1] = "\nArrived" end
    else
        lines[#lines + 1] = self.reason or "Planning route..."
        if self.lastError then lines[#lines + 1] = "\nDetails: " .. self.lastError end
    end
    lines[#lines + 1] = "\nTravel times are estimates. Follow the directions and use spells, items and transport yourself."
    return table.concat(lines, "\n")
end

function routes:FindPlaces(query)
    query = (query or ""):lower():match("^%s*(.-)%s*$")
    local faction = UnitFactionGroup("player")
    local key = tostring(faction) .. ":" .. query
    if self.searchKey == key then return self.searchValues end
    local matches, values = {}, {}
    if #query >= 2 then
        engine.World:ForEachNode(function(node)
            local name = engine:GetNodeName(node.id)
            if name and engine:HasNodeName(node.id) and name:lower():find(query, 1, true)
                and node.mapID and node.x and node.y and (not node.faction or node.faction == faction) then
                local map = C_Map.GetMapInfo(node.mapID)
                matches[#matches + 1] = { id = node.id, label = name .. (map and " — " .. map.name or "") }
            end
        end)
        table.sort(matches, function(a, b) if a.label == b.label then return a.id < b.id end; return a.label < b.label end)
        for i = 1, math.min(40, #matches) do values[matches[i].id] = matches[i].label end
    end
    self.searchKey, self.searchValues, self.matchCount = key, values, #matches
    return values
end

function routes:TrackPlace(id)
    local node = engine.World:GetNode(id)
    if node then host:AddWaypoint(node.mapID, node.x, node.y, engine:GetNodeName(id)) end
end

function host:InitializeRoutes()
    engine.World:Build()
    engine.FlightKnowledge:Load()
    routes.ready = true
    local frame = CreateFrame("Frame")
    routes.events = frame
    for _, event in ipairs({ "TAXIMAP_OPENED", "HEARTHSTONE_BOUND", "SPELLS_CHANGED",
        "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do frame:RegisterEvent(event) end
    frame:SetScript("OnEvent", function(_, event)
        if event == "TAXIMAP_OPENED" then engine.FlightKnowledge:OnTaxiMapOpened()
        elseif event == "SPELLS_CHANGED" then engine.FlightKnowledge:OnSpellsChanged()
        elseif event == "HEARTHSTONE_BOUND" then
            local map = C_Map.GetBestMapForUnit("player")
            local pos = map and C_Map.GetPlayerMapPosition(map, "player")
            if pos then local x, y = pos:GetXY(); engine:SaveBind(map, x, y, GetBindLocation()) end
        end
        routes:Invalidate()
    end)
    local elapsed = 0
    frame:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        -- Resume one planning slice per rendered frame. The quarter-second
        -- interval is for live navigation samples, not coroutine scheduling.
        if not routes.worker and elapsed < .25 then return end
        elapsed = 0
        local ok, error = pcall(routes.Update, routes)
        if not ok then routes:Fail("Direct guidance: route tracking unavailable. Use /gps route for details.", tostring(error)) end
    end)
    -- Observe the user's ticket choice; never select flights or perform gameplay actions.
    if type(TakeTaxiNode) == "function" then
        hooksecurefunc("TakeTaxiNode", function(slot)
            local stops = engine.FlightKnowledge:StopsForSlot(slot)
            if stops then engine.Navigation:OnTakeTaxi(stops, GetTime()) end
        end)
    end
end

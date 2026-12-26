-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazGPS User Manual
--
-- Travel routes only load on Forever (Routes/Bootstrap.lua), so a few
-- rows and one page only appear where they apply. **words** show in gold, and
-- {setting:key} is a setting's name, read from the settings so it
-- always matches.
---------------------------------------------------------------------------

local forever = BazGPS.Routes ~= nil

-- Keeps the entries that apply to this client; false ones are dropped.
local function Only(...)
    local out = {}
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if value then out[#out + 1] = value end
    end
    return out
end

local guide = {
    title = "BazGPS",
    intro = "A waypoint arrow, a compass line across your screen, and a better world map. "
        .. "BazGPS works on its own, with nothing else to install.",
    pages = {
        {
            title = "Getting started",
            blocks = {
                { type = "list", items = Only(
                    "**Shift + right-click** the world map. Name the pin, pick an icon and click **Save & track**.",
                    "Follow the arrow. **Right-click** it when you want to stop.",
                    "Want a compass line too? Type **/gps compass**, or turn on {setting:compass} on the Compass page.",
                    "Open the settings with **/gps** or the BazGPS button on the minimap.",
                    forever and ("On Forever, turn on {setting:routesEnabled} on the Routes page and BazGPS plans the whole trip: roads, flights, boats, portals and hearthstones.")
                ) },
                { type = "note", style = "tip", text = "Found a **/way** line on a website? Paste it into chat. It works even without TomTom installed." },
                { type = "h3", text = "The settings pages" },
                { type = "table", columns = { "Page", "What's on it" }, rows = Only(
                    { "General", "Map pins, the text font, the minimap and the settings launcher." },
                    { "Arrow", "Show or hide the arrow, its size, and the text under it." },
                    { "Compass", "The compass line, its text, and what it tracks." },
                    { "Map", "Smooth terrain zoom and fog of war for the world map." },
                    forever and { "Routes", "Travel planning, map trails and place search." },
                    { "Integrations", "Using TomTom's or Zygor's destination with the BazGPS displays." }
                ) },
            },
        },

        {
            title = "Map pins",
            blocks = {
                { type = "paragraph", text = "Pins are the places you save on the world map. Each character keeps their own." },
                { type = "table", columns = { "Do this", "What happens" }, rows = {
                    { "Shift + right-click empty map", "Opens the pin editor for a new pin." },
                    { "Left-click a pin", "Starts guidance to it." },
                    { "Right-click a pin", "A menu with **Track**, **Stop tracking**, **Edit pin...** and **Remove pin**." },
                    { "Shift + right-click a pin", "Removes it at once, with no menu." },
                    { "Right-click empty map", "Zooms out, as usual." },
                } },
                { type = "h3", text = "The pin editor" },
                { type = "list", items = {
                    "Type a name. It shows on the map tooltip, the arrow and the compass.",
                    "Pick an icon: the waypoint pin, or one of the eight raid markers from Star to Skull.",
                    "**Save & track** saves the pin and starts guidance. **Save pin** saves it and keeps your current destination.",
                    "Editing a pin gives you **Save changes** and **Remove pin** instead.",
                } },
                { type = "paragraph", text = "Pins show on their own zone and on the bigger maps above it. **Stop tracking** keeps the pin; only removing it deletes it." },
                { type = "note", style = "info", text = "Turning off {setting:mapPins} on the General page hides your pins. They are still saved and come back when you turn it on again." },
            },
        },

        {
            title = "The arrow",
            blocks = {
                { type = "paragraph", text = "The arrow turns to point at your destination. The text under it says where you are going and how far it is." },
                { type = "list", items = {
                    "**Hold Shift and drag** the arrow to move it.",
                    "**Right-click** it to stop guidance. Your saved pin stays.",
                    "{setting:preview} (or **/gps preview**) shows a sample arrow, so you can place it with nothing tracked.",
                } },
                { type = "h3", text = "Settings" },
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:showArrow}", "Turn it off to use the compass on its own." },
                    { "{setting:size}", "How big the arrow is." },
                    { "{setting:preview}", "Shows the sample arrow with your text choices." },
                } },
                { type = "h3", text = "Arrow text" },
                { type = "paragraph", text = "Pick the lines that appear under the arrow." },
                { type = "table", columns = { "Setting", "Starts" }, rows = Only(
                    { "{setting:arrowTextTitle}", "On" },
                    { "{setting:arrowTextDistance}", "On" },
                    { "{setting:arrowTextStatus}", "On" },
                    forever and { "{setting:arrowTextStep}", "Off" },
                    { "{setting:arrowTextETA}", "Off" },
                    forever and { "{setting:arrowTextDestination}", "Off" },
                    { "{setting:arrowTextGuide}", "Off" }
                ) },
                { type = "note", style = "tip", text = "Turn every text line off for a clean, icon-only arrow." },
            },
        },

        {
            title = "The compass",
            blocks = {
                { type = "paragraph", text = "A thin line across your screen with headings that turn as you do. Your destination sits on it as a marker, along with quests and places nearby." },
                { type = "paragraph", text = "It starts off. Turn on {setting:compass} on the Compass page, or type **/gps compass**. Use it with the arrow, or turn off {setting:showArrow} for the compass alone." },
                { type = "h3", text = "Moving and sizing" },
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:compassLocked}", "Unlock it to drag the compass with the left mouse button. Locked, the line lets clicks through, but its markers still respond." },
                    { "{setting:compassCentered}", "Keeps it in the middle of the screen. While unlocked, dragging only moves it up and down." },
                    { "{setting:compassScale}", "Resizes the whole compass, text included, from 50% to 200%." },
                    { "{setting:compassWidth}", "How long the line is." },
                    { "{setting:compassThickness}", "How thick the line and its ticks are." },
                    { "{setting:resetCompass}", "Puts it back at the top of the screen." },
                } },
                { type = "h3", text = "Reading the markers" },
                { type = "list", items = {
                    "Your destination shows as the game's waypoint pin.",
                    "Quests use the game's quest icons, with a question mark when they're ready to turn in.",
                    "Something behind you waits at the nearest end of the line.",
                    "A marker with a number is a group of destinations in the same direction.",
                } },
                { type = "h3", text = "Hover and click" },
                { type = "list", items = {
                    "**Hover** a marker for a moment to see what it is and how far away.",
                    "**Click** a marker to go there. A quest becomes your tracked quest; a place becomes a saved pin.",
                    "**Click** a numbered group to pick from everything in it.",
                } },
                { type = "h3", text = "Compass text" },
                { type = "paragraph", text = "Pick the lines that appear under the compass." },
                { type = "table", columns = { "Setting", "Starts" }, rows = Only(
                    { "{setting:compassTextTitle}", "On" },
                    { "{setting:compassTextDistance}", "On" },
                    { "{setting:compassTextBehind}", "On" },
                    { "{setting:compassTextStatus}", "On" },
                    forever and { "{setting:compassTextStep}", "Off" },
                    forever and { "{setting:compassTextETA}", "Off" }
                ) },
            },
        },

        {
            title = "What the compass tracks",
            blocks = {
                { type = "paragraph", text = "Hover the compass and a tracking button appears at its left end. Click it to choose what shows. The same choices are on the Compass settings page." },
                { type = "table", columns = { "Choice", "Shows", "Starts" }, rows = {
                    { "**Quests**", "Quests from your log with a known location: all, watched, or ready for turn-in.", "All" },
                    { "**Flight paths**", "Flight masters for your faction: all, or only ones you haven't learned.", "Off" },
                    { "**Town services**", "Trainers, mailboxes, inns, banks and more. See below.", "Off" },
                    { "{setting:compassDungeons}", "Dungeon and raid entrances nearby.", "Off" },
                    { "{setting:compassSavedPins}", "Your other saved pins.", "Off" },
                    { "{setting:compassGraveyards}", "Graveyards and spirit healers while you're dead.", "On" },
                    { "{setting:compassParty}", "Your group. See the next page.", "On" },
                    { "{setting:compassOffscreenMarkers}", "Gathers things outside the compass view at its two ends.", "Off" },
                    { "**Tracking range**", "How far out to look, from 100 to 10,000 yards.", "2,000 yd" },
                } },
                { type = "paragraph", text = "On the settings page, quests are {setting:compassShowQuests} with {setting:compassQuestFilter}, flights are {setting:compassFlights} with {setting:compassFlightFilter}, and the range is {setting:compassPlaceRange}." },
                { type = "h3", text = "Town services" },
                { type = "paragraph", text = "Each service has its own switch:" },
                { type = "list", items = {
                    "{setting:compassService_profession}, with {setting:compassMyProfessionsOnly} (on at first, and it counts secondary professions).",
                    "{setting:compassService_class}, with {setting:compassMyClassOnly} (on at first).",
                    "{setting:compassService_mailbox}, {setting:compassService_repair}, {setting:compassService_bank}, {setting:compassService_auction}, {setting:compassService_inn} and {setting:compassService_stable}.",
                    "{setting:compassService_reagent}, {setting:compassService_battlemaster}, {setting:compassService_trainer} and {setting:compassService_vendor}.",
                    "{setting:compassServices} remembers places you ask city guards about, for this character.",
                } },
                { type = "note", style = "info", text = "Town services show what the game marks on its own map, so some vendors and trainers won't appear. Up to 64 nearby places show at once. Your destination, your route and your group stay on the compass at any distance." },
            },
        },

        {
            title = "Your group",
            blocks = {
                { type = "paragraph", text = "With {setting:compassParty} on, everyone in your group shows on the compass, at any distance." },
                { type = "list", items = {
                    "Each member shows their face in a small round frame, tinted in their class color.",
                    "When they're too far away to see, their class icon shows instead.",
                    "The group leader wears a crown.",
                } },
                { type = "h3", text = "Hover a member" },
                { type = "paragraph", text = "Point at someone to see their name in their class color, their level and class, and their health. You also see whether they lead the group, how far away they are, and whether they're behind you." },
                { type = "paragraph", text = "Clicking a member saves a pin where they are standing right now. The pin stays put; it doesn't follow them." },
                { type = "note", style = "warning", text = "The game only shares group positions outdoors. Inside dungeons and raids your group won't show on the compass." },
            },
        },

        {
            title = "When you die",
            blocks = {
                { type = "paragraph", text = "When you die, a gravestone marks your corpse on the compass. After you release, BazGPS plans a walking route from the graveyard to your body. The arrow points directly to your corpse if routing is off or unavailable." },
                { type = "list", items = {
                    "Graveyards and spirit healers near you show on the compass too, with {setting:compassGraveyards} on.",
                    "Pick any other destination, such as a pin, a quest or a compass marker, and guidance goes there instead.",
                    "**Click the gravestone** to go back to your corpse.",
                    "Once you're alive again, your earlier destination comes back.",
                } },
                { type = "note", style = "tip", text = "Your saved pins and tracked quest are left alone the whole time, so nothing needs setting up again after you resurrect." },
            },
        },

        {
            title = "World map",
            blocks = {
                { type = "paragraph", text = "The Map page improves the game's own world map. Your quest log, map pins and the usual zone and continent controls all stay." },
                { type = "table", columns = { "Setting", "What it does", "Starts" }, rows = {
                    { "{setting:terrainMap}", "Scroll to zoom smoothly around the point under your cursor. Up close, the painted map blends into detailed terrain from the game's own files.", "On" },
                    { "{setting:removeFogOfWar}", "Shows the parts of the map you haven't explored yet. It doesn't count as exploring them.", "Off" },
                } },
                { type = "paragraph", text = "The two work separately. Close-up terrain always shows the whole landscape. The minimap on your screen is not changed." },
                { type = "note", style = "warning", text = "{setting:terrainMap} won't turn on while the OpenMap addon is enabled. Disable OpenMap in your addon list and reload first." },
                { type = "caption", text = "Some maps, like underground areas, keep their normal artwork. Changes made during combat wait until combat ends. Terrain zoom and dungeon entrances are adapted from OpenMap." },
            },
        },

        {
            title = "Waypoint commands",
            blocks = {
                { type = "paragraph", text = "BazGPS understands the **/way** commands that guide sites and other players share. You don't need TomTom installed." },
                { type = "code", text = "/way 42 65 Home\n/way Elwynn Forest 42.5, 65.1 Goldshire\n/way #37 42 65" },
                { type = "table", columns = { "Command", "What it does" }, rows = {
                    { "/way x y [name]", "Saves and tracks a spot in your current zone." },
                    { "/way <zone> x y [name]", "The same, in a named zone. A map number like #37 works too." },
                    { "/wayb [name]", "Saves where you're standing." },
                    { "/cway", "Tracks your closest saved pin." },
                    { "/way list", "Lists every saved pin. **/way local** lists just this zone's." },
                    { "/way arrow", "Says what you're heading to. Add **clear** to stop, or **remove** to stop and delete that pin." },
                    { "/way reset all", "Deletes every saved pin. **away**, a zone name, or **not** plus a zone name delete just those." },
                    { "/ttpaste", "Opens a box for pasting many commands at once." },
                } },
                { type = "paragraph", text = "**/tway**, **/tomtomway**, **/wayback**, **/closestway**, **/tomtompaste** and **/ttp** work too." },
                { type = "h3", text = "Pasting a list" },
                { type = "paragraph", text = "**/gps paste** or **/ttpaste** opens a box. Paste your lines, one per line, and click **Add waypoints**. It takes /way, /wayb, /cway and /gps way lines, and tells you about any line it skips." },
                { type = "note", style = "info", text = "With TomTom installed, the /way commands belong to TomTom. Use **/gps way** for BazGPS instead. Pasted lines still work either way." },
            },
        },

        {
            title = "Slash commands",
            blocks = {
                { type = "paragraph", text = "**/gps** and **/bazgps** are the same, and both take every command below." },
                { type = "table", columns = { "Command", "What it does" }, rows = Only(
                    { "/gps", "Opens the settings." },
                    { "/gps way [zone] x y [name]", "Saves and tracks a spot, like /way." },
                    { "/gps back [name]", "Saves where you're standing." },
                    { "/gps closest", "Tracks your closest saved pin." },
                    { "/gps list", "Lists your saved pins." },
                    { "/gps clear", "Stops guidance. Your pins stay saved." },
                    { "/gps paste", "Opens the box for pasting many /way lines." },
                    { "/gps arrow", "Shows or hides the arrow." },
                    { "/gps compass", "Shows or hides the compass." },
                    { "/gps preview", "Shows or hides the sample arrow." },
                    forever and { "/gps route", "Opens your current route as a list of steps." },
                    forever and { "/gps reroute", "Plans the route again from where you are." },
                    { "/gps status", "Says whether TomTom and Zygor are connected." },
                    { "/gps errors", "Shows error reports you can copy and send in." },
                    { "/gps help", "Lists the commands in chat." }
                ) },
            },
        },

        {
            title = "TomTom and Zygor",
            blocks = {
                { type = "paragraph", text = "BazGPS doesn't need either addon. If you use one, the Integrations page can hand its destination to the BazGPS arrow and compass." },
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:tomtom}", "Follows TomTom's destination and hides TomTom's own arrow." },
                    { "{setting:zygor}", "Follows Zygor's guide steps and hides Zygor's own arrow." },
                } },
                { type = "paragraph", text = "Both start off. Turning one off brings that addon's arrow back. **/gps status** tells you which are connected." },
                { type = "paragraph", text = "Saved pins and quests share one destination. Tracking a pin clears your tracked quest, and tracking a new quest takes over from the pin, which stays saved." },
                { type = "note", style = "tip", text = "If another addon draws its own arrow, turn that arrow off and reload. Otherwise you'll have two arrows pointing at once." },
            },
        },

        {
            title = "General settings",
            blocks = {
                { type = "table", columns = { "Setting", "What it does" }, rows = {
                    { "{setting:mapPins}", "Shows your pins on the world map and lets you add new ones." },
                    { "{setting:fontFace}", "The font for the arrow and compass text." },
                    { "{setting:fontSize}", "Text size for both. The compass scale is applied on top." },
                    { "{setting:fontOutline}", "An outline around the text, for busy backgrounds." },
                    { "{setting:hideMinimap}", "Hides the minimap and its buttons. Off at first; turn it off again to bring them back." },
                    { "{setting:launcherMode}", "Where BazGPS opens from: **Minimap button**, **Addon compartment menu**, or **Off**." },
                } },
                { type = "h3", text = "The minimap button" },
                { type = "list", items = {
                    "**Click** it to open the settings.",
                    "**Drag** it around the edge of the minimap. It remembers where you put it.",
                    "Choose **Addon compartment menu** to move it into the game's addon menu by the minimap. If your game has no such menu, the button stays.",
                    "Choose **Off** to hide it. **/gps** always opens the settings.",
                } },
                { type = "note", style = "tip", text = "Pair {setting:hideMinimap} with the compass for a clean, compass-only screen. Changes made during combat apply when it ends." },
            },
        },
    },
}

if forever then
    table.insert(guide.pages, 8, {
        title = "Routes (Forever)",
        blocks = {
            { type = "paragraph", text = "On Forever, BazGPS can plan the whole trip to a pin, a quest or a named place. It uses roads, your known flight paths, boats, zeppelins, trams, portals, teleports and hearthstones." },
            { type = "paragraph", text = "Turn on {setting:routesEnabled} on the Routes page, then pick a destination as usual. The arrow and compass point along the next step, or say which flight, boat or spell to take. Your pin stays the final destination." },
            { type = "h3", text = "Directions on the world map" },
            { type = "list", items = {
                "A Directions panel runs down the left side of the map, with the destination, the travel time and numbered steps.",
                "The step you're on is highlighted and moves along as you travel.",
                "**Click a step** to see its map. Your destination doesn't change.",
                "**Recalculate** plans again; **Stop** ends guidance.",
                "Click the map-picture tab to slide the panel open or closed. On a small map, the tab opens the route in its own window.",
            } },
            { type = "h3", text = "Trails on the maps" },
            { type = "table", columns = { "Color", "Means" }, rows = {
                { "Teal", "Walking." },
                { "Gold", "A flight path." },
                { "Blue", "A boat, zeppelin or tram." },
                { "Violet markers", "Where to use a portal or spell, and where you arrive." },
            } },
            { type = "paragraph", text = "The leg you're on moves, and finished sections fade. Hover a stop for directions. Nearby trails follow minimap zoom and rotation. Gold lines follow sampled flight paths where available. Missing flight sections and boat connections use straight lines." },
            { type = "h3", text = "Route settings" },
            { type = "table", columns = { "Setting", "What it does" }, rows = {
                { "{setting:routesEnabled}", "Turns route planning on. Off gives you a direct arrow." },
                { "{setting:routesFlights}", "Uses flights this character has learned." },
                { "{setting:routesTransport}", "Uses public transport." },
                { "{setting:routesPortals}", "Uses portals out in the world." },
                { "{setting:routesSpells}", "Uses teleports you know and can cast right now, reagents included." },
                { "{setting:routesHearth}", "Uses your bound inn when the cooldown is ready." },
                { "{setting:routesRoads}", "From **Mostly across country** to **Stay near roads**." },
                { "{setting:routesLoadingTime}", "Added for each loading screen when comparing ways to travel." },
                { "{setting:routesMap}", "Draws the trails and stops on the world map." },
                { "{setting:routesMinimap}", "Draws nearby trails and stops on the minimap." },
                { "{setting:routesMapAnimate}", "Moves the current leg on both maps." },
                { "{setting:routesDirections}", "Opens the Directions panel on the world map." },
            } },
            { type = "h3", text = "Going somewhere by name" },
            { type = "list", items = {
                "Type at least two letters of a town, inn or other place into {setting:routeSearch}.",
                "Choose one from {setting:routeDestination}.",
                "Click {setting:routeGo}.",
            } },
            { type = "paragraph", text = "{setting:routeSteps} (or **/gps route**) opens the steps in a window. {setting:routeRecalculate} (or **/gps reroute**) plans again from where you are." },
            { type = "note", style = "info", text = "Visit flight masters so BazGPS learns which flights this character has. Bind at an inn so it knows exactly where your hearthstone goes." },
            { type = "note", style = "warning", text = "You do the traveling: moving, casting and picking flights. Times are estimates, and not every travel toy or item is covered. Where no route can be found, BazGPS points straight at the destination." },
            { type = "caption", text = "Routes are built on Mapzeroth's travel engine and Forever data. Mapzeroth doesn't need to be installed." },
        },
    })
end

BazGPS:RegisterUserGuide("BazGPS", guide)

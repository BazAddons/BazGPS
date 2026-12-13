-- SPDX-License-Identifier: GPL-2.0-or-later
local guide = {
    title = "BazGPS",
    intro = "Waypoint navigation with an arrow, a thin compass line, or both. BazGPS works on its own, with nothing else to install.",
    pages = {
        { title = "Getting started", blocks = {
            { type = "list", items = {
                "Shift + right-click the world map to name a pin and choose its icon. Save & track starts guidance. Save pin keeps your current destination.",
                "Open /gps settings. The Arrow and Compass tabs control each display independently.",
                "Right-click the arrow to stop guidance. Hold Shift to drag it. To move the compass, turn off Lock compass and drag it with the left mouse button.",
                BazGPS.Routes and "On Forever, enable Plan travel routes in Routes to follow roads and transport connections. Turn it off for direct guidance." or "BazGPS points directly toward your destination on Retail.",
                BazGPS.Routes and "Routes draws teal walking trails, gold flight connections, blue transport links and violet portal markers on the world map. The active leg animates and completed sections fade. Hover stops for directions; use Show route on the world map and Animate the active route in Routes to adjust the overlay." or "Saved destinations appear on the world map when Map pins is enabled.",
            } },
        } },
        { title = "Arrow", blocks = {
            { type = "paragraph", text = "Open Arrow text in the Arrow tab to choose the instruction, distance, travel status, ETA and guide name. On Forever you can also show route progress and the final destination. Turn off every field for an icon-only arrow. Use the preview to see your choices and hold Shift to drag the arrow." },
        } },
        { title = "Compass line", blocks = {
            { type = "paragraph", text = "Keep horizontally centered anchors the compass to the center of the screen even when the window changes. When unlocked, dragging then moves it only up and down. Line thickness adjusts the rule and ticks, which start at 2." },
            { type = "paragraph", text = "Enable the line in the Compass tab. Scale resizes the whole display, including text, from 50% to 200%; Line width adjusts its length. Turn off Lock compass to drag it with the left mouse button. When locked, the line between markers is click-through; destination markers remain clickable. Scale, lock and position are saved. Reset compass position returns it to the top of the screen." },
            { type = "paragraph", text = "Cardinal headings move with your facing. Saved destinations use Blizzard's waypoint pin. Quests use the game's tracker icons, including a question mark when ready to turn in. Compass text controls which details appear beneath the line. Destinations behind you stay at an edge and can show a behind label." },
            { type = "note", text = "The compass starts off. You can enable both displays, or use the compass alone by turning off Show navigation arrow in the Arrow tab." },
            { type = "paragraph", text = "Hover over the compass to reveal the magnifying glass on the left. Click it to choose what appears. Turn on Show off-screen markers to group destinations beyond the visible headings at the ends of the line. Quests can show all located quests, watched quests, or turn-ins. Click a marker to navigate there, or a numbered group to choose a destination." },
            { type = "paragraph", text = "Tracking range limits nearby quests and places to 2,000 yards by default. Choose a preset in the tracking menu or use the slider in Compass settings. Your active route and corpse guidance stay visible beyond this range. Up to 64 nearby places appear at once." },
            { type = "paragraph", text = "Hover briefly over a compass marker to show a compact preview below the compass, clear of its icons and route text. Groups preview up to three destinations; click the icon for the full list. The preview hides during dragging or destination selection." },
            { type = "paragraph", text = "Under Town services, trainer tracking defaults to your class and learned professions, including secondary professions. Turn off Only my class or Only my professions to see other trainers nearby. You can also track mailboxes, repair vendors, inns, banks and other services. Guard directions remembers places you ask guards about on this character." },
            { type = "paragraph", text = "While dead or a ghost, the arrow and the compass point to your corpse. Choose another destination - a waypoint, a quest or a compass marker - and they point there instead; click the gravestone on the compass to go back to your corpse. Your selected destination returns after resurrection. These compass markers do not change your saved waypoints, arrow target, or Blizzard's selected quest." },
        } },
        { title = "Text and minimap", blocks = {
            { type = "paragraph", text = "Settings launcher in General chooses Minimap button, Addon compartment menu, or Off. This works the same as BazBars, with a separate saved choice for each addon. The menu option falls back to the minimap button if the client has no compartment menu. Use /gps to open settings with the launcher off or minimap cluster hidden." },
            { type = "paragraph", text = "General contains Font, Text size and Text outline for both displays. Text size is applied before compass scaling. The font picker offers the bundled DorisPP and readable game fonts; the shared font code falls back for characters a face cannot draw." },
            { type = "paragraph", text = "Hide minimap cluster is off by default. Enable it if you prefer a compass-only layout. Turning it off restores the cluster when BazGPS hid it. Changes requested in combat apply when combat ends." },
        } },
        { title = "Map pins", blocks = {
            { type = "list", items = {
                "Shift + right-click empty map space to place another pin. Choose the waypoint icon or one of eight raid markers.",
                "Left-click a saved pin to track that destination.",
                "Right-click a pin and choose Edit pin to change its name or icon.",
                "Shift + right-click a pin: remove it immediately.",
                "Normal right-click on empty map space still zooms out. Turning map pins off in General keeps your saved destinations.",
            } },
            { type = "paragraph", text = "Names appear in the map tooltip and navigation displays. Waypoints are saved separately for each character. Stop tracking keeps the saved pin; Remove pin deletes it." },
        } },
        { title = "World map", blocks = {
            { type = "paragraph", text = "Map > Smooth terrain map uses Blizzard's normal world-map window. Scroll to zoom smoothly around the point under your cursor. At close zoom, the map artwork blends into stitched terrain tiles from the game's own files. The HUD minimap is separate and unchanged." },
            { type = "paragraph", text = "Blizzard's quest log and map pins remain available, including BazGPS Shift + right-click waypoints. The standard map controls select zones and continents. Smooth terrain map starts on for new settings; your existing saved choice is preserved. Turn it off to restore normal map zoom. Disable OpenMap and reload to use this standalone feature." },
            { type = "paragraph", text = "Remove fog of war reveals unexplored areas on supported map artwork and starts off. It works independently of smooth zoom. Turning it off restores normal exploration artwork. This changes the display only, without granting exploration progress. Close-up terrain always shows the full landscape." },
            { type = "note", text = "Unsupported maps and underground interiors keep their normal artwork. Changes to native zoom wait until combat ends. Terrain tile indexes and cursor-anchored zoom are adapted from OpenMap; its MIT license is included in Map/LICENSE-OpenMap.txt." },
        } },
        { title = "Commands", blocks = {
            { type = "table", columns = { "Command", "Action" }, rows = {
                { "/gps", "Open settings. /bazgps also works." },
                { "/gps way 42 65 Home", "Save and track coordinates in the current zone." },
                { "/gps way Elwynn Forest 42 65 Home", "Save a destination in a named zone; #mapID also works." },
                { "/gps back Home", "Save your current position." },
                { "/gps closest", "Track the closest saved waypoint." },
                { "/gps list", "List saved waypoints." },
                { "/gps clear", "Stop navigation without deleting saved waypoints." },
                { "/gps paste", "Import several supported /way commands." },
                { "/gps arrow | /gps compass", "Toggle the arrow or compass independently." },
                { "/gps preview", "Toggle the arrow placement preview." },
                { "/gps status", "Show optional navigation-addon connections." },
            } },
            { type = "paragraph", text = "Conventional /way, /wayb, /cway and /ttpaste aliases are used only when unclaimed. With TomTom installed, use /gps way for BazGPS. Pasted /way lines work regardless of alias ownership." },
        } },
        { title = "Quests and integrations", blocks = {
            { type = "paragraph", text = "Tracking a saved waypoint clears the supertracked quest. Selecting a new supertracked quest switches guidance to that quest and keeps your pin saved. Right-clicking the arrow clears the active selection. Optional TomTom and Zygor integrations can also supply a destination." },
            { type = "note", text = "If another navigation addon draws its own arrow, turn that part of it off and reload to avoid duplicate arrows and competing waypoint commands." },
        } },
    },
}
if BazGPS.Routes then
    table.insert(guide.pages, 3, { title = "Routes (Forever)", blocks = {
        { type = "paragraph", text = "The Routes tab controls travel planning for saved pins and quests. The arrow and compass point along the next walking step or describe which flight, transport, portal or ability to use. Your selected pin remains the final destination." },
        { type = "paragraph", text = "The map's left-side Directions panel fits the itinerary, with a destination and ETA header, numbered steps and current-step highlighting. Long itineraries show a slim scrollbar. Click a step to view its map, or use Recalculate and Stop. Click the map-picture tab to slide the parchment drawer open or closed. On small maps the tab opens the separate itinerary window. Expand map directions in Routes saves the same preference." },
        { type = "paragraph", text = "Nearby route trails and stops also appear on the minimap, matching the world-map colors and following minimap zoom, rotation and shape. Show route on the minimap starts on and can be toggled independently in Routes. Animate the active route controls motion on both maps." },
        { type = "paragraph", text = "Find a place searches named locations. Select a match and click Track selected place to create a destination. Show current route or /gps route opens the itinerary. Recalculate route or /gps reroute plans again from your current position." },
        { type = "paragraph", text = "Visit flight masters to learn this character's available connections. Unknown flights are excluded. Bind at an inn to record its exact location. Known spells, available reagents, cooldowns, faction, riding speed and flight fares are considered." },
        { type = "paragraph", text = "Travel preferences control flights, boats/zeppelins/trams, portals, class teleports and hearthstones. Estimated loading time affects transport comparisons. Walking preference adjusts the directions along roads; transport comparisons use balanced walking estimates." },
        { type = "note", text = "You move, cast, use items and choose flights yourself. Routes use Mapzeroth's MIT-licensed engine and Forever data; Mapzeroth does not need to be installed. Travel times are estimates, data can be incomplete, and this version does not cover every travel toy or item. Unsupported locations use direct guidance. Retail has no Routes tab." },
    } })
end
BazGPS:RegisterUserGuide("BazGPS", guide)

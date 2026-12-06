# 012-preview

- Arrow and Compass each have text settings. Both show the instruction and distance by default, with travel status when applicable. Turn on ETA, route step count or the arrow's destination footer for more detail. Walking distance appears once.
- Added a minimap route trail with its own Routes toggle (on by default), shared travel colors, zoom/rotation/shape support and a clear area around the player arrow. The animation toggle controls both maps.
- Map directions use the game's portrait-free frame, spellbook parchment, centered step numbers and native buttons. Click the map tab to slide the drawer open or closed. Longer itineraries use the available map height before scrolling.
- Replaced compass hover tooltips with a delayed preview docked below the compass. Preview up to three destinations, then click a group for the full list; the preview stays clear of the icons and pointer.
- Added a collapsible directions panel on the map's left edge, with travel steps, per-leg estimates, current-step highlighting, automatic progress scrolling, map previews, recalculate and stop controls.
- Click compass markers to select destinations. Grouped markers open a scrollable picker; quests use explicit tracking and places reuse matching saved pins. Locked compass lines remain click-through between markers.
- Added Forever world-map routes: road-following walking trails, distinct flight/transport connections, portal departure/arrival markers and hover directions. The Directions drawer holds the destination and ETA.
- Animate the current leg and next-stop beacon, fade completed travel, and keep route strokes readable at any zoom. Map overlay and animation have separate Routes toggles.
- Keep terrain above explored and revealed map artwork when layer registration or layout changes, preventing opaque parchment patches at close zoom.
- Fixed fog-of-war removal querying uninitialized zoom levels when first opening or resizing the world map.
- Reduced the compass gravestone icon slightly to balance it with quest markers.
- Added a Forever-only Routes tab with named-place search, travel preferences, and the current itinerary.
- Adapted Mapzeroth's MIT routing engine and Forever data, with its license and attribution included. Mapzeroth does not need to be installed.
- Saved pins and quests can now guide the arrow and compass through roads, flight masters, public transports, portals, learned teleports and hearthstones.
- Check character capabilities, cooldowns, reagents, flight knowledge and fares; remember flights and hearth bindings per character.
- Recalculate after destination, capability and world changes; fall back to direct guidance when routing is unavailable. Travel times and terrain coverage remain estimates.
- Route directions are informational. Movement, casting, item use and choosing flights remain manual. A complete travel-toy/item catalog is not included yet.
- Retail continues to use direct guidance and has no Routes tab.

# 011

- First standalone release for Retail and Forever.

- Smooth terrain map now defaults to on; existing saved choices are preserved.
- Added Remove fog of war to Map settings, with separate Forever/Retail reveal indexes and immediate restoration when switched off.
- Added optional flight masters, dungeon entrances and town services to the compass, with a distance limit, native icons and hover details.
- Remember city-guard directions per character; service coverage includes game-provided markers, not a full vendor or trainer directory.
- Group nearby directions together across quests and places, keeping the selected arrow destination unchanged.

# 010-preview

- Fixed a login error where BazGPS tried to reset an uninitialized world map, even with terrain view off or OpenMap enabled.
- Wait for Blizzard's native zoom levels before enabling terrain view, and restore zoom only when BazGPS actually owns it.
- Added regression checks for early map creation, repeated addon-load events and enabling terrain view before the map is ready.

# 009-preview

- Added a Map settings tab with an opt-in Smooth terrain map toggle.
- Added cursor-anchored smooth zoom inside Blizzard's normal world-map window.
- Blend into stitched, native terrain tiles at close zoom; preserve Blizzard's quest log and pin providers.
- Embedded separate Forever and Retail tile indexes from OpenMap, with its MIT notice; no OpenMap runtime dependency.
- Restore normal map zoom when disabled or on unsupported interior maps, and defer native map changes during combat.

# 008-preview

- Added Keep horizontally centered; unlocked dragging moves vertically while it is enabled.
- Made compass lines thicker by default and added a Line thickness control.
- Show located quests from the entire quest log, including unwatched quests, with hover tooltips.
- Group overlapping quest directions with a count and a tooltip listing every destination.
- Prioritize the corpse on the compass while dead or a ghost, using Blizzard's minimap gravestone icon; restore the selected destination after resurrection.
- Added Settings launcher choices: Minimap button, Addon compartment menu, or Off, shared with BazBars.
- Preserve saved waypoints, display settings and existing hidden launcher preferences.

# 007-preview

- Added compass scale (50–200%) for the line, headings, marker and destination text.
- Added Lock compass: unlock for ordinary left-button dragging, lock for click-through behavior.
- Saved scale and lock state; preserved position across scaling and reloads.
- Added shared arrow/compass font, text size and outline controls in General.
- Added an opt-in minimap-cluster hide toggle with restoration and combat deferral.
- Used Blizzard's waypoint and quest markers on the compass, including quest turn-in icons.
- Added Blizzard's slider arrows to the ends of the compass line.

# 006-preview

- Reused BazBars' settings framework through the embedded BazSettings library.
- Added matching General, Arrow, Compass and Integrations tabs, plus a User Manual subcategory.
- Kept saved settings and waypoints intact; both addons still work independently.

# 005-preview

- Added an optional thin compass line with heading ticks, cardinal labels and an active-destination marker.
- Added independent compass/arrow toggles, compass width, Shift-drag placement and position reset.
- Added a scrollable settings panel to keep all navigation options accessible.

# 004-preview

- Added right-click pin options: Track, Stop tracking, Rename and Remove.
- Added a name editor with Save/Cancel and Enter/Escape, keeping names in saved waypoints and the navigation display.
- Preserved Shift + right-click quick removal and normal right-click zoom on empty map space.

# 003-preview

- Fixed map-pin clicks on Forever by using the native frame hover method instead of the unavailable MouseIsOver global.

# 002-preview

- Added Shift + right-click world-map waypoints, saved per character.
- Added visible map pins, left-click retargeting and Shift + right-click removal.
- Projected saved pins onto compatible parent maps and added a map-pin settings toggle.
- Preserved ordinary map clicks and other addons' pin pools.

# 001-preview

- Extracted BazUI's APS navigation and original arrow art into standalone BazGPS.
- Added an independent database, native settings, waypoint paste window and /gps commands.
- Kept waypoint parsing, saved destinations, distance, ETA, preview and Shift-drag positioning.
- Kept optional TomTom and Zygor target integrations, off by default.
- Avoided replacing other addons' waypoint command handlers.

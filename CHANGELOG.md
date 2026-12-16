# 015

- On Retail, the settings window and the BazSkin trim are gray, to match Retail's own windows. Forever looks the same as before.
- Works with Retail 12.1.7.
- Now under the MIT License.

# 014

- Party and raid members on the compass show their face in a round frame like the minimap buttons, in gray tinted with their class color, or their class icon when they're too far away to see. Before, every member showed as the same blue dot.
- Pointing at a party member on the compass shows who they are: level and class, health, and whether they lead the group. It used to vanish while they were moving.
- Fixed an "Interface action failed because of an AddOn" message when compass markers appeared during combat.
- The user manual is rewritten to cover every setting, with the route pages shown only on Forever.
- Error reports are now shared with the other Baz addons: /gps errors still shows them, in a new report window.

# 013

- The compass has redrawn tracking, trainer and gravestone icons. Pet and demon trainers use the hunter and warlock icons, and stacked markers no longer flicker.
- While you are dead the compass shows graveyards, the arrow and compass point at your corpse until you choose another destination, and clicking the gravestone goes back to it.
- Party and raid members show on the compass in class colors.
- The minimap button can now be dragged around the minimap or moved into the addon compartment, and keeps its position.
- Pasted TomTom commands such as `/way` from WoWHead still work without TomTom installed.
- Tidier wording throughout settings and messages.

# 012

- On Forever, plan routes to quests, saved pins and named places using roads, known flight paths, transports, portals and hearthstones. The arrow and compass guide you through each leg. Retail continues to use direct waypoint guidance.
- Open the Directions tab on the world map for a step-by-step itinerary, travel time and flight costs when known. Follow the trail on the world map or minimap, with separate settings for each.
- Save multiple map pins with names and icons. Shift-right-click the map to place one. Tracking a pin clears quest supertracking, selecting a quest takes over guidance, and right-clicking the arrow clears your waypoint target.
- Choose which quests and nearby services appear on the compass. Trainer filters default to your class and learned professions. Off-screen marker stacks are hidden by default, and the tracking menu button appears on hover.
- Hover over grouped destinations for a compact tooltip, or click to choose one. Class trainers use class icons, compass markers move smoothly, and tracked custom pins glow.
- Customize the arrow and compass text separately, including distance, time estimates and step count.
- Fixed the Directions drawer disappearing on repeated map opens and terrain showing through parchment when fully zoomed out in smaller zones.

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

- First release: waypoint navigation with the original arrow art.
- Added an independent database, native settings, waypoint paste window and /gps commands.
- Kept waypoint parsing, saved destinations, distance, ETA, preview and Shift-drag positioning.
- Kept optional TomTom and Zygor target integrations, off by default.
- Avoided replacing other addons' waypoint command handlers.

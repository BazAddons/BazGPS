# BazGPS

[![Forever 1.60.1](https://img.shields.io/badge/Forever-1.60.1-c69b3a)](https://www.curseforge.com/wow/addons/bazgps) [![Retail 12.1.7](https://img.shields.io/badge/Retail-12.1.7-0074e0)](https://www.curseforge.com/wow/addons/bazgps) [![Latest Release](https://img.shields.io/github/release-date/BazAddons/BazGPS?label=Latest%20Release&color=2ea44f)](https://github.com/BazAddons/BazGPS/releases/latest) [![website bazaddons.com](https://img.shields.io/badge/website-bazaddons.com-e8590c)](https://bazaddons.com)

A self-contained waypoint arrow, compass, and smooth terrain map for World of Warcraft.
Supports Retail and Forever, with nothing else to install. TomTom is not required.
Waypoint storage and the 108-direction arrow renderer are owned by this addon.
Forever also has travel routing using an embedded adaptation of Mapzeroth's
MIT-licensed engine and data. Retail uses direct guidance and has no Routes tab.

## Screenshots

Gameplay on Forever. These images are crops of actual gameplay screenshots.

![Compass navigation](Media/bazgps-compass.png)

![Waypoint arrow and distance](Media/bazgps-arrow.png)

[Smooth terrain world map](Media/bazgps-terrain-map.png) ·
[Terrain map beside Blizzard's quest log](Media/bazgps-map-and-quest-log.png)

## Using BazGPS

- `/gps` or `/bazgps`: settings (also available in Blizzard's addon settings).
- `/gps way 42 65 Destination`: navigate in the current zone.
- `/gps way Elwynn Forest 42 65 Destination`: navigate in a named zone.
- `/gps way #37 42 65 Destination`: navigate by map ID.
- `/gps back Home`: save your current position.
- `/gps closest`, `/gps list`, `/gps clear`: manage navigation.
- `/gps paste`: paste several supported waypoint commands.
- `/gps preview`: preview the arrow; hold Shift to drag it.
- `/gps status`: check optional integration connections.

Conventional `/way`, `/wayb`, `/cway` and `/ttpaste` aliases are available when
unclaimed. When TomTom is installed, it keeps its aliases; use `/gps way` for
BazGPS. Pasted `/way` lines work in BazGPS regardless of alias ownership.

Choose the fields beneath the arrow under **Arrow → Arrow text**. It starts
with the instruction or destination and distance, and shows travel status when
applicable. You can add an ETA, the guide name and, on Forever, the route
step count or final destination. Manual waypoints take priority
over automatic quest tracking. Arrow size and position persist across reloads.
Waypoints are stored separately for each character in `BazGPSDB`.

Settings use the same embedded BazSettings renderer as BazBars, with General,
Arrow, Compass, Map and Integrations tabs, plus Routes on Forever. A User Manual appears beneath BazGPS in
Blizzard's addon settings. Both addons work independently and keep separate data.

**Forever routes.** Enable **Plan travel routes** under Routes, then
select a saved pin or quest as usual. Search for named places in the Routes tab
to create a destination. The arrow and compass show the next instruction while
the final destination stays saved. `/gps route` shows the itinerary and estimated
time; `/gps reroute` recalculates from your current position.

Click a compass marker to navigate to it. Numbered groups open a destination
picker, so you can select any quest or place in that direction. Quest clicks
select that quest for native supertracking. Repeated place clicks reuse the saved pin.
Markers stay clickable while the compass is locked; the line between them is
click-through. On Retail these clicks use direct guidance.

Hover briefly to show a compact preview below the compass's left edge, clear of
its markers and route text. Groups preview up to three destinations; click the
icon to choose from the full list. Moving across icons quickly keeps it hidden.

A collapsible **Directions** panel sits along the map's left edge on Forever.
It sizes itself to the itinerary, emphasizes the destination and ETA, and lists
numbered travel steps. The current step is highlighted and follows your progress.
Long itineraries get a slim scrollbar. Click a step to view its map without
changing your destination. **Recalculate** refreshes the route and **Stop** clears
guidance. Click the map-picture tab to slide the parchment drawer open or closed.
On a very small map the same tab opens the separate itinerary window.

The world map shows teal walking trails, gold flight connections, blue transport
links and violet portal departure/arrival markers. The current leg animates,
completed travel fades, and hover markers explain each stop. Directions shows the destination,
next instruction and estimated time. Line and marker
sizes remain readable through normal and smooth terrain zoom. **Show route on
the world map** and **Animate the active route** are separate Routes switches.
Flight and transport lines show connections, not their exact physical paths.

Nearby route trails and stops also appear on the minimap, using the same colors
and adapting to its zoom, rotation and shape. **Show route on the minimap** in
Routes starts on and works independently of the world-map toggle. **Animate the
active route** controls motion on both maps. The player arrow remains clear.

Choose whether to use known flights, boats/zeppelins/trams, world portals,
learned teleport spells, and hearthstones. Visit flight masters to teach BazGPS
your character's available flights. Bind at an inn to record the exact hearth
location. Spell and item ownership, cooldowns, reagents, faction restrictions,
and flight fares inform the plan. You perform all travel actions manually.
This first routing build does not include every travel toy or item. Terrain
coverage and travel times are estimates, not a guarantee of the fastest route.
Unsupported locations fall back to direct guidance. Turn off **Plan travel routes**
to keep direct guidance everywhere. Mapzeroth is not an installation dependency.

Routing attribution and upstream revision: [Routes/Vendor/README.md](Routes/Vendor/README.md).

Optional **compass line**: enable it under `/gps` > Compass, or use
`/gps compass`. This is a thin horizontal rule with heading ticks, cardinal
labels and Blizzard's waypoint or quest marker for the tracked destination, without a background
band. Choose the fields below the line under **Compass → Compass text**.
On Forever you can add the route step count and estimated time. Destinations
behind you sit at the nearest edge with an optional "behind" label. In the Compass
tab, turn off **Lock compass** to drag with the left mouse button, then lock
it to make it click-through. **Scale** resizes the whole display (50–200%),
including headings and destination text; **Line width** changes its length.
**Line thickness** adjusts the rule and ticks (default 2). **Keep horizontally
centered** anchors the compass to the screen center as the window changes;
when unlocked, dragging then adjusts only its height.
Scale changes keep its center in place. Scale, lock and position are saved;
the position can also be reset from this tab. The compass starts locked.
The line ends use the same arrows as Blizzard's sliders. Quest markers use
the game's tracker artwork, switching to a question mark when ready to turn in.
`/gps arrow` toggles the original arrow independently, so either display or
both can be used. The compass is off by default.

**Map > Smooth terrain map** adds cursor-anchored smooth zoom to Blizzard's
normal world-map window. At close zoom, the painted map blends into stitched
terrain tiles from the game's own texture files. Blizzard's quest log, player
marker and BazGPS pins remain on the same canvas. The HUD minimap is unchanged.
Disable the OpenMap addon and reload to use this option. It starts on for new
settings and preserves existing saved choices. Switching it off restores normal
map zoom. Maps with no supported outdoor
terrain, including underground interiors, keep their standard artwork.
Native map changes requested in combat apply afterward. The standard map
controls still select zones and continents. See Map/README.md for source credits.

**Map > Remove fog of war** reveals unexplored artwork on supported maps, using
the game's own textures. It starts off and works independently of smooth zoom.
Switching it off restores the normal artwork. It does not grant exploration
progress; close-up terrain always shows the full landscape.

**Compass places**: optional Flight masters, Dungeon entrances and Town services
filters show native icons, names and distances. Places range defaults to 2,000
yards; up to 64 nearby places are grouped with overlapping quest directions.
Town services includes game-provided service markers and directions you request
from city guards, remembered per character. It is not a complete vendor/trainer
directory. These filters start off and do not replace your arrow destination.
Forever entrance coordinates are adapted from OpenMap's MIT-licensed data.

**Show other quests** includes located quests from your whole quest log,
including unwatched quests. Hover a marker to see its quest name and distance.
Overlapping directions group under a count; the preview shows up to three
destinations and clicking opens the full list.
Quests without an available location or on another continent cannot be placed.
While dead or a ghost, the compass prioritizes your corpse using Blizzard's
minimap gravestone artwork, when a location is available. Resurrection restores
your selected destination. These compass markers do not change the arrow's
target, saved waypoints, or Blizzard's tracked quest.

General includes **Font**, **Text size** and **Text outline** for both displays,
using BazSettings' font selection and language fallback. Text size is applied
before compass scale. **Hide minimap cluster** is off by default; enable it
for a compass-only layout. Turn it off to restore a cluster hidden by BazGPS.
Visibility changes requested during combat wait until combat ends.
**Settings launcher** offers **Minimap button**, **Addon compartment menu**, or
**Off**, matching BazBars. Each addon has its own choice. The menu option falls
back to the minimap button on clients without the compartment. `/gps` remains
available with the launcher off or the minimap cluster hidden.

On the world map, **Shift + right-click** to name a pin and choose its icon.
**Save pin** keeps the current destination. **Save & track** switches guidance
to the new pin and clears the supertracked quest. Supertracking a new quest
switches guidance back to the quest. Right-click the arrow to stop guidance.
Left-click any saved pin to track it again, or right-click it to edit its name
and icon. Shift + right-click a saved pin to remove it. Pins follow map zoom and pan, appear
on their zone and compatible parent maps, and persist across reloads. Normal
right-click on empty map space still zooms out. Disable map pins in `/gps` settings if desired.

TomTom and Zygor integrations are off initially. Enable one in settings to use
its target in BazGPS and suppress its original arrow. Disabling the integration
restores its display. The provider remains responsible for any route guidance.

Install the ZIP into `Interface/AddOns` with `BazGPS/BazGPS.toc` directly inside.
If another navigation addon draws its own arrow and claims `/way`, turn that part off
and reload to avoid competing arrows and commands.
v011 has been tested in game on Forever. Automated behavior checks cover both clients;
Retail still needs in-game confirmation.

Development: edit the addon files directly in this repository. Install test dependencies with
`python -m pip install -r tests/requirements.txt`, then run `python tests/validate.py`.
See [RELEASING.md](RELEASING.md) for version tags and CurseForge publishing.
`extraction.json` preserves the original extraction provenance.

MIT License; see LICENSE.

Other addons can call `BazGPS:AddWaypoint(mapID, x, y, title)` after login;
coordinates use the normalized 0..1 range. `GetActiveWaypoint()`,
`ClearNavigation(remove)` and `TrackQuest(questID)` are also exposed on BazGPS.

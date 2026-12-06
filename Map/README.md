# BazGPS world-map terrain

The Map tab enables a BazGPS-owned terrain layer and cursor-anchored smooth zoom
inside Blizzard's `WorldMapFrame.ScrollContainer`. The HUD minimap is untouched.
Blizzard retains its map selection, quest log, exploration art and pin providers.
Map navigation between zones still uses the standard map controls.

Tile addressing (533 1/3 yards per tile, indexed by `column * 64 + row`) and the
logarithmic, cursor-anchored zoom approach are adapted from OpenMap v0.8.17,
`Map/Close.lua`, `Map/Stitch.lua` and `Map/WorldMap.lua`.

Copyright (c) 2026 OpenMap contributors. See [LICENSE-OpenMap.txt](LICENSE-OpenMap.txt)
for the MIT license retained with this feature.

Tile indexes:

- Forever: installed OpenMap v0.8.17, `Data/Forever/Minimap.lua`, generated from
  client 1.60.1.70245.
- Retail: [OpenMap's Retail index](https://github.com/openmap-world/openmap/blob/main/OpenMap/Data/Retail/Minimap.lua),
  retrieved December 6, 2026, generated from client 12.1.5.70448.

Only indexes are embedded. Textures are referenced from the game's own files;
Blizzard owns the game artwork. OpenMap's separately licensed icons, hand-painted
maps and other artwork are not bundled. OpenMap is not a runtime dependency.

Outdoor north-up maps with indexed terrain are supported. Dungeon interiors,
underground cities, maps without terrain indexes and invalid/restricted positions
retain the normal painted map. Changes to native map zoom wait until combat ends.
Smooth terrain map defaults to on for new settings; saved off choices are
preserved. It must be used with the OpenMap addon disabled.

Remove fog of war is an independent, default-off option. It adds only missing
exploration artwork beneath the native exploration pins and below terrain, using
the native layer's tile sizes and power-of-two texture padding. Blizzard retains
its explored-area state; unsupported artwork retains the normal map. Terrain
tiles are already fully revealed regardless of this toggle.

Reveal indexes are adapted from BazUI's `Modules/Map/Data/Forever/Reveal.lua`
(OpenMap, client 1.60.1.70245) and [OpenMap's Retail reveal index](https://github.com/openmap-world/openmap/blob/main/OpenMap/Data/Retail/Reveal.lua)
(client 12.1.5.70448, retrieved December 6, 2026). `Data/ForeverDungeons.lua` in
the addon root extracts entrance coordinates from [OpenMap's Forever places](https://github.com/openmap-world/openmap/blob/main/OpenMap/Data/Forever/Places.lua),
retrieved on the same date. These data retain OpenMap's MIT license.

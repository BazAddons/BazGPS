# Mapzeroth routing components

Source: https://github.com/tr0tsky0/Mapzeroth

Revision: `4fbc0e807ce73d623c5e761e28a36c20d426d5b9`

Copyright (c) 2026 tr0tsky. Distributed under the MIT License, reproduced in
[LICENSE](LICENSE). BazGPS's own files are also under the MIT License,
under Baz Studios LLC's copyright. The MIT copyright and permission notice remain with these components.

Included: the routing engine, Forever travel/geometry data, route projection,
English fallback strings, and tintable route textures in ../Media.
Excluded: Mapzeroth's interface, initialization, sharing and chat code,
Retail data, and external integrations. No Zygor files or data are included.
The BazGPS minimap adapter also follows the projection design in Mapzeroth's
MIT-licensed `UI/MinimapLines.lua`; its clipping and walking-progress helpers
remain in the included `MapRoute.lua`. It uses the live minimap radius when
available and never changes the user's zoom to probe indoor state.

Adaptations are made by `tools/vendor_routes.py`:

- Use BazGPS's private namespace; immediately skip on other clients.
- Store character routing knowledge in `BazGPSDB.routeData`.
- Set the ruleset after BazGPS's explicit Forever check.
- Allow walking-path expansion to yield between work units.
- Guard optional taxi-name APIs and adapt user-facing product names.

`UPSTREAM.json` records source and adapted file hashes. To refresh reproducibly,
review a new upstream revision, change the pinned revision in the import script,
then run it against that checkout and run `python tests/validate.py`.

MIT upstream behavioral tests are retained in `tests/routes_upstream`, with
storage references adapted for the BazGPS namespace. Additional tests exercise
BazGPS's controller, settings, client guard and destination selection.

Travel times, map geometry and transport coverage reflect upstream estimates
and measurements. This revision's Forever ability data does not provide a
complete travel-item or toy catalog.

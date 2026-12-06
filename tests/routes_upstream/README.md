# Upstream engine regression tests

Adapted from Mapzeroth revision `4fbc0e807ce73d623c5e761e28a36c20d426d5b9`.
Copyright (c) 2026 tr0tsky, MIT. See `../../Routes/Vendor/LICENSE`.

Test bodies are unchanged except for replacing the saved-variable name with
`BazGPSDB.routeData`. `stubs.lua` and `prelude.lua` are extracted from the same
revision's `tests/harness.py`. `../routes_engine.py` loads BazGPS's actual
adapted engine and data to run these tests.

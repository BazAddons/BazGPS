"""Import the MIT Mapzeroth engine at the reviewed revision; no upstream UI or globals.

Usage: python tools/vendor_routes.py PATH_TO_MAPZEROTH_CHECKOUT
"""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

REVISION = "4fbc0e807ce73d623c5e761e28a36c20d426d5b9"
ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path(sys.argv[1]).resolve()
assert subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=SOURCE, text=True).strip() == REVISION
DATA = "Containers Nodes_EasternKingdoms Nodes_Kalimdor Nodes_ZephrasIsle Edges Flights Borders Pois Blackrock Abilities RidingSkills Professions WeaponSkills ClassSpells Game PathFactors Roads Steep CityPaths NodeNames_enUS TownNames_enUS InstanceNames_enUS Geometry".split()
ENGINE = "World NodeNames Hearth FlightKnowledge PlayerAbilities Equipment MovementSpeed EdgeRequirements TravelGraph RoadNet Pathfinder Location Journey Navigation MapRoute".split()
FILES = ["Constants.lua", "Locales.lua", "Locales_UI.lua"] + [f"Data/Forever/{n}.lua" for n in DATA] + [f"{n}.lua" for n in ENGINE]
manifest = {"source": "https://github.com/tr0tsky0/Mapzeroth", "revision": REVISION, "license": "MIT", "files": {}}
header = "-- Adapted from Mapzeroth, Copyright (c) 2026 tr0tsky. MIT; see LICENSE.\n-- BazGPS: private namespace and saved-variable isolation; see UPSTREAM.json.\n"
for name in FILES:
    raw = (SOURCE / name).read_bytes()
    text = raw.decode("utf-8").replace("\r\n", "\n")
    assert "local addonName, addon = ..." in text, name
    text = text.replace("local addonName, addon = ...", "local addonName, private = ...\nlocal addon = private.BazGPSRoutes\nif not addon then return end", 1)
    text = text.replace("MapzerothRebuildDB", "BazGPSDB.routeData")
    if name == "Constants.lua":
        text = text.replace("addon.RULESET = addon:GetRuleset()", 'addon.RULESET = "forever" -- Bootstrap has already checked this client.')
    if name == "Journey.lua":
        # Spread road expansion over frames when the BazGPS controller is planning.
        text = text.replace("self:RetimeWalks(plan.steps)", "self:RetimeWalks(plan.steps, addon.PlanningYield)")
    if name == "NodeNames.lua":
        text = text.replace("if not mapID or queried[mapID] then return end", "if not mapID or queried[mapID] or not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return end")
    if name == "Locales_UI.lua":
        text = text.replace("Mapzeroth", "BazGPS")
    dest = ROOT / "Routes/Vendor" / name
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(header + text, encoding="utf-8", newline="\n")
    manifest["files"][name] = {"upstream_sha256": hashlib.sha256(raw).hexdigest(), "adapted_sha256": hashlib.sha256(dest.read_bytes()).hexdigest()}
manifest["media"] = {}
for stem in "LineDot LineDash LineSolid Step Ring Dest PortIn PortOut".split():
    for suffix in ("", "Edge"):
        name = f"{stem}{suffix}.tga"
        raw = (SOURCE / "Media" / name).read_bytes()
        dest = ROOT / "Routes/Media" / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(raw)
        manifest["media"][name] = {"source": f"Media/{name}", "sha256": hashlib.sha256(raw).hexdigest()}
(ROOT / "Routes/Vendor/LICENSE").write_bytes((SOURCE / "LICENSE").read_bytes())
(ROOT / "Routes/Vendor/UPSTREAM.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
toc = ROOT / "BazGPS.toc"
text = toc.read_text(encoding="utf-8")
block = "Routes/Bootstrap.lua\n" + "\n".join("Routes/Vendor/" + name for name in FILES) + "\nRoutes/Controller.lua\nRoutes/MapOverlay.lua\nRoutes/Settings.lua\n"
if "Routes/Bootstrap.lua" not in text:
    toc.write_text(text.replace("Options.lua\n", block + "Options.lua\n"), encoding="utf-8", newline="\n")
print(f"Vendored {len(FILES)} MIT files at {REVISION}")

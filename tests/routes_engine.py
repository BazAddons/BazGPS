"""Run upstream MIT behavioral tests against BazGPS's adapted routing engine."""
from pathlib import Path
import json
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "Routes/Vendor"
TESTS = ROOT / "tests/routes_upstream"
FILES = json.loads((VENDOR / "UPSTREAM.json").read_text(encoding="utf-8"))["files"]

def run():
    for test in sorted(TESTS.glob("test_*.lua")):
        rt = LuaRuntime(unpack_returned_tuples=True)
        rt.execute((TESTS / "stubs.lua").read_text(encoding="utf-8"))
        rt.execute('''
            addon = {}; private = {BazGPSRoutes=addon}; BazGPSDB = {}
            print = function() end
            function UnitName() return 'Player' end
            function GetRealmName() return 'Realm' end
            function GetTime() return 100 end
            addon.Options = { Get = function(_, key)
                return ({maxCooldown=8, loadingScreenTax=10, reagentSaving=120,
                    roadPreference=3, assumeFlightsFound=false})[key]
            end, Range = function() return 0, 8 end }
        ''')
        for name in FILES:
            rt.eval("function(path) return assert(loadfile(path)) end")((VENDOR / name).as_posix())("BazGPS", rt.globals().private)
        rt.execute((TESTS / "prelude.lua").read_text(encoding="utf-8"))
        rt.execute(test.read_text(encoding="utf-8"))
        print(f"PASS: adapted route engine {test.stem}")

if __name__ == "__main__":
    run()

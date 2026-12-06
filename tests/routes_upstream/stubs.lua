-- Mapzeroth tests, Copyright (c) 2026 tr0tsky, MIT. See Routes/Vendor/LICENSE.

function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "16001", "Sep 1 2026", 16001 end   -- Forever; --modern swaps it
function CreateFrame() return { RegisterEvent = function() end, RegisterUnitEvent = function() end, SetScript = function() end } end
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
SlashCmdList = {}
function hooksecurefunc() end
-- Tests override these to play different characters.
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Druid", "DRUID" end
function UnitRace() return "Human", "Human", 1 end
function UnitLevel() return 20 end
function IsPlayerSpell() return false end

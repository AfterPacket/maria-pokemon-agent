if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
use("red_kit"); use("items")
local function mu() for t = 1, 80 do if r8(0xD057) == 0 then return false end; if menuup() then return true end; wait(15); if t % 3 == 0 then press("B", 4, 10) end end; return false end
-- party menu cursor wraps, so move by the difference from wCurrentMenuItem (CC26)
local function cursorto(n) for k = 1, 8 do local d = (n - 1) - r8(0xCC26); if d == 0 then return true end; press(d > 0 and "Down" or "Up", 6, 20) end; return r8(0xCC26) == n - 1 end
-- switch the active battler to party slot n (1-6)
function switchto(n)
  if not mu() then return "no menu" end
  tomenu("P"); press("A", 6, 40); wait(70)
  cursorto(n)
  press("A", 6, 40); wait(30); press("A", 6, 40); wait(30)
  mu(); return "ok"
end
-- after a faint: pick slot n from the forced party menu
function sendout(n)
  wait(90); cursorto(n)
  press("A", 6, 40); wait(30); mu(); return "ok"
end

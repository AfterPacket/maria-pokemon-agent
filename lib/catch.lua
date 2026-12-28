if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- Catching, done properly: weaken (move WEAKEN slot) until foe HP <= 40%, put it to sleep (SLEEP slot) if the lead has a sleep move,
-- then throw. Clean inputs: every press waits for the FIGHT menu (menuup) first. No B spam.
use("red_kit")
local function ehp() return r8(0xCFE6) * 256 + r8(0xCFE7), r8(0xCFF4) * 256 + r8(0xCFF5) end
local function waitmenu() for t = 1, 60 do if r8(0xD057) == 0 then return false end; if menuup() then return true end; wait(15); if t % 3 == 0 then press("B", 4, 10) end end; return false end
local function ballslot() for i = 0, r8(0xD31D) - 1 do local id = r8(0xD31E + i * 2); if id >= 1 and id <= 4 then return i end end end
function throwball()
  local n0, slot = r8(0xD163), ballslot()
  if not slot then return "no balls" end
  if not waitmenu() then return "over" end
  press("Down", 4, 12); press("A", 6, 40)          -- ITEM (cursor starts on FIGHT)
  for i = 1, 8 do press("Up", 4, 8) end; for i = 1, slot do press("Down", 4, 8) end; press("A", 6, 60)
  for t = 1, 60 do
    if r8(0xD163) > n0 then for k = 1, 30 do if r8(0xD057) == 0 and r8(0xD163) > n0 then break end; press("B", 4, 40) end; return "caught" end
    if r8(0xD057) == 0 then return "over" end
    if menuup() then return "missed" end
    wait(15); if t % 3 == 0 then press("B", 4, 10) end
  end
  return "missed"
end
-- catchit(maxballs, weaken, sleep): weaken/sleep then throw. weaken/sleep are move slots of the lead (nil = skip).
function catchit(n, weaken, sleep)
  for k = 1, 8 do
    local h, m = ehp(); if r8(0xD057) == 0 then return "over" end
    if weaken and h * 10 > m * 4 and h > 8 then safeattack(weaken, 20)
    elseif sleep and (r8(0xCFE9) & 7) == 0 then safeattack(sleep, 20)
    else break end
  end
  for k = 1, (n or 4) do local r = throwball(); if r ~= "missed" then return r end end
  return "gave up"
end

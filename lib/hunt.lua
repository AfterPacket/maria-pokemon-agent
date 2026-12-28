if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- hunt(n, maxsteps): pace Up/Down in grass until a wild battle; catch new species (weaken WEAK, sleep SLP), else fight with FIGHT slot.
use("catch"); use("mystery")
function hunt(maxsteps)
  mystery()
  for i = 1, (maxsteps or 40) do
    if r8(0xD057) ~= 0 then break end
    walk((i % 2 == 0) and (HA or "Up") or (HB or "Down"), 1)
  end
  if r8(0xD057) == 0 then return "no encounter" end
  for t = 1, 40 do if menuup() then break end; wait(15) end
  local f = state():match("foe ([%w%.]+)") or "?"
  if r8(0xD057) == 1 and r8(0xD163) < 6 and not (OWNED and OWNED[f]) then
    local c = catchit(4, WEAK, SLP); return f .. " " .. c
  end
  for k = 1, 8 do local r = safeattack(FIGHT or 1, 20); if r == "over" or r == "no menu" then break end end
  return f .. " fought"
end

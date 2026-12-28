if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- useitem(id, partyslot): in battle, ITEM -> pick the bag item with this id -> use it on party slot. Clean menu inputs.
use("red_kit")
-- battle menu cursor: find the arrow tile (0xED) in the 2x2 menu and move to ITEM (bottom-left)
local function cursorat()
  local p = {{14, 9, "F"}, {14, 15, "P"}, {16, 9, "I"}, {16, 15, "R"}}
  for _, c in ipairs(p) do if r8(0xC3A0 + c[1] * 20 + c[2]) == 0xED then return c[3] end end
end
function tomenu(want)
  for k = 1, 4 do local c = cursorat(); if c == want then return true end
    if c == "F" or c == "P" then press("Down", 4, 10) else press("Up", 4, 10) end
    c = cursorat(); if c == want then return true end
    if (want == "F" or want == "I") then press("Left", 4, 10) else press("Right", 4, 10) end
  end
  return cursorat() == want
end
-- re-wrap whenever red_kit has been reloaded (it redefines safeattack)
if safeattack ~= SA_WRAP then SA_ORIG = safeattack
  SA_WRAP = function(s, t) if r8(0xD057) ~= 0 and menuup() then tomenu("F") end; return SA_ORIG(s, t) end
  safeattack = SA_WRAP end
function useitem(id, who)
  local slot; for i = 0, r8(0xD31D) - 1 do if r8(0xD31E + i * 2) == id then slot = i end end
  if not slot then return "none" end
  for t = 1, 80 do if r8(0xD057) == 0 then return "over" end; if menuup() then break end; wait(15); if t % 3 == 0 then press("B", 4, 10) end end
  if not tomenu("I") then return "cursor? " .. (cursorat() or "none") end
  press("A", 6, 40)
  wait(30); for k = 1, 24 do local d = slot - (r8(0xCC36) + r8(0xCC26)); if d == 0 then break end; press(d > 0 and "Down" or "Up", 6, 16) end; press("A", 6, 60)
  wait(50); for k = 1, 8 do local d = ((who or 1) - 1) - r8(0xCC26); if d == 0 then break end; press(d > 0 and "Down" or "Up", 6, 20) end; press("A", 6, 60)
  for t = 1, 60 do if menuup() or r8(0xD057) == 0 then return "used" end; wait(15); if t % 4 == 0 then press("B", 4, 10) end end
  return "used?"
end

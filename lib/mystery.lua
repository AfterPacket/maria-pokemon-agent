if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- MYSTERY GRASS (Red/Blue): reroll the current map's wild grass table to random real species. Levels kept.
local BAD = {}
for _, v in ipairs({0,31,32,50,52,56,61,62,63,67,68,69,79,80,81,86,87,94,95,115,121,122,127,134,135,137,140,146,156,159,160,161,162,172,174,175,181,182,183,184,
  131,21,73,74,75}) do BAD[v] = true end
MYSTERY = true
function mystery()
  if not MYSTERY then for i = 0, 9 do thaw("myst" .. i) end; return end
  if r8(0xD057) ~= 0 then return end
  for i = 0, 9 do local sp; repeat sp = math.random(1, 190) until not BAD[sp]; freeze("myst" .. i, 0xD889 + i * 2, 8, sp) end
end
math.randomseed(r8(0xFF04) * 256 + r8(0xDA41) + r8(0xDA42))

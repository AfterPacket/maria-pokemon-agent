if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- For doors that lead back outside. To send every door straight to an indoor map use rewire(map, warp) from god.lua.
-- tp(slot [, map]): call while INDOORS. Rewrites this building's exits so leaving puts you at warp `slot`
-- (0-based index into the outdoor map's warp list) of the last outdoor map, or of `map` if given (sets wLastMap).
-- Then leave through any exit. Example: Celadon mansion -> Celadon gym door (slot 6).
function tp(slot, map)
  if map then w8(0xD365, map) end
  for i = 0, r8(0xD3AE) - 1 do local b = 0xD3AF + i*4
    if r8(b+3) == 0xFF then w8(b+2, slot) end end
end

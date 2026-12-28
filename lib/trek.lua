if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- trek(tx, ty, slot, maxsec): pathfind toward (tx,ty) on the current map; fight wild/trainer battles with move `slot`.
-- Stops on arrival, map change, a low-HP lead (< 30%), or time limit. Returns a short log.
use("path"); use("red_kit"); use("items"); use("mystery")
function trek(tx, ty, slot, maxsec)
  local map0, log = r8(0xD35E), ""
  for i = 1, (maxsec or 4) do
    mystery()
    if r8(0xD057) ~= 0 then
      local f = state():match("foe ([%w%.]+)") or "?"; log = log .. " fight:" .. f
      if CATCH and r8(0xD057) == 1 and r8(0xD163) < 6 and r8(0xD31D) > 0 and not (SKIP and SKIP[f]) then
        use("catch"); local c = catchit(4, WEAK or 1, SLP); log = log .. "(" .. c .. ")"
        if c == "caught" then CAUGHT = f; return log end
      end
      for k = 1, 6 do local r = safeattack(slot or 1, 20); if r == "over" or r == "no menu" then break end end
      for k = 1, 4 do press("B", 6, 30) end
    end
    if r8(0xD35E) ~= map0 then return log .. " newmap" .. r8(0xD35E) end
    local r = path(tx, ty, false)
    if r == "arrived" then return log .. " arrived" end
    if r ~= "battle" then log = log .. " " .. r; if r:find("stuck") or r == "gave up" then return log end end
  end
  return log
end

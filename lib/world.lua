-- WORLD: set the world on fire and other disasters. use("world")
--   theme("fire")            recolours everything, every frame, until theme(). Keeps going while you play.
--   battleweather("rain")    rain, sun or sand in battle until battleweather()
--   themes()                 what this game can do
-- Yellow, Gold, Silver, Crystal, FireRed and LeafGreen have full colour. Red and Blue only have four shades.
local P = ROM(); if not P then error("world.lua needs a game that god.lua recognises", 0) end
local shades = P.gen == 1 and not P.y   -- Red and Blue. Yellow runs in Game Boy Color mode, so it gets full colour too
-- light to dark, 15-bit colour (blue, green, red: 0bBBBBBGGGGGRRRRR)
local COLOR = {
  fire = {0x03FF, 0x021F, 0x001F, 0x000C}, ice = {0x7FFF, 0x7EE0, 0x7C00, 0x2800}, toxic = {0x23E8, 0x03E0, 0x0200, 0x0060},
  candy = {0x7E7F, 0x5D1F, 0x7C1F, 0x3C0A}, gold = {0x3BFF, 0x02BF, 0x015A, 0x0084}, void = {0x7FFF, 0x4210, 0x2108, 0x0000},
  ocean = {0x7F94, 0x7E00, 0x5000, 0x2000}, sunset = {0x1F7F, 0x0DFF, 0x3C1A, 0x2806}, matrix = {0x03E0, 0x0260, 0x0120, 0x0000},
  blood = {0x4A5F, 0x001F, 0x0010, 0x0004},
}
local MOVING = {fire=true, matrix=true} -- these flicker
local SHADES = {negative = {0x1B}, night = {0xFE}, flicker = {0xE4, 0x1B}, lightning = {0xE4, 0xE4, 0xE4, 0xE4, 0xE4, 0x00}}
function themes() local o = {}; for k in pairs(shades and SHADES or COLOR) do o[#o+1] = k end; table.sort(o); return table.concat(o, " ") end
function theme(name)
  if not name then every("theme")
    if shades then w8(0xFF47, 0xE4) elseif P.gen == 3 then wbytes(RAM.palF, bytes(RAM.palU, 1024)) end
    return "back to normal (some colours return at the next door)" end
  local T = (shades and SHADES or COLOR)[name]; if not T then error("this game's themes: " .. themes(), 2) end
  local f = 0
  if shades then every("theme", function() f = f + 1; w8(0xFF47, T[(f // 8) % #T + 1]) end)
  elseif P.gen ~= 3 then every("theme", function() f = f + 1; local roll = MOVING[name] and f // 6 or 0
      w8(0xFF68, 0x80); for _ = 0, 7 do for c = 1, 4 do local v = T[(c - 1 + roll) % 4 + 1]; w8(0xFF69, v & 0xFF); w8(0xFF69, v >> 8) end end
      w8(0xFF6A, 0x80); for _ = 0, 7 do for c = 1, 4 do local v = T[c % 4 + 1]; w8(0xFF6B, v & 0xFF); w8(0xFF6B, v >> 8) end end end)
  else every("theme", function() f = f + 1; if f % 6 ~= 1 then return end; local roll = MOVING[name] and f // 6 % 3 or 0
      local src, out = bytes(RAM.palU, 1024), {}
      for i = 1, 1023, 2 do local v = src:byte(i) | src:byte(i+1) << 8
        local light = (v & 31) * 3 + (v >> 5 & 31) * 6 + (v >> 10 & 31)             -- 0 to 310
        local w = v == 0 and 0 or T[math.min(4, 4 - light // 78 + (light > 60 and roll == 2 and 1 or 0))]
        out[#out+1] = string.char(w & 0xFF, w >> 8) end
      wbytes(RAM.palF, table.concat(out)) end) end
  return name .. " until theme()"
end
function battleweather(kind)
  if P.gen == 3 then return weather(kind) end
  if P.gen == 1 then error("Gen 1 battles have no weather", 2) end
  local a = P.crystal and 0xC70A or 0xCBE8
  if not kind then thaw("bw"); thaw("bwcount"); return "weather off" end
  freeze("bw", a, 8, ({rain=1, sun=2, sand=3})[kind] or error("rain, sun or sand", 2)); freeze("bwcount", a + 1, 8, 5); return kind end

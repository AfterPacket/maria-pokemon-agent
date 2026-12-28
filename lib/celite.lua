if not ROM() or ROM().gen ~= 2 or not ROM().crystal then error("this script is for Crystal", 0) end
-- Crystal Elite kit: elite.lua with Crystal addresses + gcreate (build a party mon from nothing). use("celite")
use("crystal"); use("looks")
function gname(s) local t = ""
  for c in s:gmatch(".") do local b = c:byte(); t = t .. string.char(b >= 65 and b <= 90 and (0x80 + b - 65) or 0x7F) end
  return t .. string.rep("\x50", 11 - #s) end
-- gcreate(slot, species, level, {moves}, {pp}, "NICK"): writes a full party mon (DVs max, OT = me)
function gcreate(slot, sp, L, moves, pps, nick)
  local id1, id2 = r8(0xDCDF + 6), r8(0xDCDF + 7)
  local ot = {}; for i = 0, 10 do ot[i] = r8(0xDDFF + i) end
  local P = 0xDCDF + (slot - 1) * 48
  for i = 0, 47 do w8(P + i, 0) end
  w8(P, sp); for i = 1, 4 do w8(P + 1 + i, moves[i] or 0); w8(P + 22 + i, pps[i] or 0) end
  w8(P + 6, id1); w8(P + 7, id2); w8(P + 21, 0xFE); w8(P + 22, 0xEE); w8(P + 27, 255); w8(P + 31, L)
  if slot > r8(0xDCD7) then w8(0xDCD7, slot) end
  w8(0xDCD8 + slot - 1, sp); w8(0xDCD8 + r8(0xDCD7), 0xFF)
  for i = 0, 10 do w8(0xDDFF + (slot - 1) * 11 + i, ot[i]) end
  wbytes(0xDE41 + (slot - 1) * 11, gname(nick))
  return glevel(slot, L)
end
function eheal()
  for s = 0, r8(0xDCD7) - 1 do local P = 0xDCDF + s * 48
    w8(P + 34, r8(P + 36)); w8(P + 35, r8(P + 37)); w8(P + 32, 0)
    for m = 0, 3 do if r8(P + 2 + m) ~= 0 then w8(P + 23 + m, 10) end end end
end
function eglitch(vaddr)
  local out = {}
  for t = 0, 35 do local kind = math.random(1, 4)
    for y = 0, 7 do local lo, hi
      if kind == 1 then lo, hi = math.random(0, 255), math.random(0, 255)
      elseif kind == 2 then lo, hi = 0xFF, (y % 2 == 0) and 0xFF or 0x00
      elseif kind == 3 then lo, hi = (t * 37 + y * 11) % 256, 0xFF
      else lo, hi = 0x00, (y < 4) and 0xF0 or 0x0F end
      out[#out+1] = string.char(lo, hi) end end
  wbytes(vaddr, table.concat(out))
end
-- PAINT[species number] = a look from looks.lua, or "static". Repainted every turn by efight. Example: PAINT[150] = "rocket"
PAINT = PAINT or {}
function epaint() local s = r8(0xC62C)
  if PAINT[s] == "static" then for k = 1, 3 do eglitch(0x9310); wait(2) end
  elseif PAINT[s] then for k = 1, 3 do backpic(PAINT[s], 0x9310); wait(2) end end end
function egod(slot, L) print(glevel(slot, L)); local P = 0xDCDF + (slot - 1) * 48
  for i = 0, 5 do w8(P + 36 + i * 2, 0x03); w8(P + 37 + i * 2, 0xE7) end; w8(P + 34, 0x03); w8(P + 35, 0xE7) end
-- gover(): battle really over = battle byte 0 on 20 separate frames in a row
-- battle really over: battle byte 0 on 12+ frames where WRAM bank 1 is mapped (FF70), none nonzero
function gover() local good = 0
  for k = 1, 40 do if (r8(0xFF70) & 7) <= 1 then if r8(0xD22D) ~= 0 then return false end; good = good + 1 end; if good >= 12 then return true end; wait(1) end
  return good >= 6 end
-- pick(): optional table species -> move slot
function efight(move, turns, pick)
  for t = 1, (turns or 2) do
    if gover() then return "won" end
    if not gmenu() then if gover() then return "won" end else
      local m = move or 1; if pick and pick[r8(0xD206)] then m = pick[r8(0xD206)] end
      epaint(); gattack(m) end
  end
  return gover() and "won" or "ongoing"
end
-- b1(f): run f with WRAM bank 1 mapped (D000-DFFF enemy/OT data lives there), then put the bank back
function b1(f) local v = r8(0xFF70); w8(0xFF70, (v & 0xF8) | 1); local a, b, c = f(); w8(0xFF70, v); return a, b, c end
function estat() local bt = gbattle(); local sp, hp = b1(function() return r8(0xD206), r8(0xD216) * 256 + r8(0xD217) end)
  return string.format("battle %d me %d hp %d foe %d hp %d", bt, r8(0xC62C), r8(0xC63C) * 256 + r8(0xC63D), sp, hp) end
-- gswap(a, b): swap two party slots (species list, struct, OT name, nickname)
function gswap(a, b)
  local function sw(base, size) for i = 0, size - 1 do local x, y = r8(base + (a - 1) * size + i), r8(base + (b - 1) * size + i)
    w8(base + (a - 1) * size + i, y); w8(base + (b - 1) * size + i, x) end end
  sw(0xDCD8, 1); sw(0xDCDF, 48); sw(0xDDFF, 11); sw(0xDE41, 11)
end
-- gwarp(group, map): every warp on the current map leads to (group, map) warp 1. ROM patch, current map only.
function gwarp(group, map)
  local n = r8(0xDBFB); if n < 1 or n > 32 then return "bad count " .. n end
  local base = r8(0xD1A3) * 0x4000 + (r8(0xDBFC) + r8(0xDBFD) * 256) - 0x4000
  for i = 0, n - 1 do rombytes(base + i * 5 + 2, string.char(1, group, map)) end
  return "rewired " .. n .. " warps"
end

if not ROM() or ROM().gen ~= 2 or ROM().crystal then error("this script is for Gold and Silver", 0) end
-- Elite Four kit (Gold/Silver). use("elite")
use("gold"); use("looks")
-- full heal: HP = max, status clear, PP refilled to 30/40-ish safe values (writes PP only if move exists)
function eheal()
  for s = 0, r8(0xDA22) - 1 do local P = 0xDA2A + s * 48
    w8(P + 34, r8(P + 36)); w8(P + 35, r8(P + 37)); w8(P + 32, 0)
    for m = 0, 3 do if r8(P + 2 + m) ~= 0 then w8(P + 23 + m, 10) end end end
end
-- TV static: 36 tiles of random corruption-style blocks (stripes, solid, noise)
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
function epaint() local s = r8(0xCB0C)
  if PAINT[s] == "static" then for k = 1, 3 do eglitch(0x9310); wait(2) end
  elseif PAINT[s] then for k = 1, 3 do backpic(PAINT[s], 0x9310); wait(2) end end end
-- god mode for a party slot: level, then every stat 999
function egod(slot, L) print(glevel(slot, L)); local P = 0xDA2A + (slot - 1) * 48
  for i = 0, 5 do w8(P + 36 + i * 2, 0x03); w8(P + 37 + i * 2, 0xE7) end; w8(P + 34, 0x03); w8(P + 35, 0xE7) end
-- efight(move, turns): menu-aware turns; repaints your Pokemon each turn
function efight(move, turns)
  for t = 1, (turns or 2) do
    if gbattle() == 0 then return "won" end
    if not gmenu() then return gbattle() == 0 and "won" or "nomenu" end
    epaint(); gattack(move or 1)
  end
  return gbattle() == 0 and "won" or "ongoing"
end
function estat() return string.format("battle %d me %d hp %d foe %d hp %d", gbattle(), r8(0xCB0C), r8(0xCB1C) * 256 + r8(0xCB1D), r8(0xD0EF), r8(0xD0FF) * 256 + r8(0xD100)) end

if not ROM() or ROM().gen ~= 2 or not ROM().crystal then error("this script is for Crystal", 0) end
-- Crystal chaos: random wild Pokemon everywhere (Johto grass/cave + water tables, ROM bank 0x0A). use("cchaos")
use("celite")
function cwild()
  local function off(a) return 0x0A * 0x4000 + a - 0x4000 end
  local n = 0
  for e = 0, 60 do local b = off(0x65E9) + e * 47; for k = 0, 20 do rom8(b + 5 + k * 2 + 1, math.random(1, 251)); n = n + 1 end end
  for e = 0, 24 do local b = off(0x711D) + e * 9; for k = 0, 2 do rom8(b + 3 + k * 2 + 1, math.random(1, 251)); n = n + 1 end end
  for e = 0, 29 do local b = off(0x7274) + e * 47; for k = 0, 20 do rom8(b + 5 + k * 2 + 1, math.random(1, 251)); n = n + 1 end end
  for e = 0, 23 do local b = off(0x77F7) + e * 9; for k = 0, 2 do rom8(b + 3 + k * 2 + 1, math.random(1, 251)); n = n + 1 end end
  return n
end
-- refill PP in battle and party (Gen 2: low 6 bits = PP)
function cpp() w8(0xC63A, 0); for i = 0, 3 do if r8(0xC62E + i) ~= 0 then w8(0xC634 + i, 30) end end; eheal() end
-- every Johto wild slot -> one species
function cwildall(sp)
  local function off(a) return 0x0A * 0x4000 + a - 0x4000 end
  for e = 0, 60 do local b = off(0x65E9) + e * 47; for k = 0, 20 do rom8(b + 5 + k * 2 + 1, sp) end end
  for e = 0, 24 do local b = off(0x711D) + e * 9; for k = 0, 2 do rom8(b + 3 + k * 2 + 1, sp) end end
  for e = 0, 29 do local b = off(0x7274) + e * 47; for k = 0, 20 do rom8(b + 5 + k * 2 + 1, sp) end end
  for e = 0, 23 do local b = off(0x77F7) + e * 9; for k = 0, 2 do rom8(b + 3 + k * 2 + 1, sp) end end
end
-- rewrite the trainer team: every mon -> species sp, level L, all stats `st` (call the moment battle mode becomes 2)
function cboss(sp, L, st, moves)
  local n = r8(0xD280); if n < 1 or n > 6 then return "no team" end
  for i = 0, n - 1 do local P = 0xD288 + i * 48; w8(0xD281 + i, sp); w8(P, sp); w8(P + 31, L)
    if moves then for k = 1, 4 do w8(P + 1 + k, moves[k]); w8(P + 22 + k, 10) end end
    w8(P + 34, st >> 8); w8(P + 35, st & 255); for k = 0, 5 do w8(P + 36 + k * 2, st >> 8); w8(P + 37 + k * 2, st & 255) end end
  return "boss team x" .. n
end
-- boost the current wild mon into a boss
function cwildboss(L, st, moves)
  w8(0xD213, L); if moves then local s = ""; for k = 1, 4 do s = s .. string.char(moves[k]) end; wbytes(0xD208, s); wbytes(0xD20E, "\x0A\x0A\x0A\x0A") end
  for i = 0, 6 do w8(0xD216 + i * 2, st >> 8); w8(0xD217 + i * 2, st & 255) end
end
-- next encounter: all Johto wilds -> sp, pace in grass until battle, return when the menu is up
function cnext(sp) cwildall(sp); w8(0xDCA1, 0)
  for i = 1, 40 do if r8(0xD22D) ~= 0 then break end; RAW_WALK((i % 2 == 0) and (CPACE2 or "Up") or (CPACE1 or "Down"), 1); wait(2) end
  wait(150); gmenu(20); w8(0xDCA1, 200); return r8(0xD206) end
-- reroll a party slot into a random species at level 100 with random strong-ish moves and flat stats
CNAMES = {"CHAOS", "NUGGET", "GREMLIN", "TOASTY", "SNACK", "BEANS", "GOBLIN", "WAFFLE", "NOODLE", "TATER"}
CMOVES = {94, 58, 85, 53, 57, 89, 247, 242, 59, 87, 126, 56, 63, 200, 221, 188, 153, 76, 143, 157}
function creroll(slot)
  local sp = math.random(1, 251); local P = 0xDCDF + (slot - 1) * 48
  w8(P, sp); w8(0xDCD8 + slot - 1, sp); w8(P + 31, 100)
  for k = 1, 4 do w8(P + 1 + k, CMOVES[math.random(#CMOVES)]); w8(P + 22 + k, 10) end
  local hp = math.random(250, 400); w8(P + 34, hp >> 8); w8(P + 35, hp & 255); w8(P + 36, hp >> 8); w8(P + 37, hp & 255)
  for k = 1, 5 do local v = math.random(180, 350); w8(P + 36 + k * 2, v >> 8); w8(P + 37 + k * 2, v & 255) end
  local e = 1000000; w8(P + 8, e >> 16); w8(P + 9, (e >> 8) & 255); w8(P + 10, e & 255)
  local nm = CNAMES[math.random(#CNAMES)]; wbytes(0xDE41 + (slot - 1) * 11, gname(nm)); return sp .. " " .. nm
end
-- one arena round: finish text, find a wild battle, fight with random moves up to `turns`
function cround(turns)
  for i = 1, 8 do press("B", 8, 25) end; wait(30); eheal(); math.randomseed(r8(0xFF04) * 256 + r8(0xFF05) + r8(0xFF44)); cwild(); w8(0xDCA1, 0)
  for i = 1, 40 do if r8(0xD22D) ~= 0 then break end; RAW_WALK((i % 2 == 0) and (CPACE2 or "Up") or (CPACE1 or "Down"), 1); wait(2) end
  wait(150); if not gmenu(20) then return "no battle" end
  local foe = r8(0xD206); local log = "foe " .. foe
  if CREMIX then local BM = {6, 7, 8, 41, 42, 46, 47, 48, 49, 100}; local m = BM[math.random(#BM)]; gmusic(m); local wx = math.random(1, 3); w8(0xC70A, wx); w8(0xC70B, 50); log = log .. " music" .. m .. " weather" .. wx end
  for t = 1, (turns or 2) do if not gmenu(15) then break end; cpp(); local m = math.random(1, 4); log = log .. " m" .. r8(0xC62E + m - 1); gattack(m); for i = 1, 6 do wait(30); if gtext() then press("A", 8, 10) end end end
  return log .. " | " .. estat()
end
-- cfly("GOLD"): fly with the party member that knows Fly (move 19) to the first town whose name contains the text
function cfly(name)
  local slot = 0; for s = 1, r8(0xDCD7) do local P = 0xDCDF + (s - 1) * 48; for k = 2, 5 do if r8(P + k) == 19 then slot = s end end end
  if slot == 0 then return "nobody knows fly" end
  local seq = {}; for c in name:gmatch(".") do seq[#seq+1] = 0x80 + c:byte() - 65 end
  local function has() for a = 0xC4A0, 0xC4A0 + 3 * 20 do local ok = true; for k = 1, #seq do if r8(a + k - 1) ~= seq[k] then ok = false; break end end; if ok then return true end end; return false end
  for i = 1, 5 do press("B", 8, 20) end; wait(20)
  press("Start", 8, 40); wait(10); press("A", 8, 50); wait(40)
  local cur = r8(0xD0D8); if cur == 0 then cur = 1 end; local d = (slot - cur) % 7; for i = 1, d do press("Down", 6, 14) end
  press("A", 8, 40); wait(20); press("A", 8, 60); wait(60)
  for i = 1, 40 do if has() then press("A", 8, 60); wait(400); return "flew" end; press("Down", 6, 20); wait(5) end
  for i = 1, 6 do press("B", 8, 20) end; return "town not found (cursor " .. cur .. " slot " .. slot .. ")"
end
-- pace back and forth until a wild battle starts
function cpace(max)
  for i = 1, (max or 40) do if r8(0xD22D) ~= 0 then return "battle" end
    RAW_WALK((i % 2 == 0) and "Left" or "Right", 1); wait(2) end
  return r8(0xD22D) ~= 0 and "battle" or "none"
end
-- run from a wild battle
function crun() if gmenu(20) then press("Down", 6, 10); press("Right", 6, 10); press("A", 8, 60); for i = 1, 5 do press("B", 8, 30) end end end
-- ctour(g, m): rewire this map's doors to (g, m), then use the nearest door: step off and back on
function ctour(g, m)
  print(gwarp(g, m)); local x0, y0, g0, m0 = gpos()
  for _, d in ipairs({"Down", "Up", "Up", "Up"}) do RAW_WALK(d, 1); wait(8); local x, y, gg, mm = gpos(); if gg ~= g0 or mm ~= m0 then break end end
  wait(200); return gpos()
end
-- name of a party slot
function cname(slot) local s = ""; for i = 0, 9 do local b = r8(0xDE41 + (slot - 1) * 11 + i); if b == 0x50 then break end; s = s .. ((b >= 0x80 and b <= 0x99) and string.char(b - 0x80 + 65) or "?") end; return s end

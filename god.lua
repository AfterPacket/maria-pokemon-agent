-- Copyright 2026 Afterpacket. Free for noncommercial use only, see LICENSE.
-- SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
-- god.lua : the hands of the agent inside mGBA. Full helpers for English FireRed / LeafGreen (Gen 3)
-- and Red / Blue / Yellow (Gen 1). Status report for Gold / Silver / Crystal (Gen 2; hacks in lib/).
-- Raw memory + ROM access for every other GB, GBC and GBA game.
-- mGBA > Tools > Scripting... > File > Load script... > pick this file (after the ROM is loaded).
-- It watches bridge/in.lua, runs what it finds as a coroutine (so scripts can wait frames),
-- and writes the answer to bridge/out-<id>.txt. Beat scripts run in a sandbox: they can
-- touch the emulator, but not your computer (no os, io, require or debug).

local ROOT = (debug.getinfo(1, "S").source:sub(2):match("^(.*[/\\])")) or "./"
local IN, OUT = ROOT .. "bridge/in.lua", ROOT .. "bridge/out-"
local KEYS = {A=0, B=1, SELECT=2, START=3, RIGHT=4, LEFT=5, UP=6, DOWN=7, R=8, L=9}

local held, print = 0, print
local function wait(n) for _ = 1, n or 1 do coroutine.yield() end end

---------------------------------------------------------------- game profiles (from pret symbol files)
local RAM = { -- identical in English FireRed / LeafGreen 1.0 and 1.1
  party=0x02024284, partyCount=0x02024029, enemy=0x0202402C, enemyCount=0x0202402A,
  bmons=0x02023BE4, bcount=0x02023BCC, bparty=0x02023BCE, btype=0x02022B4C, bweather=0x02023F1C,
  sb1=0x03005008, sb2=0x0300500C, main=0x030030F0, objs=0x02036E38, avatar=0x02037078,
  warp=0x02031DBC, palU=0x020371F8, palF=0x020375F8,
}
local function prof(name, code, data, off)
  return {gen=3, name=name, overworld=0x080565B4+code, battle=0x08011100+code, collide=0x080636AC+code,
    species=data.species+off, moves=data.moves+off, exp=data.exp+off, items=data.items+off,
    snames=data.snames+off, mnames=data.mnames+off, gfx=data.gfx+off, pals=data.pals+off}
end
local FR = {species=0x08254784, moves=0x08250C04, exp=0x08253AE4, items=0x083DB028,
            snames=0x08245EE0, mnames=0x08247094, gfx=0x0839FDB0, pals=0x083A5158}
local LG = {species=0x08254760, moves=0x08250BE0, exp=0x08253AC0, items=0x083DAE64,
            snames=0x08245EBC, mnames=0x08247070, gfx=0x0839FD90, pals=0x083A5138}
local PROFILES = {
  ["BPRE0"]=prof("FireRed 1.0 (US)", 0, FR, 0),      ["BPRE1"]=prof("FireRed 1.1 (US)", 0x14, FR, 0x70),
  ["BPGE0"]=prof("LeafGreen 1.0 (US)", 0, LG, 0),    ["BPGE1"]=prof("LeafGreen 1.1 (US)", 0x14, LG, 0x70),
}

---------------------------------------------------------------- memory
-- mGBA 0.10 rejects emulator calls made inside a coroutine, so beat scripts hand them to the main thread.
local function main(f)
  if not coroutine.isyieldable() then return f() end
  local ok, r = coroutine.yield(f); if not ok then error(r, 0) end; return r
end
local function retry(f) return main(function() local ok, r; for _ = 1, 8 do ok, r = pcall(f); if ok then return r end end; error(r, 0) end) end
local function bytes(a, n) return retry(function() return emu:readRange(a, n) end) end
local function r8(a)  return (bytes(a, 1):byte()) end
local function r16(a) return (string.unpack("<I2", bytes(a, 2))) end
local function r32(a) return (string.unpack("<I4", bytes(a, 4))) end
local function w8(a, v)  retry(function() emu:write8(a, v & 0xFF) end) end
local function wbytes(a, s) retry(function() for i = 1, #s do emu:write8(a + i - 1, s:byte(i)) end end) end
-- the GBA bus silently rounds odd addresses down, so unaligned writes go byte by byte
local function w16(a, v) if a % 2 ~= 0 then return wbytes(a, string.pack("<I2", v & 0xFFFF)) end; retry(function() emu:write16(a, v & 0xFFFF) end) end
local function w32(a, v) if a % 4 ~= 0 then return wbytes(a, string.pack("<I4", v & 0xFFFFFFFF)) end; retry(function() emu:write32(a, v & 0xFFFFFFFF) end) end

-- ROM: emu:write8 goes over the cartridge bus, where ROM ignores writes. The cart0 memory
-- domain is a raw patch, so this really changes the running game. Lost when the ROM reloads.
local undo = {}
local GBA
local function isgba() return GBA end
local function title() return main(function() return emu:getGameTitle() end) end
local function code() return main(function() return emu:getGameCode() end) end
local function frameno() return main(function() return emu:currentFrame() end) end
local function rombytes(a, s, tag)
  local off = isgba() and (a >= 0x08000000 and a - 0x08000000 or a) or a
  if off < 0 or off > 0x1FFFFFF then error(string.format("0x%X is not a ROM address", a), 2) end
  undo[#undo+1] = {off=off, old=retry(function() return emu.memory.cart0:readRange(off, #s) end), tag=tag or "rom"}
  main(function() local dom = emu.memory.cart0; for i = 1, #s do dom:write8(off + i - 1, s:byte(i)) end end)
end
local function romread(a, n, original) -- any bank: Game Boy addresses are file offsets (bank*0x4000 + address-0x4000)
  local off = isgba() and (a >= 0x08000000 and a - 0x08000000 or a) or a; n = n or 1
  local s = retry(function() return emu.memory.cart0:readRange(off, n) end)
  if original then for i = #undo, 1, -1 do local u = undo[i] -- what the cartridge said before our patches
    local from, to = math.max(off, u.off), math.min(off + n, u.off + #u.old)
    if from < to then s = s:sub(1, from - off) .. u.old:sub(from - u.off + 1, to - u.off) .. s:sub(to - off + 1) end end end
  return s end
local function rom8(a, v, t)  rombytes(a, string.pack("<I1", v & 0xFF), t) end
local function rom16(a, v, t) rombytes(a, string.pack("<I2", v & 0xFFFF), t) end
local function rom32(a, v, t) rombytes(a, string.pack("<I4", v & 0xFFFFFFFF), t) end
local function romundo(tag)
  local n = 0
  for i = #undo, 1, -1 do local u = undo[i]
    if not tag or u.tag == tag then
      main(function() local dom = emu.memory.cart0; for k = 1, #u.old do dom:write8(u.off + k - 1, u.old:byte(k)) end end)
      table.remove(undo, i); n = n + 1
    end
  end
  return n
end

---------------------------------------------------------------- text
local CH = {[0]=" ", [0xAB]="!", [0xAC]="?", [0xAD]=".", [0xAE]="-", [0xB8]=","}
for i = 0, 9 do CH[0xA1+i] = tostring(i) end
for i = 0, 25 do CH[0xBB+i] = string.char(65+i); CH[0xD5+i] = string.char(97+i) end
local HC = {}; for k, v in pairs(CH) do HC[v] = k end
CH[0x1B] = "e" -- the accented e in POKe BALL
local function dec(s) local o = {}; for i = 1, #s do local b = s:byte(i); if b == 0xFF then break end; o[#o+1] = CH[b] or "~" end; return table.concat(o) end
local function enc(t, n) local o = {}; for i = 1, math.min(#t, n) do o[#o+1] = string.char(HC[t:sub(i,i)] or 0xAC) end
  while #o < n do o[#o+1] = "\255" end; return table.concat(o) end

---------------------------------------------------------------- FireRed / LeafGreen
local P
local function need() if not P or P.gen ~= 3 then error("no built-in helper for this in this game. Use r8/w8/rom8 with addresses from 'python gm.py sym', or build your own in lib/", 3) end end
local function sname(i) return dec(bytes(P.snames + i*11, 11)) end
local function mname(i) return dec(bytes(P.mnames + i*13, 13)) end
local function iname(i) return dec(bytes(P.items + i*44, 14)) end
local function norm(s) return (s:gsub("\xC3\xA9", "e"):upper():gsub("[^A-Z0-9]", "")) end
local function finder(namef, max, what) return function(q)
  need(); if type(q) == "number" then return q end
  for i = 1, max do if norm(namef(i)) == norm(q) then return i end end
  error("no " .. what .. " called " .. q, 3) end end
local species, move, item = finder(sname, 411, "species"), finder(mname, 354, "move"), finder(iname, 374, "item")

-- order[p % 24] = position of Growth, Attacks, EVs, Misc
local ORD = {[0]="0123","0132","0213","0312","0231","0321","1023","1032","2013","3012","2031","3021",
             "1203","1302","2103","3102","2301","3201","1230","1320","2130","3120","2310","3210"}
local function sub(pers, k) return tonumber(ORD[pers % 24]:sub(k+1, k+1)) * 12 end
local function decode(raw)
  local pers, ot = string.unpack("<I4I4", raw)
  local key, plain = pers ~ ot, {}
  for i = 0, 11 do plain[i+1] = string.pack("<I4", string.unpack("<I4", raw, 33 + i*4) ~ key) end
  plain = table.concat(plain)
  local sum = 0; for i = 1, 48, 2 do sum = (sum + string.unpack("<I2", plain, i)) & 0xFFFF end
  local g, a, e, x = sub(pers,0)+1, sub(pers,1)+1, sub(pers,2)+1, sub(pers,3)+1
  local m = {pers=pers, ot=ot, nick=dec(raw:sub(9,18)), head=raw:sub(1,32), ok=(sum == string.unpack("<I2", raw, 29))}
  m.species, m.item, m.exp, m.ppb, m.friend, m.pad = string.unpack("<I2I2I4BBI2", plain, g)
  m.moves = {string.unpack("<I2I2I2I2", plain, a)}; m.moves[5] = nil
  m.pp = {plain:byte(a+8, a+11)}
  m.evs = {plain:byte(e, e+5)}; m.contest = plain:sub(e+6, e+11)
  m.misc = plain:sub(x, x+3); m.ivw = string.unpack("<I4", plain, x+4); m.rib = plain:sub(x+8, x+11)
  m.status, m.level, m.mail, m.hp, m.maxhp, m.atk, m.def, m.spe, m.spa, m.spd = string.unpack("<I4BBI2I2I2I2I2I2I2", raw, 81)
  return m
end
local function encode(m)
  local head = string.pack("<I4I4", m.pers, m.ot) .. m.head:sub(9, 28)
  local parts = {
    [sub(m.pers,0)] = string.pack("<I2I2I4BBI2", m.species, m.item, m.exp, m.ppb, m.friend, m.pad or 0),
    [sub(m.pers,1)] = string.pack("<I2I2I2I2BBBB", m.moves[1], m.moves[2], m.moves[3], m.moves[4], m.pp[1], m.pp[2], m.pp[3], m.pp[4]),
    [sub(m.pers,2)] = string.pack("BBBBBB", table.unpack(m.evs, 1, 6)) .. m.contest,
    [sub(m.pers,3)] = m.misc .. string.pack("<I4", m.ivw) .. m.rib,
  }
  local plain, sum, key, box = parts[0] .. parts[12] .. parts[24] .. parts[36], 0, m.pers ~ m.ot, {}
  for i = 1, 48, 2 do sum = (sum + string.unpack("<I2", plain, i)) & 0xFFFF end
  for i = 1, 48, 4 do box[#box+1] = string.pack("<I4", string.unpack("<I4", plain, i) ~ key) end
  return head .. string.pack("<I2", sum) .. m.head:sub(31, 32) .. table.concat(box) ..
    string.pack("<I4BBI2I2I2I2I2I2I2", m.status, m.level, m.mail, m.hp, m.maxhp, m.atk, m.def, m.spe, m.spa, m.spd)
end
local function expfor(sp, lv) return r32(P.exp + r8(P.species + sp*28 + 0x13)*404 + lv*4) end
local function movepp(mv) return mv == 0 and 0 or r8(P.moves + mv*12 + 4) end
local function recalc(m)
  local base, L = {bytes(P.species + m.species*28, 6):byte(1, 6)}, m.level
  local nat, s = m.pers % 25, {}
  for i = 1, 6 do local n = 2*base[i] + ((m.ivw >> (5*(i-1))) & 31) + m.evs[i]//4
    s[i] = (i == 1) and n*L//100 + L + 10 or n*L//100 + 5
    if i > 1 then local up, dn = nat//5, nat%5
      if up ~= dn then if up == i-2 then s[i] = s[i]*110//100 elseif dn == i-2 then s[i] = s[i]*90//100 end end end
  end
  m.maxhp, m.atk, m.def, m.spe, m.spa, m.spd = s[1], s[2], s[3], s[4], s[5], s[6]
end
local function base_of(side) if side == "enemy" then return RAM.enemy end; return RAM.party end
local function mon(side, slot) need(); return decode(bytes(base_of(side) + (slot-1)*100, 100)) end
local function pushbattle(side, slot, m) -- mirror into the live battle copy if this mon is on the field
  if r32(RAM.main+4) & ~1 ~= P.battle then return end
  for b = (side == "enemy") and 1 or 0, r8(RAM.bcount)-1, 2 do
    if r16(RAM.bparty + b*2) == slot-1 then local a = RAM.bmons + b*0x58
      w16(a, m.species); w16(a+2, m.atk); w16(a+4, m.def); w16(a+6, m.spe); w16(a+8, m.spa); w16(a+10, m.spd)
      for i = 1, 4 do w16(a+12+(i-1)*2, m.moves[i]); w8(a+0x24+i-1, m.pp[i]) end
      w8(a+0x21, r8(P.species+m.species*28+6)); w8(a+0x22, r8(P.species+m.species*28+7))
      w16(a+0x28, m.hp); w8(a+0x2A, m.level); w16(a+0x2C, m.maxhp); w32(a+0x4C, m.status)
    end
  end
end
-- fields: species level moves={} nick item shiny=true evs={} ivs=0..31 hp="max"|n maxstats=true status=0
local function setmon(side, slot, f)
  need(); local m = mon(side, slot)
  if not m.ok or m.species == 0 then error(side .. " slot " .. slot .. " is empty or its checksum is wrong; not writing", 2) end
  if f.species then local old = sname(m.species); m.species = species(f.species)
    if m.nick == old then f.nick = f.nick or sname(m.species) end end
  if f.level then m.level = f.level end
  if f.species or f.level then m.exp = expfor(m.species, m.level) end
  if f.item then m.item = item(f.item) end
  if f.moves then for i = 1, 4 do if f.moves[i] then m.moves[i] = move(f.moves[i]); m.pp[i] = movepp(m.moves[i]) end end end
  if f.ivs then local w = m.ivw & 0xC0000000; for i = 0, 5 do w = w | (f.ivs << (5*i)) end; m.ivw = w end
  if f.evs then m.evs = f.evs end
  if f.nick then m.head = m.head:sub(1, 8) .. enc(f.nick, 10) .. m.head:sub(19) end
  if f.shiny then local lo = m.pers & 0xFFFF; m.pers = (((m.ot >> 16) ~ (m.ot & 0xFFFF) ~ lo) << 16) | lo end
  if f.status then m.status = f.status end
  local full = m.hp == m.maxhp
  recalc(m)
  if f.maxstats then m.maxhp, m.atk, m.def, m.spe, m.spa, m.spd = 999, 999, 999, 999, 999, 999 end
  if type(f.hp) == "number" then m.hp = f.hp elseif f.hp == "max" or f.maxstats or full then m.hp = m.maxhp end
  m.hp = math.min(m.hp, m.maxhp)
  wbytes(base_of(side) + (slot-1)*100, encode(m)); pushbattle(side, slot, m)
  return m
end
local function givemon(sp, lv, mv, f)
  need(); f = f or {}; local n = r8(RAM.partyCount); sp = species(sp)
  local slot = f.slot or math.min(n+1, 6)
  local sb2, sb1 = r32(RAM.sb2), r32(RAM.sb1)
  local m = {pers=math.random(0, 0x7FFFFFFF), ot=r32(sb2+0x0A), item=0, ppb=0, friend=255, pad=0, evs={0,0,0,0,0,0},
    contest=("\0"):rep(6), rib=("\0"):rep(4), ivw=0x3FFFFFFF, status=0, mail=0xFF, hp=1, maxhp=1, species=sp, level=lv,
    misc=string.pack("<BBI2", 0, 88, lv | (4 << 7) | (4 << 11) | ((r8(sb2+8) & 1) << 15)), moves={0,0,0,0}, pp={0,0,0,0}}
  m.exp = expfor(sp, lv)
  m.head = ("\0"):rep(8) .. enc(f.nick or sname(sp), 10) .. "\2\2" .. bytes(sb2, 7) .. "\0\0\0\0\0"
  for i, v in ipairs(mv or {"TACKLE"}) do m.moves[i] = move(v); m.pp[i] = movepp(m.moves[i]) end
  recalc(m); m.hp = m.maxhp
  wbytes(RAM.party + (slot-1)*100, encode(m))
  if slot > n then w8(RAM.partyCount, slot); w8(sb1+0x34, slot) end
  return slot
end
local function steal(slot) -- copy an opponent's Pokemon into your party
  need(); local e = mon("enemy", slot or 1); if not e.ok or e.species == 0 then error("nothing to steal there", 2) end
  local n = math.min(r8(RAM.partyCount)+1, 6); local raw = bytes(RAM.enemy + ((slot or 1)-1)*100, 100)
  wbytes(RAM.party + (n-1)*100, raw); w8(RAM.partyCount, n); w8(r32(RAM.sb1)+0x34, n)
  return n, sname(e.species)
end
local function heal() need(); for s = 1, r8(RAM.partyCount) do local m = mon("party", s)
  if m.ok then for i = 1, 4 do m.pp[i] = movepp(m.moves[i]) end; m.hp, m.status = m.maxhp, 0
    wbytes(RAM.party + (s-1)*100, encode(m)); pushbattle("party", s, m) end end end
local function money(n) need(); local a, k = r32(RAM.sb1)+0x290, r32(r32(RAM.sb2)+0xF20)
  if n then w32(a, math.min(n, 999999) ~ k) end; return r32(a) ~ k end
local function rename(who, text) need() -- "player" or "rival", 7 letters
  wbytes(who == "rival" and r32(RAM.sb1)+0x3A4C or r32(RAM.sb2), enc(text, 7) .. "\255") end
local POCKET = {[1]={0x310,42}, [2]={0x3B8,30}, [3]={0x430,13}, [4]={0x464,58}, [5]={0x54C,43}}
local function give(what, qty)
  need(); local id = item(what); local pk = POCKET[r8(P.items + id*44 + 0x1A)]
  local b, k = r32(RAM.sb1) + pk[1], r32(r32(RAM.sb2)+0xF20) & 0xFFFF
  for i = 0, pk[2]-1 do local cur = r16(b + i*4)
    if cur == id or cur == 0 then w16(b+i*4, id); w16(b+i*4+2, (qty or 1) ~ k); return iname(id) end end
  error("that pocket is full", 2)
end
local function flag(id, on) need(); local a = r32(RAM.sb1) + 0xEE0 + id//8; local v, bit = r8(a), 1 << (id % 8)
  if on == nil then return v & bit ~= 0 end; w8(a, on and (v | bit) or (v & ~bit)) end
local function badge(n, on) return flag(0x820 + n - 1, on) end

local frozen, hooks = {}, {}
-- every("name", fn) runs fn once per frame until every("name"), even between beats. No wait() or press() inside.
local function every(name, fn) hooks[name] = fn end
local function freeze(name, a, width, v) frozen[name] = {a, width, v} end
local function thaw(name) if name then frozen[name] = nil else frozen = {} end end
local W = {rain=0x04, sand=0x10, sun=0x40, hail=0x80, clear=0}
local function weather(k) need(); if k then freeze("weather", RAM.bweather, 16, W[k] or error("weather: rain sand sun hail clear", 2)) else thaw("weather") end end
local function noclip(on) need(); romundo("noclip"); if on then rom16(P.collide, 0x2000, "noclip"); rom16(P.collide+2, 0x4770, "noclip") end end
local warpto
local function doorwarp(group, num) need(); warpto = group and {group, num} or nil end -- the next door you use leads there
local function npcs() need(); local t = {}
  for i = 1, 15 do local a = RAM.objs + i*0x24; if r8(a) & 1 == 1 and r16(a+0x10) ~= 0x3FF then
    t[#t+1] = {i=i, id=r8(a+8), gfx=r8(a+5), x=string.unpack("<i2", bytes(a+0x10, 2))-7, y=string.unpack("<i2", bytes(a+0x12, 2))-7} end end
  return t end
local function vanish(i) need(); if not i then error("nobody there to vanish; pick a number from npcs()", 2) end; local a = RAM.objs + i*0x24; local id, sb1 = r8(a+8), r32(RAM.sb1)
  for t = 0, 63 do local o = sb1 + 0x8E0 + t*0x18; if r8(o) == id then local fl = r16(o+0x14); if fl ~= 0 then flag(fl, true) end; break end end
  w8(a+1, r8(a+1) | 0x20); for o = 0xC, 0x14, 4 do w16(a+o, 0x3FF); w16(a+o+2, 0x3FF) end end

local DIR = {[1]={0,1}, [2]={0,-1}, [3]={-1,0}, [4]={1,0}}
local function infront() need() -- index of the character you are facing (looks over one counter tile), or nil
  local d = DIR[r8(RAM.objs + 0x18) & 15]; if not d then return end
  local x, y = string.unpack("<i2i2", bytes(r32(RAM.sb1), 4))
  for reach = 1, 2 do for _, n in ipairs(npcs()) do if n.x == x + d[1]*reach and n.y == y + d[2]*reach then return n.i end end end end

local G1, G2 -- filled in below
-- costumes: 9 frames of 16x32 (S N W, S1 S2, N1 N2, W1 W2; east is mirrored) + 16 colours
local RUN = {[0]=0,1,2,3,4,5,6,7,8, 0,3,4, 1,5,6, 2,7,8, 0,0} -- running reuses the walk frames
local function wear(frames, pal)
  need(); romundo("skin")
  local gid = r8(r32(RAM.sb2)+8) == 0 and 0 or 7
  local info = r32(P.gfx + gid*4); local imgs, tag = r32(info+0x1C), r16(info+2)
  for f = 0, 19 do rombytes(r32(imgs + f*8), frames[RUN[f]+1], "skin") end
  for i = 0, 17 do if r16(P.pals + i*8 + 4) == tag then rombytes(r32(P.pals + i*8), pal, "skin"); break end end
  local slot = r8(info+0xC) & 15
  wbytes(RAM.palU + 0x200 + slot*32, pal); wbytes(RAM.palF + 0x200 + slot*32, pal)
end
local function become(gid) -- borrow any walking NPC's look
  need(); romundo("skin"); local info = r32(P.gfx + gid*4)
  local size, wd, ht = r16(info+6), r16(info+8), r16(info+10)
  if wd ~= 16 or ht ~= 32 then error("gfx " .. gid .. " is " .. wd .. "x" .. ht .. "; only 16x32 walkers fit", 2) end
  local imgs, tag, fr, pal = r32(info+0x1C), r16(info+2), {}, nil
  for f = 0, 8 do fr[f+1] = bytes(r32(imgs + f*8), 256) end
  for i = 0, 17 do if r16(P.pals + i*8 + 4) == tag then pal = bytes(r32(P.pals + i*8), 32); break end end
  if not pal then error("no palette for gfx " .. gid, 2) end
  wear(fr, pal)
end

---------------------------------------------------------------- state report
local FACE = {[1]="down", [2]="up", [3]="left", [4]="right"}
local function state()
  local o = {}; local function add(...) o[#o+1] = string.format(...) end
  if P and P.gen == 1 then return G1.state() elseif P and P.gen == 2 then return G2.state() end
  if not P then add("game=%s code=%s frame=%d (no profile: use raw memory + gm.py sym)", title(), code(), frameno()); return o[1] end
  local cb, sb1 = r32(RAM.main+4) & ~1, r32(RAM.sb1)
  local mode = cb == P.battle and "BATTLE" or cb == P.overworld and "overworld" or "menu/transition"
  if sb1 < 0x02000000 or sb1 > 0x0203FFFF then add("mode=title/intro (no save loaded yet; press Start, take a screenshot)"); return o[1] end
  local x, y = string.unpack("<i2i2", bytes(sb1, 4)); local bd = 0; for i = 1, 8 do if badge(i) then bd = bd+1 end end
  add("mode=%s map=%d.%d pos=%d,%d facing=%s money=%d badges=%d", mode, r8(sb1+4), r8(sb1+5), x, y,
      FACE[r8(RAM.objs + 0x18) & 15] or "?", money(), bd)
  for s = 1, math.min(r8(RAM.partyCount), 6) do local m = mon("party", s); local mv = {}
    if m.ok then for i = 1, 4 do if m.moves[i] > 0 and m.moves[i] < 355 then mv[#mv+1] = mname(m.moves[i]) .. ":" .. m.pp[i] end end
      add("party%d %s(%s) L%d %d/%dhp st=%d [%s]", s, m.nick, sname(m.species), m.level, m.hp, m.maxhp, m.status, table.concat(mv, " "))
    else add("party%d BAD CHECKSUM", s) end end
  if mode == "BATTLE" then
    add("battle=%s weather=0x%X", r32(RAM.btype) & 8 ~= 0 and "TRAINER" or "wild", r16(RAM.bweather))
    for b = 0, r8(RAM.bcount)-1 do local a = RAM.bmons + b*0x58
      add("  %s %s L%d %d/%dhp", b % 2 == 0 and "mine" or "foe ", sname(r16(a)), r8(a+0x2A), r16(a+0x28), r16(a+0x2C)) end
  else local t = npcs(); for i, n in ipairs(t) do t[i] = string.format("#%d gfx%d@%d,%d", n.i, n.gfx, n.x, n.y) end
    if #t > 0 then add("npcs %s", table.concat(t, "  ")) end end
  local fz = {}; for k in pairs(frozen) do fz[#fz+1] = k end; if #fz > 0 then add("frozen %s", table.concat(fz, ",")) end
  return table.concat(o, "\n")
end

---------------------------------------------------------------- Red / Blue / Yellow
-- Yellow's work RAM sits one byte lower than Red/Blue. Gen 1 is big-endian and unencrypted.
G1 = {}
do
  local function bank(b, a) return b*0x4000 + (a & 0x3FFF) end
  local function g1prof(name, y) return {gen=1, name=name, y=y, d=y and -1 or 0,
    names=y and bank(0x3A,0x4000) or bank(7,0x421E), mnames=y and bank(0x2F,0x4000) or bank(0x2C,0x4000),
    inames=y and bank(1,0x45B7) or bank(1,0x472B), moves=bank(0xE,0x4000), base=bank(0xE,0x43DE),
    mew=not y and bank(1,0x425B) or nil, dex=y and bank(0x10,0x50B1) or bank(0x10,0x5024), land=y and 0x0A1C or 0x0BD1, water=y and 0x0CCA or 0x0FB7} end
  G1.profiles = {["POKEMON RED"]=g1prof("Red (US)", false), ["POKEMON BLUE"]=g1prof("Blue (US)", false), ["POKEMON YELLOW"]=g1prof("Yellow (US)", true)}
  local C1 = {[0x7F]=" ", [0xE0]="'", [0xE3]="-", [0xE6]="?", [0xE7]="!", [0xE8]=".", [0xEF]="M", [0xF5]="F"}
  for i = 0, 25 do C1[0x80+i] = string.char(65+i); C1[0xA0+i] = string.char(97+i) end
  for i = 0, 9 do C1[0xF6+i] = tostring(i) end
  local H1 = {}; for k, v in pairs(C1) do if k ~= 0xEF and k ~= 0xF5 then H1[v] = k end end; C1[0xBA] = "e"
  local function d1(s) local o = {}; for i = 1, #s do local b = s:byte(i); if b == 0x50 then break end; o[#o+1] = C1[b] or "~" end; return table.concat(o) end
  local function e1(t, n) local o = {}; for i = 1, math.min(#t, n-1) do o[i] = string.char(H1[t:sub(i,i)] or 0xE6) end; while #o < n do o[#o+1] = "\x50" end; return table.concat(o) end
  local function rom(a, n) return retry(function() return emu.memory.cart0:readRange(a, n) end) end
  local function list(at, max) local raw, t, i = rom(at, 4096), {}, 1 -- names stored back to back
    for k = 1, max do local e = raw:find("\x50", i, true); if not e then break end; t[k] = d1(raw:sub(i, e)); i = e+1 end; return t end
  local function sn(i) return (i >= 1 and i <= 190) and d1(rom(P.names + (i-1)*10, 10)) or "?" end
  local mvn, itn
  local function mn(i) mvn = mvn or list(P.mnames, 165); return mvn[i] or "?" end
  local function itname(i) if i >= 0xC9 then return string.format("TM%02d", i-0xC8) elseif i >= 0xC4 then return string.format("HM%02d", i-0xC3) end
    itn = itn or list(P.inames, 97); return itn[i] or "?" end
  local function find(f, lo, hi, what) return function(q) if type(q) == "number" then return q end
    for i = lo, hi do if norm(f(i)) == norm(q) then return i end end; error("no " .. what .. " called " .. q, 3) end end
  G1.species, G1.move, G1.item = find(sn, 1, 190, "species"), find(mn, 1, 165, "move"), find(itname, 1, 250, "item")
  local function A(a) return a + P.d end
  local function base(sp) local dex = rom(P.dex + sp-1, 1):byte(); if dex == 0 then error("MissingNo. has no stats", 3) end
    return rom((dex == 151 and P.mew) or (P.base + (dex-1)*28), 28) end
  local function expat(g, n) local e = g == 3 and 6*n^3//5 - 15*n^2 + 100*n - 140 or g == 4 and 4*n^3//5 or g == 5 and 5*n^3//4 or n^3; return math.max(0, math.floor(e)) end
  local function pp(mv) return mv == 0 and 0 or rom(P.moves + (mv-1)*6 + 5, 1):byte() end
  local function at(side, slot) if side == "enemy" then return A(0xD8A4) + (slot-1)*44, A(0xD9EE) + (slot-1)*11, A(0xD89C) end
    return A(0xD16B) + (slot-1)*44, A(0xD2B5) + (slot-1)*11, A(0xD163) end
  local function iswild(side) return side == "enemy" and r8(A(0xD057)) == 1 end -- wild foes have no party entry, only the battle copy
  local function wildmon() local r = bytes(A(0xCFE5), 29); local m = {wild=true, nick="", ot=0, exp=0, sx={0,0,0,0,0}}
    m.species, m.hp, m.boxlv, m.status, m.t1, m.t2, m.catch = string.unpack(">BI2BBBBB", r); m.moves = {r:byte(9, 12)}
    m.dv, m.level, m.maxhp, m.atk, m.def, m.spe, m.spc = string.unpack(">I2BI2I2I2I2I2", r, 13); m.pp = {r:byte(26, 29)}; return m end
  function G1.mon(side, slot) if iswild(side) then return wildmon() end; local a, nk = at(side, slot); local r = bytes(a, 44); local m = {raw=r, nick=d1(bytes(nk, 11))}
    m.species, m.hp, m.boxlv, m.status, m.t1, m.t2, m.catch = string.unpack(">BI2BBBBB", r); m.moves = {r:byte(9, 12)}
    m.ot, m.exp = string.unpack(">I2I3", r, 13); m.sx = {string.unpack(">I2I2I2I2I2", r, 18)}; m.sx[6] = nil; m.dv = string.unpack(">I2", r, 28)
    m.pp = {r:byte(30, 33)}; m.level, m.maxhp, m.atk, m.def, m.spe, m.spc = string.unpack(">BI2I2I2I2I2", r, 34); return m end
  local function pack(m) return string.pack(">BI2BBBBB", m.species, m.hp, m.level, m.status, m.t1, m.t2, m.catch) .. string.char(table.unpack(m.moves, 1, 4)) ..
    string.pack(">I2I3I2I2I2I2I2I2", m.ot, m.exp, m.sx[1], m.sx[2], m.sx[3], m.sx[4], m.sx[5], m.dv) .. string.char(table.unpack(m.pp, 1, 4)) ..
    string.pack(">BI2I2I2I2I2", m.level, m.maxhp, m.atk, m.def, m.spe, m.spc) end
  local function calc(m) local b = base(m.species); local dv = {m.dv >> 12, (m.dv >> 8) & 15, (m.dv >> 4) & 15, m.dv & 15}
    local hpdv = (dv[1]&1)<<3 | (dv[2]&1)<<2 | (dv[3]&1)<<1 | (dv[4]&1)
    local function st(k, d) return ((b:byte(k+1) + d)*2 + math.min(255, math.ceil(math.sqrt(m.sx[k])))//4) * m.level // 100 + 5 end
    m.maxhp = st(1, hpdv) + m.level + 5; m.atk, m.def, m.spe, m.spc = st(2, dv[1]), st(3, dv[2]), st(4, dv[3]), st(5, dv[4]); m.t1, m.t2 = b:byte(7, 8) end
  local function put(side, slot, m, nick) local a, nk, cnt = at(side, slot)
    if m.wild then w8(A(0xCFD8), m.species) -- the game catches THIS copy
    else wbytes(a, pack(m)); w8(cnt + slot, m.species); if nick then wbytes(nk, e1(nick, 11)) end end
    if m.wild or r8(A(0xD057)) ~= 0 and r8(side == "enemy" and A(0xCFE8) or 0xCC2F) == slot-1 then local b = side == "enemy" and A(0xCFE5) or A(0xD014) -- live battle copy
      w8(b, m.species); wbytes(b+1, string.pack(">I2", m.hp)); w8(b+4, m.status); w8(b+5, m.t1); w8(b+6, m.t2); wbytes(b+8, string.char(table.unpack(m.moves, 1, 4)))
      w8(b+14, m.level); wbytes(b+15, string.pack(">I2I2I2I2I2", m.maxhp, m.atk, m.def, m.spe, m.spc)); wbytes(b+25, string.char(table.unpack(m.pp, 1, 4))) end end
  function G1.setmon(side, slot, f)
    if not iswild(side) and slot > r8(select(3, at(side, 1))) then error(side .. " slot " .. slot .. " is empty", 2) end
    local m = G1.mon(side, slot); local full, nick = m.hp == m.maxhp, f.nick
    if f.species then if m.nick == sn(m.species) then nick = nick or sn(G1.species(f.species)) end; m.species = G1.species(f.species) end
    if f.level then m.level = f.level end
    if f.species or f.level then m.exp = expat(base(m.species):byte(20), m.level) end
    if f.moves then for i = 1, 4 do if f.moves[i] then m.moves[i] = G1.move(f.moves[i]); m.pp[i] = pp(m.moves[i]) end end end
    if f.ivs then m.dv = math.min(f.ivs, 15) * 0x1111 end
    if f.evs then for i = 1, 5 do m.sx[i] = f.evs[i] or m.sx[i] end end
    if f.shiny then m.dv = 0xFAAA end -- shows up shiny if ever traded to Gen 2
    if f.status then m.status = f.status end
    calc(m); if f.maxstats then m.maxhp, m.atk, m.def, m.spe, m.spc = 999, 999, 999, 999, 999 end
    if type(f.hp) == "number" then m.hp = f.hp elseif f.hp == "max" or f.maxstats or full then m.hp = m.maxhp end; m.hp = math.min(m.hp, m.maxhp)
    put(side, slot, m, nick); return m end
  function G1.givemon(sp, lv, mv, f) f = f or {}; sp = G1.species(sp); local cnt = A(0xD163); local n = r8(cnt); local slot = f.slot or math.min(n+1, 6)
    local b = base(sp); local m = {species=sp, hp=1, level=lv, status=0, t1=0, t2=0, catch=b:byte(9), moves={0,0,0,0}, pp={0,0,0,0},
      ot=string.unpack(">I2", bytes(A(0xD359), 2)), exp=expat(b:byte(20), lv), sx={0,0,0,0,0}, dv=0xFFFF}
    for i, v in ipairs(mv or {"TACKLE"}) do m.moves[i] = G1.move(v); m.pp[i] = pp(m.moves[i]) end
    calc(m); m.hp = m.maxhp; put("party", slot, m, f.nick or sn(sp)); wbytes(A(0xD273) + (slot-1)*11, bytes(A(0xD158), 11))
    if slot > n then w8(cnt, slot); w8(cnt + slot + 1, 0xFF) end; return slot end
  function G1.steal(slot) slot = slot or 1; if not iswild("enemy") and slot > r8(A(0xD89C)) then error("nothing to steal there", 2) end
    local m = G1.mon("enemy", slot); local mv = {}; for i, v in ipairs(m.moves) do if v ~= 0 then mv[i] = v end end; return G1.givemon(m.species, m.level, mv, {nick=not m.wild and m.nick or nil}), sn(m.species) end
  function G1.heal() for s = 1, math.min(r8(A(0xD163)), 6) do local m = G1.mon("party", s); m.hp, m.status = m.maxhp, 0; for i = 1, 4 do m.pp[i] = pp(m.moves[i]) end; put("party", s, m) end end
  function G1.money(n) local a = A(0xD347); if n then n = string.format("%06d", math.min(n, 999999)); for i = 0, 2 do w8(a+i, tonumber(n:sub(i*2+1, i*2+2), 16)) end end
    local s = ""; for i = 0, 2 do s = s .. string.format("%02x", r8(a+i)) end; return tonumber(s) or 0 end
  function G1.give(what, q) local id, a = G1.item(what), A(0xD31D); local n = r8(a)
    for i = 0, n-1 do if r8(a+1+i*2) == id then w8(a+2+i*2, math.min(q or 1, 99)); return itname(id) end end
    if n >= 20 then error("the bag is full", 2) end
    w8(a+1+n*2, id); w8(a+2+n*2, math.min(q or 1, 99)); w8(a+3+n*2, 0xFF); w8(a, n+1); return itname(id) end
  function G1.badge(n, on) local a = A(0xD356); local v, b = r8(a), 1 << (n-1); if on == nil then return v & b ~= 0 end; w8(a, on and (v | b) or (v & ~b)) end
  function G1.rename(who, t) wbytes(A(who == "rival" and 0xD34A or 0xD158), e1(t, 8)) end
  function G1.noclip(on) romundo("noclip"); if on then rombytes(P.land, "\xA7\xC9", "noclip"); rombytes(P.water, "\xA7\xC9", "noclip") end end
  function G1.warptick(t) if r8(A(0xD35E)) == t[1] then return true end; w8(A(0xD365), t[1]); w8(A(0xD42F), t[2] or 0) end
  function G1.fakefly(town) -- land in any town (map 0 to 10) from anywhere, no HM needed
    if town < 0 or town > 10 then error("fakefly only knows towns: maps 0 to 10", 2) end
    w8(A(0xD71A), town); w8(A(0xD732), r8(A(0xD732)) | 0x0C); held = 1 << KEYS.DOWN; wait(8); held = 0; wait(8) end
  function G1.rewire(map, warpid) -- every door and teleport pad on this map now leads to `map`, arriving at its warp number `warpid` (from 0)
    local n = r8(A(0xD3AE)); if n < 1 or n > 32 then error("implausible door count " .. n .. "; the map isn't loaded", 2) end
    for i = 0, n-1 do local e = A(0xD3AF) + i*4; w8(e+2, warpid or 0); w8(e+3, map) end; return n end
  local FC = {[0]="down", [4]="up", [8]="left", [12]="right"}
  function G1.npcs() local t = {}; for i = 1, 15 do local a, b = 0xC100 + i*16, 0xC200 + i*16
    if r8(a) ~= 0 and r8(a+2) ~= 0xFF then t[#t+1] = {i=i, gfx=r8(a), x=r8(b+5)-4, y=r8(b+4)-4} end end; return t end
  function G1.infront() local d = ({[0]={0,1}, [4]={0,-1}, [8]={-1,0}, [12]={1,0}})[r8(0xC109)]; if not d then return end; local x, y = r8(A(0xD362)), r8(A(0xD361))
    for reach = 1, 2 do for _, n in ipairs(G1.npcs()) do if n.x == x + d[1]*reach and n.y == y + d[2]*reach then return n.i end end end end
  function G1.vanish(i) if not i then error("nobody there to vanish; pick a number from npcs()", 2) end; w8(0xC100 + i*16, 0); w8(0xC200 + i*16 + 4, 0xFF); w8(0xC200 + i*16 + 5, 0xFF) end -- until the map reloads
  function G1.state() local o = {}; local function add(...) o[#o+1] = string.format(...) end; local b, bd = r8(A(0xD057)), 0
    if r8(A(0xD163)) == 0 and r8(A(0xD35E)) + r8(A(0xD361)) + r8(A(0xD362)) == 0 then return "mode=title/intro (no save loaded yet; press Start, take a screenshot)" end
    for i = 1, 8 do if G1.badge(i) then bd = bd+1 end end
    add("mode=%s map=%d pos=%d,%d facing=%s money=%d badges=%d", (b == 1 or b == 2) and "BATTLE" or b == 255 and "lost battle" or "overworld/menu", r8(A(0xD35E)), r8(A(0xD362)), r8(A(0xD361)), FC[r8(0xC109)] or "?", G1.money(), bd)
    for s = 1, math.min(r8(A(0xD163)), 6) do local m, mv = G1.mon("party", s), {}
      for i = 1, 4 do if m.moves[i] > 0 then mv[#mv+1] = mn(m.moves[i]) .. ":" .. (m.pp[i] & 63) end end
      add("party%d %s(%s) L%d %d/%dhp st=%d [%s]", s, m.nick, sn(m.species), m.level, m.hp, m.maxhp, m.status, table.concat(mv, " ")) end
    if b == 1 or b == 2 then local e = A(0xCFE5); add("battle=%s foe %s L%d %d/%dhp", b == 2 and "TRAINER" or "wild", sn(r8(e)), r8(e+14), string.unpack(">I2", bytes(e+1, 2)), (string.unpack(">I2", bytes(e+15, 2))))
    else local t = G1.npcs(); for i, n in ipairs(t) do t[i] = string.format("#%d gfx%d@%d,%d", n.i, n.gfx, n.x, n.y) end; if #t > 0 then add("npcs %s", table.concat(t, "  ")) end end
    return table.concat(o, "\n") end
  G1.sname, G1.mname, G1.iname, G1.dec, G1.enc = sn, mn, itname, d1, e1
end

---------------------------------------------------------------- Gold / Silver / Crystal: status only, the hacks are in lib/
G2 = {}
do
  local function p(name, crystal) local c = crystal; return {gen=2, name=name, crystal=c,
    count=c and 0xDCD7 or 0xDA22, mon1=c and 0xDCDF or 0xDA2A, nicks=c and 0xDE41 or 0xDB8C, money=c and 0xD84E or 0xD573, badges=c and 0xD857 or 0xD57C,
    group=c and 0xDCB5 or 0xDA00, battle=c and 0xD22D or 0xD116, foe=c and 0xD206 or 0xD0EF, foehp=c and 0xD216 or 0xD0FF, foelv=c and 0xD213 or 0xD0FC, names=c and 0x14*0x4000 + 0x3384 or 0x6C*0x4000 + 0xB74} end
  G2.profiles = {["POKEMON_GLD"]=p("Gold (US)"), ["POKEMON_SLV"]=p("Silver (US)"), ["PM_CRYSTAL"]=p("Crystal (US)", true)}
  function G2.sname(i) return (i >= 1 and i <= 251) and G1.dec(romread(P.names + (i-1)*10, 10)) or "?" end
  function G2.state() local o = {}; local function add(...) o[#o+1] = string.format(...) end
    if P.crystal then for _ = 1, 30 do if r8(0xFF70) & 7 <= 1 then break end; wait(1) end end -- Crystal swaps work RAM banks; wait for the right one
    local b, bd = r8(P.battle), 0; for i = 0, 1 do local v = r8(P.badges + i); while v > 0 do bd = bd + (v & 1); v = v >> 1 end end
    add("mode=%s map=%d.%d pos=%d,%d money=%d badges=%d", b == 1 and "BATTLE wild" or b == 2 and "BATTLE trainer" or "overworld/menu", r8(P.group), r8(P.group+1), r8(P.group+3), r8(P.group+2),
      (string.unpack(">I3", bytes(P.money, 3))), bd)
    for s = 1, math.min(r8(P.count), 6) do local r = bytes(P.mon1 + (s-1)*48, 48); local hp, mx = string.unpack(">I2I2", r, 35)
      add("party%d %s(%s) L%d %d/%dhp st=%d moves %d,%d,%d,%d", s, G1.dec(bytes(P.nicks + (s-1)*11, 11)), G2.sname(r:byte(1)), r:byte(32), hp, mx, r:byte(33), r:byte(3, 6)) end
    if b == 1 or b == 2 then add("foe %s L%d %d/%dhp", G2.sname(r8(P.foe)), r8(P.foelv), string.unpack(">I2I2", bytes(P.foehp, 4))) end
    return table.concat(o, "\n") end
end

---------------------------------------------------------------- input, speech, files
local function mask(keys) local m = 0; for k in tostring(keys):gmatch("[%w]+") do
  m = m | (1 << (KEYS[k:upper()] or error("unknown button " .. k, 3))) end; return m end
local function press(keys, hold, gap) held = mask(keys); wait(hold or 4); held = 0; wait(gap or 8) end
local function mash(keys, times, gap) for _ = 1, times do press(keys, 4, gap or 12) end end
-- x, y, map id, battle flag: whatever this game calls them. nil when the game has no profile.
local function where()
  if not P then return end
  if P.gen == 1 then local d = P.d; return r8(0xD362+d), r8(0xD361+d), r8(0xD35E+d), r8(0xD057+d) end
  if P.gen == 2 then if P.crystal then for _ = 1, 30 do if r8(0xFF70) & 7 <= 1 then break end; wait(1) end end
    local g = P.group; return r8(g+3), r8(g+2), r8(g)*256 + r8(g+1), r8(P.battle) end
  local s = r32(RAM.sb1); local x, y = string.unpack("<i2i2", bytes(s, 4))
  return x, y, r8(s+4)*256 + r8(s+5), (r32(RAM.main+4) & ~1) == P.battle and 1 or 0
end
-- One tile at a time, checked against the real position: a first press often only TURNS the player, and blind holds
-- come up short or overshoot. Returns tiles walked and why it stopped: "ok", "blocked", "battle" or "new map".
local function walk(dir, tiles, run)
  tiles = tiles or 1; local keys, hold = mask(run and (dir .. "+B") or dir), run and 8 or 16
  local x, y, map, fight = where()
  if not x then held = keys; wait(hold * tiles); held = 0; wait(8); return tiles, "unchecked" end
  if fight ~= 0 then return 0, "battle" end
  if P.gen == 1 and r8(0xD700 + P.d) == 1 then hold = 8 end -- the bike covers two tiles in the time of one
  local done, tries = 0, 0
  while done < tiles do
    held = keys; wait(hold); held = 0
    local nx, ny, nm, nf
    for _ = 1, 8 do wait(3); nx, ny, nm, nf = where(); if nx ~= x or ny ~= y or nm ~= map or nf ~= 0 then break end end -- let the step finish
    wait(4)
    if nf ~= 0 then return done, "battle" end
    if nm ~= map then return done + 1, "new map" end
    local d = math.abs(nx - x) + math.abs(ny - y)
    if d > 0 then done, tries, x, y = done + d, 0, nx, ny
    else tries = tries + 1
      if tries == 3 then if tiles > 1 then print(string.format("walk %s: blocked after %d of %d tiles", dir, done, tiles)) end; return done, "blocked" end
    end
  end
  return done, "ok"
end
local function safe(n) n = tostring(n):gsub("[^%w_%-]", "_"); return n end
local buf
local function say(t)
  t = tostring(t):gsub("[\r\n]+", " ")
  pcall(main, function() if not buf then buf = console:createBuffer("Live commentary") end; buf:print(t .. "\n") end)
  local f = io.open(ROOT .. "voice/say.log", "a"); if f then f:write(t, "\n"); f:close() end
end
local function shot(n) local p = ROOT .. "shots/" .. safe(n or "now") .. ".png"; main(function() emu:screenshot(p) end); return p end
local function statefile(n) return ROOT .. "states/" .. safe(title()) .. "-" .. safe(n) .. ".ss" end -- states belong to one game
local function save(n) local p = statefile(n); if not main(function() return emu:saveStateFile(p) end) then error("save state failed", 2) end; return n end
local function loadst(n) local p = statefile(n)
  local f = io.open(p, "rb"); if not f then error("no save state called " .. n, 2) end; f:close(); main(function() return emu:loadStateFile(p) end); held = 0; return n end

local ENV
local function use(n) local p = ROOT .. "lib/" .. safe(n) .. ".lua"; local f = io.open(p, "rb"); if not f then error("no lib/" .. n .. ".lua", 2) end
  local s = f:read("a"); f:close(); local c, e = load(s, "@lib/" .. n, "t", ENV); if not c then error(e, 2) end; return c() end
local function base()
  local t = {r8=r8, r16=r16, r32=r32, w8=w8, w16=w16, w32=w32, bytes=bytes, wbytes=wbytes, rom8=rom8, rom16=rom16, rom32=rom32,
    rombytes=rombytes, romread=romread, romundo=romundo, freeze=freeze, thaw=thaw, every=every,
    state=function() local t = state(); local e = {}; for k in pairs(hooks) do e[#e+1] = k end
      return #e > 0 and t .. "\nrunning effects: " .. table.concat(e, ", ") or t end, mon=mon, setmon=setmon, givemon=givemon, steal=steal,
    heal=heal, rename=rename, money=money, give=give, flag=flag, badge=badge, weather=weather, noclip=noclip, doorwarp=doorwarp, npcs=npcs, infront=infront, where=where,
    vanish=vanish, wear=wear, become=become, species=species, move=move, item=item, sname=sname, mname=mname, iname=iname,
    dec=dec, enc=enc, wait=wait, press=press, mash=mash, walk=walk, say=say, shot=shot, save=save, restore=loadst, use=use, RAM=RAM,
    ROM=function() return P end, title=title, frame=frameno,
    string=string, table=table, math=math, pairs=pairs, ipairs=ipairs, tostring=tostring, tonumber=tonumber, type=type,
    pcall=pcall, error=error, assert=assert, select=select, next=next}
  if P and P.gen == 1 then
    for k, v in pairs(G1) do if type(v) == "function" and k ~= "warptick" then t[k] = v end end
    t.doorwarp = function(map, warpid) warpto = map and {map, warpid} or nil end -- arm it indoors, then leave by the front door
  end
  if P and P.gen == 2 then t.sname, t.dec, t.enc = G2.sname, G1.dec, G1.enc end
  return t
end

---------------------------------------------------------------- runner
local job, tick, ready
local function finish(id, ok, text)
  local tmp, final = OUT .. id .. ".tmp", OUT .. id .. ".txt"
  local f = io.open(tmp, "w"); if not f then return end
  f:write(ok and "OK\n" or "ERROR\n", text); f:close(); os.rename(tmp, final)
end
local function start(src)
  local id, out = src:match("^%-%- id:(%w+)"), {}
  if not id then return end
  ENV = base(); ENV._G = ENV
  local function show(...) local t = table.pack(...); for i = 1, t.n do t[i] = tostring(t[i]) end; out[#out+1] = table.concat(t, " ") end
  ENV.print, print = show, show
  local fn, err = load(src, "=beat", "t", ENV)
  if not fn then finish(id, false, err); return end
  job = {id=id, out=out, co=coroutine.create(fn)}
end
local function step()
  if not ready then ready, GBA = true, emu:platform() == 0
    local rev = isgba() and r8(0x080000BC) or 0
    if isgba() then P = PROFILES[bytes(0x080000AC, 4) .. rev]
      if P and sname(1) ~= "BULBASAUR" then P = nil end -- a hack or another language: tables have moved
    else local t = bytes(0x134, 16):gsub("%z.*", ""); P = G1.profiles[t:sub(1, 14)]
      if P and G1.sname(1) ~= "RHYDON" then P = nil end
      if not P then P = G2.profiles[t:sub(1, 11)] or G2.profiles[t:sub(1, 10)]
        if P and G2.sname(1) ~= "BULBASAUR" then P = nil end end
    end
    math.randomseed(os.time())
    console:log("[god] " .. (P and P.name or (emu:getGameTitle() .. " (raw memory mode)")) .. " ready. Folder: " .. ROOT)
  end
  tick = (tick or 0) + 1
  if warpto and P.gen == 1 then if G1.warptick(warpto) then warpto = nil end
  elseif warpto then
    local sb1 = r32(RAM.sb1)
    if r8(sb1+4) == warpto[1] and r8(sb1+5) == warpto[2] then warpto = nil
    else w16(RAM.warp, warpto[1] | (warpto[2] << 8)); w8(RAM.warp+2, 0); w16(RAM.warp+4, 0xFFFF); w16(RAM.warp+6, 0xFFFF) end
  end
  for _, z in pairs(frozen) do if z[2] == 8 then w8(z[1], z[3]) elseif z[2] == 16 then w16(z[1], z[3]) else w32(z[1], z[3]) end end
  for name, fn in pairs(hooks) do local ok, err = pcall(fn)
    if not ok then hooks[name] = nil; console:error("[god] effect " .. name .. " stopped: " .. tostring(err)) end end
  if job then
    local ok, err = coroutine.resume(job.co)
    while ok and type(err) == "function" do ok, err = coroutine.resume(job.co, pcall(err)) end
    if not ok then held = 0; finish(job.id, false, table.concat(job.out, "\n") .. "\n" .. tostring(err)); job = nil
    elseif coroutine.status(job.co) == "dead" then held = 0; finish(job.id, true, table.concat(job.out, "\n")); job = nil end
    emu:setKeys(held)
  elseif tick % 3 == 0 then
    local f = io.open(IN, "rb")
    if f then local s = f:read("a"); f:close(); os.remove(IN); start(s) end
  end
end
callbacks:add("frame", function()
  local ok, err = pcall(step); if not ok then console:error("[god] " .. tostring(err)) end
end)
callbacks:add("start", function() ready = nil; undo = {}; frozen = {}; hooks = {}; warpto = nil end)
console:log("[god] loaded, waiting for the game to run")

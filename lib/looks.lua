-- LOOKS: change how anyone looks in Red, Blue, Yellow, Gold, Silver and Crystal. use("looks")
--   costume("robot")            the player wears a drawn costume           costume() takes it off
--   costume("rocket")           the player borrows an in-game character's body, copied from YOUR ROM while it runs
--   recast("oak", "pumpkin")    someone else gets a new look
--   battleback("rocket")        your active Pokemon's back picture becomes that character (Gen 2, call once per turn)
--   looks()                     lists everything available
-- New overworld looks appear after the next map change: walk through any door. In FireRed/LeafGreen use become() and skin files.
-- Every drawing below is an original 16x16 picture: . see-through, 1 light, 2 middle, 3 dark. Add your own the same way.
local D = {}
D.bee = {
"..3..........3..",
"...3...33...3...",
"....3.3113.3....",
"..333311113333..",
".31113333331113.",
".31113222231113.",
"..3332323232333.",
"...3222222223...",
"..322333333223..",
"..322222222223..",
"..323333333323..",
"..322222222223..",
"...3233333323...",
"....32222223....",
".....333333.....",
".......33.......",
}
D.devil = {
"..33........33..",
"..323......323..",
"...3233333323...",
"...3222222223...",
"..322222222223..",
"..321132231123..",
"..321332233123..",
"..322222222223..",
"..322313313223..",
"...3223333223...",
"....32222223....",
"...3322222233...",
"..32.322223.23..",
"..3..322223..3..",
".....33..33...33",
".....33..33..33.",
}
D.duck = {
"................",
".....333333.....",
"....31111113....",
"...3111111113...",
"...3113111313...",
"...3113111313...",
"..332222111113..",
".32222223111113.",
"..333333111113..",
"...31111111113..",
"..3111111111113.",
".311111111111113",
".311111111111113",
"..3111111111113.",
"...33333333333..",
"................",
}
D.ghost = {
"................",
"......3333......",
"....33111133....",
"...3111111113...",
"..311111111113..",
"..313311113313..",
"..313311113313..",
"..311111111113..",
"..311112211113..",
"..311112211113..",
"..311111111113..",
"..311111111113..",
"..311111111113..",
"..311311311313..",
"..33.33.33.33...",
"................",
}
D.gift = {
"......3..3......",
".....323323.....",
"......3223......",
"..333333333333..",
"..311112211113..",
"..311112211113..",
"..333333333333..",
"..322223322223..",
"..311112211113..",
"..311112211113..",
"..322222222223..",
"..311112211113..",
"..311112211113..",
"..311112211113..",
"..333333333333..",
"................",
}
D.hacker = {
".....333333.....",
"...3322222233...",
"..322222222223..",
"..322333333223..",
"..323111111323..",
"..323131131323..",
"..323111111323..",
"..322333333223..",
"...3222222223...",
"..33333333333...",
".3211111111123..",
".3213333333123..",
".3213111113123..",
"..33333333333...",
"....322..223....",
"....333..333....",
}
D.milk = {
"......3333......",
".....311113.....",
"....31111113....",
"...3111111113...",
"..333333333333..",
"..311111111113..",
"..313311113313..",
"..311111111113..",
"..311322223113..",
"..312222222213..",
"..312233332213..",
"..312222222213..",
"..311111111113..",
"..333333333333..",
"....33....33....",
"....33....33....",
}
D.mushroom = {
".....333333.....",
"...3311221133...",
"..311221122113..",
".31122111122113.",
".31111111111113.",
"3333333333333333",
"....31111113....",
"....31311313....",
"....31111113....",
"....31133113....",
"....31111113....",
"...3311111133...",
"..3.31111113.3..",
"....31111113....",
"....333..333....",
"....33....33....",
}
D.plant = {
"......3..3......",
"....3.32.23.3...",
"...323.22.323...",
"....3322223.....",
"......3223......",
"...3333333333...",
"..311111111113..",
"..313311113313..",
"..311111111113..",
"..311322223113..",
"..311133331113..",
"...3111111113...",
"...3222222223...",
"....32222223....",
"....33333333....",
"................",
}
D.pumpkin = {
".......33.......",
"......3223......",
"....33333333....",
"..331111111133..",
".31111111111113.",
".31331111113313.",
"3113331111333113",
"3111111331111113",
"3111111111111113",
"3113111111113113",
"3111333333331113",
".31113333331113.",
".31111111111113.",
"..331111111133..",
"....33333333....",
"................",
}
D.robot = {
".......33.......",
".......22.......",
".......33.......",
"...3333333333...",
"..311111111113..",
"..313333333313..",
"..313223322313..",
"..313333333313..",
"..313322223313..",
"..311111111113..",
"...3333333333...",
"....32222223....",
"..3322222222233.",
"..3.32222223.3..",
"....33....33....",
"....33....33....",
}
D.santa = {
"..........3311..",
"......33332211..",
".....3222222233.",
"....322222222.3.",
"...31111111111..",
"...3.1.3..3.1...",
"...31111221113..",
"...31111111113..",
"..3111111111113.",
"..3222111111223.",
".322222111222223",
".322333333332223",
".322331221332223",
"..3222222222223.",
"...3333..3333...",
"...3333..3333...",
}
D.snowman = {
".....333333.....",
".....333333.....",
"....33333333....",
".....311113.....",
"....31311311....",
"....31112113....",
".....322223.....",
"...3311111133...",
"..3.31113113.3..",
".3..31111113..3.",
"...3111311113...",
"..311111111113..",
"..311113111113..",
"..311111111113..",
"...3111111113...",
"....33333333....",
}
D.toaster = {
"...3333..3333...",
"...3223..3223...",
"...3223..3223...",
".33333333333333.",
"3111111111111113",
"3111111111111113",
"3133333333333313",
"3111111111111113",
"3111111111111113",
"3113311111111113",
"3113311111111133",
"3111111111111133",
"3111111111111113",
".33333333333333.",
"..33........33..",
"................",
}
D.tree = {
".......33.......",
"......3113......",
".......33.......",
"......3223......",
".....322223.....",
"....32123223....",
".....322223.....",
"....32222123....",
"...3221222223...",
"....32222223....",
"...3222212223...",
"..322122222123..",
".33333333333333.",
"......3113......",
"......3113......",
".....333333.....",
}
D.tv = {
"....3......3....",
".....3....3.....",
"......3..3......",
".33333333333333.",
".31111111111113.",
".31333333333313.",
".31322332233313.",
".31333333333313.",
".31332222223313.",
".31333333333313.",
".31111111111113.",
".33333333333333.",
".....322223.....",
"....32222223....",
"....32....23....",
"....33....33....",
}
D.villain = {
".....333333.....",
"....33333333....",
"...3333333333...",
"...3311111133...",
"...3131111313...",
"...3111111113...",
"....31111113....",
"..333333333333..",
".33313333133333.",
".33311331133333.",
"13331311313333.1",
"13331333313333.1",
"..333333333333..",
"...3333333333...",
"...333....333...",
"..1111....1111..",
}

-- Where each game keeps its characters: file offset in the ROM, 6 frames of 64 bytes each.
local CAST = {
  redblue = {player=0x14180, rocket=0x16340, giovanni=0x161C0, oak=0x14480, rival=0x14300, lance=0x16C40, agatha=0x17240,
    channeler=0x164C0, gambler=0x15080, girl=0x14C00, scientist=0x10000, hiker=0x15500, nerd=0x15200, koga=0x10F00},
  yellow = {player=0x14571, rocket=0x16731, giovanni=0x165B1, oak=0x14871, rival=0x146F1, lance=0x17031, agatha=0x17631,
    channeler=0x168B1, gambler=0x15471, girl=0x14FF1, scientist=0x12365, hiker=0x158F1, nerd=0x155F1, koga=0x132A5},
  johto = {player=0xC0000, rocket=0xC4B00, rocketgirl=0xC4C80, rival=0xC03C0, oak=0xC0540, lance=0xC2940, elm=0xC15C0,
    scientist=0xC54C0, sage=0xC57C0, gramps=0xC4300, nerd=0xC3CC0, kimono=0xC5640, clair=0xC2280, morty=0xC1C80, pryce=0xC2100},
}
local P = ROM()
if not P or P.gen == 3 then error("looks.lua is for Gen 1 and Gen 2. In FireRed/LeafGreen use become(id) or a skin file", 0) end
local WHO = P.gen == 2 and CAST.johto or P.y and CAST.yellow or CAST.redblue
local function player() if P.crystal and r8(0xD472) & 1 == 1 then return 0xC7A40 end; return WHO.player end
local function keys(t) local o = {}; for k in pairs(t) do o[#o+1] = k end; table.sort(o); return table.concat(o, " ") end
local function drawn() return keys(D) end
function looks() return "drawn: " .. drawn() .. "\nborrowed: " .. keys(WHO) end
local function original(who) return romread(WHO[who], 384, true) end -- how the cartridge drew them, whatever they wear now
-- a name -> 16 rows of 16 pixels, facing the camera
local function rows(name)
  if D[name] then return D[name] end
  if not WHO[name] then error("no look called " .. name .. "\n" .. looks(), 3) end
  local s, f = original(name), {}
  for y = 0, 15 do local r = ""
    for x = 0, 15 do local at = ((y // 8) * 2 + x // 8) * 16 + (y % 8) * 2; local bit = 7 - x % 8
      local v = ((s:byte(at + 1) >> bit) & 1) | ((s:byte(at + 2) >> bit) & 1) << 1
      r = r .. (v == 0 and "." or tostring(v)) end
    f[y + 1] = r end
  return f
end
local function enc(f)
  for i, r in ipairs(f) do if #r ~= 16 then error("row " .. i .. " is " .. #r .. " wide") end end
  local out = {}
  for ty = 0, 1 do for tx = 0, 1 do for y = 0, 7 do
    local lo, hi = 0, 0; local row = f[ty*8 + y + 1]
    for x = 0, 7 do local c = row:sub(tx*8 + x + 1, tx*8 + x + 1)
      local v = (c == "1" and 1) or (c == "2" and 2) or (c == "3" and 3) or 0
      lo = lo | ((v & 1) << (7 - x)); hi = hi | (((v >> 1) & 1) << (7 - x)) end
    out[#out+1] = string.char(lo, hi) end end end
  return table.concat(out)
end
-- back view: wipe the face rows to body colour; left view: shift the face left by 1
local function backof(f) local o = {}; for i, r in ipairs(f) do o[i] = r end
  for i = 6, 11 do o[i] = o[i]:gsub("(3)([12]+)(3)", function(a, b, c) return a .. string.rep(b:sub(1, 1), #b) .. c end, 1) end; return o end
local function leftof(f) local o = {}; for i, r in ipairs(f) do o[i] = r:sub(2) .. "." end; return o end
local function bob(f) local o = {}; for i = 2, 16 do o[i-1] = f[i] end; o[16] = "................"; return o end
-- backpic(name, vaddr, colmajor): paint a costume or borrowed character 3x scaled (48x48 = 6x6 tiles) straight into VRAM, e.g. the player's
-- battle back picture. Gen 2 pics are column-major (tile order goes down each column). Lasts until the game reloads those tiles.
function backpic(name, vaddr, rowmajor)
  local f = rows(name)
  local function px(x, y) local c = f[math.floor(y / 3) + 1]:sub(math.floor(x / 3) + 1, math.floor(x / 3) + 1)
    return (c == "1" and 1) or (c == "2" and 2) or (c == "3" and 3) or 0 end
  local out = {}
  for a = 0, 5 do for b = 0, 5 do
    local tx, ty = a, b; if rowmajor then tx, ty = b, a end
    for y = 0, 7 do local lo, hi = 0, 0
      for x = 0, 7 do local v = px(tx * 8 + x, ty * 8 + y); lo = lo | ((v & 1) << (7 - x)); hi = hi | (((v >> 1) & 1) << (7 - x)) end
      out[#out+1] = string.char(lo, hi) end
  end end
  wbytes(vaddr, table.concat(out))
end
-- dress(name, addr, frames): frames = 6 (walking NPC, 0x180 bytes, default) or 3 (static NPC, 0xC0 bytes).
-- CHECK the gap to the next SpriteGFX label first: 0xC0 gap means 3 frames, or you overwrite the next character.
function dress(name, addr, frames, tag)
  local f = D[name]; if not f then error("no drawn costume called " .. name .. ". Drawn: " .. drawn(), 2) end
  local a, b, c = f, backof(f), leftof(f)
  local data = enc(a) .. enc(b) .. enc(c)
  if (frames or 6) == 6 then data = data .. enc(bob(a)) .. enc(bob(b)) .. enc(bob(c)) end
  rombytes(addr, data, tag or "looks")
end

local function put(name, addr, tag)
  if D[name] then dress(name, addr, 6, tag) elseif WHO[name] then rombytes(addr, original(name), tag)
  else error("no look called " .. name .. "\n" .. looks(), 3) end
end
-- the player's new body. In Crystal it is also written straight to video memory, so it shows at once.
function costume(name)
  romundo("costume"); if not name then return "costume off after the next door" end
  put(name, player(), "costume")
  if P.crystal then local v = r8(0xFF4F); w8(0xFF4F, 1); wbytes(0x8000, romread(player(), 384)); w8(0xFF4F, v) end
  return "wearing " .. name .. " from the next door on"
end
function recast(who, name)
  if not WHO[who] then error("nobody called " .. who .. "\n" .. looks(), 2) end
  romundo("cast_" .. who); if name then put(name, WHO[who], "cast_" .. who) end
  return who .. " changes after the next door"
end
-- The player's side of a Gen 2 battle: paints over the back picture of the Pokemon you have out.
-- Name a Pokemon after yourself, call battleback("rocket"), and you ARE the Pokemon.
function battleback(name) if P.gen ~= 2 then error("battleback works in Gold, Silver and Crystal", 2) end
  for _ = 1, 3 do backpic(name, 0x9310); wait(2) end end

if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- Music shuffle for Red/Blue: unique random track per town and gym.
-- MapSongBanks = ROM 0xC04D, 2 bytes per map id: (music id, bank). id = (header - 0x4000)/3.
local POOL = {
  {0xBA,2,"Pallet"},{0xBD,2,"PokeCenter"},{0xC0,2,"Gym"},{0xC3,2,"Cities1"},{0xC7,2,"Cities2"},{0xCA,2,"Celadon"},
  {0xCD,2,"Cinnabar"},{0xD0,2,"Vermilion"},{0xD8,2,"SS Anne"},{0xDB,2,"Meet Oak"},{0xDE,2,"Meet Rival"},
  {0xE1,2,"Museum Guy"},{0xE5,2,"Safari Zone"},{0xEB,2,"Routes1"},{0xEF,2,"Routes2"},{0xF3,2,"Routes3"},{0xF7,2,"Routes4"},
  {0xFB,2,"Indigo Plateau"},
  {0xC3,0x1F,"Title Screen"},{0xC7,0x1F,"Credits"},{0xCA,0x1F,"Hall of Fame"},{0xCD,0x1F,"Oak's Lab"},{0xD2,0x1F,"Bike"},
  {0xD6,0x1F,"Surfing"},{0xD9,0x1F,"Game Corner"},{0xE4,0x1F,"Dungeon2"},{0xE8,0x1F,"Dungeon3"},{0xEC,0x1F,"Cinnabar Mansion"},
  {0xF0,0x1F,"Pokemon Tower"},{0xF3,0x1F,"Silph Co"},{0xF6,0x1F,"Meet Evil Trainer"},{0xF9,0x1F,"Meet Female Trainer"},{0xFC,0x1F,"Meet Male Trainer"},
}
local MAPS = {
  {0,"Pallet Town"},{1,"Viridian City"},{2,"Pewter City"},{3,"Cerulean City"},{4,"Lavender Town"},{5,"Vermilion City"},
  {6,"Celadon City"},{7,"Fuchsia City"},{8,"Cinnabar Island"},{9,"Indigo Plateau"},{10,"Saffron City"},
  {45,"Viridian Gym"},{65,"Cerulean Gym"},{92,"Vermilion Gym"},{54,"Pewter Gym"},{134,"Celadon Gym"},{157,"Fuchsia Gym"},{166,"Cinnabar Gym"},{178,"Saffron Gym"},
}
function shufflemusic(seed)
  math.randomseed(seed or 2026)
  local pool = {}; for i, v in ipairs(POOL) do pool[i] = v end
  for i = #pool, 2, -1 do local j = math.random(i); pool[i], pool[j] = pool[j], pool[i] end
  local out = {}
  for i, m in ipairs(MAPS) do local s = pool[i]
    rombytes(0xC04D + m[1]*2, string.char(s[1], s[2]), "music")
    out[#out+1] = m[2] .. "=" .. s[3] end
  return table.concat(out, ", ")
end

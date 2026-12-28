if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- red_kit: battle control and scene changes for Red/Blue. use("red_kit")

-- 1. Is the battle FIGHT/PKMN/ITEM/RUN menu on screen? (tilemap 0xC3A0, 20 wide)
--    Lesson: mashing A answers YES to "forget a move?". Only press A when this is true.
function menuup()
  local want = {0x85, 0x88, 0x86, 0x87, 0x93} -- F I G H T
  for row = 12, 17 do local base = 0xC3A0 + row * 20
    for col = 0, 15 do local ok = true
      for k = 1, 5 do if r8(base + col + k - 1) ~= want[k] then ok = false; break end end
      if ok then return true end end end
  return false
end

-- 2. Safe attack: B clears text (B says NO to learn/switch prompts), A only when the menu is up.
--    Moves are picked with Down presses from the top. Never write the cursor bytes: that corrupted a battle.
function safeattack(slot, tries)
  for t = 1, (tries or 40) do
    if r8(0xD057) == 0 then return "over" end
    if menuup() then
      press("A", 8, 50); wait(10)
      -- the move cursor remembers the last move used (wPlayerMoveListIndex 0xCC2E): READ it, move the difference
      local cur = r8(0xCC2E); if cur > 3 then cur = 0 end
      local d = (slot - 1) - cur
      for i = 1, math.abs(d) do press(d > 0 and "Down" or "Up", 6, 20) end
      press("A", 8, 60); wait(60)
      return "attacked"
    end
    press("B", 8, 30)
  end
  return "no menu"
end
-- battle(pick, turns): pick(enemySpecies) -> move slot. Returns when the battle ends.
function battle(pick, turns)
  for t = 1, (turns or 20) do
    local r = safeattack(pick(r8(0xCFE5)))
    if r == "over" then for i = 1, 6 do press("B", 8, 40) end; return "over" end
  end
  return "still fighting"
end

-- 3. Bag: move an item to the top (Master Ball id 0x01) so the ITEM menu opens on it.
function itemtop(id)
  local n = r8(0xD31D)
  for i = 0, n - 1 do if r8(0xD31E + i*2) == id then
    local a, q = r8(0xD31E), r8(0xD31F)
    w8(0xD31E, id); w8(0xD31F, r8(0xD31E + i*2 + 1)); w8(0xD31E + i*2, a); w8(0xD31E + i*2 + 1, q); return true end end
  return false
end

-- 4. Catch a TRAINER's Pokemon: flip the battle type to wild (1) just before throwing.
--    In the Champion fight this ENDED the battle and the game counted it as a WIN (the Hall of Fame played).
--    Use it as a finisher, not mid-fight. Party full -> it goes to the PC box.
function wildball() w8(0xD057, 1) end

-- 5. Set every move to one move (Metronome = 0x76) for both sides, including the active battlers.
--    setmon fails on MissingNo ("no stats"), so the party is written raw.
function onemove(id)
  for s = 0, r8(0xD163) - 1 do local b = 0xD16B + s*44; for i = 0, 3 do w8(b + 8 + i, id); w8(b + 29 + i, 10) end end
  for s = 0, 5 do local b = 0xD8A4 + s*44; for i = 0, 3 do w8(b + 8 + i, id); w8(b + 29 + i, 10) end end
  for i = 0, 3 do w8(0xD01C + i, id); w8(0xD02D + i, 10); w8(0xCFED + i, id); w8(0xCFFE + i, 10) end
end
function refillpp() for i = 0, 3 do w8(0xD02D + i, 10) end end

-- 6. Reskin an opponent BEFORE entering their room: overworld sprite, battle portrait, room music.
--    Portraits load at battle start (patching mid-battle does nothing). Sprites show after a map load.
--    Trainer pic table 0x39914, 5 bytes per class: entry = 0x39914 + (class-1)*5, first 2 bytes = pic address in bank 0x13.
PIC = {rival1=0x6049, oak=0x615F, giovanni=0x63BE, rocket=0x649F, blaine=0x7150, channeler=0x78A4, agatha=0x7A71, lance=0x7BA2, rival3=0x7623}
CLASS = {giovanni=29, rocket=30, bruno=33, brock=34, misty=35, surge=36, erika=37, koga=38, blaine=39, sabrina=40,
  rival2=42, rival3=43, lorelei=44, agatha=46, lance=47}
SPRITE = {giovanni=0x161C0, lance=0x16C40, agatha=0x17240, blue=0x14300, player=0x14180}
function portrait(class, pic)
  local a = 0x39914 + (CLASS[class] - 1) * 5
  rombytes(a, string.char(PIC[pic] & 0xFF, PIC[pic] >> 8), "pic_" .. class)
end
function roommusic(map, id, bank) rombytes(0xC04D + map * 2, string.char(id, bank), "music") end
-- Song ids: Bike D2/1F, Game Corner D9/1F, Lavender D4/02, Rocket hideout E0/1F, Pokemon Tower F0/1F (see red_music.lua)

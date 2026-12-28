# How the hacking works

Everything the agent does comes down to three things: reading the game's memory, writing it, and patching the ROM while it runs. This guide explains the general method, then gives the addresses for each game. It was put together from full playthroughs, so the warnings are real.

## 1. RAM and ROM

**RAM** is what the game is thinking right now: your position, party, money, the battle on screen. Change it and the change is instant. It is also temporary, because the game rewrites its own memory all the time. Three tools, from gentle to stubborn:

| Tool | Lasts |
|---|---|
| `w8(addr, v)` | until the game writes that spot again |
| `freeze("name", addr, 8, v)` | rewritten every frame until `thaw("name")` |
| `every("name", fn)` | your own function every frame, for anything `freeze` can't express |

**ROM** is the cartridge: maps, sprites, text, music tables, wild Pokémon tables, and the code itself. Real cartridges can't be written, and neither can the emulated ones through the normal route: `w8` on a ROM address silently does nothing. mGBA offers a raw view of the cartridge that does accept writes, which is what `rom8` and `rombytes` use. That is why they work and `w8` doesn't.

- Patches last until the game file is reloaded. Save states don't contain them.
- `romundo("tag")` restores the original bytes, and `romread(addr, n, true)` shows what the cartridge said before you touched it.
- The game reads most ROM data when it *loads* something. A new sprite shows after the next door, a new portrait in the next battle, new music on the next map.

**Game Boy banks.** ROM addresses look like `05:4180`, meaning bank 5, address 4180. The raw view wants a file offset: `bank * 0x4000 + (address - 0x4000)`. So `05:4180` is `0x14180`. Bank 0 addresses are already offsets. FireRed addresses (`0x08......`) go in as they are.

**Crystal swaps RAM banks too.** D000 to DFFF is only what you expect while bank 1 is mapped: check `r8(0xFF70) & 7 <= 1` before you trust it.

## 2. Finding an address

1. `python gm.py sym wPlayerMoney --game red` searches the symbol files of the [pret](https://github.com/pret) disassembly projects. Names starting with `w` are RAM, the rest are mostly ROM.
2. Read it and compare with the screen. If the number doesn't match, stop there.
3. `save()`, change it by one, look at the screen again.
4. Write it down in your notes, and put the working code in `lib/my_*.lua`.

Old GameShark codes are addresses too: `01xxYYZZ` means write `xx` to `ZZYY`.

## 3. The same trick in each generation

Use this to carry a strategy from one game to the next. Find the row, then the column.

| Trick | Red / Blue | Gold / Silver | Crystal | FireRed / LeafGreen |
|---|---|---|---|---|
| Position | X `D362` Y `D361` map `D35E` | X `DA03` Y `DA02` group, map `DA00` | X `DCB8` Y `DCB7` group, map `DCB5` | in SaveBlock1, use `where()` |
| In battle? | `D057`: 1 wild, 2 trainer | `D116` same | `D22D` same | `state()` |
| Party | count `D163`, 44 bytes each from `D16B` | count `DA22`, 48 from `DA2A` | count `DCD7`, 48 from `DCDF` | `0x02024284`, 100 bytes, encrypted |
| Money | `D347`, 3 bytes BCD | `D573`, 3 bytes | `D84E`, 3 bytes | encrypted, use `money()` |
| Badges | `D356` | `D57C`, `D57D` | `D857`, `D858` | flags, use `badge()` |
| Bag | `D31D` | items `D5B7`, balls `D5FC` | items `D892`, balls `D8D7` | use `give()` |
| Walk through walls | patch the collision routine: `noclip()` | pin the 4 neighbour tiles `CEA3` to 0: `gnoclip()` | pin `C2FA`: `gnoclip()` | patch the routine: `noclip()` |
| Go anywhere | `rewire(map, warp)`, `fakefly(town)` | rewrite the map's warp list in ROM | `gwarp(group, map)` | `doorwarp(group, num)` |
| Steal an opponent | `steal()` | copy the 48 bytes from the enemy party | same | `steal()` |
| Random wild Pokémon | freeze `D889` and every second byte: `mystery()` | patch the tables in bank 0A: `chaos_wild()` | `cwild()` | patch `gWildMonHeaders` |
| Player sprite | ROM `0x14180` | ROM `0xC0000` | `0xC0000` boy, `0xC7A40` girl | `become()`, skin files |
| Map music | ROM table `0xC04D`, 2 bytes per map | live: `gmusic(id)` | live: `gmusic(id)` | look up `m4a` with `sym` |
| Colours | four shades, `FF47` | palettes `FF68` to `FF6B` | same | palette buffer `0x020375F8` |
| Battle weather | none | `CBE8`, turns `CBE9` | `C70A`, turns `C70B` | `weather()` |
| Screen as text | `C3A0`, 20 per row | `C3A0` | `C4A0` | take a screenshot |

Yellow is Red/Blue with every `D...` and `CF..` address one byte lower. The built-in helpers handle it; the Red/Blue scripts in `lib/` refuse to run on it.

## 4. Pokémon data

**Gen 1 and 2** are plain bytes, and multi-byte numbers are big-endian (high byte first).
- Red/Blue numbers its Pokémon in a private order, not Pokédex order. Use `species("PIDGEY")`.
- In a wild battle the opponent exists only in the battle copy (`CFE5`), and the game catches a *second* copy of the species (`CFD8`). `setmon("enemy", ...)` writes both.
- In Gold/Silver/Crystal the experience must match the level, or the Pokémon jumps levels after the next fight. `glevel()` does the sums.
- Pokémon stolen in Gen 2 arrive with no moves. Write moves and PP straight after.

**Gen 3** encrypts 48 of the 100 bytes, shuffles them into one of 24 orders and adds a checksum. `mon()` and `setmon()` take care of it. A wrong checksum turns the Pokémon into a Bad Egg.

**Two ways to steal.** `steal()` copies the data and the battle carries on. Or flip the battle flag from trainer to wild just before throwing a Master Ball: you catch it for real, and the battle ends there. Use the second one as a finisher.

## 5. Moving

- The first press often only turns the character. `walk()` holds the button, waits for the step to finish, and checks the position before the next one. If you write your own movement, do the same.
- Pathfinders: `path()` in Red/Blue reads the tiles on screen and avoids doors and people. `gpath()` in Johto learns walls by bumping into them. `gsafe()` reads the next tile before stepping, which spots invisible pits.
- Set text speed to fast before long dialogue: `w8(0xD355, r8(0xD355) & 0xF0 | 1)` in Red/Blue.

**Doors.** Each map has a list of exits: position, which map they lead to, and which of that map's doors you arrive at. In Red/Blue the list sits in RAM at `D3AF`, 4 bytes each. In Gen 2 it is in ROM, and RAM only holds a pointer. Rewrite the destination and any door leads anywhere, teleport pads included. Check the door count first: anything above 32 means the map isn't loaded and you would be patching garbage.

## 6. Looks

A Game Boy overworld character is 16x16 pixels in four shades, 64 bytes a frame, six frames: down, up, left, then the same three walking. Right is left, mirrored. Always check how far away the next sprite is, or you will overwrite someone else.

- **Borrowing** copies one character's bytes over another inside the running ROM. Nothing is stored in this project.
- **Portraits** in Red/Blue: a table at ROM `0x39914`, 5 bytes per trainer class, starting with the picture's address. Point one trainer at another's picture before the battle starts.
- **Back pictures** in Gen 2: paint video memory at `0x9310` during the battle, once per turn. The tiles run down each column.
- **Colours** in Gen 2: write `0x80` to `FF68`, then 64 bytes to `FF69` for the world, and `FF6A`, `FF6B` for characters. The game puts its own colours back, so do it every frame. That is all `theme("fire")` is.

## 7. Battles and menus

- Find the menu on screen before pressing anything. In Red/Blue `menuup()` looks for the word FIGHT in the screen memory, in Johto `gmenu()` looks for the arrow (tile `ED`).
- Cursors remember their last position and wrap around. Red/Blue: menu item `CC26`, list scroll `CC36`, move `CC2E`. Gold: move `CFC7`. Crystal: move `D0D5`. Read them and press the difference. Writing them corrupts the battle.
- `CC26 + CC36` is the real position in a scrolled bag.

## 8. What crashes

| Doing this | Causes |
|---|---|
| Noclip onto a door, or through a building into its door | crash or garbage memory |
| Noclip off the edge of the map | crash |
| Noclip on the spinning floor tiles in Gen 1 | garbled graphics, then a crash |
| Freezing the tile you are standing on in Gold (`CF32`) | crash |
| Vanishing someone in the middle of their scene | the game waits forever |
| Full-screen menus or saving inside a gym you altered | garbled background |
| Leaving a building you entered through a rewired door | may send you nowhere: rewire the way out too |
| Raw glitch species | works, but healing or levelling it may not |

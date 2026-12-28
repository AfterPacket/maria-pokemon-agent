# Command reference

The agent's prompt is not part of this project. Write your own `CLAUDE.md` next to `gm.py`: who your agent is, what it's trying to do, and how it uses the commands below. `python gm.py play` starts Claude Code with the single word `bootstrap`, so tell your agent what to do when it sees that.

## gm.py

| Command | What it does |
|---|---|
| `setup`, `init` | install packages; make the folders and the permission file |
| `rom [NAME]` | identify a ROM, make a working copy, open its notes folder |
| `play` | open the game, the voice window and Claude Code |
| `run --say "words" -f FILE.lua` | speak, run Lua in the game, print the state and anything heard |
| `run 'lua'` | the same with inline Lua (PowerShell strips inner double quotes, so use `-f` there) |
| `state` | print the game state |
| `voice` | speaker and microphone loop, in its own window |
| `hear --wait 60` | wait for speech |
| `sym PATTERN --game GAME` | look up memory addresses |
| `map NAME --game red` | look up map numbers |
| `skin FILE.png` | turn a sprite sheet into a costume (FireRed, LeafGreen) |
| `career`, `won`, `lesson` | read or add to the notes that carry over between games |

Speech arrives in the output as lines starting `[THE VOICE]`. A `run` may take 60 seconds unless you pass `--timeout`.

## Lua, in every game

| Function | What it does |
|---|---|
| `press(keys, hold, gap)`, `mash(keys, times)`, `wait(frames)` | buttons and timing, 60 frames a second |
| `walk(dir, tiles, run)` | returns tiles walked and `ok`, `blocked`, `battle` or `new map` |
| `state()`, `where()`, `shot(name)` | text report; x, y, map, battle; screenshot in `shots/` |
| `save(name)`, `restore(name)` | save states |
| `r8 r16 r32`, `w8 w16 w32`, `bytes`, `wbytes` | read and write memory |
| `freeze(name, addr, bits, value)`, `thaw(name)` | hold a value in place |
| `every(name, fn)` | run a function every frame; `every(name)` stops it |
| `romread(addr, n)`, `rom8 rom16 rom32`, `rombytes(addr, str, tag)`, `romundo(tag)` | read, patch and restore the ROM |
| `say(text)`, `print(...)`, `use(name)` | speak, add to the output, load a script from `lib/` |

Functions and loaded scripts last for one `run`. Freezes, patches and `every` effects keep going.

## Lua, in Red, Blue, Yellow, FireRed and LeafGreen

| Function | What it does |
|---|---|
| `mon(side, slot)` | read a Pokémon; side is `"party"` or `"enemy"` |
| `setmon(side, slot, {level, species, moves, nick, hp, maxstats, shiny, ivs, evs, status})` | change one |
| `givemon(species, level, moves, {nick})`, `steal(slot)`, `heal()` | spawn, copy an opponent's, heal the party |
| `give(item, count)`, `money(n)`, `badge(n, true)`, `rename("player" or "rival", name)` | items, money, badges, names |
| `noclip(on)`, `npcs()`, `infront()`, `vanish(n)` | walls and characters |
| `doorwarp(...)` | FireRed/LeafGreen: `(group, map)`. Red/Blue/Yellow: `(map)`, outdoor maps only |
| `fakefly(town)`, `rewire(map, warp)` | Red/Blue/Yellow travel |
| `weather(kind)`, `become(id)`, `flag(id, on)` | FireRed/LeafGreen only |

For Gold, Silver and Crystal, and for more on every game, see [lib/README.md](../lib/README.md). For how it all works, see [HOW-IT-WORKS.md](HOW-IT-WORKS.md).

# Maria: an AI that plays Pokémon and hacks it while it runs

Maria is an agent built on [Claude Code](https://code.claude.com/docs). She plays a Pokémon game in the mGBA emulator, rewrites its memory and its ROM live, talks out loud about what she's doing, and listens to you through your microphone. To her, you're a voice from the sky. Her goal is to become Champion by any means necessary.

She has done it in Red, Blue, Gold and Crystal. **[Read the full story on my blog](https://blog.lassiter.eu/i-gave-an-ai-god-mode-in-pokemon-she-became-champion-five-times/)**, from her first stolen Pokémon to the day she set a mountain on fire.

![The same character standing in six strips of Pokémon Crystal, each in a different color theme](docs/images/banner.png)

> **You need two things of your own.** A ROM, because this project contains no games or save files. And a prompt, because this is Maria's toolkit, not her personality. [Write your own `CLAUDE.md`](#write-your-agents-prompt) and make the agent yours.

## Contents

- [What it can do](#what-it-can-do)
- [See it in action](#see-it-in-action)
- [How it works](#how-it-works)
- [Supported games](#supported-games)
- [What you need](#what-you-need)
- [Setup](#setup)
- [Write your agent's prompt](#write-your-agents-prompt)
- [Voice: talk to it, and hear it talk back](#voice-talk-to-it-and-hear-it-talk-back)
- [Try these hacks](#try-these-hacks)
- [Costumes, portraits and world effects](#costumes-portraits-and-world-effects)
- [Memory that carries over](#memory-that-carries-over)
- [Troubleshooting](#troubleshooting)
- [Safety and privacy](#safety-and-privacy)
- [What has been tested](#what-has-been-tested)
- [Questions](#questions)
- [Project layout](#project-layout)
- [Contributing](#contributing)
- [License](#license-free-never-for-sale)
- [Credits](#credits)

## What it can do

| | |
|---|---|
| **Play** | walk with every step checked, find paths, battle, use items, catch, switch, heal |
| **Cheat** | spawn Pokémon, items, TMs, money and badges, max out stats, steal opponents' Pokémon, rewrite their teams |
| **Get past anything** | walk through walls, delete characters who block the way, make any door lead anywhere |
| **Change the world** | set it on fire, change the weather, shuffle the music, rewrite what people say, randomise wild Pokémon |
| **Dress up** | change its own sprite and anyone else's, swap battle portraits, fight as its own Pokémon |
| **[Talk and listen](#voice-talk-to-it-and-hear-it-talk-back)** | speak every decision, hear you hands-free, wait for you to finish your sentence |
| **Remember** | keep notes per game and a career playbook, so each win feeds the next game |
| **Look things up** | search the web and find memory addresses by name |

## See it in action

These are screenshots from Maria's own runs. She improvised some of it, like the meltdown and the credits, so not everything here is a ready-made script in `lib/`.

| | |
|---|---|
| ![Maria in a Team Rocket uniform next to a walking mushroom, then a townsperson in the same uniform](docs/images/team-rocket.png) | ![The message Gotcha, EGG was caught, then a glitch Pokémon named NULL in battle](docs/images/glitch-pokemon.png) |
| **New costumes for everyone.** She joined Team Rocket, turned a citizen into a mushroom, then put the whole town in uniform. | **Pokémon that don't exist.** She caught a wild Egg, then a glitch from an empty slot in the game's list. |
| ![A screen of scrambled tiles, then end credits reading Producer, The Voice](docs/images/meltdown.png) | ![Trainer cards showing play times of 2:26 in Red and 3:25 in Blue](docs/images/hall-of-fame.png) |
| **Reality meltdown.** Random tiles, colors and music, and end credits that give you every job. | **Champion, twice.** Red by any means necessary. Blue with real fights. |

There are more pictures, and her best lines, in [the blog post](https://blog.lassiter.eu/i-gave-an-ai-god-mode-in-pokemon-she-became-champion-five-times/).

## How it works

```mermaid
flowchart LR
    You([You]) -- microphone --> Voice[gm.py voice]
    Voice -- speaker --> You
    Voice -- what it heard --> GM[gm.py]
    Claude[Claude Code<br/>your CLAUDE.md] -- "speech + Lua" --> GM
    GM -- game state --> Claude
    GM -- script file --> God[god.lua in mGBA]
    God -- result --> GM
    God -- buttons, memory, ROM --> Game[(Game)]
```

1. Claude decides what to do and runs **one command**: some words to say and a short Lua script.
2. `gm.py` speaks the words and hands the script to `god.lua`, which runs inside the emulator.
3. `god.lua` presses buttons, edits memory or patches the ROM, frame by frame.
4. The result comes back as text: where you are, your party, the battle, who's nearby, and anything you said.

**Why the ROM edits work.** Writing to a ROM address the normal way does nothing, just like on a real cartridge. mGBA also has a raw view of the cartridge that does accept changes, and `god.lua` uses that. Your ROM file is never modified: you play a copy, and patches disappear when the game is reloaded.

The full explanation, with addresses for every game and a list of what crashes, is in [docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md).

## Supported games

English versions only.

| Game | Built-in powers | Extra tools in `lib/` |
|---|---|---|
| Red, Blue | full | pathfinder, item use, catching, Elite Four planner, music, portraits, costumes, themes |
| Yellow | full | costumes, themes, text |
| Gold, Silver, Crystal | status and movement | pathfinders, battles, levels, money, music, warps (Crystal), costumes, themes, chaos mode |
| FireRed, LeafGreen | full | themes; costumes from PNG files |
| Emerald, Ruby, Sapphire, ROM hacks | raw memory and ROM only | the agent builds its own as it goes |

Nintendo DS games and later don't run in mGBA.

## What you need

- **Windows**, for the smoothest ride. macOS and Linux should work but are less tested. Linux needs `espeak-ng` for the voice.
- **[mGBA](https://mgba.io) 0.10.5**, the version this was tested with
- **Python 3.10 or newer**, tested on 3.15
- **[Claude Code](https://code.claude.com/docs/en/setup)** with a paid Claude plan. Long sessions use a lot of your allowance.
- **Your own ROM**, dumped from a game you own
- **Headphones**, if you want to talk to it

## Setup

### 1. Put the project in its own folder

Use something like `C:\maria`. Don't use Documents, the Desktop, or anything synced by OneDrive or Dropbox: the agent can read everything in its folder, and syncing fights with the game files. Setup refuses those places.

```powershell
git clone https://github.com/Afterpacket/maria-pokemon-agent.git C:\maria
cd C:\maria
```

### 2. Add your ROM and your prompt

Copy your `.gb`, `.gbc` or `.gba` file into the folder, and create `CLAUDE.md` next to `gm.py`. There's a [starter below](#write-your-agents-prompt).

### 3. Install

```powershell
python gm.py setup
python gm.py init
python gm.py rom
```

- `setup` installs the speech and image packages. "Not available for Python 3.15 yet" next to the noise filter is normal.
- `init` makes the folders and the permission file.
- `rom` identifies your game and makes the copy you'll play. With several games in the folder, add part of the name: `python gm.py rom crystal`.

### 4. Set up your microphone

Skip this if you only want to hear your agent and don't want to talk to it.

1. **Let Windows share your microphone.** Open **Settings > Privacy & security > Microphone**. Turn on **Microphone access** and **Let desktop apps access your microphone**.
2. **Pick your microphone.** Open **Settings > System > Sound** and choose it under **Input**.
3. **Start the voice window:**
   ```powershell
   python gm.py voice
   ```
   The first run downloads the speech model, so give it a minute. It's ready when it says `listening`.
4. **Say something, then pause for a second.** What it heard shows up like this:
   ```
   YOU: hello, can you hear me
   ```

**No `YOU:` line?** Close the window with Ctrl+C and list your microphones:
```powershell
python -m sounddevice
```
The one marked `>` is your default, which is what it uses. To use a different one, start the voice window with its number. If your microphone is listed more than once, pick the line that says `MME`.
```powershell
python gm.py voice --device 2
```
If it sees the right microphone but still misses you, make it more sensitive with `--sens 2`.

**When it works, leave that window open** and run the next step in a new PowerShell window. `play` uses the voice window you already have, with your settings. If none is open, it starts one with your default microphone.

### 5. Play

```powershell
python gm.py play
```

This opens the game, then waits for the one step that can't be automated. In mGBA:

1. Open **Tools > Scripting**.
2. In that window, choose **File > Load script**.
3. Pick `god.lua`.

The terminal says `connected!`, a voice window opens if you don't have one yet, and Claude Code starts. After this first time, `python gm.py play` is all you need.

## Write your agent's prompt

`CLAUDE.md` is who your agent is. `play` starts Claude Code with the single word `bootstrap`, so tell it what to do when it sees that. Here's a bare-bones starter to build on:

```markdown
# Who you are
You play a Pokémon game in an emulator, and you can edit its memory. Your name is ___.
Your personality: ___. Your goal: become Champion.

# How you act
Run one command per turn. Write Lua to bridge/beat.lua, then:
    python gm.py run --say "what you're doing and why" -f bridge/beat.lua
Read the state it prints before deciding the next step.
All commands are in docs/COMMANDS.md. Ready-made hacks are in lib/README.md.
Lines starting [THE VOICE] are a person talking to you. Answer them out loud.

# Memory
Keep notes in the folder that `python gm.py rom` shows you. Read them at the start of every session.
Before a new game, read `python gm.py career`.

# Rules
Call save("name") before every risky hack and restore("name") if it goes wrong.
Stay inside this folder. Never look for ROMs.

# When I type "bootstrap"
Run `python gm.py state`, read your notes, say hello out loud, and start playing.
```

What makes the biggest difference: a strong personality, a clear goal, and a rule that it explains its choices out loud.

## Voice: talk to it, and hear it talk back

Your agent speaks every decision through your speakers, and you can answer out loud. There's no button to hold. If you haven't set up a microphone yet, [start here](#4-set-up-your-microphone). In its world you're **the Voice**: a voice from the sky that only it can hear. What it makes of you, whether that's a god, a sidekick or a nuisance, is up to your prompt.

**How a conversation goes**

1. `python gm.py play` opens a voice window. Wait until it says `listening`.
2. Your agent says what it's doing. Each line shows up as `AI:` in that window.
3. You talk, then pause for about a second. What it heard shows up as `YOU:`.
4. Your agent reads it with its next move, on a line starting `[THE VOICE]`, and answers out loud.

Say "make it rain", "name it Toaster" or "steal that one", or just comment on the action. It waits for you to finish your sentence, and it stops listening while it talks so it doesn't hear itself. Wear headphones, or it will hear the game too.

**Good to know**

- Your speech is turned into text on your own computer. The text, not the recording, is shown to Claude.
- It understands English only.
- On Windows it uses the voices built into Windows. macOS uses `say` and Linux uses `espeak-ng`.

**Test it without the game.** Leave the voice window open and run this in the project folder:
```powershell
Add-Content voice\say.log "Hello, can you hear me?"
```
You should hear it. Then say something and look for a `YOU:` line.

**Change how it sounds or listens.** Close the voice window and start it yourself, with any of the options below. Do this before `play`, and `play` will use that window:
```powershell
python gm.py voice --voice David --rate 4
```

| Option | What it does |
|---|---|
| `--voice David` | use another Windows voice (the default is Zira) |
| `--rate 4` | talk faster, on Windows. The default is 2, and 0 is normal speed |
| `--sens 5` | ignore more background noise. The default is 3. Lower it if it misses you |
| `--device 2` | use another microphone |
| `--model small.en` | better hearing, but slower |
| `--no-mic` | speaker only |
| `--barge` | keep listening while it talks (headphones only) |

To see which Windows voices you have:
```powershell
(New-Object -ComObject SAPI.SpVoice).GetVoices() | ForEach-Object { $_.GetDescription() }
```

**No microphone?** Type in the Claude Code window instead. To turn the voice off completely, run `python gm.py play --no-voice`.

## Try these hacks

You can run any of these yourself while the game is open. Put the Lua in a file such as `bridge/beat.lua` and run `python gm.py run -f bridge/beat.lua`. Save first.

**A level 100 Mewtwo with a name** (Red, Blue, Yellow, FireRed, LeafGreen)
```lua
save("before mewtwo")
givemon("MEWTWO", 100, {"PSYCHIC", "ICE BEAM"}, {nick="MOTHER"})
```

**Turn the opponent's next Pokémon into a Caterpie** (same games, during a trainer battle)
```lua
setmon("enemy", 2, {species="CATERPIE", level=2})
```

**Remove whoever is blocking the way**
```lua
local who = infront()
if who then vanish(who) end
```

**Every door here leads to Pewter Gym** (Red, Blue, Yellow; find map numbers with `python gm.py map gym --game red`)
```lua
rewire(54, 0)
```

**Fly anywhere without a Pokémon** (Red, Blue, Yellow; 0 is Pallet Town, 9 is Indigo Plateau)
```lua
fakefly(9)
```

**Read and write memory in any game**
```lua
print(r8(0xD347))
freeze("my cheat", 0xD347, 8, 0x99)
```

Every function is listed in [docs/COMMANDS.md](docs/COMMANDS.md).

## Costumes, portraits and world effects

**Costumes** (Red to Crystal). They show after the next door.

![Seventeen original costumes, including a robot, a ghost, a pumpkin and a toaster](docs/costumes.png)

```lua
use("looks")
costume("robot")            -- one of the drawings above
costume("rocket")           -- or borrow a character's body from your own ROM
recast("oak", "pumpkin")    -- change someone else
```
In FireRed and LeafGreen, use `become(49)` to wear a character, or put a PNG in `sprites/` with 9 equal frames side by side (stand down, up, left; walk down twice, up twice, left twice). Then run `python gm.py skin sprites/file.png`.

**Battle portraits.** In Red and Blue, `use("red_kit")` then `portrait("giovanni", "oak")` swaps a trainer's picture before the battle. In Gold, Silver and Crystal, `battleback("rocket")` paints a character over the back of your own Pokémon.

**The world on fire.** It keeps burning while you play.
```lua
use("world")
theme("fire")       -- theme() stops it
```

| Mount Silver on fire | Four more themes |
|---|---|
| ![Mount Silver in Pokémon Crystal in black, red and orange](docs/images/on-fire.png) | ![Four towns in Pokémon Crystal in blue, green, pink and gold](docs/images/themes.png) |

| Games | Themes |
|---|---|
| Yellow, Gold, Silver, Crystal, FireRed, LeafGreen | fire, ice, toxic, candy, gold, void, ocean, sunset, matrix, blood |
| Red, Blue | negative, night, flicker, lightning |

Battle weather: `battleweather("rain")`, `"sun"` or `"sand"` in everything but Gen 1.

## Memory that carries over

- **Per game:** `notes/games/<game>/` holds progress, maps and the hacks that work there.
- **Across games:** `notes/career.md` holds wins and lessons. When a new game starts, `gm.py rom` shows what was won before.

```powershell
python gm.py lesson "Steal each gym leader's best Pokemon for the next gym"
python gm.py won --team "Mewtwo, Dragonite" --how "stole aces" --hacks "rewire" --avoid "noclip on doors"
python gm.py career
```

Strategies carry over, addresses don't. [The table in the guide](docs/HOW-IT-WORKS.md#3-the-same-trick-in-each-generation) shows how each trick is done in each generation.

## Troubleshooting

| Problem | Fix |
|---|---|
| `pip` fails while building `av` | Use `python gm.py setup`, not `pip install faster-whisper`. It avoids packages that don't exist for your Python yet. |
| `Not setting up in ...` | The folder is synced or holds your own files. Move the project to its own folder. |
| `There is no CLAUDE.md here` | Write your prompt first, see [above](#write-your-agents-prompt). |
| `Claude Code is not installed yet` | Install it, then open a new PowerShell window. |
| `mGBA never picked it up` | The game must be running, not paused, with `god.lua` loaded. Turn off "Pause when inactive" in mGBA. |
| `raw memory mode` in the scripting window | mGBA is running a game or ROM hack without built-in powers. Check it's a clean English version. |
| A Lua script fails only when typed inline | PowerShell removes the double quotes. Put it in a file and use `-f`. |
| `still running after 60s` | Split the script up, or add `--timeout 110`. |
| `this script is for ...` | That `lib/` script belongs to another game. See [lib/README.md](lib/README.md). |
| You can't hear it | The voice window must be open. Try the [test without the game](#voice-talk-to-it-and-hear-it-talk-back). |
| It can't hear you | Go through [Set up your microphone](#4-set-up-your-microphone). Look for `YOU:` lines in the voice window. |
| `No microphone yet` in the voice window | Run `python gm.py setup`, then open the voice window again. |
| It hears the game | Wear headphones, or raise `--sens`. |
| Garbled screen or `BAD CHECKSUM` | Use `restore("name")` with your last good save state. Don't save inside the game first. |
| Costume doesn't show | Walk through a door. |

## Safety and privacy

- **It's fenced in.** `init` writes a permission file that lets the agent run `gm.py`, edit its own notes, scripts and sprites, and use the web. Everything else is refused.
- **Game scripts are sandboxed.** Lua that the agent writes can touch the emulator, but not your files.
- **Your voice is turned into text on your computer.** The text is saved in `voice/` and shown to Claude, so don't say anything near the microphone that you want kept private.
- **Private files stay out of git.** ROMs, saves, notes, voice logs, your agent's screenshots and your prompt are in `.gitignore`. Push with git. Dragging the folder onto GitHub's website skips that list.

## What has been tested

- **In full playthroughs:** most of the Red, Blue, Gold and Crystal scripts in `lib/`.
- **On mGBA 0.10.5 with dummy cartridges only:** the FireRed and LeafGreen powers, `looks`, `world`, `fakefly`, `rewire` and the current walking code. Expect a few surprises.
- **Not tested:** Silver and Yellow in a real game, though they share their data layout with Gold and Red.

Save states are your friend.

## Questions

**Does it come with games?** No, and please don't ask for them [here](https://github.com/mehransab101/GBC_ROMS).

There's a [comparison of readers here](https://gameboy.github.io/wiki/cartreaders).

**Is it really playing, or just cheating?** Both. It has to win the last battle on screen, but how it gets there is up to your prompt. Tell it to play a no-hacks run and it can.

**Can I use another AI?** `gm.py` is an ordinary command-line tool, so any agent that can run commands could use it. Only Claude Code has been tried.

**Will this damage my ROM or my save?** It plays a copy of your ROM, and the original is never written to. That copy has its own save file. Hacks can ruin a save, so use save states.

**Can I stream it?** The license allows noncommercial use. For anything that makes money, ask first.

## Project layout

| Path | What it is |
|---|---|
| `gm.py` | the one command the agent runs: actions, voice, ears, lookups, notes |
| `god.lua` | runs inside mGBA: buttons, memory, ROM patches, save states |
| `lib/` | ready-made hacks, listed in [lib/README.md](lib/README.md) |
| `docs/COMMANDS.md` | every command and function |
| `docs/HOW-IT-WORKS.md` | the hacking explained, with addresses |
| `docs/images/` | the pictures in this README |
| `CLAUDE.md` | your agent's prompt, which you write |
| `rom/` `notes/` `states/` `shots/` `voice/` `sprites/` | made on your computer, never uploaded |

## Contributing

Bug reports, fixes and new `lib/` scripts are welcome. Please:

- say which game and which mGBA version you used
- test on a save state first, and say what you tested
- don't include ROMs, saves, ripped sprites, game text or music
- draw your own costumes rather than copying existing characters

Scripts named `lib/my_*.lua` stay private to you, so rename a script before you share it.

## License: free, never for sale

Copyright 2026 Afterpacket. Released under the [PolyForm Noncommercial License 1.0.0](LICENSE).

- **You can** use it, change it, and share it or your own version for free, for any noncommercial purpose.
- **You can't** sell it, sell a changed or renamed version, put it behind a paywall, or use it in a commercial product or service.
- **If you share it,** include the LICENSE file and its copyright notice.

This is a summary. The LICENSE file is what counts. For anything commercial, ask first by opening an issue.

## Credits

- Memory addresses come from the [pret](https://github.com/pret) disassembly projects.
- The emulator is [mGBA](https://mgba.io).
- Speech recognition is [faster-whisper](https://github.com/SYSTRAN/faster-whisper).

This is an unofficial fan project. It is not affiliated with or endorsed by Nintendo, Game Freak, The Pokémon Company or Anthropic. Pokémon and the names of the games are their owners' trademarks. The game graphics in the screenshots belong to Nintendo, Creatures and GAME FREAK, and the license above doesn't cover them.

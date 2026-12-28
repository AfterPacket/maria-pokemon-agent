# lib: the toolbox

Load a script inside a beat with `use("name")`. Each one starts with a comment explaining its functions. Scripts check which game is running and refuse to start on the wrong one.

| Script | Games | What it does |
|---|---|---|
| `looks` | Red, Blue, Yellow, Gold, Silver, Crystal | `costume`, `recast`, `battleback`, `looks` |
| `world` | all supported games | `theme`, `themes`, `battleweather` |
| `text` | Red to Crystal | `settext(offset, maxlen, "new line")` |
| `path` | Red, Blue | `path(x, y)` |
| `trek` | Red, Blue | `trek(x, y, moveslot)`: walk and fight |
| `red_kit` | Red, Blue | `menuup`, `safeattack`, `portrait`, `roommusic`, `onemove`, `itemtop` |
| `items` | Red, Blue | `useitem(id, partyslot)` in battle |
| `switch` | Red, Blue | `switchto(slot)`, `sendout(slot)` |
| `league` | Red, Blue | `fight(PLAN, DEF, turns)` |
| `catch`, `hunt` | Red, Blue | `catchit(balls, weaken, sleep)`, `hunt(steps)` |
| `mystery` | Red, Blue | random wild Pokémon |
| `red_music`, `red_swap`, `tp` | Red, Blue | shuffled music, party order, outdoor doors |
| `gold` | Gold, Silver | `gpath`, `gsafe`, `gnoclip`, `gattack`, `glevel`, `gmoney`, `gmusic` |
| `crystal` | Crystal | the same functions, plus `gmoves` |
| `elite` / `celite` | Gold, Silver / Crystal | `eheal`, `egod`, `efight`; Crystal also `gcreate`, `gwarp`, `gswap` |
| `chaos` / `cchaos` | Gold, Silver / Crystal | random costumes, wild Pokémon and teams; Crystal also bosses |

Scripts named `my_*.lua` and `skin_*.lua` are yours: git ignores them.

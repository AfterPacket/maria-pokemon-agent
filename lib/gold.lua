if not ROM() or ROM().gen ~= 2 or ROM().crystal then error("this script is for Gold and Silver", 0) end
-- Gold and Silver helpers (raw memory). use("gold"). crystal.lua has the same functions with Crystal addresses.
function gpos() return r8(0xDA03), r8(0xDA02), r8(0xDA00), r8(0xDA01) end
function gbattle() return r8(0xD116) end
-- ggo(tx, ty): greedy walk, switch axis when stuck. Stops on battle or map change.
function ggo(tx, ty, maxsteps)
  local gx0, gy0, mg, mn = gpos()
  local prefer = "x"
  for i = 1, (maxsteps or 60) do
    local x, y, g, n = gpos()
    if g ~= mg or n ~= mn then return "map changed" end
    if gbattle() ~= 0 then return "battle" end
    if x == tx and y == ty then return "arrived" end
    local dir
    if prefer == "x" and x ~= tx then dir = x < tx and "Right" or "Left"
    elseif y ~= ty then dir = y < ty and "Down" or "Up"
    else dir = x < tx and "Right" or "Left" end
    walk(dir, 1)
    local nx, ny = gpos()
    if nx == x and ny == y then prefer = (prefer == "x") and "y" or "x"
      local d2 = prefer == "x" and (x < tx and "Right" or "Left") or (y < ty and "Down" or "Up")
      if (prefer == "x" and x == tx) or (prefer == "y" and y == ty) then d2 = ({Up="Left", Down="Right", Left="Up", Right="Down"})[dir] end
      walk(d2, 1) end
  end
  return "gave up"
end
-- gpath(tx, ty): learning pathfinder. Plans a BFS over a box around start+target, treating unknown tiles as open;
-- when a step fails, that edge is marked blocked and it replans. Remembers blocks per map across calls (GBLOCK).
GBLOCK = GBLOCK or {}
function gpath(tx, ty, maxsteps, margin)
  local _, _, mg, mn = gpos(); local key = mg .. "/" .. mn
  GBLOCK[key] = GBLOCK[key] or {}; local B = GBLOCK[key]
  margin = margin or 8
  local D = {Up = {0, -1}, Down = {0, 1}, Left = {-1, 0}, Right = {1, 0}}
  local function plan(sx, sy)
    local x0, x1 = math.min(sx, tx) - margin, math.max(sx, tx) + margin
    local y0, y1 = math.min(sy, ty) - margin, math.max(sy, ty) + margin
    if x0 < 0 then x0 = 0 end; if y0 < 0 then y0 = 0 end
    local prev, q, h = {}, {{sx, sy}}, 1
    prev[sx .. "," .. sy] = "start"
    while h <= #q do local c = q[h]; h = h + 1
      if c[1] == tx and c[2] == ty then break end
      for name, d in pairs(D) do local nx, ny = c[1] + d[1], c[2] + d[2]; local k = nx .. "," .. ny
        if nx >= x0 and nx <= x1 and ny >= y0 and ny <= y1 and not prev[k] and not B[c[1] .. "," .. c[2] .. name] then
          prev[k] = {c[1], c[2], name}; q[#q+1] = {nx, ny} end end end
    local k = tx .. "," .. ty; if not prev[k] then return nil end
    local path = {}; while prev[k] ~= "start" do local p = prev[k]; table.insert(path, 1, p[3]); k = p[1] .. "," .. p[2] end
    return path
  end
  for i = 1, (maxsteps or 80) do
    local x, y, g, n = gpos()
    if g ~= mg or n ~= mn then return "map changed" end
    if gbattle() ~= 0 then return "battle" end
    if x == tx and y == ty then return "arrived" end
    local p = plan(x, y); if not p then return "no path" end
    walk(p[1], 1); wait(2)
    local nx, ny = gpos()
    if nx == x and ny == y and gbattle() == 0 then -- first press may only turn the player: try again
      walk(p[1], 1); wait(2); nx, ny = gpos()
      if nx == x and ny == y and gbattle() == 0 then B[x .. "," .. y .. p[1]] = true end end
  end
  return "gave up"
end
-- gnoclip(on): pin the 4 neighbour-collision bytes (wTileDown..Right CEA3-CEA6) to 0 = open floor every frame.
-- Walls stop blocking; NPCs still block. Don't walk off the map edge.
function gnoclip(on)
  GNOCLIP = on and true or false
  local names = {"tdown", "tup", "tleft", "tright"}
  for i = 0, 3 do if on then freeze(names[i+1], 0xCEA3 + i, 8, 0) else thaw(names[i+1]) end end
  thaw("twalk") -- freezing wWalkingTileCollision CF32 crashes the game to the title screen.
end
-- gsafe(tx, ty): explorer that READS the neighbour collision bytes (CEA3 down, CEA4 up, CEA5 left, CEA6 right)
-- every step and only steps onto collision 0 (plain floor). Sees invisible pits (Ecruteak gym). DFS with a visited set,
-- always trying the direction that gets closer first; backtracks along its own trail.
function gsafe(tx, ty, maxsteps, ok)
  ok = ok or {[0] = true}
  local D = {{"Up", 0, -1, 0xCEA4}, {"Down", 0, 1, 0xCEA3}, {"Left", -1, 0, 0xCEA5}, {"Right", 1, 0, 0xCEA6}}
  local back = {Up = "Down", Down = "Up", Left = "Right", Right = "Left"}
  local seen, trail = {}, {}
  local _, _, mg, mn = gpos()
  for i = 1, (maxsteps or 120) do
    local x, y, g, n = gpos()
    if g ~= mg or n ~= mn then return "map changed" end
    if gbattle() ~= 0 then return "battle" end
    if x == tx and y == ty then return "arrived" end
    seen[x .. "," .. y] = true
    local opts = {}
    for _, d in ipairs(D) do local nx, ny = x + d[2], y + d[3]
      if ok[r8(d[4])] and not seen[nx .. "," .. ny] then
        opts[#opts+1] = {d[1], math.abs(nx - tx) + math.abs(ny - ty)} end end
    table.sort(opts, function(a, b) return a[2] < b[2] end)
    local moved = false
    for _, o in ipairs(opts) do
      walk(o[1], 1); wait(2); local nx, ny = gpos()
      if nx == x and ny == y then walk(o[1], 1); wait(2); nx, ny = gpos() end
      if nx ~= x or ny ~= y then trail[#trail+1] = o[1]; moved = true; break end
      seen[(x + (o[1] == "Left" and -1 or o[1] == "Right" and 1 or 0)) .. "," .. (y + (o[1] == "Up" and -1 or o[1] == "Down" and 1 or 0))] = true
    end
    if not moved then
      if #trail == 0 then return "stuck" end
      walk(back[table.remove(trail)], 1); wait(2)
    end
  end
  return "gave up"
end
-- gblind(): zero every map object's sight range (wMap1Object D455, 16 bytes each, range at +9) so trainers
-- can't spot you. Resets when the map reloads (door/warp), so call it after entering a map.
function gblind() for i = 0, 14 do w8(0xD455 + i * 16 + 9, 0) end end
-- Dialogue awareness: a text box puts tile 0x79 at wTilemap(C3A0) row 12 col 0 = C490.
function gtext() return r8(0xC490) == 0x79 end
function gclear(max) local k = 0; while gtext() and gbattle() == 0 and k < (max or 20) do press("B", 8, 30); k = k + 1 end; return k end
-- From now on every walk() clears text boxes before each step and stops if a battle starts.
if not RAW_WALK then RAW_WALK = walk end
-- Map edge guard: wMapHeight D087 / wMapWidth D088 are in 2x2 blocks. Walking off the map with noclip CRASHED the game.
-- Steps that would leave [0, size-1] are refused (returns "edge"). (Edge doors at size-1 still work.)
function ginside(x, y) return x >= 0 and y >= 0 and x <= r8(0xD088) * 2 - 1 and y <= r8(0xD087) * 2 - 1 end
local DXY = {Up = {0, -1}, Down = {0, 1}, Left = {-1, 0}, Right = {1, 0}}
walk = function(d, n, run)
  for i = 1, (n or 1) do if gbattle() ~= 0 then return end; gclear()
    local x, y = gpos(); local v = DXY[d]
    if GNOCLIP and v and not ginside(x + v[1], y + v[2]) then print("edge guard: refused " .. d .. " at " .. x .. "," .. y); return "edge" end
    RAW_WALK(d, 1, run) end
end
-- gattack(slot): one battle turn using move `slot` (1-4). Reads wCurMoveNum CFC7 (0-based cursor) and moves by the difference.
-- gmenu(): advance text until the FIGHT/PKMN/PACK/RUN menu is up (cursor tile ED at row 14 or 16, col 9 or 15). true if up.
function gmenu(max)
  for k = 1, (max or 50) do if gbattle() == 0 then return false end
    for _, a in ipairs({14 * 20 + 9, 16 * 20 + 9, 14 * 20 + 15, 16 * 20 + 15}) do if r8(0xC3A0 + a) == 0xED then return true end end
    press("B", 8, 30) end
  return false
end
function gattack(slot)
  if not gmenu() then return false end
  -- put the cursor on FIGHT (top-left): Up then Left
  press("Up", 6, 10); press("Left", 6, 10); press("A", 8, 40); wait(5)
  local d = ((slot - 1) - r8(0xCFC7)) % 4; for i = 1, d do press("Down", 6, 10) end
  press("A", 8, 50); for i = 1, 3 do press("B", 8, 40) end
end
-- glevel(slot, L, base, grow): set level + matching exp + correctly computed stats (statexp ignored).
-- base = {hp,atk,def,spe,spa,spd}; grow = "mf" (n^3), "ms" (1.2n^3-15n^2+100n-140), "slow" (1.25n^3), "fast" (0.8n^3).
GBASE = { [221]={100,100,80,50,60,60,"slow"}, [62]={90,85,95,70,70,90,"ms"}, [156]={58,64,58,80,80,65,"ms"},
  [94]={60,65,60,110,130,75,"ms"}, [230]={75,95,95,85,95,95,"mf"}, [208]={75,85,200,30,55,65,"mf"},
  [150]={106,110,90,130,154,90,"slow"}, [157]={78,84,78,100,109,85,"ms"} }
function gexp(L, g) local n = L
  if g == "ms" then return math.floor(1.2 * n^3 - 15 * n^2 + 100 * n - 140) elseif g == "slow" then return math.floor(1.25 * n^3)
  elseif g == "fast" then return math.floor(0.8 * n^3) end; return n^3 end
function glevel(slot, L)
  local P = 0xDA2A + (slot - 1) * 48; local sp = r8(P); local B = GBASE[sp]; if not B then return "no base for " .. sp end
  local d1, d2 = r8(P + 21), r8(P + 22); local atk, def, spe, spc = d1 >> 4, d1 & 15, d2 >> 4, d2 & 15
  local hpdv = ((atk & 1) << 3) | ((def & 1) << 2) | ((spe & 1) << 1) | (spc & 1)
  local function st(b, dv) return math.floor((b + dv) * 2 * L / 100) + 5 end
  local hp = math.floor((B[1] + hpdv) * 2 * L / 100) + L + 10
  local vals = {hp, st(B[2], atk), st(B[3], def), st(B[4], spe), st(B[5], spc), st(B[6], spc)}
  local e = gexp(L, B[7]); w8(P + 8, (e >> 16) & 255); w8(P + 9, (e >> 8) & 255); w8(P + 10, e & 255)
  w8(P + 31, L); w8(P + 34, hp >> 8); w8(P + 35, hp & 255)
  for i, v in ipairs(vals) do w8(P + 36 + (i - 1) * 2, v >> 8); w8(P + 37 + (i - 1) * 2, v & 255) end
  return sp .. " L" .. L .. " hp" .. hp .. " atk" .. vals[2] .. " spa" .. vals[5]
end
-- party
function gmon(slot) local b = 0xDA2A + (slot - 1) * 48
  return {species = r8(b), level = r8(b + 31), hp = r8(b + 34) * 256 + r8(b + 35), maxhp = r8(b + 36) * 256 + r8(b + 37),
    moves = {r8(b + 2), r8(b + 3), r8(b + 4), r8(b + 5)}} end
function gmoney(n) if n then w8(0xD573, n >> 16); w8(0xD574, (n >> 8) & 0xFF); w8(0xD575, n & 0xFF) end
  return r8(0xD573) * 65536 + r8(0xD574) * 256 + r8(0xD575) end
function gmusic(id) w8(0xC1A9, id); w8(0xC1AA, 0); w8(0xC1A7, 0x08); w8(0xC1C0, id) end

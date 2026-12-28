if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- path(tx, ty): pathfind on the visible screen using the tileset collision list (Red/Blue).
-- Screen = 10x9 metatiles, player at (4,4). Passable if the bottom-left 8x8 tile of the metatile is in
-- the list at [wTilesetCollisionPtr] (FF terminated). NPCs block. For off-screen targets it walks to the
-- reachable visible cell nearest the target, then replans. Returns "arrived", "battle", or "stuck x,y".
local function passlist()
  local p = r8(0xD530) | (r8(0xD531) << 8); local t = {}
  for i = 0, 255 do local v = r8(p + i); if v == 0xFF then break end; t[v] = true end
  return t
end
local function grid()
  local ok, t = passlist(), {}
  for r = 0, 8 do t[r] = {}; for c = 0, 9 do t[r][c] = ok[r8(0xC3A0 + (2*r+1)*20 + 2*c)] or false end end
  local px, py = r8(0xD362), r8(0xD361)
  for i = 0, r8(0xD3AE) - 1 do local wy, wx = r8(0xD3AF + i*4), r8(0xD3AF + i*4 + 1)
    local c, r = wx - px + 4, wy - py + 4; if t[r] and t[r][c] ~= nil then t[r][c] = false end end
  for _, n in ipairs(npcs()) do local c, r = n.x - px + 4, n.y - py + 4; if t[r] and t[r][c] ~= nil then t[r][c] = false end end
  return t, px, py
end
local DIRS = {{0,-1,"Up"},{0,1,"Down"},{-1,0,"Left"},{1,0,"Right"}}
local seen = {}
local function plan(tx, ty)
  local g, px, py = grid()
  local tc, tr = tx - px + 4, ty - py + 4
  local prev, q, h = {}, {{4,4}}, 1; prev["4,4"] = false
  local best, bestd = "4,4", 1e9
  while h <= #q do
    local c, r = q[h][1], q[h][2]; h = h + 1
    local d = math.abs(tc-c) + math.abs(tr-r)
    local score = d + 4 * (seen[(px+c-4)..","..(py+r-4)] or 0) + ((c == 4 and r == 4) and 1000 or 0)
    if d == 0 then score = -1 end
    if score < bestd then best, bestd = c..","..r, score end
    if d == 0 then break end
    for _, D in ipairs(DIRS) do local nc, nr = c + D[1], r + D[2]; local k = nc..","..nr
      if prev[k] == nil and g[nr] and (g[nr][nc] or (nc == tc and nr == tr)) then prev[k] = {c, r, D[3]}; q[#q+1] = {nc, nr} end end
  end
  local moves, k = {}, best
  while prev[k] do local p = prev[k]; table.insert(moves, 1, p[3]); k = p[1]..","..p[2] end
  return moves, bestd
end
function path(tx, ty, run)
  for round = 1, 40 do
    if r8(0xD057) ~= 0 then return "battle" end
    local x, y = r8(0xD362), r8(0xD361)
    if x == tx and y == ty then seen = {}; return "arrived" end
    seen[x..","..y] = (seen[x..","..y] or 0) + 1
    local moves = plan(tx, ty)
    if #moves == 0 then return "stuck " .. x .. "," .. y end
    for i, m in ipairs(moves) do
      local bx, by = r8(0xD362), r8(0xD361)
      walk(m, 1, run); wait(2)
      if r8(0xD057) ~= 0 then return "battle" end
      if r8(0xD362) == bx and r8(0xD361) == by then walk(m, 1, run); wait(2) end
      if r8(0xD362) == bx and r8(0xD361) == by then break end
      local k = r8(0xD362)..","..r8(0xD361); seen[k] = (seen[k] or 0) + 1
      if i >= 6 then break end -- replan often, the screen scrolls
    end
  end
  return "gave up"
end

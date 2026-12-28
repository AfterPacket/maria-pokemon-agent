if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- fight(PLAN, DEF, turns): a battle brain for long fights such as the Elite Four.
-- PLAN["GENGAR"] = {party slot, move slot} for each foe, DEF = {slot, move} for anyone not listed.
-- Switches to the planned Pokemon, uses a Full Restore under 30% HP, sends the next one out after a faint.
use("red_kit"); use("switch"); use("items")
local function php(i) local b = 0xD16B + (i - 1) * 44; return r8(b + 1) * 256 + r8(b + 2), r8(b + 34) * 256 + r8(b + 35) end
local function bagslot(id) for i = 0, r8(0xD31D) - 1 do if r8(0xD31E + i * 2) == id then return i end end end
local function waitmenu() for t = 1, 80 do if r8(0xD057) == 0 then return false end; if menuup() then return true end
  -- forced send-out screen after a faint
  local act = r8(0xCC2F) + 1; local h = php(act); if h == 0 and t > 6 then return "fainted" end
  wait(15); if t % 3 == 0 then press("B", 8, 20) end end; return false end
function fight(PLAN, DEF, turns, log)
  log = log or ""
  for t = 1, (turns or 6) do
    local w = waitmenu(); if not w then return log .. " end" end
    local foe = state():match("foe ([%w%.%-]+)") or "?"
    local want = PLAN[foe] or DEF
    if w == "fainted" then
      local pick; if php(want[1]) > 0 then pick = want[1] else for i = 1, r8(0xD163) do if php(i) > 0 then pick = i; break end end end
      log = log .. " send" .. pick; sendout(pick)
    else
      local act = r8(0xCC2F) + 1; local _, m = php(act); local h = r8(0xD015) * 256 + r8(0xD016)
      if h > 0 and h * 100 < m * 30 and bagslot(16) then log = log .. " FR" .. act; useitem(16, act)
      elseif want[1] ~= act and php(want[1]) > 0 then log = log .. " sw" .. want[1]; switchto(want[1])
      else log = log .. " " .. foe:sub(1, 5) .. ":" .. want[2]; safeattack(want[2], 20) end
    end
  end
  return log
end

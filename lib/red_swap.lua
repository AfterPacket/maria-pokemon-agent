if not ROM() or ROM().gen ~= 1 or ROM().y then error("this script uses Red/Blue addresses (Yellow is shifted by one byte)", 0) end
-- swap(a, b): swap two party slots in Red/Blue (species list, 44-byte struct, OT name, nickname)
function swap(a, b)
  local function sw(base, size)
    local pa, pb = base + (a-1)*size, base + (b-1)*size
    local x, y = bytes(pa, size), bytes(pb, size)
    wbytes(pa, y); wbytes(pb, x)
  end
  sw(0xD164, 1); sw(0xD16B, 44); sw(0xD273, 11); sw(0xD2B5, 11)
end

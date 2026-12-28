-- Works in Red, Blue, Yellow, Gold, Silver and Crystal: they share one alphabet.
-- Find which line really plays first (the scripts in the pret projects show every branch), or patch all of them.
-- redtext(s): text encoder. Tokens: | = line, ^ = cont (scroll), ~ = para, @R = rival, @P = player.
function redtext(s)
  local o = {string.char(0x00)}
  local i = 1
  while i <= #s do
    local c = s:sub(i, i); local b = c:byte()
    if c == "@" then local t = s:sub(i + 1, i + 1); o[#o+1] = string.char(t == "R" and 0x53 or 0x52); i = i + 1
    elseif c == "|" then o[#o+1] = "\x4F" elseif c == "^" then o[#o+1] = "\x55" elseif c == "~" then o[#o+1] = "\x51"
    elseif b >= 65 and b <= 90 then o[#o+1] = string.char(0x80 + b - 65)
    elseif b >= 97 and b <= 122 then o[#o+1] = string.char(0xA0 + b - 97)
    elseif b >= 48 and b <= 57 then o[#o+1] = string.char(0xF6 + b - 48)
    elseif c == " " then o[#o+1] = "\x7F" elseif c == "!" then o[#o+1] = "\xE7" elseif c == "?" then o[#o+1] = "\xE6"
    elseif c == "." then o[#o+1] = "\xE8" elseif c == "," then o[#o+1] = "\xF4" elseif c == "'" then o[#o+1] = "\xE0" elseif c == "-" then o[#o+1] = "\xE3"
    else error("can't encode " .. c) end
    i = i + 1
  end
  o[#o+1] = "\x57\x50"
  return table.concat(o)
end
-- settext(romaddr, maxlen, s): patch a text if it fits.
function settext(addr, maxlen, s, tag)
  local d = redtext(s); if #d > maxlen then error("text too long: " .. #d .. " > " .. maxlen) end
  rombytes(addr, d, tag or "text"); return #d
end

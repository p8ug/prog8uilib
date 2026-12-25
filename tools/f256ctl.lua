-- uictl's F256 in MAME (MAME's f256k machine, -autoboot_script): takes
-- uictl's commands, a line each, from the named pipe UICTL_CMD, and
-- answers each with a line on UICTL_REPLY: "ok" and what was asked, or
-- "fail" and why.  The machine runs only while a command lets it, so the
-- frames between two commands do not depend on how fast the computer is.
--
--   run N            lets N frames go by
--   keys A B+C ...   presses keys of the matrix, by MAME's names with "_" for
--                    a space (L_SHIFT, RUN/STOP, ↑): each word a combination,
--                    its keys a frame apart (the modifiers first), held a few
--                    frames, then let go, with a few frames up after it
--   peek ADDR N      N bytes of the memory the CPU sees (hex)
--   screen           the text screen, 80 by 60 (hex), from I/O page 2
--   quit             ends MAME
local m = manager.machine
local space = m.devices[":maincpu"].spaces["program"]
local HOLD, GAP = 4, 4

local fields = {}
for _, port in pairs(m.ioport.ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end

local cmd, reply
local frames = 0    -- frames still to run for the command
local steps = {}    -- what each of the next frames does to the keys
local busy = false

local function answer(text)
  reply:write(text, "\n")
  reply:flush()
end

local function hex(address, count)
  local t = {}
  for i = 0, count - 1 do t[#t + 1] = string.format("%02x", space:read_u8(address + i)) end
  return table.concat(t)
end

local function screen()
  local old = space:read_u8(1)
  space:write_u8(1, 2)
  local text = hex(0xc000, 80 * 60)
  space:write_u8(1, old)
  return text
end

-- the frames of a keys command: a function (or nil) for each
local function key_steps(words)
  local list = {}
  for word in words:gmatch("%S+") do
    local combo = {}
    for name in word:gmatch("[^+]+") do
      name = name:gsub("_", " ")
      if not fields[name] then return nil, "no key " .. name end
      combo[#combo + 1] = fields[name]
    end
    for _, f in ipairs(combo) do list[#list + 1] = function() f:set_value(1) end end
    for _ = 1, HOLD do list[#list + 1] = false end
    list[#list + 1] = function() for _, f in ipairs(combo) do f:set_value(0) end end
    for _ = 1, GAP do list[#list + 1] = false end
  end
  return list
end

local function command(line)
  local word, rest = line:match("^(%S+)%s*(.*)$")
  if word == "run" then
    frames = tonumber(rest) or 1
    busy = true
  elseif word == "keys" then
    local list, err = key_steps(rest)
    if not list then answer("fail " .. err); return end
    steps = list
    busy = true
  elseif word == "peek" then
    local a, n = rest:match("^(%x+)%s+(%d+)$")
    answer("ok " .. hex(tonumber(a, 16), tonumber(n)))
  elseif word == "screen" then
    answer("ok " .. screen())
  elseif word == "quit" then
    answer("ok")
    m:exit()
  else
    answer("fail no such command: " .. tostring(word))
  end
end

ctl_frames = emu.add_machine_frame_notifier(function()
  if not cmd then
    cmd = io.open(os.getenv("UICTL_CMD"), "r")
    reply = io.open(os.getenv("UICTL_REPLY"), "w")
  end
  if busy then
    if #steps > 0 then
      local step = table.remove(steps, 1)
      if step then step() end
      if #steps > 0 then return end
    elseif frames > 1 then
      frames = frames - 1
      return
    end
    busy = false
    frames = 0
    answer("ok")
  end
  -- the next command, until one lets frames go by
  while not busy do
    local line = cmd:read("l")
    if not line then m:exit(); return end
    command(line)
    if line:match("^quit") then return end
  end
end)

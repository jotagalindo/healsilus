-- Comandos: /hs (configuración), /hs diag, /hs debug, /hs lock, /hs move, /hs toggle, /hs preview N,
-- /hs minimap, y los que añadan los módulos con ns.Commands.Register (Healsilus Bags: /hs bags).
local _, ns = ...
local L = ns.L

local MAX_PREVIEW = 40

-- Comandos de los módulos: nombre en minúsculas → función(argumento). Los del núcleo mandan.
local Commands = { handlers = {}, help = {} }
ns.Commands = Commands

-- help: línea que sale en la ayuda de /hs, después de la del núcleo.
function Commands.Register(name, handler, help)
  local key = string.lower(name)
  if not Commands.handlers[key] and help then
    Commands.help[#Commands.help + 1] = help
  end
  Commands.handlers[key] = handler
end

local function HandleCommand(message)
  local command, argument = string.match(strtrim(message or ""), "^(%S*)%s*(.-)$")
  command = string.lower(command or "")
  if command == "" or command == "config" then
    ns.Config:Toggle()
  elseif command == "diag" then
    ns.Diagnostics:Run()
  elseif command == "debug" then
    HealsilusDB.debug = not HealsilusDB.debug
    ns.Print(HealsilusDB.debug and L.DEBUG_ON or L.DEBUG_OFF)
  elseif command == "lock" then
    local frames = ns.Profiles.active.frames
    frames.locked = not frames.locked
    ns.Events:Fire("SETTINGS_CHANGED", "frames")
    ns.Print(frames.locked and L.LOCKED or L.UNLOCKED)
  elseif command == "move" then
    ns.MoveMode:Toggle()
  elseif command == "toggle" then
    ns.Headers:SetEnabled(not ns.Headers.IsEnabled())
  elseif command == "preview" then
    local count = tonumber(argument)
    if count and count >= 1 then
      ns.Preview:Show(math.min(MAX_PREVIEW, math.floor(count)))
    else
      ns.Preview:Hide()
    end
  elseif command == "minimap" then
    ns.MinimapButton:SetHidden(not HealsilusDB.minimap.hide)
  else
    local handler = Commands.handlers[command]
    if handler then
      local ok, failure = pcall(handler, argument)
      if not ok then
        ns.RecordError("Command:" .. command, failure)
      end
    else
      ns.Print(L.HELP)
      for _, line in ipairs(Commands.help) do
        ns.Print(line)
      end
    end
  end
end
ns.HandleCommand = HandleCommand

SLASH_HEALSILUS1 = "/hs"
SLASH_HEALSILUS2 = "/healsilus"
SlashCmdList.HEALSILUS = HandleCommand

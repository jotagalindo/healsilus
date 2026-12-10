-- Comandos: /ars, /arsilus y /hs (el de Healsilus, que se mantiene). El núcleo tiene config (o nada: abre la
-- ventana), diag, debug, minimap, on, off y theme; los módulos añaden los suyos con Commands.Register (Curación: move,
-- toggle, lock, preview; Bolsas: bags).
local _, ns = ...
local L = ns.L

-- Comandos de los módulos: nombre en minúsculas → función(argumento).
local Commands = { handlers = {}, help = {} }
ns.Commands = Commands

-- /ars on|off <módulo>
local function SwitchModule(enabled)
  return function(argument)
    ns.Modules.SetEnabled(string.lower(argument), enabled)
  end
end

local function ToggleSettings()
  ns.Config:Toggle()
end

-- Nombres de los estilos generales para el chat: "flat (Plano), vanilla (Vanilla)".
local function ThemeList()
  local names = {}
  for _, option in ipairs(ns.Theme.Options()) do
    names[#names + 1] = string.format("%s (%s)", option.value, option.label)
  end
  return table.concat(names, ", ")
end

-- /ars theme [clave]: sin clave dice el activo y los que hay; con una, lo elige para toda la cuenta.
local function ChooseTheme(argument)
  local key = string.lower(argument)
  if key == "" then
    ns.Print(string.format(L.THEME_CURRENT, ns.Theme:Active().label, ThemeList()))
  elseif ns.Theme:Set(key) then
    ns.Print(string.format(L.THEME_CHOSEN, ns.Theme:Active().label))
  else
    ns.Print(string.format(L.THEME_UNKNOWN, argument, ThemeList()))
  end
end

local CORE_COMMANDS = {
  [""] = ToggleSettings,
  config = ToggleSettings,
  diag = function()
    ns.Diagnostics:Run()
  end,
  debug = function()
    -- Sin ArsilusDB (no se pudo cargar) no hay dónde guardar el interruptor: se dice.
    local db = ns.Database.db
    if not db then
      ns.Print(L.DEBUG_NO_SAVED_DATA)
      return
    end
    local core = db.global.core
    core.debug = not core.debug
    ns.Print(core.debug and L.DEBUG_ON or L.DEBUG_OFF)
  end,
  minimap = function()
    ns.MinimapButton:SetHidden(not ns.MinimapButton:IsHidden())
  end,
  on = SwitchModule(true),
  off = SwitchModule(false),
  theme = ChooseTheme,
}

-- help: línea que sale en la ayuda de /ars, después de la del núcleo. Un módulo no puede tapar un comando del
-- núcleo ni el de otro módulo.
function Commands.Register(name, handler, help)
  local key = string.lower(name)
  if CORE_COMMANDS[key] then
    error("Arsilus: /ars " .. key .. " is a core command")
  end
  if Commands.handlers[key] then
    error("Arsilus: /ars " .. key .. " is already registered by a module")
  end
  if help then
    Commands.help[#Commands.help + 1] = help
  end
  Commands.handlers[key] = handler
end

local function PrintHelp()
  ns.Print(L.HELP)
  for _, line in ipairs(Commands.help) do
    ns.Print(line)
  end
end

-- Cada comando va protegido: uno que falla se anota en /ars diag y no rompe los demás.
local function HandleCommand(message)
  local command, argument = string.match(strtrim(message or ""), "^(%S*)%s*(.-)$")
  command = string.lower(command or "")
  local handler = CORE_COMMANDS[command] or Commands.handlers[command]
  if not handler then
    PrintHelp()
    return
  end
  ns.Protect("Command:" .. command, handler, argument or "")
end
ns.HandleCommand = HandleCommand

SLASH_ARSILUS1 = "/ars"
SLASH_ARSILUS2 = "/arsilus"
SLASH_ARSILUS3 = "/hs"
SlashCmdList.ARSILUS = HandleCommand

-- Arranque de la curación: su apartado de los perfiles, el libro de hechizos antes de elegir perfil, sus marcos
-- cuando hay perfil, sus comandos (/ars move, toggle, lock, preview), su botón y su nota en la cabecera de la
-- ventana y su interruptor.
local _, ns = ...
local L = ns.L

local MAX_PREVIEW = 40

ns.Database.Register()

ns.Events:Register("LOGIN_STARTED", function()
  ns.Spells:Scan()
end)

ns.Events:Register("PROFILES_READY", function()
  -- Si su apartado no se pudo preparar (el error ya está en /ars diag), la curación no arranca en esta sesión y
  -- quedan los marcos de Blizzard.
  if not ns.SectionReady() then
    return
  end
  ns.UnitButton:Initialize()
  ns.Headers:Initialize()
end)

ns.Events:RegisterGameEvent("SPELLS_CHANGED", function()
  if not ns.Profiles.active then
    return
  end
  -- Solo si el libro cambió de verdad: el aviso llega a menudo sin cambios.
  if ns.Spells:Scan() == false then
    return
  end
  ns.Events:Fire("SPELLBOOK_UPDATED")
end)

-- Sin su apartado (ns.RequireSection) lock y preview solo avisan; move lo comprueba MoveMode:Start, que comparte
-- con el botón de la cabecera, y toggle pasa por Modules. Con la curación apagada en este personaje, move y preview
-- avisan (MoveMode:Start y Preview:Show, que comparten los botones de la ventana) y lock sigue: solo cambia un ajuste.
ns.Commands.Register("move", function()
  ns.MoveMode:Toggle()
end, L.HELP_HEALING)

ns.Commands.Register("toggle", function()
  ns.Modules.Toggle("healing")
end)

ns.Commands.Register("lock", function()
  if not ns.RequireSection() then
    return
  end
  local frames = ns.Profiles.active.frames
  frames.locked = not frames.locked
  ns.Events:Fire("SETTINGS_CHANGED", "frames")
  ns.Print(frames.locked and L.LOCKED or L.UNLOCKED)
end)

ns.Commands.Register("preview", function(argument)
  if not ns.RequireSection() then
    return
  end
  local count = tonumber(argument)
  if count and count >= 1 then
    ns.Preview:Show(math.min(MAX_PREVIEW, math.floor(count)))
  else
    ns.Preview:Hide()
  end
end)

ns.Config:AddHeaderButton(L.CONFIG_MOVE_FRAMES, 130, function()
  ns.MoveMode:Start()
end, "primary")

ns.Config:AddHeaderNote(function()
  if ns.Styles.activeName then
    return string.format(L.CONFIG_STYLE, ns.Styles.activeName)
  end
  return nil
end)

ns.Modules.Register("healing", {
  label = L.MODULE_NAME, order = 10, deferredInCombat = true,
  setEnabled = function(enabled)
    ns.Headers:ApplyEnabled(enabled)
  end,
})

local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus_Healing/Auras/MissingBuffs.lua",
}

local SPELLS = {
  [1126] = { name = "Marca de lo Salvaje" },
  [21849] = { name = "Don de lo Salvaje" },
  [467] = { name = "Espinas" },
}

-- Con las barras de verdad (Frames/UnitButton.lua), en el orden del TOC: MissingBuffs se carga antes.
local FILES_WITH_BARS = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus/Frames/Media.lua", "Arsilus/Frames/Curves.lua", "Arsilus_Healing/Auras/MissingBuffs.lua",
  "Arsilus_Healing/Frames/UnitButton.lua",
}

local function NoOp() end

-- options.withBars: carga UnitButton de verdad en vez de un ShowMissing falso.
local function LoadMissingBuffs(options)
  options = options or {}
  local environment = Stubs.NewEnvironment({ spells = SPELLS })
  -- visible = false: la unidad está lejos (otra parte del campo de batalla) y el cliente no tiene sus auras.
  local units = {
    party1 = { role = "TANK", auras = {} },
    party2 = { role = "DAMAGER", auras = { ["Don de lo Salvaje"] = true } },
  }
  environment.UnitExists = function(unit)
    return units[unit] ~= nil
  end
  environment.UnitIsVisible = function(unit)
    local visible = units[unit].visible
    if visible == nil then
      return true
    end
    return visible
  end
  environment.UnitIsConnected = function()
    return true
  end
  environment.UnitIsDeadOrGhost = function(unit)
    return units[unit].dead == true
  end
  environment.UnitGroupRolesAssigned = function(unit)
    return units[unit].role
  end
  -- Auras de cada unidad: true, lo lleva sin fin; un número, lo pusiste tú y se acaba entonces; una tabla, los campos
  -- del aura (sin isFromPlayerOrPlayerPet, lo puso otro). El cliente las da en orden, de la 1 a la última.
  local function AuraOf(name, aura)
    if type(aura) == "table" then
      return { name = name, spellId = aura.spellId, expirationTime = aura.expirationTime,
        isFromPlayerOrPlayerPet = aura.isFromPlayerOrPlayerPet or false }
    end
    return { name = name, expirationTime = type(aura) == "number" and aura or 0, isFromPlayerOrPlayerPet = true }
  end
  local function SortedNames(auras)
    local names = {}
    for name in pairs(auras) do
      names[#names + 1] = name
    end
    table.sort(names)
    return names
  end
  environment.C_UnitAuras = {
    GetAuraDataByIndex = function(unit, position, filter)
      assertEquals(filter, "HELPFUL")
      -- Como el cliente: de una unidad que no está a la vista no hay auras, lleve el buff o no.
      if units[unit].visible == false then
        return nil
      end
      local name = SortedNames(units[unit].auras)[position]
      return name and AuraOf(name, units[unit].auras[name]) or nil
    end,
    -- Lo que encaja con lo visto en el juego (Mala llevaba la Espinas 9910 de otro druida y Arsilus decía que le
    -- faltaba): la búsqueda por nombre solo encuentra el aura del hechizo que tú conoces con ese nombre, no la de
    -- otro rango u otra versión. MissingBuffs no la usa: está para que las pruebas fallen con el código de antes.
    GetAuraDataBySpellName = function(unit, name)
      if units[unit].visible == false then
        return nil
      end
      local aura = units[unit].auras[name]
      if not aura then
        return nil
      end
      if type(aura) == "table" and aura.spellId and not (SPELLS[aura.spellId] and SPELLS[aura.spellId].name == name) then
        return nil
      end
      return AuraOf(name, aura)
    end,
  }
  environment.GetTime = function()
    return 1000
  end
  environment.UnitIsUnit = function(unit, other)
    return unit == other
  end
  local ns = Loader.LoadAddons(environment, options.withBars and FILES_WITH_BARS or FILES).healing
  ns.Profiles = { active = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {}) }
  -- Ficheros del módulo que aquí no se cargan (en el juego siempre están): contenedores que el cliente no
  -- admite, clics y override de clics que no hacen nada. La prueba que los mira pone los suyos.
  ns.Containers = { IsSupported = function()
    return false
  end, ShowCover = NoOp, UpdateVisibility = NoOp }
  ns.ClickCast = { SetBuffSpells = NoOp }
  ns.DispelOverride = { Evaluate = NoOp, MarkDirty = NoOp }
  if options.withBars then
    ns.Styles = { active = ns.StyleData.DefaultStyle() }
    environment.UnitClass = function()
      return "Warrior", "WARRIOR"
    end
  else
    ns.UnitButton = { buttons = {}, UpdateColor = NoOp, ShowMissing = function(visual, shown, icon)
      visual.missingMark:SetShown(shown)
      visual.missingMark.icon = icon
    end }
  end
  ns.MissingBuffs:Resolve()
  return ns, environment, units
end

local function FakeRegion()
  local region = { shown = false }
  function region:SetShown(shown)
    self.shown = shown
  end
  function region:SetTexture(texture)
    self.texture = texture
  end
  function region:SetTexCoord() end
  function region:SetColorTexture() end
  return region
end

local function FakeButton(unit)
  local healthTexture = {}
  function healthTexture:SetVertexColor(red, green, blue)
    self.color = { red, green, blue }
  end
  local healthBar = {}
  function healthBar:GetStatusBarTexture()
    return healthTexture
  end
  return {
    unit = unit,
    healsilus = {
      missingMark = FakeRegion(), missingBorder = FakeRegion(), healthBar = healthBar,
      nativeFrame = FakeRegion(), nativeMark = FakeRegion(), nativeBorder = FakeRegion(),
    },
  }
end

describe("MissingBuffs.Compute", function()
  it("checks each buff only on the targets chosen for it", function()
    local ns = LoadMissingBuffs()
    local watched = {
      { label = "Marca", names = { "Marca", "Don" }, targets = "ALL" },
      { label = "Espinas", names = { "Espinas" }, targets = "TANKS" },
      { label = "Espiritu", names = { "Espiritu" }, targets = "HEALERS" },
      { label = "Armadura", names = { "Armadura" }, targets = "SELF" },
    }
    local function Nothing()
      return false
    end
    assertEquals(ns.MissingBuffs.Compute(watched, Nothing, { tank = true }), { "Marca", "Espinas" })
    assertEquals(ns.MissingBuffs.Compute(watched, Nothing, {}), { "Marca" })
    assertEquals(ns.MissingBuffs.Compute(watched, Nothing, { healer = true }), { "Marca", "Espiritu" })
    assertEquals(ns.MissingBuffs.Compute(watched, Nothing, { self = true }), { "Marca", "Armadura" })
    local function HasGift(name)
      return name == "Don"
    end
    assertEquals(ns.MissingBuffs.Compute(watched, HasGift, {}), {})
  end)

  it("picks the first missing buff for the 'missing buff' click", function()
    local ns = LoadMissingBuffs()
    assertEquals(ns.MissingBuffs.BuffSpellFor({ "Marca de lo Salvaje", "Espinas" }), "Marca de lo Salvaje")
    assertNil(ns.MissingBuffs.BuffSpellFor({}))
    assertNil(ns.MissingBuffs.BuffSpellFor(nil))
  end)

  it("picks the group version of the first missing buff for the group click", function()
    local ns = LoadMissingBuffs()
    assertEquals(ns.MissingBuffs.GroupSpellFor({ "Marca de lo Salvaje", "Espinas" }), "Don de lo Salvaje")
    -- Espinas no tiene versión de grupo: se pone la normal.
    assertEquals(ns.MissingBuffs.GroupSpellFor({ "Espinas" }), "Espinas")
    assertNil(ns.MissingBuffs.GroupSpellFor({}))
    assertNil(ns.MissingBuffs.GroupSpellFor(nil))
  end)

  it("fills the group clicks of a bar with the group version and the normal clicks with the buff", function()
    local ns = LoadMissingBuffs()
    local macros = {}
    ns.ClickCast = {
      SetBuffSpells = function(_, _, spell, groupSpell)
        macros.normal, macros.group = spell, groupSpell
      end,
    }
    local button = FakeButton("party1")
    ns.MissingBuffs:Evaluate(button)
    assertEquals(macros.normal, "Marca de lo Salvaje")
    assertEquals(macros.group, "Don de lo Salvaje")
  end)
end)

describe("MissingBuffs", function()
  it("resolves watched spells to localized names, including the group version", function()
    local ns = LoadMissingBuffs()
    assertEquals(ns.MissingBuffs.resolved, {
      { label = "Marca de lo Salvaje", names = { "Marca de lo Salvaje", "Don de lo Salvaje" }, targets = "ALL", icon = 136041 },
      { label = "Espinas", names = { "Espinas" }, targets = "TANKS", icon = 136041 },
    })
  end)

  it("drops watched spells the client does not know", function()
    local ns = LoadMissingBuffs()
    ns.Profiles.active.buffs.watched = { { spellID = 424242, targets = "ALL" } }
    assertEquals(ns.MissingBuffs:Resolve(), {})
  end)

  it("marks a tank missing Mark and Thorns, and accepts the group buff for others", function()
    local ns = LoadMissingBuffs()
    local tank, damager = FakeButton("party1"), FakeButton("party2")
    ns.MissingBuffs:Evaluate(tank)
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
    assertTrue(tank.healsilus.missingMark.shown)
    assertEquals(damager.healsilusMissing, {})
    assertFalse(damager.healsilus.missingMark.shown)
  end)

  it("freezes the last result in combat and while auras are secret", function()
    local ns, environment, units = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    units.party1.auras = { ["Marca de lo Salvaje"] = true, ["Espinas"] = true }
    environment.__state.inCombat = true
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
    environment.__state.inCombat = false
    local aurasSecret = true
    environment.C_Secrets = {
      ShouldAurasBeSecret = function()
        return aurasSecret
      end,
    }
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
    aurasSecret = false
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, {})
  end)

  -- WoW Forever es una versión con restricciones (HasSecretRestrictions siempre true), pero fuera de
  -- combate las auras se leen: eso no debe apagar el aviso de buffs.
  it("still reads auras on a client build that has secret restrictions", function()
    local ns, environment = LoadMissingBuffs()
    environment.C_Secrets = {
      HasSecretRestrictions = function()
        return true
      end,
      ShouldAurasBeSecret = function()
        return false
      end,
    }
    local tank = FakeButton("party1")
    assertTrue(ns.MissingBuffs.CanRead())
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
  end)

  it("keeps the last result when the client returns a secret aura", function()
    local ns, environment, units = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    units.party1.auras = { ["Marca de lo Salvaje"] = true, ["Espinas"] = true }
    environment.C_UnitAuras.GetAuraDataByIndex = function()
      return Stubs.MakeSecret()
    end
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
    assertEquals(tank.healsilusBuffRead, "SECRET")
  end)

  it("never compares secret roles or unit checks", function()
    local ns, environment = LoadMissingBuffs()
    environment.UnitGroupRolesAssigned = function()
      return Stubs.MakeSecret()
    end
    environment.UnitIsUnit = function()
      return Stubs.MakeSecret()
    end
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje" })
  end)

  it("treats a buff with a secret expiration time as present", function()
    local ns, environment = LoadMissingBuffs()
    ns.Profiles.active.buffs.refreshBelow = 5
    environment.C_UnitAuras.GetAuraDataByIndex = function(_, position)
      if position == 1 then
        return { name = "Marca de lo Salvaje", expirationTime = Stubs.MakeSecret(), isFromPlayerOrPlayerPet = true }
      end
      return nil
    end
    local damager = FakeButton("party2")
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(damager.healsilusMissing, {})
  end)

  it("only shows the mark out of combat and brings it back afterwards", function()
    local ns, environment = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.UnitButton.buttons[tank] = true
    ns.MissingBuffs:Evaluate(tank)
    assertTrue(tank.healsilus.missingMark.shown)
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertFalse(tank.healsilus.missingMark.shown)
    environment.__state.inCombat = true
    ns.MissingBuffs:Render(tank)
    assertFalse(tank.healsilus.missingMark.shown)
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(tank.healsilus.missingMark.shown)
  end)

  it("clears the mark for dead units and when the feature is off", function()
    local ns, _, units = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    units.party1.dead = true
    ns.MissingBuffs:Evaluate(tank)
    assertNil(tank.healsilusMissing)
    assertFalse(tank.healsilus.missingMark.shown)
    units.party1.dead = false
    ns.Profiles.active.buffs.enabled = false
    ns.MissingBuffs:Resolve()
    ns.MissingBuffs:Evaluate(tank)
    assertNil(tank.healsilusMissing)
  end)

  it("also warns when a buff has less time left than the chosen minutes", function()
    local ns, _, units = LoadMissingBuffs()
    units.party2.auras = { ["Marca de lo Salvaje"] = 1000 + 120 }
    local damager = FakeButton("party2")
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(damager.healsilusMissing, {})
    ns.Profiles.active.buffs.refreshBelow = 5
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(damager.healsilusMissing, { "Marca de lo Salvaje" })
    units.party2.auras = { ["Marca de lo Salvaje"] = 1000 + 600 }
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(damager.healsilusMissing, {})
  end)

  -- Caso del usuario en una mazmorra: otro druida había puesto al tanque un rango de Espinas más alto que el
  -- tuyo, y el juego no te dejaba ponerle el tuyo ("ya tiene un hechizo más poderoso"), pero como le quedaba
  -- poco salía que le faltaba. Lo de otro jugador nunca falta mientras lo lleve, le quede lo que le quede.
  it("never warns about a buff someone else put on, whatever its rank and time left", function()
    local ns, _, units = LoadMissingBuffs()
    ns.Profiles.active.buffs.refreshBelow = 5
    units.party1.auras = {
      ["Marca de lo Salvaje"] = { spellId = 9885, expirationTime = 1000 + 30 },
      ["Espinas"] = { spellId = 9910, expirationTime = 1000 + 30 },
    }
    units.party2.auras = { ["Don de lo Salvaje"] = { spellId = 21850, expirationTime = 1000 + 30 } }
    local tank, damager = FakeButton("party1"), FakeButton("party2")
    ns.MissingBuffs:Evaluate(tank)
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(tank.healsilusMissing, {})
    assertFalse(tank.healsilus.missingMark.shown)
    assertEquals(damager.healsilusMissing, {})
    -- El tuyo sí avisa antes de que se acabe: lo puedes volver a poner.
    units.party1.auras["Espinas"] = { spellId = 9910, expirationTime = 1000 + 30, isFromPlayerOrPlayerPet = true }
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Espinas" })
  end)

  -- Caso del usuario en una mazmorra (captura y /run del 2026-12-11): el tanque llevaba la Espinas 9910 de otro druida,
  -- el juego no te dejaba ponerle la tuya ("ya está activo un hechizo más poderoso") y Arsilus decía que le faltaba:
  -- buscarla por su nombre solo daba con la del hechizo que tú conoces. Se recorren sus buffs y vale el nombre.
  it("sees a buff another player put on with a rank or version you do not know", function()
    local ns, _, units = LoadMissingBuffs()
    ns.Profiles.active.buffs.refreshBelow = 1
    ns.Profiles.active.buffs.watched[2].targets = "ALL"
    ns.MissingBuffs:Resolve()
    units.party1.auras = {
      ["Espinas"] = { spellId = 9910, expirationTime = 1000 + 400 },
      ["Don de lo Salvaje"] = { spellId = 21850, expirationTime = 1000 + 1800 },
      ["Aura de devoción"] = { spellId = 10293, expirationTime = 0 },
    }
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, {})
    assertFalse(tank.healsilus.missingMark.shown)
    assertEquals(tank.healsilusBuffRead, "READ")
  end)

  -- En español la Marca tiene dos nombres que solo cambian en una mayúscula ("Marca de lo salvaje" en sus rangos de
  -- siempre y "Marca de lo Salvaje" en las versiones de Forever, 1291335 y 1310503): para el juego son la misma.
  it("matches a buff name whatever its capitals", function()
    local ns, _, units = LoadMissingBuffs()
    units.party1.auras = {
      ["MARCA DE LO salvaje"] = { spellId = 1291335, expirationTime = 0 },
      ["espinas"] = { spellId = 9910, expirationTime = 0 },
    }
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, {})
  end)

  -- Una aura de la que el cliente no deja leer el nombre puede ser cualquiera: no dice que lo lleve.
  it("skips a buff whose name the client hides", function()
    local ns, environment = LoadMissingBuffs()
    environment.C_UnitAuras.GetAuraDataByIndex = function(_, position)
      if position == 1 then
        return { name = Stubs.MakeSecret(), spellId = Stubs.MakeSecret(), expirationTime = 0 }
      elseif position == 2 then
        return { name = "Don de lo Salvaje", expirationTime = 0 }
      end
      return nil
    end
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Espinas" })
    assertEquals(tank.healsilusBuffRead, "READ")
  end)

  it("treats a buff whose caster is secret as someone else's", function()
    local ns, _, units = LoadMissingBuffs()
    ns.Profiles.active.buffs.refreshBelow = 5
    units.party1.auras = {
      ["Marca de lo Salvaje"] = { expirationTime = 1000 + 30, isFromPlayerOrPlayerPet = Stubs.MakeSecret() },
      ["Espinas"] = true,
    }
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, {})
    assertEquals(tank.healsilusBuffRead, "READ")
  end)

  it("groups aura changes into one delayed evaluation", function()
    local ns, environment = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:MarkDirty(tank)
    ns.MissingBuffs:MarkDirty(tank)
    assertEquals(#environment.__state.timers, 1)
    assertNil(tank.healsilusMissing)
    environment.__runTimers()
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
  end)

  it("joins a burst of group changes into one delayed refresh, and schedules again afterwards", function()
    local ns, environment = LoadMissingBuffs()
    local refreshes = 0
    ns.MissingBuffs.RefreshAll = function()
      refreshes = refreshes + 1
    end
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    environment.__fireEvent("PLAYER_ENTERING_WORLD")
    assertEquals(#environment.__state.timers, 1)
    environment.__runTimers()
    assertEquals(refreshes, 1)
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    environment.__runTimers()
    assertEquals(refreshes, 2)
  end)
end)

-- Campo de batalla (banda de 10): tras cada pelea no volvían las marcas, un compañero lejos salía sin
-- buff aunque lo llevaba y una barra podía enseñar lo que le faltaba a quien estaba antes en ella.
describe("MissingBuffs in a battleground raid", function()
  it("shows the marks again when combat ends, with the bars loaded after it as in the TOC", function()
    local ns, environment = LoadMissingBuffs({ withBars = true })
    local tank = FakeButton("party1")
    ns.UnitButton.buttons[tank] = true
    ns.MissingBuffs:Evaluate(tank)
    assertTrue(tank.healsilus.missingMark.shown)
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    assertFalse(tank.healsilus.missingMark.shown)
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(tank.healsilus.missingMark.shown)
    assertTrue(tank.healsilus.missingBorder.shown)
  end)

  it("does not call a teammate out of sight unbuffed: the client has no auras for them", function()
    local ns, environment, units = LoadMissingBuffs()
    units.party2.visible = false
    local damager = FakeButton("party2")
    ns.MissingBuffs:Evaluate(damager)
    assertNil(damager.healsilusMissing)
    assertFalse(damager.healsilus.missingMark.shown)
    environment.UnitIsVisible = function()
      return Stubs.MakeSecret()
    end
    ns.MissingBuffs:Evaluate(damager)
    assertNil(damager.healsilusMissing)
  end)

  it("keeps what it read while that same player is out of sight and reads again when they are back", function()
    local ns, _, units = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    units.party1.visible = false
    units.party1.auras = { ["Marca de lo Salvaje"] = true, ["Espinas"] = true }
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje", "Espinas" })
    units.party1.visible = true
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusMissing, {})
  end)

  it("never leaves one player's missing buffs on a bar that now shows someone else", function()
    local ns, environment, units = LoadMissingBuffs()
    local bar = FakeButton("party1")
    ns.MissingBuffs:Evaluate(bar)
    assertTrue(bar.healsilus.missingMark.shown)
    -- Cambia la banda: party1 es otra persona, que sí lleva la Marca, y ahora no se pueden leer auras.
    units.party1 = { role = "DAMAGER", auras = { ["Marca de lo Salvaje"] = true } }
    environment.C_Secrets = {
      ShouldAurasBeSecret = function()
        return true
      end,
    }
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    ns.MissingBuffs:Evaluate(bar)
    assertNil(bar.healsilusMissing)
    assertFalse(bar.healsilus.missingMark.shown)
  end)

  it("forgets the result of a bar that changes unit while auras cannot be read", function()
    local ns, environment = LoadMissingBuffs()
    local bar = FakeButton("party1")
    ns.MissingBuffs:Evaluate(bar)
    environment.__state.inCombat = true
    bar.unit = "party2"
    ns.MissingBuffs:Evaluate(bar)
    assertNil(bar.healsilusMissing)
    environment.__state.inCombat = false
    ns.MissingBuffs:Evaluate(bar)
    assertEquals(bar.healsilusMissing, {})
  end)

  -- Para /ars diag: distinguir en el juego "lejos" de "auras secretas" y de "no se podía leer".
  it("notes how the last read of each bar ended", function()
    local ns, environment, units = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusBuffRead, "READ")
    units.party1.visible = false
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusBuffRead, "FAR")
    units.party1.visible = true
    local reader = environment.C_UnitAuras.GetAuraDataByIndex
    environment.C_UnitAuras.GetAuraDataByIndex = function()
      return Stubs.MakeSecret()
    end
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusBuffRead, "SECRET")
    environment.C_UnitAuras.GetAuraDataByIndex = reader
    environment.__state.inCombat = true
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusBuffRead, "BLOCKED")
    environment.__state.inCombat = false
    units.party1.dead = true
    ns.MissingBuffs:Evaluate(tank)
    assertNil(tank.healsilusBuffRead)
  end)

  -- Tras un cambio en la banda el mismo token puede ser otra persona: lo leído antes ya no vale.
  it("forgets what it read of a unit out of sight once the raid changes", function()
    local ns, environment, units = LoadMissingBuffs()
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    units.party1.visible = false
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    ns.MissingBuffs:Evaluate(tank)
    assertNil(tank.healsilusMissing)
  end)
end)

-- Partida PvP en curso: las auras son secretas toda la partida, también fuera de combate, y de un aura secreta el
-- cliente no deja leer ni el nombre. Solo se leen los buffs que el juego marca como nunca secretos
-- (C_Secrets.ShouldSpellAuraBeSecret).
describe("MissingBuffs during a PvP match", function()
  local function LoadPvPMatch(neverSecret)
    local ns, environment, units = LoadMissingBuffs()
    local reader = environment.C_UnitAuras.GetAuraDataByIndex
    environment.C_UnitAuras.GetAuraDataByIndex = function(unit, position, filter)
      local aura = reader(unit, position, filter)
      if aura and not neverSecret[aura.name] then
        return { name = Stubs.MakeSecret(), spellId = Stubs.MakeSecret(), expirationTime = Stubs.MakeSecret(),
          isFromPlayerOrPlayerPet = Stubs.MakeSecret() }
      end
      return aura
    end
    environment.C_Secrets = {
      ShouldAurasBeSecret = function()
        return true
      end,
      ShouldSpellAuraBeSecret = function(name)
        return not neverSecret[name]
      end,
    }
    return ns, environment, units
  end

  it("reads the buffs the game never hides and skips the rest", function()
    local ns = LoadPvPMatch({ ["Marca de lo Salvaje"] = true, ["Don de lo Salvaje"] = true })
    local tank, damager = FakeButton("party1"), FakeButton("party2")
    ns.MissingBuffs:Evaluate(tank)
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje" })
    assertTrue(tank.healsilus.missingMark.shown)
    assertEquals(tank.healsilusBuffRead, "READ")
    assertEquals(damager.healsilusMissing, {})
  end)

  it("does not read a buff whose group version can be hidden", function()
    local ns = LoadPvPMatch({ ["Marca de lo Salvaje"] = true })
    local damager = FakeButton("party2")
    ns.MissingBuffs:Evaluate(damager)
    assertNil(damager.healsilusMissing)
    assertEquals(damager.healsilusBuffRead, "BLOCKED")
  end)

  it("reads nothing in combat even if the buff is never hidden", function()
    local ns, environment = LoadPvPMatch({ ["Marca de lo Salvaje"] = true, ["Don de lo Salvaje"] = true })
    environment.__state.inCombat = true
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertNil(tank.healsilusMissing)
    ns.MissingBuffs:MarkDirty(tank)
    assertEquals(#environment.__state.timers, 0)
  end)

  it("queues aura changes when a watched buff can still be read", function()
    local ns, environment = LoadPvPMatch({ ["Marca de lo Salvaje"] = true, ["Don de lo Salvaje"] = true })
    local tank = FakeButton("party1")
    ns.MissingBuffs:MarkDirty(tank)
    environment.__runTimers()
    assertEquals(tank.healsilusMissing, { "Marca de lo Salvaje" })
  end)

  it("records the error and reads nothing if the game refuses the secrecy question", function()
    local ns, environment = LoadPvPMatch({ ["Marca de lo Salvaje"] = true, ["Don de lo Salvaje"] = true })
    environment.C_Secrets.ShouldSpellAuraBeSecret = function()
      error("bad spell")
    end
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertNil(tank.healsilusMissing)
    assertEquals(ns.Diagnostics.errors[1].context, "MissingBuffs.ShouldSpellAuraBeSecret")
  end)

  -- Si ni la Marca se puede leer, el módulo pone la marca en todas las barras a la vista y el contenedor
  -- nativo (Auras/Containers.lua) dibuja encima la Marca de quien la lleva: solo queda a la vista en
  -- quien no la tiene. Nada de color de barra, tooltip ni clic de buff: el módulo no sabe a quién le falta.
  local function WithCovers(ns)
    local covers = {}
    ns.Containers = {
      IsSupported = function()
        return true
      end,
      ShowCover = function(_, button, shown)
        covers[button] = shown
      end,
    }
    return covers
  end

  it("marks every bar in sight and lets the game cover the bars of those who have the Mark", function()
    local ns, _, units = LoadPvPMatch({})
    local covers = WithCovers(ns)
    ns.MissingBuffs:Resolve()
    units.party2.visible = false
    local tank, damager = FakeButton("party1"), FakeButton("party2")
    ns.MissingBuffs:Evaluate(tank)
    ns.MissingBuffs:Evaluate(damager)
    assertTrue(tank.healsilus.missingMark.shown)
    assertEquals(tank.healsilus.missingMark.icon, 136041)
    assertTrue(covers[tank])
    assertNil(tank.healsilusMissing)
    assertEquals(tank.healsilusBuffRead, "NATIVE")
    assertFalse(damager.healsilus.missingMark.shown)
    assertFalse(covers[damager] == true)
    assertEquals(damager.healsilusBuffRead, "FAR")
  end)

  it("lets the buff clicks cast the Mark and the group click the Gift on every bar with the native mark", function()
    local ns, _, units = LoadPvPMatch({})
    WithCovers(ns)
    local macros = {}
    ns.ClickCast = {
      SetBuffSpells = function(_, button, spell, groupSpell)
        macros[button] = { spell or "", groupSpell or "" }
      end,
    }
    ns.MissingBuffs:Resolve()
    units.party2.visible = false
    local tank, damager = FakeButton("party1"), FakeButton("party2")
    ns.MissingBuffs:Evaluate(tank)
    ns.MissingBuffs:Evaluate(damager)
    assertEquals(macros[tank], { "Marca de lo Salvaje", "Don de lo Salvaje" })
    -- Lejos no hay marca: sus clics de buff se quedan vacíos (no se les escribe nada).
    assertNil(macros[damager])
    -- Si la barra se aleja, pierde la marca y sus clics de buff vuelven a no poner nada.
    units.party1.visible = false
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(macros[tank], { "", "" })
    -- Sin override: los clics normales siguen curando.
    assertNil(tank.healsilusMissing)
  end)

  it("keeps the native marks out of combat only", function()
    local ns, environment = LoadPvPMatch({})
    local covers = WithCovers(ns)
    ns.MissingBuffs:Resolve()
    local tank = FakeButton("party1")
    ns.UnitButton.buttons[tank] = true
    ns.MissingBuffs:Evaluate(tank)
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertFalse(tank.healsilus.missingMark.shown)
    assertFalse(covers[tank])
    environment.__state.inCombat = true
    ns.MissingBuffs:Evaluate(tank)
    assertFalse(tank.healsilus.missingMark.shown)
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(tank.healsilus.missingMark.shown)
    assertTrue(covers[tank])
  end)

  it("goes back to reading the buffs when the match ends", function()
    local ns, environment = LoadPvPMatch({})
    local covers = WithCovers(ns)
    ns.MissingBuffs:Resolve()
    local damager = FakeButton("party2")
    ns.MissingBuffs:Evaluate(damager)
    assertTrue(covers[damager])
    environment.C_Secrets.ShouldAurasBeSecret = function()
      return false
    end
    environment.C_UnitAuras.GetAuraDataByIndex = function(_, position)
      if position == 1 then
        return { name = "Don de lo Salvaje", expirationTime = 0 }
      end
      return nil
    end
    ns.MissingBuffs:Evaluate(damager)
    assertFalse(covers[damager])
    assertFalse(damager.healsilus.missingMark.shown)
    assertEquals(damager.healsilusBuffRead, "READ")
  end)

  it("does nothing natively without aura containers or a buff watched on everyone", function()
    local ns = LoadPvPMatch({})
    local tank = FakeButton("party1")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusBuffRead, "BLOCKED")
    WithCovers(ns)
    ns.Profiles.active.buffs.watched = { { spellID = 467, targets = "TANKS" } }
    ns.MissingBuffs:Resolve()
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(tank.healsilusBuffRead, "BLOCKED")
    assertFalse(tank.healsilus.missingMark.shown)
  end)

  it("gives the containers the Mark and Gift spells to draw over the mark", function()
    local ns = LoadPvPMatch({})
    local cover = ns.MissingBuffs:CoverInfo()
    assertEquals(cover.label, "Marca de lo Salvaje")
    assertTrue(cover.spellIDs[1126] and cover.spellIDs[21849])
    assertNil(cover.spellIDs[467])
  end)

  it("queues aura and range changes while the native marks are on", function()
    local ns, environment = LoadPvPMatch({})
    WithCovers(ns)
    ns.MissingBuffs:Resolve()
    local tank = FakeButton("party1")
    ns.MissingBuffs:MarkDirty(tank)
    assertEquals(#environment.__state.timers, 1)
  end)

  it("asks the game whether each buff can be hidden once, and again after the restrictions change", function()
    local ns, environment = LoadPvPMatch({ ["Marca de lo Salvaje"] = true, ["Don de lo Salvaje"] = true })
    local asked = 0
    local check = environment.C_Secrets.ShouldSpellAuraBeSecret
    environment.C_Secrets.ShouldSpellAuraBeSecret = function(name)
      asked = asked + 1
      return check(name)
    end
    local tank, damager = FakeButton("party1"), FakeButton("party2")
    ns.MissingBuffs:Evaluate(tank)
    local once = asked
    assertTrue(once > 0)
    ns.MissingBuffs:Evaluate(damager)
    ns.MissingBuffs:MarkDirty(tank)
    assertEquals(asked, once)
    assertEquals(damager.healsilusMissing, {})
    environment.__fireEvent("ADDON_RESTRICTION_STATE_CHANGED")
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(asked, 2 * once)
    ns.MissingBuffs:Resolve()
    ns.MissingBuffs:Evaluate(tank)
    assertEquals(asked, 3 * once)
  end)

  it("lists which watched buffs can be read while auras are secret", function()
    local ns = LoadPvPMatch({ ["Marca de lo Salvaje"] = true, ["Don de lo Salvaje"] = true })
    assertEquals(ns.MissingBuffs:AlwaysReadable(), {
      { label = "Marca de lo Salvaje", readable = true },
      { label = "Espinas", readable = false },
    })
  end)
end)

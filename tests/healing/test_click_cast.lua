local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua",
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Frames/ClickCast.lua",
}

local SPELLS = {
  [2893] = { name = "Suprimir veneno" },
  [8946] = { name = "Curar envenenamiento" },
  [774] = { name = "Rejuvenecimiento" },
}

local function LoadClickCast(spellbook)
  local environment = Stubs.NewEnvironment({ spells = SPELLS, spellbook = spellbook or {} })
  local ns = Loader.LoadAddons(environment, FILES).healing
  ns.Spells:Scan()
  ns.UnitButton = { buttons = {} }
  ns.Headers = { list = {} }
  return ns, environment
end

local function FakeResolver(binding)
  if binding.spellID == 999 then
    return nil
  end
  return "Spell" .. binding.spellID .. (binding.rank and ("(" .. binding.rank .. ")") or "")
end

local function AsPairs(attributes)
  local result = {}
  for _, attribute in ipairs(attributes) do
    result[#result + 1] = attribute.name .. "=" .. attribute.value
  end
  return result
end

describe("ClickCast.BuildAttributes", function()
  it("defaults left click to target and right click to the unit menu", function()
    local ns = LoadClickCast()
    assertEquals(AsPairs(ns.ClickCast.BuildAttributes({}, FakeResolver)), { "type1=target", "type2=togglemenu" })
  end)

  it("maps every binding kind with its modifier prefix in canonical order", function()
    local ns = LoadClickCast()
    local attributes = ns.ClickCast.BuildAttributes({
      ["1"] = { kind = "spell", spellID = 774 },
      ["4"] = { kind = "menu" },
      ["alt-2"] = { kind = "target" },
      ["ctrl-3"] = { kind = "macro", text = "/cast [@mouseover] Innervate" },
      ["shift-1"] = { kind = "spell", spellID = 8936, rank = 2 },
    }, FakeResolver)
    assertEquals(AsPairs(attributes), {
      "type1=spell", "spell1=Spell774", "type2=togglemenu", "type4=togglemenu",
      "alt-type2=target",
      "ctrl-type3=macro", "ctrl-macrotext3=/cast [@mouseover] Innervate",
      "shift-type1=spell", "shift-spell1=Spell8936(2)",
    })
  end)

  it("leaves a slot empty when its spell cannot be resolved", function()
    local ns = LoadClickCast()
    assertEquals(AsPairs(ns.ClickCast.BuildAttributes({ ["1"] = { kind = "spell", spellID = 999 } }, FakeResolver)), { "type2=togglemenu" })
  end)

  it("turns spells into a mouseover macro that also targets and/or cancels the blue cursor", function()
    local ns = LoadClickCast()
    local bindings = { ["shift-2"] = { kind = "spell", spellID = 774 } }
    assertEquals(AsPairs(ns.ClickCast.BuildAttributes(bindings, FakeResolver, { targetOnClick = true, avoidBlueCursor = true })), {
      "type1=target", "type2=togglemenu",
      "shift-type2=macro", "shift-macrotext2=/target [@mouseover]\n/cast Spell774\n/stopspelltarget",
      "arsilus-unit-macros=shift-macrotext2",
    })
    assertEquals(AsPairs(ns.ClickCast.BuildAttributes(bindings, FakeResolver, { targetOnClick = false, avoidBlueCursor = true })), {
      "type1=target", "type2=togglemenu",
      "shift-type2=macro", "shift-macrotext2=/cast [@mouseover] Spell774\n/stopspelltarget",
      "arsilus-unit-macros=shift-macrotext2",
    })
    assertEquals(AsPairs(ns.ClickCast.BuildAttributes(bindings, FakeResolver, { targetOnClick = false, avoidBlueCursor = false })), {
      "type1=target", "type2=togglemenu", "shift-type2=spell", "shift-spell2=Spell774",
    })
  end)
end)

describe("ClickCast.ResolveSpell", function()
  it("uses the fallback spell only when the main one is not learned", function()
    local binding = { kind = "spell", spellID = 2893, fallbackSpellID = 8946 }
    local ns = LoadClickCast({ { spellID = 8946, name = "Curar envenenamiento", subName = "" } })
    assertEquals(ns.ClickCast.ResolveSpell(binding), "Curar envenenamiento")
    ns = LoadClickCast({
      { spellID = 8946, name = "Curar envenenamiento", subName = "" },
      { spellID = 2893, name = "Suprimir veneno", subName = "" },
    })
    assertEquals(ns.ClickCast.ResolveSpell(binding), "Suprimir veneno")
    ns = LoadClickCast({})
    assertEquals(ns.ClickCast.ResolveSpell(binding), "Suprimir veneno")
  end)
end)

-- Botón seguro falso; con unit, ya tiene esa unidad (la que le da la cabecera).
local function FakeSecureFrame(unit)
  local frame = { attributes = { unit = unit } }
  function frame:SetAttribute(name, value)
    self.attributes[name] = value
  end
  function frame:GetAttribute(name)
    return self.attributes[name]
  end
  return frame
end

-- La cabecera da otra unidad a la barra: el juego ejecuta su fragmento seguro (UNIT_SNIPPET) en el entorno
-- restringido, también en combate.
local function HandUnit(ns, button, unit)
  button:SetAttribute("unit", unit)
  Stubs.RunRestricted(button, ns.ClickCast.UNIT_SNIPPET, "name,value", "unit", unit)
end

describe("ClickCast application", function()
  it("clears attributes from the previous profile before writing the new ones", function()
    local ns = LoadClickCast()
    local button = FakeSecureFrame()
    button.attributes.type3 = "macro"
    button.healsilusAttributeNames = { "type3" }
    ns.ClickCast.ApplyToButton(button, { { name = "type1", value = "target" } })
    assertEquals(button.attributes, { type1 = "target" })
    assertEquals(button.healsilusAttributeNames, { "type1" })
  end)

  it("stores the attributes on headers so new buttons can copy them", function()
    local ns = LoadClickCast()
    local header = FakeSecureFrame()
    ns.ClickCast.StoreOnHeader(header, { { name = "type1", value = "target" }, { name = "type2", value = "togglemenu" } })
    ns.ClickCast.StoreOnHeader(header, { { name = "type1", value = "spell" } })
    assertEquals(header.attributes, { ["hs-attr-count"] = 1, ["hs-attr-name-1"] = "type1", ["hs-attr-value-1"] = "spell" })
  end)

  it("applies the profile to every button and header, refusing to run in combat", function()
    local ns, environment = LoadClickCast()
    local button, header = FakeSecureFrame(), FakeSecureFrame()
    ns.UnitButton.buttons[button] = true
    ns.Headers.list[1] = header
    local profile = ns.Database.DefaultProfile()
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes, { type1 = "target", type2 = "togglemenu" })
    assertEquals(header.attributes["hs-attr-count"], 2)
    environment.__state.inCombat = true
    Harness.assertError(function()
      ns.ClickCast:Apply(profile)
    end, "in combat")
  end)

  it("lets a button created by the header adopt the current attribute names", function()
    local ns = LoadClickCast()
    ns.ClickCast:Apply(ns.Database.DefaultProfile())
    local button = FakeSecureFrame()
    ns.ClickCast:AdoptButton(button)
    assertEquals(button.healsilusAttributeNames, { "type1", "type2" })
  end)

  it("queues a refresh requested in combat and applies it afterwards", function()
    local ns, environment = LoadClickCast()
    local button = FakeSecureFrame()
    ns.UnitButton.buttons[button] = true
    ns.Profiles = { active = ns.Database.DefaultProfile() }
    environment.__state.inCombat = true
    ns.Events:Fire("SETTINGS_CHANGED", "bindings")
    assertEquals(button.attributes, {})
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(button.attributes.type1 == "target")
  end)

  it("turns the 'missing buff' click into a per-bar macro filled only out of combat", function()
    local ns, environment = LoadClickCast()
    local button = FakeSecureFrame()
    ns.UnitButton.buttons[button] = true
    local profile = ns.Database.DefaultProfile()
    profile.bindings["shift-3"] = { kind = "buff" }
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes["shift-type3"], "macro")
    assertEquals(button.attributes["shift-macrotext3"], "")
    assertTrue(ns.ClickCast:SetBuffSpells(button, "Espinas"))
    assertEquals(button.attributes["shift-macrotext3"], "/cast [@mouseover] Espinas")
    environment.__state.inCombat = true
    assertEquals(ns.ClickCast:SetBuffSpells(button, nil), false)
    assertEquals(button.attributes["shift-macrotext3"], "/cast [@mouseover] Espinas")
  end)

  it("fills the 'group version' clicks with their own macro", function()
    local ns = LoadClickCast()
    local button = FakeSecureFrame()
    ns.UnitButton.buttons[button] = true
    local profile = ns.Database.DefaultProfile()
    profile.bindings["3"] = { kind = "buff" }
    profile.bindings["shift-3"] = { kind = "buffGroup" }
    assertTrue(ns.Database.IsValidBinding(profile.bindings["shift-3"]))
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes["shift-type3"], "macro")
    assertEquals(button.attributes["shift-macrotext3"], "")
    ns.ClickCast:SetBuffSpells(button, "Marca de lo Salvaje", "Don de lo Salvaje")
    assertEquals(button.attributes.macrotext3, "/cast [@mouseover] Marca de lo Salvaje")
    assertEquals(button.attributes["shift-macrotext3"], "/cast [@mouseover] Don de lo Salvaje")
    -- Sin macro de grupo, el clic de grupo pone lo mismo que el normal.
    ns.ClickCast:SetBuffSpells(button, nil)
    assertEquals(button.attributes["shift-macrotext3"], "")
    -- Si solo cambia la macro de grupo, se reescribe aunque la normal sea la misma.
    ns.ClickCast:SetBuffSpells(button, "Marca de lo Salvaje", "Don de lo Salvaje")
    ns.ClickCast:SetBuffSpells(button, "Marca de lo Salvaje", "Dones")
    assertEquals(button.attributes["shift-macrotext3"], "/cast [@mouseover] Dones")
  end)

  it("does not write the same clicks again on buttons and headers", function()
    local ns = LoadClickCast()
    local button, header = FakeSecureFrame(), FakeSecureFrame()
    local writes = 0
    local function CountWrites(frame)
      local setAttribute = frame.SetAttribute
      frame.SetAttribute = function(self, name, value)
        writes = writes + 1
        setAttribute(self, name, value)
      end
    end
    CountWrites(button)
    CountWrites(header)
    ns.UnitButton.buttons[button] = true
    ns.Headers.list[1] = header
    local profile = ns.Database.DefaultProfile()
    profile.bindings["shift-3"] = { kind = "buff" }
    ns.ClickCast:Apply(profile)
    assertTrue(writes > 0)
    writes = 0
    ns.ClickCast:Apply(profile)
    assertEquals(writes, 0)
    -- La misma macro de buff tampoco se vuelve a escribir.
    ns.ClickCast:SetBuffSpells(button, "Espinas")
    writes = 0
    ns.ClickCast:SetBuffSpells(button, "Espinas")
    assertEquals(writes, 0)
    -- Con una macro escrita, el siguiente Apply devuelve el botón a la lista.
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes["shift-macrotext3"], "")
    -- Y la macro se vuelve a escribir (no se da por buena la de antes del Apply).
    ns.ClickCast:SetBuffSpells(button, "Espinas")
    assertEquals(button.attributes["shift-macrotext3"], "/cast [@mouseover] Espinas")
    -- Lo mismo al terminar un override de clics.
    ns.Profiles = { active = profile }
    ns.ClickCast:SetDispelOverride(button, "Curar envenenamiento")
    ns.ClickCast:SetDispelOverride(button, nil)
    assertEquals(button.attributes["shift-macrotext3"], "")
    ns.ClickCast:SetBuffSpells(button, "Espinas")
    assertEquals(button.attributes["shift-macrotext3"], "/cast [@mouseover] Espinas")
    -- Un clic nuevo se escribe en el botón y en la cabecera.
    profile.bindings["4"] = { kind = "target" }
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes.type4, "target")
    assertEquals(header.attributes["hs-attr-count"], 6)
  end)

  it("gives a button back its normal clicks after an override", function()
    local ns = LoadClickCast()
    local button = FakeSecureFrame()
    ns.UnitButton.buttons[button] = true
    ns.Profiles = { active = ns.Database.DefaultProfile() }
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.ClickCast:SetDispelOverride(button, "Curar envenenamiento")
    assertEquals(button.attributes.type1, "spell")
    ns.ClickCast:Apply(ns.Profiles.active)
    assertEquals(button.attributes.type1, "target")
    assertEquals(button.attributes.spell1, nil)
  end)
end)

describe("ClickCast macros aimed at the bar's own unit", function()
  local function TargetingProfile(ns)
    local profile = ns.Database.DefaultProfile()
    profile.clicks.targetOnClick = true
    profile.clicks.avoidBlueCursor = true
    profile.bindings["1"] = { kind = "spell", spellID = 774 }
    profile.bindings["ctrl-3"] = { kind = "macro", text = "/cast [@mouseover] Innervate" }
    profile.bindings["alt-1"] = { kind = "buff" }
    profile.bindings["alt-2"] = { kind = "buffGroup" }
    ns.Profiles = { active = profile }
    return profile
  end

  -- Lo que hace Forever con las líneas de la macro de un clic, como lo vio el usuario en el juego: /target
  -- selecciona aunque esté lejos; un /cast con la unidad escrita y fuera de alcance acaba en ti (lanzamiento
  -- automático sobre uno mismo); un /cast sin unidad va al objetivo y, fuera de alcance, da el error.
  local function RunClick(macro, inRange)
    local result = { target = nil, castOn = nil, problem = nil }
    for line in string.gmatch(macro, "[^\n]+") do
      local targeted = string.match(line, "^/target %[@([^%]]+)%]$")
      local unit, spell = string.match(line, "^/cast %[@([^%]]+)%] (.+)$")
      local plainSpell = string.match(line, "^/cast ([^%[].*)$")
      if targeted then
        result.target = targeted
      elseif unit then
        result.castOn = inRange[unit] and unit or "player"
        result.spell = spell
      elseif plainSpell then
        result.spell = plainSpell
        if inRange[result.target] then
          result.castOn = result.target
        else
          result.problem = "OUT_OF_RANGE"
        end
      end
    end
    return result
  end

  it("selects someone out of range and says out of range instead of casting on you", function()
    local ns = LoadClickCast({ { spellID = 774, name = "Rejuvenecimiento", subName = "" } })
    local button = FakeSecureFrame("party3")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(TargetingProfile(ns))
    ns.ClickCast:SetBuffSpells(button, "Marca de lo Salvaje", "Don de lo Salvaje")
    for _, name in ipairs({ "macrotext1", "alt-macrotext1", "alt-macrotext2" }) do
      local far = RunClick(button.attributes[name], { party3 = false })
      assertEquals(far.target, "party3", name)
      assertEquals(far.castOn, nil, name)
      assertEquals(far.problem, "OUT_OF_RANGE", name)
      local near = RunClick(button.attributes[name], { party3 = true })
      assertEquals(near.castOn, "party3", name)
    end
    ns.ClickCast:SetDispelOverride(button, "Revivir")
    local revive = RunClick(button.attributes.macrotext1, { party3 = false })
    assertEquals({ revive.target, revive.castOn, revive.problem }, { "party3", nil, "OUT_OF_RANGE" })
  end)

  it("targets the bar's unit by its token, so a click selects someone out of range", function()
    local ns = LoadClickCast({ { spellID = 774, name = "Rejuvenecimiento", subName = "" } })
    local button = FakeSecureFrame("party3")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(TargetingProfile(ns))
    -- Con [@mouseover], fuera de alcance /target no lo seleccionaba; con el token, sí. El /cast va al objetivo.
    assertEquals(button.attributes.macrotext1, "/target [@party3]\n/cast Rejuvenecimiento\n/stopspelltarget")
    -- La macro que escribe el jugador se queda como la escribió.
    assertEquals(button.attributes["ctrl-macrotext3"], "/cast [@mouseover] Innervate")
    assertEquals(button.attributes["arsilus-unit-macros"], "macrotext1,alt-macrotext1,alt-macrotext2")
  end)

  it("lets the header store the macros aimed at the mouse, for the snippet to aim them at each new bar", function()
    local ns = LoadClickCast({ { spellID = 774, name = "Rejuvenecimiento", subName = "" } })
    local header = FakeSecureFrame()
    ns.Headers.list[1] = header
    ns.ClickCast:Apply(TargetingProfile(ns))
    local stored = {}
    for position = 1, header.attributes["hs-attr-count"] do
      stored[header.attributes["hs-attr-name-" .. position]] = header.attributes["hs-attr-value-" .. position]
    end
    assertEquals(stored.macrotext1, "/target [@mouseover]\n/cast Rejuvenecimiento\n/stopspelltarget")
    assertEquals(stored["arsilus-unit-macros"], "macrotext1,alt-macrotext1,alt-macrotext2")
  end)

  it("aims the macros at the new unit in the secure snippet when the header hands the bar another one in combat", function()
    local ns, environment = LoadClickCast({ { spellID = 774, name = "Rejuvenecimiento", subName = "" } })
    local button = FakeSecureFrame("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(TargetingProfile(ns))
    ns.ClickCast:SetBuffSpells(button, "Marca de lo Salvaje", "Don de lo Salvaje")
    environment.__state.inCombat = true
    HandUnit(ns, button, "raid12")
    assertEquals(button.attributes.macrotext1, "/target [@raid12]\n/cast Rejuvenecimiento\n/stopspelltarget")
    assertEquals(button.attributes["alt-macrotext1"], "/target [@raid12]\n/cast Marca de lo Salvaje\n/stopspelltarget")
    assertEquals(button.attributes["alt-macrotext2"], "/target [@raid12]\n/cast Don de lo Salvaje\n/stopspelltarget")
    assertEquals(button.attributes["ctrl-macrotext3"], "/cast [@mouseover] Innervate")
    -- Sin unidad (la cabecera esconde la barra), vuelven a apuntar al ratón.
    HandUnit(ns, button, nil)
    assertEquals(button.attributes.macrotext1, "/target [@mouseover]\n/cast Rejuvenecimiento\n/stopspelltarget")
    -- Cualquier otro atributo no toca las macros.
    Stubs.RunRestricted(button, ns.ClickCast.UNIT_SNIPPET, "name,value", "type1", "macro")
    assertEquals(button.attributes.macrotext1, "/target [@mouseover]\n/cast Rejuvenecimiento\n/stopspelltarget")
  end)

  it("aims the snippet and the addon code the same way", function()
    local ns = LoadClickCast()
    local macro = ns.ClickCast.SpellMacro("Toque de sanación(Rango 4)", { targetOnClick = true, avoidBlueCursor = true })
    for _, unit in ipairs({ "player", "party4", "raid40", "partypet2", "target", "focus" }) do
      local button = FakeSecureFrame()
      button.attributes.macrotext1 = macro
      button.attributes["arsilus-unit-macros"] = "macrotext1"
      HandUnit(ns, button, unit)
      assertEquals(button.attributes.macrotext1, ns.ClickCast.ForUnit(macro, unit), unit)
    end
  end)

  it("makes the buff clicks target and avoid the blue cursor like the other clicks", function()
    local ns = LoadClickCast()
    local button = FakeSecureFrame("party2")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(TargetingProfile(ns))
    ns.ClickCast:SetBuffSpells(button, "Espinas")
    assertEquals(button.attributes["alt-macrotext1"], "/target [@party2]\n/cast Espinas\n/stopspelltarget")
    -- Espinas no tiene versión de grupo: el clic de grupo pone la normal.
    assertEquals(button.attributes["alt-macrotext2"], "/target [@party2]\n/cast Espinas\n/stopspelltarget")
    ns.ClickCast:SetBuffSpells(button, nil)
    assertEquals(button.attributes["alt-macrotext1"], "")
  end)

  it("aims the click override (cure, buff or resurrection) at the bar's unit", function()
    local ns = LoadClickCast()
    local button = FakeSecureFrame("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(TargetingProfile(ns))
    ns.ClickCast:SetDispelOverride(button, "Revivir")
    assertEquals(button.attributes["shift-macrotext2"], "/target [@party1]\n/cast Revivir\n/stopspelltarget")
    -- Todos los clics son del override, también el de la macro del jugador.
    assertEquals(button.attributes["ctrl-macrotext3"], "/target [@party1]\n/cast Revivir\n/stopspelltarget")
    HandUnit(ns, button, "party4")
    assertEquals(button.attributes["shift-macrotext2"], "/target [@party4]\n/cast Revivir\n/stopspelltarget")
    -- Al acabar el override, la macro del jugador vuelve tal cual.
    ns.ClickCast:SetDispelOverride(button, nil)
    assertEquals(button.attributes["ctrl-macrotext3"], "/cast [@mouseover] Innervate")
    assertEquals(button.attributes.macrotext1, "/target [@party4]\n/cast Rejuvenecimiento\n/stopspelltarget")
  end)
end)

-- Rejuvenecimiento con los niveles de vanilla a los que se aprende cada rango (4, 10 y 16).
describe("ClickCast ranks chosen by the level of each bar's unit", function()
  local LEVELED_SPELLS = {
    [774] = { name = "Rejuvenecimiento", level = 4 },
    [1058] = { name = "Rejuvenecimiento", level = 10 },
    [1430] = { name = "Rejuvenecimiento", level = 16 },
  }
  local LEVELED_BOOK = {
    { spellID = 774, name = "Rejuvenecimiento", subName = "Rango 1" },
    { spellID = 1058, name = "Rejuvenecimiento", subName = "Rango 2" },
    { spellID = 1430, name = "Rejuvenecimiento", subName = "Rango 3" },
  }

  local function LoadLeveled(unitLevels)
    local environment = Stubs.NewEnvironment({ spells = LEVELED_SPELLS, spellbook = LEVELED_BOOK, unitLevels = unitLevels })
    local ns = Loader.LoadAddons(environment, FILES).healing
    ns.Spells:Scan()
    ns.UnitButton = { buttons = {} }
    ns.Headers = { list = {} }
    return ns, environment
  end

  local function LeveledProfile(ns, options)
    local profile = ns.Database.DefaultProfile()
    profile.bindings["1"] = { kind = "spell", spellID = 1430, byLevel = true }
    profile.bindings["2"] = { kind = "spell", spellID = 1430 }
    for key, value in pairs(options or {}) do
      profile.clicks[key] = value
    end
    ns.Profiles = { active = profile }
    return profile
  end

  local function Button(ns, unit)
    local button = FakeSecureFrame(unit)
    ns.UnitButton.buttons[button] = true
    return button
  end

  it("accepts a binding by level, but not together with a fixed rank", function()
    local ns = LoadLeveled()
    assertTrue(ns.Database.IsValidBinding({ kind = "spell", spellID = 774, byLevel = true }))
    assertEquals(ns.Database.IsValidBinding({ kind = "spell", spellID = 774, byLevel = "yes" }), false)
    assertEquals(ns.Database.IsValidBinding({ kind = "spell", spellID = 774, byLevel = true, rank = 2 }), false)
  end)

  it("casts on each bar the rank that fits the level of its unit", function()
    local ns = LoadLeveled({ party1 = 12, party2 = 60 })
    local low, high, header = Button(ns, "party1"), Button(ns, "party2"), FakeSecureFrame()
    ns.Headers.list[1] = header
    ns.ClickCast:Apply(LeveledProfile(ns))
    assertEquals(low.attributes.spell1, "Rejuvenecimiento(Rango 2)")
    assertEquals(high.attributes.spell1, "Rejuvenecimiento")
    -- El clic sin rango por nivel sigue con el más alto en todas.
    assertEquals(low.attributes.spell2, "Rejuvenecimiento")
    -- La cabecera guarda el más alto: es lo que copia una barra nueva hasta que se le pone su rango.
    assertEquals(header.attributes["hs-attr-value-2"], "Rejuvenecimiento")
  end)

  it("puts the rank inside the macro aimed at the bar's unit", function()
    local ns = LoadLeveled({ party3 = 5 })
    local button = Button(ns, "party3")
    ns.ClickCast:Apply(LeveledProfile(ns, { targetOnClick = true, avoidBlueCursor = true }))
    -- Con "Seleccionar al lanzar", el /cast va sin unidad: al objetivo que acaba de seleccionar el /target.
    assertEquals(button.attributes.macrotext1, "/target [@party3]\n/cast Rejuvenecimiento(Rango 1)\n/stopspelltarget")
    -- El fragmento seguro cambia la unidad sin tocar el rango.
    HandUnit(ns, button, "party4")
    assertEquals(button.attributes.macrotext1, "/target [@party4]\n/cast Rejuvenecimiento(Rango 1)\n/stopspelltarget")
  end)

  it("gives the highest rank to a bar without unit or whose level is secret", function()
    local ns, environment = LoadLeveled({ party1 = 12 })
    local empty, hidden = Button(ns, nil), Button(ns, "party1")
    environment.UnitLevel = function()
      return Stubs.MakeSecret()
    end
    ns.ClickCast:Apply(LeveledProfile(ns))
    assertEquals(empty.attributes.spell1, "Rejuvenecimiento")
    assertEquals(hidden.attributes.spell1, "Rejuvenecimiento")
  end)

  it("follows a level up and waits for the end of combat to fix a bar that changed unit", function()
    local ns, environment = LoadLeveled({ party1 = 12, party2 = 5 })
    local button = Button(ns, "party1")
    ns.ClickCast:Apply(LeveledProfile(ns))
    environment.__state.unitLevels.party1 = 16
    environment.__fireEvent("UNIT_LEVEL", "party1")
    assertEquals(button.attributes.spell1, "Rejuvenecimiento")
    -- En combate la cabecera le da otra persona: el código seguro no sabe su nivel, el rango espera.
    environment.__state.inCombat = true
    button:SetAttribute("unit", "party2")
    ns.ClickCast:UpdateRanks(button)
    assertEquals(button.attributes.spell1, "Rejuvenecimiento")
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertEquals(button.attributes.spell1, "Rejuvenecimiento(Rango 1)")
  end)

  it("does not write the ranks again when nothing changed", function()
    local ns, environment = LoadLeveled({ party1 = 12 })
    local button = Button(ns, "party1")
    ns.ClickCast:Apply(LeveledProfile(ns))
    local writes = 0
    local setAttribute = button.SetAttribute
    button.SetAttribute = function(self, name, value)
      writes = writes + 1
      setAttribute(self, name, value)
    end
    environment.__fireEvent("UNIT_LEVEL", "party1")
    ns.ClickCast:UpdateRanks(button)
    ns.ClickCast:Apply(ns.Profiles.active)
    assertEquals(writes, 0)
  end)

  it("fixes the rank of a button the header created with the copied clicks", function()
    local ns = LoadLeveled({ party1 = 12 })
    ns.ClickCast:Apply(LeveledProfile(ns))
    local button = FakeSecureFrame("party1")
    button.attributes.type1, button.attributes.spell1 = "spell", "Rejuvenecimiento"
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:AdoptButton(button)
    ns.ClickCast:UpdateRanks(button)
    assertEquals(button.attributes.spell1, "Rejuvenecimiento(Rango 2)")
  end)

  it("gives a bar its rank back after a click override", function()
    local ns = LoadLeveled({ party1 = 12 })
    local button = Button(ns, "party1")
    ns.ClickCast:Apply(LeveledProfile(ns))
    ns.ClickCast:SetDispelOverride(button, "Curar envenenamiento")
    assertEquals(button.attributes.spell1, "Curar envenenamiento")
    -- Durante el override nada vuelve a poner el rango.
    ns.ClickCast:UpdateRanks(button)
    assertEquals(button.attributes.spell1, "Curar envenenamiento")
    ns.ClickCast:SetDispelOverride(button, nil)
    assertEquals(button.attributes.spell1, "Rejuvenecimiento(Rango 2)")
  end)

  it("gives a bar the highest rank back when the click stops following the level", function()
    local ns = LoadLeveled({ party1 = 12 })
    local button = Button(ns, "party1")
    local profile = LeveledProfile(ns)
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes.spell1, "Rejuvenecimiento(Rango 2)")
    profile.bindings["1"] = { kind = "spell", spellID = 1430 }
    ns.ClickCast:Apply(profile)
    assertEquals(button.attributes.spell1, "Rejuvenecimiento")
  end)

  it("follows a newly learned rank", function()
    local ns, environment = LoadLeveled({ party1 = 12 })
    -- Un libro propio con solo el rango 1: esta prueba lo cambia.
    local book = { LEVELED_BOOK[1] }
    environment.__state.spellbook = book
    ns.Spells:Scan()
    local button = Button(ns, "party1")
    ns.ClickCast:Apply(LeveledProfile(ns))
    assertEquals(button.attributes.spell1, "Rejuvenecimiento")
    book[2] = LEVELED_BOOK[2]
    book[3] = LEVELED_BOOK[3]
    ns.Spells:Scan()
    ns.ClickCast:Apply(ns.Profiles.active)
    assertEquals(button.attributes.spell1, "Rejuvenecimiento(Rango 2)")
  end)
end)

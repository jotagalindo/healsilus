-- La ventana de Buscar grupo de Forever para las pruebas del módulo de grupos y las de punta a punta. Solo lo que
-- existe en la rama forever de wow-ui-source:
--   * C_AddOns.IsAddOnLoaded (Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua): da (cargándose o cargado,
--     cargado);
--   * C_LFGList.GetFilteredSearchResults, GetSearchResultInfo y GetSearchResultPlayerInfo
--     (LFGListInfoDocumentation.lua; las dos últimas, secretas dentro de una mazmorra o banda);
--   * Blizzard_GroupFinder_VanillaStyle (se carga a demanda, con su ADDON_LOADED): LFGBrowseFrame (hijo de
--     LFGParentFrame) y su UpdateResultList, que pide la lista, la ordena con la global LFGBrowseUtil_SortSearchResults
--     y pinta una fila por entrada (reciclándolas) con la global LFGBrowseSearchEntry_Update, como en
--     Blizzard_LFGVanilla_Browse.lua; cada fila lleva resultID y DataDisplay (sus iconos de rol, Mainline/
--     Blizzard_LFGVanilla_Browse.xml);
--   * LOCALIZED_CLASS_NAMES_MALE (Blizzard_FrameXMLBase/Constants.lua).
local FakeFrames = require("fake_frames")
local Stubs = require("wow_stubs")

local GroupFinderWorld = {}

GroupFinderWorld.BLIZZARD_ADDON = "Blizzard_GroupFinder_VanillaStyle"

GroupFinderWorld.CLASS_NAMES = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}

-- Pone la API en el entorno. Devuelve el mundo:
--   * world.results[id] = { members = { "WARRIOR", "DRUID", ... }, hasSelf = bool, secret = bool }: secret hace
--     secretos hasSelf y numMembers; un miembro "SECRET" tiene la clase secreta y uno false no devuelve nada;
--   * world.order: los id de la lista, en el orden en que los da el cliente;
--   * world.rows: las filas pintadas (se reciclan), world.sorts: cuántas veces se ordenó;
--   * world:Load(): carga la ventana (globales, marco y su ADDON_LOADED), abierta;
--   * world:Search(): la lista como llega con LFG_LIST_SEARCH_RESULTS_RECEIVED (UpdateResultList);
--   * world:Shown(): los id de las filas a la vista, en orden.
function GroupFinderWorld.Install(environment)
  local state = environment.__state
  local world = { results = {}, order = {}, rows = {}, sorts = 0, loaded = false }
  environment.LOCALIZED_CLASS_NAMES_MALE = GroupFinderWorld.CLASS_NAMES
  environment.C_AddOns = {
    IsAddOnLoaded = function(name)
      local loaded = name == GroupFinderWorld.BLIZZARD_ADDON and world.loaded
      return loaded, loaded
    end,
  }
  environment.C_LFGList = {
    GetFilteredSearchResults = function()
      local list = {}
      for position, resultID in ipairs(world.order) do
        list[position] = resultID
      end
      return #list, list
    end,
    GetSearchResultInfo = function(resultID)
      local result = world.results[resultID]
      if not result then
        return nil
      end
      if result.secret then
        return { searchResultID = resultID, hasSelf = Stubs.MakeSecret(), numMembers = Stubs.MakeSecret() }
      end
      return { searchResultID = resultID, hasSelf = result.hasSelf == true, numMembers = #result.members }
    end,
    GetSearchResultPlayerInfo = function(resultID, member)
      local result = world.results[resultID]
      local classFile = result and result.members[member]
      if not classFile then
        return nil
      end
      if classFile == "SECRET" then
        return { classFilename = Stubs.MakeSecret(), level = 60 }
      end
      return { classFilename = classFile, level = 60, name = classFile .. member }
    end,
  }

  local function Row(position)
    local row = world.rows[position]
    if not row then
      row = FakeFrames.New(state, "Button", nil, environment.LFGBrowseFrame.ScrollBox)
      row.DataDisplay = FakeFrames.New(state, "Frame", nil, row)
      world.rows[position] = row
    end
    return row
  end

  function world:Load()
    environment.LFGParentFrame = FakeFrames.New(state, "Frame", "LFGParentFrame", environment.UIParent)
    local browse = FakeFrames.New(state, "Frame", "LFGBrowseFrame", environment.LFGParentFrame)
    browse.ScrollBox = FakeFrames.New(state, "Frame", nil, browse)
    environment.LFGBrowseUtil_SortSearchResults = function()
      world.sorts = world.sorts + 1
    end
    environment.LFGBrowseSearchEntry_Update = function(entry)
      entry:Show()
    end
    function browse:UpdateResultList()
      self.totalResults, self.results = environment.C_LFGList.GetFilteredSearchResults()
      environment.LFGBrowseUtil_SortSearchResults(self.results)
      for position, resultID in ipairs(self.results) do
        local row = Row(position)
        row.resultID = resultID
        environment.LFGBrowseSearchEntry_Update(row)
      end
      for position = #self.results + 1, #world.rows do
        world.rows[position]:Hide()
      end
    end
    self.loaded = true
    environment.__fireEvent("ADDON_LOADED", GroupFinderWorld.BLIZZARD_ADDON)
  end

  function world:Search()
    environment.LFGBrowseFrame:UpdateResultList()
  end

  function world:Shown()
    local shown = {}
    for _, row in ipairs(self.rows) do
      if row:IsShown() then
        shown[#shown + 1] = row.resultID
      end
    end
    return shown
  end

  return world
end

return GroupFinderWorld

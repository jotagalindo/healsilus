-- Pestaña Perfiles: perfil de clase o propio, perfiles por especialización (con el nombre de su rama de talentos),
-- copiar, restablecer, exportar e importar el perfil editado. A la derecha, los perfiles guardados de cada clase (un
-- desplegable de clases), con cuál se usa ahora y cuál se edita, un botón para editar cualquiera de tu clase sin
-- dejar de usar el tuyo y otro para copiarlo en el editado.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabProfiles = { stack = nil, specText = nil, savedClass = nil, saved = nil }
ns.TabProfiles = TabProfiles

-- Recuadro de perfiles guardados: a la derecha de los botones (que llegan a 310 px) y hasta el borde del panel
-- (780 px). Caben 14 filas de 26 px debajo del desplegable (506 px de alto); el resto se cuenta en una línea.
local SAVED_X, SAVED_WIDTH, SAVED_ROW_HEIGHT, SAVED_MAX_ROWS = 330, 450, 26, 14
local SAVED_DROPDOWN_HEIGHT, SAVED_BUTTON_WIDTH, SAVED_BUTTON_GAP = 50, 64, 6

local function Character()
  return ns.Profiles:Character()
end

-- Pide confirmación y copia el perfil guardado source (una entrada de ListCopySources o ListSaved) en el editado.
local function ConfirmCopy(source)
  local label = ns.Config.DescribeCopySource(source)
  Widgets.Confirm(string.format(L.PROFILES_COPY_CONFIRM, ns.Config.DescribeEditing(), label), function()
    ns.Profiles:CopyFrom(source.profile)
  end)
end

local function OpenCopyMenu(owner)
  Widgets.OpenMenu(owner, function(root)
    local sources = ns.Profiles:ListCopySources()
    if #sources == 0 then
      root:CreateTitle(L.PROFILES_NO_SOURCES)
      return
    end
    for _, source in ipairs(sources) do
      root:CreateButton(ns.Config.DescribeCopySource(source), function()
        ConfirmCopy(source)
      end)
    end
  end)
end

-- Clase que enseña el recuadro de perfiles guardados: la elegida en el desplegable o, si no, la tuya.
function TabProfiles.SavedClass()
  return TabProfiles.savedClass or ns.Profiles.classToken
end

-- Opciones del desplegable: las clases con algún perfil guardado (y la tuya), por su nombre.
function TabProfiles.ClassOptions()
  local options, seen = {}, {}
  local function Add(classToken)
    if classToken ~= nil and not seen[classToken] then
      seen[classToken] = true
      options[#options + 1] = { value = classToken, label = ns.Config.ClassName(classToken) }
    end
  end
  Add(ns.Profiles.classToken)
  for _, classToken in ipairs(ns.Profiles:SavedClasses()) do
    Add(classToken)
  end
  table.sort(options, function(left, right)
    return left.label < right.label
  end)
  return options
end

-- Editar una fila: la especialización aún sin perfil lo estrena (EditSpec); las demás, su perfil.
function TabProfiles.EditEntry(entry)
  if entry.missing then
    ns.Profiles:EditSpec(entry.specIndex)
  else
    ns.Profiles:Edit(entry.profile)
  end
end

local function CreateSavedRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(SAVED_WIDTH - 2 * Widgets.SECTION_PADDING, SAVED_ROW_HEIGHT)
  row.text = Widgets.Label(row, "", "GameFontHighlightSmall")
  row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.text:SetPoint("RIGHT", row, "RIGHT", -(2 * (SAVED_BUTTON_WIDTH + SAVED_BUTTON_GAP)), 0)
  row.text:SetWordWrap(false)
  row.copy = Widgets.Button(row, L.PROFILES_COPY_ROW, SAVED_BUTTON_WIDTH, function()
    if row.entry then
      ConfirmCopy(row.entry)
    end
  end)
  row.copy:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.edit = Widgets.Button(row, L.PROFILES_EDIT_ROW, SAVED_BUTTON_WIDTH, function()
    if row.entry then
      TabProfiles.EditEntry(row.entry)
    end
  end)
  row.edit:SetPoint("RIGHT", row.copy, "LEFT", -SAVED_BUTTON_GAP, 0)
  return row
end

-- Texto de una fila: de qué es y si está en uso, se edita o aún no existe.
function TabProfiles.SavedLabel(entry)
  local label = ns.Config.DescribeCopySource(entry)
  if entry.missing then
    return string.format(L.PROFILES_MISSING_ROW, label)
  end
  if entry.active then
    return string.format(L.PROFILES_IN_USE, label)
  end
  if entry.editing then
    return string.format(L.PROFILES_EDITING_ROW, label)
  end
  return label
end

-- Editar: en los de tu clase que no se editan ya. Copiar: en los que existen y no son el editado (no se copia sobre
-- sí mismo). El botón Editar del que está en uso vuelve a él.
local function PaintSavedRow(row, entry)
  row.entry = entry
  row.text:SetText(TabProfiles.SavedLabel(entry))
  row.edit:SetShown(entry.editable and not entry.editing)
  row.copy:SetShown(not entry.missing and not entry.editing)
end

local function BuildSaved(panel)
  local section = Widgets.Section(panel, L.PROFILES_SAVED, SAVED_WIDTH)
  section.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", SAVED_X, 0)
  section:Add(Widgets.Dropdown(section.frame, L.PROFILES_SAVED_CLASS, 200, TabProfiles.ClassOptions,
    TabProfiles.SavedClass, function(classToken)
      TabProfiles.savedClass = classToken
      TabProfiles.RefreshSaved()
    end), SAVED_DROPDOWN_HEIGHT)
  local more = Widgets.Label(section.frame, "", "GameFontDisableSmall")
  TabProfiles.saved = { section = section, rows = Widgets.RowPool(section.frame, CreateSavedRow), more = more }
end

-- Repinta la lista de la clase elegida (también tras copiar o cambiar de perfil: cambia cuál está en uso).
function TabProfiles.RefreshSaved()
  local saved = TabProfiles.saved
  local entries = ns.Profiles:ListSaved(TabProfiles.SavedClass())
  local shown = {}
  for position = 1, math.min(#entries, SAVED_MAX_ROWS) do
    shown[position] = entries[position]
  end
  local top = saved.section.y
  saved.rows:Render(shown, PaintSavedRow, Widgets.SECTION_PADDING, top, SAVED_ROW_HEIGHT)
  local bottom = top - #shown * SAVED_ROW_HEIGHT
  local hidden = #entries - #shown
  saved.more:ClearAllPoints()
  saved.more:SetPoint("TOPLEFT", saved.section.frame, "TOPLEFT", Widgets.SECTION_PADDING, bottom - 4)
  saved.more:SetText(hidden > 0 and string.format(L.PROFILES_SAVED_MORE, hidden) or "")
  saved.more:SetShown(hidden > 0)
  if hidden > 0 then
    bottom = bottom - SAVED_ROW_HEIGHT
  end
  saved.section.frame:SetHeight(-bottom + 8)
end

-- Texto pegado en el diálogo de importar: dice por qué no vale o, tras confirmar, pone sus apartados en el perfil
-- editado (los demás se quedan como estaban). Los apartados se comprueban al pegar el texto y son esos los que se
-- guardan; van al perfil editado al confirmar, que es el que nombra el diálogo (si entretanto cambias de
-- especialización o de perfil, se importan en el nuevo).
function TabProfiles.ImportText(text)
  local sections, failure = ns.Serializer.Import(text)
  if not sections then
    ns.Print(string.format(L.IMPORT_FAILED, failure))
    return
  end
  Widgets.Confirm(string.format(L.IMPORT_CONFIRM, ns.Config.DescribeEditing()), function()
    ns.Profiles:ImportSections(sections)
  end)
end

function TabProfiles.Build(panel)
  local stack = Widgets.Stack(panel, 0, 0)
  stack:Add(Widgets.Checkbox(panel, L.PROFILES_USE_CLASS, function()
    return Character().useClassProfile
  end, function(enabled)
    ns.Profiles:SetUseClassProfile(enabled)
  end), 30)
  stack:Add(Widgets.Checkbox(panel, L.PROFILES_USE_SPEC, function()
    return Character().useSpecProfiles
  end, function(enabled)
    ns.Profiles:SetUseSpecProfiles(enabled)
  end), 30)
  TabProfiles.stack = stack

  local specText = Widgets.Label(panel, "", "GameFontHighlight")
  specText:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -70)
  TabProfiles.specText = specText

  local copy = Widgets.Button(panel, L.PROFILES_COPY, 150, function(self)
    OpenCopyMenu(self)
  end)
  copy:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -100)
  local reset = Widgets.Button(panel, L.PROFILES_RESET, 150, function()
    Widgets.Confirm(string.format(L.PROFILES_RESET_CONFIRM, ns.Config.DescribeEditing()), function()
      ns.Profiles:ResetEditing()
    end)
  end)
  reset:SetPoint("LEFT", copy, "RIGHT", 10, 0)
  local export = Widgets.Button(panel, L.PROFILES_EXPORT, 150, function()
    Widgets.TextDialog(L.PROFILES_EXPORT_TITLE, ns.Serializer.Export(ns.Profiles:Editing()), nil, nil)
  end)
  export:SetPoint("TOPLEFT", copy, "BOTTOMLEFT", 0, -10)
  local import = Widgets.Button(panel, L.PROFILES_IMPORT, 150, function()
    Widgets.TextDialog(L.PROFILES_IMPORT_TITLE, "", L.PROFILES_IMPORT, TabProfiles.ImportText)
  end)
  import:SetPoint("LEFT", export, "RIGHT", 10, 0)

  local note = Widgets.Label(panel, L.PROFILES_COMBAT_NOTE, "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", export, "BOTTOMLEFT", 0, -16)
  local editNote = Widgets.Label(panel, L.PROFILES_EDIT_NOTE, "GameFontDisableSmall")
  editNote:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -6)
  editNote:SetWidth(310)
  editNote:SetWordWrap(true)
  BuildSaved(panel)
end

-- Especialización activa, con el nombre de su rama de talentos si se sabe.
function TabProfiles.SpecText()
  local group = ns.Profiles.ActiveSpecGroup()
  local name = ns.Profiles.SpecName(ns.Profiles.characterKey, group)
  if name then
    return string.format(L.PROFILES_SPEC_GROUP_NAMED, group, name)
  end
  return string.format(L.PROFILES_SPEC_GROUP, group)
end

function TabProfiles.Refresh()
  TabProfiles.stack:Refresh()
  TabProfiles.specText:SetText(TabProfiles.SpecText())
  TabProfiles.saved.section:Refresh()
  TabProfiles.RefreshSaved()
end

ns.Config:RegisterTab("profiles", L.TAB_PROFILES, TabProfiles.Build, TabProfiles.Refresh, nil, "core")

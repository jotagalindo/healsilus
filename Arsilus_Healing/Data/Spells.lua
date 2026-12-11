-- Hechizos: nombres localizados por ID y rangos aprendidos leídos del libro de hechizos, con el nivel al que se
-- aprende cada uno. El atributo "spell" usa el nombre (rango más alto) o "Nombre(subtexto del rango)" para un rango
-- fijo.
local _, ns = ...

local Spells = { byName = {}, scanned = false }
ns.Spells = Spells

function Spells.ParseRank(subName)
  if type(subName) ~= "string" then
    return nil
  end
  local digits = string.match(subName, "(%d+)")
  return digits and tonumber(digits) or nil
end

local function SpellInfo(spellID)
  if not C_Spell or not C_Spell.GetSpellInfo then
    return nil
  end
  return C_Spell.GetSpellInfo(spellID)
end

function Spells:GetName(spellID)
  local info = SpellInfo(spellID)
  return info and info.name or nil
end

function Spells:GetIcon(spellID)
  local info = SpellInfo(spellID)
  return info and info.iconID or nil
end

-- Nivel al que se aprende un hechizo (C_Spell.GetSpellLevelLearned, de la documentación de Forever), o nil si el
-- cliente no lo sabe (da 0 para un hechizo que no conoce).
function Spells.LevelLearned(spellID)
  if not C_Spell or not C_Spell.GetSpellLevelLearned then
    return nil
  end
  local level = C_Spell.GetSpellLevelLearned(spellID)
  if type(level) ~= "number" or ns.IsSecret(level) or level <= 0 then
    return nil
  end
  return level
end

function Spells:AddSpellbookEntry(name, spellID, subName, iconID)
  local entry = self.byName[name]
  if not entry then
    entry = { name = name, ranks = {}, maxRank = 0, spellIDs = {}, icon = iconID }
    self.byName[name] = entry
  end
  entry.spellIDs[spellID] = true
  local rank = Spells.ParseRank(subName)
  if rank then
    entry.ranks[rank] = { spellID = spellID, subName = subName, level = Spells.LevelLearned(spellID) }
    if rank > entry.maxRank then
      entry.maxRank = rank
    end
  end
end

-- Lee el libro de hechizos. Devuelve si cambió algo respecto a la lectura anterior: el juego avisa de
-- cambios (SPELLS_CHANGED) muchas veces sin que cambie nada, y rehacer clics, auras y buffs de todas las
-- barras en cada aviso no hace falta. Sin la API devuelve true (no se sabe).
function Spells:Scan()
  wipe(self.byName)
  if not C_SpellBook or not C_SpellBook.GetNumSpellBookSkillLines or not C_SpellBook.GetSpellBookItemInfo then
    ns.RecordError("Spells:Scan", "C_SpellBook API missing")
    self.signature = nil
    return true
  end
  local bank = Enum.SpellBookSpellBank.Player
  local spellType = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
  local parts = {}
  for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
    local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(line)
    if lineInfo and not lineInfo.shouldHide then
      local first = lineInfo.itemIndexOffset + 1
      local last = lineInfo.itemIndexOffset + lineInfo.numSpellBookItems
      for slot = first, last do
        local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
        if item and item.spellID and item.name and not item.isPassive
          and (spellType == nil or item.itemType == spellType) then
          self:AddSpellbookEntry(item.name, item.spellID, item.subName, item.iconID)
          parts[#parts + 1] = item.spellID .. "\1" .. item.name .. "\1" .. tostring(item.subName)
            .. "\1" .. tostring(item.iconID)
        end
      end
    end
  end
  self.scanned = true
  local signature = table.concat(parts, "\0")
  local changed = signature ~= self.signature
  self.signature = signature
  return changed
end

-- Conocido = algún rango con ese nombre está en el libro.
function Spells:IsKnown(spellID)
  return self:Entry(spellID) ~= nil
end

function Spells:CastString(spellID, rank)
  local name = self:GetName(spellID)
  if not name then
    return nil, "unknown spell"
  end
  if rank == nil then
    return name
  end
  local entry = self.byName[name]
  local rankInfo = entry and entry.ranks[rank]
  if not rankInfo then
    return nil, "rank not learned"
  end
  return name .. "(" .. rankInfo.subName .. ")"
end

-- Los rangos aprendidos del hechizo (por su nombre: todos los rangos se llaman igual), o nil.
function Spells:Entry(spellID)
  local name = self:GetName(spellID)
  return name and self.byName[name] or nil
end

-- El rango de un ID concreto (el que se arrastra del libro con "Ver todos los rangos") y su hechizo, o nil.
function Spells:RankOf(spellID)
  local entry = self:Entry(spellID)
  if not entry then
    return nil
  end
  for rank, rankInfo in pairs(entry.ranks) do
    if rankInfo.spellID == spellID then
      return rank, entry
    end
  end
  return nil
end

-- Rango para un objetivo de ese nivel: el más alto que se aprende a ese nivel o antes (el que tendría alguien de
-- su nivel); por debajo del primero, el más bajo aprendido. nil = el más alto (se lanza por el nombre): también sin
-- nivel, sin rangos o si el cliente no dice a qué nivel se aprende alguno.
function Spells:RankForLevel(spellID, level)
  local entry = self:Entry(spellID)
  if type(level) ~= "number" or not entry or entry.maxRank <= 1 then
    return nil
  end
  local best, lowest
  for rank, rankInfo in pairs(entry.ranks) do
    if not rankInfo.level then
      return nil
    end
    if rankInfo.level <= level and (best == nil or rank > best) then
      best = rank
    end
    if lowest == nil or rank < lowest then
      lowest = rank
    end
  end
  local chosen = best or lowest
  if chosen == entry.maxRank then
    return nil
  end
  return chosen
end

-- En vanilla cada rango tiene su ID; los filtros de auras necesitan todos.
function Spells:ExpandRanks(spellIDSet)
  local expanded = {}
  for spellID in pairs(spellIDSet) do
    expanded[spellID] = true
    local entry = self:Entry(spellID)
    if entry then
      for rankSpellID in pairs(entry.spellIDs) do
        expanded[rankSpellID] = true
      end
    end
  end
  return expanded
end

function Spells:KnownList()
  local list = {}
  for _, entry in pairs(self.byName) do
    list[#list + 1] = entry
  end
  table.sort(list, function(left, right)
    return left.name < right.name
  end)
  return list
end

-- El ID del rango más alto (o cualquiera si no hay rangos) para guardar una asignación.
function Spells.PreferredSpellID(entry)
  local best = entry.ranks[entry.maxRank]
  if best then
    return best.spellID
  end
  for spellID in pairs(entry.spellIDs) do
    return spellID
  end
  return nil
end

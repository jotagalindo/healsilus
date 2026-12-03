-- Buscador de las ventanas: qué objetos coinciden con el texto (sin distinguir mayúsculas). El texto
-- se busca tal cual, sin patrones de Lua. Un nombre que el cliente aún no tiene no coincide; se vuelve
-- a mirar al repintar.
local _, ns = ...

local Search = {}
ns.Search = Search

function Search.Normalize(query)
  if type(query) ~= "string" then
    return ""
  end
  return string.lower(strtrim(query))
end

-- normalizedQuery: lo que devuelve Normalize.
function Search.Matches(normalizedQuery, name)
  if normalizedQuery == "" then
    return true
  end
  if type(name) ~= "string" then
    return false
  end
  return string.find(string.lower(name), normalizedQuery, 1, true) ~= nil
end

-- El nombre va dentro del enlace ("|h[Nombre]|h"); si no hay enlace, se pide al cliente.
function Search.ItemName(item)
  if type(item.link) == "string" then
    local name = string.match(item.link, "|h%[(.-)%]|h")
    if name then
      return name
    end
  end
  if item.itemID and C_Item and C_Item.GetItemNameByID then
    return C_Item.GetItemNameByID(item.itemID)
  end
  return nil
end

-- Exportar/importar perfiles como texto: formato propio con claves ordenadas + Base64. El texto importado
-- nunca se ejecuta: se analiza a mano y cada apartado lo valida su módulo.
local _, ns = ...

local Serializer = {}
ns.Serializer = Serializer

-- AR1: perfiles de Arsilus, { versions, sections } (un apartado por módulo con su versión de datos).
-- HS2: perfiles de Healsilus 0.0.2–0.0.5, que se reparten por apartados al importarlos.
-- HS1: perfiles de la v0.0.1, que ya no se pueden importar.
local PROFILE_PREFIX = "AR1:"
local HEALSILUS_PROFILE_PREFIX = "HS2:"
local FIRST_BETA_PROFILE_PREFIX = "HS1:"
local MAX_DEPTH = 20
local MAX_INPUT_LENGTH = 200000
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local PADDING = 61

local DECODE = {}
for position = 1, 64 do
  DECODE[string.byte(ALPHABET, position)] = position - 1
end

local function AlphabetChar(sextet)
  return string.sub(ALPHABET, sextet + 1, sextet + 1)
end

function Serializer.EncodeBase64(data)
  local output = {}
  for position = 1, #data, 3 do
    local first, second, third = string.byte(data, position, position + 2)
    local combined = first * 65536 + (second or 0) * 256 + (third or 0)
    local block = AlphabetChar(math.floor(combined / 262144) % 64) .. AlphabetChar(math.floor(combined / 4096) % 64)
    block = block .. (second and AlphabetChar(math.floor(combined / 64) % 64) or "=")
    block = block .. (third and AlphabetChar(combined % 64) or "=")
    output[#output + 1] = block
  end
  return table.concat(output)
end

function Serializer.DecodeBase64(text)
  if #text % 4 ~= 0 then
    return nil
  end
  local output = {}
  for position = 1, #text, 4 do
    local firstCode, secondCode, thirdCode, fourthCode = string.byte(text, position, position + 3)
    local first, second = DECODE[firstCode], DECODE[secondCode]
    local thirdPadded, fourthPadded = thirdCode == PADDING, fourthCode == PADDING
    local third = thirdPadded and 0 or DECODE[thirdCode]
    local fourth = fourthPadded and 0 or DECODE[fourthCode]
    if first == nil or second == nil or third == nil or fourth == nil then
      return nil
    end
    if thirdPadded and not fourthPadded then
      return nil
    end
    if (thirdPadded or fourthPadded) and position + 3 ~= #text then
      return nil
    end
    local combined = first * 262144 + second * 4096 + third * 64 + fourth
    local block = string.char(math.floor(combined / 65536) % 256)
    if not thirdPadded then
      block = block .. string.char(math.floor(combined / 256) % 256)
    end
    if not fourthPadded then
      block = block .. string.char(combined % 256)
    end
    output[#output + 1] = block
  end
  return table.concat(output)
end

local function IsFinite(number)
  return number == number and number ~= math.huge and number ~= -math.huge
end

local function SortKeys(left, right)
  local leftType, rightType = type(left), type(right)
  if leftType ~= rightType then
    return leftType == "number"
  end
  return left < right
end

local function SerializeValue(value, parts, depth)
  local valueType = type(value)
  if valueType == "string" then
    parts[#parts + 1] = "s" .. #value .. ":" .. value
  elseif valueType == "number" then
    if not IsFinite(value) then
      error("cannot serialize non-finite number")
    end
    parts[#parts + 1] = "n" .. string.format("%.17g", value) .. ";"
  elseif valueType == "boolean" then
    parts[#parts + 1] = value and "t" or "f"
  elseif valueType == "table" then
    if depth >= MAX_DEPTH then
      error("table nesting too deep")
    end
    local keys = {}
    for key in pairs(value) do
      local keyType = type(key)
      if keyType ~= "string" and keyType ~= "number" then
        error("unsupported key type: " .. keyType)
      end
      keys[#keys + 1] = key
    end
    table.sort(keys, SortKeys)
    parts[#parts + 1] = "{"
    for _, key in ipairs(keys) do
      SerializeValue(key, parts, depth + 1)
      SerializeValue(value[key], parts, depth + 1)
    end
    parts[#parts + 1] = "}"
  else
    error("unsupported value type: " .. valueType)
  end
end

-- Devuelve valor, siguiente posición; o nil, mensaje de error.
local function ParseValue(text, position, depth)
  local marker = string.sub(text, position, position)
  if marker == "s" then
    local colon = string.find(text, ":", position + 1, true)
    if not colon then
      return nil, "string size"
    end
    local size = tonumber(string.sub(text, position + 1, colon - 1))
    if not size or size < 0 or size % 1 ~= 0 then
      return nil, "string size"
    end
    local finish = colon + size
    if finish > #text then
      return nil, "string truncated"
    end
    return string.sub(text, colon + 1, finish), finish + 1
  elseif marker == "n" then
    local semicolon = string.find(text, ";", position + 1, true)
    if not semicolon then
      return nil, "number"
    end
    local number = tonumber(string.sub(text, position + 1, semicolon - 1))
    if not number or not IsFinite(number) then
      return nil, "number"
    end
    return number, semicolon + 1
  elseif marker == "t" then
    return true, position + 1
  elseif marker == "f" then
    return false, position + 1
  elseif marker == "{" then
    if depth >= MAX_DEPTH then
      return nil, "too deep"
    end
    local result = {}
    local cursor = position + 1
    while true do
      local current = string.sub(text, cursor, cursor)
      if current == "}" then
        return result, cursor + 1
      end
      if current == "" then
        return nil, "unterminated table"
      end
      local key, afterKey = ParseValue(text, cursor, depth + 1)
      if key == nil then
        return nil, afterKey
      end
      if type(key) ~= "string" and type(key) ~= "number" then
        return nil, "invalid key"
      end
      local value, afterValue = ParseValue(text, afterKey, depth + 1)
      if value == nil then
        return nil, afterValue
      end
      result[key] = value
      cursor = afterValue
    end
  end
  return nil, "unexpected character at " .. position
end

-- Texto con prefix y value serializado. Lanza un error con un valor que no se puede representar (funciones,
-- números no finitos, claves que no son texto ni número, más de MAX_DEPTH niveles).
function Serializer.Encode(prefix, value)
  local parts = {}
  SerializeValue(value, parts, 0)
  return prefix .. Serializer.EncodeBase64(table.concat(parts))
end

-- Devuelve el valor leído (no siempre una tabla: lo comprueba quien llama), o nil y un motivo legible ("empty",
-- "wrong kind", "corrupted text"...).
function Serializer.Decode(text, prefix)
  if type(text) ~= "string" then
    return nil, "empty"
  end
  local compact = string.gsub(text, "%s", "")
  if compact == "" then
    return nil, "empty"
  end
  if #compact > MAX_INPUT_LENGTH then
    return nil, "too long"
  end
  if string.sub(compact, 1, #prefix) ~= prefix then
    return nil, "wrong kind"
  end
  local data = Serializer.DecodeBase64(string.sub(compact, #prefix + 1))
  if not data then
    return nil, "corrupted text"
  end
  local value, position = ParseValue(data, 1, 0)
  if value == nil then
    return nil, "corrupted data (" .. tostring(position) .. ")"
  end
  if position ~= #data + 1 then
    return nil, "trailing data"
  end
  return value
end

local function StartsWith(text, prefix)
  return type(text) == "string" and string.sub((string.gsub(text, "%s", "")), 1, #prefix) == prefix
end

-- Exporta los apartados del perfil que tienen versión guardada (los de módulos que se han cargado alguna vez).
function Serializer.Export(profile)
  local stored = ns.Database.db.sectionVersions
  local versions, sections = {}, {}
  for name, section in pairs(profile) do
    if stored[name] and type(section) == "table" then
      versions[name] = stored[name]
      sections[name] = section
    end
  end
  return Serializer.Encode(PROFILE_PREFIX, { versions = versions, sections = sections })
end

-- Un apartado importado de un módulo cargado y listo: su versión, su tipo, sus pasos hasta la versión actual,
-- la validación estricta del módulo y su normalización. Devuelve el apartado, o nil y un motivo legible. Los
-- pasos, validate y normalize son del módulo y pueden lanzar un error: CheckSections lo anota con RecordError y lo
-- convierte en el motivo.
local function CheckSection(name, spec, section, version)
  local Database = ns.Database
  if not Database.IsPositiveInteger(version) then
    return nil, "invalid field: versions." .. tostring(name)
  end
  if version > spec.version then
    return nil, "profile from a newer version"
  end
  if type(section) ~= "table" then
    return nil, "invalid field: " .. tostring(name)
  end
  -- Los pasos de perfil reciben la parte de la cuenta ya al día, o nil si el apartado no tiene (contrato de
  -- RegisterSection); una copia, para que importar nunca cambie los datos de la cuenta.
  local global = spec.global and ns.DeepCopy(Database.db.global[name]) or nil
  Database.UpgradeSection(name, "profile", section, version, global)
  local valid, field = spec.profile.validate(section)
  if not valid then
    return nil, "invalid field: " .. tostring(field)
  end
  return spec.profile.normalize(section, {})
end

-- Comprueba, pone al día y normaliza los apartados de los módulos cargados (los demás se ignoran).
-- Devuelve { nombre = apartado }, o nil y un motivo legible; nunca lanza un error (el texto es del usuario).
function Serializer.CheckSections(sections, versions)
  local Database = ns.Database
  local result = {}
  for name, section in pairs(sections) do
    local spec = Database.sections[name]
    if spec and spec.profile then
      if not Database.IsReady(name) then
        -- Su apartado no se pudo preparar en esta sesión (el error está en /ars diag): importarlo crearía datos a
        -- la versión actual que la sesión siguiente volvería a migrar.
        return nil, "section not available: " .. tostring(name)
      end
      local context = "Serializer:" .. tostring(name)
      local ok, checked, failure = ns.Protect(context, CheckSection, name, spec, section, versions[name])
      if ok and checked == nil and failure ~= nil then
        return nil, failure
      end
      -- Un fallo del módulo, no del texto: un paso, validate o normalize lanzó un error (Protect ya lo anotó en
      -- /ars diag), o normalize no devolvió el apartado (se anota aquí).
      if not ok then
        return nil, "module " .. tostring(name) .. " could not read it: " .. tostring(checked)
      end
      if type(checked) ~= "table" then
        local problem = "normalize returned no section"
        ns.RecordError(context, problem)
        return nil, "module " .. tostring(name) .. " could not read it: " .. problem
      end
      result[name] = checked
    end
  end
  if next(result) == nil then
    return nil, "nothing for the loaded modules"
  end
  return result
end

-- Apartados listos en esta sesión con su spec: solo sus pasos antiguos se aplican a un perfil de Healsilus (los de
-- uno que falló al prepararse pueden ser los que fallan; CheckSections lo rechaza después).
local function ReadySpecs()
  local specs = {}
  for name, spec in pairs(ns.Database.sections) do
    if ns.Database.IsReady(name) then
      specs[name] = spec
    end
  end
  return specs
end

-- Perfil de Healsilus: se reparte por apartados con los pasos antiguos de cada módulo (Handover.SplitProfile), y
-- cada parte vale como la primera versión de su apartado, igual que en el traspaso desde HealsilusDB.
local function ImportHealsilus(text)
  local flat, failure = Serializer.Decode(text, HEALSILUS_PROFILE_PREFIX)
  if flat == nil then
    return nil, failure
  end
  if type(flat) ~= "table" then
    return nil, "invalid field: profile"
  end
  -- Si un paso antiguo de algún módulo lanza un error, es un fallo del módulo, no del texto, y queda anotado.
  local ok, sections, field = ns.Protect("Serializer:Healsilus", ns.Handover.SplitProfile, flat, ReadySpecs())
  if not ok then
    return nil, "a module could not read it: " .. tostring(sections)
  end
  if not sections then
    return nil, "invalid field: " .. field
  end
  local versions = {}
  for name in pairs(sections) do
    versions[name] = ns.Handover.LEGACY_SECTION_VERSION
  end
  return Serializer.CheckSections(sections, versions)
end

-- Devuelve los apartados importados ({ healing = …, tank = … }), o nil y un motivo legible. No cambia nada: los
-- guarda Profiles:ImportSections.
function Serializer.Import(text)
  if StartsWith(text, FIRST_BETA_PROFILE_PREFIX) then
    return nil, "profile from an older version"
  end
  if StartsWith(text, HEALSILUS_PROFILE_PREFIX) then
    return ImportHealsilus(text)
  end
  local payload, failure = Serializer.Decode(text, PROFILE_PREFIX)
  if failure == "wrong kind" then
    return nil, "not an Arsilus profile"
  end
  if payload == nil then
    return nil, failure
  end
  if type(payload) ~= "table" or type(payload.sections) ~= "table" or type(payload.versions) ~= "table" then
    return nil, "invalid field: profile"
  end
  return Serializer.CheckSections(payload.sections, payload.versions)
end

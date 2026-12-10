-- El marco de jugador de Blizzard en Forever con lo que toca el módulo de recursos (Arsilus_Power/Frames/PowerBars.lua):
-- PlayerFrame (Mainline/PlayerFrame.xml, también en Forever) con su PlayerFrameContainer (FrameTexture,
-- AlternatePowerFrameTexture escondida y FrameFlash), su barra de recurso con ManaBarMask (PlayerFrame_GetManaBar), la
-- zona de los puntos de combo (PlayerBottomManagedFrameContainer, TOP al BOTTOM de PlayerFrame, +30, +25),
-- PlayerFrame_ToPlayerArt, que deja todo eso como lo pone Blizzard sin tercera barra (Mainline/PlayerFrame.lua y
-- Camelot/PlayerFrame.lua; en Forever nunca tiene tercera barra), y C_Texture.GetAtlasInfo (TextureUtilsDocumentation.lua)
-- con las texturas de ese marco.
local PlayerFrameFake = {}

-- Texturas del marco de jugador que conoce el cliente: las de las barras de cada recurso (UnitFrameManaBar_UpdateType de
-- Mainline/UnitFrame.lua), la del marco con y sin tercera barra, su destello de combate con y sin ella y las máscaras de
-- las barras (las de PlayerFrame.xml, Camelot/PlayerFrame.lua y AlternatePowerBarBase.xml).
PlayerFrameFake.BAR_ATLASES = {
  "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana", "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Energy",
  "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Rage",
}
PlayerFrameFake.FRAME_ART = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource"
PlayerFrameFake.FRAME = "UI-HUD-UnitFrame-Player-PortraitOn"
PlayerFrameFake.FLASH = "UI-HUD-UnitFrame-Player-PortraitOn-InCombat"
PlayerFrameFake.FRAME_ART_FLASH = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource-InCombat"
PlayerFrameFake.MANA_MASK = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask"
PlayerFrameFake.SQUARE_MASK = "Unit_BarMask"

-- Instala el marco en environment (con su CreateFrame de marcos falsos) y lo devuelve. options.noContainer: sin la zona
-- de los puntos de combo; options.noPieces: un PlayerFrame sin piezas (ni PlayerFrame_GetManaBar ni
-- PlayerFrame_ToPlayerArt); options.missingAtlases: texturas que el cliente no tiene (nombre → true), o true para
-- ninguna del marco de jugador.
function PlayerFrameFake.Install(environment, options)
  options = options or {}
  local known = {}
  for _, atlas in ipairs(PlayerFrameFake.BAR_ATLASES) do
    known[atlas] = true
  end
  for _, atlas in ipairs({ PlayerFrameFake.FRAME_ART, PlayerFrameFake.FRAME, PlayerFrameFake.FLASH,
    PlayerFrameFake.FRAME_ART_FLASH, PlayerFrameFake.MANA_MASK, PlayerFrameFake.SQUARE_MASK }) do
    known[atlas] = true
  end
  local missing = options.missingAtlases
  environment.C_Texture = {
    GetAtlasInfo = function(atlas)
      if missing == true or (missing and missing[atlas]) or not known[atlas] then
        return nil
      end
      return { width = 124, height = 10 }
    end,
  }
  local CreateFrame = environment.CreateFrame
  local playerFrame = CreateFrame("Frame", "PlayerFrame", environment.UIParent)
  local combo
  if not options.noContainer then
    combo = CreateFrame("Frame", "PlayerBottomManagedFrameContainer", playerFrame)
  end
  if options.noPieces then
    if combo then
      combo:SetPoint("TOP", playerFrame, "BOTTOM", 30, 25)
    end
    return playerFrame
  end
  local container = CreateFrame("Frame", nil, playerFrame)
  container:SetFrameLevel(2)
  container.FrameTexture = container:CreateTexture(nil, "BACKGROUND", nil, 2)
  container.AlternatePowerFrameTexture = container:CreateTexture(nil, "BACKGROUND", nil, 2)
  container.AlternatePowerFrameTexture:SetAtlas(PlayerFrameFake.FRAME_ART, true)
  container.FrameFlash = container:CreateTexture(nil, "OVERLAY")
  playerFrame.PlayerFrameContainer = container
  local manaBar = CreateFrame("StatusBar", nil, playerFrame)
  manaBar.ManaBarMask = manaBar:CreateMaskTexture()
  environment.PlayerFrame_GetManaBar = function()
    return manaBar
  end
  environment.PlayerFrame_ToPlayerArt = function()
    container.FrameTexture:SetAtlas(PlayerFrameFake.FRAME, true)
    container.FrameTexture:Show()
    container.AlternatePowerFrameTexture:Hide()
    container.FrameFlash:SetAtlas(PlayerFrameFake.FLASH, true)
    manaBar.ManaBarMask:SetAtlas(PlayerFrameFake.MANA_MASK, true)
    if combo then
      combo:ClearAllPoints()
      combo:SetPoint("TOP", playerFrame, "BOTTOM", 30, 25)
    end
  end
  environment.PlayerFrame_ToPlayerArt()
  return playerFrame
end

return PlayerFrameFake

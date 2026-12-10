<!-- Recetas de cada pieza de la vanilla, sacadas el 2026-12-10 de Gethe/wow-ui-source (rama classic_era, "era") y
comprobadas en la rama forever ("fv"): de aquí salen los números de Arsilus/UI/Themes/Vanilla.lua. Las rutas son de
esas dos ramas. -->

# Vanilla (classic_era 1.x) UI recipes for plain frames, checked against Forever

Sources: `era` = `era-ui/Interface/AddOns/` (branch classic_era), `fv` = `forever-ui/Interface/AddOns/` (branch forever, version 1.60.1.71346).
Every number below is copied from the file:line given. "Forever: YES" = the path is referenced somewhere in `fv` (case-insensitive, `\` or `\\`).
"YES (non-Camelot only)" = the only references are in `Vanilla/`, `Classic/`, `Cata/` subfolders, which the TOCs load only for other game types
(`fv/Blizzard_SharedXML/Blizzard_SharedXML.toc`, `fv/Blizzard_UIPanels_Game/Blizzard_UIPanels_Game.toc:190-194`, `fv/Blizzard_FrameXML/Blizzard_FrameXML.toc:46-48`), so
the file probably ships but no Forever-loaded code proves it.

Important caveat about era-ui: the classic_era branch is the modern 1.15 client. Several old vanilla templates are gone (`OptionsBoxTemplate`,
`OptionsCheckButtonTemplate`) and some were reskinned with atlases (`InputBoxTemplate`, `DialogHeaderTemplate`, StaticPopup, GameMenu). Where that
happened, the recipe below uses a Classic-folder frame in era that still builds the same piece by hand with the old files.

Backdrop mechanics used by every backdrop below (era `Blizzard_SharedXML/Backdrop.lua`):
- Edge pieces are cut from one edge file laid out as 8 cells: LeftEdge U 0.0078125-0.1171875, RightEdge 0.1328125-0.2421875, TopEdge 0.2578125-0.3671875 (rotated),
  BottomEdge 0.3828125-0.4921875 (rotated), TopLeft 0.5078125-0.6171875, TopRight 0.6328125-0.7421875, BottomLeft 0.7578125-0.8671875, BottomRight 0.8828125-0.9921875;
  V from 0.0625 to 0.9375 (`Backdrop.lua:144-155`). Corners are edgeSize x edgeSize (`:268-270`).
- Center is inset from the frame by `insets` (offsets `-edgeSize+left`, `edgeSize-top`... relative to the corners, `:302-316`), layer BACKGROUND (`:326`), tiled by tileSize (`:235-243`).
- Default color after `ApplyBackdrop` is 1,1,1,1 (`:330`).
- Forever has `BackdropTemplate` and the same preset globals (`fv/Blizzard_SharedXML/Backdrop.lua:17-35, 59-67`), so `CreateFrame("Frame", nil, parent, "BackdropTemplate")` + `SetBackdrop(BACKDROP_DIALOG_32_32)` gives the exact vanilla dialog.

---

## 1. Dialog frame (border + background + header)

Backdrop presets, era `Blizzard_SharedXML/Backdrop.lua`:

| Preset | bgFile | edgeFile | tile | tileSize | edgeSize | insets L/R/T/B | lines |
|---|---|---|---|---|---|---|---|
| BACKDROP_DIALOG_32_32 | Interface\DialogFrame\UI-DialogBox-Background | Interface\DialogFrame\UI-DialogBox-Border | true (tileEdge true) | 32 | 32 | 11/12/12/11 | 17-25 |
| BACKDROP_DARK_DIALOG_32_32 | Interface\DialogFrame\UI-DialogBox-Background-Dark | Interface\DialogFrame\UI-DialogBox-Border | true | 32 | 32 | 11/12/12/11 | 27-35 |
| BACKDROP_DIALOG_EDGE_32 | (none) | UI-DialogBox-Border | tileEdge true | - | 32 | - | 37-41 |
| BACKDROP_GOLD_DIALOG_32_32 | UI-DialogBox-Background | Interface\DialogFrame\UI-DialogBox-Gold-Border | true | 32 | 32 | 11/12/12/11 | 43-51 |

Same table, raw: `LootFrame.lua` builds it inline: `{bgFile=UI-DialogBox-Background, edgeFile=UI-DialogBox-Border, tile=true, tileSize=32, edgeSize=32, insets={left=11,right=12,top=12,bottom=11}}` (era `Blizzard_UIPanels_Game/Classic/LootFrame.lua:494`).

Users of BACKDROP_DIALOG_32_32 in Classic frames: ColorPickerFrame (era `Blizzard_FrameXML/Classic/ColorPickerFrame.xml:5`), ChatConfigFrame (era `Blizzard_ChatFrame/Classic/ChatConfigFrame.xml:536`), GlueMenuFrame (era `Blizzard_GlueMenuFrame/Classic/GlueMenuFrame.xml:10`).
The dropdown list uses the dark one (era `Blizzard_SharedXML/Classic/UIDropDownMenuTemplates.xml:175`).

Non-backdrop variant (texture only, no border): `DialogBorderTemplate.Bg` = UI-DialogBox-Background, horizTile+vertTile, layer BACKGROUND subLevel -5, TOPLEFT 7,-7 / BOTTOMRIGHT -7,7 (era `Blizzard_SharedXML/Shared/Dialog/DialogTemplates.xml:71-78`); dark: same with `-Dark` (`:85-92`). Its border is the modern `Dialog` nine-slice of atlases `UI-Frame-DiamondMetal-*` (era `Blizzard_SharedXML/Classic/NineSliceLayouts.lua:4-14`), not the vanilla file: do not use it for the vanilla look.

Header (UI-DialogBox-Header), classic hand-built pattern:
- ColorPickerFrame: Texture `Interface\DialogFrame\UI-DialogBox-Header`, layer ARTWORK, Size 256x64, Anchor TOP x=0 y=12; NO TexCoords (whole file). Title FontString `GameFontNormal`, anchor TOP relativeTo header, x=0 y=-14 (era `Blizzard_FrameXML/Classic/ColorPickerFrame.xml:28-48`, layer opened at `:14`).
- Same numbers in ChatConfigFrame (era `Blizzard_ChatFrame/Classic/ChatConfigFrame.xml:544-560`; title FontString Size 185x12) and GlueMenuFrame (era `Blizzard_GlueMenuFrame/Classic/GlueMenuFrame.xml:18-28`, font `GlueFontNormal`), RatingMenuFrame (era `Blizzard_UIPanels_Game/Classic/RatingMenuFrame.xml:15-20`).
- Width relative to title: fixed 256 in ColorPicker; ChatConfig stretches it: `ChatConfigFrameHeader:SetWidth(ChatConfigFrameHeaderText:GetWidth()+200)` (era `Blizzard_ChatFrame/Classic/ChatConfigFrame_Shared.lua:2158`). The art is one texture, so it is stretched horizontally, not 3-sliced.
- Template version: `ClassicDialogHeaderTemplate` (era `Blizzard_SharedXML/Classic/Dialog/DialogTemplates.xml:11-43`): frame Size 200x39, Anchor TOP y=0, `headerTextPadding` 64; BG texture UI-DialogBox-Header Size 256x64 anchored CENTER y=0 layer BACKGROUND; Text `GameFontNormal` CENTER y=11 layer ARTWORK. `UpdateWidth` sets the frame width to text width + headerTextPadding (era `Blizzard_SharedXML/Shared/Dialog/DialogTemplates.lua:20-22`), the 256x64 texture itself keeps its size. Forever does not load this file for Camelot (`fv/Blizzard_SharedXML/Blizzard_SharedXML.toc:210`, `[AllowLoadGameType classic]`); Forever's `DialogHeaderTemplate` uses atlases `UI-Frame-DiamondMetal-Header-*` (era/fv `Blizzard_SharedXML/Shared/Dialog/DialogTemplates.xml:25-42`).
- Close button on classic dialogs/panels: see section 8.

Forever:
- UI-DialogBox-Border: YES (`fv/Blizzard_SharedXML/Backdrop.lua:19`)
- UI-DialogBox-Background: YES (`fv/Blizzard_SharedXML/Backdrop.lua:18`)
- UI-DialogBox-Background-Dark: YES (`fv/Blizzard_SharedXML/Backdrop.lua:28`; also `fv/Blizzard_FrameXML/Mainline/ReadyCheck.xml:27`)
- UI-DialogBox-Gold-Border: YES (`fv/Blizzard_SharedXML/Backdrop.lua:45`)
- UI-DialogBox-Header: YES (non-Camelot only: `fv/Blizzard_ColorPickerFrame/Classic/ColorPickerFrame.xml:28`, `fv/Blizzard_QuestTimer/Classic/Blizzard_QuestTimer.xml:11`)

## 2. OptionsBoxTemplate (group box)

Not present in either tree (no `OptionsBoxTemplate` anywhere in era-ui or forever-ui). Its exact vanilla backdrop/colors cannot be cited from these files.
Closest surviving Classic group box: `ChatConfigBoxTemplate` / `ChatConfigBoxWithHeaderTemplate`:
- `ChatConfigBoxTemplate` inherits `TooltipBackdropTemplate`, `backdropColorAlpha` 0.5 (era `Blizzard_ChatFrame/Classic/ChatConfigFrame.xml:39-43`).
- `TooltipBackdropTemplate` = NineSlice layout `TooltipDefaultLayout` (era `Blizzard_SharedXML/SharedTooltipTemplates.xml:104-114`), atlases `Tooltip-NineSlice-*`, Center inset x=-2,y=2,x1=2,y1=-2 (era `Blizzard_SharedXML/Classic/NineSliceLayouts.lua:67-78`; Forever uses -4/4/4/-4, `fv/Blizzard_SharedXML/Mainline/NineSliceLayouts.lua:257-268`). Center color = `TOOLTIP_DEFAULT_BACKGROUND_COLOR` with the alpha (era `Blizzard_SharedXML/SharedTooltipTemplates.lua:228-235`). Atlas-based, so not the vanilla file look.
- Title: `ChatConfigBoxWithHeaderTemplate` FontString `GameFontNormal`, layer BACKGROUND, anchor BOTTOMLEFT to box TOPLEFT, x=0 y=2 (era `ChatConfigFrame.xml:72-79`).
- A Classic box tinted by script: border `TOOLTIP_DEFAULT_COLOR` alpha 0.5, background 0.27,0.27,0.27 (era `ChatConfigFrame.xml:150-151`).
- File-based tooltip border preset still in the tree: BACKDROP_TUTORIAL_16_16 = bgFile Interface\TutorialFrame\TutorialFrameBackground, edgeFile Interface\Tooltips\UI-Tooltip-Border, tile true, tileSize 16, edgeSize 16, insets 3/5/3/5 (era `Blizzard_SharedXML/Backdrop.lua:132-140`). For a vanilla-like box use edgeFile `Interface\Tooltips\UI-Tooltip-Border` with edgeSize 16 and bgFile `Interface\Tooltips\UI-Tooltip-Background`; the vanilla insets/colors of OptionsBoxTemplate itself are not in these sources.

Forever: UI-Tooltip-Border YES (`fv/Blizzard_SharedXML/Backdrop.lua:134`); UI-Tooltip-Background YES (`fv/Blizzard_DebugTools/Blizzard_TableInspector.xml:18`).

## 3. UIPanelButtonTemplate

`UIPanelButtonTemplate` (era `Blizzard_SharedXML/Classic/SharedUIPanelTemplates.xml:348-361`) inherits `UIPanelButtonNoTooltipTemplate` (era `Blizzard_SharedXML/SecureUIPanelTemplates.xml:210-257`):
- Size 40x22; `fitTextWidthPadding` 40, `fitTextCanWidthDecrease` true (`:211-215`); `FitToText` width = max(min, textWidth + 40) (era `SecureUIPanelTemplates.lua:218-221`).
- Three-slice, layer BACKGROUND, file `Interface\Buttons\UI-Panel-Button-Up`:
  - Left: Size 12x22, TOPLEFT+BOTTOMLEFT, TexCoords 0, 0.09375, 0, 0.6875 (`:218-225`)
  - Right: Size 12x22, TOPRIGHT+BOTTOMRIGHT, TexCoords 0.53125, 0.625, 0, 0.6875 (`:226-233`)
  - Middle: TOPLEFT to Left.TOPRIGHT, BOTTOMRIGHT to Right.BOTTOMLEFT, TexCoords 0.09375, 0.53125, 0, 0.6875 (`:234-241`)
- State swaps (same TexCoords, only the file changes), era `SecureUIPanelTemplates.lua`:
  - OnLoad while disabled → `UI-Panel-Button-Disabled` (`:166-172`)
  - OnMouseDown (enabled) → `UI-Panel-Button-Down` (`:174-180`)
  - OnMouseUp / OnShow / OnEnable → `UI-Panel-Button-Up` (`:182-197`, `:205-209`)
  - OnDisable → `UI-Panel-Button-Disabled` (`:199-203`)
- Fonts: Normal `GameFontNormal`, Highlight `GameFontHighlight`, Disabled `GameFontDisable` (`:253-255`); ButtonText `$parentText` default centered (`:252`).
- Highlight: `UIPanelButtonHighlightTexture` = `Interface\Buttons\UI-Panel-Button-Highlight`, alphaMode ADD, TexCoords 0, 0.625, 0, 0.6875, whole button (era `Classic/SharedUIPanelTemplates.xml:3-5`).
- Extra texture templates: `UI-Panel-Button-Disabled-Down` (era `Classic/SharedUIPanelTemplates.xml:820`), gray variant `UIPanelButtonGrayTemplate` uses Disabled/DisabledDown as Normal/Pushed, font GameFontHighlight (`:950-958`).

Forever: UI-Panel-Button-Up YES (`fv/Blizzard_SharedXML/SecureUIPanelTemplates.xml:47`), -Down YES (`fv/Blizzard_SharedXML/SecureUIPanelTemplates.lua:46`), -Disabled YES (`fv/Blizzard_SharedXML/SecureUIPanelTemplates.lua:38`), -Disabled-Down YES (`fv/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:769`), -Highlight YES (`fv/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:3`).

## 4. Check buttons

`UICheckButtonArtTemplate` (era `Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml:42-48`), no TexCoords, each texture fills the button:
- Normal `Interface\Buttons\UI-CheckBox-Up`
- Pushed `Interface\Buttons\UI-CheckBox-Down`
- Highlight `Interface\Buttons\UI-CheckBox-Highlight`, alphaMode ADD
- Checked `Interface\Buttons\UI-CheckBox-Check`
- DisabledChecked `Interface\Buttons\UI-CheckBox-Check-Disabled`

`UICheckButtonTemplate` (`:50-64`): Size 32x32; FontString `$parentText` (parentKey Text) `GameFontNormalSmall`, layer ARTWORK, anchor LEFT to button RIGHT, x=-2 y=0.

`OptionsCheckButtonTemplate`: not present in either tree. Surviving options variants (era `Blizzard_FrameXML/DeprecatedTemplates.xml`, identical file in Forever):
- `OptionsBaseCheckButtonTemplate` inherits UICheckButtonTemplate, Size 26x26, OnClick plays `IG_MAINMENU_OPTION_CHECKBOX_ON/OFF` (`:5-16`).
- `OptionsSmallCheckButtonTemplate` inherits OptionsBase; Text `GameFontNormalSmall` layer ARTWORK, LEFT to RIGHT, x=0 y=1 (`:18-32`).
- `InterfaceOptionsCheckButtonTemplate` / `InterfaceOptionsBaseCheckButtonTemplate` = OptionsBase (`:34-35`).

Radio button for reference: `UIRadioButtonTemplate` 16x16, `Interface\Buttons\UI-RadioButton` TexCoords normal 0-0.25, checked 0.25-0.5, highlight (ADD) 0.5-0.75, V 0-1; text GameFontNormalSmall LEFT→RIGHT x=5 (era `CheckButtonTemplates.xml:4-24`).

Forever: UI-CheckBox-Up/-Down/-Highlight/-Check/-Check-Disabled all YES (`fv/Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml:43-47`); UI-RadioButton YES (same file `:15`).

## 5. OptionsSliderTemplate

`OptionsSliderTemplate` inherits `UISliderTemplateWithLabels`, Size 144x17 (era `Blizzard_FrameXML/DeprecatedTemplates.xml:37-39`).
- `UISliderTemplate` (era `Blizzard_SharedXML/Classic/SharedUIPanelTemplates.xml:363-378`): orientation HORIZONTAL, HitRectInsets 0,0,-10,-10; track = NineSlice `UniqueCornersLayout` with kit `SliderBar` (atlases `SliderBar-NineSlice-*`, era `Classic/NineSliceLayouts.lua:106-117`), Thumb `Interface\Buttons\UI-SliderBar-Button-Horizontal` Size 32x32.
- Labels (era `Blizzard_SharedXML/Classic/SliderTemplates.xml:3-23`), layer ARTWORK: Text `GameFontHighlight` BOTTOM to slider TOP; Low `GameFontHighlightSmall` text LOW, TOPLEFT to BOTTOMLEFT x=-4 y=3; High `GameFontHighlightSmall` text HIGH, TOPRIGHT to BOTTOMRIGHT x=4 y=3.
- Vanilla file-based track (backdrop): `HorizontalSliderTemplate` (era `Classic/SharedUIPanelTemplates.xml:960-970`) = `BACKDROP_SLIDER_8_8`: bgFile `Interface\Buttons\UI-SliderBar-Background`, edgeFile `Interface\Buttons\UI-SliderBar-Border`, tile true, tileEdge true, tileSize 8, edgeSize 8, insets 3/3/6/6 (era `Blizzard_SharedXML/Backdrop.lua:59-67`); same HitRectInsets and 32x32 thumb.

Forever: UI-SliderBar-Background YES (`fv/Blizzard_SharedXML/Backdrop.lua:60`), UI-SliderBar-Border YES (`:61`), UI-SliderBar-Button-Horizontal YES (`fv/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:340`). Forever's `UISliderTemplate` is the same nine-slice + file thumb (`fv/.../Mainline/SharedUIPanelTemplates.xml:330-343`); `HorizontalSliderTemplate` does not exist in Forever, but `BACKDROP_SLIDER_8_8` does.

## 6. UIDropDownMenuTemplate

era `Blizzard_SharedXML/Classic/UIDropDownMenuTemplates.xml:220-354`:
- Frame Size 40x32 (`:221-223`).
- Layer ARTWORK, file `Interface\Glues\CharacterCreate\CharacterCreate-LabelFrame`:
  - Left: Size 25x64, TOPLEFT x=0 y=17, TexCoords 0, 0.1953125, 0, 1 (`:226-238`)
  - Middle: Size 115x64, LEFT to Left.RIGHT, TexCoords 0.1953125, 0.8046875, 0, 1 (`:239-247`)
  - Right: Size 25x64, LEFT to Middle.RIGHT, TexCoords 0.8046875, 1, 0, 1 (`:248-256`)
- Text: `GameFontHighlightSmall`, justifyH RIGHT, no wordwrap, Size 0x10, anchor RIGHT relativeKey Right x=-43 y=2 (`:257-268`).
- Icon (OVERLAY, hidden) 16x16, LEFT x=30 y=2 (`:271-280`).
- Arrow button: Size 24x24, TOPRIGHT relativeKey Right x=-16 y=-18 (`:284-294`). The Classic template uses the chat-frame arrow, not the scrollbar one:
  - Normal `Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up` 24x24 RIGHT (`:315-322`)
  - Pushed `Interface\ChatFrame\UI-ChatIcon-ScrollDown-Down` (`:323-330`)
  - Disabled `Interface\ChatFrame\UI-ChatIcon-ScrollDown-Disabled` (`:331-338`)
  - Highlight `Interface\Buttons\UI-Common-MouseHilight`, alphaMode ADD, 24x24 RIGHT (`:339-346`)
- Width: `UIDropDownMenu_SetWidth(frame, width, padding)` sets Middle width = width, frame width = width + padding or width + 50, Text width = width or width - 25 (era `Blizzard_SharedXML/Classic/UIDropDownMenu.lua:1262-1277`).
- List: `UIDropDownListTemplate` backdrop `BACKDROP_DARK_DIALOG_32_32` (`:173-177`), width maxWidth+25 (`:208`); buttons 100x16 (`:11`), `UIDROPDOWNMENU_BUTTON_HEIGHT` 16, `UIDROPDOWNMENU_BORDER_HEIGHT` 15 (era `UIDropDownMenu.lua:6-7`); highlight `Interface\QuestFrame\UI-QuestTitleHighlight` ADD, BACKGROUND, setAllPoints (`:14`); check/uncheck `Interface\Common\UI-DropDownRadioChecks` 16x16 LEFT, TexCoords check 0, 0.5, 0.5, 1.0 / uncheck 0.5, 1.0, 0.5, 1.0 (`:17-34`); item text LEFT x=-5, fonts `GameFontHighlightSmallLeft` (normal and highlight), `GameFontDisableSmallLeft` (`:160-169`).

Forever: CharacterCreate-LabelFrame YES (`fv/Blizzard_SharedXML/Mainline/UIDropDownMenuTemplates.xml:150`), UI-ChatIcon-ScrollDown-Up/Down/Disabled YES (same file `:195/:201/:207`), UI-Common-MouseHilight YES (`fv/Blizzard_AccountStore/Blizzard_AccountStoreItemDisplay.xml:16`), UI-DropDownRadioChecks YES (`fv/Blizzard_SharedXML/Mainline/UIDropDownMenu.lua:678`), UI-QuestTitleHighlight YES (`fv/Blizzard_AddOnList/AddonList.xml:5`). (UI-ScrollBar-ScrollDownButton-*: see section 11, all YES.)

## 7. InputBoxTemplate

In era the template itself is reskinned: `InputBoxVisualTemplate` uses atlases `common-search-border-left/right/middle` (era `Blizzard_SharedXML/SecureUIPanelTemplates.xml:42-67`). The old file recipe survives in Classic frames, identical in all of them:
- era `Blizzard_AuthChallengeUI/Blizzard_AuthChallengeUI.xml:13-34`, `Blizzard_GlueXML/Classic/CharacterServicesTemplates.xml:18-39`, `Blizzard_MoneyFrame/Classic/MoneyInputFrame.xml:17-52`.
- Layer BACKGROUND, file `Interface\Common\Common-Input-Border`:
  - Left: Size 8x20, LEFT x=-5 y=0, TexCoords 0, 0.0625, 0, 0.625
  - Right: Size 8x20, RIGHT x=0 y=0, TexCoords 0.9375, 1.0, 0, 0.625
  - Middle: Size 10x20, LEFT to Left.RIGHT, RIGHT to Right.LEFT, TexCoords 0.0625, 0.9375, 0, 0.625
- Font: the template's EditBox font is `ChatFontNormal` (era `SecureUIPanelTemplates.xml:66`). Scripts: Tab → `EditBox_OnTabPressed`, Escape → `EditBox_ClearFocus`, focus lost → `EditBox_ClearHighlight`, focus gained → `EditBox_HighlightText` (`:3-10`).
- Multi-line variant uses 8 separate files `Interface\Common\Common-Input-Border-TL/TR/T/BL/BR/B/L/R/M`, corners 8x8 at ±5 (era `SecureUIPanelTemplates.xml:116-169`).

Forever: Common-Input-Border YES (`fv/Blizzard_AuthChallengeUI/Blizzard_AuthChallengeUI.xml:13`).

## 8. UIPanelCloseButton

era `Blizzard_SharedXML/Classic/SharedUIPanelTemplates.xml:172-197`:
- `UIPanelCloseButtonNoScripts` Size 32x32; Disabled `Interface\Buttons\UI-Panel-MinimizeButton-Disabled`, Normal `...-Up`, Pushed `...-Down`, Highlight `...-Highlight` alphaMode ADD; no TexCoords (`:172-180`).
- `UIPanelCloseButton` adds OnClick `UIPanelCloseButton_OnClick` (`:188-192`); `UIPanelCloseButtonDefaultAnchors` TOPRIGHT x=4 y=4 (`:193-197`).
- Classic placements: bag frame TOPRIGHT x=0 y=-1 (era `Blizzard_UIPanels_Game/Classic/ContainerFrame.xml:370-373`); bank CENTER on TOPRIGHT x=-46 y=-24 (era `Blizzard_UIPanels_Game/Vanilla/BankFrame.xml:137-142`).

Forever's template is NOT vanilla: `UIPanelCloseButtonNoScripts` is Size 24x24 with atlases `RedButton-Exit-Disabled`, `RedButton-Exit`, `RedButton-exit-pressed`, `RedButton-Highlight` (ADD) (`fv/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:134-140`), frameLevel 510.

Forever: UI-Panel-MinimizeButton-Up **NO**, UI-Panel-MinimizeButton-Down **NO**, -Disabled YES (`fv/Blizzard_DebugTools/Blizzard_TableInspector.xml:100`), -Highlight YES (`:101`). The Up/Down files are not referenced anywhere in Forever, so the vanilla close button cannot be confirmed; Forever's own `UIPanelCloseButton` uses the red atlas.

## 9. Tabs

`CharacterFrameTabButtonTemplate` (era `Blizzard_FrameXML/Classic/CharacterFrameTemplates.xml:3-128`):
- Size 10x32 (`:4-6`), layer BACKGROUND.
- Selected art ("Disabled" set, shown when selected), file `Interface\PaperDollInfoFrame\UI-Character-ActiveTab`:
  - LeftDisabled 20x32, TOPLEFT x=0 y=4, TexCoords 0, 0.15625, 0, 1.0 (`:9-21`)
  - MiddleDisabled 88x32, LEFT to LeftDisabled.RIGHT, TexCoords 0.15625, 0.84375, 0, 1.0 (`:22-30`)
  - RightDisabled 20x32, LEFT to MiddleDisabled.RIGHT, TexCoords 0.84375, 1.0, 0, 1.0 (`:31-39`)
- Unselected art, file `Interface\PaperDollInfoFrame\UI-Character-InActiveTab`: Left 20x32 TOPLEFT 0,0; Middle 88x32; Right 20x32; same TexCoords (`:40-66`).
- Text: Size 0x10, CENTER x=0 y=2 (`:99-110`); `self.selectedTextY = 4` (`:71`). Fonts Normal `GameFontNormalSmall`, Highlight `GameFontHighlightSmall`, Disabled `GameFontHighlightSmall` (`:111-113`).
- Highlight `Interface\PaperDollInfoFrame\UI-Character-Tab-RealHighlight` ADD, TOPLEFT x=3 y=5, BOTTOMRIGHT x=-3 y=0 (`:114-127`).
- Resize: `PanelTemplates_TabResize(self, 0, nil, 36, maxTabWidth or 88)` on show (`:85`). TabResize: middle width = textWidth + padding (24 if nil), capped by maxWidth, min minWidth; tab width = middle + 2*Left width; highlight width = tab width (era `Blizzard_SharedXML/Classic/SharedUIPanelTemplates.lua:357-421`).
- Select: hide Left/Middle/Right, `Disable()`, disabled font `GameFontHighlightSmall`, text CENTER x=selectedTextX or 0, y=selectedTextY or -3, show the *Disabled textures (`:503-529`). Deselect: show Left/Middle/Right, `Enable()`, text y=deselectedTextY or 2, hide *Disabled (`:481-501`).

Options-window tabs `OptionsFrameTabButtonTemplate` (era `Blizzard_FrameXML/DeprecatedTemplates.xml:41-113`):
- Size 115x24; deselectedTextY -3, selectedTextY -2 (`:42-46`). Layer BORDER.
- Selected: `Interface\OptionsFrame\UI-OptionsFrame-ActiveTab` LeftDisabled 20x24 BOTTOMLEFT x=0 y=-3, TexCoords 0-0.15625; MiddleDisabled 88x24 0.15625-0.84375; RightDisabled 20x24 0.84375-1.0; V 0-1 (`:49-69`).
- Unselected: `Interface\OptionsFrame\UI-OptionsFrame-InActiveTab` Left 20x24 TOPLEFT, same TexCoords (`:70-90`).
- Text CENTER x=0 y=-3; fonts Normal `GameFontNormalSmall`, Highlight and Disabled `GameFontHighlightSmall` (`:99-106`).
- Highlight `Interface\PaperDollInfoFrame\UI-Character-Tab-Highlight` ADD, LEFT x=10 y=-4, RIGHT x=-10 y=-4 (`:107-112`); OnShow `PanelTemplates_TabResize(self, 0)` and highlight width = text width + 30 (`:94-97`).

Options category list `OptionsListButtonTemplate` (era `DeprecatedTemplates.xml:115-158`): Size 175x18; Text justifyH LEFT, no wrap; fonts `GameFontNormal`/`GameFontHighlight`; HighlightTexture `Interface\QuestFrame\UI-QuestLogTitleHighlight` ADD, TOPLEFT x=0 y=1, BOTTOMRIGHT x=0 y=1; highlight vertex color .196, .388, .8 (era `Blizzard_FrameXML/DeprecatedTemplates.lua:4`); text RIGHT to Toggle LEFT -2 (`DeprecatedTemplates.lua:5`). Toggle 14x14 TOPRIGHT x=-6 y=-1: `Interface\Buttons\UI-MinusButton-UP` / `UI-MinusButton-DOWN` / `UI-PlusButton-Hilight` ADD (`:118-136`).

Other Classic tab art: `TabButtonTemplate` uses `Interface\HelpFrame\HelpFrameTab-Active`/`-Inactive`, 16/32/16 x 32, TexCoords 0-0.25 / 0.25-0.75 / 0.75-1.0 (era `Classic/SharedUIPanelTemplates.xml:972-1070`).

Forever: UI-Character-ActiveTab YES (non-Camelot only, `fv/Blizzard_FrameXML/Cata/CharacterFrameTemplates.xml:7`), UI-Character-InActiveTab YES (non-Camelot only, `:28`), UI-Character-Tab-RealHighlight YES (non-Camelot only, `:89`), UI-Character-Tab-Highlight YES (`fv/Blizzard_BattlefieldMap/Mainline/Blizzard_BattlefieldMap.xml:48`), UI-OptionsFrame-ActiveTab YES (`fv/Blizzard_FrameXML/DeprecatedTemplates.xml:49`), UI-OptionsFrame-InActiveTab YES (`:70`), UI-QuestLogTitleHighlight YES (`fv/Blizzard_BlackMarketUI/Blizzard_BlackMarketUI.xml:230`), UI-MinusButton-UP/DOWN YES (`fv/Blizzard_FrameXML/DeprecatedTemplates.xml:133-134`), UI-PlusButton-Hilight YES (`:135`), HelpFrameTab-Active **NO**, HelpFrameTab-Inactive **NO**. `CharacterFrameTabButtonTemplate` in Forever is only the Cata file, loaded for cata/mists (`fv/Blizzard_FrameXML/Blizzard_FrameXML.toc:47-48`).

## 10. Bags and bank

Item button, `ItemButtonTemplate` (era `Blizzard_ItemButton/Classic/ItemButtonTemplate.xml:4-74`), which `ContainerFrameItemButtonTemplate` inherits (era `Blizzard_UIPanels_Game/Classic/ContainerFrame.xml:68`):
- Size 37x37 (`:5-7`).
- Icon `$parentIconTexture` (parentKey icon), layer BORDER, fills the button (`:9-11`).
- Count `NumberFontNormal` justifyH RIGHT, BOTTOMRIGHT x=-5 y=2, ARTWORK sub 2 (`:13-21`); Stock `NumberFontNormalYellow` TOPLEFT x=0 y=-2 (`:22-30`).
- searchOverlay OVERLAY sub 4, color 0,0,0,0.8, setAllPoints (`:33-35`).
- IconBorder `Interface\Common\WhiteIconFrame` 37x37 CENTER, OVERLAY, hidden (`:38-43`); IconOverlay 37x37 OVERLAY sub 1 (`:46-51`).
- NormalTexture `Interface\Buttons\UI-Quickslot2`, Size 64x64, CENTER x=0 y=-1 (`:60-71`).
- PushedTexture `Interface\Buttons\UI-Quickslot-Depress` (whole button) (`:72`).
- HighlightTexture `Interface\Buttons\ButtonHilight-Square`, alphaMode ADD (`:73`).
- Locked/greyed icon: vertex color 0.4,0.4,0.4 vs 1,1,1 (era `Blizzard_UIPanels_Game/Classic/ContainerFrame_Shared.lua:707-709`).
- Bag-only extras: quest overlay `$parentIconQuestTexture` 37x38 TOP, OVERLAY sub 2 (era `Classic/ContainerFrame.xml:82-88`), textures `TEXTURE_ITEM_QUEST_BANG = Interface\ContainerFrame\UI-Icon-QuestBang`, `TEXTURE_ITEM_QUEST_BORDER = Interface\ContainerFrame\UI-Icon-QuestBorder` (era `Blizzard_FrameXMLBase/Classic/Constants.lua:334-335`). Empty-slot sub-icon (rune slots) `Interface\PaperDoll\UI-Backpack-EmptySlot` (era `Classic/ContainerFrame_Shared.lua:1087`). The empty-slot background is not on the button: it is drawn in the bag art (below).

Slot layout (era `Classic/ContainerFrame_Shared.lua`): 4 columns (`NUM_CONTAINER_COLUMNS`, `:6`), CONTAINER_WIDTH 192 (`:11`); first button BOTTOMRIGHT of frame x=-12 y=9 (bags, `:962`) or TOPRIGHT x=-12 y=`FIRST_BACKPACK_BUTTON_OFFSET_BASE` -208 (backpack, `:960`, `:25`); next in row BOTTOMRIGHT to previous BOTTOMLEFT x=-5 y=0 (`:969`); new row BOTTOMRIGHT to the button 4 earlier TOPRIGHT x=0 y=4 (`:967`); row height 41 (`:859`).

Bag frame art (era `Classic/ContainerFrame.xml:201-262` and `ContainerFrame_Shared.lua`):
- Frame 256x256 (`ContainerFrame.xml:202`), width set to 192 (`ContainerFrame_Shared.lua:939`).
- Portrait 40x40 TOPLEFT x=4 y=-4, layer BACKGROUND, masked by `Interface\CHARACTERFRAME\TempPortraitAlphaMask` (`ContainerFrame.xml:205-219`).
- Name `GameFontHighlight` Size 112x12 TOPLEFT x=47 y=-10 (`:249-254`).
- Layer ARTWORK, file `Interface\ContainerFrame\UI-Bag-Components` (bank bags `UI-Bag-Components-Bank`, keyring `UI-Bag-Components-Keyring`, `ContainerFrame_Shared.lua:840-853`):
  - BackgroundTop 256x512 TOPRIGHT (`ContainerFrame.xml:222-227`); TexCoords set in code: bag whose size mod 4 = 2 → 0,1,0.189453125,0.330078125, height 72; one row → 0,1,0.00390625,0.16796875, height 86; else → 0,1,0.00390625,0.18359375, height 94 (`ContainerFrame_Shared.lua:870-881`).
  - BackgroundMiddle1 256x512 TOP to Top.BOTTOM, TexCoords 0,1,0.3515625,0.8515625 (`ContainerFrame.xml:228-234`); code: height = remainingRows*41-9, TexCoords 0,1,0.353515625, height/512+0.353515625 (`ContainerFrame_Shared.lua:897-915`).
  - BackgroundMiddle2 256x256 hidden, TexCoords 0,1,0.353515625,0.8515625 (`ContainerFrame.xml:235-241`).
  - BackgroundBottom 256x10, TexCoords 0,1,0.330078125,0.349609375 (`ContainerFrame.xml:242-248`; constants `ContainerFrame_Shared.lua:28-30`).
  - Frame height = top + bottom + middle heights (`:924`).
- 1-slot bag: `Interface\ContainerFrame\UI-Bag-1Slot` 99x74 TOPRIGHT, TexCoords 0, 0.7734375, 0, 0.578125 (`ContainerFrame.xml:255-261`); frame 99x70 (`ContainerFrame_Shared.lua:930-931`).
- Backpack: `Interface\ContainerFrame\UI-BackpackBackground` as BackgroundTop, height `BACKPACK_DEFAULT_TOPHEIGHT` 255, TexCoords 0,1,0,1 (16 slots); extended → height 210 and TexCoords 0,1,0,210/255 (`ContainerFrame_Shared.lua:735-744`, `:22-23`). `BACKPACK_BASE_HEIGHT` 240 (`:19`). Money frame TOPRIGHT x=-2 y=-215 (`:749`, `:17`).
- Keyring portrait `Interface\ContainerFrame\KeyRing-Bag-Icon` (`:944`).
- Close button TOPRIGHT x=0 y=-1 (`ContainerFrame.xml:370-373`).

Bank (era `Blizzard_UIPanels_Game/Vanilla/BankFrame.xml` and `BankFrame.lua`):
- `BankItemButtonGenericTemplate` inherits ItemButtonTemplate (`BankFrame.xml:3`), quest overlay 37x38 TOP (`:6-11`).
- Slot background `Bank-Slot-BG`: `Interface\BankFrame\Bank-Parts`, Size 51x50, TexCoords 0.015625, 0.8125, 0.1171875, 0.5078125 (`:74-77`), layer BORDER, TOPLEFT -6,5 / BOTTOMRIGHT 6,-7 around each button (`BankFrame.lua:176-185`).
- Rivet `Bank-Rivet`: Bank-Parts 12x12, TexCoords 0.015625, 0.203125, 0.0078125, 0.1015625 (`BankFrame.xml:78-81`), TOPLEFT to button BOTTOMRIGHT 0,2 / BOTTOMRIGHT 12,-10 (`BankFrame.lua:186-192`).
- Button spacing: 12 px horizontal, 7 px vertical (`BankFrame.lua:170-174`); first item TOPLEFT x=40 y=-73 (`BankFrame.xml:150-154`).
- Frame 384x512 (`:84`), art `Interface\BankFrame\UI-BankFrame` 512x512 TOPLEFT, ARTWORK (`:105-110`); title `GameFontHighlight` CENTER x=6 y=232 (`:111-115`).

Forever: UI-Quickslot2 YES (`fv/Blizzard_ItemButton/Shared/ItemButtonTemplate.xml:73`), UI-Quickslot-Depress YES (`:79`), ButtonHilight-Square YES (`:80`), WhiteIconFrame YES (`fv/Blizzard_BlackMarketUI/Blizzard_BlackMarketUI.xml:127`), TempPortraitAlphaMask YES (`fv/Blizzard_AccountStore/Blizzard_AccountStoreCategoryList.xml:27`), UI-Icon-QuestBang YES (`fv/Blizzard_FrameXMLBase/Constants.lua:274`), UI-Icon-QuestBorder YES (`:275`), UI-Bag-1Slot YES (`fv/Blizzard_UIPanels_Game/Mainline/ContainerFrame.xml:238`), UI-BackpackBackground YES (preload list `fv/Blizzard_GlueXML/Mainline/Redlist.xml:77`), **UI-Bag-Components NO, UI-Bag-Components-Bank NO, UI-Bag-Components-Keyring NO, KeyRing-Bag-Icon NO, PaperDoll\UI-Backpack-EmptySlot NO**, Bank-Parts YES (non-Camelot only, `fv/Blizzard_UIPanels_Game/Vanilla/BankFrame.xml:74`), UI-BankFrame YES (non-Camelot only, `:105`).
Forever's own bag button is modern: `SetNormalAtlas("ItemSlotFrame_Default")`, pushed/disabled/highlight atlases (`fv/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1669-1672`), slot backgrounds `bags-item-slot64` / `bags-item-slot-blank` (`:1953-1959`).

## 11. UIPanelScrollFrameTemplate scroll bar

era `Blizzard_SharedXML/SecureScrollTemplates.xml` and `SecureUIPanelTemplates.xml`:
- ScrollBar slider `UIPanelScrollBarTemplate` Size 16x0 (`SecureScrollTemplates.xml:7-8`), anchored TOPLEFT to scrollframe TOPRIGHT x=6 y=-16 and BOTTOMLEFT to BOTTOMRIGHT x=6 y=16 (`:46-50`).
- Up button BOTTOM to slider TOP, down button TOP to slider BOTTOM (`:10-25`); each Size 18x16 (`SecureUIPanelTemplates.xml:76-90`) with TexCoords 0.20, 0.80, 0.25, 0.75 (`UIPanelScrollBarButton`, `:72-74`):
  - Up: `Interface\Buttons\UI-ScrollBar-ScrollUpButton-Up` / `-Down` / `-Disabled` / `-Highlight` (ADD) (`:78-81`)
  - Down: `Interface\Buttons\UI-ScrollBar-ScrollDownButton-Up` / `-Down` / `-Disabled` / `-Highlight` (ADD) (`:86-89`)
- Thumb `Interface\Buttons\UI-ScrollBar-Knob` Size 18x24, TexCoords 0.20, 0.80, 0.125, 0.875 (`SecureScrollTemplates.xml:30-33`).
- Track art (drawn by each Classic frame, not by the template), `Interface\PaperDollInfoFrame\UI-Character-ScrollBar`, e.g. era `Blizzard_BindingUI/Blizzard_BindingUI.xml:227-247`, layer BORDER:
  - top 28x48 TOPRIGHT x=28 y=4, TexCoords 0, 0.484375, 0, 0.2
  - bottom 28x67 BOTTOMRIGHT x=28 y=-2, TexCoords 0.515625, 1.0, 0.1440625, 0.4140625
  - middle between them, TexCoords 0, 0.484375, 0.1640625, 1
  - Vanilla frame variant 31 wide: top 31x254 TexCoords 0, 0.484375, 0.0078125, 1.0; bottom 31x105 TexCoords 0.515625, 1.0, 0, 0.41015625 (era `Blizzard_FrameXML/Vanilla/WorldStateFrame.xml:765-803`).

Forever: all eight UI-ScrollBar-Scroll(Up|Down)Button-* YES (`fv/Blizzard_SharedXML/SecureUIPanelTemplates.xml:10-21`), UI-ScrollBar-Knob YES (`fv/Blizzard_SharedXML/SecureScrollTemplates.xml:30`), UI-Character-ScrollBar YES (`fv/Blizzard_GroupFinder/Shared/ScenarioFinder.xml:126`).

## 12. Font objects and colors

era `Blizzard_Fonts_Shared/Shared/FontStyles.xml` + `Fonts.xml`:

| Font | Inherits (size, shadow) | Color | lines |
|---|---|---|---|
| GameFontNormal | SystemFont_Shadow_Med1: FRIZQT__.TTF 12, shadow 1,-1 black (`Fonts.xml:275-284`) | NORMAL_FONT_COLOR | FontStyles.xml:50-52 |
| GameFontHighlight | GameFontNormal | WHITE_FONT_COLOR | :62-64 |
| GameFontDisable | GameFontNormal | r=0.5 g=0.5 b=0.5 | :86-88 |
| GameFontNormalSmall | SystemFont_Shadow_Small: FRIZQT__.TTF 10, shadow 1,-1 black (`Fonts.xml:39-45`) | NORMAL_FONT_COLOR | :56-58 |
| GameFontHighlightSmall | GameFontNormalSmall | WHITE_FONT_COLOR | :92-94 |
| GameFontDisableSmall | GameFontNormalSmall | DISABLED_FONT_COLOR | :112-114 |
| GameFontNormalLarge | SystemFont_Shadow_Large: FRIZQT__.TTF 16, shadow 1,-1 black (`Fonts.xml:597-606`) | r=1.0 g=0.82 b=0 | :172-174 |
| GameFontHighlightLarge | GameFontNormalLarge | r=1.0 g=1.0 b=1.0 | :196-198 |

- `NORMAL_FONT_COLOR`, `HIGHLIGHT_FONT_COLOR`, `GRAY_FONT_COLOR`, `WHITE_FONT_COLOR`, `DISABLED_FONT_COLOR`, `TOOLTIP_DEFAULT_COLOR`, `TOOLTIP_DEFAULT_BACKGROUND_COLOR` are NOT defined anywhere in the Lua/XML of either tree (no assignment found); the client provides them. Read them at runtime (`NORMAL_FONT_COLOR:GetRGB()`).
- Hardcoded equivalents present in the files: gold 1.0/0.82/0 (`GameFontNormalLarge`, FontStyles.xml:173), white 1/1/1 (`GameFontHighlightLarge`, :197), grey 0.5/0.5/0.5 (`GameFontDisable`, :87). The glue variants differ: `GlueFontNormalSmall` 1.0/0.78/0 (era `Blizzard_Fonts_Shared/Shared/GlueFontStyles.xml:42-44`), `GlueFontDisableSmall` 0.5/0.5/0.5 (`:55-57`).
- Dropdown items grey out with `GRAY_FONT_COLOR` and enable with `NORMAL_FONT_COLOR`/`HIGHLIGHT_FONT_COLOR` (era `Blizzard_SharedXML/Classic/UIDropDownMenu.lua:1412-1422`).

## 13. Forever's own templates: vanilla files or modern atlases?

| Template | Forever definition | Look |
|---|---|---|
| UIPanelButtonTemplate | `fv/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:315` → `UIPanelButtonNoTooltipTemplate` `fv/Blizzard_SharedXML/SecureUIPanelTemplates.xml:39-86` | Vanilla: same UI-Panel-Button-Up 3-slice, same TexCoords, same state swaps (`fv/.../SecureUIPanelTemplates.lua:36-79`), same fonts, same highlight (`fv/.../Mainline/SharedUIPanelTemplates.xml:3-5`). Only the tooltip mixin differs. |
| UICheckButtonTemplate | `fv/Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml:42-64` | Vanilla: identical files, 32x32, same text anchor. |
| InputBoxTemplate | `fv/Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml:43-70` | Modern: atlases `common-search-border-left/right/middle` (same sizes 8x20/8x20/10x20 and anchors). For vanilla, build the Common-Input-Border 3-slice by hand (section 7). |
| UIPanelCloseButton | `fv/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:134-152` | Modern: 24x24 red atlases `RedButton-Exit*`. Not vanilla, and the vanilla Up/Down files are not referenced in Forever. |
| UIPanelScrollFrameTemplate | `fv/Blizzard_SharedXML/SecureScrollTemplates.xml:7-53` + buttons `fv/.../SecureUIPanelTemplates.xml:3-22` | Vanilla: same UI-ScrollBar-* files, sizes, TexCoords and anchors (the track art is never part of the template). |
| UIDropDownMenuTemplate (extra) | `fv/Blizzard_SharedXML/Mainline/UIDropDownMenuTemplates.xml:146` | Vanilla: same CharacterCreate-LabelFrame 3-slice and UI-ChatIcon-ScrollDown arrow. |
| UISliderTemplate / OptionsSliderTemplate (extra) | `fv/.../Mainline/SharedUIPanelTemplates.xml:330-360`, `fv/Blizzard_FrameXML/DeprecatedTemplates.xml:37` | Same as era: SliderBar nine-slice atlases + file thumb (not the vanilla UI-SliderBar backdrop; use BACKDROP_SLIDER_8_8 for that). |
| ContainerFrameItemButtonTemplate (extra) | `fv/Blizzard_UIPanels_Game/Mainline/ContainerFrame.xml:77` | Base `ItemButton` intrinsic has UI-Quickslot2 64x64 CENTER 0,-1 / Quickslot-Depress / ButtonHilight-Square (`fv/Blizzard_ItemButton/Shared/ItemButtonTemplate.xml:73-80`), but the bag code switches to atlases `ItemSlotFrame_*` (`fv/.../Mainline/ContainerFrame.lua:1669-1672`). |

## Textures NOT referenced in Forever

- Interface\Buttons\UI-Panel-MinimizeButton-Up
- Interface\Buttons\UI-Panel-MinimizeButton-Down
- Interface\HelpFrame\HelpFrameTab-Active
- Interface\HelpFrame\HelpFrameTab-Inactive
- Interface\ContainerFrame\UI-Bag-Components
- Interface\ContainerFrame\UI-Bag-Components-Bank
- Interface\ContainerFrame\UI-Bag-Components-Keyring
- Interface\ContainerFrame\KeyRing-Bag-Icon
- Interface\PaperDoll\UI-Backpack-EmptySlot

Referenced only in files Forever does not load (Vanilla/Classic/Cata folders), so present in the tree but unproven for Camelot:
- Interface\DialogFrame\UI-DialogBox-Header
- Interface\PaperDollInfoFrame\UI-Character-ActiveTab
- Interface\PaperDollInfoFrame\UI-Character-InActiveTab
- Interface\PaperDollInfoFrame\UI-Character-Tab-RealHighlight
- Interface\BankFrame\Bank-Parts
- Interface\BankFrame\UI-BankFrame

Templates absent from both trees: `OptionsBoxTemplate`, `OptionsCheckButtonTemplate` (their exact vanilla numbers cannot be sourced here).

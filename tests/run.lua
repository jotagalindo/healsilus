-- Ejecuta las pruebas offline: luajit tests/run.lua [filtro] (desde la raíz del repositorio). Con filtro, solo
-- los ficheros cuya ruta lo contiene: luajit tests/run.lua tests/core
-- Sin compilador JIT, como el Lua del cliente de WoW. El de LuaJIT 2.1.0-beta3 (el de Debian, en la imagen del CI)
-- compila mal a veces un bucle caliente del mundo falso: en 1 de cada 8 pasadas, un aviso de "player" no llegaba al
-- marco apuntado para "player" (Wants daba falso) y fallaba alguna prueba de Recursos. Con el JIT apagado, ninguna.
if jit then
  jit.off()
  assert(not jit.status(), "the JIT compiler is still on")
end
package.path = "./tests/lib/?.lua;" .. package.path
local Harness = require("harness")
local filter = arg and arg[1]

local TEST_FILES = {
  "tests/core/test_init.lua",
  "tests/core/test_loader.lua",
  "tests/core/test_events.lua",
  "tests/core/test_combat_queue.lua",
  "tests/core/test_database.lua",
  "tests/core/test_handover.lua",
  "tests/core/test_modules.lua",
  "tests/healing/test_database.lua",
  "tests/healing/test_spells.lua",
  "tests/healing/test_druid.lua",
  "tests/core/test_profiles.lua",
  "tests/core/test_profile_views.lua",
  "tests/core/test_serializer.lua",
  "tests/core/test_media_curves.lua",
  "tests/healing/test_click_cast.lua",
  "tests/healing/test_prediction.lua",
  "tests/healing/test_containers.lua",
  "tests/healing/test_missing_buffs.lua",
  "tests/healing/test_unit_button.lua",
  "tests/healing/test_headers.lua",
  "tests/healing/test_preview.lua",
  "tests/core/test_config.lua",
  "tests/core/test_tab_modules.lua",
  "tests/core/test_tab_profiles.lua",
  "tests/core/test_widgets.lua",
  "tests/core/test_theme.lua",
  "tests/healing/test_tab_clicks.lua",
  "tests/healing/test_tab_frames.lua",
  "tests/healing/test_tab_lists.lua",
  "tests/healing/test_tab_layout.lua",
  "tests/core/test_diagnostics_commands.lua",
  "tests/core/test_bootstrap.lua",
  "tests/core/test_handover_flow.lua",
  "tests/core/test_load_all.lua",
  "tests/core/test_minimap_button.lua",
  "tests/healing/test_dispels.lua",
  "tests/healing/test_tab_debuffs.lua",
  "tests/healing/test_style_data.lua",
  "tests/healing/test_styles.lua",
  "tests/healing/test_style_tabs.lua",
  "tests/healing/test_snapping.lua",
  "tests/healing/test_dispel_override.lua",
  "tests/healing/test_move_mode.lua",
  "tests/healing/test_bar_layouts.lua",
  "tests/healing/test_healing_init.lua",
  "tests/healing/test_healing_extensions.lua",
  "tests/healing/test_healing_serializer.lua",
  "tests/healing/test_healing_diagnostics.lua",
  "tests/healing/test_healing_bootstrap.lua",
  "tests/core/test_package.lua",
  "tests/tank/test_nameplate_threat.lua",
  "tests/tank/test_tab_plates.lua",
  "tests/tank/test_tank_database.lua",
  "tests/tank/test_tank_diagnostics.lua",
  "tests/tank/test_tank_bootstrap.lua",
  "tests/bags/test_init.lua",
  "tests/bags/test_categories.lua",
  "tests/bags/test_database.lua",
  "tests/bags/test_inventory.lua",
  "tests/bags/test_character_store.lua",
  "tests/bags/test_search.lua",
  "tests/bags/test_junk.lua",
  "tests/bags/test_tooltip_counts.lua",
  "tests/bags/test_item_button.lua",
  "tests/bags/test_bag_window.lua",
  "tests/bags/test_blizzard_bags.lua",
  "tests/bags/test_tab_bags.lua",
  "tests/bags/test_bootstrap.lua",
  "tests/power/test_power_database.lua",
  "tests/power/test_power_bars.lua",
  "tests/power/test_tab_power.lua",
  "tests/power/test_power_diagnostics.lua",
  "tests/power/test_power_bootstrap.lua",
  "tests/groups/test_groups_database.lua",
  "tests/groups/test_group_finder.lua",
  "tests/groups/test_finder_bar.lua",
  "tests/groups/test_tab_groups.lua",
  "tests/groups/test_groups_diagnostics.lua",
  "tests/groups/test_groups_bootstrap.lua",
  "tests/gearscore/test_gearscore_database.lua",
  "tests/gearscore/test_score.lua",
  "tests/gearscore/test_inspect.lua",
  "tests/gearscore/test_tooltips.lua",
  "tests/gearscore/test_paper_doll.lua",
  "tests/gearscore/test_tab_gearscore.lua",
  "tests/gearscore/test_gearscore_diagnostics.lua",
  "tests/gearscore/test_gearscore_bootstrap.lua",
}

local matched = 0
for _, path in ipairs(TEST_FILES) do
  if not filter or string.find(path, filter, 1, true) then
    matched = matched + 1
    local chunk, loadError = loadfile(path)
    if not chunk then
      Harness.failed = Harness.failed + 1
      Harness.failures[#Harness.failures + 1] = path .. "\n" .. tostring(loadError)
    else
      Harness.describe(path, chunk)
    end
  end
end

if matched == 0 then
  print("No test file matches the filter: " .. tostring(filter))
  os.exit(1)
end

if not Harness.Report() then
  os.exit(1)
end

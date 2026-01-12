local function notify(msg)
  BeginTextCommandThefeedPost("STRING")
  AddTextComponentSubstringPlayerName(msg)
  EndTextCommandThefeedPostTicker(false, false)
end

local function getPlayerVeh()
  local ped = PlayerPedId()
  if not IsPedInAnyVehicle(ped, false) then return 0 end
  local veh = GetVehiclePedIsIn(ped, false)
  if veh == 0 then return 0 end
  if Config.DriverOnly and GetPedInVehicleSeat(veh, -1) ~= ped then
    return 0
  end
  return veh
end

local function clamp(n, min, max)
  n = tonumber(n)
  if not n then return min end
  if n < min then return min end
  if n > max then return max end
  return n
end

local colorNames, colorIds = {}, {}
for _, c in ipairs(Config.ColorPresets) do
  colorNames[#colorNames+1] = c.name
  colorIds[#colorIds+1] = c.id
end

local tintNames, tintIds = {}, {}
for _, t in ipairs(Config.WindowTints) do
  tintNames[#tintNames+1] = t.name
  tintIds[#tintIds+1] = t.id
end

local plateNames, plateIds = {}, {}
for _, p in ipairs(Config.PlateStyles) do
  plateNames[#plateNames+1] = p.name
  plateIds[#plateIds+1] = p.id
end

local wheelTypeNames, wheelTypeIds = {}, {}
for _, w in ipairs(Config.WheelTypes) do
  wheelTypeNames[#wheelTypeNames+1] = w.name
  wheelTypeIds[#wheelTypeIds+1] = w.id
end

-- Menus
Citizen.CreateThread(function()
  WarMenu.CreateMenu('vehcustoms', 'Vehicle Customs', 'Customize your vehicle')
  WarMenu.CreateSubMenu('colors', 'vehcustoms', 'Colors')
  WarMenu.CreateSubMenu('extras', 'vehcustoms', 'Extras')
  WarMenu.CreateSubMenu('appearance', 'vehcustoms', 'Appearance')
  WarMenu.CreateSubMenu('wheels', 'vehcustoms', 'Wheels')
end)

-- Menu state
local state = {
  primaryPreset = 1,
  secondaryPreset = 1,
  pearlPreset = 1,
  wheelColorPreset = 1,

  tint = 1,
  plate = 1,
  wheelType = 1,

  neon = false,
  xenon = false,

  wheelModIndex = 0,
  wheelModMax = 0,
  liveryIndex = 0,
  liveryMax = 0,

  extras = {}, -- [extraId]=bool
}

local function findPresetIndexById(list, id)
  for i, v in ipairs(list) do
    if v == id then return i end
  end
  return 1
end

local function refreshFromVehicle(veh)
  if veh == 0 then return end
  SetVehicleModKit(veh, 0)

  -- Colors
  local p1, p2 = GetVehicleColours(veh)
  local pearl, wheelCol = GetVehicleExtraColours(veh)

  state.primaryPreset = findPresetIndexById(colorIds, p1)
  state.secondaryPreset = findPresetIndexById(colorIds, p2)
  state.pearlPreset = findPresetIndexById(colorIds, pearl)
  state.wheelColorPreset = findPresetIndexById(colorIds, wheelCol)

  -- Tint
  local tintId = GetVehicleWindowTint(veh)
  state.tint = findPresetIndexById(tintIds, tintId)

  -- Plate style
  local plateId = GetVehicleNumberPlateTextIndex(veh)
  state.plate = findPresetIndexById(plateIds, plateId)

  -- Neon + Xenon
  local neonOn = false
  for i = 0, 3 do
    if IsVehicleNeonLightEnabled(veh, i) then neonOn = true break end
  end
  state.neon = neonOn
  state.xenon = IsToggleModOn(veh, 22)

  -- Livery
  state.liveryMax = GetVehicleLiveryCount(veh) or 0
  if state.liveryMax < 0 then state.liveryMax = 0 end
  state.liveryIndex = GetVehicleLivery(veh)
  if state.liveryIndex < 0 then state.liveryIndex = 0 end

  -- Wheels
  local wt = GetVehicleWheelType(veh)
  state.wheelType = findPresetIndexById(wheelTypeIds, wt)

  state.wheelModMax = GetNumVehicleMods(veh, 23) or 0
  state.wheelModIndex = GetVehicleMod(veh, 23)
  if state.wheelModIndex < 0 then state.wheelModIndex = 0 end

  -- Extras
  state.extras = {}
  for extraId = Config.ExtrasMin, Config.ExtrasMax do
    if DoesExtraExist(veh, extraId) then
      state.extras[extraId] = IsVehicleExtraTurnedOn(veh, extraId)
    end
  end
end

-- Apply helpers
local function applyPrimary(veh, colorId)
  SetVehicleModKit(veh, 0)
  local _, sec = GetVehicleColours(veh)
  SetVehicleColours(veh, colorId, sec)
end

local function applySecondary(veh, colorId)
  SetVehicleModKit(veh, 0)
  local pri, _ = GetVehicleColours(veh)
  SetVehicleColours(veh, pri, colorId)
end

local function applyPearl(veh, pearlId)
  SetVehicleModKit(veh, 0)
  local _, wheelCol = GetVehicleExtraColours(veh)
  SetVehicleExtraColours(veh, pearlId, wheelCol)
end

local function applyWheelColor(veh, wheelColorId)
  SetVehicleModKit(veh, 0)
  local pearl, _ = GetVehicleExtraColours(veh)
  SetVehicleExtraColours(veh, pearl, wheelColorId)
end

local function applyExtra(veh, extraId, enabled)
  SetVehicleExtra(veh, extraId, enabled and 0 or 1) -- 0 = enable, 1 = disable
end

local function applyNeon(veh, enabled)
  for i = 0, 3 do
    SetVehicleNeonLightEnabled(veh, i, enabled)
  end
end

local function applyXenon(veh, enabled)
  SetVehicleModKit(veh, 0)
  ToggleVehicleMod(veh, 22, enabled)
end

local function applyTint(veh, tintId)
  SetVehicleWindowTint(veh, tintId)
end

local function applyPlate(veh, plateId)
  SetVehicleNumberPlateTextIndex(veh, plateId)
end

local function applyWheelType(veh, wheelTypeId)
  SetVehicleWheelType(veh, wheelTypeId)
  state.wheelModMax = GetNumVehicleMods(veh, 23) or 0
  if state.wheelModMax <= 0 then
    state.wheelModIndex = 0
  else
    if state.wheelModIndex > state.wheelModMax - 1 then
      state.wheelModIndex = 0
      SetVehicleMod(veh, 23, state.wheelModIndex, false)
    end
  end
end

local function applyWheelMod(veh, modIndex)
  SetVehicleModKit(veh, 0)
  SetVehicleMod(veh, 23, modIndex, false)
end

local function applyLivery(veh, liveryIndex)
  if state.liveryMax and state.liveryMax > 0 then
    SetVehicleLivery(veh, liveryIndex)
  end
end

-- Open key thread
Citizen.CreateThread(function()
  while true do
    Citizen.Wait(0)

    if IsControlJustReleased(0, Config.OpenKey) then
      local veh = getPlayerVeh()
      if veh == 0 then
        if Config.DriverOnly then
          notify("~r~You must be driving a vehicle to use Vehicle Customs.")
        else
          notify("~r~You must be in a vehicle to use Vehicle Customs.")
        end
      else
        refreshFromVehicle(veh)
        WarMenu.OpenMenu('vehcustoms')
      end
    end
  end
end)

-- Menu thread
Citizen.CreateThread(function()
  while true do
    Citizen.Wait(0)

    if WarMenu.IsAnyMenuOpened() then
      local veh = getPlayerVeh()
      if veh == 0 then
        WarMenu.CloseMenu()
        notify("~r~Vehicle Customs closed (no valid vehicle).")
      else
        -- Root menu
        if WarMenu.Begin('vehcustoms') then
          WarMenu.ToolTip("Customize your current vehicle: colors, extras, wheels, and more.")
          WarMenu.MenuButton("Colors", "colors")
          WarMenu.MenuButton("Appearance", "appearance")
          WarMenu.MenuButton("Wheels", "wheels")
          WarMenu.MenuButton("Extras", "extras")

          if WarMenu.Button("Refresh from vehicle") then
            refreshFromVehicle(veh)
            notify("~g~Refreshed.")
          end

          WarMenu.End()
        end

        -- Colors submenu
        if WarMenu.Begin('colors') then
          local pressed

          pressed, state.primaryPreset = WarMenu.ComboBox("Primary (preset)", colorNames, state.primaryPreset)
          if pressed or WarMenu.IsItemHovered() then
            applyPrimary(veh, colorIds[state.primaryPreset])
          end

          pressed, state.secondaryPreset = WarMenu.ComboBox("Secondary (preset)", colorNames, state.secondaryPreset)
          if pressed or WarMenu.IsItemHovered() then
            applySecondary(veh, colorIds[state.secondaryPreset])
          end

          pressed, state.pearlPreset = WarMenu.ComboBox("Pearlescent (preset)", colorNames, state.pearlPreset)
          if pressed or WarMenu.IsItemHovered() then
            applyPearl(veh, colorIds[state.pearlPreset])
          end

          pressed, state.wheelColorPreset = WarMenu.ComboBox("Wheel Color (preset)", colorNames, state.wheelColorPreset)
          if pressed or WarMenu.IsItemHovered() then
            applyWheelColor(veh, colorIds[state.wheelColorPreset])
          end

          local ok, input

          ok, input = WarMenu.InputButton("Set Primary by ID", "FMMC_KEY_TIP8", tostring(colorIds[state.primaryPreset]), 3, "0-159")
          if ok and input then
            local id = clamp(input, 0, 159)
            applyPrimary(veh, id)
            notify(("~g~Primary set to ID %d"):format(id))
          end

          ok, input = WarMenu.InputButton("Set Secondary by ID", "FMMC_KEY_TIP8", tostring(colorIds[state.secondaryPreset]), 3, "0-159")
          if ok and input then
            local id = clamp(input, 0, 159)
            applySecondary(veh, id)
            notify(("~g~Secondary set to ID %d"):format(id))
          end

          ok, input = WarMenu.InputButton("Set Pearl by ID", "FMMC_KEY_TIP8", tostring(colorIds[state.pearlPreset]), 3, "0-159")
          if ok and input then
            local id = clamp(input, 0, 159)
            applyPearl(veh, id)
            notify(("~g~Pearlescent set to ID %d"):format(id))
          end

          ok, input = WarMenu.InputButton("Set Wheel Color by ID", "FMMC_KEY_TIP8", tostring(colorIds[state.wheelColorPreset]), 3, "0-159")
          if ok and input then
            local id = clamp(input, 0, 159)
            applyWheelColor(veh, id)
            notify(("~g~Wheel color set to ID %d"):format(id))
          end

          WarMenu.End()
        end

        -- Appearance submenu
        if WarMenu.Begin('appearance') then
          local pressed

          pressed, state.tint = WarMenu.ComboBox("Window Tint", tintNames, state.tint)
          if pressed or WarMenu.IsItemHovered() then
            applyTint(veh, tintIds[state.tint])
          end

          pressed, state.plate = WarMenu.ComboBox("Plate Style", plateNames, state.plate)
          if pressed or WarMenu.IsItemHovered() then
            applyPlate(veh, plateIds[state.plate])
          end

          local neonPressed = WarMenu.CheckBox("Neon Lights", state.neon)
          if neonPressed then
            state.neon = not state.neon
            applyNeon(veh, state.neon)
          end

          local xenonPressed = WarMenu.CheckBox("Xenon Headlights", state.xenon)
          if xenonPressed then
            state.xenon = not state.xenon
            applyXenon(veh, state.xenon)
          end

          if state.liveryMax and state.liveryMax > 0 then
            local items = {}
            for i = 0, state.liveryMax - 1 do
              items[#items+1] = ("Livery %d"):format(i)
            end

            local idx = state.liveryIndex + 1
            pressed, idx = WarMenu.ComboBox("Livery", items, idx)
            if pressed or WarMenu.IsItemHovered() then
              state.liveryIndex = idx - 1
              applyLivery(veh, state.liveryIndex)
            end
          else
            WarMenu.Button("Livery", "None available")
          end

          WarMenu.End()
        end

        -- Wheels submenu
        if WarMenu.Begin('wheels') then
          local pressed

          pressed, state.wheelType = WarMenu.ComboBox("Wheel Type", wheelTypeNames, state.wheelType)
          if pressed or WarMenu.IsItemHovered() then
            applyWheelType(veh, wheelTypeIds[state.wheelType])
          end

          if state.wheelModMax and state.wheelModMax > 0 then
            local wheelItems = {}
            for i = 0, state.wheelModMax - 1 do
              wheelItems[#wheelItems+1] = ("Wheel %d"):format(i)
            end

            local idx = state.wheelModIndex + 1
            pressed, idx = WarMenu.ComboBox("Wheel Design", wheelItems, idx)
            if pressed or WarMenu.IsItemHovered() then
              state.wheelModIndex = idx - 1
              applyWheelMod(veh, state.wheelModIndex)
            end
          else
            WarMenu.Button("Wheel Design", "Not supported")
          end

          WarMenu.End()
        end

        -- Extras submenu
        if WarMenu.Begin('extras') then
          local any = false
          for extraId = Config.ExtrasMin, Config.ExtrasMax do
            if DoesExtraExist(veh, extraId) then
              any = true
              local enabled = state.extras[extraId] == true
              local pressed = WarMenu.CheckBox(("Extra %d"):format(extraId), enabled)
              if pressed then
                enabled = not enabled
                state.extras[extraId] = enabled
                applyExtra(veh, extraId, enabled)
              end
            end
          end

          if not any then
            WarMenu.Button("No extras found on this vehicle")
          end

          WarMenu.End()
        end
      end
    else
      Citizen.Wait(150)
    end
  end
end)

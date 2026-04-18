local ESX = exports['es_extended']:getSharedObject()

local isUiOpen = false
local currentRaceData = {}
local isPlayerInRace = false
local currentLap = 0
local totalLaps = 0
local currentCheckpointIndex = 0
local raceCountdownActive = false
local currentKartNetId = nil

-- NPC and ox_target setup
CreateThread(function()
    RequestModel(Config.NpcHash)
    while not HasModelLoaded(Config.NpcHash) do
        Wait(0)
    end

    local npcPed = CreatePed(0, Config.NpcHash, Config.NpcLocation.x, Config.NpcLocation.y, Config.NpcLocation.z, Config.NpcLocation.w, false, true)
    FreezeEntityPosition(npcPed, true)
    SetEntityInvincible(npcPed, true)
    SetBlockingOfNonTemporaryEvents(npcPed, true)
    TaskStartScenarioInPlace(npcPed, "WORLD_HUMAN_CLIPBOARD", 0, true)

    exports.ox_target:addLocalEntity(npcPed, {
        {
            name = 'open_karting_menu',
            icon = 'fa-solid fa-flag-checkered',
            label = 'Go Karting',
            onSelect = function()
                TriggerServerEvent('karting:getRaceInfo')
            end
        }
    })
end)

-- UI Interaction Functions
function ToggleUI(open, raceInfo)
    isUiOpen = open
    SetNuiFocus(open, open)
    SendNUIMessage({
        type = "toggle",
        display = open,
        raceInfo = raceInfo,
        playerName = GetPlayerName(PlayerId())
    })
end

-- Close UI callback
RegisterNUICallback('closeUI', function()
    ToggleUI(false)
end)

-- Server Event Handlers
RegisterNetEvent('karting:openMenu', function(raceInfo)
    ToggleUI(true, raceInfo)
end)

RegisterNetEvent('karting:updateRaceInfo', function(raceInfo)
    SendNUIMessage({
        type = "updateRaceInfo",
        raceInfo = raceInfo
    })
end)

RegisterNetEvent('karting:updateAccountInfo', function(data)
    SendNUIMessage({
        type = "updateAccountInfo",
        data = data
    })
end)

RegisterNetEvent('karting:raceStarted', function(raceId, gridIndex, laps)
    local playerPed = PlayerPedId()
    local spawnPos = Config.StartingPositions[gridIndex]
    
    -- 1. Teleport and Spawn
    DoScreenFadeOut(500)
    Wait(500)
    
    -- Clear area of old vehicles if any
    local oldVeh = GetVehiclePedIsIn(playerPed, false)
    if oldVeh ~= 0 then DeleteVehicle(oldVeh) end

    -- Request Model
    local model = `veto2`
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(0) end

    local kart = CreateVehicle(model, spawnPos.x, spawnPos.y, spawnPos.z, spawnPos.w or 0.0, true, false)
    SetPedIntoVehicle(playerPed, kart, -1)
    
    -- 2. Lockdown
    SetEntityInvincible(kart, true)
    FreezeEntityPosition(kart, true) -- Can't move
    SetVehicleDoorsLocked(kart, 4) -- Can't get out
    
    isPlayerInRace = true
    currentRaceId = raceId
    totalLaps = laps
    currentLap = 0
    
    DoScreenFadeIn(1000)

    -- 3. Countdown
    local count = Config.CountdownTime
    while count > 0 do
        -- Show big scaleform or simple text
        ESX.ShowNotification("~b~" .. count .. "...")
        PlaySoundFrontend(-1, "Count_Beep_Regular", "DLC_HEIST_HACKING_SNAKE_SOUNDS", 1)
        Wait(1000)
        count = count - 1
    end

    -- 4. GO!
    FreezeEntityPosition(kart, false)
    PlaySoundFrontend(-1, "Count_Beep_Good", "DLC_HEIST_HACKING_SNAKE_SOUNDS", 1)
    ESX.ShowNotification("~g~GO!")
end)

RegisterNetEvent('karting:finishRace', function()
    isPlayerInRace = false
    SendNUIMessage({type = "hideScoreboard"})
    ESX.ShowNotification('The race is over!')
    
    -- Teleport player back and delete kart
    TriggerServerEvent('karting:cleanupAfterRace')
end)

RegisterNetEvent('karting:updateScoreboard', function(scoreboardData)
    if isPlayerInRace then
        SendNUIMessage({
            type = "updateScoreboard",
            scoreboard = scoreboardData
        })
    end
end)

RegisterNetEvent('karting:receiveKartNetId', function(netId)
    currentKartNetId = netId
end)

-- Race Logic Thread
CreateThread(function()
    while true do
        local sleep = 1000
        if isPlayerInRace then
            sleep = 0
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            local currentKart = NetToVeh(currentKartNetId)

            -- Countdown Logic
            if raceCountdownActive then
                DisableAllControlActions(0)
                SetNuiFocus(false, false) -- Make sure we don't have focus
                FreezeEntityPosition(currentKart, true)
                for i = Config.CountdownTime, 1, -1 do
                    ESX.ShowNotification('Race starts in ' .. i .. '...')
                    Wait(1000)
                end
                ESX.ShowNotification('GO!')
                FreezeEntityPosition(currentKart, false)
                raceCountdownActive = false
                EnableAllControlActions(0)
                Wait(0) -- Let the next loop start
            end

            -- Main Race Loops
            if not raceCountdownActive then
                SetNuiFocus(false, false)
                DisableControlAction(0, 75, true) -- Disable F (Get out of vehicle)

                -- Checkpoint Logic
                local targetCheckpoint = Config.Checkpoints[currentCheckpointIndex]
                local finishLineCoords = Config.FinishLineCheckpoint
                
                DrawMarker(1, targetCheckpoint.x, targetCheckpoint.y, targetCheckpoint.z - 1.0, 0, 0, 0, 0, 0, 0, 2.0, 2.0, 1.0, 255, 0, 0, 100, false, true, 2, false, nil, nil, false)

                -- Check if at a checkpoint
                if #(playerCoords - targetCheckpoint) < 3.0 then
                    if currentCheckpointIndex < #Config.Checkpoints then
                        currentCheckpointIndex = currentCheckpointIndex + 1
                    else
                        -- Finish Line condition
                        if #(playerCoords - finishLineCoords) < 3.0 then
                            TriggerServerEvent('karting:completedLap', currentRaceData.id)
                            currentLap = currentLap + 1
                            currentCheckpointIndex = 1
                        end
                    end
                end
                
                -- Update client side UI elements during the race if needed
                SendNUIMessage({
                    type = "updateRaceStats",
                    currentLap = currentLap,
                    totalLaps = totalLaps
                })
            end
        end
        Wait(sleep)
    end
end)

-- Server callbacks from UI
RegisterNUICallback('startRace', function(data, cb)
    TriggerServerEvent('karting:startRaceServer', data.raceId)
    cb('ok')
end)

RegisterNUICallback('invitePlayer', function(data, cb)
    TriggerServerEvent('karting:invitePlayerServer', data)
    cb('ok')
end)

RegisterNUICallback('kickPlayer', function(data, cb)
    TriggerServerEvent('karting:kickPlayerServer', data)
    cb('ok')
end)

RegisterNUICallback('updateAccountName', function(data, cb)
    TriggerServerEvent('karting:updateAccountNameServer', data)
    cb('ok')
end)

RegisterNUICallback('getConfig', function(data, cb)
    cb({
        Config = {
            MaxLobbyPlayers = Config.MaxLobbyPlayers
        }
    })
end)
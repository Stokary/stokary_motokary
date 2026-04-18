local ESX = exports['es_extended']:getSharedObject()

local activeRaces = {} -- Stores race data by raceId
local playerKarts = {} -- Stores netIds of karts per player

-- Get race info function for UI open
RegisterNetEvent('karting:getRaceInfo', function()
    local src = source
    local raceInProgress = false
    local currentRaceId = nil

    for _, race in pairs(activeRaces) do
        if race.status == "created" or race.status == "started" then
            raceInProgress = true
            currentRaceId = race.id
            break
        end
    end

    local response = {
        raceInProgress = raceInProgress,
        activeRaces = activeRaces,
        allPlayers = ESX.GetExtendedPlayers() -- Get all online players for invitations
    }
    
    TriggerClientEvent('karting:openMenu', src, response)
end)

-- Server callbacks from NUI via Client
RegisterNetEvent('karting:createRaceServer', function(data)
    local src = source
    
    -- Check for race in progress
    for _, race in pairs(activeRaces) do
        if race.status == "started" then
            TriggerClientEvent('esx:showNotification', src, 'A race is already in progress!')
            return
        end
    end

    local raceId = "race_" .. os.time()
    activeRaces[raceId] = {
        id = raceId,
        leaderId = src,
        lobbyName = data.lobbyName or "Lobby #" .. os.time(),
        maxPlayers = data.maxPlayers or Config.MaxLobbyPlayers,
        totalLaps = data.totalLaps or 3,
        players = {src},
        kickedPlayers = {},
        status = "created",
        positions = {}
    }
    
    -- Update all clients that UI is open
    TriggerEvent('karting:broadcastingUpdate')
end)

RegisterNetEvent('karting:invitePlayerServer', function(data)
    local src = source
    local invitedSrc = tonumber(data.playerId)
    local raceId = data.raceId
    
    if activeRaces[raceId] and activeRaces[raceId].leaderId == src then
        if #activeRaces[raceId].players < activeRaces[raceId].maxPlayers then
            table.insert(activeRaces[raceId].players, invitedSrc)
            TriggerClientEvent('esx:showNotification', invitedSrc, 'You have been invited to a karting race! Open the tablet to join.')
            TriggerClientEvent('esx:showNotification', src, 'Player ' .. GetPlayerName(invitedSrc) .. ' invited.')
            TriggerEvent('karting:broadcastingUpdate')
        else
            TriggerClientEvent('esx:showNotification', src, 'The lobby is full!')
        end
    end
end)

RegisterNetEvent('karting:kickPlayerServer', function(data)
    local src = source
    local kickedSrc = tonumber(data.playerId)
    local raceId = data.raceId
    
    if activeRaces[raceId] and activeRaces[raceId].leaderId == src then
        -- Find player index
        local playerIndex = -1
        for i, pSrc in ipairs(activeRaces[raceId].players) do
            if pSrc == kickedSrc then
                playerIndex = i
                break
            end
        end

        if playerIndex ~= -1 then
            table.remove(activeRaces[raceId].players, playerIndex)
            table.insert(activeRaces[raceId].kickedPlayers, kickedSrc)
            TriggerClientEvent('esx:showNotification', kickedSrc, 'You have been kicked from the karting race lobby.')
            TriggerClientEvent('esx:showNotification', src, 'Player ' .. GetPlayerName(kickedSrc) .. ' kicked.')
            TriggerEvent('karting:broadcastingUpdate')
        end
    end
end)

RegisterNetEvent('karting:startRaceServer', function(raceId)
    local src = source
    local race = activeRaces[raceId]

    -- Security: Only the leader can start the race
    if race and race.leaderId == src and race.status == "created" then
        race.status = "started"
        
        -- Assign players to grid positions and prepare initial scoreboard data
        for i, playerSrc in ipairs(race.players) do
            local startPos = Config.StartingPositions[i]
            
            -- Initialize their position data
            race.positions[playerSrc] = {
                playerId = playerSrc,
                playerName = GetPlayerName(playerSrc),
                lapsCompleted = 0,
                checkpointIndex = 1,
                lastUpdateTime = os.time()
            }

            -- Tell each client to start their local race sequence
            TriggerClientEvent('karting:raceStarted', playerSrc, raceId, i, race.totalLaps)
        end
        
        -- Notify everyone that a race is now in progress (disables "Create" button)
        TriggerEvent('karting:broadcastingUpdate')
    end
end)

RegisterNetEvent('karting:spawnKartServer', function(startPositionIndex)
    local src = source
    local spawnCoords = Config.StartingPositions[startPositionIndex]
    
    -- Spawn vehicle server-side to ensure proper netId
    local kartVeh = CreateVehicle(Config.KartVehicle, spawnCoords.x, spawnCoords.y, spawnCoords.z, spawnCoords.heading, true, true)
    while not DoesEntityExist(kartVeh) do Wait(0) end
    
    local netId = NetworkGetNetworkIdFromEntity(kartVeh)
    playerKarts[src] = netId
    
    TaskWarpPedIntoVehicle(GetPlayerPed(src), kartVeh, -1)
    TriggerClientEvent('karting:receiveKartNetId', src, netId)
end)

RegisterNetEvent('karting:completedLap', function(raceId)
    local src = source
    if activeRaces[raceId] and activeRaces[raceId].positions[src] then
        activeRaces[raceId].positions[src].lapsCompleted = activeRaces[raceId].positions[src].lapsCompleted + 1
        activeRaces[raceId].positions[src].checkpointIndex = 1 -- Reset for next lap
        activeRaces[raceId].positions[src].lastUpdateTime = os.time()
        
        -- Re-calculate positions for scoreboard
        TriggerEvent('karting:calculateRacePositions', raceId)
    end
end)

RegisterNetEvent('karting:cleanupAfterRace', function()
    local src = source
    if playerKarts[src] then
        local kartVeh = NetworkGetEntityFromNetworkId(playerKarts[src])
        if DoesEntityExist(kartVeh) then
            DeleteEntity(kartVeh)
        end
        playerKarts[src] = nil
    end
end)

-- Internal Server Functions/Events
RegisterNetEvent('karting:broadcastingUpdate', function()
    local allPlayers = {}
    local xPlayers = ESX.GetExtendedPlayers()
    
    for _, xPlayer in pairs(xPlayers) do
        table.insert(allPlayers, {
            source = xPlayer.source,
            playerName = GetPlayerName(xPlayer.source)
        })
    end

    -- Send the full data package so JS doesn't crash on .forEach
    TriggerClientEvent('karting:updateRaceInfo', -1, {
        raceInProgress = false, 
        activeRaces = activeRaces,
        allPlayers = allPlayers
    })
end)

RegisterNetEvent('karting:calculateRacePositions', function(raceId)
    if activeRaces[raceId] then
        local positionsTable = {}
        for playerId, data in pairs(activeRaces[raceId].positions) do
            table.insert(positionsTable, data)
        end
        
        -- Sort logic (more laps = higher position, then by last update time for ties)
        table.sort(positionsTable, function(a, b)
            if a.lapsCompleted ~= b.lapsCompleted then
                return a.lapsCompleted > b.lapsCompleted
            end
            return a.lastUpdateTime < b.lastUpdateTime
        end)
        
        activeRaces[raceId].sortedPositions = positionsTable
        
        -- Check if race is over (e.g. all players completed all laps)
        local raceOver = true
        for _, pos in pairs(activeRaces[raceId].sortedPositions) do
            if pos.lapsCompleted < activeRaces[raceId].totalLaps then
                raceOver = false
                break
            end
        end

        if raceOver then
            TriggerEvent('karting:endRaceServer', raceId)
        else
            TriggerEvent('karting:broadcastScoreboardUpdate', raceId)
        end
    end
end)

RegisterNetEvent('karting:broadcastScoreboardUpdate', function(raceId)
    if activeRaces[raceId] then
        local scoreboardData = {}
        local sortedPositions = activeRaces[raceId].sortedPositions or {}
        local top5 = {}
        
        -- Prepare Top 5
        for i = 1, math.min(5, #sortedPositions) do
            local pos = sortedPositions[i]
            table.insert(top5, {
                position = i,
                playerName = pos.playerName,
                lapsCompleted = pos.lapsCompleted,
                playerId = pos.playerId
            })
        end
        
        scoreboardData.top5 = top5
        
        -- Prepare each player's specific position info for them
        for i, pos in ipairs(sortedPositions) do
            local playerSrc = pos.playerId
            local playerInfo = {
                position = i,
                playerName = pos.playerName,
                lapsCompleted = pos.lapsCompleted,
                totalLaps = activeRaces[raceId].totalLaps,
                playerId = playerSrc
            }
            scoreboardData.currentPlayer = playerInfo
            TriggerClientEvent('karting:updateScoreboard', playerSrc, scoreboardData)
        end
    end
end)

RegisterNetEvent('karting:endRaceServer', function(raceId)
    if activeRaces[raceId] then
        activeRaces[raceId].status = "finished"
        for _, pSrc in ipairs(activeRaces[raceId].players) do
            TriggerClientEvent('karting:finishRace', pSrc)
        end
        Wait(5000) -- Small delay to delete race record
        activeRaces[raceId] = nil
        TriggerEvent('karting:broadcastingUpdate')
    end
end)
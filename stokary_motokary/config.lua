Config = {}

Config.NpcHash = `s_m_m_gaffer_01` -- Hash for the NPC
Config.NpcLocation = vector4(-160.971, -2131.318, 16.692, 220.0) -- x, y, z, heading

Config.KartVehicle = "veto2"
Config.MaxLobbyPlayers = 12
Config.CountdownTime = 3 -- seconds

-- Starting grid positions for up to 12 players
Config.StartingPositions = {
    vector3(1601.27, 3501.99, 36.37), -- Position 1
    vector3(1601.81, 3500.52, 36.37), -- Position 2
    vector3(1603.24, 3499.04, 36.37), -- Position 3
    vector3(1605.51, 3497.80, 36.37), -- Position 4
    vector3(1608.20, 3497.02, 36.37), -- Position 5
    vector3(1610.97, 3496.88, 36.37), -- Position 6
    vector3(1613.56, 3497.43, 36.37), -- Position 7
    vector3(1615.76, 3498.63, 36.37), -- Position 8
    vector3(1617.38, 3500.35, 36.37), -- Position 9
    vector3(1618.31, 3502.39, 36.37), -- Position 10
    vector3(1618.41, 3504.57, 36.37), -- Position 11
    vector3(1617.65, 3506.66, 36.37), -- Position 12
}

-- Definitive checkpoints to complete a lap
Config.Checkpoints = {
    vector3(1588.46, 3514.85, 36.36),
    vector3(1570.62, 3507.03, 36.36),
    vector3(1553.15, 3502.50, 36.36),
    vector3(1541.65, 3490.41, 36.36),
    vector3(1552.01, 3474.79, 36.36),
    vector3(1571.21, 3468.99, 36.36),
    vector3(1591.95, 3468.86, 36.36),
    vector3(1612.37, 3474.15, 36.36),
    vector3(1623.63, 3486.29, 36.36),
}

Config.FinishLineCheckpoint = vector3(1601.27, 3501.99, 36.37) -- Usually the first or last point
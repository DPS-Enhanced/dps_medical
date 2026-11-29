-- dps_medical: calls to medics.
--
-- Two kinds. An automatic call when a player goes down, and a distress call the downed player
-- sends with a key. Both land on the medical dispatch board through dps_core, so this file never
-- names a dispatch script.
--
-- The client only ASKS. The server decides:
--   * the player really is downed or dead (read from the server's copy of their state)
--   * where they are (read from the server's copy of their ped, never from the client)
--   * that they are not asking too often
-- The one thing taken from the client is the street name, because only a client can look one up.
-- It is text for the medic to read and nothing else, and it is cut to a short length.

local config = require 'config.server'.alerts
local sharedConfig = require 'config.shared'

local LAST_STAND <const> = sharedConfig.deathState.LAST_STAND
local DEAD <const> = sharedConfig.deathState.DEAD

---@type table<integer, integer> source -> the downed state an automatic call was last sent for
local autoSentFor = {}
---@type table<integer, integer> source -> os.time() of their last distress call
local lastDistress = {}

---@param source integer
---@param text string
---@param kind 'inform' | 'success' | 'error'
local function tell(source, text, kind)
    TriggerClientEvent('ox_lib:notify', source, { id = 'dps_medical_alert', description = text, type = kind })
end

---@return integer medics on duty, 0 when it cannot be counted
local function medicsOnDuty()
    local ok, count = pcall(function()
        return exports.qbx_core:GetDutyCountType('ems')
    end)

    return ok and tonumber(count) or 0
end

---Puts a call on the medical board.
---@param source integer the downed player
---@param state integer their downed state, already checked
---@param distress boolean true for a call the player sent, false for the automatic one
---@param street string? a street name from the client, for the medic to read
---@return boolean sent
local function raise(source, state, distress, street)
    if GetResourceState('dps_core') ~= 'started' then return false end

    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end

    local coords = GetEntityCoords(ped)
    local dead = state == DEAD

    local ok, callId = pcall(function()
        return exports.dps_core:Dispatch({
            domain = 'ems',
            code = distress and '10-33' or '10-52',
            type = distress and 'Distress call' or dead and 'Person unresponsive' or 'Person down',
            -- A distress call or a body that has stopped moving is the most urgent.
            priority = (distress or dead) and 1 or 2,
            location = type(street) == 'string' and street:sub(1, 80) or nil,
            -- A plain table: a vector does not survive the trip to every dispatch board.
            coords = { x = coords.x, y = coords.y, z = coords.z },
            ttl = config.ttl,
        })
    end)

    return ok and callId ~= nil
end

---@param source integer
---@return integer? state LAST_STAND or DEAD, nil when the player is up
local function downedState(source)
    local state = Player(source).state[DEATH_STATE_STATE_BAG]
    if state == LAST_STAND or state == DEAD then return state end
end

-- A client says its player just went down, or just died.
RegisterNetEvent('dps_medical:server:downed', function(street)
    local src = source --[[@as integer]]
    if not config.auto then return end

    local state = downedState(src)
    -- One automatic call for going down and one for dying. Asking again changes nothing.
    if not state or autoSentFor[src] == state then return end

    autoSentFor[src] = state
    raise(src, state, false, street)
end)

-- A downed player pressed the distress key.
RegisterNetEvent('dps_medical:server:distress', function(street)
    local src = source --[[@as integer]]
    if not config.distress then return end

    local state = downedState(src)
    if not state then return end

    local now = os.time()
    local wait = config.distressCooldown - (now - (lastDistress[src] or 0))

    if wait > 0 then
        return tell(src, ('You already called for help. Try again in %d seconds.'):format(wait), 'error')
    end

    lastDistress[src] = now

    if not raise(src, state, true, street) then
        return tell(src, 'Your call could not be sent.', 'error')
    end

    local medics = medicsOnDuty()

    if medics > 0 then
        tell(src, ('Your call went out. Medics on duty: %d.'):format(medics), 'success')
    else
        tell(src, 'Your call went out, but no medics are on duty.', 'inform')
    end
end)

-- Back on their feet: the next time they go down is a new call.
AddStateBagChangeHandler(DEATH_STATE_STATE_BAG, nil, function(bagName, _, value)
    if value ~= sharedConfig.deathState.ALIVE then return end

    local playerId = GetPlayerFromStateBagName(bagName)
    if playerId and playerId ~= 0 then autoSentFor[playerId] = nil end
end)

AddEventHandler('playerDropped', function()
    autoSentFor[source] = nil
    lastDistress[source] = nil
end)

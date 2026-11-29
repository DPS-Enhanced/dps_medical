-- dps_medical: the server's clocks.
--
-- A player's own game runs the downed and dead screens, and reports "I am down", "I am dead".
-- That is how the Qbox original works. On its own it lets a changed game stand up whenever it
-- likes, stay downed for ever, or respawn the moment it dies.
--
-- This file is the server's side of it. The server keeps its own record of when each player
-- went down and when they died, and holds to three rules:
--
--   1. Nobody gets up unless the server said so. A game that reports "alive" with no revive or
--      respawn behind it is put straight back.
--   2. Nobody stays downed past the clock. When the time is up the server makes it a death.
--   3. Nobody respawns before the wait is over, and nobody stays dead past the limit.
--
-- What this does NOT cover: a changed game that never reports going down in the first place.
-- Stopping that means the server tracking damage itself, which is a later, larger job.
--
-- Loaded before server/main.lua, which calls the functions marked "used by main.lua".

local sharedConfig = require 'config.shared'
local config = require 'config.server'

local ALIVE <const> = sharedConfig.deathState.ALIVE
local LAST_STAND <const> = sharedConfig.deathState.LAST_STAND
local DEAD <const> = sharedConfig.deathState.DEAD
local TIMERS <const> = sharedConfig.timers

---Seconds of leeway before the server steps in, so an honest game that is a moment behind is
---left to finish on its own.
local GRACE <const> = 8

---@type table<integer, integer> source -> the last state the server accepted
local known = {}
---@type table<integer, integer> source -> os.time() they went down
local downedAt = {}
---@type table<integer, integer> source -> os.time() they died
local deadAt = {}
---@type table<integer, integer> source -> os.time() until which getting up is allowed
local mayRise = {}

---@param source integer
---@param state integer
local function setState(source, state)
    Player(source).state:set(DEATH_STATE_STATE_BAG, state, true)
end

---Used by main.lua. Lets one player get up in the next few seconds. Called by the server just
---before it revives or respawns them, and by nothing else.
---@param source integer a player, or -1 for everyone
function AuthoriseRise(source)
    local untilTime = os.time() + 20

    if source == -1 then
        for _, id in ipairs(GetPlayers()) do mayRise[tonumber(id) --[[@as integer]]] = untilTime end
        return
    end

    mayRise[source] = untilTime
end

---Used by main.lua. Starts a player's record afresh when their character loads.
---@param source integer
---@param state integer the state their character was saved in
function ResetClocks(source, state)
    local now = os.time()

    known[source] = state
    mayRise[source] = nil
    -- A character saved downed or dead starts its wait again. Logging out does not skip it.
    downedAt[source] = state == LAST_STAND and now or nil
    deadAt[source] = state == DEAD and now or nil
end

---Used by main.lua. How long a dead player still has to wait before they may respawn.
---@param source integer
---@return integer? seconds 0 when they may respawn now. nil when they are not dead.
function SecondsUntilRespawn(source)
    local died = deadAt[source]
    if not died or known[source] ~= DEAD then return nil end

    return math.max(0, TIMERS.respawnAllowed - (os.time() - died))
end

---Used by main.lua. The respawn point nearest to where a player is lying. The server picks it,
---from its own record of where the player is.
---@param source integer
---@return vector4? coords nil when there is no respawn point, or no such player
function NearestRespawnPoint(source)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return nil end

    local here = GetEntityCoords(ped)
    local nearest, nearestDistance

    for _, point in ipairs(config.respawn.points) do
        local distance = #(here - point.coords.xyz)
        if not nearestDistance or distance < nearestDistance then
            nearest, nearestDistance = point.coords, distance
        end
    end

    return nearest
end

-- Every change to a player's state passes through here.
AddStateBagChangeHandler(DEATH_STATE_STATE_BAG, nil, function(bagName, _, value)
    local source = GetPlayerFromStateBagName(bagName)
    if not source or source == 0 then return end

    local before = known[source] or ALIVE
    if value == before then return end

    local now = os.time()

    if value == ALIVE then
        if (mayRise[source] or 0) < now then
            -- Rule 1. The game says "alive" and the server never agreed. Put it back, on the next
            -- tick: a state bag must not be set again from inside its own change handler.
            lib.print.warn(('player %s reported alive with no revive or respawn. Put back.'):format(source))
            SetTimeout(0, function()
                if GetPlayerName(source) then setState(source, before) end
            end)
            return
        end

        mayRise[source], downedAt[source], deadAt[source] = nil, nil, nil
    elseif value == LAST_STAND then
        downedAt[source], deadAt[source] = now, nil
    elseif value == DEAD then
        downedAt[source], deadAt[source] = nil, now
    else
        -- Not a state this script knows. Put it back.
        SetTimeout(0, function()
            if GetPlayerName(source) then setState(source, before) end
        end)
        return
    end

    known[source] = value
end)

-- Rules 2 and 3: the server's own clock, checked every few seconds.
CreateThread(function()
    while true do
        Wait(5000)

        local now = os.time()

        for source, since in pairs(downedAt) do
            if known[source] == LAST_STAND and now - since >= TIMERS.lastStand + GRACE then
                -- Tell an honest game to run its own death, then make sure of it.
                TriggerClientEvent('dps_medical:client:forceDeath', source)
                setState(source, DEAD)
            end
        end

        for source, since in pairs(deadAt) do
            if known[source] == DEAD and now - since >= TIMERS.respawnForced + GRACE then
                TriggerEvent('dps_medical:server:forceRespawn', source)
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    known[source], downedAt[source], deadAt[source], mayRise[source] = nil, nil, nil, nil
end)

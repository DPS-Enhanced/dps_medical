-- dps_medical: what a downed or dead player can do, and what they are shown.
--
-- Three keys, each held for a moment so none of them happens by accident:
--
--   call      call EMS                      while downed or dead
--   give up   stop waiting and die          while downed
--   respawn   wake up at a hospital         while dead, once the wait is over
--
-- This file only asks. The server checks every one of them: that the player really is down,
-- how often they may call, and whether the respawn wait is over (see server/alerts.lua and
-- server/clocks.lua). Giving up only ever makes things worse for the player who does it, so it
-- needs no check.
--
-- It also tells the server when this player goes down or dies, so medics get a call by itself.

local config = require 'config.client'
local sharedConfig = require 'config.shared'

local ALIVE <const> = sharedConfig.deathState.ALIVE
local LAST_STAND <const> = sharedConfig.deathState.LAST_STAND
local DEAD <const> = sharedConfig.deathState.DEAD

local keys = config.downedKeys

---The street and area the player is in, for a medic to read. The server takes the real position
---from its own copy of the player, so this is words and nothing more.
---@return string
local function whereAmI()
    local coords = GetEntityCoords(cache.ped)
    local street = GetStreetNameFromHashKey((GetStreetNameAtCoord(coords.x, coords.y, coords.z)))
    local area = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))

    if area == 'NULL' or area == '' then return street end
    return ('%s, %s'):format(street, area)
end

-- ---------------------------------------------------------------------------------------------
-- The three actions
-- ---------------------------------------------------------------------------------------------

local function callEms()
    if DeathState == ALIVE then return end
    TriggerServerEvent('dps_medical:server:distress', whereAmI())
end

local function giveUp()
    if DeathState ~= LAST_STAND then return end

    exports.qbx_core:Notify(locale('dps.gave_up'), 'error')
    StopCrawl()
    EndLastStand()
    DeathTime = config.deathTime
    OnDeath()
end

local function respawn()
    if DeathState ~= DEAD then return end

    local wait = RespawnWait()
    if wait > 0 then
        return exports.qbx_core:Notify(locale('dps.respawn_wait', wait), 'error')
    end

    TryRespawn()
end

-- ---------------------------------------------------------------------------------------------
-- Keys that must be held
-- ---------------------------------------------------------------------------------------------

---@type string? the action whose key is being held right now, shown in the hint
local holding

---Binds a key that does something only after it has been held for a moment.
---@param name string
---@param description string
---@param key string? no key, or '', leaves the action unbound
---@param allowed fun(): boolean is this action open to the player right now
---@param action fun()
local function holdKey(name, description, key, allowed, action)
    if type(key) ~= 'string' or key == '' then return end

    local pressedAt

    lib.addKeybind({
        name = 'dps_medical_' .. name,
        description = description,
        defaultKey = key,
        onPressed = function()
            if not allowed() then return end

            local mine = GetGameTimer()
            pressedAt = mine
            holding = name

            CreateThread(function()
                Wait(keys.holdMs)
                -- Still the same press, and still allowed: do it.
                if pressedAt ~= mine then return end
                pressedAt = nil
                if holding == name then holding = nil end
                if allowed() then action() end
            end)
        end,
        onReleased = function()
            pressedAt = nil
            if holding == name then holding = nil end
        end,
    })
end

holdKey('call', 'Medical: call EMS while downed (hold)', keys.call,
    function() return DeathState ~= ALIVE end, callEms)

holdKey('giveup', 'Medical: give up while downed (hold)', keys.giveUp,
    function() return DeathState == LAST_STAND end, giveUp)

holdKey('respawn', 'Medical: respawn once the wait is over (hold)', keys.respawn,
    function() return DeathState == DEAD end, respawn)

-- ---------------------------------------------------------------------------------------------
-- What the player is shown
-- ---------------------------------------------------------------------------------------------

---@param seconds number
---@return integer minutes, integer seconds
local function clock(seconds)
    seconds = math.max(0, math.ceil(seconds))
    return seconds // 60, seconds % 60
end

---@param key string?
---@return boolean
local function bound(key)
    return type(key) == 'string' and key ~= ''
end

local hintShown = false

---Shows a downed or dead player their state, the time they have, and their keys. It goes away
---once they are back up.
local function showHint()
    if not keys.hint or hintShown then return end
    hintShown = true

    CreateThread(function()
        local shown

        while DeathState ~= ALIVE do
            local lines = {}

            if DeathState == LAST_STAND then
                lines[#lines + 1] = locale('dps.hint_down', clock(LaststandTime))
                if bound(keys.call) then lines[#lines + 1] = locale('dps.hint_call', keys.call) end
                if bound(keys.giveUp) then lines[#lines + 1] = locale('dps.hint_giveup', keys.giveUp) end
                lines[#lines + 1] = locale('dps.hint_crawl')
            else
                local wait = RespawnWait()

                lines[#lines + 1] = locale('dps.hint_dead')
                if bound(keys.call) then lines[#lines + 1] = locale('dps.hint_call', keys.call) end

                if wait > 0 then
                    lines[#lines + 1] = locale('dps.hint_respawn_wait', clock(wait))
                elseif bound(keys.respawn) then
                    lines[#lines + 1] = locale('dps.hint_respawn', keys.respawn)
                end
            end

            if holding then lines[#lines + 1] = locale('dps.hint_holding') end

            local text = table.concat(lines, '  \n')

            -- Only redraw when the words change: once a second while a clock counts down.
            if text ~= shown then
                shown = text
                lib.showTextUI(text, { position = 'left-center' })
            end

            Wait(250)
        end

        lib.hideTextUI()
        hintShown = false
    end)
end

AddEventHandler('qbx_medical:client:onPlayerLaststand', function()
    TriggerServerEvent('dps_medical:server:downed', whereAmI())
    showHint()
end)

AddEventHandler('qbx_medical:client:onPlayerDied', function()
    TriggerServerEvent('dps_medical:server:downed', whereAmI())
    showHint()
end)

-- dps_medical: calling for help while downed.
--
-- Tells the server when this player goes down or dies, so medics get a call by itself, and shows
-- the downed player which keys they have. The server checks everything (see server/alerts.lua).
-- This file only asks.
--
-- A key to send a distress call is here too, and is OFF unless config.distress.key is set. The
-- plan is for a downed player to call for help by reaching for their phone or shouting, not by
-- pressing a key.

local config = require 'config.client'
local sharedConfig = require 'config.shared'

local ALIVE <const> = sharedConfig.deathState.ALIVE
local LAST_STAND <const> = sharedConfig.deathState.LAST_STAND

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

---The distress key, or nil when there is none. An empty or missing setting means no key.
---@type string?
local distressKey = type(config.distress.key) == 'string' and config.distress.key ~= '' and config.distress.key or nil

local hintShown = false

---Shows the keys a downed player has, and takes the hint away once they are back up.
local function showHint()
    if not config.distress.hint or hintShown then return end
    hintShown = true

    CreateThread(function()
        local shown

        while DeathState ~= ALIVE do
            local lines = {}

            if distressKey then
                lines[#lines + 1] = locale('dps.hint_call', distressKey)
            end

            if DeathState == LAST_STAND then
                lines[#lines + 1] = locale('dps.hint_crawl')
                lines[#lines + 1] = locale('dps.hint_turn')
            else
                -- The server holds the wait. This shows the player how long is left.
                local wait = RespawnWait()

                if wait > 0 then
                    lines[#lines + 1] = locale('dps.hint_respawn_wait', math.floor(wait / 60), wait % 60)
                else
                    lines[#lines + 1] = locale('dps.hint_respawn')
                end
            end

            local text = table.concat(lines, '  \n')

            -- Only redraw when the words change: once a second while the wait counts down.
            if text ~= shown then
                shown = text
                lib.showTextUI(text, { position = 'left-center' })
            end

            Wait(500)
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

if distressKey then
    lib.addKeybind({
        name = 'dps_medical_distress',
        description = 'Medical: call for help while downed',
        defaultKey = distressKey,
        onPressed = function()
            if DeathState == ALIVE then return end
            TriggerServerEvent('dps_medical:server:distress', whereAmI())
        end,
    })
end

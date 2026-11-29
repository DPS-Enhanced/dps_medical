-- dps_medical: calling for help while downed.
--
-- Tells the server when this player goes down or dies, so medics get a call by itself, and gives
-- the player one key to send a distress call. The server checks everything (see
-- server/alerts.lua). This file only asks, and shows the downed player which keys they have.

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

local hintShown = false

---Shows the keys a downed player has, and takes the hint away once they are back up.
local function showHint()
    if not config.distress.hint or hintShown then return end
    hintShown = true

    CreateThread(function()
        local shownFor

        while DeathState ~= ALIVE do
            if shownFor ~= DeathState then
                shownFor = DeathState

                local key = config.distress.key
                local text = DeathState == LAST_STAND
                    and ('[%s] Call for help  \n[W A S D] Crawl'):format(key)
                    or ('[%s] Call for help  \n[E] Hold to respawn'):format(key)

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

lib.addKeybind({
    name = 'dps_medical_distress',
    description = 'Medical: call for help while downed',
    defaultKey = config.distress.key,
    onPressed = function()
        if DeathState == ALIVE then return end
        TriggerServerEvent('dps_medical:server:distress', whereAmI())
    end,
})

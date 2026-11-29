-- dps_medical: crawling while downed.
--
-- A player in last stand can drag themselves along the ground with the movement keys. It is slow,
-- and every pull costs a little of the time they have left before they bleed out, so staying
-- still and waiting for a medic is a real choice.
--
-- No crawling when cuffed, carried or escorted, in a vehicle, in water, or once fully dead.
--
-- The movement is the base game's own crawl animation, played one pull at a time. The animation
-- carries the ped forward itself. The technique and the length of each pull are the ones
-- rpemotes-reborn uses for its crawl (GPL-3.0, https://github.com/alberttheprince/rpemotes-reborn).

local config = require 'config.client'
local sharedConfig = require 'config.shared'

local CRAWL_DICT <const> = 'move_crawl'

---One pull forward or back: the clip, and how long it runs in milliseconds.
local PULL <const> = {
    forward = { clip = 'onfront_fwd', time = 820 },
    back = { clip = 'onfront_bwd', time = 780 },
}

-- Movement keys. Every control is disabled while downed, so these are read as disabled controls.
local KEY_FORWARD <const>, KEY_BACK <const>, KEY_LEFT <const>, KEY_RIGHT <const> = 32, 33, 34, 35

local pulling = false   -- a pull is playing right now
local hasCrawled = false -- has crawled during this last stand, so rests face down from now on

---The pose a downed player rests in between pulls. Before the first pull this is nil and the
---normal last stand pose is used. After it, the player stays face down: flipping onto their back
---between every pull would look wrong.
---@return string? dict, string? clip
function GetCrawlRestPose()
    if not hasCrawled then return end
    return 'move_injured_ground', 'front_loop'
end

---Called when a last stand begins, so each one starts on the player's back again.
function ResetCrawl()
    pulling = false
    hasCrawled = false
end

---@return boolean
local function canCrawl()
    if not config.crawl.enabled then return false end
    if DeathState ~= sharedConfig.deathState.LAST_STAND then return false end
    if cache.vehicle then return false end
    if IsLastStandEscorted() then return false end

    local metadata = QBX.PlayerData and QBX.PlayerData.metadata
    if metadata and metadata.ishandcuffed then return false end

    local ped = cache.ped
    -- Being carried or dragged attaches the ped to the carrier.
    if IsEntityAttached(ped) then return false end
    if IsPedRagdoll(ped) or IsPedFalling(ped) or IsEntityInWater(ped) then return false end

    return true
end

---@param direction 'forward' | 'back'
local function pull(direction)
    local step = PULL[direction]
    local ped = cache.ped

    pulling = true
    hasCrawled = true
    -- No inventory while dragging yourself along.
    LocalPlayer.state.invBusy = true

    -- Flag 2 holds the last frame, so there is no snap back to standing between pulls.
    TaskPlayAnim(ped, CRAWL_DICT, step.clip, 8.0, -8.0, -1, 2, 0.0, false, false, false)

    -- Each pull costs some of the time left before bleeding out.
    LaststandTime = math.max(1, LaststandTime - config.crawl.bleedSecondsPerPull)

    SetTimeout(step.time, function()
        pulling = false
        if DeathState == sharedConfig.deathState.LAST_STAND then
            LocalPlayer.state.invBusy = false
        end
    end)
end

---Runs every frame of a last stand. Reads the movement keys and plays a pull when one is asked for.
---@return boolean busy true while a pull is playing, so the caller leaves the animation alone
function CrawlTick()
    if pulling then
        -- Turning is allowed mid-pull, so a player can steer.
        local ped = cache.ped
        if IsDisabledControlPressed(0, KEY_LEFT) then
            SetEntityHeading(ped, GetEntityHeading(ped) + config.crawl.turnSpeed)
        elseif IsDisabledControlPressed(0, KEY_RIGHT) then
            SetEntityHeading(ped, GetEntityHeading(ped) - config.crawl.turnSpeed)
        end
        return true
    end

    local forward = IsDisabledControlPressed(0, KEY_FORWARD)
    local back = not forward and IsDisabledControlPressed(0, KEY_BACK)

    if not (forward or back) or not canCrawl() then return false end

    if not HasAnimDictLoaded(CRAWL_DICT) then
        -- Ask for it and try again next frame. Never wait here: this runs every frame.
        RequestAnimDict(CRAWL_DICT)
        return false
    end

    pull(forward and 'forward' or 'back')
    return true
end

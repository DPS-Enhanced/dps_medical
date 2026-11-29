-- dps_medical: crawling while downed.
--
-- A player in last stand can drag themselves along the ground. HOLD the forward key to crawl,
-- let go to stop. It is slow, and crawling uses up the time they have left before they bleed
-- out faster than lying still does, so waiting for a medic is a real choice.
--
-- No crawling when cuffed, carried or escorted, in a vehicle, in water, or once fully dead.
--
-- The movement is the base game's own injured crawl (the one wounded peds use). That animation
-- carries the ped forward by itself for as long as it plays, so it must never be left running:
-- while the key is up it is frozen at speed 0, which holds the player face down and still.

local config = require 'config.client'
local sharedConfig = require 'config.shared'

local DICT <const> = 'move_injured_ground'
local CLIP <const> = 'front_loop'

-- Every control is disabled while downed, so the keys are read as disabled controls.
local KEY_FORWARD <const>, KEY_LEFT <const>, KEY_RIGHT <const> = 32, 34, 35

local active = false -- the crawl animation is on the ped (moving, or frozen in place)
local moving = false -- the player is holding the key right now

---@return boolean moving true while the player is dragging themselves along
function IsCrawling()
    return moving
end

---Takes the crawl animation off the ped. Safe to call at any time.
function StopCrawl()
    if not active then return end

    active, moving = false, false
    StopAnimTask(cache.ped, DICT, CLIP, 2.0)

    if DeathState == sharedConfig.deathState.LAST_STAND then
        LocalPlayer.state.invBusy = false
    end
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

---Runs every frame of a last stand.
---@return boolean busy true while the crawl animation owns the ped, so the caller leaves the
---normal downed pose alone
function CrawlTick()
    if not canCrawl() then
        StopCrawl()
        return false
    end

    local pressed = IsDisabledControlPressed(0, KEY_FORWARD)

    -- Has not crawled yet and is not asking to: stay in the normal downed pose.
    if not active and not pressed then return false end

    if not HasAnimDictLoaded(DICT) then
        -- Ask for it and try again next frame. Never wait here: this runs every frame.
        RequestAnimDict(DICT)
        return false
    end

    local ped = cache.ped

    if not IsEntityPlayingAnim(ped, DICT, CLIP, 3) then
        TaskPlayAnim(ped, DICT, CLIP, 4.0, -4.0, -1, 1, 0.0, false, false, false)
    end

    active = true

    -- Speed 1 while the key is held, 0 the moment it is let go. At 0 the animation is frozen:
    -- the player lies face down where they stopped and does not move.
    SetEntityAnimSpeed(ped, DICT, CLIP, pressed and 1.0 or 0.0)

    if pressed ~= moving then
        moving = pressed
        -- No inventory while dragging yourself along.
        LocalPlayer.state.invBusy = pressed
    end

    if pressed then
        local frame = GetFrameTime()

        if IsDisabledControlPressed(0, KEY_LEFT) then
            SetEntityHeading(ped, GetEntityHeading(ped) + config.crawl.turnSpeed * frame)
        elseif IsDisabledControlPressed(0, KEY_RIGHT) then
            SetEntityHeading(ped, GetEntityHeading(ped) - config.crawl.turnSpeed * frame)
        end

        -- Crawling costs some of the time left before bleeding out.
        LaststandTime = math.max(1, LaststandTime - config.crawl.bleedPerSecond * frame)
    end

    return true
end

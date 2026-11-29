return {
    -- Calls to medics when a player goes down. They go to the medical dispatch board through
    -- dps_core. With no dps_core, or no dispatch board behind it, nothing is sent.
    alerts = {
        -- Send a call by itself when a player goes down, and again if they then die.
        auto = true,

        -- Let a downed player send a distress call with a key. OFF by default. The key itself is
        -- set in config/client.lua, and both have to be on.
        distress = false,
        -- Seconds a player must wait between distress calls.
        distressCooldown = 45,

        -- Seconds a call stays on the board if nobody clears it.
        ttl = 600,
    },
}

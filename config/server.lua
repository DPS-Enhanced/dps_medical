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

        -- The least time, in seconds, between two automatic calls for the same player.
        minGap = 30,
    },

    -- Where a dead player wakes up when they respawn: the nearest of these.
    -- This is a plain list so that it can be moved or replaced later, when hospitals are
    -- placed in game. Each is outside the building, so no interior has to be loaded.
    respawn = {
        points = {
            { label = 'Pillbox Hill Medical Center', coords = vec4(298.6, -584.4, 43.3, 75.0) },
            { label = 'Sandy Shores Medical Center', coords = vec4(1839.5, 3672.9, 34.3, 210.0) },
            { label = 'Paleto Bay Care Center', coords = vec4(-247.8, 6331.2, 32.4, 225.0) },
        },
    },
}

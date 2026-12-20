# dps_medical

What happens to a player's body: health, wounds, bleeding, going down and dying. For Qbox servers
on FiveM for GTAV Enhanced.

It is free and open. No paid script is needed to run it.

**Status:** running on the DPS Enhanced test server. Tested in game: injuries showing on the
player's own screen, and crawling while downed. Not yet tried in game: calls to medics.

## What it is for

Most medical scripts stop at a death screen and a revive command. This one is being built so that
getting hurt is something a player lives through, and so that the people who treat them have a
real job to do.

The aim, in one line: **the field stabilises, the hospital heals.**

It is one script. Field medics, fire medics, hospital staff and police all use it, and each is
given only the abilities their job should have. It is being built in stages, in the open. What
works today is listed first. What is planned is listed after it, and nothing planned is claimed
as done.

## What it does today

### Injuries on 15 body parts

A hit lands on a body part, and that part is hurt. Each has four levels, from sore to severe.

| Area | Body parts |
|---|---|
| Head | Head, neck |
| Body | Upper body, lower body, spine |
| Arms | Arm, hand and fingers, left and right |
| Legs | Leg and foot, left and right |

Injuries change how the character behaves:

- **Any injury** slows the player a little. The worse it is, the slower.
- **A hurt leg, foot, lower body or spine** makes the player limp. With a hurt leg or foot they
  can also stumble and fall when they walk or run.
- **A hurt arm or hand** can stop them firing or aiming a weapon for a moment.
- **A bad head injury** can make them black out for a moment.
- Small injuries heal with basic care. Serious ones stay.

Which weapons always cause an injury, and which are light or heavy, is set by weapon class in
`config/client.lua`.

### Bleeding

Four levels of bleeding. A bleed takes health over time and gets worse if it is left. A heavy
bleed gets worse faster if the player keeps walking or running. Any bleed makes the screen fade
now and then, and can make the player black out.

### Three states

| State | What it means |
|---|---|
| Alive | Up and moving, hurt or not |
| Downed | On the ground and bleeding out. Can be saved. |
| Dead | Gone. Respawns at a hospital. |

### The server keeps the clocks

A player's own game draws the downed and dead screens. The server keeps the time.

| Clock | Time | Rule |
|---|---|---|
| Downed | 6 minutes | When it runs out, the player dies. A game cannot stretch it. |
| Respawn allowed | 3 minutes after dying | Before that, a respawn is refused. The player is shown the time left. |
| Respawn forced | 10 minutes after dying | The server respawns the player itself. |

- **Nobody gets up unless the server said so.** A game that reports "alive" with no revive or
  respawn behind it is put straight back to downed or dead.
- A character saved downed or dead starts its wait again when it loads. Logging out does not
  skip the wait.
- A respawned player wakes at the nearest of three points, outside the Pillbox, Sandy Shores and
  Paleto Bay medical buildings. The list is in `config/server.lua`.

All three times are set in one place, `config/shared.lua`.

### Crawling while downed

A downed player can drag themselves along the ground.

- **Hold W** to crawl. **Let go** to stop.
- **A and D** turn while crawling.
- It is slow. Crawling uses up the time left a little over one and a half times as fast as lying
  still, so waiting for a medic is a real choice.
- No crawling when cuffed, carried, in a vehicle, in water, or dead.
- No inventory while crawling.

The movement is the base game's own injured crawl, so other players see it with no extra sync.

### Calls to medics

- When a player goes down, a call goes to the medical dispatch board by itself.
- If they then die, a second call goes out at top priority.
- The call carries the street and a position for a waypoint. The position is the server's own.
  The street name comes from the player's game, so it is cut down to plain letters and digits
  before it reaches a screen.
- A player who keeps going down and getting up cannot fill the board: there is a wait of 30
  seconds between automatic calls for one player.
- A downed or dead player can also call EMS themselves by holding a key, once every 45
  seconds. They are told how many medics are on duty.

Calls go through [dps_core](https://github.com/DPS-Enhanced/dps_core), so they land on whatever
dispatch board the server runs. This script never names a dispatch script.

### Injuries on the player's own screen

Other scripts can read what is wrong with a player. On DPS, the
[inventory](https://github.com/DPS-Enhanced/dps_inventory) draws it: hurt areas change colour on
the body figure, and each hurt part is listed by name.

They ask [dps_core](https://github.com/DPS-Enhanced/dps_core) `GetInjuries`, not this resource.

### For staff

| Command | What it does |
|---|---|
| `/revive [id]` | Bring a player back and heal them. No id means yourself. |
| `/aheal [id]` | Heal a player's wounds and bleeding |
| `/kill [id]` | Kill a player |

It also works with the heal button in the txAdmin menu.

## Keys

The keys most players already know from other servers. The three actions have to be **held** for
a second and a half, so none of them happens by accident.

| Key | When | What it does |
|---|---|---|
| **E** (hold) | Downed or dead | Call EMS |
| **G** (hold) | Downed | Give up: stop waiting and die |
| **R** (hold) | Dead, once the wait is over | Respawn at the nearest hospital |
| W (hold) | Downed | Crawl |
| A, D | Crawling | Turn |

A player can change E, G and R in Settings, Key Bindings, FiveM. A server can change the
defaults, or leave one out, in `config/client.lua` under `downedKeys`.

### What the player is shown

A box at the left of the screen, for as long as they are down:

- **Downed:** "YOU ARE DOWN", the time left before they bleed out, and their keys.
- **Dead:** "YOU ARE DEAD", their keys, and the time left before they may respawn. When the wait
  is over it changes to the respawn key.

This is the plain version. A full downed screen, with no box, is planned.

## Settings

| File | What is in it |
|---|---|
| `config/shared.lua` | **The clocks.** Also the body parts, the injury levels and the bleeding levels. |
| `config/client.lua` | Bleeding speed and damage, how injuries are caused and by which weapons, crawling, the keys for a downed player |
| `config/server.lua` | Calls to medics, and the respawn points |

The settings most often changed:

```lua
-- config/shared.lua
timers = {
    lastStand = 360,             -- seconds a player is downed before they die
    respawnAllowed = 180,        -- seconds dead before they may respawn
    respawnForced = 600,         -- seconds dead before the server respawns them
},
```

```lua
-- config/client.lua
crawl = {
    enabled = true,
    bleedPerSecond = 0.6,        -- extra time used up for each second of crawling. 0 makes it free.
    turnSpeed = 60.0,            -- degrees a second
},

downedKeys = {
    call = 'E',                  -- call EMS
    giveUp = 'G',                -- give up while downed
    respawn = 'R',               -- respawn once the wait is over
    holdMs = 1500,               -- how long a key must be held
    hint = true,                 -- show the player their state, time and keys
},
```

```lua
-- config/server.lua
alerts = {
    auto = true,                 -- a call when a player goes down, and again if they die
    distress = true,             -- let a downed or dead player call EMS with a key
    distressCooldown = 45,       -- seconds between their calls
    ttl = 600,                   -- seconds a call stays on the board
    minGap = 30,                 -- least seconds between automatic calls for one player
},
```

## What is planned

In the order it will be built. Each stage is agreed with the server owner before it starts. The
full plan, with the reasons, is in
[docs/medical-plan.md](https://github.com/DPS-Enhanced/dps-enhanced/blob/main/docs/medical-plan.md).

| Stage | What it adds |
|---|---|
| The downed flow | **Knocked out** as its own state: a punch puts you out cold, a bullet puts you down. No death screen: the edges of the screen close in, the colour drains, and a heartbeat that slows is the timer. Calling for help by reaching for your phone or shouting. |
| The ambulance job | Medics can stabilise a patient in the field. Hospital staff admit, treat and bill. Duty, vehicles, beds and check in. Built from the Qbox ambulance job, folded into this script. |
| Who can do what | Every action is a named ability given to a job or a rank. Field medics and fire medics stabilise and transport. Police can stabilise. Only hospital staff heal. |
| Stretcher and triage | Carry a patient to the ambulance and the hospital. Tag patients by colour at a scene with several down. |
| Medical bag | Set it down as a prop and share it with other medics |
| Treatment | Inspect a patient, and treat each kind of injury with the right item |
| Illness | Catching, carrying and spreading an illness, and tests that give a medic a finding to read and not the answer |

## Install

1. Put this folder in your server's `resources`, for example `resources/[dps]/dps_medical`.
2. Do not run `qbx_medical` as well. This resource answers to its name, so other scripts that
   call `exports.qbx_medical` need no change.
3. `ensure dps_medical` after `qbx_core`.

Needs [ox_lib](https://github.com/overextended/ox_lib) and
[qbx_core](https://github.com/Qbox-project/qbx_core).

For calls to medics, also run [dps_core](https://github.com/DPS-Enhanced/dps_core) with a dispatch
board behind it. Without it, everything else works and no call is sent.

There are no game files to convert, no web screen to build, and no database tables.

## For other scripts

**To read a player's injuries, use dps_core.** That is the supported way:

```lua
local injuries = exports.dps_core:GetInjuries(source)
-- { state = 'alive', bleed = 2, parts = { LLEG = 3 }, count = 1 }
```

This resource also keeps every export that `qbx_medical` has, under the name `qbx_medical`, so a
script written for it works unchanged.

| Side | Exports |
|---|---|
| Server | `Revive`, `Heal`, `HealPartially`, `GetPlayerStatus`, `ResetHungerAndThirst` |
| Client | `IsDead`, `IsLaststand`, `GetDeathTime`, `GetLaststandTime`, `IncrementDeathTime`, `IncrementLaststandTime`, `GetRespawnHoldTimeDeprecated`, `KillPlayer`, `StartLastStand`, `AllowRespawn`, `DisableRespawn`, `MakePedLimp`, `RemoveBleed`, `EnableBleeding`, `DisableBleeding`, `EnableDamageEffects`, `DisableDamageEffects`, `MakePlayerBlackout`, `MakePlayerFadeOut`, `SendBleedAlert`, `PlayDeadAnimation` |

Events it fires when a player goes down, dies or is revived keep their `qbx_medical:` names.

## With the DPS HUD

While a player is down or dead, [dps_hud](https://github.com/DPS-Enhanced/dps_hud) steps back.
Its dials, readouts and job tracker are hidden so these prompts have the screen. They are hidden,
not cleared: a job is not over because you were shot. When the player gets up it all comes back.

The key hints a downed player sees are drawn by `ox_lib` in the DPS look.

## Known limits

- **A medic cannot yet treat another player.** Only the staff commands revive and heal. That
  comes with the ambulance job.
- **A player's own game still reports going down.** The server now holds the clocks and decides
  who may get up and when. But taking damage, which limb is hurt, and the moment a player first
  goes down are still reported by their game, as in the Qbox original. A changed game that never
  reports going down is not caught. Closing that means the server tracking damage itself.
- **Respawning is free** and keeps the player's items. Hospital bills come with the ambulance job.
- **There is no full downed screen yet.** A player sees only the box with their state, the time
  left and their keys. The downed flow stage replaces that.

## The other DPS Enhanced resources

Each one is its own repository in the [DPS-Enhanced](https://github.com/DPS-Enhanced)
organisation.

| Resource | What it does |
|---|---|
| [dps_core](https://github.com/DPS-Enhanced/dps_core) | One set of calls for dispatch, vehicle keys, items, fuel and injuries, so a resource never names the script underneath |
| [dps_inventory](https://github.com/DPS-Enhanced/dps_inventory) | The inventory, with a status panel that shows your own health and injuries |
| [dps_police](https://github.com/DPS-Enhanced/dps_police) | Police for every law enforcement job: duty, cuffs, evidence, fines, impound, jail |
| [dps_comms](https://github.com/DPS-Enhanced/dps_comms) | Voice chat on the Enhanced voice system: talking distance, radio, phone calls |
| [dps_jobs](https://github.com/DPS-Enhanced/dps_jobs) | The DPS job list: police, medical, fire and justice, with ranks and pay |
| [dps_welcome](https://github.com/DPS-Enhanced/dps_welcome) | Loading screen with video or pictures, and a spawn screen |
| [dps_lib](https://github.com/DPS-Enhanced/dps_lib) | The DPS look and a few helpers the other resources share |

## Credit

This is a port of [qbx_medical](https://github.com/Qbox-project/qbx_medical) by the Qbox Project,
taken from its `main` branch at commit `b5649d2` (2026-09-30). Their code is the base of this
resource: the injuries, the bleeding, and the downed and dead states are theirs.

Added by DPS: crawling while downed, calls to medics through `dps_core`, and everything under
"What is planned".

## Licence

GPL-3.0-or-later, the same as qbx_medical. You may use, change and share it. If you share a
changed version, it must stay under the same licence, keep these credits, and come with its
source. See [LICENSE](./LICENSE).

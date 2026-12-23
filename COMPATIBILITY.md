# Compatibility

SpotterEngineer is not a standalone app: it works only on top of [AdvancedIA](https://github.com/VincentChevalier44/AdvancedIA), whose race state it reads through a data bridge between Lua apps (`ac.connect`). This page says which versions go together.

## SpotterEngineer and AdvancedIA

| SpotterEngineer | AdvancedIA required | Bridge version |
|---|---|---|
| Beta 2.3.3 | Beta 2.0.2 or later (Beta 2.1.0 recommended; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1; the strategy of a watched AI needs Beta 2.1.0) | v2 |
| Beta 2.3.2 | Beta 2.0.2 or later (Beta 2.1.0 recommended; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1; the strategy of a watched AI needs Beta 2.1.0) | v2 |
| Beta 2.3.1 | Beta 2.0.2 or later (Beta 2.0.8.1 recommended; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.3.0 | Beta 2.0.2 or later (Beta 2.0.8.1 recommended; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.2.4 | Beta 2.0.2 or later (Beta 2.0.8.1 recommended; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.2.3 | Beta 2.0.2 or later (tested with Beta 2.0.7.1; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.2.2 | Beta 2.0.2 or later (tested with Beta 2.0.7.1; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.2.1 | Beta 2.0.2 or later (tested with Beta 2.0.7.1; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.2.0 | Beta 2.0.2 or later (tested with Beta 2.0.7.1; the F1 compound rule key needs Beta 2.0.3; finish places without the Safety Car need Beta 2.0.7.1) | v2 |
| Beta 2.1.1 | Beta 2.0.2 or later (recognises the new `SpotterEngineer` folder) | v2 |
| Beta 2.0.0 | Beta 2.0.0 or later | v2 |
| 1.3.8 | Beta 1.46 or later (flying lap call: Beta 1.51; formation lap and rolling start: Beta 1.60; two-stage blue flag and tyre crossover: Beta 1.61) | v1 |
| 1.3.7 | Beta 1.46 or later (flying lap call: Beta 1.51; formation lap and rolling start: Beta 1.60; two-stage blue flag and tyre crossover: Beta 1.61) | v1 |
| 1.3.6 | Beta 1.46 or later (flying lap call: Beta 1.51; formation lap and rolling start: Beta 1.60; two-stage blue flag and tyre crossover: Beta 1.61) | v1 |
| 1.3.5 | Beta 1.46 or later (flying lap call: Beta 1.51; formation lap and rolling start: Beta 1.60; two-stage blue flag and tyre crossover: Beta 1.61) | v1 |
| 1.3.4 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51; formation lap and rolling start need Beta 1.60) | v1 |
| 1.3.3 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |
| 1.3.2 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |
| 1.3.1 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |
| 1.3.0 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |
| 1.2.0 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |
| 1.1.1 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |
| 1.1.0 | Beta 1.46 or later (the "car on a flying lap behind" call needs Beta 1.51) | v1 |

The required AdvancedIA version is also written in SpotterEngineer's `manifest.ini` (`REQUIRES_ADVANCEDIA=Beta 1.46` for 1.1.0 to 1.3.8, `Beta 2.0.0` for Beta 2.0.0, `Beta 2.0.2` from SpotterEngineer Beta 2.1.1).

**Calls that depend on the AdvancedIA version** (bridge v1 throughout; older versions simply never send them):

| AdvancedIA | What it adds for SpotterEngineer |
|---|---|
| Beta 1.46 | The bridge itself (AC Advanced AI, its former name; release v1.46 of 4 November 2026). |
| Beta 1.49 | New name and folder `apps/lua/AdvancedIA/`; F1 compound rules with pit notices (*change compound*, *stop validated*, *stop not counted*, *same compound in your pit strategy*). |
| Beta 1.50 | Restart notices (*restart position*, *take your place back*), Safety Car queue notices, and the notice that the pit strategy was fixed. |
| Beta 1.51 | *"Car on a flying lap behind, let it through."* in practice and qualifying (`fastCar`). |
| Beta 1.59 | Real values for spin, wrong way and off track on every car (they were always off before); AdvancedIA reads SpotterEngineer's pit plan. SpotterEngineer 1.3.3 or later recommended (no "wrong way" call while reversing). |
| Beta 1.61 | Blue flag in two stages and faster class (setting *Nuanced lapped cars and classes*, key `AdvancedIA.traffic`), tyre crossover announced ahead of time (setting *Live weather*, key `AdvancedIA.weather`). Used by SpotterEngineer 1.3.5 or later; both settings are off by default. |
| Beta 2.0.3 | Key `AdvancedIA.tyres` (contract v1: `v=1;rule=0\|1;used=<short>,<short>\|-;stamp=<s>`): whether the F1 two-dry-compounds rule applies to the player, and the dry compounds already run. Used by SpotterEngineer from Beta 2.2.0 (compound strategy); with an older AdvancedIA, SpotterEngineer falls back on AdvancedIA's compound notices and on the compounds it saw you drive. Not a bridge change: bridge v2 is unchanged. |
| Beta 2.0.7.1 | Grid, finish and corrected places (`gridPosition`, `finalPosition`, `correctedPosition`) without the Safety Car when AC ranks it ahead of the player; the POS banner too. SpotterEngineer Beta 2.2.0 renumbers its live places the same way and reads these published places as they are. Not a bridge change. |
| Beta 1.60 | Formation lap and rolling start (option *Race start*), contact penalties, wrong way judged on the car's heading; AdvancedIA shows SpotterEngineer's undercut / overcut verdict. **SpotterEngineer 1.3.4 or later is needed for the formation lap and the rolling start.** |

**Folder.** SpotterEngineer looks for `apps/lua/AdvancedIA/manifest.ini` first, then the old `apps/lua/ACAdvancedIA/manifest.ini` for installations not yet migrated. Only the manifest counts: an empty old folder is ignored. AdvancedIA, for its part, only opens the bridge when `apps/lua/SpotterEngineer/manifest.ini` exists, so the SpotterEngineer folder name must be exactly `SpotterEngineer`.

## Bridge changes always ship in both apps together

- The format is described in `src/bridge_layout.lua`, **identical character for character** in both apps (checked by `python tests/run.py`).
- The `hello` structure (key `ACAdvancedIA.Bridge.Hello`) never changes shape: it says that AdvancedIA runs and which bridge version it publishes, even to a reader that does not know that version.
- A new format changes both the `data` key (`ACAdvancedIA.Bridge.Data.v2` since Beta 2.0.0) and `version`. SpotterEngineer then shows **Different bridge version** instead of reading wrong data, and stays silent until both apps are updated.
- The keys kept their `ACAdvancedIA` prefix when AdvancedIA was renamed (Beta 1.49), on purpose: the protocol is frozen.
- **The in-app updater enforces it.** Before installing a new SpotterEngineer, and before rolling back, it compares the package's bridge version with the installed AdvancedIA's. It refuses when AdvancedIA is older (*Update AdvancedIA first*), when AdvancedIA publishes a newer bridge than the package knows, and when AdvancedIA is not installed. See [README.md](README.md#compatibility-guard).

## What the bridge carries

SpotterEngineer only reads the bridge (`src/link.lua`); it never writes into AdvancedIA. The `data` structure (layout in `src/bridge_layout.lua`) publishes these groups of fields, from which SpotterEngineer takes what its calls need:

- **AdvancedIA's state**: enabled, ready, panic, online, replay, paused, the reason for a suspension, profile, language, session, clock, player, number of cars.
- **The player's flag and the driver's panel** (what the driver sees): the flag imposed on AC, lights, panel kind, titles and texts, blue flag gap, infractions.
- **Race control**: neutralisation (SC, VSC, FCY) and its phases, VSC ending, Safety Car, red flag, restarts, standing start (lights, grid slot, jump start), pit lane closed, slippery track, yellow zones and their distance, DRS state, pit window reminders, slow car, black and orange flag.
- **The last announcement** (`messageId`, `messageKind`, `messageValue`, `messageExtra`, `messageTitle`, `messageText`).
- **The delta to keep**: on, value, kind, infractions.
- **The player's penalties**: reason, kind, seconds, disqualification, place to give back, pending red-flag, stop and jump-start penalties.
- **DRS and headlight flash**: DRS beep, player DRS, flash understood.
- **Pit stops**: pit state, window opening and closing, stops done and due, maximum stint, minimum pit time, stop waived.
- **Race**: race progress, laps left, wet track, finish, positions.
- **AI sanctions** (overlay announcement) and, **for each car** (up to 61): pit and track state, incidents, sanctions and pending penalties, planned stops and their cause, failures, stops made, mistakes; since v2, `retired` and `lastReason` (codes in `L.reasons`, 99 = other).
- **Session sanction rules** (v2): `trackWarnings` and `serveLaps`.

The details of the announcements read by SpotterEngineer are in [docs/PONT_ACADVANCEDIA.md](docs/PONT_ACADVANCEDIA.md). Known limit of formats v1 and v2: `penaltyKind` is `string(4)`, so "slow" arrives as "slo"; SpotterEngineer treats any value other than "dq" as a throttle cut.

## SetupLab (optional)

SpotterEngineer never needs SetupLab: no install or update check looks for it. From Beta 2.0.0, when SetupLab is installed, the engineer reads its `SetupLab.state` key (contract v1, written by SetupLab 1.5.12 or later) for its trial lap verdicts, the new version ready and the planned fuel consumption. With an older SetupLab or none, nothing changes. See [README.md](README.md#with-setuplab-optional).

## AILineStudio (optional)

SpotterEngineer never needs AILineStudio. From Beta 2.2.0, when AILineStudio is installed, the spotter reads its `AILineStudio.markers` key and its `Documents/Assetto Corsa/AILineStudio/markers/<track>.ini` file (contract v1, AILineStudio Beta 1.0.0 or later, its `docs/CONTRACTS.md` §2 and §5), and answers its hello on the `VC_SUITE_SYNC_V1` shared event. With no AILineStudio, nothing changes. See [README.md](README.md#with-ailinestudio-optional).

## Game and CSP

- **Assetto Corsa** for PC with **Custom Shaders Patch 0.3.2 or later** and Lua apps working.
- **Offline sessions only.** In an online race AdvancedIA stands aside (link state **AdvancedIA suspended · online race**), and SpotterEngineer stays silent.
- **In-app updates** need CSP's network and file functions; without them the UPDATE block says so, and you update by hand.

See [README.md](README.md) for the features and [CHANGELOG.md](CHANGELOG.md) for the history.

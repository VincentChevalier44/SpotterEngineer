<p align="center"><img src="docs/banner.jpg" width="100%" alt="SpotterEngineer — your eye in the sky, your race engineer. Real-time spotter calls, race strategy and fuel, traffic and gap alerts for Assetto Corsa. Requires AdvancedIA."></p>

# SpotterEngineer

**Your crew, every lap: a voice spotter and race engineer for Assetto Corsa, built on AdvancedIA.**

📖 **Interactive user guide:** https://vincentchevalier44.github.io/SpotterEngineer/

❤️ **Support my work:** SpotterEngineer is free and stays free. If you enjoy it and want to give me a little boost, you can support me on Patreon: [WHK Racing](https://www.patreon.com/cw/WHKRacing). Thank you!

<p align="center"><a href="https://www.patreon.com/cw/WHKRacing" target="_blank"><img src="docs/patreon.gif" alt="Support SpotterEngineer on Patreon" width="70%"></a></p>

SpotterEngineer is a Lua app for Assetto Corsa running on Custom Shaders Patch (CSP). It talks to you on the radio, in English, or in French, Italian, Spanish or German with a language pack, with two separate roles:

- a **spotter**: race control, traffic and the cars around you;
- an **engineer**: pace, fuel, tyres, brakes, conditions, driving advice and pit strategy.

It also draws three in-game overlays: **Spotter**, **Engineer** and **Strategy**.

> **Requires AdvancedIA (Beta 2.0.2 or later) — not a standalone app.**
> SpotterEngineer reads the race state decided by [AdvancedIA](https://github.com/VincentChevalier44/AdvancedIA) (flags, neutralisations, delta, penalties, pit window, AI sanctions and stops). Without AdvancedIA installed **and** running, it says nothing.

- **Current version:** Beta 2.3.2. See [CHANGELOG.md](CHANGELOG.md) and [COMPATIBILITY.md](COMPATIBILITY.md).
- **Languages:** English is built in. French, Italian, Spanish and German are **language packs** (interface texts and radio voices), downloaded from inside the app (tab **Radio & voice › Languages**) from the [SpotterEngineer-Languages](https://github.com/VincentChevalier44/SpotterEngineer-Languages) repository. More languages can be added there over time. The setting **Language** sets the voice and the interface together; any text a pack lacks shows in English.
- **Author:** Vincent Chevalier / LHK Informatique.
- **License:** MIT License, see [LICENSE](LICENSE).

## Contents

- [Requirements](#requirements)
- [Installation](#installation)
  - [With Content Manager](#with-content-manager)
  - [Manual installation](#manual-installation)
  - [First launch](#first-launch)
- [Updating](#updating)
  - [From the app](#from-the-app)
  - [Compatibility guard](#compatibility-guard)
  - [Updating by hand](#updating-by-hand)
  - [What is kept across updates](#what-is-kept-across-updates)
- [Uninstalling and resetting the settings](#uninstalling-and-resetting-the-settings)
  - [Uninstalling](#uninstalling)
  - [Stopping the app without uninstalling](#stopping-the-app-without-uninstalling)
  - [Resetting the settings](#resetting-the-settings)
- [Working with AdvancedIA](#working-with-advancedia)
  - [Link states](#link-states)
  - [AdvancedIA versions and folder](#advancedia-versions-and-folder)
- [Features](#features)
  - [The settings window](#the-settings-window)
  - [Overlays](#overlays)
  - [AC app desktops](#ac-app-desktops)
  - [Spotter](#spotter)
  - [Engineer](#engineer)
  - [Strategy overlay and calls](#strategy-overlay-and-calls)
  - [Pit stops: a single reference](#pit-stops-a-single-reference)
  - [Strategy rules](#strategy-rules)
  - [Reactivity](#reactivity)
  - [Message pacing](#message-pacing)
  - [Voices and radio](#voices-and-radio)
  - [With SetupLab (optional)](#with-setuplab-optional)
  - [With AILineStudio (optional)](#with-ailinestudio-optional)
- [Settings overview](#settings-overview)
  - [Settings reference](#settings-reference)
- [Honest limitations](#honest-limitations)
- [What to check in your first session](#what-to-check-in-your-first-session)
- [Session log](#session-log)
- [Troubleshooting](#troubleshooting)
- [Development and tests](#development-and-tests)
- [Support](#support)
- [Changelog, license and credits](#changelog-license-and-credits)

## Requirements

- **Assetto Corsa** for PC.
- **Custom Shaders Patch 0.3.2 or later**, with Lua apps working (the app lives in `assettocorsa/apps/lua/`).
- **AdvancedIA Beta 2.0.2 or later** (bridge v2), installed in `assettocorsa/apps/lua/AdvancedIA/` (or in the old `apps/lua/ACAdvancedIA/` folder for installations not yet migrated) and running. Some calls need a more recent AdvancedIA: see [COMPATIBILITY.md](COMPATIBILITY.md).
- **Offline sessions only.** AdvancedIA does nothing online, so SpotterEngineer stays silent there too.

## Installation

The game loads the app from `assettocorsa/apps/lua/SpotterEngineer/`. The folder name must be exactly `SpotterEngineer`: AdvancedIA only opens its data bridge when `apps/lua/SpotterEngineer/manifest.ini` exists, and CSP stores the app's settings under that name.

Install AdvancedIA first (see its [README](https://github.com/VincentChevalier44/AdvancedIA)).

**Coming from SpotterEnginer (Beta 2.0.0 or older)?** The app was renamed **SpotterEngineer** in Beta 2.1.1, folder included. The in-game **Update** button cannot move an app to a new folder, so install this version by hand (below), then **delete the old `apps/lua/SpotterEnginer` folder** with the game closed. Your settings are taken over at the first launch; until the old folder is gone, the Home tab warns you (otherwise two radios would talk).

### With Content Manager

1. Close Assetto Corsa.
2. Download the latest `SpotterEngineer-<version>.zip` from the [Releases page](https://github.com/VincentChevalier44/SpotterEngineer/releases). A `.sha256` file is published next to it to check the download.
3. Drag the zip onto the Content Manager window and confirm the installation, or extract it straight into the `assettocorsa` root folder.

The package already has the right structure (`apps/lua/SpotterEngineer/…`). It holds only what the game loads (entry point, manifest, icon, `src/`, `sounds/`, `vox/`, `fonts/`) plus the user notes (`README.md`, `CHANGELOG.md`, `COMPATIBILITY.md`, `LICENSE`) and the list of voice clips (`vox/VOICE_CLIPS.md`).

### Manual installation

1. Close Assetto Corsa.
2. On this GitHub page, click **Code › Download ZIP**, then extract the archive. It contains a folder named `SpotterEngineer-main`.
3. Copy that folder into `assettocorsa/apps/lua/` and **rename it exactly `SpotterEngineer`**.
4. Check the final path: `assettocorsa/apps/lua/SpotterEngineer/manifest.ini`.

The repository download also contains the test bench, the tools and the documentation (`tests/`, `tools/`, `docs/`). The game never loads them, so they can stay. `docs/icon-512.png` (the official 512 × 512 icon) and `docs/banner.jpg` are optional: the game uses `icon_v2.png`.

### First launch

1. **Enable the app** among the CSP Lua apps.
2. **Start an offline session** with AdvancedIA enabled. The link chip in the header of the settings window reads **Connected to AdvancedIA** once both apps run (see [Link states](#link-states)).
3. **Open SpotterEngineer** from the apps bar to reach its settings. The window is also available in the setup menu.
4. **Language.** The app starts in English. For another language, open **Radio & voice › Languages** and click **Install** next to it: the pack downloads even while driving and installs as soon as the car is stopped or the game is paused, without restarting. Then click **Use**, or pick its code in the header.
5. **The three overlays** (Spotter, Engineer, Strategy) are drawn in game by the app, like those of AdvancedIA. Only the settings window appears in the apps bar. Set them up in the **Overlays** tab (see [Overlays](#overlays)).
6. Use **Home** → **Test the voice** to hear the spotter and the engineer. Set levels in **Radio & voice**. A preview is labelled and yields to higher priority calls.

## Updating

### From the app

New in 1.1.0. Since 1.2.0, as in AdvancedIA:
- the **header** shows the installed version; when a newer one is published, the version turns blue and a small **Update · x** button appears next to it (active everywhere from Beta 2.3.0, even while driving: the copy waits until you stop);
- if AdvancedIA must be updated first, the header shows an **AdvancedIA first** warning instead, and a click opens the **Diagnostics** tab;
- during the download and installation, the header shows the current step;
- the full **UPDATE** block (state, release notes, **Check now**, **Roll back**, **Check for updates at launch**) sits at the top of the **Diagnostics** tab.

**From 1.1.0 or 1.1.1, install 1.2.0 by hand once** (see [Updating by hand](#updating-by-hand)): in those versions the **Update** button of the block stayed greyed even when stopped. From 1.2.0 on, the in-app update works.

**Checking.** About ten seconds after the app loads, once per launch, the app makes one request to GitHub (`api.github.com`) to read the latest published release of this repository. Untick **Check for updates at launch** (UPDATE block, Diagnostics tab) to never contact GitHub. **Check now** asks again, at most once a minute.

When a newer version exists, the header button installs it in one click, and the block shows the installed version, the available one with its publication date and the first lines of its release notes, plus **Release notes** (opens the release on GitHub) and **Update**.

**Installing.** From Beta 2.3.0, one click on **Update** works from anywhere: on the grid, in the pits, on track, even while driving. The download and the checks run in the background; the copy itself freezes the game for a few seconds, so it waits until the car is stopped (anywhere: grid, pit box, pit lane, side of the track, for 2 seconds in a row; from Beta 2.3.2, never while you are stopped on track after a spin and the spotter tells you when to go) or the game is paused, or until you no longer drive (AI at the wheel, retired, replay). Up to Beta 2.2.4, the button was only active at your pit box at a standstill or with the game paused, so the update **to** Beta 2.3.0 still needs that. Then the app:

1. downloads the release's `SpotterEngineer-x.y.z.sha256` digest, then `SpotterEngineer-x.y.z.zip`, from the repository's release downloads only (no other address is followed);
2. checks the download size, the SHA-256 digest, the package content (every path under `apps/lua/SpotterEngineer/`, no unsafe path, the essential files present, the updater itself included, and every `src/` module the code requires) and the version written in its `manifest.ini`;
3. checks that the package works with the installed AdvancedIA (see [Compatibility guard](#compatibility-guard));
4. extracts it into its work folder and compares the extracted copy with the package;
5. as soon as the car is stopped (or the game paused): backs up the installed files that the update replaces, writes a marker, then copies the new files into the app folder **file by file** (each one written next to its destination, then swapped in at once; `src/` first, `SpotterEngineer.lua` next, `manifest.ini` last), keeps the version you had for **Roll back**, stops the radio, gives the car sound back, saves the settings and **restarts the app** (*x installed. The radio stops and the app restarts.*).

Until the copy starts, **Cancel** stops everything and the app folder is never touched. While the package is ready, the header reads *Ready · when stopped*: the copy waits as long as needed, nothing to click again.

**Safety nets.**
- A failed copy puts the installed version back at once (*Cannot write to the app folder: current version kept*). If that fails too, the block reads *Recovery impossible: restart the game; if the problem stays, reinstall the app*.
- An install cut short by a crash or a power cut is **finished or undone at the next launch**, before anything else loads: from the extracted package when it is complete, otherwise by putting the starting version back. Two attempts at most, never a loop. The block then reads *Installation interrupted (game closed or crash): … restored at launch*.
- A freshly installed version that **fails to start twice** in a row is rolled back automatically at the next launch.
- **Roll back to x** puts the previous version back the same way (only when stopped, only when the kept version is complete, and only when it was saved from under the version now installed: after a manual install over it, the button is no longer offered).
- Other messages: *GitHub unreachable: check the connection*, *GitHub refuses for now (request limit): try again in an hour*, *Published release is incomplete on GitHub: try again later*, *Corrupted file: update cancelled, current version kept*.
- With a CSP version that lacks network or file access, the block reads *Updating from the app is not available here*: update by hand (below).

**Work folder.** Everything is prepared in CSP's state folder, `Documents/Assetto Corsa/cfg/extension/state/SpotterEngineer-update`, never in the app folder (CSP reloads the app as soon as one of its files changes). It holds `next/` (the extracted package), `current/` (the files about to be replaced), `backup/` (the previous version) and small state files (`installing.txt`, `updated.txt`, `boot.txt`, `failed.txt`). Once a new version has started properly, the leftovers are tidied away; `backup/` is kept.

**Strategy duel for AdvancedIA (new in 1.3.4, contract v1).** SpotterEngineer publishes the engineer's undercut / overcut verdict (`ac.store` key `SpotterEngineer.strategy`): `v=1;mode=undercut|overcut|cover|none;rival=<AC car index|-1>;gain=<s, one decimal|-1.0>;lap=<stop lap|0>;stamp=<s>`, 160 characters at most, written when it changes. `undercut`: stop before the car ahead (`gain` is what the early stop wins on it); `cover`: the car behind threatens an undercut; `overcut`: stay out against the car ahead; `none`: no duel, plan not ready, stop more than 4 laps away, pit lane, neutralisation, not a race, or the engineer, the strategy or the **Undercut / overcut** setting switched off. `stamp` is the simulation time in whole seconds, as for the pit plan. AdvancedIA reads it for its display and its log only, never for its AI.

**Pit plan for AdvancedIA (new in 1.2.0, contract v1).** SpotterEngineer also publishes its pit plan (`ac.store` key `SpotterEngineer.pitplan`): `v=1;lap=<N>;compound=<short name>|-;state=planned|boxnow|done|none;window=<a>-<b>;boxcalls=0|1;stamp=<s>`, 160 characters at most. From AdvancedIA Beta 1.59, its pit overlay follows this plan: a short notice when the window opens, then *box this lap* only on the planned lap.
- `lap`: the lap in progress when entering the pits (the lap of the engineer's "box", kept after a box call while it remains feasible and legal).
- `compound` (from Beta 2.2.0; `-` before): the compound the plan fits at the next stop, as AC's short name (`ac.getTyresName`, 8 characters at most, `;`, `=` and `,` replaced by `_`), when the plan picks compounds (see [Compounds](#compounds)). Otherwise, and in the `done` and `none` states, it is `-`. AdvancedIA accepted the value on 16 November 2026 and ignores it. AdvancedIA's own rules stay the reference for what AC fits: its "same compound planned" warning reads the pit menu, never this value.
- `state`: `planned` once the plan is ready (never on the estimates of the first laps); `boxnow` on the planned lap from 10 % of the lap, or when a stop under neutralisation is called; `done` after the pit lane, until a next stop is planned; `none` without a ready plan, outside races, or with the engineer or strategy off.
- `window`: the engineer's pit window; `boxcalls`: whether the "box" calls are said on the radio.
- `stamp`: simulation time in whole seconds; AdvancedIA treats the plan as frozen when it stops moving for 6 s (paused: neither clock moves) and starts over when it goes back.

**For AdvancedIA's home page.** SpotterEngineer publishes its update state in the game's shared memory (`ac.store` key `SpotterEngineer.update`, contract v1): `v=1;installed=…;latest=…;state=available|uptodate|checking|error|incompatible[;needs=…]`. `needs` gives the AdvancedIA version the package requires.

Do not update the app in the middle of a race by hand either: CSP reloads it, and the states in progress are announced again.

### Compatibility guard

SpotterEngineer only works with AdvancedIA, so it never installs a version that would leave the spotter mute. Before installing, and before rolling back, it compares the bridge version of the package (`src/bridge_layout.lua`, `L.version`) with the one of the installed AdvancedIA:

| Situation | Result |
|---|---|
| Same bridge version | Installed. |
| AdvancedIA older than the package expects, or installed without a bridge file | Refused: *Update AdvancedIA first: x expects a newer bridge (AdvancedIA … or later).* |
| AdvancedIA newer than the package knows | Refused: *The installed AdvancedIA publishes a newer bridge than x knows: wait for a SpotterEngineer version that supports it.* |
| AdvancedIA not installed | Refused: *AdvancedIA not found: SpotterEngineer only works with it. Install AdvancedIA, then try again.* |

The AdvancedIA version a package needs comes from its manifest (`REQUIRES_ADVANCEDIA`, `Beta 1.46` for 1.1.0 to 1.3.8, `Beta 2.0.0` for Beta 2.0.0, `Beta 2.0.2` from SpotterEngineer Beta 2.1.1). A bridge change always ships in both apps together: see [COMPATIBILITY.md](COMPATIBILITY.md).

### Updating by hand

For a first install, or when the in-app update is unavailable:

1. Close Assetto Corsa.
2. Download `SpotterEngineer-x.y.z.zip` from the [Releases page](https://github.com/VincentChevalier44/SpotterEngineer/releases) (check it with its `.sha256` if you like).
3. Extract it into the `assettocorsa` root folder, replacing the existing files (the zip contains `apps/lua/SpotterEngineer/…`), or drag it onto Content Manager.
4. Start the game.

### Upgrading to Beta 2.3.0 (language packs)

From Beta 2.3.0 the app ships in English only; French, Italian and Spanish are language packs (see [Voices and radio](#voices-and-radio)). After updating from an earlier version:

- **You use French**: the app keeps French as your language and the header shows **Install Français**. Until you click it, the interface and the radio are in English. One click (even while driving; it installs at the next stop or pause) and everything is in French again: the voices already in `vox/FR` are reused, only what changed is written.
- **You use English**: the old French voices (`vox/FR`, about 5.6 MB) are no longer used. Remove them from **Radio & voice › Languages** (line *Français*, **Remove**, confirmed by a second click; done at the next stop or pause), or delete the folder `assettocorsa/apps/lua/SpotterEngineer/vox/FR` with the game closed.
- **For a perfectly clean folder** (no file left from older versions): close the game, delete `assettocorsa/apps/lua/SpotterEngineer`, install the latest zip by hand (see [Updating by hand](#updating-by-hand)), start the game, then install your language pack from **Radio & voice › Languages**. Your settings are stored elsewhere and stay.

### What is kept across updates

- **Your language packs**: an app update never touches `lang/` nor the voices of a pack; each pack is updated on its own.
- **Your settings**: they live in CSP's storage (`ac.storage`), written to `Documents/Assetto Corsa/cfg/extension/state/lua/app/SpotterEngineer.ini`, not in the app folder.
- **Settings migrate automatically.** When a default changes, values still on the old default follow the new one; a value you set yourself is kept:
  - settings version 2: **DRS by voice** off by default (AdvancedIA already has its beep and its panel);
  - settings version 3: **Master volume** 170 % and **Car sound during the radio** 85 % (from 100 % and 40 %).
- **Files a new version no longer ships stay in the app folder.** The in-app update only adds and replaces files, it never deletes one: a file dropped from the package (an old clip, a renamed module) is left where it was. The app never loads a file it no longer uses, so this is harmless; to get a clean folder, delete `assettocorsa/apps/lua/SpotterEngineer` and install by hand (see [Updating by hand](#updating-by-hand)): your settings are elsewhere and stay.
- **Files a new version adds stay after a Roll back.** The backup only holds the files the update replaced, so rolling back puts those back and leaves the new files in place, unused by the older version.

## Uninstalling and resetting the settings

### Uninstalling

1. Close Assetto Corsa and delete the folder `assettocorsa/apps/lua/SpotterEngineer`. Without it, AdvancedIA no longer opens its bridge.
2. Optionally, delete what the app left in your Documents folder:
   - its settings: `Documents/Assetto Corsa/cfg/extension/state/lua/app/SpotterEngineer.ini`;
   - its session logs: `Documents/Assetto Corsa/logs/SpotterEngineer.log` and `SpotterEngineer.1.log` to `SpotterEngineer.3.log`;
   - its update work folder: `Documents/Assetto Corsa/cfg/extension/state/SpotterEngineer-update`.

The car sound lowered during the radio is a multiplier on your car that CSP never saves, so there is nothing else to undo.

### Stopping the app without uninstalling

- **SpotterEngineer on** (switch in the header): off, no call is made and the overlays are idle.
- The **Spotter**, **Engineer**, **Strategy** and **Overlays** tiles on the **Home** tab switch each role on or off.
- Each section has its own switch (see [The settings window](#the-settings-window)).
- **Mute the radio** (tab **Radio & voice**) or **Ctrl+Alt+M** mutes the radio for the session.

### Resetting the settings

| What | Where | What is kept |
|---|---|---|
| One setting | Right-click the setting | Nothing: back to its default |
| One section | **Reset** in the section header (shown when a setting there is changed) | The other sections |
| Everything | **Diagnostics › Reset all settings (overlays: this desktop)**, confirmed by a second click | The language, and the overlays of the other desktops |
| Factory reset | Close the game and delete `SpotterEngineer.ini` (see above) | Nothing |

## Working with AdvancedIA

SpotterEngineer **only works with AdvancedIA**. It reads the state decided by AdvancedIA's engine through a data bridge between Lua apps (`ac.connect`; format in `src/bridge_layout.lua`, details in [docs/PONT_ACADVANCEDIA.md](docs/PONT_ACADVANCEDIA.md)):

- the flags and the driver's panel;
- neutralisations (SC, VSC, FCY), restarts, standing starts;
- the delta to keep;
- the player's penalties;
- the pit window and mandatory stops;
- the AI sanctions and pit plans.

Assetto Corsa's native flags are never used, because AdvancedIA imposes its own.

### Link states

Until AdvancedIA is connected **and** running, SpotterEngineer says nothing. It only shows the state of the link in its header and on the **Home** tab:

| State | Meaning |
|---|---|
| **Connected to AdvancedIA** | The spotter and the engineer work with the state decided by AdvancedIA. |
| **AdvancedIA suspended** · reason | AdvancedIA is paused, in a replay, online, disabled… (reasons: paused, replay, online race, app disabled, emergency stop, session finished, no section ticked, starting, no AI line, irregular frames, access refused). |
| **Waiting for AdvancedIA** | AdvancedIA is installed but not running: enable it in the CSP Lua apps, or wait for it to start. |
| **AdvancedIA stopped** | AdvancedIA was just unloaded. |
| **AdvancedIA without bridge** | The installed AdvancedIA version does not publish the bridge yet. |
| **Different bridge version** | AdvancedIA publishes another bridge version: update both apps. |
| **AdvancedIA missing** | AdvancedIA is not installed: no `manifest.ini` in `apps/lua/AdvancedIA` nor in the old `apps/lua/ACAdvancedIA`. |

### AdvancedIA versions and folder

- **The bridge is built into AdvancedIA since Beta 1.46** of AC Advanced AI (its former name), published on GitHub on 4 November 2026 (release v1.46) and offered by its built-in update from 1.45.
- **The app is called AdvancedIA from Beta 1.49** (GitHub repository VincentChevalier44/AdvancedIA). It installs into `apps/lua/AdvancedIA/` instead of `apps/lua/ACAdvancedIA/`. SpotterEngineer looks for the new folder first, then the old one for installations not yet migrated; only the `manifest.ini` counts (an empty old folder is ignored).
- **The bridge does not change with the rename**: same format, same `ac.connect` keys (`ACAdvancedIA.Bridge.Hello`, `ACAdvancedIA.Bridge.Data.v2` since Beta 2.0.0).
- **AdvancedIA only opens the bridge when `apps/lua/SpotterEngineer/manifest.ini` exists.** Its log (`Documents/Assetto Corsa/logs/AdvancedIA.log`, `ACAdvancedIA.log` before 1.49) confirms it with the line `pont des apps compagnes: ouvert (version 2)` (*companion app bridge: open*).
- With an AdvancedIA version without the bridge, SpotterEngineer shows **AdvancedIA without bridge** and stays silent.
- Since AdvancedIA does nothing online, SpotterEngineer is for offline play only.

## Features

### The settings window

The interface follows the **Racing 26** theme of the other apps (SetupLab, AdvancedIA), in the colours of the app's helmet: the logo at the top left of the settings window, and a **periwinkle** accent (#A09BFF) instead of AdvancedIA's cyan. The fonts are bundled in `fonts/` (Barlow, Barlow Condensed, JetBrains Mono).

The window is organised like AdvancedIA's:

- **Header**: logo, name, version (with the **Update** button of the app), the **Install** / **Update** button of the language pack in use when one is published, current desktop, link state, **Radio muted** chip, language and the master switch.
- **Tabs at the top**: **Home**, **Spotter**, **Engineer**, **Strategy**, **Radio & voice**, **Overlays**, **Diagnostics**. An orange dot marks a role that is switched off.
- **Left column** (every tab except Home and Diagnostics): at the top, the role switch (spotter, engineer, strategy) and the number of active sections; below, the sections in groups. Each section has its switch and the number of its changed settings.
- **Right pane**: the chosen section, with its title, its **On** or **Off** chip (and the desktop, for the overlays), its switch, its description, **Reset** when a setting there is changed, then its settings.
- **A section switched off** says nothing of what it covers, but the choices made inside it are kept. Its settings stay visible, dimmed and editable, and come back as they were when you switch it on again.
- **Settings**: each setting has a default-value mark and a tooltip; a right-click restores its default.
- **Window size** (Beta 2.3.2): pull the bottom-right corner. A narrower window shrinks everything in proportion, down to half size, with sharp text and the whole layout kept; a wider window widens the columns and the text keeps its size. The smallest window is 480 × 390 px. The text size is set by **Window text size** (0.50× to 1.50×, 0.85× by default) in **Radio & voice › Languages**.

**Sections:**

| Tab | Sections with a switch | Sections always on |
|---|---|---|
| Spotter | Flags and neutralisations, Delta to keep, DRS, Penalties, Side by side, Traffic, Pit exit, Gaps | — |
| Engineer | Pace and calls, End-of-race debrief, Fuel, Driving advice, Tyres, Brakes, Damage, Weather and grip, Wind into braking | — |
| Strategy | Strategy calls | Current plan, Wear and pace, Stop and rejoin |
| Radio & voice | Car sound during radio | Volumes, Languages, Voice, Message pacing, Radio log |
| Overlays | Common settings, Keyboard shortcuts, Spotter overlay, Engineer overlay, Strategy overlay | AC app desktops |

The sections that are always on have nothing to switch off: they set a calculation (the plan is always computed, the Strategy overlay needs it), volumes or the language, or they show a state. Switching **Strategy calls** off silences the "box", the undercut, the overcut and the car ahead pitting, but the Strategy overlay keeps the plan and the duels.

- **Home**: the link, the **Spotter**, **Engineer**, **Strategy** and **Overlays** tiles (each one switches its role on or off), the voice clips found and the **Test the voice** buttons. The page has two columns: these settings on the left and, on the right, the compact **WHK Racing** card shared by the WHK Racing apps (from Beta 2.2.3): the apps are free, two links to the WHK Racing Patreon page (*Support WHK Racing on Patreon*, *Join for free · Follow development*), and one line per app opening the Overtake pages of AdvancedIA and SetupLab. Nothing opens by itself: the links open in the system browser only when clicked.
- **Diagnostics**: the **UPDATE** block, then state, bridge, errors, strategy model, desktop, settings, and **Reset all settings (overlays: this desktop)**, confirmed by a second click; the overlays of the other desktops are kept.

### Overlays

Same settings as in AdvancedIA.

**For each overlay:**
- show or hide;
- lock;
- X and Y position in pixels, or AUTO;
- scale;
- background **Solid**, **Ghost** (38 % of the opacity) or **Transparent**;
- background and content opacity;
- decorative band (a line at the top, in the colour of the race state);
- header;
- **Recenter** and **Reset** buttons.

**For all overlays:**
- shown or hidden;
- click-through once locked;
- hidden in replays or in the pit lane;
- **Lock all** or **Unlock all**;
- **Make backgrounds transparent** or **Restore backgrounds**;
- number of lines and duration of the radio messages.

**In-game editing (new in 1.2.0, no pause menu or pits needed):**
- while driving, move the mouse: a small **OVERLAYS** button shows for 3 seconds at the top centre of the screen (not when you steer with the mouse: hover it, pause, or use Ctrl+Alt+K) (drag it elsewhere if you like; its position is kept);
- click it: the edit panel opens under the button and every overlay shown is unlocked for the edit;
- drag an overlay to move it, pull its bottom-right corner for the size; the overlay you touch is picked in the panel (thicker frame, name at the bottom);
- in the panel: show or hide each overlay of this desktop, then for the picked one its size, background (**Solid**, **Ghost**, **Transparent**), background and content opacity, decorative band, header and **Recenter**;
- **Done** (or **Ctrl+Alt+K**) closes the panel and locks every overlay. The edit itself is never saved as "unlocked": after a crash, everything is locked.
- Setting **In-game edit button** (section **In-game editing**, tab **Overlays**) hides the button; **Ctrl+Alt+K** still opens the panel.

**Placing an overlay from the settings window:** unlock it, drag it, pull its bottom-right corner for the size, then right-click to lock it. Unlocked, it stays visible even without AdvancedIA; locked, it only shows when AdvancedIA is connected.

**Keyboard shortcuts** (a setting):
- **Ctrl+Alt+J**: show or hide the overlays of the current desktop;
- **Ctrl+Alt+K**: open or close in-game editing (closing locks every overlay);
- **Ctrl+Alt+M**: mute or unmute the radio for the session.

### AC app desktops

Each of CSP's 4 app desktops keeps its own overlays.

- **Per desktop**: overlays shown, positions, sizes, backgrounds, band, header, opacities, click-through, hiding in replays or in the pits, the overlay radio.
- **Shared by all desktops**: spotter, engineer, strategy, voices and volumes.
- Switch desktop with the game command **Next desktop** (CSP apps bar or a wheel button), then set it up in the **Overlays** tab, section **AC app desktops**: the current desktop is highlighted there, with the number of overlays shown on each one.
- **Copy this desktop to the others** and **Clear this desktop** are on the same page.
- A desktop never set up is empty. When updating from a version without desktops, the desktop you are on keeps the current configuration.

### Spotter

| Call | Source |
|---|---|
| Green flag (in full at the end of an SC, VSC, FCY or red flag; short, *"Green, yellow is over."*, when leaving a yellow zone, said the moment AdvancedIA shows the green), yellow and double yellow (with the distance to the zone), red, white (slow vehicle), slippery track, blue, black and white (final warning before disqualification), black with orange disc, black, chequered | AdvancedIA |
| Safety Car (called, then deployed), VSC, FCY, VSC ending in 10 s, SC in this lap, restart (rolling, behind the SC, under VSC or FCY after a red flag), session resumes | AdvancedIA |
| Standing start, formation lap, start from the pit lane, lights coming on, *"Go, go, go!"*, jump start, in position or past your grid slot, last lap | AdvancedIA's driver panel |
| Last lap with your position and advice, in one transmission: *"This is the last lap! You're P7."* then *"He's right behind you, close the door."* (car less than 0.8 s behind), *"He's within reach, give it everything!"* (car ahead less than 1.2 s away) or *"Bring it home, no risks."* | AdvancedIA's driver panel, AC's classification, measured gaps |
| Negative or positive delta under neutralisation and double yellow | AdvancedIA (the delta beep stays AdvancedIA's) |
| Give the place back (with the name), place given back; penalty by reason: delta, overtaking under a flag, red flag, stop not served, jump start; drive-through, back to the pits | AdvancedIA |
| Pit window open (with the engineer's optimal lap), stop waived in a wet race, pit lane closed, stint limit, track getting wet or drying | AdvancedIA and the engineer's plan (see [Pit stops: a single reference](#pit-stops-a-single-reference)) |
| F1 rules (AdvancedIA Beta 1.49): the mandatory stop only counts with another dry compound. *"Mandatory stop: change compound, or the stop won't count."* at the pit lane entry, on any lap while the stop is due, or *"Your pit strategy has the same compound. Change it, or the stop won't count."* (also at the start); then *"Stop validated, compound change counted."* or *"Stop not counted, same compound. The mandatory stop is still due."* The compounds (`SS → S`) are written on the overlay radio; the engineer's plan is solved again as soon as AdvancedIA has decided | AdvancedIA's pit notices |
| Restart (AdvancedIA Beta 1.50, race): *"Restart position: seven"* at the red flag in the pits, then at the pit lane exit on the relaunch lap (car to follow written, or *"behind the safety car."*); *"Take your place back: pass the car ahead."* when a car classified behind you is ahead (at most every 15 s, name written). The queue formed behind the Safety Car and the car right behind it are only written | AdvancedIA's restart announcements |
| DRS available, enabled, "enabled in N laps", disabled | AdvancedIA. **Off by default**: AdvancedIA already has its beep and its panel |
| Penalties of your direct rivals (two places ahead and behind): +N s, DT, SG, cut, disqualification; car disqualified | AdvancedIA's sanctions |
| Car left, car right, three wide, still there, clear | Overlap requires at least 1.3 m of lateral offset for 0.25 s. Cars separated vertically by more than 3 m are ignored. A lane must be free for 0.6 s, or 1.5 s with close traffic ahead or behind. A 0.3 m margin keeps a car on its side at the edge of a lane. A clear call follows an audible warning and may interrupt routine information. A fresh overlap cancels the corresponding clear call. The track position provides an independent check for swapped sides. |
| Gaps ahead and behind in one message, every N laps, with *"You're closing."*, *"He's closing on you."*, *"He's pulling away ahead."*, *"You're pulling away, keep it up!"* or, in a fight, *"Gap is stable."*; under 10 s, "9.3 seconds" as a single clip; above, to the second | Timing at checkpoints |
| Backmarker ahead, faster traffic behind | Timing |
| Practice and qualifying: *"Car on a flying lap behind, let it through."* (name and measured gap written), while you are on an out-lap or a cool-down lap, only once the car is seen really closing in | AdvancedIA 1.51 (`fastCar` announcement), checked by Timing; setting **Faster traffic behind** |
| Pit exit clear, or traffic when rejoining | Exit point learnt on every car |
| Live gaps (new in 1.3.0, setting **Live gaps**): *"You're within a second, go for it!"* when the car ahead comes within a second (with *"Nothing behind, you can have a go."* in the same transmission when nobody is within 1.5 s behind), *"He's within a second behind, watch your mirrors!"* when the car behind does; once per car, again only after the gap has gone back above 1.4 s. After two completed racing laps, excluding the formation lap, never near the line (the gaps of the lap are said there) nor under neutralisation | Timing |
| Hazards ahead | Stopped, spinning and oncoming vehicles are called within 600 m. **Anticipation** can extend that to 11 s at closing speed, up to 900 m. At short range the spotter gives a usable passing direction first when known. A warning can end early once the hazard has passed. |
| *"Contact between cars ahead, careful!"* (with **Anticipation**): two cars ahead (within 700 m) touch and one loses at least 25 km/h within 1.2 s beyond the braking it was already doing; a light rub, or a touch under braking, says nothing; never right after the hazard call of one of the two cars, nor for the car of AdvancedIA's yellow zone. Never "debris": AC does not simulate any | AC collisions (`collidedWith`) and speeds |
| AI mistake ahead | AdvancedIA's mistakes |
| *"Coming up on your left!"* (1.3.0, **Anticipation**): a car up to 1.8 s behind at its closing speed (19 m at least, 45 m at most; Beta 2.3.2), one lane over, at least 8 km/h faster and still at least 0.8 s from being alongside (closer, *"Car left."* follows at once and is enough). Not on the first lap of a race (tight pack), never below 60 km/h | Car positions |
| *"You're clear, you can move over."* instead of *"Clear."* when the car that was alongside is now behind you (overtake completed) | Car positions |
| *"Nothing behind, you can have a go."* when you come within 0.6 s of the car ahead and nobody is within 1.5 s behind (once per attack, at most every 90 s) | Timing |
| Your emergencies (new in 1.3.0, section **Emergencies**): *"Contact!"* (name written) when a contact with a car costs you at least 6 km/h more than your braking was already taking off, or damage, at most every 15 s; after a spin, *"You've spun! Stay on the brakes, cars coming."* or *"You've spun. It's clear, go when you're ready."*, then *"Car coming, wait!"* and *"It's clear, go now."* until you are back above 50 km/h; *"You're stopped on track, watch the traffic."*; *"You're facing the wrong way! Turn around when it's clear."*; *"Careful rejoining, car coming!"* when you come back from off the track with a car less than 3 s away. Never on the grid, at the lights or under a red flag | AC collisions and speeds, AdvancedIA's state of your car (spin, wrong way, on track) |
| Track limits | AC's cut counter (AdvancedIA does not track them for the player) |

AdvancedIA's announcements are also written as text on the radio of the Spotter overlay (setting **AdvancedIA announcements on the radio**).

The 32 kinds of AdvancedIA announcement and the 40 states of its panel were reviewed one by one; every race event has its clip.

**Silent on purpose:**
- the lap information (`lap`);
- AdvancedIA's app update notice (`update`);
- "track clear" (`clear`, `none`);
- the DRS, by default (setting).

### Engineer

- **Pace**: delta to the target lap of the strategy model, comparison with the car you are chasing, *"You're losing time"*. The pace (median of the last three laps) only counts clean laps: a lap through the pit lane or under neutralisation is left out, for you and for your rivals.
- **Calls**:
  - push, defend or hold position;
  - overtake mode when the car has ERS, P2P or DRS;
  - fuel-saving engine map when fuel is short.
- **Position** (setting **Position and advice**, section **Pace and calls**): *"You're P5."* at the line when your place has changed since the last call, never every lap. It is a single transmission with the call of the lap: *"You're P4. Nice job. Push now, this is the moment."* Without another call, advice is added only when it is justified:
  - *"He's within reach, push a little, you can do it."* when the car ahead can be caught at the current pace before the finish;
  - *"Look after your tyres, take it a bit safer."* after overheating or abnormal wear, when nobody threatens from behind (once per stint).

  *"Nice job."* only for an overtake on track: a place gained during a rival's stop or from a retirement does not count. One call per crossing of the line. A call that could not be said (busy radio) is said at the next crossing; a position already said is said again if it changes again, even within three minutes.

  **Live position** (new in 1.3.0, setting **Live position**): a place gained on track is said straight away, once held for 2.5 s, with a motivating tone (*"You're P4. Great move, well done!"*); a place lost to a car that passed you on track too (*"You're P5. He got by. Stay calm, we'll get him back."*). A place taken or lost at a stop is left to the line. The same key and the same 40 s delay as the call at the line: never both.

  Nothing before the end of lap 2, under neutralisation or in the pit lane. On the out-lap, the position alone (*"You're P8."*). On the last lap, the spotter says it (see [Spotter](#spotter)); if the Spotter role or the **Flags and neutralisations** section is off, the engineer says it instead.
- **Fuel**: measured consumption, laps of fuel against the need (up to the planned stop or the finish), *"Save fuel, lift and coast."*, target plus or minus N laps. While a saving instruction runs, no "push" and no gap to the target lap time (Beta 2.3.2).
- **Tyres**:
  - warm-up phase (core below the optimum), overheating (core or surface);
  - abnormal wear: one tyre clearly more worn, flat spot, blisters, graining, puncture.
- **Brakes**: overheating, bias advice when front and rear diverge (cars with adjustable bias).
- **Damage**: a hit recorded on the bodywork. From 1.3.0, after a contact or a big hit (*"Big hit! We're checking the damage."*: against a wall, damage recorded, or at least 30 km/h lost beyond your braking with the brake pedal released), the engineer gives a damage report 3.5 s later: *"No damage, you're fine, carry on."*, *"Light damage, you can carry on."*, *"Moderate damage, the car's hurt. We'll keep an eye on it."*, *"Heavy damage. Box, box."* or *"Suspension damage. Bring it back to the pits carefully."* (section **Emergencies**).
- **Puncture** (1.3.0, section **Emergencies**): *"Puncture! Bring it back to the pits slowly."* once per tyre, instead of "abnormal tyre wear".
- **Conditions**: rain expected in N minutes, rain getting heavier, grip dropping or rising.
- **Wind into braking**: tailwind or headwind at the start of a big braking zone.
- **End-of-race debrief** (new in 1.2.0, section **End-of-race debrief**): as soon as you cross the finish line of a race (even while AdvancedIA pauses its bridge for the finish) the spotter says *"Chequered flag, race over! You're P2."* Five seconds later the engineer sums it up in one transmission:
  - places gained or lost since the start (*"3 places gained since the start."*), or *"Same place as on the grid."*;
  - overtakes on track (*"7 overtakes on track."*), counted by SpotterEngineer: a car passed for position, never a backmarker being lapped, never a place gained in the pits;
  - *"And the fastest lap of the race!"* when it is yours;
  - a verdict: win, podium, top 5, top 10, good comeback (3 places or more gained), tough race (3 places or more lost), keep improving, not classified, disqualified.

  Written on the radio only: start and finish places, your best lap, how many times you were passed. The place is AdvancedIA's corrected classification (time penalties included) when there is one. If the Spotter role or the **Flags and neutralisations** section is off, the engineer starts with *"Race over. You're P2."*
- **Driving**: over 40 mini sectors, a repeated loss over three clean laps. Depending on the case: braking too early, corner speed too low, or time lost in a given sector (with the track's sector name when there is one).

### Strategy overlay and calls

The solution is computed again every lap, at every stop and at the start of a neutralisation (`src/strategy.lua`). It combines:

- **Real wear**: virtual km per lap on each axle, measured in the race. They already contain the driving style, the load, the track and the temperature. They are converted into grip lost through the car's wear curve (`WEAR_CURVE` of `tyres.ini`, `data.acd` included), then projected with the temperature trend: track, plus half of the air. Both temperatures and their trend are shown on the overlay.
- **Lap time loss**: sensitivity of the lap time to the grip lost, learnt by regression on your clean laps and corrected for fuel.
- **Fuel**: consumption, mass on board, tank capacity. From Beta 2.3.2, the current stint may use the reserve laps of the margin (never the litres) at a lift and coast cost of 2.5 s per litre saved, up to 5 % of the stint's fuel and under 2 laps: a small shortfall at the finish asks for fuel saving rather than a splash stop.
- **Stint length**: from Beta 2.3.2, the maximum stint time of the AdvancedIA profile, counting the time already driven in the current stint.
- **Stop**:
  - pit lane loss, measured on your stops **and** on the AI's: time in the lane, minus the stationary stop, minus the same stretch driven on track on the previous lap; a stop whose reference stretch or pit lane was under a neutralisation is not measured (Beta 2.3.2); the value can be set before the first measurement;
  - tyre change and refuelling (`car.ini [PIT_STOP]`);
  - minimum time from the rules.
- **AdvancedIA's rules**: mandatory stops and their window.
- **Traffic when rejoining**: the position of every car at the moment you would rejoin, computed from their pace and from the AI stops planned by AdvancedIA.
- **Compounds** (from Beta 2.2.0): every new stint has a length **and** a compound; see [Compounds](#compounds).

**Watched AI** (camera on another car, Beta 2.3.2, with AdvancedIA Beta 2.1.0): the Strategy overlay shows that car's pit strategy as AdvancedIA plans it: next stop (mandatory stop included) and its lap, the race timeline with the rule's window, stops made and to come, mandatory stop due or done, fitted and next compound, stint laps, wear, wear per lap, stop threshold and risk. Never your engineer's plan.

Shown and called:

- **pit window**: the laps whose total cost stays within 2 s (adjustable) of the optimum;
- **optimal lap** and number of stops;
- the compound of each stint (line **TYRES**, for example `M → H`), and SetupLab's advice when there is one;
- degradation and grip now and at the stop lap;
- expected position when rejoining;
- **undercut** and **overcut** on the car ahead, undercut **threat** from the car behind (never with a car whose AdvancedIA plan has no stop left: it runs to the finish);
- chart of the cost by stop lap.

On the radio:

- *"Pit window from lap X to lap Y. Optimal lap: Z."*, followed by *"We fit the hards. (H)"* when the plan picks compounds;
- *"Box next lap. We fit the hards. (H)"*, then *"Box, box, this lap."*;
- a stop advised under neutralisation, when the loss is smaller;
- *"Car ahead is pitting."*

### Compounds

From Beta 2.2.0 (setting **Compare compounds**, group **Model**, on by default), the engineer compares the car's compounds instead of assuming the fitted one for every stint.

- **Which compounds**: those of the car, read with AC's names (`ac.getTyresName`, as AdvancedIA does), with their `WEAR_CURVE` and their reference grip (`DX_REF` and `DY_REF`) from `tyres.ini`. Only dry compounds that are allowed (`ac.areTyresLegal`) and have a wear curve are considered, and only when the fitted compound is dry too. On a wet track, the fitted compound stays alone.
- **Dry, intermediate, wet and hardness**: the same rule as AdvancedIA, shared with its session on 16 November 2026 (`src/compounds.lua`): intermediate for the short name I or INT or a name containing *intermedia*; wet for W or a name containing *wet*, *rain* or *pluie*; hardness from the long name (hyper, ultra, extra soft, super soft, soft, medium, extra hard, super hard, hard), else from the short name, else Pirelli C1 to C6.
- **Wear of each compound**: the virtual km per lap measured in the race are on the same scale for every compound, so the wear rate you show on the fitted tyres applies to the others; only the curve changes.
- **Pace of each compound**: estimated from its grip compared with the fitted compound (same unit as the wear curves), converted with the lap-time sensitivity learnt on your laps, and capped at 5 % of the lap. Once you have two clean laps on a compound, its pace is measured instead. A compound you have never driven stays an estimate.
- **The search**: the number of stops, the stop laps and the order of the compounds together (for example soft–hard against medium–medium). With a single compound, the plan is the one of the previous versions, bit for bit (checked on 600 random races against Beta 2.1.1), apart from the fuel fix below.
- **F1 rule (compound change)**: counted exactly as AdvancedIA counts it: a mandatory stop only counts when the compound fitted at that stop differs from the one you arrive on. The plan finds the cheapest way to do it, stop by stop (a change made before the window does not count for the stop inside it). The engineer knows whether the rule applies from AdvancedIA's `AdvancedIA.tyres` key (AdvancedIA Beta 2.0.3 and later, contract v1: `v=1;rule=0|1;used=<short>,<short>|-;stamp=<s>`); with an older AdvancedIA, from AdvancedIA's compound notices. The dry compounds already run are written in the log.
- **With SetupLab**: SetupLab owns the compound of the pit preset (agreement of 12 November 2026, confirmed by the driver on 16 November). Its `pitc` becomes the compound of the next stint and the plan is optimised around it. When another compound would gain at least 3 s, the engineer only advises it, once per stint: *"It would be faster on the mediums. (M) That gains us about 4 seconds."* SetupLab does not react to it. `pitc` is the preset SetupLab set: a change made by hand in the pit menu is not seen.
- **Names on the radio**: soft, medium, hard, super soft, ultra soft, hyper soft, extra soft, extra hard, super hard, C1 to C6, intermediate and wet have their own clips; any other name is said *"the other compound"*. AC's short name is always written next to it.
- **What AC fits** is still what you choose in the pit menu: the engineer advises, and never changes the pit menu.

### Pit stops: a single reference

The stop lap is the one of the engineer's plan, computed inside AdvancedIA's regulatory window.

- **First laps.** The strategy overlay shows an estimated plan. Normal calls wait for two clean measured laps or three measured laps. An urgent fuel stop is possible earlier with a measured consumption and at most two laps of fuel. The spotter still announces a mandatory window when there is no suitable pit call.
- **Window opening**: *"The pit window is now open. Optimal lap: N."* (plan ready; otherwise the rule alone). It is information, not an order to pit.
- **Box.** An announced stop stays on its lap when only the estimated cost changes. A regulatory window shift can invalidate an order. The engineer then checks whether the stop is still necessary for fuel or allowed under neutralisation before changing the order.
- **Backmarkers**: a car ahead on track is only called a backmarker if AC's classification also puts it behind you (AC's lap counter can be one lap apart from one car to another).
- **Pit lane closed** (under neutralisation): no "box".
- **Strategy explained** (new in 1.3.0, setting **Strategy explained**, section **Strategy calls**): the engineer decides alone, there is no button, and says why.
  - **Undercut decided**: when the undercut on the car ahead pays and stopping this lap stays in the window, at most 3 laps before the optimal lap and within the gain plus half the tolerance of the best plan: *"We're going for the undercut. Box, box, this lap."* (gain written). The box is committed like any other (never "box this lap" then "box next lap"), and the pit plan published for AdvancedIA follows it. Otherwise *"Undercut is on."* as before.
  - **Overcut**: *"Car ahead is pitting. Stay out, we'll do the overcut."* when staying out pays.
  - **Cover**: the car behind pits and threatens the undercut: *"He's pitting, we cover. Box, box, this lap."* if stopping now stays in the window at the plan's cost; *"The car behind could try the undercut, push this lap!"* when the threat appears.
  - **Neutralisation**: *"Let's use the neutralisation. Box, box, this lap. That gains us about 12 seconds."*, or, once 5 s in, *"Stay out, a stop isn't worth it."* when a stop is still planned later and a stop this lap was worked out and found too costly (Beta 2.3.2: never said before that, so never followed by "Box, box" on the next lap).
  - **No more stops**: *"No more stops, we go to the end."* once, when the plan no longer needs the stop it had.
- **Mandatory stop.** A qualifying pit order covers the regulatory call. When the plan cannot cover it, the spotter keeps the end-of-window reminder. This includes a disabled engineer or disabled box calls.
- **Settings**: the window, the optimal lap and the "box" calls depend on the setting **Window and "box" on the radio** (section **Strategy calls**, tab **Strategy**) and on the Engineer role, even with the Spotter role off. Without a plan, the window opening and the end-of-window reminder come from the spotter, section **Flags and neutralisations**.

### Strategy rules

- **Mandatory stop**: counted the way AdvancedIA counts it, from the stops made inside its window. A stop for damage before the window opens does not clear it; after the window closes, nothing is due any more.
- **Window in laps**: converted from now, with AdvancedIA's race progress (leader's laps, or time in a timed race), so it is right for a driver a lap down and in a timed race too. The closing is taken with a 0.3-lap margin.
- **Solving in the middle of a lap**: the plan starts from the state at the start of the lap (fuel, km and age of the tyres), so the stop lap does not change between two crossings of the line (it used to give "box, box, this lap" a lap too early sometimes). Also solved again at the pit exit.
- **Fuel**: the same margin as the engineer (no plan that ends with 0.1 L while he asks you to save). At the first stop, the fuel left shortens the refuelling. Without consumption (AC setting, or a car without fuel), fuel limits nothing: no phantom stop.
- **Tyres already below the grip floor**: no more forced stop every lap, the degradation decides.
- **Under neutralisation**: only the stop made now gets the smaller lane loss.
- **Window call**: said again only when the optimal lap or the closing moves by two laps (the start of the window moves by itself once you are in it).
- **Learning**: a lap is only measured if it follows the previous one (app off or link lost: nothing recorded); lap 1 is never a clean lap; pit laps are used neither for the pace nor for fuel.
- **Session restart** or change of the car driven: everything starts from zero.

### Reactivity

An AdvancedIA decision is read, and its call starts, in the same game frame: the bridge, race control and the radio run in that order every frame.

- **Interruption**: a priority 1 call (side by side, SC, red flag, double yellow, negative delta, penalty, "Go", box this lap) cuts off any less urgent call in progress. A priority 2 call (green, yellow, slow car, slippery track, VSC ending, SC coming in, blue flag, clear) cuts off an information call; from Beta 2.3.2, a spotter priority 2 call also cuts off an engineer priority 2 call ("Box, box", damage), which is said again after. From 1.3.1, a side-by-side call (priority 1, about an instant) also cuts off a priority 1 call that is not one (a long red-flag message no longer swallows "car left"); the red flag is said again after. Safety calls (priorities 1 and 2) never wait for the short gap between two messages.
- **Resuming**: the call cut off is said again right after if it is still true (a gap, a green). A call about an instant (side by side, clear, lights, delta) never is: it would be wrong afterwards.
- **Withdrawal**: at the end of a neutralisation or a red flag, the delta, the VSC ending, the SC coming in and the stop advised under neutralisation are withdrawn, and cut off if they are being said. The green goes out at once.
  - AC's native green flag, which AdvancedIA sets a few seconds after its own green, is never called: it used to be a second *"Green flag"* about 4 s after the real one (seen in the CSP log of 4 November 2026). Likewise, an AdvancedIA penalty or disqualification, which it then applies through AC's native penalty, is called only once.
  - A short green is said for every yellow heard, even when two zones follow each other.
  - At the start, *"Lights are coming on"* is cut off by "Go".
  - When you leave a yellow zone, its call is withdrawn.
- **Delta**: "negative delta" from −0.05 s, so always before AdvancedIA's offence (judged below −0.5 s by default, at each mini sector). "Positive delta" only above +0.2 s after a negative one. Right at the edge of the delta, the spotter no longer speaks every 3 s. After 3 s above zero, the warning is re-armed: a new dip below zero is called again. At the end of the delta (neutralisation or double yellow over), a delta call still in progress is cut off.
- **Read at the source**: SC called then on track, lights, start and jump start of a standing start come from AdvancedIA's state in the same frame, not from its panel, which is rebuilt every 0.25 s. *"Safety car called"* when it joins the track, then *"deployed, catch the pack"* once it is there. A VSC ending or an SC coming in that a new incident cancels is withdrawn, and the neutralisation is called again.
- **Greens**: never during a neutralisation nor at the "Go" of a standing start; the short green at the end of a zone is said on the zone exit itself, even for two zones 2 s apart.
- **Side by side**: below 40 km/h (hairpin), the state is held (no "clear" while the car is there); a car in the pit lane is not called; "three wide" only if both sides are really occupied; a "clear" on one side does not erase the call of the other. "Clear" cuts off an information call, which is said again afterwards.
- **Once**: "last lap" once per session; a call replaced by a more serious one with the same key (single yellow turned double) is not said again; a "negative delta" left queued behind another urgent call is said again as soon as possible.
- **New AdvancedIA instance** (reloaded, updated): a new reference, no call drawn from a comparison with the old one (false penalty, false dry track).
- **Measured** frame by frame at 60 Hz with the real clip durations:
  - **FCY ending during a "negative delta"**: the green starts in the same frame;
  - **SC during an engineer message**: the SC is called in the same frame;
  - **car alongside during a gap call**: called 0.25 s after the overlap, then the gap is said again.

### Message pacing

So that you are never flooded with messages (tab **Radio & voice**, section **Message pacing**):

- **Information spaced out**: gaps, pace, fuel, weather and advice (priorities 4 and 5) wait at least 12 s after the previous one and 2 s of radio silence. Information that gets too old while waiting is dropped, and its delay is not used up (it can be said as soon as it is true again). From 1.3.1, spotter information (DRS, flash understood: true for a few seconds only) and a call replayed after an interruption only wait for the 2 s of silence. A call counts as heard only once said to the end (or after 0.5 s of voice).
- **No repetition**: the same engineer message is not said again within 180 s, more than a lap. The spotter is never concerned: a second slow car or a second backmarker is always called.
- **Once per state**: fuel short (said again only when half a lap more is missing), cold or hot tyres, hot brakes, bias, push or defend: said when the situation appears, not on every lap it lasts.
  - **Cold tyres**: said again only after a minute at temperature (tyres hovering around the threshold do not restart the call).
  - **Abnormal wear**: a tyre defect (flat spot, blisters, graining, puncture) lasting a second, once per set of tyres (a new set is seen when the virtual km go back, or after a pit stop the defect did not survive); a wear gap between the two tyres of an axle only once per session for the same side, since a track that wears one side more than the other would cause it again on every set.
  - **"Change compound"** (F1 rules): said once, when you cross the pit lane entry and head for your box, on any lap, while the mandatory stop is due. The reminders AdvancedIA gives at every approach to the entry are neither said nor written (its panel shows them). Only the start notice, *"Your pit strategy has the same compound…"*, is said in advance, to leave time to change the pit strategy: only once, at half of the first lap (the start stays quiet), and never if the strategy was fixed in between.
  - **A call cut off** by a more urgent one (side by side, flag): resumed only once, from the start; cut off again, it is dropped. From Beta 2.3.3, an engineer priority 2 call ("Box, box", damage) cut off by the spotter is said again up to twice.
- **Calm of the track** (Beta 2.3.3): race information and engineer calls of priority 3 and below wait 2 s after the end of every safety call, then until no car is alongside, being confirmed, coming up or within 5 m in the next lane, so they no longer start in the middle of a fight. A priority 3 call valid for at least 10 s still goes 2 s before it expires; calls about the nearby car (blue flag coming, place given back, backmarker, faster car behind) only wait for the end of the alert. Nothing is held during the formation lap or a rolling start.
- **Never delayed**: side by side, flags, neutralisations, penalties, box, and the gaps: said within 3 s of the line, otherwise not at all (a gap read late is wrong).
- **Measured**: over a simulated 10-lap race, one to two information calls per lap on average once the SC is over, and no text repeated within 150 s.

### Voices and radio

**Expressive race voices (optional, not included).** The app can play recorded takes placed in `sounds/race/<language>/<role>/` (MP3, one file per call, named after the call) instead of the voice pack for those calls. No take ships with the app, and the **Radio & voice** → **Voice** → **Expressive race voices** switch only appears when at least one take is installed. **Varied wording** also rotates several takes of a single line. Numbers, units and calls without a take always use the installed voice pack.

**Original bank.** The English clips are in `vox/EN`: 293 calls (alternative wordings included), 100 numbers (0 to 99; 100 to 999 are said with the *"hundred"* clip), 100 durations (0.0 to 9.9 s) and 61 positions (*"You're P1."* to *"You're P61."*). **Two voices** (Beta 2.0.0): the engineer speaks with a male voice, the spotter with a female voice. The spotter's own calls are recorded in the female voice in place; the calls both roles use, and the numbers, durations and positions, also have a female copy in `vox/EN/F`. 857 files.

**Language packs** (Beta 2.3.0): every other language is a pack, published in the [SpotterEngineer-Languages](https://github.com/VincentChevalier44/SpotterEngineer-Languages) repository (one release per language, `SpotterEngineer-<CODE>-<version>.zip` and its `.sha256`). A pack holds only data: `lang/<CODE>/pack.txt` (interface texts, radio phrases, number rules, voices used; a plain `key=value` text file, never code) and its clips in `vox/<CODE>/`. The app checks the digest and refuses any file outside these two folders. A pack text missing or not matching the English placeholders shows in English; a missing clip leaves the call written only. Each pack has its own version: when a newer one is published, the header offers to update the language in use. App updates never touch the packs. The copy of a pack into the app folder (and the removal of a language) starts when the car is stopped or the game is paused, then runs a few milliseconds per frame (from Beta 2.3.1; before, about 900 clips copied in one go froze the screen for about 5 seconds), with its progress in percent in the Languages row. A pack copy and an app update never overlap. Numbers 114 and 193 are unused. These numbers and bounds are defined once, in `src/catalog.lua`. The **Home** tab shows how many are present.

- **Agreement**: the unit follows the value said, by the rule of the language: for 1 only in English ("1 lap", "0.5 laps"), below 2 in French (« 0,5 tour », « 1,2 seconde »). A pack can give the word for "one" agreed with the unit (« une seconde », « una vuelta », « un giro », « in einer Runde »), said instead of the number 1, and its own clips for the hundreds (Spanish « cien », « ciento », « doscientos », German « hundert », « zweihundert »). The text written on the radio is built from the same clips as the voice: it says exactly what is heard ("1 lap", never "1.0 laps").
- **Punctuation**: when a sentence starts with a capital letter after a number or another sentence, a full stop separates them in writing (*"Gap ahead: 1.2 seconds. You're closing."*).
- **Radio effect.** Original clips use a 300–3,400 Hz band with midrange emphasis and light saturation.
- **Opening tone**: a short digital tone (two notes, 85 ms, then 45 ms of silence) comes before each transmission, so the driver is not startled. From 1.3.1, never before a priority 1 call (side by side, red flag, stopped car ahead: they start at once), nor before a transmission that follows the previous one by less than 1 s (*"Car left… still there… clear"* in one go). It never separates the clips of one sentence. A call resumed after an interruption is a new transmission, so it gets its tone again. Setting **Radio tone** (tab **Radio & voice**); the same sound is used for messages without a voice clip. File: `sounds/radio.wav`, rebuilt by `tools/generer_voix.py --force`.
- **Voices** (Beta 2.3.3 and packs 1.1.0): original voices made offline with Qwen3-TTS (Apache 2.0), designed from a description, no real person cloned. Each language has one engineer and one spotter, with a British accent in English. Each call is generated with its tone (calm, urgent, motivating, disappointed). Numbers are written out in words for the voice, and French, Italian and Spanish gaps are said without « virgule » (« deux secondes cinq »). Until Beta 2.3.2 and packs 1.0.x, the clips came from edge-tts (`en-US-GuyNeural` and `en-US-JennyNeural` in English; each pack names its own in `meta.voice` and `meta.femaleVoice`). Clips said only by the spotter are voiced by her in place; clips both roles say, and the numbers, durations and positions, have a female copy in `vox/<lang>/F/`. Clips 01 to 34 say exactly their original texts.
- **Original format.** MP3 VBR (LAME V9), 24 kHz mono, named `.wav` like the original clips. AC's audio engine (FMOD) recognises the format from the content, but this is to be confirmed in game.
  - The voice is kept up to 7 kHz, the band of "high definition" voice.
  - Silence before and after the voice is removed, so calls follow each other without a gap.
  - Internal pauses are brought down to 0.25 s, so the information follows without a blank.
- **Level**: each clip is lightly compressed, radio style, and brought to the same level, about −13.5 LUFS. A limiter, then a peak check after encoding, prevent any clipping.
- **Car sound during the radio**: the engine, transmission, tyres and wind of your car are lowered during each message (85 % by default, adjustable), then come back exactly to their level. It is a multiplier on the car itself, never saved by CSP: everything is normal at the next launch, whatever happens.
- **Volumes**: master (170 % by default), spotter and engineer (100 %), from 0 to 200 %. They are set in the **Radio & voice** tab. Above 100 % the sound may distort. If the voices stay covered, also lower the engine volume in AC's audio settings.
- **Drafting a clip**: the shipped voices are made with Qwen3-TTS, outside this repository. `python tools/generer_voix.py` drafts missing clips with edge-tts and applies the radio processing above; it makes the missing English clips (`--pack <pack folder>`: the clips of a language pack, in its `vox/` folder); `--force` redoes clips 35 and up, the numbers, durations, positions and the radio tone; `--tout` redoes everything, original clips 01 to 34 included; `--feminin` redoes only the spotter's female clips. It needs a connection, since edge-tts uses Microsoft Edge's speech service.
- **Composed calls**: calls are chains of clips. Gaps are read in one go: *"Gap ahead:"* then "9.3 seconds" in a single clip (singular below 2 s in French, « 1,5 seconde »), said 10 % faster. The sentence goes from 2.8 s in five clips to 1.9 s in two. The full list and the texts are in `vox/VOICE_CLIPS.md`.
- **Two original clips stay reserved, never said**: no. 12 (*"Black and white flag, track limits warning."*) and no. 20 (*"One more strike and you're disqualified"*, for track limits). Neither AC nor AdvancedIA gives the player's count of track-limit offences; saying them would claim a sanction that nothing proves. Cuts have their own clip (no. 93), and AdvancedIA's final warning its own (no. 125).
- **Varied wording and tone** (new in 1.3.0, setting **Varied wording**, tab **Radio & voice**): the most frequent calls have two to four wordings (*"Nice job."*, *"Great move, well done!"*, *"Nice one, keep it going!"*…), never the same one twice in a row. Each clip has a tone (calm, urgent, motivating, disappointed) chosen by the situation: urgent for hazards and emergencies, motivating for a place gained or an attack, disappointed but supportive for a place lost or damage, calm for managing a gap. The tone is in the wording and in the delivery: since Beta 2.3.3, each clip is spoken by the same voice with the matching emotion (until then, only the speed and pitch of edge-tts changed). The same instruction said with another wording still counts as a repeat (180 s).
- **A missing clip blocks nothing**: the call is then written on the overlay radio, preceded by the radio tone if it is set.
- **Your own voices**: every clip can be replaced by your own recording. The list of all clips, with their file names and texts, ships with the app in `vox/VOICE_CLIPS.md` (English) and with each language pack in `vox/<CODE>/VOICE_CLIPS.md`. With the game closed, put your file in place of the original under **exactly the same name** (keep the `.wav` name; WAV or MP3 content both play); the spotter's versions are in `F/`. Nothing else to set: the app picks them up at the next launch. An update of the app (English voices) or of a language pack puts the original clips back, so keep a copy of yours and copy them again afterwards.
- **Positions**: each pack gives the written text and the spoken text of the position clip. In French the spoken text is « Tu es Pé 7 », since « P7 » is easily misread by a speech engine; the written one stays « Tu es P7. »; Italian and Spanish say « Sei in posizione 7 », « Estás en posición 7 ».

### With SetupLab (optional)

SpotterEngineer needs AdvancedIA only. When [SetupLab](https://github.com/VincentChevalier44/SetupLab) is also installed (`apps/lua/SetupLab`), the engineer relays it; without SetupLab nothing of this appears, not even its settings section.

- **Trial laps** (practice and qualifying only, never in a race): SetupLab's own verdict on the version being tried, against the version it started from: *"The new setup is faster, by 0.3 seconds. Main change: aero."*, *"slower"*, or *"No clear difference with the new setup."* Nothing while SetupLab still waits for laps. The exact gap is written on the radio. The main change is the group of settings SetupLab expects the most from, not a measured cause. In qualifying the verdict waits for the pit entry, never on a flying lap.
- **New version ready**: *"New setup version ready, try it in the pits."*, once per version.
- **Fuel**: before the engineer has measured a lap, it starts from SetupLab's planned consumption for a race setup instead of AC's; its own measurement then takes over.
- Settings: Engineer tab, group **SetupLab**, shown only when SetupLab is installed. SetupLab publishes its state in the `SetupLab.state` key, read once its text belongs to the current session.

### With AILineStudio (optional)

The optional integration reads the original AILineStudio format. It expects `apps/lua/AILineStudio`, a manifest with `NAME=AILineStudio`, and published markers for the current track. A separate application with a similar name needs to implement this interface for the calls to work.

- **Calls**: *"Pit exit ahead."*, *"Blind corner ahead."*, *"Track merge ahead."* (a lane rejoining the racing line, other than the pit exit), *"Narrow section ahead."*, *"Caution point ahead."* (any other marker). The marker's note, if any, is written on the radio.
- **Once per session**: each marker is said about 6 s before you reach it (between 40 and 450 m). When the spotter has just spoken (in the last minute) or another marker was called less than 20 s before, it waits for a later lap, so a track full of markers is spread over several laps. After that, only when it is useful: *"Car coming out of the pits ahead."* when a car in the pit lane reaches the pit exit at the same time as you, or the blind corner or narrow section again when a stopped, spinning or wrong-way car is just after it.
- **Never** during the start, the first racing lap or a red flag, in the pit lane, below 40 km/h, or for the watched car.
- Only the markers of the track you are on are read: AILineStudio's `AILineStudio.markers` key, and its file `Documents/Assetto Corsa/AILineStudio/markers/<track>.ini` for the notes and for more than 16 markers. The session log says how many were read.
- Setting **AILineStudio markers** (on), Spotter tab, group **Traffic and position**.

## Settings overview

The settings window has seven tabs: **Home**, **Spotter**, **Engineer**, **Strategy**, **Radio & voice**, **Overlays** and **Diagnostics** (see [The settings window](#the-settings-window)). Each role tab has its role switch at the top of the left column, then its sections in groups.

### Settings reference

Defaults as shipped; ranges in brackets.

#### Header and Home tab

| Setting | Default | Notes |
|---|---|---|
| SpotterEngineer on | on | Off: no calls, overlays idle |
| Language | EN | EN or an installed language pack, voice and interface |
| Check for updates at launch | on | UPDATE block; on GitHub, once per launch |
| Spotter on, Engineer on, Pit strategy | on | The role tiles |

#### Spotter tab

Role switch **Spotter on** (traffic, position, race control). Group **Race control**:

| Section | Settings (default) |
|---|---|
| Flags and neutralisations (on) | Blue flags (on), VSC end countdown (on), AdvancedIA announcements on the radio (on) |
| Delta to keep (on) | — |
| DRS (**off**) | DRS by voice, on top of AdvancedIA's beep |
| Penalties (on) | Player penalties (on), Track limits (on), Rival penalties (on) |

Group **Traffic and position**:

| Section | Settings (default) |
|---|---|
| Side by side (on) | "Still there" (on), Swap left and right (off; only if sides are called the wrong way) |
| Traffic (on) | Backmarkers ahead (on), Faster traffic behind (on), Hazards ahead (on), Anticipation (on), Flash understood (on) |
| Emergencies (on) | — |
| Pit exit (on) | — |
| AILineStudio markers, only with AILineStudio installed (on) | — |
| Radio of the watched car (on) | When you are not driving, the spotter and engineer of the car the camera follows (after 2 s on it; one arrival briefing every 20 s at most when the camera hops from car to car); while you drive, only your own radio. Back on your radio, a pit lane closed or reopened, or a pit window opened meanwhile, is told |
| Gaps (on) | Live gaps (on), Gaps every … laps (2) [1–5], Gap decimals (1) [0–2], "Closing" threshold (s) (0.3) [0.1–1.5] |

#### Engineer tab

Role switch **Engineer on** (pace, fuel, tyres, strategy). Groups **Race**, **Car**, **Conditions**, and **SetupLab** when SetupLab is installed:

| Section | Settings (default) |
|---|---|
| Pace and calls (on) | Pace every … laps (3) [1–10], Push / hold (on), Position and advice (on), Live position (on), Laps and minutes left (on) |
| End-of-race debrief (on) | — |
| Fuel (on) | Reserve laps (1) [0–3], Fuel margin (L) (2.0) [0–5], Fuel effect (s/L) (0.03) [0.005–0.08] |
| Driving advice (on) | Reported loss (s) (0.15) [0.05–0.6], per mini sector over 3 laps |
| Tyres (on) | Cold tyres below optimum (°C) (15) [5–40], Overheating above (°C) (12) [4–40] |
| Brakes (on) | Very hot brakes (°C) (850) [400–1200], Front/rear gap (°C) (180) [60–400] |
| Damage (on) | — |
| Weather and grip (on) | — |
| Wind into braking (on) | Minimum wind (km/h) (15) [5–50] |
| SetupLab (on), only with SetupLab installed | Trial lap verdict (on), New version ready (on) |

#### Strategy tab

Role switch **Pit strategy** (window, optimal lap, traffic). Group **Model**:

| Section | Settings (default) |
|---|---|
| Current plan (always on) | Shows the plan: pit window, optimal lap, degradation, pit loss, rejoin and duels |
| Wear and pace (always on) | Compare compounds (on, from Beta 2.2.0), Window width (s) (2.0) [0.5–6], Minimum tyre grip (%) (94) [85–99], Wear vs track (/°C) (0.02) [0–0.06], Prior degradation (s/lap) (0.05) [0–0.5] |
| Stop and rejoin (always on) | Pit lane loss (s) (22) [8–60], before the first measurement; Out lap (s) (1.5) [0–6]; Rejoin traffic cost (s) (1.5) [0–5]; Stop under neutralisation (on); Loss under neutralisation (×) (0.55) [0.2–1] |

Group **Radio**:

| Section | Settings (default) |
|---|---|
| Strategy calls (on) | Window and "box" on the radio (on), Undercut / overcut (on), Strategy explained (on), Car ahead pitting (on) |

#### Radio and voice tab

Groups **Levels** and **Voice**:

| Section | Settings (default) |
|---|---|
| Volumes (always on) | Master volume (170 %) [0–200 %], Spotter volume (100 %) [0–200 %], Engineer volume (100 %) [0–200 %]; **Test the voice** |
| Car sound during radio (switch **Lower the car during the radio**, on) | Car sound during the radio (85 %) [10–100 %] |
| Languages (always on) | Each language: built in, installed (version), available; **Install**, **Update**, **Remove**, **Use**; **Check for packs**, **All packs on GitHub** |
| Voice (always on) | Radio tone (on), Varied wording (on), Expressive race voices (on; shown only when takes are installed), **Mute the radio** |
| Message pacing (always on) | Minimum gap between two information calls (s) (12) [0–60], Same message not repeated for (s) (180) [0–600; 0: off] |
| Radio log (always on) | Latest messages: spoken (green dot) or only written |

#### Overlays tab

Group **All overlays**:

| Section | Settings (default) |
|---|---|
| AC app desktops (always on) | Current desktop and overlays shown on each; **Copy this desktop to the others**, **Clear this desktop** |
| In-game editing (switch **In-game edit button**, on) | Button position X and Y (px) (AUTO: top centre); **Open in-game editing**, **Put the button back at the top centre** |
| Common settings (switch **Overlays shown**, on) | Click-through (on), Hide in replays (on), Hide in the pit lane (off), Radio lines (4) [1–8], Message duration (s) (10) [3–30]; **Lock all** / **Unlock all**, **Make backgrounds transparent** / **Restore backgrounds** |
| Keyboard shortcuts (on) | Ctrl+Alt+J, Ctrl+Alt+K, Ctrl+Alt+M |

Group **Each overlay**: **Spotter overlay**, **Engineer overlay**, **Strategy overlay**, each for the current desktop:

| Setting | Default | Range |
|---|---|---|
| Show the overlay | on | — |
| Locked | on | — |
| Horizontal position (px) | AUTO | AUTO, 0–16000 |
| Vertical position (px) | AUTO | AUTO, 0–9000 |
| Scale | 1.00 | 0.50–2.50 |
| Background | Solid | Solid, Ghost, Transparent |
| Background opacity | 0.88 | 0–1 |
| Content opacity | 1.00 | 0.30–1 |
| Decorative band | on | — |
| Header | on | — |

Buttons **Recenter** and **Reset**. A desktop never set up shows no overlay.

## Honest limitations

| Feature | Limit |
|---|---|
| Line and apex advice | No measured racing line: the advice covers the braking point, the minimum speed and the time per mini sector. |
| Aero damage | AC gives hits per zone, not the downforce lost: the call follows a hit, not an aerodynamic measurement. |
| Wind | CSP's wind projected onto the car's axis at the start of braking; the real effect depends on the car. |
| Rain expected | Estimated from CSP's weather transition towards rain. |
| Effect of temperatures on wear | Measured through the real wear, plus an adjustable projection (**Wear vs track**, applied to the track and to half of the air). |
| Left and right | If an installation showed them swapped: setting **Swap left and right**. |
| Tone of the voice | Optional recorded takes (not included) can give selected calls distinct performances. Other calls keep the delivery of the installed language pack. |
| Contacts and damage | AC gives a collision flag and hits per zone in km/h, not the real damage to the car: the report follows the rise of those values, and a light rub is not called. AC simulates no debris, so none is ever announced. |
| Hazards ahead | A slow car is left to AdvancedIA (white flag): a low speed judged here would be wrong in every hairpin. |
| Abnormal wear | A gap of more than 30 % between the virtual km of the two tyres of an axle (AC data). A track that wears one side more than the other can trigger it: said only once per session for the same side. The journal names the tyre and the defect behind each call. |
| Faster traffic behind | In practice and qualifying, a car is "arriving" when the time gap measured at the same place on the track (not metres or km/h, which change at every braking zone) shrinks by at least 0.1 s per second over 3 s (or 0.3 s per second over 1 s), and the gap would be gone within 15 s. Called under 2 s; the flying-lap call under 3 s, within 6 s of AdvancedIA's announcement, otherwise only written in the journal. When you are down to walking pace (spin, off), a car less than 150 m behind and at least 40 km/h faster is called at once. In a race, a car about to lap you is called under 2 s only when AdvancedIA's blue flags are not announced (setting **Blue flags**); otherwise the blue flag says it. Never under neutralisation, red flag or restart, and at most every 15 s. |

## What to check in your first session

Everything was tested outside the game, on a simulated CSP host. The in-app update restarts the app by itself; after a manual install (zip), restart Assetto Corsa, since CSP only rereads an app's manifest (window, overlays) when the game starts. Still to confirm in game:

1. **Left and right**: a car on your left must be called "car left". An automatic swap is built in, as well as the manual setting.
2. **Voices**: the MP3 clips named `.wav` must play in full, without being cut, and the composed sentences (gaps, pit window) must follow each other without a gap.
3. **Display**:
   - the Barlow and JetBrains Mono fonts are loaded;
   - the three overlays show in game (they are drawn by the app: only the settings window is in the apps bar);
   - the settings are kept from one session to the next.
4. **Link**: the chip switches to **Connected to AdvancedIA** when it runs, and to **AdvancedIA suspended · paused** in pause.
5. **Car sound**: it drops during the radio and comes back afterwards.
6. **Overlays**: moving the mouse while driving shows the **OVERLAYS** button; its panel opens, overlays can be dragged and resized, **Done** locks them; the shortcuts work. On an AZERTY keyboard, AltGr counts as Ctrl+Alt.
7. **Desktops**: with the **Next desktop** command, the overlays of desktop 1 disappear, desktop 2 is empty until it is set up, and the header of the settings window shows the right desktop.
8. **Level**: master volume at 170 % and car sound during the radio at 85 % by default (the driver's settings). If the voices stay covered, raise the volume up to 200 % and lower the car sound during the radio towards 40 to 60 %.
9. **First laps**: no strategy call (window, optimal lap, box, undercut, fuel to the stop) before two clean laps; the opening of the regulatory window is said without an optimal lap.
10. **F1 rules (AdvancedIA 1.49 and later)**: "change compound" at the pit lane entry (even outside the lap planned by the engineer), then "stop validated" or "stop not counted"; the compounds are written on the radio.
11. **Restart (AdvancedIA 1.50)**: "Restart position: N" after a red flag, "Take your place back" if a car classified behind you is ahead.
12. **Radio**: "car left" and the other safety calls start without the opening tone, at once; the other messages keep it; the radio effect stays intelligible at full throttle.
13. **Position**: "You're P5" only when your place changes, and "This is the last lap! You're P7…" only once.
14. **New in 1.3.0**: a stopped or spinning car is called several seconds before you reach it, with its side; "coming up on your left" only when a car really comes alongside; "contact" only for a real hit, then the damage report; after a spin, "car coming, wait" then "it's clear, go now"; a place gained on track is said at once; the wording changes from one call to the next.
15. **Repetitions**: after a race, no call said several times within a minute (check in the CSP log: `[LuaFMOD]` lines of the `vox` clips). Do not update the app during a race: CSP reloads it, and the states in progress are announced again.

## Session log

SpotterEngineer writes its session log to `Documents/Assetto Corsa/logs/SpotterEngineer.log`, like AdvancedIA: one file per game launch, the three previous ones kept (`SpotterEngineer.1.log` to `.3.log`), 2 MB at most per launch. Each line gives the date and time, the session time and the player's lap. The log lines are written in French. It records:

- the launch (version, main settings, number of clips, AdvancedIA and the bridge);
- every change of the link with AdvancedIA, and when the spotter and the engineer become active or go on standby (pause, replay, link);
- every session and every finished lap (time, place); the moment the pit plan becomes ready;
- every radio call: spoken or only written, cut off (resumed or dropped), expired without being said;
- every announcement received from AdvancedIA (kind, values, text);
- the errors of a module (the CSP log does not receive them);
- the updater's steps (check, download, install, roll back, recovery);
- in a race, a status point every 10 s: place, speed, cars within 30 m, car detected left or right, radio queue.

## Troubleshooting

**SpotterEngineer says nothing.** Look at the link chip in the header (see [Link states](#link-states)). It must read **Connected to AdvancedIA**. Also check that **SpotterEngineer on**, the role and the section concerned are switched on, and that the radio is not muted (**Radio muted** chip, **Ctrl+Alt+M**).

**The overlays do not appear.** A locked overlay only shows while AdvancedIA is connected. Check **Overlays shown** and **Show the overlay** for the current desktop (each desktop has its own overlays; a desktop never set up is empty), and **Ctrl+Alt+J**.

**The voices are covered by the engine.** Raise **Master volume** (up to 200 %), lower **Car sound during the radio** towards 40 to 60 %, or lower the engine volume in AC's audio settings.

**Left and right are swapped.** Tick **Swap left and right** (section **Side by side**).

**The update is refused.** Read the message in the UPDATE block (Diagnostics tab): *Update AdvancedIA first* means the new SpotterEngineer needs a newer AdvancedIA (see [Compatibility guard](#compatibility-guard)).

**A clip is missing.** The call is written on the overlay radio instead. The **Home** tab shows the clips present; reinstall the version (zip from the Releases page). From the repository, `python tools/generer_voix.py` makes the missing ones.

## Development and tests

`python tests/run.py` (Python and `lupa`) runs:

- the tests of the pure modules: strategy, timing, radio, side by side, coach, learning;
- the **real AdvancedIA bridge** wired to the link and the spotter;
- a **complete simulated race** on a simulated CSP host, with the real script, the settings window and the three overlays drawn.

The runner also checks that `src/bridge_layout.lua` is identical in both apps and that the applier hook-up printed in [docs/PONT_ACADVANCEDIA.md](docs/PONT_ACADVANCEDIA.md) matches the one installed in AdvancedIA, and it rewrites `vox/VOICE_CLIPS.md`.

`python tools/apercu_ui.py [folder]` (by default a folder in the temporary directory: nothing is written into the app) draws every page of the settings window and the three overlays as PNG images, in English, French, Italian and Spanish (the packs of the languages repository, next to this one). It records the app's real drawing operations, then replays them with the bundled fonts.

`python tools/package.py [output folder]` builds the release package `SpotterEngineer-<version>.zip` and its `SpotterEngineer-<version>.sha256` (in the system temporary folder by default: nothing is written into the app folder, which CSP reloads in game). The package holds only what the game loads plus the user notes, under `apps/lua/SpotterEngineer/`; it is then checked with the real `src/update.lua`, as the app will check it (safe paths, essential files, required modules, manifest version, file name, size, bridge compatible with the installed AdvancedIA).

`python tools/generer_voix.py` generates the voice clips (see [Voices and radio](#voices-and-radio)).

`python tools/langpack.py template|check|build` writes the English template of a new translation, checks a pack against the app (keys, placeholders, rules) and builds a pack's zip and `.sha256` (every expected clip present, nothing else).

Never change the app's files while the game is running: CSP reloads the app at once.

## Support

SpotterEngineer is a passion project, made in my spare time. It is free and will stay free, with every feature for everyone. If it makes your races more fun and you would like to help a little, you can support me on Patreon: **[WHK Racing](https://www.patreon.com/cw/WHKRacing)**. Reporting problems, sharing ideas or simply telling me you use it helps a lot too.

## Changelog, license and credits

- **Changelog:** [CHANGELOG.md](CHANGELOG.md), newest first. Compatibility with AdvancedIA: [COMPATIBILITY.md](COMPATIBILITY.md).
- **License:** MIT License, see [LICENSE](LICENSE).
- **Author:** Vincent Chevalier / LHK Informatique.
- **Credits:** built on the Custom Shaders Patch Lua SDK and on AdvancedIA's data bridge. Voices generated offline with Qwen3-TTS (Apache 2.0). Fonts Barlow, Barlow Condensed and JetBrains Mono (`fonts/`).

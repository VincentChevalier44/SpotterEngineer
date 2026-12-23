# Changelog

All notable changes to SpotterEngineer. Newest first. SpotterEngineer requires AdvancedIA: see [COMPATIBILITY.md](COMPATIBILITY.md).

## Beta 2.3.3 — 23 December 2026

### New voices

- Every voice is new: original voices made offline with Qwen3-TTS (Apache 2.0), designed from a description, no real person cloned. One engineer and one spotter per language, with a British accent in English. Each call is said with its own tone (calm, urgent, motivating, disappointed).
- French, Italian and Spanish gaps are said the way a race engineer says them, without « virgule »: « deux secondes cinq », « due secondi e cinque decimi », « dos segundos y cinco décimas ».
- The English voices come with the app. French, German, Italian and Spanish voices come with the 1.1.0 language packs: when you use one of them, the header shows **Update …**.

### Radio priorities

- Race information and engineer calls (priority 3 and below) wait for a calm moment on track: 2 s after the end of each safety call, then until no car is alongside, being confirmed, coming up or within 5 m in the next lane. They no longer start in the middle of a fight, only to be cut by a side-by-side call two or three times in a row.
- A priority 3 call valid for at least 10 s still goes 2 s before it expires, even in traffic. Calls about the nearby car (blue flag coming, place given back, backmarker, faster car behind) only wait for the end of the alert. Nothing is held during the formation lap or a rolling start.
- An engineer priority call ("Box, box", damage) cut off by the spotter is said again at most twice (until now it could be cut and said again as long as it was valid).
- Camera hops: an arrival briefing still waiting for a calm moment when the camera moves on no longer uses up the next one, so the next car watched gets its briefing.
- *"You're within a second"* and *"He's within a second behind"* are no longer cut mid-sentence when the gap hovers around one second: they stop only above 1.4 s.
- The session journal notes the calls said again after a cut and the calls stopped while being said.

### Hazards, track limits and yellow zones

- Hazards ahead are no longer repeated or cut off: a car stays the target until its call ends, other hazards within 100 m on the same side count as said, and a call is corrected only once, after 0.6 s, if the side it gave becomes wrong (a spin was called ten times in 2.5 s at Spa).
- No track-limit or rejoin calls while the AI drives your car (CSP's autopilot): it invalidates every lap, which gave false "track limits" calls.
- A double yellow zone that turns back to single is said only after 1 s, so a flickering zone is not called again and again.
- Stopped on track with no call yet: the first *"wait"* now says why, *"You're stopped on track, watch the traffic."*

### WHK AI LineStudio 2.0

- The line markers recognise WHK AI LineStudio 2.0 (folder `WHK_AILineStudio`, name "WHK AI LineStudio") as well as the former AILineStudio.
- Content Manager track layouts with spaces in their name (such as "AE NordTouristBTGB") get the same track key as in AdvancedIA and AI LineStudio.

### Icon

- New app icon: the official SpotterEngineer emblem.

## Beta 2.3.2 — 21 December 2026

### Review of 20 and 21 December

- Corrected alert order, stale messages, interrupted sessions, overlapping cars at different heights and a number of replay and spectator transitions.
- Updated fuel, tyre, mandatory stop and neutralisation decisions. A changed regulatory window can invalidate an earlier pit order.
- Fixed layout, language, desktop and settings issues. Protected pack changes and app updates against interrupted copies, late replies and incomplete data.
- Radio: a word or number that fails to play stops the sentence instead of skipping it. The message stays written on the radio, marked incomplete, and never counts as heard.
- Weather: a tyre crossover forecast that comes back after more than 30 s without data is confirmed again for 60 s before it is announced.
- Tyres: a compound named "All Terrain" is no longer taken for a rain tyre. Rain, Wet, Full Wet and Intermediate keep their type.
- Strategy: the first lap from the grid or out of the pits now counts in the tyre age (four laps gave an age of three). When the app starts with the car already running, the age is counted as before.
- Language packs: a single personal recording with a numbered name no longer offers the language for removal. An interrupted removal is restored even without the download API.
- Updates: the minimum AdvancedIA version in the manifest is checked as well as the bridge, before every copy. An interrupted update is not finished on restart if AdvancedIA changed its bridge in between: the previous version is put back.
- Voice: support for optional expressive race recordings in `sounds/race/<language>/<role>/` (not included with the app). The **Expressive race voices** switch in **Radio & voice** only appears when at least one recording is installed. The voice test buttons are labelled and give way to alerts.
- Offline regression tests in `tests/` (`python tests/run_local.py`, LuaJIT).

### German

- New language pack: **German** (Deutsch), interface texts and radio voices (edge-tts voices de-DE Conrad for the engineer and Katja for the spotter). Install it from **Radio & voice › Languages**. The pack also works with Beta 2.3.0 and 2.3.1.
- German in capitals in the interface: Ä Ö Ü, and ß shown as SS (the fonts have no capital ß).
- The language choice in the header keeps the same width with five languages or more: the buttons get a little narrower, so the update buttons next to them keep their room.

### Sharp, responsive settings window

- Text stays sharp at every window size: fonts are drawn at whole pixel sizes and on whole pixels, in the settings window and in the overlays at any size.
- New setting **Window text size** (0.50× to 1.50×, 0.85× by default, in **Radio & voice › Languages**). The new size applies when you release the slider.
- A narrower window shrinks everything in proportion (0.05 at a time, never under half size): the text stays sharp and the whole layout is kept. A wider window widens the columns; the text keeps its size.
- Texts are never shrunk to fit any more: a long button label goes on two lines, a long choice goes under its label, and a section name cut by "…" shows its full title as a tooltip.
- Smallest window: 480 × 390 px (was 560 × 420), the same for all the WHK Racing apps, so several windows fit side by side on triple screens.
- New installs: the window opens at 731 × 544 px and the overlays at 85 % of their size. Overlay sizes you already set are kept.
- Triple screens: overlays at their default place go to the middle screen (any screen wider than 2.5 times its height); positions you saved never move.

### Strategy of the watched AI

- Strategy overlay on an AI (camera): its real pit strategy, as AdvancedIA Beta 2.1.0 plans it. Next stop, mandatory stop included (no more "0 planned" in a race with a mandatory stop), its lap and whether it is the mandatory one; the race timeline with the rule's window; stops made and to come; mandatory stop due or done; fitted compound and the one planned at the stop; stint laps done out of planned; wear, wear per lap and stop threshold; risk.
- With an older AdvancedIA, the panel stays as before, but never shows "0 planned" when a rule requires a stop.

### Spotter safety

- "Clear" is never said once the car is back alongside: a "Car left" or "Car right" now removes a pending "Clear" (and "Coming up") for that side.
- Stopped on track: a second car arriving just after "Go now" gets its "Wait". Before, the call was refused in silence within 4 s of "Go now".
- Yellow flags, "Coming up on your left/right", "Clear", slow car and contact no longer wait for the end of an engineer's "Box, box" or damage report. They cut it, and the box call is said again after.
- No more "left, clear, left" when a car hangs at the edge of the zone, at your rear quarter or just under one car width to the side. "Clear" waits until there is daylight, or 1.5 s when the car is still close behind.
- A car closing much faster (a lunge, or you slowed after a mistake) gets its "Coming up" warning at least about one second before it is alongside. The warning zone now grows with the closing speed (Anticipation setting).

### Strategy

- A rival whose AdvancedIA plan has no stop left (it runs to the finish) no longer gives an undercut or overcut call, nor an undercut threat from behind: he will not answer a stop, and will not attack with one. A rival whose plan is unknown keeps the previous, careful reading.
- Safety car late in the lap: "Stay out" is now said only once a stop this lap has been worked out and found too costly. Before, it could be followed by "Box, box" on the next lap.
- The maximum stint time of the AdvancedIA profile is now part of the plan: no stint is planned longer than it, and the current stint counts the time already driven.
- The pit lane loss is no longer learnt from a stop whose reference lap, or the pit lane itself, was under a neutralisation. Those stops measured a loss far too small and pushed the plan to stop more often.
- A small fuel shortfall at the finish, inside the reserve lap and above the litre margin, is now saved with lift and coast rather than a stop: at most 5 % of the stint's fuel, and under 2 laps; beyond that, the plan stops. Before, about 1.5 laps of fuel short of the full margin cost a 29 s splash stop.
- The plan is ready on three seen laps only if they measured something: three laps behind an early safety car are no longer enough.
- No "push", "he's within reach" or gap to the target lap time while a fuel saving instruction is running.

### Watched car radio

- Camera hopping from car to car: one arrival briefing ("You are P10, gap ahead…") every 20 s at most, not one per car.
- A safety car already called or out is no longer said again on each camera hop, nor on the way back to your own radio: only a new neutralisation or a new phase is.
- Back on your own radio: a pit lane that closed or reopened meanwhile, or a pit window that opened, is now told.

### Updates and language packs

- Updating the pack of the language the radio speaks no longer mutes the radio during the copy: the radio speaks English for those seconds. Installing a language the radio does not speak yet never stops it.
- No app or pack copy while you are stopped on track after a spin, wrong way or stop (while the spotter tells you when to go). The grid, the pits and a stop after the episode still count as stops.
- The journal shows the app load time, step by step. Only English and the radio language are read at launch (each installed pack used to add eight folder reads).

## Beta 2.3.1 — 10 December 2026

### Language packs: no more freeze at the end of an install

- Installing a pack no longer freezes the screen. The copy into the app folder (about 900 voice clips) used to run in one go and froze the game for about 5 seconds. It now runs a few milliseconds per frame: it still starts when the car is stopped or the game is paused, then carries on even if you drive off. The Languages row shows its progress in percent, and **Cancel** is no longer offered once the copy has started.
- Removing a language works the same way, a little at a time.
- A pack copy and an app update never overlap: the app update waits for the end of a pack copy, and a pack copy never starts once the app's final copy has begun.
- Packs are unchanged (still 1.0.0).

### App updates: shorter pause at the stop

- The final copy of an app update now reads only the files that change, instead of comparing every file of the app twice. The pause at the stop is shorter. The app still restarts at the end, as before.
- This applies from the next update: the update **to** 2.3.1 is still run by the 2.3.0 updater.

## Beta 2.3.0 — 10 December 2026

### Language packs

- The app now ships in **English** only, and stays light. Every other language is a **language pack**: interface texts and radio voices (engineer and spotter), published in the [SpotterEngineer-Languages](https://github.com/VincentChevalier44/SpotterEngineer-Languages) repository. More languages can be added there over time.
- Available now: **French**, and two new languages, **Italian** and **Spanish** (edge-tts voices it-IT Diego and Isabella, es-ES Álvaro and Elvira).
- New section **Radio & voice › Languages**: every language with its state (built in, installed and its version, available), and the buttons **Install**, **Update**, **Remove** and **Use**; **Check for packs** and **All packs on GitHub**. The language choice in the header lists English and the installed packs.
- When the language in use has a pack to install or a newer pack, the header shows **Install …** or **Update …** next to the app's own update button. Like app updates, a pack downloads from anywhere, even while driving, and installs as soon as the car is stopped or the game is paused; no restart: the interface and the radio switch at once.
- The list of packs is read from GitHub with the check at launch (same setting, **Check for updates at launch**).
- Packs are data only (a text file and voice clips): the app checks the SHA-256 digest and refuses any file outside the pack's own folders. Any text a pack lacks shows in English; a missing clip leaves the call written only.
- Number rules come from each language: decimal separator, agreement, positions, hundreds. A pack can also give the word for "one" agreed with the unit: French now says « une seconde » and « une place » (it said « un seconde »), Spanish « una vuelta », Italian « un giro ».
- Italian and Spanish accents are shown in capitals in the interface (À È Ì Ò Ù Á Í Ó Ú Ñ).
- **Your own voices**: the list of every clip (file name and text) now ships with the app (`vox/VOICE_CLIPS.md`) and with each pack (`vox/<CODE>/VOICE_CLIPS.md`). Replace any clip with your own recording under exactly the same name, game closed; an update puts the original clips back, so keep a copy of yours.

### Upgrading from an earlier version

- **French players**: your language stays French and the header shows **Install Français**; until you click it, interface and radio are in English. The voices already in your folder are reused: only what changed is written.
- **English players**: the old French voices (`vox/FR`) are no longer used: remove them from **Radio & voice › Languages** (*Français* line, **Remove**), or delete the folder with the game closed.
- **Perfectly clean folder**: close the game, delete `apps/lua/SpotterEngineer`, install the 2.3.0 zip by hand, then install your language pack from the app. Settings are kept (stored elsewhere).

### Update from anywhere

- The **Update** button (header of the settings window, and the UPDATE block of the **Diagnostics** tab) is now active everywhere: on the grid, in the pits, on track, even while driving.
- The download, the SHA-256 check and the extraction run in the background. The final copy freezes the game for a few seconds, so it waits until the car is stopped anywhere (grid, pit box, pit lane, side of the track) for 2 seconds in a row, the game is paused, or you no longer drive (AI at the wheel, retired, replay). Meanwhile the header reads *Ready · when stopped*; **Cancel** still works.
- A short stop, such as a spin, never starts the copy.
- **Roll back** stays available only when stopped, as before.
- No more stutter around an update: the downloaded package is checked one step per frame (digest, content, modules, bridge), and the leftovers of the extracted package (about 1,770 files) are deleted a few at a time after the app restarts. Before, these took one frame of about 0.2 s and 0.5 s.
- The copy is done by the version already installed: the update **to** Beta 2.3.0 still needs a stop at your pit box or a pause. Click-anywhere works from the next update on.

## Beta 2.2.4 — 9 December 2026

### No rival pit call after the finish

- Once the race is finished for the leader (checkered flag, or finish behind the Safety Car), the engineer no longer announces a rival entering or leaving the pits. At that point the game sends some AIs back to their pit box, and AdvancedIA Beta 2.0.8 keeps them parked there: these cars made no pit stop.
- A car that has finished its own race is never announced either.
- Pit calls during the race do not change.

## Beta 2.2.3 — 6 December 2026

### Home tab on two columns

- The **Home** tab now has two columns: the link, the role tiles (two by two), the overlays button, the voice clips and the voice test on the left; the **WHK Racing** card on the right, at the top of the page, visible without scrolling.
- The **WHK Racing** card is much more compact than the Beta 2.2.2 section: logo and title, the short text, the two Patreon buttons and one line per app (AdvancedIA and SetupLab open their Overtake page). Same texts and same rules: nothing opens by itself.

## Beta 2.2.2 — 6 December 2026

### WHK Racing section on the Home tab

- The **WHK Racing** section moves to the very bottom of the **Home** tab, full width, after the voice clips. The **WHK Racing** tab of Beta 2.2.1 is gone: the settings window has seven tabs again.
- Same content and same rules: two links to the WHK Racing Patreon page, tiles opening the Overtake pages of AdvancedIA and SetupLab, nothing that opens by itself.

## Beta 2.2.1 — 6 December 2026

### WHK Racing tab

A new last tab of the settings window, **WHK Racing**, the same section as in the other WHK Racing apps, in SpotterEngineer's colours:

- The WHK Racing logo and motto, a short word on the apps being free, and two links to the WHK Racing Patreon page (*Support WHK Racing on Patreon*, *Join for free · Follow development*).
- *Discover our other applications*: AdvancedIA and SetupLab, each tile opening the app's Overtake page; SpotterEngineer's own tile is marked *This app*.
- Nothing opens by itself: no reminder, no pop-up, nothing in the overlays or while driving. Links open in the system browser only when clicked (https only).

## Beta 2.2.0 — 5 December 2026

### AILineStudio caution markers

When AILineStudio is installed (`apps/lua/AILineStudio`, the AI line editor of the suite), the spotter calls the caution markers you place along the track with it. Asked by the driver on 30 November 2026; contract agreed with AILineStudio's session.

- **Five kinds**: *"Pit exit ahead."*, *"Blind corner ahead."*, *"Track merge ahead."* (a lane rejoining the racing line, other than the pit exit), *"Narrow section ahead."*, *"Caution point ahead."* (other). The marker's note is written on the radio, never spoken.
- **When**: each marker once per session, about 6 s before it (between 40 and 450 m), never after you have passed it. It counts as said only once heard to the end. To keep the radio calm, a first call waits for a later lap when the spotter has spoken in the last minute or another marker was called less than 20 s before: a track full of markers is spread over several laps, never more than 4 spotter calls in a minute. After that, only when it is useful: *"Car coming out of the pits ahead."* when a car in the pit lane reaches the pit exit with you, or the blind corner or narrow section again when a stopped, spinning or wrong-way car is just after it (up to 300 m).
- **Never** during the start (formation lap, grid, lights, rolling-start call), the first racing lap, a red flag, in the pit lane, below 40 km/h, when reversing, or for the watched car.
- **Source**: AILineStudio's `AILineStudio.markers` key (16 markers at most), and the full list with the notes in `Documents/Assetto Corsa/AILineStudio/markers/<track>.ini`. Markers of another track are ignored. A new publication is read at once.
- **Suite channel**: SpotterEngineer answers AILineStudio's hello on `VC_SUITE_SYNC_V1` with its version (`type=ack`).
- Setting **AILineStudio markers** (on), Spotter tab, group **Traffic and position**, shown only when AILineStudio is installed. 6 new spotter clips (12 files). 10 new checks (392 in all), including a full race, the full start and the radio budget race with markers published.

### Compound strategy

The engineer now compares the car's compounds instead of assuming the fitted one for every stint (setting **Compare compounds**, group **Model**, on by default). Asked by the driver on 16 November 2026, after consulting AdvancedIA, SetupLab and SuperHUD.

- **Every new stint has a length and a compound.** The search picks the number of stops, the stop laps and the order of the compounds together (soft–hard against medium–medium, for example). Only dry compounds that are allowed and have a wear curve are compared, and only on a dry track with a dry compound fitted.
- **Wear** of each compound comes from its own `WEAR_CURVE`, with the virtual km per lap measured on your tyres (same scale for every compound).
- **Pace**: estimated from each compound's grip (`DX_REF`, `DY_REF`) against the fitted one, with the lap-time sensitivity learnt on your laps (capped at 5 % of the lap). It is measured once you have two clean laps on that compound.
- **F1 rule (compound change)**: taken into the search and counted as AdvancedIA counts it, stop by stop: a mandatory stop only counts when the compound changes at that stop. Whether the rule applies is read from AdvancedIA's new `AdvancedIA.tyres` key (AdvancedIA Beta 2.0.3); with an older AdvancedIA, from its compound notices.
- **With SetupLab**: the compound of its pit preset (`pitc`) stays the next stint's; the engineer only advises another compound when it gains at least 3 s, once per stint.
- **Radio**: *"We fit the hards. (H)"* after the pit window and after *"Box next lap."*; *"It would be faster on the mediums. (M) That gains us about 4 seconds."* for SetupLab's preset. 20 new engineer clips (soft to hyper soft, medium, hard, extra and super hard, C1 to C6, intermediate, wet, other compound, and the two lead-ins), 40 files.
- **Strategy overlay**: line **TYRES** (`M → H`), with the advice.
- **Pit plan**: `compound=<AC short name>` in `SpotterEngineer.pitplan` when the plan picks compounds (contract v1 unchanged; AdvancedIA ignores it, SuperHUD Beta 2.0.5 shows it). `-` otherwise.
- **Same classification as AdvancedIA** (dry, intermediate, wet, hardness), shared with its session: `src/compounds.lua`.
- **Pace learnt per compound**: each lap is judged on its own compound's wear curve, and the lap-time sensitivity is measured inside each compound, so a compound change does not bias it.
- With a single compound, the plan is the previous one, bit for bit (600 random races compared with Beta 2.1.1), apart from the fix below. 14 new checks (309 in all), including full simulated races with the F1 rule, without it, with SetupLab's preset, and with AC's tyre names (an illegal compound never planned).

### Fixed

- **Positions without the safety car**: AC ranks AdvancedIA's safety car like any car on the grid, sometimes ahead of you. A player saw "Finished P23 of 22" on 3 December. The app now renumbers the places every frame without it, using the same rule as AdvancedIA 2.0.7: each car ranked behind the safety car moves up one place, and the safety car has no place. This fixes "You are P5", the cars ahead and behind, the gap to the leader and the debrief, which never counts the safety car as an overtake either. The places AdvancedIA publishes (grid, finish, corrected) are used as they are: from AdvancedIA Beta 2.0.7.1, they leave the safety car out too.

- **Strategy summary in the settings**: once a "box" is called, it shows the lap of that box, like the Strategy overlay. It no longer shows the optimal lap recalculated beside it.

- **Watched-car Strategy panel**: its background is sized from the current content. When the call banner, a penalty or a failure appeared, the background used to keep the previous frame's height.

- **Strategy with too much fuel on board**: a stop never removes fuel, but the plan assumed the stint after the first stop started with only the fuel it needed. With a full tank on a short race, it could advise an early stop to "lighten" the car. The fuel left at the first stop now weighs on the next stint. In 56 of 600 random races, the stop laps change; only this fix changes them (without it, all 600 plans are identical).

- **Watched-car radio before the start**: switching the camera to another car during the formation lap said "You are P1", "You are P11"… at each switch. On arrival on a watched car, nothing is said now on the grid, at the lights, during the formation lap or the rolling-start call, at the green or under a red flag; under a safety car, only its position (no gaps). Lap gaps are never said on the grid or at the lights.

- **Formation lap counted by AC**: AdvancedIA's formation lap is lap 1 for AC (and for AdvancedIA's LAP banner), so every "not on the first lap" rule of the app came one lap early: gaps said on the line just after the lights or the green, "car coming fast" during the first racing lap, the position call after one racing lap instead of two, the standing-start lap taken as a clean lap for the pace model. The app now counts the laps used by the start (formation laps, plus one per aborted start) and applies these rules to racing laps only. Lap numbers, laps left and the pit plan still use AC's count, like AdvancedIA.

- **Side calls during the formation lap**: as during the rolling-start call, only the first "car left / right" on each side is said; no "still there" or "clear" while the field weaves and forms two columns.

**Adversarial review of the whole app (16 November 2026)**, in three rounds, with a test for each fix (379 checks in all):

- **Strategy**
  - When a mandatory stop can no longer be made, the plan is no longer dropped: fuel and tyre stops stay planned and called, and the Strategy overlay header says the mandatory stop is impossible. "No more stops" is not said then.
  - A compound with a single axle curve no longer borrows the other axle from the fitted compound. A cooling track no longer makes projected wear go backwards.
  - The rejoin position and the pit loss use the plan's own stop.
  - A rival whose planned stop is already past counts as unknown in undercut and overcut.
  - The solver is about four times faster with several compounds and the F1 rule, with the same plans.
- **Engineer radio**
  - Under a neutralisation, "Box this lap" is never followed by a contradictory "Box next lap".
  - "Stay out, overcut" is never said on the lap you box.
  - Once a box is called, it is kept: called, published and marked done even if the plan is redone. The compound said with "Box next lap" is the one published until the stop.
  - "The car behind is pitting" and its rejoin call now work with the default settings.
  - The tyre plan is no longer repeated every lap by a hesitating plan.
- **Radio queue**: a call cut by a side-by-side call (box this lap, red flag) is now heard to the end instead of being dropped. The spotter's last-lap "attack" call is in the spotter's voice (2 new files, 1702 in all).
- **Spotter**
  - After the watched-car radio or AdvancedIA suspended for a while, nothing stale is said: no late rival penalty, no "car behind retired", no "you're clear" for a car long gone. A game hitch is never taken for such an absence.
  - The blue-flag advice is no longer repeated after another panel, and a track-limit warning is no longer repeated after a missing frame.
- **Robustness**
  - An error in SuperHUD, SetupLab, side or timing data no longer silences the spotter and the engineer.
  - The AdvancedIA keys are not aged by the time the app waited.
  - An unreadable SetupLab state counts as unknown. A frozen AdvancedIA heartbeat is never taken for a live one.
- **Updater**
  - A failed promotion never deletes the only copy of the previous version, and the automatic rollback can always find it. It never restores an old backup made for another version.
  - An AdvancedIA without a bridge is reported as too old, not missing.
- **Overlays**
  - The Engineer panel has its exact height (camera on another car, radio lines).
  - The cost chart stops at the last possible stop lap.
  - The Strategy page of the settings shows the same values as the overlay.
  - "1:60.000" and "-0.0" are no longer printed.

### Other

- App icon: the helmet now reads « SpotterEngineer » (`icon_v2.png`, from the retouched `docs/icon-512.png`). It has a new file name, so an in-game update never has to replace an image the game holds open. The old `icon.png` is no longer used.

## Beta 2.1.1 — 16 November 2026

### Changed: the app is now called SpotterEngineer
- New name everywhere: folder `apps/lua/SpotterEngineer`, files, windows, log (`SpotterEngineer.log`), package (`SpotterEngineer-<version>.zip`), GitHub repository and user guide.
- Install by hand (the Update button cannot move the app to a new folder), then delete the old `apps/lua/SpotterEnginer` folder. Settings are taken over at the first launch; the Home tab warns while the old folder is still there.
- The pit plan and strategy keys are published under both names (`SpotterEngineer.*` and the old `SpotterEnginer.*`) for the companion apps. Requires AdvancedIA Beta 2.0.2, which recognises the new folder.

### Added: new radio calls
- Spotter: **"Limiter, limiter!"** when you are still too fast one second into the pit lane; **"Pit lane is open again"**; **"Give the place back now, or it's a penalty!"** in the last 5 seconds to give a place back; AdvancedIA's official track-limits warnings, **"Track limits, warning 2 of 3"** then **"Last warning!"** (instead of the plain cut call); the car directly ahead or behind **retiring**.
- Engineer: **"Only 10 / 5 / 2 laps"** (or minutes in a timed race; new setting **Laps and minutes left**, never under a neutralisation); your **time penalty** when AdvancedIA adds it, and at 5 laps to go and on the last lap the **gap you need** on the car behind when it is smaller than the penalty; **"We missed the box"**; the **car behind pitting**, then where it rejoins (ahead or behind you, with the gap); the **fastest lap of the race**.
- Phrase variants asked with a tone now also include the neutral wording.

### Fixed: "Hide in replays" works
- Turned off, the overlays now stay on screen during a replay with the last state AdvancedIA published. Before, they were always hidden in replays.

### Fixed: full review of the app
- Watched-car radio: switching the camera from one car to another no longer falls back to your own radio for 2 s (the Safety Car was called twice); formation laps and rolling starts are read correctly for the watched car; what it says no longer silences or re-arms your own calls when you drive again; it follows your **Varied phrasing**, **Tyres** and **Brakes** settings.
- The Spotter overlay shows the watched car's sides and gaps while its radio speaks, never your frozen ones; its last radio line is no longer cut at the bottom.
- Timed races: the lap count now follows the leader, so a driver a few seconds behind him no longer gets one lap too few (fuel, last lap, plan).
- A rival entering the pit lane for a drive-through, or cutting the pit entry for a moment, is no longer taken for a pit stop ("cover, box").
- No pit plan is published to the other apps after the finish; the chequered flag is not said again after the app reloads past the line; rival penalties are ignored while your position is unknown.
- Settings: an unreadable settings file is no longer overwritten with the defaults (logged instead); **Reset all** respects an unreadable desktop; **Restore backgrounds** no longer turns the accent bar back on; the desktop tag is no longer shown on settings common to all desktops; on a CSP build without desktops, the overlays use desktop 1 instead of staying hidden.
- Header: the version reads "Beta 2.0.0", not "vBeta 2.0.0"; the "up to date" time follows each new check.

### Changed: a lighter home page
- The volumes and the **Car sound during the radio** settings are no longer on the home page; they stay in the **Radio** tab.

### Changed: same fuel margin and tyre thresholds as SuperHUD
- Fuel: the engineer now keeps one reserve lap plus 2 L, the margin SuperHUD and SetupLab use, so the three apps agree on "short" and "enough". New setting **Reserve laps** (1), and **Fuel margin** now defaults to 2 L. A margin left at the old default of 1 L becomes 2 L with one reserve lap; a margin you set yourself is kept, with no reserve lap added on top.
- Engineer overlay: tyre defects are shown at the radio's thresholds (flat spot above 0.2, blisters above 0.35, graining above 0.35 only on a tyre warm for 60 s), as in SuperHUD. Before, the overlay used 0.3 for all three.

## Beta 2.0.0 — 14 November 2026

SpotterEngineer moves to Beta 2.0.0 together with AdvancedIA Beta 2.0.0: same bridge (v2), released the same day.

**Requires AdvancedIA Beta 2.0.0 or later (bridge v2).** Earlier AdvancedIA versions are refused by the update, which asks to update AdvancedIA first. Publish AdvancedIA Beta 2.0.0 first. SetupLab is optional.

### Changed: bridge v2 (AdvancedIA Beta 2.0.0)
- The bridge moves to version 2, under the new shared-memory key `ACAdvancedIA.Bridge.Data.v2`, with the layout copied byte for byte from AdvancedIA. New fields:
  - per car: `retired` (AI retired after being recovered to its pit box) and `lastReason` (reason of its last penalty);
  - global: `trackWarnings` and `serveLaps`.
- When the camera watches a retired AI car, the Strategy overlay shows RETIRED. It also shows that car's last penalty with its reason.

### New: the engineer relays SetupLab (optional)
- When SetupLab is installed, the engineer gives SetupLab's verdict on its trial laps in practice and qualifying: faster or slower with the gap and the main setting changed, or no clear difference. It says nothing while SetupLab still waits for laps, never in a race, and in qualifying only at the pit entry. It also says when a new setup version is ready to try in the pits.
- Before its first fuel measurement, the engineer starts from SetupLab's planned consumption (race setup) instead of AC's.
- Needs SetupLab 1.5.12 or later (key `SetupLab.state`). Without SetupLab nothing changes: the SetupLab section only shows in the Engineer tab when SetupLab is installed.

### New: with SuperHUD (optional)
- When SuperHUD 1.9.6 or later is installed, the spotter leaves the side by side calls to SuperHUD's sound radar while its alerts are on, and takes them back within 3 s when they stop. The overlays in automatic position no longer cover SuperHUD's blocks on the same desktop; overlays you placed yourself never move. Two settings, shown only with SuperHUD installed. Without SuperHUD nothing changes.

### New: VSC end countdown
- When AdvancedIA ends a VSC, the spotter still says "VSC ending in 10 seconds". It then counts down the last seconds, "3, 2, 1", and says "Go, go, go!" at the restart instead of the full green flag call. Setting **VSC end countdown** (on), group **Flags and neutralisations**.

### Fixed
- With AdvancedIA Beta 2.0.0 (F1 rules), a mandatory stop made under a VSC, an FCY or a Safety Car before the window opens counts. The engineer now drops that stop from its plan and its reminders at once. Before, it kept planning the stop until the window opened. Older AdvancedIA versions keep the old behaviour.
- With AdvancedIA Beta 2.0.0, a lifted mandatory stop is called with its reason, taken from AdvancedIA's announcement: wet race, race too short ("Race too short, no mandatory stop") or sprint race of 100 km or less ("Sprint race, no mandatory stop", AdvancedIA Beta 2.0.0, only when no mandatory stop is set in AdvancedIA: a stop you set is never called lifted for a sprint). Before, every lifted stop was called a wet race. The engineer plans with the pit window AdvancedIA publishes, which it shortens in short races so that it closes before the last lap.

### New: a female voice for the spotter
- The spotter now speaks with a female voice (Denise in French, Jenny in English) and the engineer keeps his male voice, so you know at once who is talking. The spotter's own calls are recorded again in place; the calls both roles use, and the numbers, durations and positions, get a female copy in `vox/<language>/F/`. If a female file is missing, the male one is played, never silence.

### New: radio of the watched car
- Setting **Radio of the watched car** (on), group **Traffic**. When you are not driving (retired, AI at the wheel, car stopped in the pit lane or in the box for more than 10 s, for example after a back-to-the-pits penalty) and the camera has followed another car for 2 s, you hear that car's radio:
  - its spotter: side by side, gaps, position, and the flags that concern everyone (SC, VSC, FCY, red flag, restart);
  - its engineer: AdvancedIA's call to the pits for that car, tyres too hot or too cold, hot brakes.
- Never while you drive: you hear only your own radio. A normal pit stop does not count as parked.
- Nothing about your car is said on that radio: no delta, penalties, blue flags or your engineer's plan. Each written line starts with the car's name and CAMERA.
- The radio queue is emptied at each camera change. Back at the wheel, nothing that changed in the meantime is repeated.
- Nothing is said after the chequered flag, because AdvancedIA suspends its bridge there.

### New: overlays redone like SuperHUD
- **Engineer and Strategy follow the camera** (setting **Follow the camera**, on, kept per desktop), as SuperHUD does. When the camera watches another car, its name and a CAMERA tag head both overlays.
  - Engineer shows that car's fuel, consumption measured lap after lap, tyres, brakes, damage and pace.
  - Strategy shows the plan AdvancedIA publishes for that car: stops made and planned, next stop, reason, limit, stint, failure, call to the pits.
  - Online, a car without physics data shows "Partial data" instead of zeros.
  - The radio always stays about your car.
- **Engineer**: tyre cards with core temperature, inner, middle and outer surface, life, kilometres and defects (graining, blisters, flat spot, puncture); tyre age; damage when there is some; average of the last three laps and best lap.
- **Strategy**: a race timeline with the laps done, the window, the planned stop lap and the current lap.
- **Look**: Racing 26 panel with the top-right corner cut, accent bar on the left (the **Accent** setting now draws this bar instead of the top band), small title with the race state on the right over a rule, in the app's violet.
- **Move and resize**: size from 0.35x to 4x (was 0.5x to 2.5x); the handles keep a fixed size on screen, so they can still be grabbed at small sizes; two-stroke corner handle and top accent rule while unlocked; size in pixels shown while resizing.
- **Home page**: one button locks or unlocks all overlays, as in SuperHUD, with the state shown next to it.
- **Accent bar**: hidden by default, as in SuperHUD. Saved settings are converted once, on every desktop. Turn the **Accent** setting on again to show it.
- **Settings window in game**: a small cross next to the main switch closes it, as in SuperHUD. The overlays stay on screen and the apps taskbar opens the window again.

### New: settings window in game
- The settings are now also in the CSP apps taskbar while driving, in a window named **SpotterEngineer - Config**, as SuperHUD does. The **SpotterEngineer** window stays in the pits and pause menu.
- On each app desktop, the in-game window keeps its own state: open or closed, position and size. On a desktop never used, it starts closed.
- Each window reads the current desktop before it draws. Before, an overlay setting changed right after switching desktops could be saved to the desktop you had just left.
- When CSP cannot tell the current desktop, overlays are suspended and their settings refused, as in SuperHUD, so another desktop is never changed. Before, desktop 1 was used. Voice settings still change.

### New: AdvancedIA Beta 2.0.0 calls
- Warning yellow (AdvancedIA Beta 2.0.0), a slow car held on the edge of the track: "Warning yellow, slow car on the edge of the track. Take care, overtaking allowed." It is never called a no-overtaking yellow.
- Aborted start (AdvancedIA Beta 2.0.0), after an incident on the grid or during the lights: "Start aborted, one more lap", then a new standing start or a rolling start. A start lights call still waiting is dropped.

## 1.3.8 — 12 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged. Tested with AdvancedIA Beta 1.62.

### Fixed: pit window calls while the car sits in the pits
- After retiring and leaving the car in the pit box, "The pit window is open" and later "The pit window closes soon, time to come in" were still said. No pit window call is made in the pit lane any more. A window that opens while you are in the pits is announced when you leave them if a stop is still due, never if the stop was made meanwhile.

## 1.3.7 — 12 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged. From the driver's logs of 12 November.

### Fixed: "Abnormal tyre wear" after every pit stop
- AC makes a brand-new tyre grain while it is still cold, and the graining goes as it warms up. The engineer took it for abnormal wear: all eight calls of the day were graining just above the threshold on tyres with almost no distance, 40 to 60 s after leaving the pits. Graining now only counts once the tyre has been at temperature for a minute; flat spots, blisters and punctures are unchanged.

### Fixed: "The car ahead is pitting" on the grid
- When a race starts, AC moves the cars into place and one passed through the pit lane: the call was made on the grid. It is never made before the start.

### One reset per new session
- At each new session the laps of the previous one fell back to zero a second or two later, which was taken for a restart and reset everything a second time.

## 1.3.6 — 12 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged.

### Quiet side-by-side calls during the rolling start call
- With AdvancedIA's *Realistic starts* and a rolling start, the field forms two staggered columns during the rolling start call, and the car of the other column is often half alongside. The spotter now says the first *"Car left"* / *"Car right"* of each side while the queue forms, then neither *"Still there"* nor *"Clear"* until the green; side-by-side calls are back to normal at the green. Checked against AdvancedIA Beta 1.62.

## 1.3.5 — 11 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged. The new calls need AdvancedIA Beta 1.61 with its settings switched on; without them nothing changes. Checked against the frozen bridge contract of AdvancedIA Beta 1.61.

### Blue flag in two stages and faster class (AdvancedIA *Nuanced lapped cars and classes*)
- With that AdvancedIA setting on, the spotter first says *"Faster car closing in, get ready to let it through."*, then the usual blue flag when AdvancedIA gives the order (the first call is withdrawn if it is still waiting). The first blue flag of a session is still the plain one: SpotterEngineer only trusts the setting once it has seen it working. A faster class on the same lap has its own call, *"Faster class behind, hold your line and let it through."*, and the spotter's own *"faster traffic"* call stays quiet for that car.
- Without the setting (or with AdvancedIA's native blue flag) the blue flag is said as before.

### Live weather (AdvancedIA *Live weather*)
- With that AdvancedIA setting on, the engineer announces the tyre crossover ahead of time: *"Rain tyres in 9 minutes"*, *"Back to slicks in 5 minutes"*, at 10, 5 and 2 minutes, once per crossover. It waits until the trend has held for a minute (at the start of a sudden shower the estimate is wrong), says nothing again when the trend wavers, and never once the bridge already says the track is wet or dry. *"Rain expected in N minutes"* keeps SpotterEngineer's own estimate.

### Never stale values
- AdvancedIA keeps the last text of these keys when its setting is off. SpotterEngineer only uses a key once its text has changed during the current session, and ignores it again when it stops changing (2.5 s for the blue flag, 30 s for the weather).

## 1.3.4 — 11 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged. Needed for the formation lap and rolling start option of AdvancedIA Beta 1.60.

### Formation lap and rolling start (AdvancedIA Beta 1.60, option off by default)
- AdvancedIA neutralises the race during its formation lap. 1.3.3 would have said *"Race resumes under full course yellow"*; the spotter now says the formation lap (*"…get back to your grid slot"* before a standing start, *"…hold your place in the queue, it's a rolling start"* before a rolling one, new clip), the rolling start call with the car to follow written on the radio, and *"Go, go, go!"* at the green. No full course yellow, restart or green flag call during that phase, and no "stopped car" or "you are stopped" call either. A formation lap abandoned on a major incident is said as a full course yellow, once.
- Checked against the bridge of AdvancedIA Beta 1.60 (same format).

### Strategy duel published for AdvancedIA
- The engineer's undercut / overcut verdict is published for AdvancedIA's display (key `SpotterEngineer.strategy`, contract v1: mode, rival, gain, stop lap), with the same switches as the calls. See the README.

## 1.3.3 — 11 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged.

### Fixed: "You're facing the wrong way!" while reversing
- From AdvancedIA Beta 1.59 on, the bridge really publishes its "wrong way" state (it was always off before). It means "the car goes backwards along the lap", which is also true when you reverse out of a wall with the nose pointing the right way. The spotter no longer says *"You're facing the wrong way! Turn around when it's clear."* while your car moves backwards; a car really driven against the track is still called.
- Checked against the bridge of AdvancedIA Beta 1.59: same format, and the spin and off-track readings need no change.

## 1.3.2 — 10 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged. Second full adversarial review: every finding fixed, each with its test (222 checks).

### Strategy and engineer
- **Pit window one lap too early.** AdvancedIA opens the mandatory window on the leader's whole laps; the engineer rounded after subtracting your gap to the leader, and could call you in on a lap where the stop did not count (20 laps, window at 42 %, half a lap behind: lap 8 instead of 9). Timed races and CSP windows now count the part of the lap already driven.
- **Timed race with an extra lap**: the last lap is no longer counted as "2 laps left" (wrong *"lift and coast"*, even *"box this lap"* on the last lap).
- A *"box"* you did not follow no longer stays engaged when the plan has no stop left: fuel calls come back, *"no more stops"* is said, and the pit plan published for AdvancedIA no longer shows a lap already gone.
- The pit plan published for AdvancedIA says `boxnow` only on the stop lap (it stayed `boxnow` for a future lap during a whole neutralisation), and keeps `done` when the line is crossed in the pit lane.
- Strategy switched off during a race: the old plan is forgotten. Without a plan, fuel calls work in timed races too.
- The pit window is no longer announced again each lap when the optimal lap wavers between two values.
- Undercut and threat are never computed against a car already in the pit lane. Two mandatory stops are both counted once the window is open. No phantom tyre stop with tyre wear off. *"Rain expected in…"* is said once per step, not up to four times. The pit lane loss ignores partial passages.
- **"Abnormal tyre wear" after an app reload**: what was already said (wear, pit window, debrief, *"no more stops"*, calls just heard) survives a hot reload of the app within the session.

### Spotter
- **Stopped on track** (out of fuel, parked): *"Car coming, wait!"* at most twice per episode, and none after 30 s.
- Gaps and overtakes are no longer wrong on tracks whose timing line is not at the start of the lap spline.
- A spin is only called when the yaw cannot be explained by the corner (no false spin in a kart hairpin). The left/right auto-swap ignores samples taken driving the wrong way.
- After a neutralisation: no *"within a second"* or *"you're closing"* from the bunched queue. No stale gap after a rival's stop. No late *"clear"* after standing still. *"Careful rejoining"* only for a car clearly faster than you. No *"no damage"* after going back to the pits. The pit exit is learnt from real stops only. A VSC escalated to Safety Car says *"Safety car called"*. Point-to-point tracks are no longer treated as loops.

### Radio and interface
- **Strategy overlay error** when a called stop disappeared from the plan (the in-game overlay editor vanished with it): fixed, and the editor is drawn even if an overlay fails.
- The radio no longer talks through the pause menu or a replay: the sentence in progress ends, the queue is dropped, and the radio delays stop running while the game is paused.
- **Numbers from 100 to 999 are spoken** (new *"hundred"* clip): pit window and optimal lap in races of more than 99 laps were only written.
- A restart of the race during the first lap is detected (everything starts from zero, the debrief no longer keeps the overtakes of the aborted start).
- The same figure is no longer repeated lap after lap when its spoken value has not changed. An engineer information that waits for its turn is no longer dropped.
- *Test the voice* works without AdvancedIA. A role switched off or a language change drops its queued calls. Settings changed just before the app unloads are saved. Overlay positions go up to 16000 × 9000 px (triple 4K screens). The **OVERLAYS** button no longer shows on every mouse move when you steer with the mouse. The "missing clips" warning counts catalogue clips only.
- Lighter frames: overlay texts are rebuilt only when the displayed value changes, no table or text allocated per frame in the overlays, the engineer, the strategist and the updater; unused kit widgets and texts removed.

### Updater and tools
- **Roll back** is only offered when the kept version was saved from under the version now installed (after a manual install over it, rolling back mixed two versions).
- The app loads even when the update modules are unreadable (the fallback itself failed).
- The status published for AdvancedIA is no longer stale after a successful update or when no release exists; a refused roll back no longer shows as an incompatible update.
- The bridge guard is checked again at the moment of the copy. Unreadable files are never taken for identical ones. Stricter package paths (Windows reserved names, trailing dots, case duplicates) and exact download address. The package comparison is spread over several frames. Preloaded clips are released before the files are copied. GitHub is not asked again at each app reload.
- `tools/sync_repo.py` refuses a folder that is not the SpotterEngineer repository, never removes `.git*`, `.github/` or the files listed in `.syncrepo-keep`, and has `--dry-run`. `tools/package.py` compiles every Lua file of the package and refuses a package above 80 % of the size limit known to installed versions. `tools/generer_voix.py` writes each clip atomically.

## 1.3.1 — 10 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged.

### Fixed: "Big hit! We're checking the damage." on every heavy braking
- AC reports a contact with the track when the car touches a kerb or scrapes the floor, often under heavy braking. 1.3.0 took the speed lost by the braking itself (43 to 47 km/h in 0.4 s) for an impact, then said "No damage" 3 s later, at every big braking zone.
- A contact now only counts the speed lost beyond the deceleration you already had just before it. Against a wall without damage, it is never a hit with the brake pedal pressed. A real hit (damage recorded, or a car stopped while you were not braking) is still called, and so is a contact with a car that really costs you speed.
- The session log now writes each notable contact with the speed lost beyond the braking, the expected loss and the brake pedal.

### Full adversarial review (radio, spotter, engineer, strategy, overlays, code)

**Instant radio**
- Safety calls (priority 1 and 2) no longer wait for the short gap between two messages, and priority 1 calls start without the opening tone. A transmission that follows the previous one by less than a second has no tone either (*"Car left… still there… clear"* in one go).
- The next clip of a sentence is prepared while the current one plays and starts the moment it ends. The end of a clip is read from its position in its duration, not only from "still playing". Safety clips are preloaded at launch and on a language change.
- A side-by-side call (priority 1, of an instant) now cuts another priority 1 call that is not one (a long red-flag message no longer swallows "car left").
- The radio runs on its own: an error elsewhere in a frame no longer stops the sentence in progress, and the car sound always comes back.
- A game hitch of a few seconds no longer counts as a lost link: the radio is only stopped, and race control only starts from a new reference, after 3 s without AdvancedIA (it cut the sentence and announced the neutralisation in progress again).
- The session log is buffered and written once per second, never just before a safety call.
- A call counts as heard only when said to the end (or after 0.5 s of voice): a position cut at once is said again at the next line. A call that expired without being said no longer uses up its delay. Spotter information (DRS, flash) and a call replayed after an interruption no longer wait 12 s behind another information. The same key already waiting is updated even during its delay.

**No more false alarms**
- "Careful rejoining, car coming!" after every pit exit: AdvancedIA's "on track" value is only written during an incident, so the player read as off track. It is now read only with an incident.
- A stopped car mid-track was called "off the track" before AdvancedIA saw the incident, then dropped behind a side call.
- "Contact between cars ahead" on every AI rub under braking: the braking is now discounted, as for the player in 1.3.1.
- "Coming up on your left" for a car following in your tracks through a corner: measured along both cars' average heading, held 0.3 s, and never under braking.
- Pit exit clear or traffic: judged 150 m before the exit at pit-lane speed, instead of at the box at 25 km/h (three times too late); nothing under a red flag or with the pit lane closed.
- AdvancedIA's safety car is never a backmarker, faster traffic, a hazard or a contact.
- No backmarker or faster-traffic calls under neutralisation, red flag or restart; a short delay between two such calls (a train of cars no longer gives four calls in 20 s). In a race, a car about to lap you is left to AdvancedIA's blue flag when it is announced (never "hold your line" then "let him by").
- "You're within a second", "nothing behind, you can have a go": never in a yellow zone, under no-overtaking or at a restart, and nothing caught up all at once at the green. "Nothing behind" now looks at every car measured behind, not only the next one in the classification.
- "Place given back" only when the car you owed is really ahead of you (AdvancedIA also clears the debt in the pit lane or at the deadline).
- "You're clear, move over" only when both sides are clear. An AI mistake made further away, or during your stop, is no longer announced later as new. No gaps after the chequered flag.
- A stop on track is only judged once you have driven above 50 km/h since the start or the pit exit (never at a standing start). A puncture is not called again after a pit-lane pass with the tyre still flat. Off track must last 0.3 s.
- Your own spin is now seen by the car's yaw rate: AdvancedIA 1.58 always publishes its spin and wrong-way flags as false (reported; fixed in its 1.59).

**A more accurate engineer**
- Under a safety car, "Let's use the neutralisation. Box, box, this lap" was followed by "Box next lap" in the same lap, and the pit plan published for AdvancedIA pointed to the next lap. The neutral box is now committed like any other.
- Undercut, overcut and threat are never said in the pit lane, under neutralisation, with a box committed, without a planned stop or with the stop more than 4 laps away. The duel model is consistent: an unknown rival answers the next lap; undercut and overcut need a real margin of 1 s; the threat compares the rival stopping now with you answering the next lap; the horizon stops at the finish. The written figure is now the margin after the stops, not a "gain".
- The target delta after a stop is compared to the new target (it said "minus 1.5 s" on fresh tyres), and only on normal laps (never "plus 4.9 s" after a spin).
- Fuel: no "lift and coast, minus 15 laps" when a refuelling stop is needed but not planned; no "plus 0 laps" point. Timed race: the extra lap still counts once the clock has run out.
- The window is not announced in the 10 s after a pit exit, nor repeated within 90 s unless the stop moves earlier; a one-lap window says the stop lap only. "No more stops" is never said with a box committed. After "stay out" under a neutralisation, a box needs a clear gain (3 s). The chase pace reads "+0.3 s/lap".

**Overlays**
- Engineer: the fuel margin is the radio's own figure (safety margin included, to the committed box or the planned stop); tyre colours use the radio's thresholds (core and surface); the last lap shows its delta to the target, in red when the lap was not normal; the target is grey until the plan is ready.
- Strategy: a large **BOX THIS LAP** / **BOX NEXT LAP** banner, or **PIT LANE CLOSED**; the stop lap shown is the committed one; fuel in laps, as on the radio; degradation labelled "vs new"; duels show "—" with no rival close enough; **Strategy off** and **Race finished** instead of a stale plan.

**Code**
- Duplicates merged: one helper per role to speak (`Say.as`), one track-distance helper (`U.ahead`), one neutralisation test (`Link.neutralised`), shared sum, lap time and `callable`; the lost-place check moved next to the gained-place one.
- Dead code removed (unused exports, state, reset functions, about twenty values read from CSP every frame and never used); a test that could never fail now checks the right call; the "missing clips" message no longer points to a file that is not shipped.

## 1.3.0 — 10 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged. Nothing changes in the bridge or in the pit plan contract (`SpotterEngineer.pitplan` v1).

### A more human radio
- The most frequent calls have two to four wordings, never the same one twice in a row, and each clip has a tone chosen by the situation: urgent (hazards, emergencies), motivating (place gained, attack, within a second), disappointed but supportive (place lost, damage), calm (managing a gap, neutralisation). The tone is in the wording and the delivery (speed and pitch of the same voice).
- A call said with another wording still counts as a repeat (the 180 s rule follows the meaning, not the text).
- New setting **Varied wording** (tab **Radio & voice**, on).

### Earlier warnings
- Stopped, spinning or wrong-way car ahead: still called within 600 m as in 1.2.0, and now earlier at high speed (11 s at your closing speed, up to 900 m), with its side and where to go (*"Stopped car ahead! It's on the left. Go right."*).
- *"Contact between cars ahead, careful!"* when two cars ahead touch and one of them really slows down.
- *"Coming up on your left!"* before a faster car is alongside; *"You're clear, you can move over."* when the car you were alongside is behind you; *"Nothing behind, you can have a go."* when you attack with nobody close behind.
- New setting **Anticipation** (section **Traffic**, on); off, hazards are called from 600 m only, as in 1.2.0, and the other early calls are off.

### Live gaps and position
- *"You're within a second, go for it!"* (with *"Nothing behind, you can have a go."* when nobody is close behind), *"He's within a second behind, watch your mirrors!"* during the lap, never near the line; gaps at the line say *"He's pulling away"*, *"You're pulling away"* or *"Gap is stable"*.
- A place gained or lost on track is said at once (held 2.5 s), not at the next line: *"You're P4. Great move, well done!"*, *"You're P5. He got by. Stay calm, we'll get him back."*
- The engineer no longer repeats "push" or "defend" at the line when the spotter has just said the gap.
- New settings **Live gaps** (section **Gaps**) and **Live position** (section **Pace and calls**), on.

### Strategy explained
- The engineer decides alone and says why: *"We're going for the undercut. Box, box, this lap."* when the undercut pays inside the window; *"Car ahead is pitting. Stay out, we'll do the overcut."*; *"He's pitting, we cover."*; under neutralisation *"Let's use the neutralisation… That gains us about 12 seconds."* or *"Stay out, a stop isn't worth it."*; *"No more stops, we go to the end."*
- A decided undercut or cover commits the box like any other, and the pit plan published for AdvancedIA follows it.
- New setting **Strategy explained** (section **Strategy calls**, on).

### Emergencies
- *"Contact!"* when a contact with a car really costs you speed or damage (at most every 15 s); *"Big hit!"* against a wall; then the engineer's damage report (none, light, moderate, heavy, suspension).
- *"Puncture! Bring it back to the pits slowly."* instead of "abnormal tyre wear".
- After a spin or a stop on track, a guided rejoin: *"Stay on the brakes, cars coming."*, *"Car coming, wait!"*, *"It's clear, go now."*; *"You're facing the wrong way!"*; *"Careful rejoining, car coming!"* after going off.
- New section **Emergencies** (tab **Spotter**, on).

### Voice clips
- 65 new clips in each language (162 to 227; 193 is unused): 225 calls, 972 files.

### Tests
- New `tests/radio_spec.lua`: every new call has its silent case (nothing happens: nothing is said). A simulated 10-lap race caps the radio: at most 4 spotter and 3 engineer calls (priority 3 to 5) in any minute.

## 1.2.0 — 10 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged.

**From 1.1.0 or 1.1.1, install this version by hand once** (zip from the Releases page): in those versions the **Update** button stayed greyed even when stopped (fixed below). From 1.2.0 on, the in-app update works.

### In-game overlay editing
- While driving, move the mouse: a small **OVERLAYS** button shows for 3 seconds at the top centre of the screen. It can be dragged elsewhere; its position is kept.
- A click opens the edit panel under the button, without the pause menu or the pits. Every overlay shown is unlocked for the edit: drag it to move it, pull its bottom-right corner for the size.
- In the panel: show or hide each overlay of the current desktop, then for the one picked (click its row, or touch the overlay itself) its size, background (Solid, Ghost, Transparent), background and content opacity, decorative band, header, and **Recenter**.
- **Done** (or **Ctrl+Alt+K**, which now opens and closes the editor) locks every overlay. Editing is never saved as "unlocked": after a crash, everything stays locked.
- New section **In-game editing** (tab **Overlays**): switch **In-game edit button**, button position, **Open in-game editing**, **Put the button back at the top centre**.

### End-of-race debrief
- At the finish of a race the spotter says *"Chequered flag, race over! You're P2."*, then the engineer sums the race up: places gained or lost since the start, overtakes on track, *"And the fastest lap of the race!"* when it is yours, and a verdict (win, podium, top 5, top 10, good comeback, tough race, keep improving, not classified, disqualified).
- Overtakes are counted by SpotterEngineer on the order of the cars on track: a backmarker being lapped and a place gained during a pit stop do not count. Start and finish places, best lap and how many times you were passed are written on the radio.
- Said as soon as you cross the line, not when you get back to the pits: AdvancedIA pauses its bridge at the finish, and SpotterEngineer still reads its result during that pause. Once the line is crossed the engineer makes no other race call, and a result left over from before a session restart is never read out.
- New setting **End-of-race debrief** (tab **Engineer**, on by default). 19 new voice clips in each language (clips 143 to 161).

### Pit plan shared with AdvancedIA
- SpotterEngineer publishes its pit plan for AdvancedIA (`ac.store` key `SpotterEngineer.pitplan`, contract v1): stop lap, window, state (planned, box now, done, none), whether the "box" calls are on, and a time stamp. From AdvancedIA Beta 1.59, its pit overlay follows it: a short notice when the window opens, then *box this lap* only on the planned lap. Nothing changes in the bridge.

### Update in the header, as in AdvancedIA
- The header shows the installed version. When a newer one is published, the version turns blue and a small **Update · x** button appears next to it: one click installs it when stopped (pit box or pause), greyed while driving.
- If AdvancedIA must be updated first, the header shows **AdvancedIA first** with the explanation; a click opens the **Diagnostics** tab. During the download and installation, the header shows the current step.
- The UPDATE block (state, release notes, Check now, Roll back, Check for updates at launch) moved from the bottom of **Home** to the top of **Diagnostics**.

### Fixed
- The **Update** and **Roll back** buttons of the UPDATE block stayed greyed and did nothing even when stopped.

## 1.1.1 — 9 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1), unchanged.

### Fixed: "Abnormal tyre wear" repeated every three minutes
- When tyre wear is low or off, the virtual kilometres of the tyres stay near zero; the engineer took that for a fresh set at every frame, so a flat spot (or blisters, graining, a puncture) was called again as soon as the radio's repeat delay ran out. The call is now made once per set of tyres.
- A new set is recognised when the virtual kilometres go back (tyre change, back to the pits), or after a pit stop from which the defect is gone. A defect has to last one second to be called.
- The journal (`Documents/Assetto Corsa/logs/SpotterEngineer.log`) now says which tyre and which defect caused the call, with its values.

### Fixed: traffic calls with nobody catching up
- *"Faster traffic approaching from behind, hold your line."* compared speeds at one instant: a car up to 150 m behind that was simply braking later than you was "15 km/h faster" at every corner. A car is now called only when it really closes in: the time gap measured at the same place on the track shrinks by at least 0.1 s per second over 3 s (or 0.3 s per second over 1 s), and the gap would be gone within 15 s (called under 2 s). When you are down to walking pace (spin, off), a car less than 150 m behind and at least 40 km/h faster is called at once. Races are unchanged: a car about to lap you is called under 2 s.
- *"Car on a flying lap behind, let it through."* (AdvancedIA's announcement) is said only if SpotterEngineer sees that car closing in the same way within 6 s, 3 s or less behind, and it now gives the measured gap. Otherwise nothing is said and the journal notes "tour lancé non confirmé" with the gap and closing rate. AdvancedIA was announcing cars that were only 5 to 9 km/h faster, more than a minute away.

## 1.1.0 — 9 November 2026

Requires AdvancedIA Beta 1.46 or later (bridge v1). The "car on a flying lap behind" call needs AdvancedIA Beta 1.51.

### Position calls by the engineer
- New setting **Position and advice** (tab **Engineer**, section **Pace and calls**, on by default).
- *"You're P5."* at the line when your place has changed since the last call, never every lap, in one transmission with the call of the lap (*"You're P4. Nice job. Push now, this is the moment."*).
- Without another call, advice only when justified: *"He's within reach, push a little, you can do it."* when the car ahead can be caught before the finish at the current pace; *"Look after your tyres, take it a bit safer."* after overheating or abnormal wear, when nobody threatens from behind (once per stint).
- *"Nice job."* only for an overtake on track: a place gained during a rival's stop or from a retirement does not count.
- One call per crossing of the line. A call that could not be said (busy radio) is said at the next crossing; a position already said is said again if it changes again.
- Nothing before the end of lap 2, under neutralisation or in the pit lane; the position alone on the out-lap.

### Last lap call by the spotter
- *"This is the last lap! You're P7."* then, in the same transmission, *"He's right behind you, close the door."* (car less than 0.8 s behind), *"He's within reach, give it everything!"* (car ahead less than 1.2 s away) or *"Bring it home, no risks."*
- If the Spotter role or the **Flags and neutralisations** section is off, the engineer gives the position instead.

### Radio effect and opening tone
- Every voice now goes through a radio band (300 to 3,400 Hz, present mids, light saturation), at a light strength chosen to stay clear at full speed; the level is measured after the effect.
- A short digital opening tone (two notes, 85 ms, then 45 ms of silence) before each transmission, never between the clips of one sentence. New setting **Radio tone** (tab **Radio & voice**, section **Voice and language**, on by default); the same sound is used for messages without a voice clip. File `sounds/radio.wav`.

### Practice and qualifying: car on a flying lap behind
- With AdvancedIA Beta 1.51 (`fastCar` announcement): *"Car on a flying lap behind, let it through."* while you are on an out-lap or a cool-down lap, with the name and the gap written on the radio. Follows the setting **Faster traffic behind**; the spotter's own faster-traffic call then stays quiet for that car.

### Units and punctuation of composed phrases
- The unit follows the value said: singular below 2 in French, for 1 only in English ("1 lap", "0.5 laps"); "one minute" has its own clip. The text written on the radio is built from the same clips, so it says exactly what is heard.
- A full stop separates a sentence that starts with a capital letter from the number or sentence before it (*"Gap ahead: 1.2 seconds. You're closing."*).

### Fixes from a full code review
- 0.17 s of dead air after the radio tone removed.
- Wrong number of expected voice clips on the **Home** tab.
- State kept from one session to the next by mistake.
- Pit laps and neutralised laps counted in the pace.
- Target lap biased when the car uses no fuel.
- Rivals' stops in the rejoin estimate.
- Settings shown as changed by mistake (floating-point rounding of default values).
- Diagnostics texts were in French only.
- The pit window call now follows the setting **Window and "box" on the radio**.

### In-app updater
- New **UPDATE** block on the **Home** tab, with the setting **Check for updates at launch** (on by default): one check on GitHub per launch, release notes shown, one-click install only when stopped (pit box or pause), **Cancel**, **Check now**, **Roll back to x**.
- The package (`SpotterEngineer-x.y.z.zip`) and its `.sha256` are downloaded from the repository's releases only; size, SHA-256, package content and manifest version are checked; the current version is backed up; files are copied one by one, manifest last; the app restarts. Settings are kept.
- Interrupted copies are finished or undone at the next launch; a version that fails to start twice is rolled back automatically.
- Work folder in CSP's state folder (`cfg/extension/state/SpotterEngineer-update`), never in the app folder.
- Compatibility guard: before installing or rolling back, the bridge version of the package is compared with the installed AdvancedIA's; the update is refused when AdvancedIA is older (*Update AdvancedIA first*), newer than the package knows, or missing.
- Update state published for AdvancedIA's home page (`ac.store` key `SpotterEngineer.update`, contract v1).
- New tool `tools/package.py` builds the release package and checks it with the real updater.

### Look
- New official icon (`icon.png`, original `docs/icon-512.png`) and banner (`docs/banner.jpg`).

### Documentation
- Documentation now in English. The generated list of voice clips is `vox/VOICE_CLIPS.md`.

## 1.0.0 — 4 November 2026

First version.

- Voice spotter (race control, traffic, side by side, gaps, penalties) and race engineer (pace, fuel, tyres, brakes, damage, weather, wind, driving advice, pit strategy), in French and in English.
- Strategy solver (real wear, fuel, pit lane loss, AdvancedIA's rules, traffic when rejoining) with pit window, optimal lap, undercut and overcut.
- Three in-game overlays (Spotter, Engineer, Strategy).
- Works on top of AdvancedIA through its data bridge (version 1, AdvancedIA Beta 1.46).

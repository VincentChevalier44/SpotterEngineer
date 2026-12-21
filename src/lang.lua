-- Textes de l'interface (fenêtre de réglages et overlays) : l'anglais, porté par l'app ; les autres langues viennent de
-- leur pack (Beta 2.3.0, src/langpack.lua, L.install). Les textes dits à la radio sont ceux du catalogue des clips
-- (src/catalog.lua).
local L={lang='EN',stamp='EN:0'}
local T={
 EN={
  appTitle='Spotter · Engineer',
  nav={home='Home',spotter='Spotter',engineer='Engineer',strategy='Strategy',radio='Radio & voice',overlays='Overlays',diag='Diagnostics'},
  link={absent='AdvancedIA missing',nobridge='AdvancedIA without bridge',waiting='Waiting for AdvancedIA',closed='AdvancedIA stopped',
   version='Different bridge version',suspended='AdvancedIA suspended',connected='Connected to AdvancedIA'},
  linkWhy={absent='Install AdvancedIA (apps/lua/AdvancedIA): SpotterEngineer only works with it.',
   nobridge='This AdvancedIA version does not publish the data bridge yet (src/bridge.lua). Install the version that includes it.',
   waiting='AdvancedIA is installed but not running: enable it in the CSP Lua apps, or wait for it to start.',
   closed='AdvancedIA was just unloaded.',version='AdvancedIA publishes another bridge version: update both apps.',
   connected='The spotter and the engineer work with the state decided by AdvancedIA.',
   other='AdvancedIA is waiting (pause, replay or stopped): the radio resumes as soon as it runs again.'},
  reason={disabled='app disabled',panic='emergency stop',online='online race',replay='replay',paused='paused',finished='session finished',
   nosections='no section ticked',init='starting',spline='no AI line',dt='irregular frames',access='access refused'},
  roles={spotter='SPOTTER',engineer='ENGINEER',race='RACE CONTROL'},
  keys={
   language={'Language','Voice and interface'},enabled={'SpotterEngineer on','Off: no calls, overlays idle'},updateCheck={'Check for updates at launch','On GitHub, once per launch'},volume={'Master volume','170 % by default; above 100 %: louder, may distort'},
   duck={'Lower the car during the radio','Engine, transmission, tyres, wind: back to normal after the message'},
   duckLevel={'Car sound during the radio','85 % by default; lower: engine pulled back more'},
   -- Beta 2.3.2 : taille du texte de la fenêtre (comme AdvancedIA).
   windowScale={'Window text size','0.85× by default, from 0.50× to 1.50×; a narrower window shrinks everything'},
   chirp={'Radio tone','Short opening tone before each message, and for messages without a voice clip'},spotterOn={'Spotter on','Traffic, position, race control'},spotterVolume={'Spotter volume','Relative to the master volume'},
   raceVoice={'Expressive race voices','Available for some calls. Other calls use the standard voices.'},
   raceControl={'Flags and neutralisations','State decided by AdvancedIA'},sideBySide={'Side by side','Car left, right, three wide, clear'},
   flipSides={'Swap left and right','Only if sides are called the wrong way'},stillThere={'"Still there"','Reminder while the car stays alongside'},
   gaps={'Gaps ahead and behind','Neighbours in the classification'},gapEvery={'Gaps every … laps',''},gapDecimals={'Gap decimals',''},
   closingAlert={'"Closing" threshold (s)','Gap shrunk by at least this'},blueFlags={'Blue flags','Decided by AdvancedIA'},vscCountdown={'VSC end countdown','"3, 2, 1, go" at the restart'},spectatorRadio={'Radio of the watched car','When you are not driving (on by default)'},shRadar={'Leave side by side to SuperHUD radar','When its sound alerts are on'},shAvoid={'Avoid SuperHUD blocks','Overlays in automatic position'},
   backmarkers={'Backmarkers ahead',''},fasterBehind={'Faster traffic behind',''},pitExit={'Pit exit','Traffic when rejoining'},markers={'AILineStudio markers','Caution points placed on the track'},
   hazards={'Hazards ahead','Stopped, spinning or wrong-way car, AI mistake'},anticipation={'Anticipation','Hazards earlier, car coming alongside, "you\'re clear", "nothing behind"'},emergencies={'Emergencies','Contact, damage, puncture, spin and rejoin'},gapEvents={'Live gaps','Within a second, stable gap, closing or pulling away'},positionLive={'Live position','Place gained or lost said straight away'},strategyTalk={'Strategy explained','Undercut decided, overcut, cover, neutralisation: the engineer says why'},variety={'Varied wording','Several ways to say a call, tone matching the situation'},rivalPenalties={'Rival penalties','Two places ahead and behind'},trackLimits={'Track limits',''},
   drsVoice={'DRS by voice','On top of AdvancedIA\'s beep'},deltaVoice={'Delta to keep','VSC, FCY, SC, double yellow'},
   penaltiesVoice={'Player penalties','Give place back, throttle cut'},flashVoice={'Flash understood','Call when the car ahead understood your flash'},
   aaiMessages={'AdvancedIA announcements on the radio','Written on the Spotter overlay, no voice'},rivalPitVoice={'Car ahead pitting','Call when the car you chase pits'},
   sec_penalties={'Penalties','Your penalties, track limits, rivals'},sec_traffic={'Traffic','Backmarkers, traffic behind, hazards, flash'},
   sec_stratCalls={'Strategy calls','Window, box, undercut / overcut, car ahead pitting'},
   infoGap={'Minimum gap between two information calls (s)','Gaps, pace, fuel, weather: never in bursts'},
   repeatGap={'Same message not repeated for (s)','Longer than a lap; 0: off'},engineerOn={'Engineer on','Pace, fuel, tyres, strategy'},
   engineerVolume={'Engineer volume','Relative to the master volume'},debrief={'End-of-race debrief','Place, start, overtakes, best lap, verdict'},pace={'Pace and target lap',''},paceEvery={'Pace every … laps',''},pushHold={'Push / hold','Push, hold, overtake mode'},raceCountdown={'Laps and minutes left','10, 5 and 2 laps or minutes before the end'},positionCalls={'Position and advice',"\"You're P5\" when your place changes, with advice; your position on the last lap"},
   fuel={'Fuel','Lift and coast, target'},fuelMargin={'Fuel margin (L)','On top of the reserve laps'},fuelReserve={'Reserve laps','Extra fuel kept, as in SuperHUD and SetupLab'},fuelK={'Fuel effect (s/L)','Time lost per litre on board'},
   tyres={'Tyres','Warm-up, overheating, abnormal wear'},tyreCold={'Cold tyres below optimum (°C)',''},tyreHot={'Overheating above (°C)',''},
   brakes={'Brakes','Temperature and bias'},brakeHot={'Very hot brakes (°C)',''},biasDiff={'Front/rear gap (°C)','Bias advice'},damage={'Damage',''},
   weather={'Weather and grip','Rain expected, intensity, track'},wind={'Wind into braking',''},windMin={'Minimum wind (km/h)',''},
   setupLab={'SetupLab','SetupLab trial laps called by the engineer'},setupTrials={'Trial lap verdict','Better, worse or the same, from SetupLab'},setupReady={'New version ready','Said when SetupLab offers a version to try in the pits'},
   driving={'Driving advice','Braking, corner speed, sector'},drivingLoss={'Reported loss (s)','Per mini sector, over 3 laps'},
   strategyOn={'Pit strategy','Window, optimal lap, traffic'},tolerance={'Window width (s)','Laps within … of the optimum'},
   compounds={'Compare compounds','Picks the compound of each stint (wear, pace, F1 two-compound rule)'},
   gripFloor={'Minimum tyre grip (%)','Beyond: stint too long'},tempSens={'Wear vs track (/°C)','Extra wear per track °C'},
   trafficCost={'Rejoin traffic cost (s)',''},pitLane={'Pit lane loss (s)','Before the first measurement'},warmup={'Out lap (s)','Cold tyres'},
   degPrior={'Prior degradation (s/lap)','Without a wear curve'},boxCalls={'Window and "box" on the radio','Window and optimal lap, next lap, this lap'},
   neutralBox={'Stop under neutralisation','Smaller loss under SC, VSC, FCY'},neutralFactor={'Loss under neutralisation (×)',''},
   duels={'Undercut / overcut','Classification neighbours'},overlaysOn={'Overlays shown','Ctrl+Alt+J to show or hide'},
   clickThrough={'Click-through','When locked, overlays let clicks reach the game'},hideReplay={'Hide in replays','Off: the overlays stay on screen during a replay'},
   hidePits={'Hide in the pit lane',''},hotkeys={'Keyboard shortcuts','Ctrl+Alt+J overlays (this desktop) · Ctrl+Alt+K in-game editing · Ctrl+Alt+M radio'},
   editButton={'In-game edit button','Shown for a few seconds when the mouse moves'},editorX={'Button position: X (px)',''},editorY={'Button position: Y (px)',''},radioLines={'Radio lines',''},followCamera={'Follow the camera','Engineer and strategy of the car you watch (the radio stays yours)'},radioSeconds={'Message duration (s)',''},
  },
  groups={raceControl='Race control',traffic='Traffic and position',raceGroup='Race',carGroup='Car',conditions='Conditions',setupGroup='SetupLab',
   stratCalc='Model',stratRadio='Radio',radioLevels='Levels',radioVoice='Voice',ovAll='All overlays',ovEach='Each overlay'},
  sec={
   flags={'Flags and neutralisations',"Green, yellow and double yellow, red, blue, white, black and chequered flags; SC, VSC and FCY, restarts, starts, lights and last lap; F1 pit notices (change compound, stop validated or not counted), restart position and place to take back, as decided by AdvancedIA.",'Flags, SC, VSC'},
   delta={'Delta to keep',"Negative or positive delta under VSC, FCY, SC and double yellow. The delta beep stays AdvancedIA's."},
   drs={'DRS',"DRS available, enabled, enabled in N laps, disabled. Off by default: AdvancedIA already has its beep and panel."},
   penalties={'Penalties',"Your penalties (give the place back, throttle cut, drive-through, back to the pits), track limits and penalties of your direct rivals."},
   sides={'Side by side',"Car left, car right, three wide, still there, clear. Side checked against CSP's track position."},
   trafficCalls={'Traffic',"Backmarkers ahead, faster traffic behind, stopped, spinning or wrong-way car ahead (with its side and where to go), AI mistake, flash understood. Anticipation: hazards called earlier by the time to reach them, contact between cars ahead, car coming alongside, \"you're clear, move over\", \"nothing behind, you can have a go\"."},
   emergencies={'Emergencies',"Contact with a car, big hit, then the engineer's damage report; puncture; spin or stop on track with a guided rejoin (\"car coming, wait\", \"it's clear, go now\"); rejoining after going off; wrong way."},
   pitExit={'Pit exit',"Clear exit or traffic on rejoin, from the exit point learnt on every car."},
   markers={'AILineStudio markers',"The caution points placed with AILineStudio (pit exit, blind corner, track merge, narrow section, other), called on approach: each one once per session, the first time you reach it with the radio quiet (otherwise on a later lap), then only when useful (a car leaving the pits at the same moment, a stopped car just after a blind corner or a narrow section). Never during the start or the first racing lap. Shown only when AILineStudio is installed."},
   gaps={'Gaps',"Gaps ahead and behind every N laps, with \"you're closing\", \"he's closing\", \"he's pulling away\" or \"gap is stable\". Live: \"you're within a second\", \"he's within a second behind\"."},
   pace={'Pace and calls',"Target lap, pace against rivals, push or hold, engine map."},
   debrief={'End-of-race debrief',"At the end of a race: the spotter calls your place (\"Chequered flag, race over! You're P2.\"), then the engineer sums it up: places gained or lost since the start, overtakes on track, fastest lap of the race, verdict. Written on the radio: start and finish, best lap, how many times you were passed."},
   fuel={'Fuel',"Lift and coast, target consumption, margin at the planned stop or at the finish."},
   driving={'Driving advice',"Braking, corner speed and the sector where you lose time, after 3 clean laps."},
   tyres={'Tyres',"Warm-up, overheating and abnormal wear."},
   brakes={'Brakes',"Very hot brakes and front / rear bias advice."},
   damage={'Damage',"Aero damage detected."},
   weather={'Weather and grip',"Rain expected in N minutes, intensity, track grip."},
   wind={'Wind into braking',"Head or tail wind in the big braking zones."},
   spectator={'Radio of the watched car',"When you are not driving (retired, AI at the wheel, car stopped in the pit lane or in the box for more than 10 s) and the camera has followed another car for 2 s: its spotter (side by side, gaps, position, flags for everyone) and its engineer (AdvancedIA's call to the pits, tyres, brakes). Never while you drive: your radio only. Each written line carries the car's name and CAMERA. Nothing after the chequered flag."},
   superhudRadar={'SuperHUD',"When SuperHUD's radar sound alerts are on, the spotter no longer says car left, right, three wide or clear, so the alerts are not doubled. It takes over again as soon as SuperHUD turns them off or stops (3 s). Shown only when SuperHUD is installed."},
   superhudAvoid={'SuperHUD',"Overlays left in automatic position move up or down so they do not cover the blocks SuperHUD shows on this desktop. An overlay you placed yourself never moves. Shown only when SuperHUD is installed."},
   setuplab={'SetupLab',"During SetupLab's trial laps, outside races: its verdict (better, worse, the same) and the main setting changed, then the new version ready. In qualifying, said at the pit entry, never on a flying lap. Shown only when SetupLab is installed."},
   plan={'Current plan',"Pit window, optimal lap, degradation, pit loss, rejoin and duels, solved again every lap."},
   model={'Wear and pace',"What the solver assumes before measuring: window width, minimum grip, track effect, prior degradation."},
   pits={'Stop and rejoin',"Pit lane loss before the first measure, out lap, traffic cost, stop under neutralisation."},
   stratCalls={'Strategy calls',"Window, optimal lap and \"box\" on the radio, undercut and overcut, car ahead pitting. Off: the plan and the Strategy overlay are still computed."},
   volumes={'Volumes',"Master volume and each role's volume, up to 200%."},
   duck={'Car sound during radio',"Your car's engine, transmission, tyres and wind lowered during each message, then put back exactly.",'Car sound'},
   voice={'Voice',"Radio tone before each message, varied wording; radio muted for the session."},
   languages={'Languages',"Interface and radio voices. English is built in; other languages are packs downloaded from GitHub."},
   pacing={'Message pacing',"Against message spam: information calls wait their turn, the same message is not repeated. Safety calls (side by side, flags, box) are never delayed."},
   log={'Radio log',"Latest messages: spoken (green dot) or only written."},
   desktops={'AC app desktops',"Each desktop keeps its own overlays: shown, positions, sizes, backgrounds. Switch desktop with the game command \"Next desktop\" (CSP apps bar or a wheel button), then set it up here. A desktop never set up is empty."},
   common={'Common settings',"For the three overlays of this desktop: display, clicks, replay, pits, radio of the Spotter overlay."},
   hotkeys={'Keyboard shortcuts',"Ctrl+Alt+J: show or hide this desktop's overlays · Ctrl+Alt+K: open or close in-game editing · Ctrl+Alt+M: mute the radio."},
   editor={'In-game editing',"While driving, move the mouse: the OVERLAYS button shows for a few seconds (top centre, can be moved). A click opens the edit panel: overlays move and resize with the mouse, each one is set in the panel; DONE locks them. No need for the pause menu or the pits."},
   overlay={'',"Position, size, background, band and header, on this desktop. Unlocked: drag it, pull its bottom-right corner for size, right-click to lock."}},
  ui={reset='Reset',resetTip='Restores the default values of this section',mute='Mute the radio',unmute='Unmute the radio',
   mutedChip='Radio muted',closeWindow='Close this window (overlays stay on screen; the apps taskbar opens it again)',active='On',inactive='Off',always='Always on',sectionsOn='%d / %d on',
   sectionOff='Section off: nothing is called. Settings stay editable.',overlayOff='Overlay hidden on this desktop. Its settings stay editable.',
   overlaysOff='Overlays hidden on this desktop (Ctrl+Alt+J to show them).',roleOff='%s off: no call from this role. Settings stay editable.',
   noOther='No other setting: the section switch is enough.',modifiedOne='1 setting changed',modifiedMany='%d settings changed',logEmpty='No message yet.',resetAll='Reset all settings (overlays: this desktop)',confirm='Click again to confirm'},
  home={oldFolder='The old version (folder apps/lua/SpotterEnginer) is still installed: delete that folder with the game closed, or two radios will talk. Your settings were taken over.',
   unlockAll='UNLOCK ALL OVERLAYS',lockAll='LOCK ALL OVERLAYS',lockedState='Overlays locked',
   editState='Editing on screen',
   overlaysTile='Overlays',spotter='Spotter',engineer='Engineer',strategy='Strategy',voices='Voice clips',voicesOf='%d present out of %d',missing='%d missing: reinstall the version (zip from the Releases page)',missingPack='%d missing: install the language pack again (Radio and voice › Languages)',
   release='AdvancedIA %s · bridge v%d',noRelease='AdvancedIA not found',test='Test the voice',testSpotter='Spotter',testEngineer='Engineer',
   silent='Without a clip, the call is written on the radio.',overlays='Overlays: while driving, move the mouse and click the OVERLAYS button to move and set them up in game (or Ctrl+Alt+K); every setting in the Overlays tab; Ctrl+Alt+J to show or hide them.'},
  ov={ahead='AHEAD',behind='BEHIND',lap='LAP',laps='laps',fuel='FUEL',perLap='/lap',left='LEFT',right='RIGHT',clear='CLEAR',
   tyres='TYRES',brakes='BRAKES',target='TARGET',last='LAST',window='WINDOW',optimal='OPTIMAL',stops='STOPS',noStop='No stop needed',
   deg='DEGRADATION',grip='GRIP',pitLoss='PIT LOSS',rejoin='REJOIN',undercut='UNDERCUT',overcut='OVERCUT',threat='THREAT',possible='possible',no='no',
   learning='Learning: %d clean lap(s)',measured='Measured model',estimated='Estimated model',waitingLink='Waiting for AdvancedIA',fuelLaps='%s laps',
   toStop='to the stop',toEnd='to the finish',spare='spare',short='short',none='—',position='P%d',stintAge='Tyre age %d l',tyreAdvice='Advice: %s, −%s s',
   costChart='COST BY STOP LAP',reasons={model='Incomplete model',tank='Unknown tank',life='Tyres too worn',unreachable='Not enough fuel',mandatory='Mandatory stop impossible'},
   aheadShort='ahead',behindShort='behind',noRace='Not a race: strategy idle',neutral='NEUTRALISATION',trackT='TRACK',airT='AIR',
   unlocked='Unlocked · drag · corner: size · right-click: lock',
   boxThis='BOX THIS LAP',boxNext='BOX NEXT LAP',pitsClosed='PIT LANE CLOSED',
   stratOff='Strategy off',raceDone='Race finished',vsNew='vs new',
   camera='CAMERA',preview='Preview',partial='Partial data (online car)',measuring='measured next lap',ageShort='%d laps',
   best='BEST',avg3='AVG 3 L',damage='DAMAGE',damageFmt='F %d · R %d · L %d · R %d',grain='GRAINING',blister='BLISTERS',
   flat='FLAT SPOT',blown='PUNCTURE',aiPlan='ADVANCEDIA PLAN',noPlan='No AdvancedIA plan for this car',
   stopsFmt='%d made · %d planned',stopsMade='%d made',nextStop='NEXT',inLaps='in %d laps',cause='REASON',limit='LIMIT',stint='STINT',
   stintFmt='%d laps · %d:%02d',failure='FAILURE',called='CALLED TO THE PITS',inPit='IN THE PITS',
   noStopAI='No stop planned',mandatory='MANDATORY',mandDone='done',mandOwed='%d due',mandLap='%d due · T%d',
   wear='WEAR',wearFmt='%s %% · %s %%/lap',wearAt='stop at %s %%',risk='RISK',stintPlan='%d / %d laps',mandTag='MANDATORY',
   causes={tyres='tyre wear',fuel='fuel',undercut='undercut',overcut='overcut',weather='weather',failure='failure',cover='cover',neutral='neutralisation'},
   retired='RETIRED',sanction='PENALTY',reasonOther='other',
   reasons2={trackWarning='track limits warning',trackLimits='track limits',cut='corner cut',blueFlags='blue flags ignored',contact='contact',
    jumpStart='jump start',pitSpeed='pit speeding',pitExit='pit exit',giveBack='place not given back',flag='overtaking under flag',
    ignored='penalty not served',repeated='repeat offence',wrongWay='wrong way'},
   limits={tyres='tyres',fuel='fuel'},failures={leak='leak',battery='battery',overheat='overheating',puncture='puncture'}},
  okeys={Show={'Show the overlay',''},Locked={'Locked','Unlocked: drag to move, bottom-right corner for size, right-click to lock'},
   X={'Horizontal position (px)','AUTO: automatic position'},Y={'Vertical position (px)','AUTO: automatic position'},
   Scale={'Scale','Also by dragging the bottom-right corner, unlocked'},Background={'Background','Solid, ghost (38 % of the opacity) or transparent'},
   Opacity={'Background opacity',''},Content={'Content opacity','Text, numbers, pills'},Accent={'Decorative band','Left band, race state colour'},
   Header={'Header','Title and state at the top of the overlay'}},
  choices={Background={solid='Solid',ghost='Ghost',transparent='Transparent'}},
  ovui={desktopNone='desktop unreadable: overlays suspended',desktopN='Desktop %d',
   desktopShown='%d overlay(s) shown',desktopEmpty='empty',copyAll='Copy this desktop to the others',clearDesk='Clear this desktop',
   names={spotter='Spotter overlay',engineer='Engineer overlay',strategy='Strategy overlay'},auto='AUTO',
   unlockAll='Unlock all',lockAll='Lock all',transparent='Make backgrounds transparent',solid='Restore backgrounds',recenter='Recenter',
   unlock='Unlock · move · size',lock='Lock the position',
   howto='Unlocked, the overlay stays visible even without AdvancedIA: drag it, pull its bottom-right corner for size, right-click to lock it. Locked, it lets clicks through (setting).',
   keys='Ctrl+Alt+J: show or hide overlays · Ctrl+Alt+K: open or close in-game editing · Ctrl+Alt+M: mute the radio',
   openEditor='Open in-game editing',closeEditor='Close in-game editing',editorAt='Button at the top centre',editorMoved='Button moved: %d, %d px',
   editorHome='Put the button back at the top centre'},
  ed={launcher='Overlays',launcherTip='Click: set up the overlays · drag: move this button',title='Overlays · desktop %d',done='Done',
   doneTip='Locks the overlays and closes the panel (Ctrl+Alt+K)',hint='Drag an overlay to move it, pull its bottom-right corner for size.',
   scale='Size',background='Background',opacity='Background opacity',content='Content opacity',accent='Band',header='Header',
   recenter='Recenter',showTip='Show or hide this overlay on this desktop',pickTip='Set up this overlay',hidden='hidden'},
  packs={builtIn='Built in',installed='Installed · v%s',available='Available · v%s',updateTo='Update · v%s → v%s',
   notInstalled='Not installed',orphan='Old voices without their pack (earlier version)',install='Install',update='Update',remove='Remove',confirm='Confirm',cancel='Cancel',
   use='Use',inUse='In use',check='Check for packs',page='All packs on GitHub',checking='Checking GitHub…',
   none='No list yet: check for packs on GitHub.',downloading='Downloading…',verifying='Verifying…',
   ready='Ready · when stopped',removeReady='Removal · when stopped',
   failed={net='GitHub unreachable: check the connection',hash='Corrupted file: pack not installed',
    format='Published pack is incomplete: try again later',write='Cannot write to the app folder',
    rate='GitHub refuses for now (request limit): try again in an hour'},
   headerInstall='Install %s',headerUpdate='Update %s',
   headerTip='%s language pack v%s: interface and radio voices. One click downloads it, even while driving; it installs as soon as the car is stopped (grid, pit box, side of the track) or the game is paused.',
   missing='%s is selected but its pack is not installed: interface and radio stay in English until you install it.',
   help='Removing a language deletes its voices from the app folder. Packs: one per language, updated on their own.'},
  upd={heading='UPDATE',installed='Installed: %s',button='Update',cancel='Cancel',check='Check now',retry='Try again',
   header='Update · %s',headerTip='New version %s: one click downloads it, even while driving; it installs as soon as the car is stopped or the game is paused (the current version is backed up, then the app restarts). Details: Diagnostic tab.',
   headerAai='AdvancedIA first',headerErr='Failed · Diagnostics',busy={checking='Checking…',downloading='Downloading…',verifying='Verifying…',installing='Installing…',ready='Ready · when stopped',done='Restarting…',rolledback='Restarting…'},
   rollback='Roll back to %s',notes='Release notes',availableFull='Available: %s · published on %s',
   kept='Your settings are kept. The current version is backed up before each update.',
   unavailable='Updating from the app is not available here (CSP without network or file access): download the new version from GitHub.',
   restartLate='The app did not restart: restart the session to finish.',status=' (status %d)',detail=': %s',
   done={update='Update complete: %s → %s',rollback='Roll back complete: %s → %s',recovered='Installation interrupted (game closed or crash): %s restored at launch'},
   states={uptodate='You have the latest version (checked at %s)',checking='Looking for a new version on GitHub…',
    available='One click downloads it, even while driving; it installs as soon as the car is stopped (grid, pit box, side of the track) or the game is paused: the current version is backed up, then the app restarts.',driving='Available when stopped: car stopped or pause',
    downloading='Downloading %s (%s MB)…',verifying='Checking the SHA-256 digest…',installing='Backing up, then installing…',
    done='%s installed. The radio stops and the app restarts.',rolledback='%s restored. The app restarts.',none='No release published on GitHub yet',
    interrupted='Installation interrupted (game closed or crash): backup put back, the app restarts.',
    errNet='GitHub unreachable: check the connection',errHash='Corrupted file: update cancelled, current version kept',
    errWrite='Cannot write to the app folder: current version kept',errFormat='Published release is incomplete on GitHub: try again later',
    errRate='GitHub refuses for now (request limit): try again in an hour',
    ready='%s ready: it installs as soon as the car is stopped (grid, pit box, side of the track) or the game is paused',broken='Recovery impossible: restart the game; if the problem stays, reinstall the app (%s)',
    unchecked='Check at launch is off: not checked yet',soon='GitHub is checked a few seconds after launch',
    aaiOld='Update AdvancedIA first: %s expects a newer bridge (AdvancedIA %s or later).',
    aaiNewer='The installed AdvancedIA publishes a newer bridge than %s knows: wait for a SpotterEngineer version that supports it.',
    aaiMissing='AdvancedIA not found: SpotterEngineer only works with it. Install AdvancedIA, then try again.'}},
  -- WHK Racing section (text shared by the WHK Racing apps).
  whk={tagline='Built by a sim racer, for sim racers.',question='Enjoying our free apps?',
   body='All WHK Racing applications are free and always will be. Help us keep developing, improving and supporting your racing experience.',
   support='Support WHK Racing on Patreon',follow='Join for free · Follow development',
   others='Discover our other applications',thisApp='This app',soon='Link coming soon.'},
  diag={title='Diagnostics',state='State',beat='Heartbeat',release='Release',session='Session',player='Player',
   panel='Panel',cost='Solve',model='Model',radio='Radio',bridge='Bridge',errors='Errors',duck='Car sound',fonts='Fonts',settings='Settings',desktop='Desktop',
   sessionFmt='%d · type %d · profile %s',playerFmt='%d · %d cars',
   modelFmt='base %.2f · %.2f L/lap · %.3f/%.3f km/lap · gripK %.2f · deg %.3f · lane %.1f s',radioFmt='%d queued · %d clips · %s',
   desktopFmt='%d / %d · ac.getUI().currentDesktop',desktopUnread='unreadable: overlays suspended',settingsFmt='v%d · %d settings'},
 },
}
-- Langue sans pack installé : l'anglais. L.stamp change à chaque langue et à chaque pack installé : les textes mis en
-- cache par l'interface (src/ui.lua, src/overlays.lua, src/editor.lua) sont refaits.
local installs=0
function L.set(lang) L.lang=T[lang] and lang or 'EN'; L.t=T[L.lang]; L.stamp=L.lang..':'..installs end
-- Packs de langue (Beta 2.3.0, src/langpack.lua) : l'anglais est la base ; une langue d'un pack reçoit ses textes de
-- l'interface, et l'anglais pour toute clé absente (pack plus ancien que l'app). Jamais l'anglais remplacé par un pack.
local Pack=require('src/langpack')
L.base=T.EN
-- Séparateur décimal écrit de chaque langue (pack : rule.decimal).
local marks={EN='.'}
-- Les anciens packs ne contiennent pas encore ces libellés.
-- Les textes fournis par un pack plus récent restent prioritaires.
local additions={
 FR={['ov.preview']='Aperçu',['keys.raceVoice.1']='Voix de course expressives',
  ['keys.raceVoice.2']='Disponibles pour certaines annonces. Les autres gardent les voix habituelles.'},
 DE={['ov.preview']='Vorschau',['keys.raceVoice.1']='Ausdrucksstarke Rennstimmen',
  ['keys.raceVoice.2']='Für einige Meldungen verfügbar. Sonst bleiben die Standardstimmen aktiv.'},
 IT={['ov.preview']='Anteprima',['keys.raceVoice.1']='Voci di gara espressive',
  ['keys.raceVoice.2']='Disponibili per alcuni messaggi. Gli altri usano le voci standard.'},
 ES={['ov.preview']='Vista previa',['keys.raceVoice.1']='Voces de carrera expresivas',
  ['keys.raceVoice.2']='Disponibles en algunos avisos. Los demás usan las voces habituales.'}}
function L.install(code,pack)
 if not Pack.validCode(code) or code=='EN' or type(pack)~='table' or type(pack.ui)~='table' then return false end
 -- Texte d'un pack aux marques de format (%s, %d…) différentes de l'anglais, ou sans texte anglais : ignoré
 -- (l'anglais à sa place) ; jamais un string.format en erreur sur un pack mal fait.
 local english=Pack.flatten(T.EN)
 local ui={}
 for path,text in pairs(pack.ui) do
  local en=english[path]
  if Pack.sameFormat(text,en,true) then ui[path]=text end
 end
 if additions[code] then
  for path,text in pairs(additions[code]) do
   if ui[path]==nil then ui[path]=text end
  end
 end
 T[code]=Pack.fallback(Pack.tree(ui),T.EN)
 local rule=pack.rule or {}
 marks[code]=(rule.decimal==',' or rule.decimal=='.') and rule.decimal or '.'
 installs=installs+1
 if L.lang==code then L.set(code) else L.stamp=L.lang..':'..installs end
 return true
end
function L.uninstall(code)
 if code=='EN' then return end
 T[code]=nil; marks[code]=nil; installs=installs+1
 L.set(L.lang)
end
function L.has(code) return T[code]~=nil end
-- Un pack en cours de restauration peut être lui-même illisible. Ces messages
-- restent disponibles sans son catalogue et ne changent pas le format des packs.
local recovery={
 EN={title='Pack error',message='A language pack could not be restored. Pack installation, updates and removal are paused. Restart the game to retry.',
  fallback='%s is selected. The interface and radio are temporarily using English.'},
 FR={title='Erreur de pack',message='La restauration d’un pack est incomplète. Les installations, mises à jour et retraits de packs sont suspendus. Relancez le jeu pour réessayer.',
  fallback='%s est sélectionné. L’interface et la radio utilisent temporairement l’anglais.'},
 DE={title='Paketfehler',message='Ein Sprachpaket konnte nicht wiederhergestellt werden. Installation, Aktualisierung und Entfernung von Paketen sind ausgesetzt. Starte das Spiel erneut, um es noch einmal zu versuchen.',
  fallback='%s ist ausgewählt. Oberfläche und Funk verwenden vorübergehend Englisch.'},
 IT={title='Errore pacchetto',message='Ripristino di un pacchetto lingua incompleto. Installazione, aggiornamento e rimozione dei pacchetti sono sospesi. Riavvia il gioco per riprovare.',
  fallback='Lingua selezionata %s. Interfaccia e radio usano temporaneamente l’inglese.'},
 ES={title='Error de paquete',message='No se pudo restaurar un paquete de idioma. La instalación, actualización y eliminación de paquetes están en pausa. Reinicia el juego para volver a intentarlo.',
  fallback='Idioma seleccionado %s. La interfaz y la radio usan el inglés temporalmente.'}}
function L.packRecovery() return recovery[L.lang] or recovery.EN end
L.set('EN')
function L.mark() return marks[L.lang] or '.' end
return L

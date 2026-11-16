-- Relecture du 16/11/2026 (application principale et intégrations) : modules purs (règle des composés, clés annexes,
-- SetupLab, liaison, réglages) et SpotterEngineer.lua réel sur l'hôte CSP factice (tests/host.lua). Ce fichier ne
-- commence pas par « integration » : tests/run.py ne lui donne pas l'hôte ; il le charge lui-même (fichiers lus avec le
-- vrai io.open avant que l'hôte ne le remplace, globales strictes levées le temps du chargement).
local check=require('tests/helpers').check
local Catalog=require('src/catalog')
local ROOT=package.path:match('^([^;]+)/%?%.lua')
local function readFile(path)
 local f=assert(io.open(path,'rb'),'unreadable: '..path)
 local text=f:read('a'); f:close()
 return text
end
local hostSource=readFile(ROOT..'/tests/host.lua')
local APP_SOURCE=readFile(ROOT..'/SpotterEngineer.lua')
local APP_MANIFEST=readFile(ROOT..'/manifest.ini')
do
 local strict=getmetatable(_G)
 setmetatable(_G,nil)
 assert(load(hostSource,'@tests/host.lua'))()
 setmetatable(_G,strict)
end
local H=rawget(_G,'HOST')
local SPE_TEST=rawget(_G,'SPE_TEST')
local VOX={}
Catalog.eachFile(function(rel) VOX[#VOX+1]=rel end)
local Layout=require('src/bridge_layout')
local T={}
local DT=1/30
local APP=H.appsDir..'/SpotterEngineer'
local JOURNAL=H.appsDir..'/SpotterEngineer.log'
local function car()
 local c={isConnected=true,isActive=true,position=vec3(0,0,0),look=vec3(0,0,1),speedKmh=120,splinePosition=0.3,lapCount=0,racePosition=1,
  isInPitlane=false,isInPit=false,previousLapTimeMs=0,bestLapTimeMs=0,isAIControlled=false,isUserControlled=true,isRetired=false,
  isRaceFinished=false,aabbSize=vec3(1.9,1.2,4.6),fuel=30,maxFuel=100,fuelPerLap=2,fuelMaps=1,hasUserBrakeBias=true,compoundIndex=0,
  brake=0,drsPresent=false,kersPresent=false,p2pStatus=0,wheelsOutside=0,isLapValid=true,lapCutsCount=0,currentSector=0,
  damage={[0]=0,0,0,0,0},wheels={}}
 for k=0,3 do c.wheels[k]={tyreCoreTemperature=82,tyreInsideTemperature=85,tyreMiddleTemperature=83,tyreOutsideTemperature=80,
  tyreOptimumTemperature=80,tyreWear=1,tyreVirtualKM=3,tyreGrain=0,tyreBlister=0,tyreFlatSpot=0,isBlown=false,tyreDirty=0,discTemperature=450,brakeTemperature=0} end
 return c
end
-- Lancement du jeu (comme tests/integration_review_spec.lua) ; opts.aai : AdvancedIA installé avec son pont.
local hello,data
local function boot(opts)
 opts=opts or {}
 H.files={}; H.clock=0; H.storage={}; H.shared={}; H.store={}; H.storeAt=0
 if opts.aai then
  local aai=H.appsDir..'/AdvancedIA'
  H.files[aai..'/manifest.ini']='[ABOUT]\nNAME=AdvancedIA\nVERSION=Beta 2.0.3\n'
  H.files[aai..'/AdvancedIA.lua']="local Bridge=require('src/bridge')"
  H.files[aai..'/src/bridge.lua']='x'; H.files[aai..'/src/bridge_layout.lua']='x'
 end
 for _,rel in ipairs(VOX) do H.files[APP..'/vox/'..rel]='mp3' end
 H.files[APP..'/manifest.ini']=APP_MANIFEST
 H.played={}; H.logs={}; H.texts={}; H.windowIds={}; H.audio={}; H.desktop=0; H.keys={}; H.mouse=vec2(-100,-100)
 H.sim.carsCount=1; H.sim.isPaused=false; H.sim.isReplayActive=false; H.sim.isSessionStarted=true; H.sim.currentSessionTime=nil
 H.sim.isMouseSteeringActive=false; H.sim.currentSessionIndex=0
 H.cars={[0]=car()}
 for k in pairs(script) do script[k]=nil end
 assert(load(APP_SOURCE,'@SpotterEngineer.lua'))()
 hello,data=require('src/port').bridgeOpen()
 return SPE_TEST.app
end
-- Images : AdvancedIA factice bat (state : champs du pont) si beat est donné ; each(t) à chaque image.
local function frames(seconds,beat,each)
 for _=1,math.max(1,math.floor(seconds/DT+0.5)) do
  H.clock=H.clock+DT
  if each then each(H.clock) end
  if beat then
   hello.heartbeat=hello.heartbeat+1; hello.bridgeVersion=Layout.version
   data.enabled=true; data.paused=beat.paused==true; data.ready=beat.ready==true; data.guard=beat.guard or ''
  end
  script.update(DT)
 end
end
local function journalLines(pattern)
 local out={}
 for line in (H.files[JOURNAL] or ''):gmatch('[^\n]+') do if line:find(pattern,1,true) then out[#out+1]=line end end
 return out
end
-- Fonction d'un module remplacée le temps de fn, toujours rendue.
local function patched(module,name,with,fn)
 local m=require(module); local orig=m[name]
 m[name]=with(orig)
 local ok,err=pcall(fn)
 m[name]=orig
 if not ok then error(err,0) end
end

-- 1. Une intégration facultative en erreur (clés annexes, voiture regardée) ne saute plus le spotter, les urgences ni
-- l'ingénieur.
function T.side_step_error_keeps_spotter_running()
 local spotted=0
 patched('src/side','step',function() return function() error('side broken') end end,function()
  patched('src/spotter','step',function(orig) return function(...) spotted=spotted+1; return orig(...) end end,function()
   local app=boot({aai=true})
   frames(2,{ready=true})
   check(app.link.state=='connected','connected: '..app.link.state)
   check(spotted>30,'Spotter.step still runs every frame: '..spotted)
   check(app.errors.count>0 and app.errors.last:find('side broken',1,true),'the error is counted: '..tostring(app.errors.last))
  end)
 end)
end
function T.spectator_target_error_falls_back_to_the_player_radio()
 local spotted=0
 patched('src/spectator','target',function() return function() error('target broken') end end,function()
  patched('src/spotter','step',function(orig) return function(...) spotted=spotted+1; return orig(...) end end,function()
   local app=boot({aai=true})
   frames(2,{ready=true})
   check(spotted>30,'player radio runs: '..spotted)
   check(app.errors.last:find('target broken',1,true),'counted: '..tostring(app.errors.last))
  end)
 end)
end
-- Liaison en erreur : comptée comme absente (aucun champ à moitié écrit lu), la radio de l'essai reste.
function T.link_error_counts_as_no_advancedia()
 patched('src/link','step',function() return function() error('link broken') end end,function()
  local app=boot({aai=true})
  frames(1,{ready=true})
  check(app.link.state=='waiting' and app.link.d==nil,'link treated as absent: '..app.link.state)
  check(app.errors.count>0,'counted')
 end)
end

-- 2. Règle des composés et clés annexes : le temps d'attente de l'app ne vieillit pas les clés.
function T.tyrerule_key_survives_a_long_pause()
 local R=require('src/tyrerule')
 local app=boot({aai=true})
 local stamp=0
 local function write(t) local s=math.floor(t); if s~=stamp then stamp=s; H.store[R.key]=string.format('v=1;rule=1;used=S;stamp=%d.6',s) end end
 frames(4,{ready=true},write)
 local seen=journalLines('règle F1 des composés')
 check(#seen>0 and seen[#seen]:find('active (clé AdvancedIA.tyres)',1,true),'key live before the pause: '..tostring(seen[#seen]))
 -- 40 s de pause : AdvancedIA n'écrit plus (moteur figé).
 H.sim.isPaused=true; frames(40,{paused=true})
 H.sim.isPaused=false; frames(1.5,{ready=true})
 seen=journalLines('règle F1 des composés')
 check(seen[#seen]:find('active (clé AdvancedIA.tyres)',1,true),'key still live right after the pause: '..seen[#seen])
 check(not app.voice.muted,'radio on')
end
function T.tyrerule_hold_keeps_the_key_alive()
 local R=require('src/tyrerule')
 local store={}
 local s=R.new()
 local function read(k) return store[k] end
 store[R.key]='v=1;rule=1;used=S;stamp=0.6'; R.step(s,read,0)
 store[R.key]='v=1;rule=1;used=S;stamp=5.6'; R.step(s,read,1)
 check(s.source=='key' and s.ruleNow==true,'live')
 R.hold(s,40)
 R.step(s,read,41.5)
 check(s.source=='key','held 40 s: still live at 41.5 s')
 R.step(s,read,72)
 check(s.source=='app','stale STALE s after the hold')
end
function T.side_hold_keeps_the_traffic_key_fresh()
 local Side=require('src/side')
 local s=Side.new()
 local store={['AdvancedIA.traffic']='v=1;blue=lap;stage=advise;car=1;gap=150;closing=20;count=1;stamp=1'}
 local function read(k) return store[k] end
 Side.step(s,read,0)
 store['AdvancedIA.traffic']='v=1;blue=lap;stage=advise;car=1;gap=150;closing=20;count=1;stamp=2'; Side.step(s,read,1)
 check(Side.get(s,'traffic') and Side.age(s,'traffic')==0,'live')
 Side.hold(s,40)
 Side.step(s,read,41.5)
 check(math.abs(Side.age(s,'traffic')-0.5)<1e-9,'age without the wait: '..tostring(Side.age(s,'traffic')))
 Side.hold(s,nil); Side.hold(nil,3)
end

-- 3. Nouvelle séance : l'avis d'AdvancedIA de la séance d'avant (jamais effacé) ne réarme pas la règle.
function T.tyrerule_reset_takes_the_old_notice_as_reference()
 local R=require('src/tyrerule')
 local function read() return nil end
 local s=R.new()
 local d={messageId=7,messageKind='pitCompound'}
 R.step(s,read,0,d)
 check(s.notice==true and s.ruleNow==true,'notice seen during the session')
 R.reset(s,true)
 R.step(s,read,1,d); R.step(s,read,2,d)
 check(s.notice==false and s.ruleNow==false,'old notice after a new session: reference only')
 d.messageId=8; R.step(s,read,3,d)
 check(s.notice==true,'a new notice counts')
 -- Reprise d'un rechargement à chaud dans la même séance : l'avis présent est lu.
 R.reset(s,false)
 R.step(s,read,4,d)
 check(s.notice==true,'hot reload resume: current notice read')
 -- Avis d'une autre sorte en référence : rien.
 R.reset(s,true); R.step(s,read,5,{messageId=9,messageKind='other'})
 check(s.notice==false,'other notice')
 -- Composés roulés par l'app : même forme que ceux de la clé (8 caractères au plus).
 local F={isRace=true,started=true}
 R.step(s,read,6,nil,F,{valid=true,pitlane=false},'SUPERSOFT;X',true)
 check(s.used['SUPERSOF'] and not s.used['SUPERSOFT;X'],'app names cleaned like the key')
end

-- 4. SetupLab : un texte illisible ne garde plus la valeur d'avant (contrat : illisible = inconnu).
function T.setuplab_unreadable_text_is_unknown()
 local S=require('src/setuplab')
 local A='v=1;kind=race;ver=v4;fuel=104.3;fpl=2.85;stint=35;compound=M;tune=idle;readyN=4;stamp=1;tid=7'
 local B='v=1;kind=race;ver=v4;fuel=104.3;fpl=2.85;stint=35;compound=M;tune=idle;readyN=4;stamp=2;tid=7'
 local C='v=1;kind=race;ver=v4;fuel=104.3;fpl=2.85;stint=35;compound=M;tune=idle;readyN=4;stamp=3;tid=8'
 local s=S.new()
 S.feed(s,A,0,1); S.feed(s,B,1,1)
 check(S.get(s) and S.fuelPerLap(s)==2.85,'accepted after a change')
 S.feed(s,'v=1;kind=garbage',2,1)
 check(S.get(s)==nil and S.fuelPerLap(s)==nil and s.live==false,'unreadable: unknown')
 S.feed(s,C,3,1)
 local tid=S.take(s)
 check(S.get(s) and tid==true,'readable again: accepted, counter rise kept across the unreadable text')
end

-- 5. Liaison : données du pont non ouvertes, raison donnée au journal.
function T.link_without_data_says_why()
 local Link=require('src/link')
 local k=Link.new(true,true,'')
 local h={heartbeat=1,bridgeVersion=Layout.version,closed=false}
 Link.step(k,h,nil,0.9)
 check(k.state~='version','first beat: reference only (frozen beat never alive)')
 h.heartbeat=2; Link.step(k,h,nil,1)
 check(k.state=='version' and k.reason=='data','version, data: '..k.state..' '..k.reason)
end

-- 6. Radio coupée pendant que l'app est coupée : le choix est gardé à la remise en marche.
function T.mute_toggled_while_the_app_is_off_is_kept()
 local app=boot()
 frames(0.5)
 app.set('enabled',false)
 check(app.voice.muted,'app off: muted')
 app.toggleMute()
 check(app.radioMuted==true,'mute chosen while off')
 app.set('enabled',true)
 check(app.voice.muted and app.radioMuted,'still muted once the app is back on')
 app.toggleMute()
 check(not app.voice.muted and not app.radioMuted,'unmuted')
 app.set('enabled',false); check(app.voice.muted,'off again: muted')
 app.set('enabled',true); check(not app.voice.muted,'back on: radio on')
end

-- 7. Journal : une nouvelle séance n'est pas un « redémarrage » ; un vrai redémarrage l'est.
function T.new_session_not_journaled_as_restart()
 local app=boot()
 H.cars[0].lapCount=3; H.sim.currentSessionTime=400000; frames(7)
 H.sim.currentSessionIndex=1; H.cars[0].lapCount=0; H.sim.currentSessionTime=1000; frames(1.5)
 local lines=journalLines('séance 1 :')
 check(#lines>=1 and not lines[1]:find('redémarrage',1,true),'new session: '..tostring(lines[1]))
 -- Même séance, temps qui recule : redémarrage.
 H.sim.currentSessionTime=60000; frames(4); H.sim.currentSessionTime=1000; frames(1.5)
 lines=journalLines('séance 1 :')
 check(lines[#lines]:find('(redémarrage)',1,true),'restart of the same session: '..lines[#lines])
 H.sim.currentSessionTime=nil; H.sim.currentSessionIndex=0
 check(app.errors.count==0,'errors: '..app.errors.last)
end

-- 9. Modules de la mise à jour illisibles : port inerte complet (bouton « notes » sans erreur).
function T.update_stub_has_open()
 local loaded=package.loaded
 local origU,origR=loaded['src/update'],loaded['src/remote']
 local preU=package.preload['src/update']
 loaded['src/update']=nil
 package.preload['src/update']=function() error('update unreadable') end
 local ok,err=pcall(function()
  local app=boot()
  frames(0.2)
  check(app.updatePort.ready==false and type(app.updatePort.open)=='function','stub port with open')
  local okAct,why=pcall(app.updateAct,'notes')
  check(okAct,'notes without update module: '..tostring(why))
 end)
 package.preload['src/update']=preU; loaded['src/update']=origU; loaded['src/remote']=origR
 if not ok then error(err,0) end
end

-- 10. Préchargement : les clips communs du spotter (voix de F/) sont préchargés avec ceux de l'ingénieur.
function T.warm_includes_the_spotter_shared_clips()
 local warmed={}
 patched('src/port','warm',function(orig) return function(list) for _,p in ipairs(list) do warmed[p]=true end; return orig(list) end end,function()
  boot()
 end)
 for _,id in ipairs({'red','contact','point','boxThisLap','carLeft'}) do
  local c=Catalog.clips[id]
  check(warmed[APP..'/vox/FR/'..c.FR],'engineer copy warmed: '..id)
  if Catalog.isShared[id] then check(warmed[APP..'/vox/FR/'..Catalog.femaleDir..c.FR],'spotter copy warmed: '..id)
  else check(not warmed[APP..'/vox/FR/'..Catalog.femaleDir..c.FR],'spotter-only clip has no F/ copy: '..id) end
 end
end

-- 8. Réglages d'avant la version 6 : marge absente ou déjà à 2 L = défaut, le tour de réserve reste.
function T.fuel_margin_migration_6()
 local Config=require('src/config')
 local function m(raw) local t=Config.load(raw); return t.fuelMargin,t.fuelReserve end
 local a,ar=m({schema=5})
 check(a==2 and ar==1,'no margin saved: 2 L + 1 lap: '..a..' '..ar)
 local b,br=m({schema=5,fuelMargin=2.0})
 check(b==2 and br==1,'2 L: 2 L + 1 lap: '..b..' '..br)
 local c,cr=m({schema=5,fuelMargin=1.0})
 check(c==2 and cr==1,'old default 1 L: 2 L + 1 lap: '..c..' '..cr)
 local d,dr=m({schema=5,fuelMargin=3.0})
 check(d==3 and dr==0,'hand-set 3 L: kept, no reserve lap: '..d..' '..dr)
 local e,er=m({schema=6,fuelMargin=3.0,fuelReserve=2})
 check(e==3 and er==2,'version 6: untouched')
end
return T

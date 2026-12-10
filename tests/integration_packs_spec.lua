-- Packs de langue (Beta 2.3.0) dans l'app réelle (SpotterEngineer.lua sur l'hôte CSP factice) : installation d'avant
-- les packs gardée en français, installation neuve en anglais, bouton du pack de la langue choisie dans l'en-tête,
-- pack installé de la fenêtre puis copié à l'arrêt et relu sans redémarrage, retrait. Variables : voir
-- tests/integration_spec.lua.
local H=HOST
local T={}
local check=require('tests/helpers').check
local Packs=require('src/packs')
local Catalog=require('src/catalog')
local Lang=require('src/lang')
local DT=1/30
local APP=H.appsDir..'/SpotterEngineer'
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
local function boot(opts)
 opts=opts or {}
 H.files={}; H.clock=0; H.storage={}; H.shared={}
 for _,rel in ipairs(VOX) do
  if not (opts.noFrench and rel:sub(1,3)=='FR/') then H.files[APP..'/vox/'..rel]='mp3' end
 end
 H.files[APP..'/manifest.ini']=APP_MANIFEST
 H.played={}; H.logs={}; H.texts={}; H.windowIds={}; H.audio={}; H.desktop=0; H.keys={}; H.mouse=vec2(-100,-100)
 H.sim.carsCount=1; H.sim.isPaused=false; H.sim.isReplayActive=false; H.sim.isSessionStarted=true; H.sim.currentSessionTime=nil
 H.sim.isMouseSteeringActive=false
 H.cars={[0]=car()}
 for k in pairs(script) do script[k]=nil end
 assert(load(APP_SOURCE,'@SpotterEngineer.lua'))()
 return SPE_TEST.app
end
local function frames(seconds) for _=1,math.max(1,math.floor(seconds/DT+0.5)) do H.clock=H.clock+DT; script.update(DT) end end
local function texted(pattern) for _,t in ipairs(H.texts) do if t:find(pattern) then return true end end return false end
local function release(code,version)
 local tag=code:lower()..'-'..version
 local base=Packs.download..tag..'/'
 return Packs.release({tag_name=tag,assets={{name='SpotterEngineer-'..code..'-'..version..'.zip',browser_download_url=base..'SpotterEngineer-'..code..'-'..version..'.zip',size=10},
  {name='SpotterEngineer-'..code..'-'..version..'.sha256',browser_download_url=base..'SpotterEngineer-'..code..'-'..version..'.sha256'}}})
end
function T.old_french_install_stays_french()
 local app=boot()
 check(app.cfg.language=='FR' and Lang.lang=='FR','vox/FR present, language never saved: French kept')
end
function T.fresh_install_is_english()
 local app=boot({noFrench=true})
 check(app.cfg.language=='EN' and Lang.lang=='EN','fresh install: English')
 check(app.voicePresent==app.voiceTotal and app.voiceTotal==Catalog.fileCount({'EN'}),'every English clip present: '..app.voicePresent..' / '..app.voiceTotal)
 H.space=vec2(860,640); H.texts={}; script.SPE__MAIN()
 check(not texted('INSTALL'),'English: no pack button')
end
function T.header_offers_the_pack_of_the_chosen_language()
 local app=boot()
 app.packs.remote={FR=release('FR','1.0.0')}
 H.space=vec2(860,640); H.texts={}; script.SPE__MAIN()
 check(texted('INSTALLER FRAN'),'French chosen, pack published, not installed: « Installer Français » in the header: '..table.concat(H.texts,'|'):sub(1,400))
 app.packs.installed.FR={version='1.0.0',name='Français'}
 H.texts={}; script.SPE__MAIN()
 check(not texted('INSTALLER FRAN') and not texted('METTRE À JOUR FRAN'),'installed and up to date: no button')
 app.packs.remote.FR=release('FR','1.0.1')
 H.texts={}; script.SPE__MAIN()
 check(texted('METTRE À JOUR FRAN'),'newer pack published: « Mettre à jour Français »')
 -- Section Langues : chaque langue, son état.
 app.view.tab='radio'; app.view.section.radio='languages'
 H.texts={}; script.SPE__MAIN()
 check(texted('English') and texted('Français') and texted('1%.0%.0') and texted('1%.0%.1'),'languages section: names and versions: '..table.concat(H.texts,'|'):sub(1,900))
end
-- Pack italien installé de la fenêtre : téléchargé en roulant, copié à l'arrêt (pause), relu sans redémarrage : choix
-- de la langue, radio en italien ; puis retiré : anglais.
function T.pack_installed_from_the_window_then_removed()
 local app=boot({noFrench=true})
 local text='meta.code=IT\nmeta.name=Italiano\nmeta.version=1.0.0\nmeta.catalog=1\nmeta.voice=it-IT-DiegoNeural\nmeta.femaleVoice=it-IT-IsabellaNeural\nrule.decimal=,\nui.appTitle=Spotter · Ingegnere\nclip.green=Bandiera verde.\n'
 local r=release('IT','1.0.0')
 local data=string.rep('z',10)
 local placed=0
 local port={ready=true}
 function port.get(url,_,cb)
  if url==r.zip.url then cb(nil,200,data) elseif url==r.sha.url then cb(nil,200,string.rep('a',64)..'  '..r.zip.name) else cb('404',404) end
 end
 function port.sha256() return string.rep('a',64) end
 function port.json(t) return t end
 function port.entries() return {'apps/lua/SpotterEngineer/vox/IT/01_green.wav','apps/lua/SpotterEngineer/lang/IT/pack.txt'} end
 function port.entry(_,name) return name:find('pack.txt',1,true) and text or 'x' end
 function port.stage(_,_,_,cb) cb(nil) end
 function port.place(code)
  placed=placed+1
  H.files[APP..'/vox/IT/01_green.wav']='mp3'; H.files[APP..'/lang/IT/pack.txt']=text
  return true,nil,{compared=2,copied=2,ms=1}
 end
 function port.removePack(code) H.files[APP..'/vox/IT/01_green.wav']=nil; H.files[APP..'/lang/IT/pack.txt']=nil; return true end
 app.packPort=port
 app.packs.remote={IT=r}
 app.packAct('install','IT')
 frames(0.5)
 check(placed==0 and app.packs.job.phase=='ready','driving: downloaded and verified, not copied')
 H.sim.isPaused=true; frames(0.2)
 check(placed==1 and app.packs.installed.IT and Catalog.has('IT') and Lang.has('IT'),'paused: copied and read again at once')
 local langs=app.languages()
 check(langs[1]=='EN' and langs[#langs]=='IT','Italian offered in the language choice')
 app.set('language','IT'); frames(0.1)
 check(Lang.t.appTitle=='Spotter · Ingegnere' and Lang.t.nav.home==Lang.base.nav.home,'Italian interface, English for the missing texts')
 app.test('spotter'); frames(0.2)
 local spoke=false
 for _,p in ipairs(H.played) do if p:find('/vox/IT/01_green.wav',1,true) then spoke=true end end
 check(spoke,'Italian radio from the installed clips')
 Packs.remove(app.packs,'IT'); frames(0.1)
 check(not Catalog.has('IT') and not Lang.has('IT') and Lang.lang=='EN','removed at the stop: English again')
 H.sim.isPaused=false
end
-- Beta 2.3.1 : copie par tranches vue de la fenêtre : avancement en pour cent, plus de bouton Annuler, puis installé.
function T.pack_copied_in_slices_shows_progress()
 local app=boot({noFrench=true})
 local text='meta.code=IT\nmeta.name=Italiano\nmeta.version=1.0.0\nmeta.catalog=1\nclip.green=Bandiera verde.\n'
 local r=release('IT','1.0.0')
 local data=string.rep('z',10)
 local port={ready=true}
 function port.get(url,_,cb)
  if url==r.zip.url then cb(nil,200,data) elseif url==r.sha.url then cb(nil,200,string.rep('a',64)..'  '..r.zip.name) else cb('404',404) end
 end
 function port.sha256() return string.rep('a',64) end
 function port.json(t) return t end
 function port.entries() return {'apps/lua/SpotterEngineer/vox/IT/01_green.wav','apps/lua/SpotterEngineer/lang/IT/pack.txt'} end
 function port.entry(_,name) return name:find('pack.txt',1,true) and text or 'x' end
 function port.stage(_,_,_,cb) cb(nil) end
 local slices=0
 function port.placer()
  local w={progress=0}
  function w.step()
   slices=slices+1; w.progress=slices/4
   if slices<4 then return nil end
   H.files[APP..'/vox/IT/01_green.wav']='mp3'; H.files[APP..'/lang/IT/pack.txt']=text
   return true,nil,{compared=2,copied=2,ms=8,slices=4,longest=2}
  end
  return w
 end
 app.packPort=port
 app.packs.remote={IT=r}
 app.packAct('install','IT')
 frames(0.1)
 -- Copie finale de l'app commencée (jusqu'au redémarrage) : la copie du pack attend.
 local phase=app.updater.phase
 app.updater.phase='restarting'
 H.sim.isPaused=true
 frames(0.1)
 check(slices==0 and app.packs.job.phase=='ready','app update restarting: the pack copy waits')
 app.updater.phase=phase
 H.clock=H.clock+DT; script.update(DT)
 check(slices==1 and app.packs.job.phase=='placing','paused: first slice of the copy')
 -- Copie du pack en cours (images suivantes) : la mise à jour de l'app n'avance pas (sa copie finale relance l'app ;
 -- à l'image où la copie du pack commence, la mise à jour est passée avant, et sa copie finale l'aurait retenue).
 local Up=require('src/update'); local tick=Up.tick; local ticks=0
 Up.tick=function(...) ticks=ticks+1; return tick(...) end
 local ready=app.updatePort.ready; app.updatePort.ready=true
 H.clock=H.clock+DT; local ok,err=pcall(script.update,DT)
 Up.tick=tick; app.updatePort.ready=ready; assert(ok,err)
 check(slices==2 and ticks==0,'app update held while the pack copy runs: '..ticks..' tick(s)')
 H.space=vec2(860,640); script.SPE__MAIN()
 app.view.tab='radio'; app.view.section.radio='languages'
 H.texts={}; script.SPE__MAIN()
 check(texted('50 %%'),'progress shown in the Italian row: '..table.concat(H.texts,'|'):sub(1,600))
 check(not texted('CANCEL') and not texted('Cancel'),'no Cancel button once the copy has started')
 frames(0.2)
 check(slices==4 and app.packs.installed.IT and Lang.has('IT'),'installed by the last slice, read again at once')
 H.sim.isPaused=false
end
return T

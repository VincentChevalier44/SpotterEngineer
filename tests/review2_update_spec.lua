-- Mise à jour, seconde relecture : promotion de la version précédente en échec (rien d'effacé, retour arrière gardé),
-- current/ non promu repris par le retour arrière, AdvancedIA sans pont, manifeste avec marque d'ordre UTF-8, noms de
-- périphériques, versions « Beta x.y.z » et mineures à deux chiffres. Vrai port (src/remote.lua) sur l'imitation de CSP
-- (tests/updatefake.lua).
if rawget(_G,'ac')==nil then rawset(_G,'ac',{}) end
local Up=require('src/update')
local Remote=require('src/remote')
-- Vérification d'un bloc dans ces tests (Beta 2.2.5 : une étape par image en jeu, vue par UPDATE_REMOTE_VERIFY_FRAMES).
Remote.stepFrames=false
local Fake=require('tests/updatefake')
local tests={}
Remote.compareSlice=math.huge
local BOM='\239\187\191'

-- Imitation posée, toujours retirée (même quand une vérification échoue).
local function withFake(body)
 local f=Fake.install({})
 local ok,err=pcall(body,f)
 f.restore(); assert(ok,err)
end
local function events(u) local text={}; for i,e in ipairs(Up.take(u,{})) do text[i]=e[1]..' '..e[2] end; return table.concat(text,'\n') end
-- Installation par le vrai port, panne posée par setup juste avant la copie finale ; renvoie l'état et les événements.
local function install(f,setup,from,to)
 f.app(from or '1.33'); f.release(to or '1.34')
 local p=Remote.new(function() end)
 local u=Up.new(Up.label(from or '1.33')); Up.start(u,p,Up.recover(p))
 Up.check(u,p,0); Up.install(u,p,true); assert(u.phase=='ready','pret : '..tostring(u.phase)..' '..tostring(u.detail))
 if setup then setup(f) end
 Up.tick(u,p,true,10)
 assert(u.phase=='restarting','copie : '..tostring(u.phase))
 return u,events(u)
end
-- Lancement suivant : reprise au chargement (nouveau port, comme à chaque lancement).
local function launch() local p=Remote.new(function() end); return Up.recover(p),p end
local function installed(f) return Up.manifestVersion(f.files[f.root..'/manifest.ini']) end
-- Deux démarrages manqués de la version installée : le troisième lancement la défait.
local function twoFailedStarts()
 local r1=launch(); local r2=launch(); assert(r1==nil and r2==nil,'demarrages comptes')
 return (launch())
end

-- Renommage de current/ en backup/ fait, mais liste de backup/ illisible un instant : la copie n'est jamais effacée
-- (avant : backup/ vidé, puis copie depuis un current/ disparu ; retour automatique impossible, « bootfailed »).
tests.PROMOTE_RENAMED_BUT_UNREAD_KEEPS_COPY=function()
 withFake(function(f)
  local _,text=install(f,function() f.noload[f.work..'/backup/.files']=true end)
  assert(text:find('version precedente non gardee',1,true),text)
  f.noload[f.work..'/backup/.files']=nil
  -- Version de départ gardée : dans current/ (remis en place) et dans backup/ (copie vérifiée, liste relue ensuite).
  assert(f.files[f.work..'/current/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/backup/SpotterEngineer.lua']=='main 1.33')
  local r=twoFailedStarts()
  assert(r and r.outcome=='autorollback','retour automatique : '..tostring(r and r.outcome))
  assert(installed(f)=='1.33' and f.files[f.root..'/SpotterEngineer.lua']=='main 1.33' and f.files[f.root..'/src/ui.lua']=='ui 1.33')
 end)
end
-- Même panne, et current/ ne peut pas être remis en place : backup/ est laissé tel quel (seule copie), jamais vidé.
tests.PROMOTE_MOVE_BACK_REFUSED_LEAVES_BACKUP=function()
 withFake(function(f)
  install(f,function() f.noload[f.work..'/backup/.files']=true; f.failMoveTo='SpotterEngineer-update/current' end)
  f.noload[f.work..'/backup/.files']=nil; f.failMoveTo=nil
  assert(f.files[f.work..'/backup/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/backup/.over']=='1.34')
  local r=twoFailedStarts()
  assert(r and r.outcome=='autorollback','retour automatique : '..tostring(r and r.outcome))
  assert(installed(f)=='1.33' and f.files[f.root..'/SpotterEngineer.lua']=='main 1.33')
 end)
end
-- Renommage et copie vers backup/ refusés à l'installation : current/ reste complet (version de départ, .over = version
-- installée). Panne passée : promu au retour automatique (avant : « bootfailed »), ou au lancement suivant pour le
-- bouton de retour arrière.
tests.UNPROMOTED_CURRENT_PROMOTED_LATER=function()
 withFake(function(f)
  local _,text=install(f,function() f.failDirMove=true; f.failCopy='SpotterEngineer-update/backup/' end)
  assert(text:find('version precedente non gardee',1,true),text)
  f.failDirMove=nil; f.failCopy=nil
  assert(f.files[f.work..'/current/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/current/.over']=='1.34')
  local r=twoFailedStarts()
  assert(r and r.outcome=='autorollback','retour automatique : '..tostring(r and r.outcome))
  assert(installed(f)=='1.33' and f.files[f.root..'/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/backup/SpotterEngineer.lua']=='main 1.33')
 end)
 withFake(function(f)
  install(f,function() f.failDirMove=true; f.failCopy='SpotterEngineer-update/backup/' end)
  f.failDirMove=nil; f.failCopy=nil
  local r,p=launch(); assert(r==nil)
  local u=Up.new('1.34'); Up.start(u,p,r)
  assert(u.previous=='1.33','retour propose : '..tostring(u.previous))
  assert(f.files[f.work..'/backup/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/current/SpotterEngineer.lua']==nil)
  assert(Up.rollback(u,p,true)); Up.tick(u,p,true,20)
  assert(u.phase=='restarting' and installed(f)=='1.33' and f.files[f.root..'/src/ui.lua']=='ui 1.33')
 end)
end
-- Panne qui dure (promotion toujours refusée) : retour automatique copié depuis current/ tel quel ; coupé en route, il
-- est repris au lancement suivant depuis current/ (jamais « failed » puis « gaveup »).
tests.UNPROMOTED_CURRENT_DIRECT_AND_RESUMED=function()
 withFake(function(f)
  install(f,function() f.failDirMove=true; f.failCopy='SpotterEngineer-update/backup/' end)
  local r=twoFailedStarts()
  assert(r and r.outcome=='autorollback','direct : '..tostring(r and r.outcome))
  assert(installed(f)=='1.33' and f.files[f.root..'/SpotterEngineer.lua']=='main 1.33')
 end)
 withFake(function(f)
  install(f,function() f.failDirMove=true; f.failCopy='SpotterEngineer-update/backup/' end)
  launch(); launch()
  f.locked[f.root..'/src/ui.lua']=true
  local r=launch()
  assert(r and r.outcome=='failed' and r.kind=='rollback','coupe : '..tostring(r and r.outcome))
  f.locked[f.root..'/src/ui.lua']=nil
  r=launch()
  assert(r and r.outcome=='completed' and r.kind=='rollback' and r.restart,'repris : '..tostring(r and r.outcome))
  assert(installed(f)=='1.33' and f.files[f.root..'/src/ui.lua']=='ui 1.33' and f.files[f.root..'/SpotterEngineer.lua']=='main 1.33')
  assert(launch()==nil,'rien de plus a reprendre')
 end)
end
-- Nettoyage : current/ non promu gardé même avec une sauvegarde plus ancienne complète dans backup/ (avant : effacé dès
-- le premier démarrage réussi, seule copie de la version de départ perdue) ; rien de faux proposé tant que la panne dure.
tests.TIDY_KEEPS_UNPROMOTED_CURRENT=function()
 withFake(function(f)
  local b=f.work..'/backup/'
  f.files[b..'manifest.ini']='[ABOUT]\nVERSION=1.32\n'; f.files[b..'SpotterEngineer.lua']='main 1.32'
  f.files[b..'.files']='SpotterEngineer.lua\nmanifest.ini'; f.files[b..'.over']='1.33'
  install(f,function() f.failDirMove=true; f.failDelete='SpotterEngineer-update/backup/'; f.failCopy='SpotterEngineer-update/backup/' end)
  local r,p=launch(); assert(r==nil)
  local u=Up.new('1.34'); Up.start(u,p,r)
  assert(u.previous==nil,'1.32 jamais proposee par-dessus 1.34')
  p.bootOk(); Up.tidy(u,p)
  assert(f.files[f.work..'/current/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/current/.files'],'current garde')
  -- Panne passée : current/ promu, l'ancienne sauvegarde remplacée.
  f.failDirMove=nil; f.failDelete=nil; f.failCopy=nil
  r,p=launch(); u=Up.new('1.34'); Up.start(u,p,r)
  assert(u.previous=='1.33' and f.files[b..'SpotterEngineer.lua']=='main 1.33')
 end)
end
-- Retour arrière au clic : current/ porte alors la version quittée (plus récente, .over = version rétablie) : jamais
-- prise pour une promotion refusée (aucun « retour » vers la version plus récente), effacée au nettoyage.
tests.ROLLBACK_COPY_NOT_TAKEN_AS_UNPROMOTED=function()
 withFake(function(f)
  install(f)
  local r,p=launch(); local u=Up.new('1.34'); Up.start(u,p,r)
  assert(u.previous=='1.33'); p.bootOk(); Up.tidy(u,p)
  assert(Up.rollback(u,p,true)); Up.tick(u,p,true,20)
  assert(u.phase=='restarting' and installed(f)=='1.33')
  assert(f.files[f.work..'/current/SpotterEngineer.lua']=='main 1.34' and f.files[f.work..'/current/.over']=='1.33')
  r,p=launch(); u=Up.new('1.33'); Up.start(u,p,r)
  assert(u.previous==nil,'propose : '..tostring(u.previous))
  assert(f.files[f.work..'/backup/SpotterEngineer.lua']=='main 1.33' and f.files[f.work..'/current/SpotterEngineer.lua']==nil,'current efface')
 end)
end
-- AdvancedIA installé sans pont (manifeste, pas de src/bridge_layout.lua) : « mettez d'abord AdvancedIA à jour »
-- (aaiOld), jamais « AdvancedIA introuvable ».
tests.COMPANION_WITHOUT_BRIDGE_IS_OLD=function()
 local ok,why=Up.compatible('L.version=1',''); assert(not ok and why=='aaiOld')
 ok,why=Up.compatible('L.version=1',nil); assert(not ok and why=='aaiMissing')
 withFake(function(f)
  f.app('1.33'); f.release('1.34')
  f.files[f.aaiRoot..'src/bridge_layout.lua']=nil
  local p=Remote.new(function() end)
  assert(p.companionLayout()=='')
  local u=Up.new('1.33'); Up.start(u,p,Up.recover(p))
  Up.check(u,p,0); Up.install(u,p,true)
  assert(u.error=='aaiOld' and Up.view(u,true)=='aaiOld','refus : '..tostring(u.error))
  assert(f.files[f.work..'/next/apps/lua/SpotterEngineer/manifest.ini']==nil and f.reloads==0)
  -- Sans manifeste : AdvancedIA absent, comme avant.
  f.files[f.aaiRoot..'manifest.ini']=nil
  assert(p.companionLayout()==nil)
 end)
end
-- Manifeste réenregistré avec une marque d'ordre UTF-8 : version et clés lues quand même (installée comprise).
tests.MANIFEST_WITH_BOM=function()
 assert(Up.manifestVersion(BOM..'VERSION=1.2\n')=='1.2')
 assert(Up.manifestVersion(BOM..'[ABOUT]\nNAME=SpotterEngineer\nVERSION=Beta 2.1.1\n')=='2.1.1')
 assert(Up.manifestKey(BOM..'REQUIRES_ADVANCEDIA=Beta 2.0.2\nVERSION=1\n','REQUIRES_ADVANCEDIA')=='Beta 2.0.2')
 assert(Up.manifestVersion('X'..BOM..'VERSION=1.2\n')==nil,'marque au milieu : jamais retiree')
 withFake(function(f)
  f.app('1.33'); f.files[f.root..'/manifest.ini']=BOM..f.files[f.root..'/manifest.ini']
  assert(Remote.new(function() end).installedVersion()=='1.33')
 end)
end
-- Noms de périphériques de Windows : CONIN$, CONOUT$ et COM¹…LPT³ (chiffres en exposant) refusés comme CON ou COM1.
tests.SAFE_REL_DEVICE_NAMES=function()
 for _,bad in ipairs({'CONIN$','conout$.txt','src/CONIN$','vox/Conout$.wav','COM\194\185','lpt\194\178.txt','src/com\194\179.lua','COM1','nul.txt'}) do
  assert(not Up.safeRel(bad),'refuse : '..bad)
  assert(not Up.content({Up.prefix..bad}),'paquet refuse : '..bad)
 end
 for _,good in ipairs({'conin.txt','console.lua','com10.txt','src/com.lua','vox/lpt.wav','src/a$b.lua'}) do assert(Up.safeRel(good),'accepte : '..good) end
end
-- Versions « Beta x.y.z » et mineures à deux chiffres : comparées nombre par nombre, jamais comme du texte.
tests.VERSIONS_BETA_AND_TWO_DIGITS=function()
 assert(Up.newer('2.10','2.9') and not Up.newer('2.9','2.10') and Up.newer('2.1.10','2.1.9'))
 assert(Up.newer('Beta 2.10.0','Beta 2.9.12') and Up.newer('v2.10','Beta 2.9') and not Up.newer('Beta 2.9','v2.10'))
 assert(not Up.newer('Beta 2.10','2.10.0') and not Up.newer('v2.10.0','Beta 2.10'))
 assert(Up.label('Beta 2.10')=='2.10' and Up.label('Beta 2.1.1')=='2.1.1' and Up.label('v2.10.0')=='2.10.0')
 assert(Up.manifestVersion('[ABOUT]\nVERSION=Beta 2.10\n')=='2.10')
 local base=Up.download..'v2.10.0/'
 local r=Up.release({tag_name='v2.10.0',draft=false,prerelease=false,published_at='2026-11-16T10:00:00Z',html_url=Up.page..'/tag/v2.10.0',body='',
  assets={{name='SpotterEngineer-2.10.0.zip',size=10,browser_download_url=base..'SpotterEngineer-2.10.0.zip'},
   {name='SpotterEngineer-2.10.0.sha256',size=90,browser_download_url=base..'SpotterEngineer-2.10.0.sha256'}}})
 assert(r and r.version=='2.10.0' and r.zip.name=='SpotterEngineer-2.10.0.zip')
 -- Up.fresh garde sa réponse dans la version publiée : une table par cas.
 local u=Up.new('2.9'); u.release=r; assert(Up.fresh(u))
 u=Up.new('2.10.0'); u.release={version=r.version}; assert(not Up.fresh(u))
 u=Up.new('Beta 2.9.12'); u.release={version=r.version}; assert(Up.fresh(u))
end
-- Bout en bout : Beta 2.9 installée, Beta 2.10 publiée (tag v2.10) : proposée, installée, repère et démarrage surveillé
-- en numéros, retour arrière proposé vers 2.9, puis retour automatique après deux démarrages manqués.
tests.REMOTE_BETA_TWO_DIGIT_MINOR=function()
 withFake(function(f)
  local u=install(f,nil,'Beta 2.9','Beta 2.10')
  assert(u.installed=='2.9' and u.target=='2.10' and installed(f)=='2.10')
  assert(f.files[f.work..'/installing.txt']==nil and f.files[f.work..'/updated.txt']=='update 2.9 -> 2.10')
  assert(f.files[f.work..'/boot.txt']=='2.10\n0\n2.9')
  local r,p=launch(); assert(r==nil)
  local v=Up.new('2.10'); Up.start(v,p,r)
  assert(v.updated and v.updated.kind=='update' and v.updated.from=='2.9' and v.updated.to=='2.10' and v.previous=='2.9')
  assert(launch()==nil)
  r=launch()
  assert(r and r.outcome=='autorollback' and r.from=='2.10' and r.to=='2.9','retour automatique : '..tostring(r and r.outcome))
  assert(installed(f)=='2.9' and f.files[f.root..'/SpotterEngineer.lua']=='main Beta 2.9')
 end)
end
-- Deuxième tour (16/11/2026) : backup/ ancien d'un retour arrière (1.33 par-dessus 1.40) et promotion de 1.33 -> 1.34
-- manquée (liste de current/ illisible un instant, ou backup/ intouchable) : le retour arrière automatique reprend
-- current/ (1.33 par-dessus 1.34), jamais ce backup/ (version mêlée).
function tests.STALE_BACKUP_NOT_TAKEN_FOR_AUTO_ROLLBACK()
 local function run(setup)
  withFake(function(f)
   f.app('1.33'); f.release('1.34')
   local b=f.work..'/backup/'
   f.files[b..'manifest.ini']='[ABOUT]\nVERSION=1.33\n'; f.files[b..'SpotterEngineer.lua']='main 1.33'
   f.files[b..'.files']='SpotterEngineer.lua\nmanifest.ini'; f.files[b..'.over']='1.40'
   local p=Remote.new(function() end)
   local u=Up.new('1.33'); Up.start(u,p,Up.recover(p))
   Up.check(u,p,0); Up.install(u,p,true); assert(u.phase=='ready',u.phase)
   setup(f,p)
   Up.tick(u,p,true,10); assert(u.phase=='restarting',u.phase)
   f.noload={}; f.failDirMove=nil; f.failCopy=nil; f.failDelete=nil
   local function launch() return Up.recover(Remote.new(function() end)) end
   launch(); launch(); local r=launch()
   assert(r and r.outcome=='autorollback',tostring(r and r.outcome))
   assert(f.files[f.root..'/src/ui.lua']=='ui 1.33' and f.files[f.root..'/src/update.lua']=='update 1.33','mixed version: '..tostring(f.files[f.root..'/src/ui.lua']))
  end)
 end
 run(function(f,p) local place=p.place; p.place=function(...) local a,b,c=place(...); f.noload[f.work..'/current/.files']=true; return a,b,c end end)
 run(function(f) f.failDirMove=true; f.failDelete='SpotterEngineer-update/backup/'; f.failCopy='SpotterEngineer-update/backup/' end)
end
return tests

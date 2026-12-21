-- Lancer depuis la racine dans un interpréteur dédié. Aucun accès réseau ou disque
-- pour les données du jeu. Tous les chemins désignent une table en mémoire.
local U=require('src/update')
local PK=require('src/packs')
local PackPort=require('src/packport')
local Remote=require('src/remote')
local oldIO=io
ac={}
local restarted=false
local checks=0
local function check(value,msg) assert(value,msg); checks=checks+1 end

local appPath='apps/lua/SpotterEngineer';local statePath='state';local updatePath=statePath..'/SpotterEngineer-update';local packPath=statePath..'/SpotterEngineer-packs'
local nd=updatePath..'/next/'..appPath;
local fs={};local noDelete={};local noMove={};local noCopy={};local replies={}
local function list(directory)
 local prefix=directory..'/';local items={}
 for key in pairs(fs) do if key:sub(1,#prefix)==prefix then local name=key:sub(#prefix+1):match('^[^/]+');if name then items[name]=#key>(#prefix+#name) end end end
 return items
end
local function subfiles(folder)
 local names={}
 for k in pairs(fs) do if k:sub(1,#folder+1)==folder..'/' then names[#names+1]=k end end
 table.sort(names);return names
end
-- Toutes les opérations sont limitées à la table locale fs.
io={
 fileExists=function(k)return fs[k]~=nil end,
 load=function(k,empty)return fs[k] or empty end,
 save=function(k,x)fs[k]=x;return true end,
 scanDir=function(k,filter,cb) for file,isDir in pairs(list(k)) do cb(file,{isDirectory=isDir}) end end,
 deleteFile=function(k)if noDelete[k] then return false end;fs[k]=nil;return true end,
 deleteDir=function()return true end,
 copyFile=function(from,to)if noCopy[to] or not fs[from] then return false end;fs[to]=fs[from];return true end,
 move=function(from,to,overwrite)
  if noMove[to] then return false end
  if fs[from]~=nil then fs[to]=fs[from];fs[from]=nil;return true end
  local arr=subfiles(from);if #arr==0 then return false end
  for _,s in ipairs(arr) do fs[to..s:sub(#from+1)]=fs[s];fs[s]=nil end
  return true
 end,createDir=function()return true end,createFileDir=function()return true end,
 scanZip=function()return {} end,loadFromZip=function()return '' end,
 extractFromZipAsync=function(data,dest,opts,cb)replies[#replies+1]={data=data,dest=dest,cb=cb} end
}
ac.FolderID={ScriptOrigin='ap',ExtCfgState='st'};ac.getFolder=function(id)if id=='ap' then return appPath elseif id=='st' then return statePath end end
ac.checksumSHA256=function() return string.rep("a",64) end;ac.restartApp=function()restarted=true end
web={get=function() error('réseau interdit pendant ce test') end}; JSON={parse=function()return {} end}
local rp=require('src/remote').new(nil);local pp=require('src/packport').new()
assert(rp.ready and pp.ready)
local function initUpdate()
 fs[appPath..'/manifest.ini']='VERSION=Beta 2.3.2'
 fs[appPath..'/src/bridge_layout.lua']='L.version=2'
 fs[appPath..'/src/a.lua']='A0'
 fs[appPath..'/src/b.lua']='B0'
 fs['apps/lua/AdvancedIA/manifest.ini']='VERSION=Beta 2.1.0'
 fs['apps/lua/AdvancedIA/src/bridge_layout.lua']='L.version=2'
 fs[nd..'/manifest.ini']='VERSION=Beta 2.3.3'
 fs[nd..'/src/a.lua']='A1'
 fs[nd..'/src/b.lua']='B1'
 fs[nd..'/src/bridge_layout.lua']='L.version=2'
 fs[nd..'/.files']='src/a.lua\nsrc/b.lua\nsrc/bridge_layout.lua\nmanifest.ini'
 local u=U.new('2.3.2')
 u.phase='ready';u.release={version='2.3.3',staged=true}
 return u
end

local function clear()
 fs={}; noDelete={}; noMove={}; noCopy={}; restarted=false; replies={}
 rp=Remote.new(); pp=PackPort.new()
end
local function finish(task)
 for _=1,100 do
  local ok,why,info=task.step(0)
  if ok~=nil then return ok,why,info end
 end
 error('travail bloqué')
end
local function zip(port,files)
 local names={}
 for name in pairs(files) do names[#names+1]=name end
 table.sort(names)
 port.entry=function(_,name) return files[name:sub(#U.prefix+1)] end
 local response=false
 port.stage('zip','FR',names,function(err) response=err or true end)
 local request=replies[#replies]
 for k,v in pairs(files) do fs[request.dest..'/'..U.prefix..k]=v end
 request.cb(nil)
 for _=1,10 do port.runDeferred() end
 check(response==true,tostring(response))
 return names
end
local v1='meta.code=FR\nmeta.version=1.0.0\n'
local v2='meta.code=FR\nmeta.version=1.1.0\n'
local a,b,meta='vox/FR/01_a.wav','vox/FR/F/02_b.wav','lang/FR/pack.txt'
local function previous()
 clear()
 fs[appPath..'/'..a]='A';fs[appPath..'/'..b]='B';fs[appPath..'/'..meta]=v1
end
local function intact()
 check(fs[appPath..'/'..a]=='A' and fs[appPath..'/'..b]=='B','anciens clips')
 check(fs[appPath..'/'..meta]==v1,'ancien manifeste')
 check(fs[packPath..'/transaction.txt']==nil,'journal fermé')
end
local pack={[a]='A2',[b]='B2',[meta]=v2}

-- L'échec du deuxième clip restaure le premier. Un rechargement pendant une
-- tranche restaure aussi la version complète, quel que soit le type de travail.
previous()
local order=zip(pp,pack)
noMove[appPath..'/'..b]=true
local ok,why=finish(pp.placer('FR',order))
check(not ok and why==b,'échec signalé sur le bon chemin')
intact()
previous()
local work=pp.placer('FR',zip(pp,pack))
check(work.step(0)==nil and fs[appPath..'/'..a]=='A2','première tranche')
check(PackPort.new().recover(),'reprise après coupure de la copie')
intact()
previous()
work=pp.remover('FR')
check(work.step(0)==nil and fs[appPath..'/'..meta]==nil,'retrait en cours')
check(PackPort.new().recover(),'reprise après coupure du retrait')
intact()

-- Une panne persistante au redémarrage ne doit pas exposer deux versions de FR.
previous()
work=pp.placer('FR',zip(pp,pack))
check(work.step(0)==nil,'copie partielle simulée')
local marker=packPath..'/transaction.txt'
local id=assert(fs[marker]:match('FR (.+)$'))
fs[appPath..'/'..a..'.spe-'..id]='écriture incomplète'
fs[appPath..'/lang/DE/pack.txt']='meta.code=DE\nmeta.version=1.0.0'
noMove[appPath..'/'..a]=true
local m=PK.new()
local received={}
PK.loadInstalled(m,PackPort.new(),function(code) received[code]=true end)
check(m.recoveryError and fs[marker] and not received.FR and received.DE,'seule la langue en cause est suspendue')
check(not PK.remove(m,'DE'),'pas de seconde transaction')
check(not fs[appPath..'/'..a..'.spe-'..id],'fichier temporaire attribuable à cette tentative retiré')
noMove={}
PK.loadInstalled(m,PackPort.new(),function(code) received[code]=true end)
check(not m.recoveryError and received.FR and received.DE,'restauration à la prochaine ouverture')
intact()
previous()
fs[marker]='incomplet'
local hidden=PK.new()
PK.loadInstalled(hidden,PackPort.new(),function() error('état non vérifié') end)
check(hidden.recoveryError and not next(hidden.installed),'journal incomplet')
previous()
local own='vox/FR/souvenir.wav'
fs[appPath..'/'..own]='perso'
local conflict=zip(pp,{[a]='A2',[own]='autre',[meta]=v2})
check(not finish(pp.placer('FR',conflict)) and fs[appPath..'/'..own]=='perso','collision avec un son personnel')
intact()

-- Personnalisation hors catalogue et fichier en lecture seule.
previous()
local personal={'lang/FR/notes.txt','lang/FR/archives/original.txt','vox/FR/souvenir.wav','vox/FR/notes.txt'}
for _,name in ipairs(personal) do fs[appPath..'/'..name]='perso' end
noDelete[appPath..'/'..b]=true
ok,why=finish(pp.remover('FR'))
check(not ok and why==b,'suppression refusée')
intact()
noDelete={}
local removed,_,info=finish(pp.remover('FR'))
check(removed and info.removed==2,'suppression comptée')
for _,name in ipairs(personal) do check(fs[appPath..'/'..name]=='perso','préserver '..name) end
check(#pp.orphans()==0,'aucun faux pack orphelin')
check(not pp.remover('EN') and not pp.remover('../'),'suppression bornée à un pack')
check(not PK.contents({U.prefix..'lang/EN/pack.txt'},'EN'),'anglais intégré')

-- L'annulation et le délai expiré ne peuvent pas être défaits par un rappel tardif.
local function download()
 local m=PK.new()
 m.remote={FR={version='1.0.0',code='FR',zip={url='local',size=1,name='f.zip'},sha={url='sha'}}}
 local cb
 local p={stage=function(_,_,_,f) cb=f end,sha256=function() return string.rep('a',64) end,
  entry=function() return v1 end,entries=function() return {U.prefix..meta} end,
  get=function(url,_,f) f(nil,200,url=='local' and 'x' or string.rep('a',64)..'  f.zip') end,
  place=function() error('copie tardive interdite') end}
 check(PK.install(m,p,'FR',0) and m.job.phase=='staging','vérification différée')
 return m,p,cb
end
local state,port,late=download()
check(PK.cancel(state),'annulation avant copie')
late(nil); PK.tick(state,port,true,182)
check(state.job==nil,'annulation définitive')
state,port,late=download()
PK.tick(state,port,false,181);late(nil);PK.tick(state,port,true,182)
check(state.job.phase=='failed' and state.job.error=='net','expiration définitive')
previous()
local called=false
pp.stage('old','FR',order,function() called=true end)
local old=replies[1]
pp.discard();order=zip(pp,pack)
check(old.dest~=replies[2].dest,'extractions isolées')
old.cb(nil);check(not called,'ancienne extraction ignorée')
local latest=replies[2].dest..'/'..U.prefix..a
fs[latest]='changé'
check(not finish(pp.placer('FR',order)),'modification pendant attente rejetée')
intact()

-- Imports réels, commentaires, dépendances protégées, code illisible.
local entries={}
for _,rel in ipairs(U.required) do entries[#entries+1]=U.prefix..rel end
check(U.content(entries,true),'paquet de base')
for _,rel in ipairs({'lang/FR/pack.txt','VOX/DE/test.wav','vox/FR/01.wav','.files','.checksums','.over'}) do
 entries[#entries+1]=U.prefix..rel
 check(not U.content(entries,true),'hors périmètre : '..rel)
 entries[#entries]=nil
end
local example=[====[
 -- require('src/exemple')
 --[=[require('src/absent')]=]
 local note="require('src/aucun')"
 local ok,m=pcall(require, "src/remote")
 local x=require 'src/update'
 local y=require [[src/bridge_layout]]
]====]
check(U.requires(entries,function()return example end),'imports valides')
for _,expr in ipairs({'pcall(require,"src/inconnu")','require "src/inconnu"',"require ( 'src/inconnu' )"}) do
 local valid,missing=U.requires(entries,function()return example..'\n'..expr end)
 check(not valid and missing=='src/inconnu','dépendance manquante')
end
check(not U.requires(entries,function()end),'source illisible')

-- Une sauvegarde doit être relue avant l'installation et le retour doit rester
-- compatible avec le pont au moment où la voiture s'immobilise.
clear()
local u=initUpdate()
local cp=io.copyFile
io.copyFile=function(src,dst,...)
 local done=cp(src,dst,...)
 if dst==updatePath..'/current/src/a.lua' then fs[dst]='' end
 return done
end
U.tick(u,rp,true,0);io.copyFile=cp
check(u.phase=='failed' and rp.installedVersion()=='2.3.2' and not restarted,'sauvegarde illisible')
clear();u=initUpdate()
fs[nd..'/src/b.lua']=''
check(not rp.sourceComplete('next'),'source vide')
U.tick(u,rp,true,0)
check(u.phase=='failed' and fs[appPath..'/src/a.lua']=='A0','pas de placement partiel')
-- L'installation est encore réversible quand le disque refuse la surveillance.
clear();u=initUpdate()
local save=io.save
io.save=function(k,...)
 if k==updatePath..'/boot.txt' then return false end
 return save(k,...)
end
U.tick(u,rp,true,0)
io.save=save
check(u.phase=='failed' and rp.installedVersion()=='2.3.2' and not restarted,'surveillance refusée')
check(rp.marker()==nil and fs[appPath..'/src/a.lua']=='A0','aucun début de copie')
clear();u=initUpdate()
noMove[appPath..'/src/b.lua']=true
U.tick(u,rp,true,0)
check(u.phase=='failed' and rp.boot()==nil and rp.marker()==nil,'surveillance levée après annulation')
check(fs[appPath..'/src/a.lua']=='A0' and fs[appPath..'/src/b.lua']=='B0','retour complet après échec')
clear();u=initUpdate();U.tick(u,rp,true,0)
check(u.phase=='restarting' and restarted and rp.boot()=='2.3.3','installation complète')
check(rp.bootOk('2.3.2')==false and rp.boot()=='2.3.3','ne pas confirmer une version pas encore lancée')
local nextApp=U.new('2.3.3')
U.start(nextApp,rp,U.recover(rp))
check(U.rollback(nextApp,rp,'still'),'demande de retour')
U.tick(nextApp,rp,'still',0)
fs['apps/lua/AdvancedIA/src/bridge_layout.lua']='L.version=3'
U.tick(nextApp,rp,'still',U.stopHold+.1)
check(nextApp.phase=='failed' and rp.installedVersion()=='2.3.3','nouveau pont incompatible')
fs[updatePath..'/backup/src/a.lua']='inattendu'
check(not rp.sourceComplete('backup'),'intégrité du retour')
clear()
local n=0
for i=1,2 do rp.stage('v'..i,{'manifest.ini'},function() n=n+1 end) end
check(replies[1].dest~=replies[2].dest,'extractions de mises à jour séparées')
replies[1].cb(nil);check(n==0,'ancien téléchargement sans effet')
clear();u=U.new('2.3.2')
u.release={version='2.3.3'}
local attempts=0
rp.get=function(_,_,cb) attempts=attempts+1;cb(nil,404,'') end
check(U.check(u,rp,200) and u.release==nil and u.phase=='none','version retirée')
check(not U.install(u,rp,true) and attempts==1,'version précédente indisponible')

-- Relecture du 21/12/2026 (REV-25) : version minimale d'AdvancedIA exigée par le manifeste, même avec le même pont.
clear();u=initUpdate()
fs[nd..'/manifest.ini']='VERSION=Beta 2.3.3\nREQUIRES_ADVANCEDIA=Beta 2.1.1'
U.tick(u,rp,true,0)
check(u.phase=='failed' and u.error=='aaiOld' and u.release.needs=='Beta 2.1.1','AdvancedIA plus ancien que la version requise')
check(rp.installedVersion()=='2.3.2' and not restarted and fs[appPath..'/src/a.lua']=='A0','rien de copié')
clear();u=initUpdate()
fs[nd..'/manifest.ini']='VERSION=Beta 2.3.3\nREQUIRES_ADVANCEDIA=Beta 2.1.0'
U.tick(u,rp,true,0)
check(u.phase=='restarting' and rp.installedVersion()=='2.3.3','version requise atteinte')
clear();u=initUpdate()
fs['apps/lua/AdvancedIA/manifest.ini']='NAME=AdvancedIA'
fs[nd..'/manifest.ini']='VERSION=Beta 2.3.3\nREQUIRES_ADVANCEDIA=Beta 2.1.1'
U.tick(u,rp,true,0)
check(u.phase=='restarting','version installée illisible : le pont seul décide')
-- Copie interrompue puis pont d'AdvancedIA passé de v2 à v3 avant la relance : la version de départ est remise.
clear();u=initUpdate()
check(rp.snapshot('next') and rp.mark('update 2.3.2 -> 2.3.3'),'copie préparée')
fs['apps/lua/AdvancedIA/src/bridge_layout.lua']='L.version=3'
local back=U.recover(rp)
check(back.outcome=='restored' and back.refused=='aaiNewer' and back.restart,'reprise refusée par le nouveau pont')
check(rp.installedVersion()=='2.3.2' and fs[appPath..'/src/a.lua']=='A0' and not rp.marker(),'version de départ en place')
local _,said=U.recoverText(back)
check(said:find('incompatible',1,true)~=nil,'raison dite au journal')
clear();u=initUpdate()
check(rp.snapshot('next') and rp.mark('update 2.3.2 -> 2.3.3'),'copie préparée')
back=U.recover(rp)
check(back.outcome=='completed' and rp.installedVersion()=='2.3.3','reprise terminée avec le même pont')

-- Relecture du 21/12/2026 (REV-22) : un enregistrement personnel isolé n'est pas un ancien pack.
clear()
fs[appPath..'/vox/FR/99_prive.wav']='perso'
check(#pp.orphans()==0,'fichier personnel jamais proposé au retrait')
for i=1,PackPort.legacyMin do fs[appPath..string.format('/vox/DE/%02d_clip.wav',i)]='clip' end
check(#pp.orphans()==0,'pack sans nombres')
fs[appPath..'/vox/DE/num/1.wav']='un'
local found=pp.orphans()
check(#found==1 and found[1]=='DE','ancien pack reconnu')
-- REV-26 : retrait coupé, reprise locale sans l'API web.
previous()
work=pp.remover('FR')
check(work.step(0)==nil and fs[appPath..'/'..meta]==nil,'retrait en cours')
local savedWeb=web; web=nil
local offline=PackPort.new()
web=savedWeb
check(not offline.ready and offline.recoverable,'reprise locale sans téléchargement')
check(offline.recover(),'dictionnaire restauré sans API web')
intact()
io=oldIO
print('storage: '..checks..' checks passed')

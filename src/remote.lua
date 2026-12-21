-- Port de la mise à jour de SpotterEngineer : repris d'AdvancedIA (Beta 1.51 ; mentions « Beta 1.xx » : son historique),
-- sans les restes de ses Beta 1.33/1.34 (repère et compte rendu dans le dossier de l'app), plus la lecture du pont
-- d'AdvancedIA installé (companionLayout) et d'un fichier d'une source (sourceText). Réseau, empreinte, zips et
-- fichiers de CSP, seulement ici.
-- Dossier de travail hors de l'app, dans cfg/extension/state de CSP (jamais rechargé en direct) :
--   next/apps/lua/SpotterEngineer/  paquet téléchargé, extrait et comparé au paquet ;
--   current/                     fichiers de l'app que la copie va remplacer, copiés juste avant elle ;
--   backup/                      version précédente (current promu après une installation réussie) ;
--   installing.txt               repère d'une copie en cours (écrit et relu juste avant, levé juste après) ;
--   updated.txt                  compte rendu de la dernière opération, lu au lancement suivant ;
--   boot.txt                     démarrage surveillé de la version tout juste installée ;
--   failed.txt                   reprise abandonnée (rappelée tant que la même version reste installée).
-- Beta 1.37 : io.save(…, ensure) passe par io.replaceFile, qui garde l'ancien contenu en <fichier>.bak quand le fichier
-- existe déjà (boot.txt réécrit au lancement qui le compte) : ce reste est effacé à chaque écriture et à chaque
-- suppression ; tout autre reste (paquet extrait, copie des fichiers remplacés, fichiers inconnus) est effacé par
-- p.tidy, seulement sans repère ni démarrage surveillé (M.tidy de src/update.lua).
-- Les nouvelles sources gardent, en plus de la liste .files, les tailles et empreintes dans .checksums.
-- current/ puis backup/ gardent aussi la version par-dessus laquelle ils valent (.over) : ils ne portent que les fichiers
-- qu'une copie a remplacés, et ne défont que cette copie-là (voir previous dans src/update.lua).
-- Ce module peut tourner un lancement avec le src/update.lua d'une autre version (copie interrompue) : il n'en lit que
-- prefix, manifestVersion, parseReport et newer (présents depuis la 1.1.0) ; companion n'est lu que par
-- p.companionLayout et p.companionVersion, appelés par le seul src/update.lua qui le définit.
-- Rappel facultatif posé par le script principal sur le port : port.beforeCopy(), appelé juste avant la copie finale
-- (fichiers de l'app tenus ouverts à rendre : clips de voix préchargés).
-- Le dossier de l'app (sur un autre disque que Documents, le plus souvent) ne reçoit que la copie finale : chaque fichier
-- copié à côté (.new) puis mis en place d'un seul coup (même disque), surveillance des fichiers de CSP suspendue puis
-- rétablie, src/ d'abord, SpotterEngineer.lua puis le manifeste en dernier.
-- Sans les fonctions de CSP (tests, banc de mesure), le port est inerte : rien n'est lu, écrit ni demandé.
local Update=require('src/update')
local M={}
local function callable(f) return type(f)=='function' end
local function folder(id)
 if not ac or not callable(ac.getFolder) or not ac.FolderID or not ac.FolderID[id] then return nil end
 local ok,path=pcall(ac.getFolder,ac.FolderID[id])
 if not ok or type(path)~='string' or path=='' then return nil end
 return (path:gsub('\\','/'):gsub('/+$',''))
end
-- Empreinte en hexadécimal minuscule (CSP la rend en texte ; 32 octets bruts acceptés aussi).
local function hex(s)
 if type(s)~='string' then return nil end
 if #s==64 and s:match('^%x+$') then return s:lower() end
 if #s==32 then return (s:gsub('.',function(c) return string.format('%02x',c:byte()) end)) end
 return nil
end
-- Fichiers d'un dossier (chemins relatifs avec « / »), ou, avec dirs, ses sous-dossiers, les plus profonds d'abord
-- (pour les effacer une fois vides).
local function scan(dir,rel,out,dirs)
 io.scanDir(dir,'*',function(name,attr)
  if name=='.' or name=='..' or name=='' or name:find('[/\\:]') then return end
  local path=rel=='' and name or rel..'/'..name
  if attr and attr.isDirectory then scan(dir..'/'..name,path,out,dirs); if dirs then out[#out+1]=path end
  elseif not dirs then out[#out+1]=path end
 end)
 return out
end
-- Ordre de la copie finale : src/ d'abord, les autres fichiers, puis SpotterEngineer.lua, le manifeste en dernier.
local function rank(path)
 if path=='manifest.ini' then return 4 elseif path=='SpotterEngineer.lua' then return 3 elseif path:sub(1,4)=='src/' then return 1 end
 return 2
end
local function ordered(list)
 table.sort(list,function(a,b) local x,y=rank(a),rank(b); if x~=y then return x<y end; return a<b end)
 return list
end
-- Liste des fichiers d'une source (.files) : un chemin par ligne, chemins sûrs seulement, jugés par segment comme ceux du
-- paquet (Update.safeRel, récrit ici : voir l'en-tête) : « notes..md » est un nom, « .. » jamais.
local function safeRel(rel)
 if type(Update.appFile)=='function' then return Update.appFile(rel) end
 if rel:find('[\\:]') then return false end
 for segment in (rel..'/'):gmatch('([^/]*)/') do
  local last=segment:sub(-1)
  if segment=='' or last=='.' or last==' ' then return false end
 end
 return true
end
local function parseList(text)
 if type(text)~='string' then return nil end
 local out,seen={},{}
 for line in (text..'\n'):gmatch('([^\r\n]*)\r?\n') do
  if line~='' then
   if not safeRel(line) or seen[line:lower()] then return nil end
   seen[line:lower()]=true
   out[#out+1]=line
  end
 end
 return #out>0 and out or nil
end
M.parseList=parseList
-- Bibliothèques de CSP lues sans erreur quand elles manquent (tests, ancien CSP).
local function lib(name) local t=rawget(_G,name); return type(t)=='table' and t or nil end
local needed={'load','save','fileExists','deleteFile','copyFile','move','createDir','createFileDir','scanDir','scanZip','loadFromZip','extractFromZipAsync'}
M.work='SpotterEngineer-update'
M.list='.files'
M.over='.over'
M.checks='.checksums'
-- Comparaison du paquet extrait : durée d'une tranche (s) ; la suite à l'image suivante (p.step).
M.compareSlice=0.003
-- Beta 2.3.0 : vérification d'un paquet téléchargé une étape par image (p.defer) ; false : tout de suite (tests).
M.stepFrames=true
-- onRelease : journal versé, radio arrêtée, son de la voiture rendu, réglages enregistrés (fourni par le script
-- principal), avant ac.restartApp.
function M.new(onRelease)
 local p={ready=false}
 local web,JSON=lib('web'),lib('JSON')
 local app=folder('ScriptOrigin'); local state=folder('ExtCfgState')
 local ready=app~=nil and state~=nil and type(io)=='table' and web~=nil and callable(web.get) and JSON~=nil and callable(JSON.parse)
  and type(ac)=='table' and callable(ac.checksumSHA256) and callable(ac.restartApp)
 if ready then for _,name in ipairs(needed) do if not callable(io[name]) then ready=false end end end
 p.ready=ready; p.app=app
 local work=state and state..'/'..M.work
 p.work=work
 local roots=work and {next=work..'/next/'..Update.prefix:gsub('/$',''),current=work..'/current',backup=work..'/backup'} or {}
 local old=work and work..'/backup.old'
 local marker=work and work..'/installing.txt'; local report=work and work..'/updated.txt'
 local bootFile=work and work..'/boot.txt'; local failedFile=work and work..'/failed.txt'
 local function exists(f) if not ready or not f then return false end; local ok,r=pcall(io.fileExists,f); return ok and r==true end
 local function load(f) if not exists(f) then return nil end; local ok,t=pcall(io.load,f); return ok and type(t)=='string' and t or nil end
 local function save(f,t)
  if not ready or not f then return false end
  pcall(io.createFileDir,f)
  local ok,r=pcall(io.save,f,t,true)
  if exists(f..'.bak') then pcall(io.deleteFile,f..'.bak') end
  return ok and r~=false and load(f)==t
 end
 local function delete(f)
  if exists(f) then pcall(io.deleteFile,f) end
  if f and exists(f..'.bak') then pcall(io.deleteFile,f..'.bak') end
  return not exists(f)
 end
 -- Horloge de la copie : os.clock d'abord (os.preciseClock de CSP peut ne pas avancer pendant une image : la 1.36
 -- notait « 0 ms » pour une copie de 16 fichiers).
 local function clock() local t=rawget(_G,'os'); local f=type(t)=='table' and (t.clock or t.preciseClock); if callable(f) then local ok,v=pcall(f); if ok and type(v)=='number' then return v end end; return 0 end
 -- Surveillance des fichiers de CSP suspendue (rechargement en direct) le temps d'écrire dans le dossier de l'app, puis
 -- rétablie.
 local function watch(paused) if ac and callable(ac.pauseFilesWatching) then pcall(ac.pauseFilesWatching,paused) end end
 local function list(dir) local ok,out=pcall(scan,dir,'',{},false); return ok and type(out)=='table' and out or nil end
 -- Sous-dossiers vides effacés, les plus profonds d'abord.
 local function prune(dir)
  if not callable(io.deleteDir) then return end
  local ok,subs=pcall(scan,dir,'',{},true)
  if ok and type(subs)=='table' then for _,rel in ipairs(subs) do pcall(io.deleteDir,dir..'/'..rel) end end
 end
 -- Beta 1.36 : dossiers vides effacés aussi (puis le dossier lui-même) ; sinon le renommage de la sauvegarde trouverait
 -- sa destination déjà là et passerait à la copie dès la troisième mise à jour.
 local function clear(dir)
  local all=list(dir); if all then for _,rel in ipairs(all) do pcall(io.deleteFile,dir..'/'..rel) end end
  prune(dir)
  if callable(io.deleteDir) then pcall(io.deleteDir,dir) end
 end
 local function copy(a,b) pcall(io.createFileDir,b); local ok,r=pcall(io.copyFile,a,b,false); return ok and r~=false and exists(b) end
 -- Remplacement d'un fichier de l'app d'un seul coup : copie à côté (.new, même dossier, même disque), puis déplacement
 -- qui remplace ; une coupure laisse l'ancien fichier entier ou le nouveau, jamais un fichier à moitié écrit. want :
 -- contenu de la source, déjà lu (jamais nil : deux lectures en échec ne valent pas « identiques »).
 local function swap(src,dst,want)
  local tmp=dst..'.new'
  delete(tmp)
  if not copy(src,tmp) then delete(tmp); return false end
  local ok,r=pcall(io.move,tmp,dst,true)
  if not ok or r==false or load(dst)~=want then delete(tmp); return false end
  return true
 end
 local function listOf(root) return root and parseList(load(root..'/'..M.list)) or nil end
 -- Les sauvegardes historiques n'ont que .files. Les nouvelles portent aussi
 -- une longueur et une empreinte par chemin, conservées lors de la promotion.
 local function checksum(rel,data)
  if type(data)~='string' or data=='' and rel:lower():match('%.lua$') then return nil end
  local h=p.sha256(data)
  return h and (#data..' '..h..' '..rel) or nil
 end
 local function checks(root,all)
  local file=root..'/'..M.checks
  if not exists(file) then return {} end
  local body=load(file)
  if not body then return nil end
  local out,n={},0
  for line in body:gmatch('[^\r\n]+') do
   n=n+1
   local path=line:match('^%d+ %x+ (.+)$')
   if not path or path~=all[n] then return nil end
   out[path]=line
  end
  if n==#all then return out end
 end
 local function verified(rel,data,index)
  if data==nil or data=='' and rel:lower():match('%.lua$') then return false end
  return not index[rel] or checksum(rel,data)==index[rel]
 end
 local function complete(root)
  local all=listOf(root)
  if not all then return false,M.list end
  local index=checks(root,all)
  if not index then return false,M.checks end
  for _,rel in ipairs(all) do
   if not verified(rel,load(root..'/'..rel),index) then return false,rel end
  end
  return true
 end
 function p.get(url,headers,cb)
  if not ready then cb('unavailable',nil,nil); return end
  local ok,err=pcall(web.get,url,headers or {},function(e,response)
   if e and e~='' then cb(tostring(e),nil,nil) else cb(nil,response and tonumber(response.status),response and response.body) end
  end)
  if not ok then cb('web: '..tostring(err),nil,nil) end
 end
 function p.json(text) if not ready or type(text)~='string' then return nil end; local ok,t=pcall(JSON.parse,text); return ok and type(t)=='table' and t or nil end
 function p.sha256(data) if not ready then return nil end; local ok,h=pcall(ac.checksumSHA256,data); return ok and hex(h) or nil end
 function p.entries(data) if not ready then return nil end; local ok,out=pcall(io.scanZip,data); return ok and type(out)=='table' and out or nil end
 function p.entry(data,name) if not ready then return nil end; local ok,t=pcall(io.loadFromZip,data,name); return ok and type(t)=='string' and t or nil end
 function p.installedVersion() return app and Update.manifestVersion(load(app..'/manifest.ini')) or nil end
 -- Version d'une source (next, current, backup) lue dans son manifeste ; source complète (tous ses fichiers listés là).
 function p.sourceVersion(name) local root=roots[name]; return root and Update.manifestVersion(load(root..'/manifest.ini')) or nil end
 function p.sourceComplete(name) return complete(roots[name]) end
 -- Version par-dessus laquelle une source vaut (.over), ou nil (sauvegarde d'une version d'avant ce repère).
 function p.sourceOver(name) local root=roots[name]; local t=root and load(root..'/'..M.over); return t and t:match('^[^\r\n]+') or nil end
 function p.sourceSetOver(name,version) local root=roots[name]; return root~=nil and save(root..'/'..M.over,version) end
 -- Fichier dans la liste d'une source.
 function p.sourceListed(name,rel)
  for _,item in ipairs(listOf(roots[name]) or {}) do if item==rel then return true end end
  return false
 end
 function p.sourceHas(name,required)
  local root=roots[name]; if not root then return false end
  for _,rel in ipairs(required) do if not exists(root..'/'..rel) then return false end end
  return true
 end
 function p.markerFile() return marker end
 function p.marker() return load(marker) end
 -- Repère écrit puis relu : un repère qui ne s'écrit pas (disque plein, lecture seule) arrête l'opération.
 function p.mark(text,target,from)
  -- Enregistrer la surveillance avant d'autoriser la première écriture dans
  -- l'app. Un arrêt brutal après la levée du repère reste ainsi couvert.
  if target and not p.bootSet(target,from,0) then return false end
  if save(marker,text) then return true,target~=nil end
  if target then p.bootClear() end
  return false
 end
 -- Repère levé : vrai seulement s'il n'existe plus.
 function p.clearMarker() return delete(marker) end
 function p.report(text) return save(report,text) end
 function p.takeReport()
  local text=load(report); delete(report)
  return Update.parseReport(text)
 end
 -- Démarrage surveillé : version installée, essais de démarrage, version précédente.
 function p.boot()
  local text=load(bootFile); if not text then return nil end
  local version,count,from=text:match('^([^\n]+)\n(%d+)\n([^\n]*)')
  return version,tonumber(count) or 0,from~='' and from or nil
 end
 function p.bootSet(version,from,count) return save(bootFile,version..'\n'..(count or 0)..'\n'..(from or '')) end
 function p.bootClear() return delete(bootFile) end
 -- Le script confirme sa version après plusieurs images et dessins valides.
 function p.bootOk(running)
  if not exists(bootFile) then return true end
  if running and (p.boot()~=running or p.installedVersion()~=running) then return false end
  return delete(bootFile)
 end
 function p.failedNote(text) return save(failedFile,text) end
 function p.failed() return load(failedFile) end
 function p.clearFailed() return delete(failedFile) end
 -- Journal de CSP (custom_shaders_patch.log) : la reprise au chargement y est dite même si l'app ne charge pas ensuite.
 function p.log(text) if ac and callable(ac.log) then pcall(ac.log,'SpotterEngineer: '..tostring(text)) end end
 -- Pont d'AdvancedIA installé (texte de son src/bridge_layout.lua, lecture seule), ou nil s'il est absent : premier
 -- dossier connu qui a un manifeste (Update.companion). AdvancedIA d'avant le pont (manifeste sans ce fichier) : texte
 -- vide, plus ancien que tout pont (Update.compatible : 'aaiOld', « mettez d'abord AdvancedIA à jour ») ; fichier là
 -- mais illisible : nil, comme avant.
 function p.companionLayout()
  if not app then return nil end
  local parent=app:match('^(.*)/[^/]+$')
  if not parent then return nil end
  for _,name in ipairs(Update.companion.folders) do
   local dir=parent..'/'..name
   if exists(dir..'/manifest.ini') then
    local file=dir..'/'..Update.companion.layout
    if not exists(file) then return '' end
    return load(file)
   end
  end
  return nil
 end
 -- Version d'AdvancedIA installé (VERSION de son manifeste, « Beta 2.1.0 » -> « 2.1.0 »), ou nil s'il est absent ou
 -- illisible : comparée à la version minimale d'un paquet (REQUIRES_ADVANCEDIA, relecture du 21/12/2026). Même dossier
 -- que p.companionLayout ; appelé seulement par un src/update.lua qui définit companion.
 function p.companionVersion()
  if not app then return nil end
  local parent=app:match('^(.*)/[^/]+$')
  if not parent then return nil end
  for _,name in ipairs(Update.companion.folders) do
   local file=parent..'/'..name..'/manifest.ini'
   if exists(file) then return Update.manifestVersion(load(file)) end
  end
  return nil
 end
 -- Texte d'un fichier de l'app installée, ou nil.
 function p.appText(rel) return app and load(app..'/'..rel) or nil end
 -- Texte d'un fichier d'une source (next, current, backup), ou nil.
 function p.sourceText(name,rel) local root=roots[name]; return root and load(root..'/'..rel) or nil end
 function p.open(url) if os and callable(os.openURL) and type(url)=='string' and url:sub(1,8)=='https://' then pcall(os.openURL,url) end end
 -- Paquet extrait dans next/ (vidé d'abord ; manifeste extrait en dernier par CSP), puis comparé fichier par fichier au
 -- paquet ; liste des fichiers écrite en dernier (source complète seulement si tout est conforme). La comparaison (un
 -- millier de fichiers) se fait par tranches de M.compareSlice : la première dès la fin de l'extraction, les suivantes
 -- à chaque image (p.step, appelé par Update.tick) : le pilote a pu repartir, jamais une longue image en piste. Rien
 -- n'est copié dans l'app avant la fin : une comparaison abandonnée laisse next/ sans liste, donc inutilisable.
 local job,staging,stageId=nil,nil,0
 local pendingClean={}
 local function discardDir(root)
  pendingClean[#pendingClean+1]=root
 end
 function p.discard()
  if job and job.copyFrom then discardDir(job.tmp) end
  job=nil; staging=nil
 end
 function p.step()
  local j=job
  if not j then return end
  local started=clock()
  repeat
   local rel=j.names[j.at]
   if not rel then
    job=nil
    if j.copyFrom then discardDir(j.tmp) end
    local ok=save(roots.next..'/'..M.checks,table.concat(j.index,'\n'))
     and save(roots.next..'/'..M.list,table.concat(j.names,'\n'))
   -- Cette tentative a déjà vérifié tous les octets par tranches. La seconde
   -- lecture complète aura lieu à l'arrêt, juste avant de remplacer les fichiers.
   if not ok then j.cb('liste des fichiers') else j.cb(nil,true) end
    return
   end
   local dst=roots.next..'/'..rel
   local want=p.entry(j.data,Update.prefix..rel)
   local line=checksum(rel,want)
   if not line or j.copyFrom and not copy(j.copyFrom..'/'..rel,dst) or load(dst)~=want then
    p.discard(); j.cb('fichier extrait different du paquet : '..rel); return
   end
   j.index[j.at]=line
   j.at=j.at+1
  until clock()-started>=M.compareSlice
 end
 function p.stage(data,names,cb)
  if not ready then cb('unavailable'); return end
  p.discard()
  stageId=stageId+1
  -- Deux extractions asynchrones ne ciblent jamais le même dossier. On ne rend
  -- le résultat courant visible sous next/ qu'après le rappel de CSP.
  local tmp=work..string.format('/incoming-%.0f-%.0f-%d',os.time(),math.floor(clock()*1000000),stageId)
  local mine={data=data,names=names,cb=cb,at=1,index={},tmp=tmp}
  staging=mine
  pcall(io.createDir,work); pcall(io.createDir,tmp)
  local ok,err=pcall(io.extractFromZipAsync,data,tmp,{crucial=Update.prefix..'manifest.ini'},function(e)
   if mine.called then return end
   mine.called=true
   if staging~=mine then discardDir(tmp); return end
   staging=nil
   if e and e~='' then discardDir(tmp); cb(tostring(e)); return end
   clear(work..'/next')
   local moved,r=pcall(io.move,tmp,work..'/next',false)
   if not moved or r==false then mine.copyFrom=tmp..'/'..Update.prefix:gsub('/$','') end
   job=mine; p.step()
  end)
  if not ok and staging==mine then staging=nil; discardDir(tmp); cb('extraction: '..tostring(err)) end
 end
 function p.snapshot(source)
  if not ready then return false,'indisponible' end
  local started=clock()
  local from=roots[source]
  local names=listOf(from)
  if not names then return false,'liste des fichiers de '..tostring(source) end
  local root=roots.current
  clear(root); pcall(io.createDir,root)
  local index=checks(from,names)
  if not index then return false,M.checks end
  local kept,seen,changed,signatures={},{},{},{}
  for _,rel in ipairs(names) do seen[rel]=true end
  if not seen['manifest.ini'] then names[#names+1]='manifest.ini' end
  for _,rel in ipairs(names) do
   local dst=app..'/'..rel
   if exists(dst) then
    local have=load(dst)
    local new=load(from..'/'..rel)
    if have==nil or not verified(rel,new,index) then return false,rel end
    if rel=='manifest.ini' or have~=new then
     local sig=checksum(rel,have)
     if not sig or not copy(dst,root..'/'..rel) or load(root..'/'..rel)~=have then return false,rel end
     kept[#kept+1]=rel; signatures[#signatures+1]=sig
     changed[#changed+1]=rel
    end
   -- Les ajouts font toujours partie des fichiers relus par place avant la moindre écriture.
   else changed[#changed+1]=rel end
  end
  -- Version que la copie va installer : la seule par-dessus laquelle ces fichiers valent ; liste en dernier.
  if not save(root..'/'..M.over,p.sourceVersion(source) or '') then return false,M.over end
  if not save(root..'/'..M.checks,table.concat(signatures,'\n')) then return false,M.checks end
  if not save(root..'/'..M.list,table.concat(kept,'\n')) then return false,M.list end
  if p.sourceVersion('current')~=p.installedVersion() or not complete(root) then return false,'manifest.ini' end
  return true,nil,{saved=#kept,ms=(clock()-started)*1000,changed=changed}
 end
 -- Copie finale d'une source complète dans le dossier de l'app : fichiers changés seulement, dans l'ordre sûr, chacun
 -- remplacé d'un seul coup ; true et les chiffres de la copie, ou false et le fichier en cause.
 -- Beta 2.3.1 : only, liste facultative des fichiers à écrire (changed de p.snapshot, même image) : seuls ceux de la
 -- source qui y sont, chacun encore comparé ; sans elle (retour arrière, reprise, autre src/update.lua), tous.
 function p.place(name,only)
  local root=roots[name]
  if not ready or not root then return false,'indisponible' end
  local all=listOf(root)
  if not all then return false,'source incomplete' end
  local index=checks(root,all)
  if not index then return false,M.checks end
  -- Relire les données avant toute écriture, même après une longue attente à l'arrêt.
  if type(only)=='table' then
   local want={}
   for _,rel in ipairs(only) do want[rel]=true end
   local some={}
   for _,rel in ipairs(all) do if want[rel] then some[#some+1]=rel end end
   all=some
  end
  local content={}
  for _,rel in ipairs(all) do
   local data=load(root..'/'..rel)
   if not verified(rel,data,index) then return false,rel end
   content[rel]=data
  end
  ordered(all)
  local started,copied=clock(),0
  watch(true)
  for _,rel in ipairs(all) do
   local src,dst=root..'/'..rel,app..'/'..rel
   -- Source illisible (antivirus, disque) : échec dit, jamais un fichier sauté comme « identique » (nil des deux côtés).
   local want=content[rel]
   if want~=load(dst) then
    -- Surveillance réaffirmée à chaque fichier : CSP la rétablit seule au bout de quelques secondes.
    watch(true)
    if not swap(src,dst,want) then watch(false); return false,rel end
    copied=copied+1
   end
  end
  watch(false)
  return true,nil,{compared=#all,copied=copied,ms=(clock()-started)*1000}
 end
 -- Installation réussie : current/ devient backup/ par renommage des dossiers (backup -> backup.old, current -> backup,
 -- backup.old effacé) ; rejouée sans dégât (current déjà promu : rien à faire) ; à défaut de renommage, copie vérifiée.
 -- Renvoie true, ou false et la raison. backup/ n'est jamais vidé sans current/ complet : renommé mais pas relu
 -- (liste illisible un instant : antivirus, disque), backup/ porte la seule copie de la version de départ ; il est
 -- remis dans current/ avant la copie vérifiée, sinon laissé tel quel (relu au lancement suivant).
 -- Promotion refusée : current/ reste complet (version de départ, .over = version installée), repris par le retour
 -- arrière (voir unpromoted dans src/update.lua).
 function p.promote(kind)
  if kind~='update' or not ready then return true end
  local cur,bak=roots.current,roots.backup
  if not complete(cur) then
   -- current/ absent (promotion déjà faite : reprise) : rien à faire. Présent mais illisible un instant : refusé
   -- (avertissement au journal, repris au lancement suivant), jamais un faux succès.
   if listOf(cur) or list(cur) and #list(cur)>0 then return false,M.list end
   if complete(bak) then clear(old) end
   return true
  end
  clear(old)
  local moved=false
  if listOf(bak) or list(bak) and #list(bak)>0 then local ok,r=pcall(io.move,bak,old,false); moved=ok and r~=false end
  local ok,r=pcall(io.move,cur,bak,false)
  if ok and r~=false then
   if complete(bak) then clear(old); return true end
   local back,r2=pcall(io.move,bak,cur,false)
   if not back or r2==false then return false,M.list end
  end
  if not complete(cur) then return false,M.list end
  -- Renommage refusé : copie des fichiers, vérifiée, puis current vidé (l'ancienne version précédente est remplacée).
  if moved then clear(old) end
  clear(bak); pcall(io.createDir,bak)
  for _,rel in ipairs(listOf(cur) or {}) do if not copy(cur..'/'..rel,bak..'/'..rel) then return false,rel end end
  if exists(cur..'/'..M.over) and not copy(cur..'/'..M.over,bak..'/'..M.over) then return false,M.over end
  if exists(cur..'/'..M.checks) and not copy(cur..'/'..M.checks,bak..'/'..M.checks) then return false,M.checks end
  if not copy(cur..'/'..M.list,bak..'/'..M.list) or not complete(bak) then return false,M.list end
  clear(cur); clear(old)
  return true
 end
 -- Nettoyage du dossier de travail (Beta 1.37 ; appelé sans repère ni démarrage surveillé, voir M.tidy) : paquet extrait
 -- (next/), copie d'une installation finie (current/), ancienne version précédente (backup.old/), fichiers inconnus de la
 -- racine (restes .bak, .tmp, .new), fichiers de backup/ hors de sa liste, puis dossiers vides. Jamais la version
 -- précédente, le repère, le compte rendu, le démarrage surveillé ni la note d'une reprise abandonnée. Renvoie le
 -- nombre de fichiers effacés.
 local known={['installing.txt']=true,['updated.txt']=true,['boot.txt']=true,['failed.txt']=true}
 -- Beta 2.3.0 : fichiers du paquet extrait (next/, effacé ensuite par p.tidy de toute façon) effacés par tranches de
 -- M.compareSlice s ; true tant qu'il en reste.
 local sweep=nil
 function p.tidyStep()
  if not ready or not work then return false end
  if not sweep then sweep={files=list(work..'/next') or {},at=1,n=0} end
  local started=clock()
  while sweep.at<=#sweep.files do
   local path=work..'/next/'..sweep.files[sweep.at]; sweep.at=sweep.at+1
   if exists(path) then pcall(io.deleteFile,path); if not exists(path) then sweep.n=sweep.n+1 end end
   if clock()-started>=M.compareSlice and sweep.at<=#sweep.files then return true end
  end
  return false
 end
 -- Étapes de la vérification d'un paquet téléchargé : une par appel (une par image, appelé par Update.tick).
 -- File à deux index (tête, queue) : jamais # sur une table aux premières cases vidées.
 local deferred,deferHead,deferTail={},1,0
 if M.stepFrames~=false then function p.defer(fn) deferTail=deferTail+1; deferred[deferTail]=fn end end
 function p.runDeferred()
  if deferHead>deferTail then deferHead,deferTail=1,0; return end
  local fn=deferred[deferHead]; deferred[deferHead]=nil; deferHead=deferHead+1
  -- Étape en erreur : la vérification s'arrête là ; Update.tick la borne (M.downloadTimeout, échec dit).
  if fn then pcall(fn) end
 end
 function p.tidy()
  if not ready or not work then return 0 end
  local n=sweep and sweep.n or 0; sweep=nil
  local function gone(path) if exists(path) then pcall(io.deleteFile,path); if not exists(path) then n=n+1 end end end
  local dirs={work..'/next'}
  for _,dir in ipairs(pendingClean) do dirs[#dirs+1]=dir end
  pendingClean={}
  -- Copie d'une installation finie et ancienne version précédente : effacées seulement avec une version précédente
  -- complète dans backup/ (après une promotion refusée, elles peuvent porter la seule copie de cette version). current/
  -- encore à promouvoir (complet, version plus ancienne que l'installée, .over = version installée) : gardé, même avec
  -- une sauvegarde plus ancienne complète dans backup/ ; la copie d'un retour arrière (version plus récente) est effacée.
  if complete(roots.backup) then
   local installed=p.installedVersion(); local v=p.sourceVersion('current')
   local unpromoted=installed~=nil and v~=nil and Update.newer(installed,v) and p.sourceOver('current')==installed and complete(roots.current)
   dirs[#dirs+1]=old
   if not unpromoted then dirs[#dirs+1]=roots.current end
  end
  for _,dir in ipairs(dirs) do
   for _,rel in ipairs(list(dir) or {}) do gone(dir..'/'..rel) end
   clear(dir)
  end
  local stray={}
  pcall(io.scanDir,work,'*',function(name,attr)
   if name~='.' and name~='..' and name~='' and not (attr and attr.isDirectory) and not known[name] then stray[#stray+1]=name end
  end)
  for _,name in ipairs(stray) do gone(work..'/'..name) end
  local listed=listOf(roots.backup)
  if listed then
   local keep={[M.list]=true,[M.over]=true,[M.checks]=true}; for _,rel in ipairs(listed) do keep[rel]=true end
   for _,rel in ipairs(list(roots.backup) or {}) do if not keep[rel] then gone(roots.backup..'/'..rel) end end
   prune(roots.backup)
  end
  return n
 end
 function p.restart()
  if callable(onRelease) then pcall(onRelease) end
  if ready then pcall(ac.restartApp) end
 end
 return p
end
return M

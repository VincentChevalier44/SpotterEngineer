-- Gestion des packs de langue (Beta 2.3.0, demande du pilote du 10/12/2026) : liste des packs publiés (dépôt
-- SpotterEngineer-Languages, une release par pack : tag « it-1.0.0 », paquet SpotterEngineer-IT-1.0.0.zip et son
-- empreinte SpotterEngineer-IT-1.0.0.sha256), installation et mise à jour d'un pack, retrait d'une langue.
-- Séparée de la mise à jour de l'app (src/update.lua) : son propre dossier de travail, jamais le repère, le démarrage
-- surveillé ni la version précédente de l'app ; aucun redémarrage : le pack copié est relu tout de suite (src/lang.lua,
-- src/catalog.lua).
-- Un pack ne porte que des données : lang/<CODE>/pack.txt (lu par src/langpack.lua, jamais chargé comme du Lua) et les
-- clips vox/<CODE>/… ; tout autre chemin, un autre code, une empreinte fausse ou une adresse hors de ce dépôt : refusé.
-- Comme la mise à jour de l'app (Beta 2.3.0) : téléchargement et vérification de partout (une étape par image), copie
-- seulement à l'arrêt (voiture arrêtée depuis Update.stopHold s, ou pause, replay, voiture de l'IA).
-- Module pur : réseau, zip et fichiers passent par le port (src/packport.lua ; faux port dans les tests).
local Pack=require('src/langpack')
local Update=require('src/update')
local M={}
M.repo='VincentChevalier44/SpotterEngineer-Languages'
M.api='https://api.github.com/repos/'..M.repo..'/releases?per_page=100'
M.page='https://github.com/'..M.repo
M.download='https://github.com/'..M.repo..'/releases/download/'
M.assetPrefix='SpotterEngineer-'
M.headers=Update.headers
-- Taille d'un paquet de pack (une langue : environ 5,5 Mo).
M.sizeMax=16*1024*1024
M.checkTimeout=45
M.downloadTimeout=180
-- Copie et retrait par tranches (Beta 2.3.1) : temps d'écriture par image, en s ; plus long en pause (image figée).
M.slice=0.003
M.slicePaused=0.012
-- Noms des langues connues, avant leur installation (installée : meta.name de son pack).
M.names={EN='English',FR='Français',IT='Italiano',ES='Español',DE='Deutsch'}
local function str(v) return type(v)=='string' and v~='' and v or nil end
local function settled(m,stopped,now)
 if stopped==true then return true end
 return stopped=='still' and m.stillSince~=nil and now-m.stillSince>=Update.stopHold
end
-- Release d'un pack (réponse de l'API GitHub, un élément) : tag « fr-1.0.0 », paquet et empreinte à l'adresse exacte de
-- ce tag dans ce dépôt ; nil sinon. L'anglais n'a pas de pack (porté par l'app).
function M.release(data)
 if type(data)~='table' or data.draft==true or data.prerelease==true then return nil end
 local low,version=(str(data.tag_name) or ''):match('^(%a%a)%-(%d+%.%d+%.%d+)$')
 if not low then return nil end
 local code=low:upper()
 if code=='EN' or not Pack.validCode(code) then return nil end
 local tag=data.tag_name
 local base=M.download..tag..'/'
 local zipName=M.assetPrefix..code..'-'..version..'.zip'
 local shaName=M.assetPrefix..code..'-'..version..'.sha256'
 local r={code=code,version=version,tag=tag,name=M.names[code] or code}
 if type(data.assets)=='table' then
  for _,asset in ipairs(data.assets) do
   local name=type(asset)=='table' and str(asset.name); local url=type(asset)=='table' and str(asset.browser_download_url)
   if name and url==base..name then
    if name==zipName then r.zip={name=name,url=url,size=tonumber(asset.size) or 0}
    elseif name==shaName or name==zipName..'.sha256' then r.sha={name=name,url=url} end
   end
  end
 end
 if not r.zip or not r.sha or r.zip.size<=0 or r.zip.size>M.sizeMax then return nil end
 return r
end
-- Liste des releases -> dernière version de chaque langue ({FR=r, IT=r…}), ou nil (réponse illisible).
function M.releases(list)
 if type(list)~='table' then return nil end
 local out={}
 for _,data in ipairs(list) do
  local r=M.release(data)
  if r and (not out[r.code] or Pack.newer(r.version,out[r.code].version)) then out[r.code]=r end
 end
 return out
end
-- Contenu d'un paquet de pack : chemins relatifs au dossier de l'app (fichiers seulement), tous sous vox/<CODE>/ (clips
-- .wav, et la liste vox/<CODE>/VOICE_CLIPS.md, jamais lue) ou égaux à lang/<CODE>/pack.txt, sûrs sous Windows (Update.safeRel), sans doublon à la casse près ; le
-- pack.txt présent. nil et la raison sinon.
function M.contents(entries,code)
 if type(entries)~='table' or #entries==0 or not Pack.validCode(code) or code=='EN' then return nil,'paquet vide' end
 local prefix=Update.prefix
 local vox,txt='vox/'..code..'/','lang/'..code..'/pack.txt'
 local out,seen,hasText={},{},false
 for _,name in ipairs(entries) do
  if type(name)~='string' or name:sub(1,#prefix)~=prefix then return nil,'chemin hors de l app' end
  local rel=name:sub(#prefix+1)
  if rel:sub(-1)=='/' then
   -- Entrée de dossier : un dossier qui mène au pack (« vox/ », « lang/IT/ ») ou un sous-dossier de ses clips.
   local function above(root) return root:sub(1,#rel)==rel end
   if not (above(vox) or above('lang/'..code..'/') or rel:sub(1,#vox)==vox and Update.safeRel(rel:sub(1,-2))) then return nil,'dossier hors du pack' end
  else
   if not Update.safeRel(rel) then return nil,'chemin refuse' end
   local key=rel:lower()
   if seen[key] then return nil,'doublon' end
   seen[key]=true
   if rel==txt then hasText=true
   elseif rel~=vox..'VOICE_CLIPS.md' and (rel:sub(1,#vox)~=vox or not rel:lower():match('%.wav$')) then return nil,'fichier hors du pack : '..rel end
   out[#out+1]=rel
  end
 end
 if not hasText then return nil,'pack.txt absent' end
 return out
end
function M.new()
 return {phase='idle',remote=nil,installed={},orphans={},job=nil,error=nil,gen=0,stillSince=nil}
end
-- Packs présents dans le dossier de l'app (lang/<CODE>/pack.txt), lus et donnés à install(code,pack) ; un pack illisible
-- ou d'un autre code est ignoré (journal). Renvoie la liste des codes installés.
function M.loadInstalled(m,port,install,log)
 local codes={}
 m.recoveryError=nil
 local blocked
 if port.recover then
  local ran,ok,why,code=pcall(port.recover)
  if not ran or not ok then
   blocked=code or '*'
   m.recoveryError=tostring((ran and why or ok) or 'reprise incomplète')
   if log then log(m.recoveryError) end
  end
 end
 -- Un marqueur illisible impose l'anglais jusqu'à une reprise vérifiée.
 if blocked=='*' then return codes end
 for _,code in ipairs(port.codes and port.codes() or {}) do
  if Pack.validCode(code) and code~='EN' and code~=blocked then
   local pack,why=Pack.parse(port.packText(code))
   if pack and pack.meta.code==code and install(code,pack)~=false then
    m.installed[code]={version=pack.meta.version or '0',name=str(pack.meta.name) or M.names[code] or code,catalog=tonumber(pack.meta.catalog) or 0}
    codes[#codes+1]=code
   elseif log then log(string.format('pack %s ignoré : %s',code,tostring(why or 'code différent'))) end
  end
 end
 -- Clips d'une langue sans son pack (versions d'avant les packs : vox/FR) : proposés au retrait.
 for _,code in ipairs(port.orphans and port.orphans() or {}) do
  if Pack.validCode(code) and code~='EN' and code~=blocked and not m.installed[code] then m.orphans[code]=true end
 end
 return codes
end
-- Nom d'une langue : celui de son pack installé, sinon celui de la liste publiée ou connu.
function M.name(m,code)
 local i=m.installed[code]; if i then return i.name end
 local r=m.remote and m.remote[code]; if r then return r.name end
 return M.names[code] or code
end
-- Liste publiée demandée (au lancement avec la vérification des mises à jour, ou à la demande).
function M.check(m,port,now)
 if m.phase=='checking' then return false end
 m.gen=m.gen+1; local gen=m.gen
 m.phase='checking'; m.error=nil; m.checkStart=now
 port.get(M.api,M.headers,function(err,status,body)
  if m.gen~=gen or m.phase~='checking' then return end
  if err or status~=200 then
   m.phase='failed'; m.error=(status==403 or status==429) and 'rate' or 'net'
   return
  end
  local list=M.releases(port.json(body))
  if not list then m.phase='failed'; m.error='format'; return end
  m.remote=list; m.phase='idle'
 end)
 return true
end
-- Ce que l'app propose pour une langue : 'install' (publiée, absente), 'update' (publiée plus récente que l'installée),
-- ou nil ; avec la release.
function M.offer(m,code)
 if m.recoveryError or code=='EN' or not m.remote then return nil end
 local r=m.remote[code]
 if not r then return nil end
 local inst=m.installed[code]
 if not inst then return 'install',r end
 if Pack.newer(r.version,inst.version) then return 'update',r end
 return nil
end
-- Travail en cours (une langue à la fois) : phases downloading, verifying, staging, ready (attend l'arrêt), placing
-- (copie par tranches, Beta 2.3.1), removing (retrait par tranches),
-- removeReady (retrait, attend l'arrêt), done, failed.
local BUSY={downloading=true,verifying=true,staging=true,ready=true,placing=true,removeReady=true,removing=true}
function M.busy(m) return m.job~=nil and BUSY[m.job.phase]==true end
local function later(port,fn) if port.defer then port.defer(fn) else fn() end end
local function fail(m,job,why,detail)
 if m.job~=job then return end
 if job.discard then pcall(job.discard); job.discard=nil end
 job.phase='failed'; job.error=why; job.detail=detail
 job.names=nil; job.pack=nil; job.work=nil
end
-- Installation (ou mise à jour) du pack publié d'une langue : téléchargement, empreinte, contenu, pack lisible du même
-- code et de la même version, extraction ; puis copie à l'arrêt (M.tick).
function M.install(m,port,code,now)
 if m.recoveryError or M.busy(m) or not m.remote or not Pack.validCode(code) or code=='EN' then return false end
 local r=m.remote[code]
 if not r then return false end
 local job={kind='install',code=code,release=r,phase='downloading',started=now}
 m.job=job
 port.get(r.zip.url,{['User-Agent']=M.headers['User-Agent']},function(err,status,data)
  if m.job~=job or job.phase~='downloading' then return end
  if err or status~=200 or type(data)~='string' then return fail(m,job,'net') end
  if #data~=r.zip.size or #data>M.sizeMax then return fail(m,job,'format','taille') end
  job.phase='verifying'
  port.get(r.sha.url,{['User-Agent']=M.headers['User-Agent']},function(e2,s2,text)
   if m.job~=job or job.phase~='verifying' then return end
   if e2 or s2~=200 then return fail(m,job,'net') end
   local want=Update.digest(text,r.zip.name)
   if not want then return fail(m,job,'format','empreinte illisible') end
   later(port,function()
    if m.job~=job or job.phase~='verifying' then return end
    if port.sha256(data)~=want then return fail(m,job,'hash') end
    later(port,function()
     if m.job~=job or job.phase~='verifying' then return end
     local names,why=M.contents(port.entries(data),code)
     if not names then return fail(m,job,'format',why) end
     local pack,why2=Pack.parse(port.entry(data,Update.prefix..'lang/'..code..'/pack.txt'))
     if not pack or pack.meta.code~=code or pack.meta.version~=r.version then return fail(m,job,'format',why2 or 'pack d une autre langue ou version') end
     job.phase='staging'; job.names=names; job.pack=pack; job.discard=port.discard
     port.stage(data,code,names,function(e3)
      if m.job~=job or job.phase~='staging' then return end
      if e3 then return fail(m,job,'write',e3) end
      job.phase='ready'
     end)
    end)
   end)
  end)
 end)
 return true
end
-- Retrait d'une langue installée (ses clips et son pack), à l'arrêt.
function M.remove(m,code)
 if m.recoveryError or M.busy(m) or not Pack.validCode(code) or code=='EN' or not (m.installed[code] or m.orphans[code]) then return false end
 m.job={kind='remove',code=code,phase='removeReady'}
 return true
end
function M.cancel(m)
 local job=m.job
 if job and (job.phase=='ready' or job.phase=='staging' or job.phase=='removeReady' or job.phase=='downloading' or job.phase=='verifying') then
  m.job=nil
  if job.discard then pcall(job.discard) end
  return true
 end
 return false
end
-- Fin de la copie ou du retrait (d'un coup, ou dernière tranche) : 'installed', code, pack ou 'removed', code.
local function placed(m,job,ok,why,info)
 job.work=nil
 if not ok then
  fail(m,job,'write',why)
  if not m.installed[job.code] then m.orphans[job.code]=true end
  return nil
 end
 job.phase='done'; job.info=info; job.discard=nil; job.names=nil
 local meta=job.pack.meta
 m.installed[job.code]={version=meta.version,name=str(meta.name) or M.names[job.code] or job.code,catalog=tonumber(meta.catalog) or 0}
 m.orphans[job.code]=nil
 return 'installed',job.code,job.pack
end
local function removed(m,job,ok,why,info)
 job.work=nil
 if not ok then fail(m,job,'write',why); return nil end
 m.installed[job.code]=nil; m.orphans[job.code]=nil
 job.phase='done'; job.info=info
 return 'removed',job.code
end
-- Une tranche de copie ou de retrait (Beta 2.3.1) : port.beforeSlice(code) d'abord (clips de la langue en usage
-- relâchés), puis w.step ; la suite continue même si la voiture repart (tranches de M.slice s, pas de saccade).
local function slice(m,port,job,stopped)
 if port.beforeSlice then pcall(port.beforeSlice,job.code) end
 local ok,why,info=job.work.step(stopped==true and M.slicePaused or M.slice)
 if ok==false and port.recoveryError then
  m.recoveryError=port.recoveryError
  m.installed[job.code]=nil
 end
 return ok,why,info
end
-- Une image : étapes de vérification, délais, copie ou retrait à l'arrêt (commencés à l'arrêt, puis par tranches).
-- Renvoie 'installed', code, pack (pack copié, à relire) ou 'removed', code ; sinon nil.
function M.tick(m,port,stopped,now)
 if stopped=='still' then m.stillSince=m.stillSince or now else m.stillSince=nil end
 if m.phase=='checking' and m.checkStart and now-m.checkStart>M.checkTimeout then m.gen=m.gen+1; m.phase='failed'; m.error='net' end
 local job=m.job
 -- L'expiration précède la reprise différée de la vérification.
 if job and job.started and (job.phase=='downloading' or job.phase=='verifying' or job.phase=='staging') and now-job.started>M.downloadTimeout then
  fail(m,job,'net','delai')
 end
 if port.runDeferred then port.runDeferred() end
 if not job or m.job~=job then return nil end
 if job.phase=='ready' and settled(m,stopped,now) then
  job.phase='placing'
  if port.beforeCopy then pcall(port.beforeCopy) end
  if not port.placer then
   local ok,why,info=port.place(job.code,job.names)
   if ok and port.tidy then pcall(port.tidy) end
   return placed(m,job,ok,why,info)
  end
  job.work=port.placer(job.code,job.names)
  if not job.work then fail(m,job,'write','indisponible'); return nil end
 end
 if job.phase=='placing' and job.work then
  local ok,why,info=slice(m,port,job,stopped)
  if ok==nil then return nil end
  if ok and port.tidy then pcall(port.tidy) end
  return placed(m,job,ok,why,info)
 end
 if job.phase=='removeReady' and settled(m,stopped,now) then
  job.phase='removing'
  if port.beforeCopy then pcall(port.beforeCopy) end
  if not port.remover then return removed(m,job,port.removePack(job.code)) end
  job.work=port.remover(job.code)
  if not job.work then fail(m,job,'write','indisponible'); return nil end
 end
 if job.phase=='removing' and job.work then
  local ok,why,info=slice(m,port,job,stopped)
  if ok==nil then return nil end
  return removed(m,job,ok,why,info)
 end
 return nil
end
-- Avancement de la copie ou du retrait en cours (0 à 1), ou nil.
function M.progress(m,code)
 local job=m.job
 if job and job.code==code and job.work and (job.phase=='placing' or job.phase=='removing') then return job.work.progress or 0 end
 return nil
end
-- Vue d'une langue pour l'interface : 'downloading', 'verifying' (vérification et extraction), 'ready' (copie à
-- l'arrêt), 'removeReady', 'failed' (job de cette langue en échec), ou ce que propose M.offer, ou nil.
function M.view(m,code)
 local job=m.job
 if job and job.code==code then
  if job.phase=='staging' then return 'verifying' end
  if job.phase=='placing' then return 'ready' end
  if job.phase=='removing' then return 'removeReady' end
  if job.phase~='done' then return job.phase end
 end
 return M.offer(m,code)
end
return M

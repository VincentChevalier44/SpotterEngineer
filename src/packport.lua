-- Port des packs de langue (Beta 2.3.0, src/packs.lua) : réseau, empreinte, zip et fichiers de CSP. Dossier de travail
-- hors de l'app, dans cfg/extension/state de CSP (jamais rechargé en direct) : SpotterEngineer-packs/next/ (paquet
-- extrait). Le dossier de l'app ne reçoit que la copie finale, surveillance des fichiers de CSP suspendue : clips
-- d'abord, pack.txt en dernier (une copie coupée laisse l'ancien pack, relu au lancement suivant, avec des clips déjà
-- à jour : jamais un pack.txt qui annonce des clips absents). Chaque fichier copié à côté (.new) puis mis en place d'un
-- seul coup, et seulement s'il a changé (pack déjà présent : seul ce qui change est écrit).
-- Séparé du port de la mise à jour de l'app (src/remote.lua, contrat figé) : aucun fichier de celle-ci n'est lu ni écrit.
-- Sans les fonctions de CSP (tests), le port est inerte.
local Update=require('src/update')
local Pack=require('src/langpack')
local M={}
M.work='SpotterEngineer-packs'
-- Beta 2.3.0 : étapes de la vérification une par image ; false : tout de suite (tests).
M.stepFrames=true
local function callable(f) return type(f)=='function' end
local function lib(name) local t=rawget(_G,name); return type(t)=='table' and t or nil end
local function folder(id)
 if not ac or not callable(ac.getFolder) or not ac.FolderID or not ac.FolderID[id] then return nil end
 local ok,path=pcall(ac.getFolder,ac.FolderID[id])
 if not ok or type(path)~='string' or path=='' then return nil end
 return (path:gsub('\\','/'):gsub('/+$',''))
end
local function hex(s)
 if type(s)~='string' then return nil end
 if #s==64 and s:match('^%x+$') then return s:lower() end
 if #s==32 then return (s:gsub('.',function(c) return string.format('%02x',c:byte()) end)) end
 return nil
end
local needed={'load','save','fileExists','deleteFile','copyFile','move','createDir','createFileDir','scanDir','scanZip','loadFromZip','extractFromZipAsync'}
function M.new()
 local p={ready=false}
 local web,JSON=lib('web'),lib('JSON')
 local app=folder('ScriptOrigin'); local state=folder('ExtCfgState')
 local ready=app~=nil and state~=nil and type(io)=='table' and web~=nil and callable(web.get) and JSON~=nil and callable(JSON.parse)
  and type(ac)=='table' and callable(ac.checksumSHA256)
 if ready then for _,name in ipairs(needed) do if not callable(io[name]) then ready=false end end end
 p.ready=ready
 local work=state and state..'/'..M.work
 local next=work and work..'/next'
 local function exists(f) if not f then return false end; local ok,r=pcall(io.fileExists,f); return ok and r==true end
 local function load(f) if not exists(f) then return nil end; local ok,t=pcall(io.load,f); return ok and type(t)=='string' and t or nil end
 local function delete(f) if exists(f) then pcall(io.deleteFile,f) end; return not exists(f) end
 local function watch(paused) if ac and callable(ac.pauseFilesWatching) then pcall(ac.pauseFilesWatching,paused) end end
 local function scan(dir,rel,out,dirs)
  io.scanDir(dir,'*',function(name,attr)
   if name=='.' or name=='..' or name=='' then return end
   local path=rel=='' and name or rel..'/'..name
   if attr and attr.isDirectory then scan(dir..'/'..name,path,out,dirs); if dirs then out[#out+1]=path end
   elseif not dirs then out[#out+1]=path end
  end)
  return out
 end
 local function clear(dir)
  if not dir then return end
  local ok,all=pcall(scan,dir,'',{},false)
  if ok and type(all)=='table' then for _,rel in ipairs(all) do pcall(io.deleteFile,dir..'/'..rel) end end
  if callable(io.deleteDir) then
   local ok2,subs=pcall(scan,dir,'',{},true)
   if ok2 and type(subs)=='table' then for _,rel in ipairs(subs) do pcall(io.deleteDir,dir..'/'..rel) end end
   pcall(io.deleteDir,dir)
  end
 end
 local function copy(a,b) pcall(io.createFileDir,b); local ok,r=pcall(io.copyFile,a,b,false); return ok and r~=false and exists(b) end
 local function swap(src,dst,want)
  local tmp=dst..'.new'
  delete(tmp)
  if not copy(src,tmp) then delete(tmp); return false end
  local ok,r=pcall(io.move,tmp,dst,true)
  if not ok or r==false or load(dst)~=want then delete(tmp); return false end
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
 local deferred,head,tail={},1,0
 if M.stepFrames~=false then function p.defer(fn) tail=tail+1; deferred[tail]=fn end end
 function p.runDeferred()
  if head>tail then head,tail=1,0; return end
  local fn=deferred[head]; deferred[head]=nil; head=head+1
  if fn then pcall(fn) end
 end
 -- Langues installées : sous-dossiers de lang/ au code de deux lettres qui portent un pack.txt.
 function p.codes()
  local out={}
  if not app or type(io)~='table' or not callable(io.scanDir) then return out end
  pcall(io.scanDir,app..'/lang','*',function(name,attr)
   if attr and attr.isDirectory and Pack.validCode(name) and exists(app..'/lang/'..name..'/pack.txt') then out[#out+1]=name end
  end)
  table.sort(out)
  return out
 end
 -- Clips d'une langue sans pack.txt (vox/<CODE>/ laissé par une version d'avant les packs).
 function p.orphans()
  local out={}
  if not app or type(io)~='table' or not callable(io.scanDir) then return out end
  pcall(io.scanDir,app..'/vox','*',function(name,attr)
   if attr and attr.isDirectory and Pack.validCode(name) and name~='EN' and not exists(app..'/lang/'..name..'/pack.txt') then out[#out+1]=name end
  end)
  table.sort(out)
  return out
 end
 function p.packText(code) return app and Pack.validCode(code) and load(app..'/lang/'..code..'/pack.txt') or nil end
 -- Extraction du paquet vérifié dans next/, puis contrôle : chaque fichier du pack extrait et identique au paquet.
 local staging=nil
 function p.stage(data,code,names,cb)
  if not ready then cb('unavailable'); return end
  local mine={}
  staging=mine
  clear(next); pcall(io.createDir,work); pcall(io.createDir,next)
  -- Dossier du pack.txt créé d'avance : CSP écrit le fichier « crucial » en dernier sans créer son dossier, et pack.txt
  -- est seul dans lang/<CODE> (vu en jeu le 10/12/2026 : « Failed to open file », pack.txt absent, les clips extraits).
  local dir=next
  for part in (Update.prefix..'lang/'..code):gmatch('[^/]+') do dir=dir..'/'..part; pcall(io.createDir,dir) end
  local ok,err=pcall(io.extractFromZipAsync,data,next,{crucial=Update.prefix..'lang/'..code..'/pack.txt'},function(e)
   if staging~=mine then return end
   staging=nil
   if e and e~='' then cb(tostring(e)); return end
   -- Comparaison par tranches de 3 ms, une par image (pas de saccade en roulant).
   local at=1
   local function step()
    if staging~=nil then return end
    local t0=os.clock()
    while at<=#names do
     local rel=names[at]
     if load(next..'/'..Update.prefix..rel)~=p.entry(data,Update.prefix..rel) then cb('fichier extrait different : '..rel); return end
     at=at+1
     if os.clock()-t0>=0.003 then break end
    end
    if at>#names then cb(nil) elseif p.defer then p.defer(step) else step() end
   end
   step()
  end)
  if not ok then staging=nil; cb('extraction: '..tostring(err)) end
 end
 -- Copie dans l'app des fichiers qui ont changé, pack.txt en dernier, par tranches (Beta 2.3.1 : les 905 clips d'un
 -- pack copiés d'un coup figeaient l'image environ 5 s, vu en jeu le 10/12/2026). p.placer rend une copie à faire avancer
 -- par w.step(budget en s, nil : tout d'un coup) : nil tant qu'elle n'est pas finie, puis true,nil,info ou false,fichier.
 -- Surveillance des fichiers suspendue avant chaque écriture (CSP la reprend seule au bout de quelques secondes) et
 -- rendue à la fin, réussie ou non. Fichier absent de l'app : copié directement puis relu ; présent : à côté puis
 -- remplacé (swap).
 local clock=os and (os.clock or os.preciseClock) or function() return 0 end
 local function slices()
  local w={progress=0,work=0,slices=0,longest=0}
  function w.measure(t0) local d=clock()-t0; w.work=w.work+d; w.slices=w.slices+1; if d>w.longest then w.longest=d end end
  function w.info(extra) extra.ms=w.work*1000; extra.slices=w.slices; extra.longest=w.longest*1000; return extra end
  return w
 end
 function p.placer(code,names)
  if not ready or not app then return nil end
  local order={}
  local text='lang/'..code..'/pack.txt'
  for _,rel in ipairs(names) do if rel~=text then order[#order+1]=rel end end
  order[#order+1]=text
  local at,copied,finished=1,0,false
  local w=slices()
  local function stop(ok,why) watch(false); finished=true; return ok,why end
  function w.step(budget)
   if finished then return nil end
   local t0=clock()
   watch(true)
   while at<=#order do
    local rel=order[at]
    local src,dst=next..'/'..Update.prefix..rel,app..'/'..rel
    local want=load(src)
    if want==nil then w.measure(t0); return stop(false,rel) end
    local have=load(dst)
    if want~=have then
     watch(true)
     local ok
     if have==nil and not exists(dst) then
      ok=copy(src,dst) and load(dst)==want
      if not ok then delete(dst) end
     else ok=swap(src,dst,want) end
     if not ok then w.measure(t0); return stop(false,rel) end
     copied=copied+1
    end
    at=at+1; w.progress=(at-1)/#order
    if budget and clock()-t0>=budget then break end
   end
   w.measure(t0)
   if at>#order then stop(true); return true,nil,w.info({compared=#order,copied=copied}) end
   return nil
  end
  return w
 end
 function p.place(code,names)
  local w=p.placer(code,names)
  if not w then return false,'indisponible' end
  return w.step(nil)
 end
 -- Retrait d'une langue : son pack.txt d'abord (plus relue même si la suite échoue), puis ses clips et dossiers vides,
 -- par tranches comme la copie (p.remover, w.step comme p.placer). Fichiers .wav seulement sous vox/<CODE> (et ses
 -- sous-dossiers vides), plus la liste VOICE_CLIPS.md du pack : rien d'autre n'est effacé.
 function p.remover(code)
  if not ready or not app or not Pack.validCode(code) or code=='EN' then return nil end
  local dir=app..'/vox/'..code
  local list,at,started,finished={},1,false,false
  local w=slices()
  function w.step(budget)
   if finished then return nil end
   local t0=clock()
   watch(true)
   if not started then
    started=true
    if not delete(app..'/lang/'..code..'/pack.txt') then watch(false); finished=true; w.measure(t0); return false,'pack.txt' end
    clear(app..'/lang/'..code)
    pcall(io.deleteFile,dir..'/VOICE_CLIPS.md')
    local ok,all=pcall(scan,dir,'',{},false)
    if ok and type(all)=='table' then
     for _,rel in ipairs(all) do if rel:lower():match('%.wav$') then list[#list+1]=rel end end
    end
    if budget and clock()-t0>=budget then w.measure(t0); return nil end
   end
   while at<=#list do
    watch(true)
    pcall(io.deleteFile,dir..'/'..list[at])
    at=at+1; w.progress=(at-1)/#list
    if budget and clock()-t0>=budget then w.measure(t0); return nil end
   end
   if callable(io.deleteDir) then
    local ok2,subs=pcall(scan,dir,'',{},true)
    if ok2 and type(subs)=='table' then for _,rel in ipairs(subs) do pcall(io.deleteDir,dir..'/'..rel) end end
    pcall(io.deleteDir,dir)
   end
   watch(false); finished=true; w.progress=1; w.measure(t0)
   return true,nil,w.info({removed=#list})
  end
  return w
 end
 function p.removePack(code)
  local w=p.remover(code)
  if not w then return false,'indisponible' end
  return w.step(nil)
 end
 function p.tidy() if ready then clear(next) end end
 return p
end
return M

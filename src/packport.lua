-- Chaque extraction a son répertoire dans cfg/extension/state/SpotterEngineer-packs.
-- Le journal conserve les anciens fichiers entre deux tranches et lors d'une coupure.
-- Le pack devient visible avec la dernière copie, celle de pack.txt.
-- Séparé du port de la mise à jour de l'app (src/remote.lua, contrat figé) : aucun fichier de celle-ci n'est lu ni écrit.
-- Sans les fonctions de CSP (tests), le port est inerte.
local Update=require('src/update')
local Pack=require('src/langpack')
local Catalog=require('src/catalog')
local M={}
M.work='SpotterEngineer-packs'
-- Beta 2.3.0 : étapes de la vérification une par image ; false : tout de suite (tests).
M.stepFrames=true
-- Clips au nommage historique qu'il faut au moins pour reconnaître un ancien pack sans pack.txt (p.orphans).
M.legacyMin=20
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
-- Reprise locale d'une copie ou d'un retrait interrompu (p.recover) : fichiers seulement, sans réseau ni zip.
local neededLocal={'load','save','fileExists','deleteFile','copyFile','move','createFileDir','scanDir'}
function M.new()
 local p={ready=false,recoverable=false}
 local web,JSON=lib('web'),lib('JSON')
 local app=folder('ScriptOrigin'); local state=folder('ExtCfgState')
 -- Relecture du 21/12/2026 (REV-26) : la reprise locale ne dépend plus de l'API web (sans elle, le dictionnaire d'une
 -- langue dont le retrait a été coupé restait absent).
 local recoverable=app~=nil and state~=nil and type(io)=='table'
 if recoverable then for _,name in ipairs(neededLocal) do if not callable(io[name]) then recoverable=false end end end
 local ready=recoverable and web~=nil and callable(web.get) and JSON~=nil and callable(JSON.parse)
  and type(ac)=='table' and callable(ac.checksumSHA256)
 if ready then for _,name in ipairs(needed) do if not callable(io[name]) then ready=false end end end
 p.ready=ready; p.recoverable=recoverable
 local work=state and state..'/'..M.work
 local function exists(f) if not f then return false end; local ok,r=pcall(io.fileExists,f); return ok and r==true end
 local function load(f) if not exists(f) then return nil end; local ok,t=pcall(io.load,f); return ok and type(t)=='string' and t or nil end
 local function delete(f) if exists(f) then pcall(io.deleteFile,f) end; return not exists(f) end
 local function watch(paused) if ac and callable(ac.pauseFilesWatching) then pcall(ac.pauseFilesWatching,paused) end end
 local function scan(dir,rel,out,dirs)
  io.scanDir(dir,'*',function(name,attr)
   if not Update.safeRel(name) or name:find('/',1,true) then return end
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
 local function swap(src,dst,want,id)
  local tmp=dst..'.spe-'..id
  if exists(tmp) then return false end
  watch(true)
  if not copy(src,tmp) then delete(tmp); return false end
  -- CSP peut reprendre la surveillance entre deux écritures.
  watch(true)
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
 -- Les clips personnels hors catalogue et les notes, même dans lang/XX,
 -- restent sur place. Pour un ancien pack orphelin, reconnaître le nommage historique.
 local function legacy(name)
  local base=name:gsub('^F/','')
  return base:match('^%d+_[%w_%-]+%.wav$') or base:match('^num/%d+%.wav$') or
   base:match('^num/%dxx%.wav$') or base:match('^num/01_[%w_%-]+%.wav$') or
   base:match('^pos/%d+%.wav$') or base:match('^sec/%d+%.wav$')
 end
 -- Relecture du 21/12/2026 (REV-22) : un seul enregistrement personnel au nom numéroté (« 99_prive.wav ») suffisait à
 -- proposer le retrait de la langue, qui l'effaçait. Il faut maintenant la structure d'un pack généré : au moins
 -- M.legacyMin clips au nommage historique, dont des nombres (num/, pos/ ou sec/).
 function p.orphans()
  local out={}
  if not app or type(io)~='table' or not callable(io.scanDir) then return out end
  pcall(io.scanDir,app..'/vox','*',function(name,attr)
   if attr and attr.isDirectory and Pack.validCode(name) and name~='EN' and not exists(app..'/lang/'..name..'/pack.txt') then
    local ok,files=pcall(scan,app..'/vox/'..name,'',{},false)
    if ok then
     local n,numbers=0,false
     for _,rel in ipairs(files) do
      if legacy(rel) then
       n=n+1
       local base=rel:gsub('^F/','')
       if base:match('^num/') or base:match('^pos/') or base:match('^sec/') then numbers=true end
      end
     end
     if n>=M.legacyMin and numbers then out[#out+1]=name end
    end
   end
  end)
  table.sort(out)
  return out
 end
 function p.packText(code) return app and Pack.validCode(code) and load(app..'/lang/'..code..'/pack.txt') or nil end
 -- Extraction isolée par tentative. Une ancienne extraction CSP peut finir après
 -- l'annulation, y compris si un autre téléchargement est déjà prêt.
 local clock=os and (os.preciseClock or os.clock) or function() return 0 end
 local serial=0
 local function unique()
  serial=serial+1
  return string.format('%.0f-%.0f-%d',os.time(),math.floor(clock()*1000000),serial)
 end
 local function cleanup(root)
  if not p.defer then clear(root); return end
  -- Le nettoyage ne doit pas faire des centaines de suppressions dans l'image de fin.
  local paths,dirs,at=nil,nil,1
  local function drain()
   local t0=clock()
   if not paths then
    paths=scan(root,'',{},false); dirs=scan(root,'',{},true)
   end
   while at<=#paths do
    delete(root..'/'..paths[at]); at=at+1
    if clock()-t0>=0.003 then p.defer(drain); return end
   end
   if callable(io.deleteDir) then
    for _,rel in ipairs(dirs) do pcall(io.deleteDir,root..'/'..rel) end
    pcall(io.deleteDir,root)
   end
  end
  p.defer(drain)
 end
 local function allowed(code,rel)
  if not Update.safeRel(rel) then return false end
  if rel=='lang/'..code..'/pack.txt' or rel=='vox/'..code..'/VOICE_CLIPS.md' then return true end
  return rel:sub(1,7)=='vox/'..code..'/' and rel:lower():match('%.wav$')~=nil
 end
 local staging
 function p.discard()
  local s=staging; staging=nil
  if s and not s.extracting then cleanup(s.root) end
 end
 function p.stage(data,code,names,cb)
  if not ready or not Pack.validCode(code) or code=='EN' then cb('unavailable'); return end
  p.discard()
  local mine={root=work..'/stage-'..unique(),extracting=true,code=code,expected={}}
  staging=mine
  local dir=mine.root
  pcall(io.createDir,work); pcall(io.createDir,dir)
  -- CSP attend le dossier du fichier crucial, même si le ZIP n'a pas d'entrée dossier.
  for part in (Update.prefix..'lang/'..code):gmatch('[^/]+') do dir=dir..'/'..part; pcall(io.createDir,dir) end
  local at=1
  local function step()
   if staging~=mine or mine.done then return end
   local t0=clock()
   while at<=#names do
    local rel=names[at]
    if not allowed(code,rel) then cb('chemin refuse'); return end
    local want=p.entry(data,Update.prefix..rel)
    if not want or want=='' or load(mine.root..'/'..Update.prefix..rel)~=want then
     cb('fichier extrait different : '..rel); return
    end
    mine.expected[rel]=want
    at=at+1
    if p.defer and at<=#names and clock()-t0>=0.003 then p.defer(step); return end
   end
   mine.done=true; cb(nil)
  end
  local ok,err=pcall(io.extractFromZipAsync,data,mine.root,{crucial=Update.prefix..'lang/'..code..'/pack.txt'},function(e)
   if not mine.extracting then return end
   mine.extracting=false
   if staging~=mine then cleanup(mine.root); return end
   if e and e~='' then cb(tostring(e)); return end
   step()
  end)
  if not ok and mine.extracting then mine.extracting=false; cb('extraction: '..tostring(err)) end
 end
 local function slices()
  local w={progress=0,work=0,slices=0,longest=0}
  function w.measure(t0) local d=clock()-t0; w.work=w.work+d; w.slices=w.slices+1; if d>w.longest then w.longest=d end end
  function w.info(extra) extra.ms=w.work*1000; extra.slices=w.slices; extra.longest=w.longest*1000; return extra end
  return w
 end
 -- Avant chaque remplacement ou retrait, enregistrer l'original hors du jeu.
 -- Le marqueur reste en place en cas d'interruption ou de restauration impossible.
 local marker=work and work..'/transaction.txt'
 local function save(path,data)
  pcall(io.createFileDir,path)
  local ok,res=pcall(io.save,path,data,false)
  return ok and res~=false and load(path)==data
 end
 local function begin(code)
  if not ready or not Pack.validCode(code) or code=='EN' or exists(marker) then return nil end
  local id=unique()
  return {code=code,id=id,root=work..'/undo-'..id,undo={},existing=exists(app..'/lang/'..code..'/pack.txt')}
 end
 local function remember(tx,rel,have,want)
  -- Un premier téléchargement sans pack.txt peut laisser des clips orphelins
  -- réutilisables. Aucun fichier antérieur n'est écrasé sans sa sauvegarde.
  if have==nil and not tx.existing then return true end
  if not tx.open then
   local tmp=tx.root..'/transaction.writing'
   local text=tx.code..' '..tx.id
   if not save(tmp,text) then return false end
   local ok,done=pcall(io.move,tmp,marker,false)
   if not ok or done==false or load(marker)~=text then return false end
   tx.open=true
  end
  local item=rel..(have~=nil and '.old' or '.added')
  local path=tx.root..'/'..item
  local data=have or want
  if not save(path..'.writing',data) then return false end
  local ok,done=pcall(io.move,path..'.writing',path,false)
  if not ok or done==false or load(path)~=data then return false end
  tx.undo[#tx.undo+1]=item
  return true
 end
 local function restore(tx,item)
  local rel,kind=item:match('^(.*)%.(%a+)$')
  if not rel or not allowed(tx.code,rel) or (kind~='old' and kind~='added') then return false end
  local src,dst=tx.root..'/'..item,app..'/'..rel
  local data=load(src)
  if data==nil then return false end
  watch(true)
  if not delete(dst..'.spe-'..tx.id) then return false end
  if kind=='added' then return not exists(dst) or load(dst)==data and delete(dst) end
  return load(dst)==data or swap(src,dst,data,tx.id)
 end
 local function close(tx)
  if not tx.open then return true end
  if not delete(marker) then return false end
  tx.open=false; cleanup(tx.root)
  return true
 end
 function p.recover()
  if not marker or not exists(marker) then return true end
  local text=load(marker) or ''
  local code,id=text:match('^([A-Z][A-Z]) (%d+%-%d+%-%d+)$')
  if not recoverable or not code or code=='EN' then return false,'transaction.txt',text:match('^([A-Z][A-Z]) ') end
  local tx={open=true,root=work..'/undo-'..id,code=code,id=id}
  local ok,items=pcall(scan,tx.root,'',{},false)
  if not ok then return false,tx.root,code end
  local failed
  table.sort(items)
  for k=#items,1,-1 do
   local item=items[k]
   if not item:match('%.writing$') then
    local read,done=pcall(restore,tx,item)
    if not read or not done then failed=item end
   end
  end
  watch(false)
  if failed then return false,failed,code end
  if not close(tx) then return false,'transaction.txt',code end
  return true
 end
 -- L'erreur et l'annulation des écritures restent dans le même travail découpé.
 local function worker(tx,count,change,result)
  local w=slices()
  local at,finished,why,failed=1,false,nil,nil
  function w.step(budget)
   if finished then return nil end
   local t0=clock()
   watch(true)
   repeat
    if why then
     local item=table.remove(tx.undo)
     if not item then
      if not failed and not close(tx) then failed='transaction.txt' end
      if failed then p.recoveryError=failed end
      watch(false); w.measure(t0); finished=true
      return false,failed and (why..' / reprise : '..failed) or why
     end
     local read,done=pcall(restore,tx,item)
     if not read or not done then failed=item end
    else
     local ok,done,err=pcall(change,at)
     if not ok or not done then why=tostring(ok and err or done)
     elseif at==count then
      if close(tx) then
       watch(false); w.progress=1; finished=true; w.measure(t0)
       return true,nil,w.info(result)
      end
      why='transaction.txt'
     else
      w.progress=at/count; at=at+1
     end
    end
   until budget and clock()-t0>=budget
   w.measure(t0)
   return nil
  end
  return w
 end
 -- Un paquet ne doit pas écraser ou retirer les enregistrements personnels.
 local function managed(code)
  local definition=Pack.parse(p.packText(code))
  if not (Catalog.has(code) and definition and (next(definition.file) or next(definition.clip))) then return legacy end
  local names={}
  Catalog.eachFile(function(rel) names[rel:sub(4)]=true end,{code})
  return function(rel) return names[rel] end
 end
 function p.placer(code,names)
  local stage=staging
  if not stage or not stage.done or stage.code~=code then return nil end
  local tx=begin(code)
  if not tx then return nil end
  local text='lang/'..code..'/pack.txt'
  local owns=managed(code)
  local order={}
  for _,rel in ipairs(names) do if rel~=text then order[#order+1]=rel end end
  order[#order+1]=text
  local info={compared=#order,copied=0}
  return worker(tx,#order,function(at)
   local rel=order[at]
   local src,dst=stage.root..'/'..Update.prefix..rel,app..'/'..rel
   local want=stage.expected[rel]
   if not want or load(src)~=want then return false,rel end
   local have=load(dst)
   if want==have then return true end
   if have and rel:lower():match('%.wav$') and not owns(rel:sub(8)) then return false,rel end
   if have==nil and exists(dst) or not remember(tx,rel,have,want) then return false,rel end
   if not swap(src,dst,want,tx.id) then return false,rel end
   info.copied=info.copied+1
   return true
  end,info)
 end
 function p.place(code,names)
  local w=p.placer(code,names)
  if not w then return false,'indisponible' end
  return w.step(nil)
 end
 function p.remover(code)
  local tx=begin(code)
  if not tx then return nil end
  local vox='vox/'..code..'/'
  local text='lang/'..code..'/pack.txt'
  local list={text,vox..'VOICE_CLIPS.md'}
  local owns=managed(code)
  local ok,all=pcall(scan,app..'/'..vox:sub(1,-2),'',{},false)
  if not ok then return nil end
  for _,rel in ipairs(all) do
   if Update.safeRel(rel) and owns(rel) then list[#list+1]=vox..rel end
  end
  local info={removed=0}
  return worker(tx,#list,function(at)
   local rel=list[at]
   local dst=app..'/'..rel
   if not exists(dst) then return true end
   local have=load(dst)
   if not have or not remember(tx,rel,have) then return false,rel end
   watch(true)
   if not delete(dst) then return false,rel end
   if at>2 then info.removed=info.removed+1 end
   return true
  end,info)
 end
 function p.removePack(code)
  local w=p.remover(code)
  if not w then return false,'indisponible' end
  return w.step(nil)
 end
 function p.tidy() p.discard() end
 return p
end
return M

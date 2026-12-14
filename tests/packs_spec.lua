-- Packs de langue (Beta 2.3.0) : liste publiée (src/packs.lua), contenu confiné au pack, installation de partout et
-- copie à l'arrêt, refus (empreinte, chemin, autre langue), retrait ; règles des nombres d'un pack (src/catalog.lua,
-- src/say.lua) : séparateur, accord, centaines aux mots propres, « un » accordé à l'unité.
local Packs=require('src/packs')
local Pack=require('src/langpack')
local Update=require('src/update')
local Catalog=require('src/catalog')
local Say=require('src/say')
local Voice=require('src/voice')
local check=require('tests/helpers').check
local T={}
local PREFIX=Update.prefix
local function releaseJson(code,version,size,extra)
 local tag=code:lower()..'-'..version
 local base=Packs.download..tag..'/'
 local zip='SpotterEngineer-'..code..'-'..version..'.zip'
 local sha='SpotterEngineer-'..code..'-'..version..'.sha256'
 local r={tag_name=tag,draft=false,prerelease=false,assets={{name=zip,browser_download_url=base..zip,size=size or 100},{name=sha,browser_download_url=base..sha}}}
 for k,v in pairs(extra or {}) do r[k]=v end
 return r
end
local PACK_IT='meta.code=IT\nmeta.name=Italiano\nmeta.version=1.1.0\nmeta.catalog=1\nrule.decimal=,\nclip.green=Bandiera verde.\n'
-- Faux port : réseau (urls -> réponses), zip (data -> entrées et contenus), fichiers de l'app.
local function fakePort(over)
 local p={log={},placed=nil,removed=nil,released=0}
 p.responses={}
 function p.get(url,_,cb) local r=p.responses[url]; if r then cb(r.err,r.status,r.body) else cb('404',404,nil) end end
 function p.json(text) return type(text)=='table' and text or nil end
 function p.sha256(data) return p.zip and data==p.zip.data and p.zip.sha or 'bad' end
 function p.entries(data) return p.zip and p.zip.data==data and p.zip.entries or nil end
 function p.entry(data,name) return p.zip and p.zip.data==data and p.zip.files[name] or nil end
 function p.stage(_,code,names,cb) p.staged={code=code,names=names}; cb(nil) end
 function p.place(code,names) p.placed={code=code,names=names}; return true,nil,{compared=#names,copied=#names,ms=1} end
 function p.removePack(code) p.removed=code; return true end
 function p.beforeCopy() p.released=p.released+1 end
 for k,v in pairs(over or {}) do p[k]=v end
 return p
end
-- Paquet IT 1.1.0 publié : zip (data), empreinte, entrées.
local function publish(p,m,files,pack)
 local data=string.rep('z',100)
 local entries,content={},{}
 for _,rel in ipairs(files) do entries[#entries+1]=PREFIX..rel; content[PREFIX..rel]='x' end
 entries[#entries+1]=PREFIX..'lang/IT/pack.txt'
 content[PREFIX..'lang/IT/pack.txt']=pack or PACK_IT
 p.zip={data=data,sha=string.rep('a',64),entries=entries,files=content}
 local r=releaseJson('IT','1.1.0',#data)
 p.responses[r.assets[1].browser_download_url]={status=200,body=data}
 p.responses[r.assets[2].browser_download_url]={status=200,body=string.rep('a',64)..'  '..r.assets[1].name..'\n'}
 m.remote={IT=Packs.release(r)}
end
function T.PACKS_RELEASES()
 local list=Packs.releases({releaseJson('IT','1.0.0'),releaseJson('IT','1.2.0'),releaseJson('ES','1.0.0',nil,{draft=true}),
  releaseJson('EN','1.0.0'),{tag_name='v2.3.0'},releaseJson('FR','1.0.0',Packs.sizeMax+1)})
 check(list.IT and list.IT.version=='1.2.0' and list.IT.code=='IT','newest version of each language')
 check(not list.ES and not list.EN and not list.FR,'drafts, English and oversized packs ignored')
 local bad=releaseJson('IT','1.0.0'); bad.assets[1].browser_download_url='https://example.com/x.zip'
 check(Packs.release(bad)==nil,'asset outside this repository refused')
 check(Packs.releases('x')==nil,'unreadable answer')
end
function T.PACKS_CONTENTS_CONFINED()
 local ok=Packs.contents({PREFIX..'vox/',PREFIX..'vox/IT/',PREFIX..'vox/IT/num/',PREFIX..'vox/IT/num/07.wav',PREFIX..'lang/IT/pack.txt'},'IT')
 check(ok and #ok==2,'pack files only (folders skipped)')
 check(Packs.contents({PREFIX..'src/update.lua',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'app code refused')
 check(Packs.contents({PREFIX..'vox/IT/VOICE_CLIPS.md',PREFIX..'lang/IT/pack.txt'},'IT'),'list of the clips accepted')
 check(Packs.contents({PREFIX..'vox/IT/README.md',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'other non-clip file refused')
 check(Packs.contents({PREFIX..'vox/IT/num/VOICE_CLIPS.md',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'list only at the root of the pack voices')
 check(Packs.contents({PREFIX..'vox/FR/01.wav',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'another language refused')
 check(Packs.contents({PREFIX..'vox/IT/../../src/x.wav',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'climbing path refused')
 check(Packs.contents({PREFIX..'vox/IT/a.lua',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'only .wav clips')
 check(Packs.contents({PREFIX..'vox/IT/a.wav'},'IT')==nil,'pack.txt required')
 check(Packs.contents({PREFIX..'vox/IT/A.wav',PREFIX..'vox/IT/a.wav',PREFIX..'lang/IT/pack.txt'},'IT')==nil,'case duplicates refused')
end
function T.PACKS_INSTALL_AT_STOP()
 local m=Packs.new(); local p=fakePort()
 publish(p,m,{'vox/IT/01_green.wav'})
 check(Packs.offer(m,'IT')=='install' and Packs.view(m,'IT')=='install' and Packs.offer(m,'EN')==nil,'offered: install')
 check(Packs.install(m,p,'IT',0),'download started while driving')
 check(m.job.phase=='ready' and p.staged and p.staged.code=='IT','verified and staged at once (no defer)')
 check(Packs.tick(m,p,false,1)==nil and m.job.phase=='ready' and not p.placed,'nothing copied while driving')
 check(Packs.tick(m,p,'still',2)==nil and Packs.tick(m,p,'still',3)==nil,'stopped: waits the hold')
 local ev,code,pack=Packs.tick(m,p,'still',4.1)
 check(ev=='installed' and code=='IT' and pack.meta.version=='1.1.0' and p.placed and p.released==1,'copied at the stop, clips released first')
 check(m.installed.IT and m.installed.IT.version=='1.1.0' and Packs.offer(m,'IT')==nil,'installed, nothing more offered')
 -- Version plus récente publiée : mise à jour proposée.
 m.remote.IT.version='1.2.0'
 check(Packs.offer(m,'IT')=='update','newer pack: update offered')
end
function T.PACKS_PAUSE_COPIES_AT_ONCE()
 local m=Packs.new(); local p=fakePort()
 publish(p,m,{})
 Packs.install(m,p,'IT',0)
 check(Packs.tick(m,p,true,0.1)=='installed','pause: copied at once')
end
-- Beta 2.3.1 : copie et retrait par tranches avec un port qui les propose (placer, remover) : commencés à l'arrêt, ils
-- continuent même si la voiture repart, sans annulation possible ; clips de la langue relâchés avant chaque tranche.
local function slicedPort(n)
 local p=fakePort()
 p.slices={}; p.budgets={}
 local function worker(kind,code)
  local w={progress=0,left=n}
  function w.step(budget)
   p.budgets[#p.budgets+1]=budget
   w.left=w.left-1; w.progress=(n-w.left)/n
   if w.left>0 then return nil end
   if kind=='place' then p.placed={code=code} else p.removed=code end
   return true,nil,{compared=n,copied=n,removed=n,ms=1,slices=n,longest=1}
  end
  return w
 end
 function p.placer(code) return worker('place',code) end
 function p.remover(code) return worker('remove',code) end
 function p.beforeSlice(code) p.slices[#p.slices+1]=code end
 return p
end
function T.PACKS_PLACE_IN_SLICES()
 local m=Packs.new(); local p=slicedPort(3)
 publish(p,m,{'vox/IT/01_green.wav'})
 Packs.install(m,p,'IT',0)
 check(Packs.tick(m,p,'still',1)==nil and Packs.tick(m,p,'still',4.1)==nil,'stopped: copy started, not finished')
 check(m.job.phase=='placing' and p.released==1 and #p.slices==1 and p.slices[1]=='IT','first slice at the stop, clips released once first')
 check(Packs.view(m,'IT')=='ready' and math.abs(Packs.progress(m,'IT')-1/3)<1e-9 and Packs.busy(m),'shown as ready with its progress, busy')
 check(not Packs.cancel(m) and m.job.phase=='placing','a started copy cannot be cancelled')
 check(Packs.tick(m,p,false,5)==nil and m.job.phase=='placing','the car moves off: the copy goes on')
 local ev,code=Packs.tick(m,p,true,6)
 check(ev=='installed' and code=='IT' and m.installed.IT and #p.slices==3,'installed by the last slice')
 check(p.budgets[1]==Packs.slice and p.budgets[2]==Packs.slice and p.budgets[3]==Packs.slicePaused,'short slices, longer while paused')
 check(Packs.progress(m,'IT')==nil and not Packs.busy(m),'done: no progress left, not busy')
 check(Packs.remove(m,'IT') and Packs.tick(m,p,true,7)==nil and m.job.phase=='removing' and Packs.view(m,'IT')=='removeReady','removal started in slices')
 check(Packs.tick(m,p,false,8)==nil and select(1,Packs.tick(m,p,false,9))=='removed' and p.removed=='IT' and not m.installed.IT,'removal goes on while driving, then removed')
end
function T.PACKS_SLICE_FAILURE()
 local m=Packs.new(); local p=slicedPort(3)
 local placer=p.placer
 function p.placer(code) local w=placer(code); local step=w.step; function w.step(b) step(b); return false,'vox/IT/01_green.wav' end; return w end
 publish(p,m,{'vox/IT/01_green.wav'})
 Packs.install(m,p,'IT',0)
 check(Packs.tick(m,p,true,1)==nil and m.job.phase=='failed' and m.job.error=='write' and m.job.detail=='vox/IT/01_green.wav','failed slice: write error on that file')
 check(not m.installed.IT and not Packs.busy(m) and m.job.work==nil,'not installed, nothing left running')
end
function T.PACKS_REFUSED()
 -- Empreinte fausse.
 local m=Packs.new(); local p=fakePort(); publish(p,m,{'vox/IT/a.wav'})
 p.zip.sha=string.rep('b',64)
 Packs.install(m,p,'IT',0)
 check(m.job.phase=='failed' and m.job.error=='hash' and not p.staged,'wrong digest: refused, nothing staged')
 -- Chemin hors du pack.
 m=Packs.new(); p=fakePort(); publish(p,m,{'src/update.lua'})
 Packs.install(m,p,'IT',0)
 check(m.job.phase=='failed' and m.job.error=='format','path outside the pack refused')
 -- pack.txt d'une autre langue ou d'une autre version.
 m=Packs.new(); p=fakePort(); publish(p,m,{},PACK_IT:gsub('meta.code=IT','meta.code=ES'))
 Packs.install(m,p,'IT',0)
 check(m.job.phase=='failed' and m.job.error=='format','pack of another language refused')
 m=Packs.new(); p=fakePort(); publish(p,m,{},PACK_IT:gsub('1%.1%.0','1.0.9'))
 Packs.install(m,p,'IT',0)
 check(m.job.phase=='failed','pack of another version refused')
 -- Taille différente de celle annoncée.
 m=Packs.new(); p=fakePort(); publish(p,m,{})
 m.remote.IT.zip.size=99
 Packs.install(m,p,'IT',0)
 check(m.job.phase=='failed' and m.job.error=='format','size differs from the release: refused')
 -- Réseau.
 m=Packs.new(); p=fakePort(); publish(p,m,{}); p.responses={}
 Packs.install(m,p,'IT',0)
 check(m.job.phase=='failed' and m.job.error=='net' and Packs.view(m,'IT')=='failed','network failure said')
 check(Packs.install(m,p,'IT',1),'a failed job can be retried')
end
function T.PACKS_REMOVE_AND_CANCEL()
 local m=Packs.new(); local p=fakePort()
 m.installed.IT={version='1.0.0',name='Italiano'}
 check(Packs.remove(m,'IT') and Packs.view(m,'IT')=='removeReady','removal waits for the stop')
 check(Packs.tick(m,p,false,0)==nil and not p.removed,'not while driving')
 check(Packs.tick(m,p,true,1)=='removed' and p.removed=='IT' and not m.installed.IT,'removed at the stop')
 m.installed.IT={version='1.0.0'}
 Packs.remove(m,'IT'); check(Packs.cancel(m) and m.job==nil,'removal cancelled')
 check(not Packs.remove(m,'ES'),'nothing to remove')
end
function T.PACKS_OLD_VOICES_REMOVABLE()
 local m=Packs.new(); local p=fakePort()
 p.codes=function() return {} end
 p.orphans=function() return {'FR','EN','xx'} end
 Packs.loadInstalled(m,p,function() end)
 check(m.orphans.FR and not m.orphans.EN and not m.orphans.xx,'old vox/FR without pack: offered for removal')
 check(Packs.remove(m,'FR') and Packs.tick(m,p,true,0)=='removed' and p.removed=='FR' and not m.orphans.FR,'removed at the stop')
end
function T.PACKS_CHECK_AND_LOAD()
 local m=Packs.new(); local p=fakePort()
 p.responses[Packs.api]={status=200,body={releaseJson('IT','1.0.0')}}
 Packs.check(m,p,0)
 check(m.phase=='idle' and m.remote.IT,'list read')
 p.responses[Packs.api]={status=403,body=nil}
 Packs.check(m,p,1)
 check(m.phase=='failed' and m.error=='rate','request limit said')
 -- Packs du dossier de l'app : lus, installés ; un pack illisible ou d'un autre code ignoré.
 local texts={IT=PACK_IT,ES='meta.code=IT\n',DE='not a pack'}
 p.codes=function() return {'DE','ES','IT'} end
 p.packText=function(code) return texts[code] end
 local got={}
 local codes=Packs.loadInstalled(m,p,function(code,pack) got[code]=pack.meta.version end)
 check(#codes==1 and codes[1]=='IT' and got.IT=='1.1.0' and m.installed.IT.name=='Italiano','only valid packs of their own code')
end
-- Règles d'un pack dans la radio : espagnol (séparateur, centaines aux mots propres, « una vuelta »).
local PACK_ES=table.concat({'meta.code=ES','meta.name=Español','meta.version=1.0.0','rule.decimal=,','rule.singular=one',
 'rule.second=segundo','rule.seconds=segundos','rule.position=Estás P%d.','rule.positionSpoken=Estás en posición %d.',
 'rule.hundred=words','num.1xx=ciento','num.2xx=doscientos','num.3xx=trescientos','num.4xx=cuatrocientos','num.5xx=quinientos',
 'num.6xx=seiscientos','num.7xx=setecientos','num.8xx=ochocientos','num.9xx=novecientos','num.1.lapOne=una',
 'clip.laps=vueltas.','clip.lapOne=vuelta.','clip.gapAhead=Diferencia delante:','note.perLap=/vuelta','note.behind=(detrás %d)'},'\n')
function T.PACK_RULES_IN_THE_RADIO()
 local pack=assert(Pack.parse(PACK_ES))
 check(Catalog.install('ES',pack),'pack installed in the catalog')
 check(Catalog.clips.green.ES=='01_green.wav' and Catalog.clips.green.textES==Catalog.clips.green.textEN,'missing file name and text: English')
 check(Catalog.notes.perLap.ES=='/vuelta' and Catalog.notes.behind.ES==Catalog.notes.behind.EN,'note with other format marks: English')
 check(Catalog.positionText('ES',7)=='Estás P7.' and Catalog.positionSpoken('ES',7)=='Estás en posición 7.','position rules')
 local files={}
 Catalog.eachFile(function(rel) files[rel]=true end,{'ES'})
 check(files['ES/num/100.wav'] and files['ES/num/1xx.wav'] and files['ES/F/num/9xx.wav'] and files['ES/num/01_lapOne.wav'],'own hundreds and agreed one expected')
 check(Catalog.fileCount({'ES'})==Catalog.fileCount({'EN'})+36+2,'file count of the language')
 local v=Voice.new({play=function() return {} end,playing=function() return false end,stop=function() end})
 local s=Say.new(v,files,'vox','ES')
 check(s.lang=='ES' and Say.mark(s)==',','language and decimal mark')
 check(Say.text(s,{'gapAhead',{n=1.2,dec=1,unit='s'}})=='Diferencia delante: 1,2 segundos.' or Say.text(s,{'gapAhead',{n=1.2,dec=1,unit='s'}})=='Diferencia delante: 1,2 segundos','seconds written with the rules: '..Say.text(s,{'gapAhead',{n=1.2,dec=1,unit='s'}}))
 local p=Say.paths(s,Say.expand(s,{{n=1},'laps'}))
 check(p and p[1]=='vox/ES/num/01_lapOne.wav' and p[2]=='vox/ES/'..Catalog.clips.lapOne.ES,'one lap: agreed « una » then « vuelta »')
 check(Say.text(s,{{n=1},'laps'})=='1 vuelta.','written with the digit')
 p=Say.paths(s,Say.expand(s,{{n=3},'laps'}))
 check(p and p[1]=='vox/ES/num/03.wav','other numbers unchanged')
 p=Say.paths(s,Say.expand(s,{{n=100}}))
 check(p and #p==1 and p[1]=='vox/ES/num/100.wav','exact hundred: its own clip (cien)')
 p=Say.paths(s,Say.expand(s,{{n=215}}))
 check(p and #p==2 and p[1]=='vox/ES/num/2xx.wav' and p[2]=='vox/ES/num/15.wav','215: doscientos + quince')
 -- Sans pack : l'anglais.
 Say.setLanguage(s,'DE'); check(s.lang=='EN','language without pack: English')
 Catalog.uninstall('ES'); Say.setLanguage(s,'ES'); check(s.lang=='EN' and not Catalog.has('ES'),'pack removed: English')
end
function T.UPPERCASE_ITALIAN_SPANISH()
 local W=require('src/kit')
 check(W.upper('perché più così, año, ¿cómo? ¡sí! último')=='PERCHÉ PIÙ COSÌ, AÑO, ¿CÓMO? ¡SÍ! ÚLTIMO','accents of Italian and Spanish in capitals: '..W.upper('perché più così, año, ¿cómo? ¡sí! último'))
end
-- Beta 2.3.2 : Ä Ö Ü en capitales, ß en SS (pas de ẞ dans les polices).
function T.UPPERCASE_GERMAN()
 local W=require('src/kit')
 local s=W.upper('Größe, Bremsbalance hinten, Überholmodus, Schäden')
 check(s=='GRÖSSE, BREMSBALANCE HINTEN, ÜBERHOLMODUS, SCHÄDEN','German capitals: '..s)
end
return T

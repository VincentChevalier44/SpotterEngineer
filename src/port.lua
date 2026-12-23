-- Port vers CSP : seul module qui appelle ac.*, io.*, ui.MediaPlayer… (comme src/applier.lua d'AdvancedIA). Tout
-- appel risqué est protégé ; sans la fonction, la donnée reste à sa valeur neutre.
--   ouverture du pont (ac.connect, même constructeur de structure qu'AdvancedIA) et détection de l'installation ;
--   lecture de la simulation et des voitures dans des tables réutilisées (aucune table neuve par image) ;
--   lecture des clips de voix (ac.AudioEvent.fromFile, comme les bips d'AdvancedIA) ;
--   données de la voiture : courbes d'usure (tyres.ini, data.acd compris), réservoir et temps d'arrêt (car.ini).
local Layout=require('src/bridge_layout')
local Strategy=require('src/strategy')
local Catalog=require('src/catalog')
local Compounds=require('src/compounds')
local M={}
local function callable(f) return type(f)=='function' or type(f)=='cdata' end
local function num(x,d) if type(x)=='number' and x==x and x~=math.huge and x~=-math.huge then return x end return d or 0 end
M.callable=callable
function M.appDir() local ok,d=pcall(ac.dirname); return ok and d or '' end
function M.luaAppsDir()
 local ok,d=pcall(function() return ac.getFolder(ac.FolderID.ACAppsLua) end)
 if ok and type(d)=='string' and d~='' then return (d:gsub('\\','/')) end
 local app=M.appDir():gsub('\\','/')
 return app:match('^(.*)/[^/]+$') or ''
end
function M.clock() if os and callable(os.preciseClock) then return os.preciseClock() end return os.clock() end
-- Dossier des polices (relatif à l'app) seulement si tous les fichiers sont là, comme AdvancedIA ; sinon nil :
-- Segoe UI et Consolas.
local fontFiles={'barlow/Barlow-Regular.ttf','barlow/Barlow-SemiBold.ttf','barlowcondensed/BarlowCondensed-SemiBold.ttf',
 'barlowcondensed/BarlowCondensed-Bold.ttf','barlowcondensed/BarlowCondensed-ExtraBoldItalic.ttf','jetbrainsmono/JetBrainsMono-Medium.ttf'}
function M.fontDir()
 local dir=M.appDir():gsub('\\','/')
 local ok,present=pcall(function()
  for _,file in ipairs(fontFiles) do if not io.fileExists(dir..'/fonts/'..file) then return false end end
  return true
 end)
 return ok and present and 'fonts' or nil
end
-- Taille de l'écran (overlays), comme AdvancedIA : ac.getUI().windowSize, ou nil.
function M.screen()
 if not callable(ac.getUI) then return nil end
 local ok,s=pcall(ac.getUI)
 if ok and s and s.windowSize and type(s.windowSize.x)=='number' and s.windowSize.x>0 then return s.windowSize end
 return nil
end
-- Bureau d'applications AC courant (1 à 4), comme SuperHUD : ac.getUI().currentDesktop (0 à 3), ou nil s'il est
-- illisible (version de CSP sans bureaux).
local function readDesktop() return ac.getUI().currentDesktop end
function M.desktop()
 if not callable(ac.getUI) then return nil end
 local ok,v=pcall(readDesktop)
 if ok and type(v)=='cdata' then v=tonumber(v) end
 if ok and type(v)=='number' and v==math.floor(v) and v>=0 and v<4 then return v+1 end
 return nil
end
-- Fenêtre de réglages en jeu (NAME de WINDOW_1 dans manifest.ini), retrouvée comme SuperHUD retrouve sa fenêtre de
-- configuration : ac.getAppWindows puis ac.accessAppWindow, recherche au plus une fois par seconde ; nil sans ces API.
M.gameTitle='SpotterEngineer - Config'
local gameWin={w=nil,next=-1e9}
-- Recherche protégée, fonction du module (aucune fermeture créée à chaque image ; relecture du 15/11/2026).
local function findGameWindow()
 local w=gameWin.w
 if w and w:valid() then return w end
 local now=os.clock()
 if now<gameWin.next then return nil end
 gameWin.next=now+1
 for _,item in ipairs(ac.getAppWindows()) do
  if item.title==M.gameTitle or item.name==M.gameTitle then
   w=ac.accessAppWindow(item.name)
   if w and w:valid() then gameWin.w=w; return w end
  end
 end
 return nil
end
local function gameWindow()
 if not (callable(ac.getAppWindows) and callable(ac.accessAppWindow)) then return nil end
 local ok,w=pcall(findGameWindow)
 return ok and w or nil
end
-- Fenêtre retrouvée gardée : oubliée (tests).
function M.forgetGameWindow() gameWin.w=nil; gameWin.next=-1e9 end
local function finite(v) return type(v)=='number' and v==v and v>-1e6 and v<1e6 end
-- État de la fenêtre : {open}, et sa place et sa taille avec geometry ; nil si elle est introuvable.
-- État renvoyé réutilisé (relevé à chaque image) : à lire tout de suite.
local winState={}
local function readWindow(w,geometry)
 local st=winState
 st.open=w:visible()==true; st.x=nil; st.y=nil; st.w=nil; st.h=nil
 if geometry then
  local p,s=w:position(),w:size()
  if finite(p.x) and finite(p.y) and finite(s.x) and finite(s.y) and s.x>0 and s.y>0 then st.x,st.y,st.w,st.h=p.x,p.y,s.x,s.y end
 end
 return st
end
function M.windowState(geometry)
 local w=gameWindow()
 if not w then return nil end
 local ok,st=pcall(readWindow,w,geometry)
 return ok and st or nil
end
-- Remet la fenêtre dans l'état st (place et taille gardées dans l'écran, puis ouverte ou fermée).
function M.applyWindow(st,screen)
 local w=gameWindow()
 if not w or type(st)~='table' then return false end
 local ok=pcall(function()
  if st.x and st.y and st.w and st.h then
   local bw,bh,bx,by=st.w,st.h,st.x,st.y
   if screen then
    bw=math.min(bw,math.max(480,screen.x)); bh=math.min(bh,math.max(390,screen.y))
    bx=math.max(0,math.min(bx,math.max(0,screen.x-bw))); by=math.max(0,math.min(by,math.max(0,screen.y-bh)))
   end
   w:move(vec2(bx,by)); w:resize(vec2(bw,bh))
  end
  if type(st.open)=='boolean' then w:setVisible(st.open) end
 end)
 return ok
end
-- Ferme la fenêtre de réglages en jeu (croix de son en-tête, comme SuperHUD) ; sans la fenêtre retrouvée, par
-- ac.setAppWindowVisible si CSP l'a.
function M.closeGameWindow()
 if M.applyWindow({open=false}) then return true end
 if callable(ac.setAppWindowVisible) then return pcall(ac.setAppWindowVisible,'SpotterEngineer','game',false) end
 return false
end
-- Touche enfoncée (code de touche virtuelle Windows), comme les raccourcis de SuperHUD.
function M.keyDown(code)
 if not callable(ac.isKeyDown) then return false end
 local ok,down=pcall(ac.isKeyDown,code)
 return ok and down==true
end
-- Page web dans le navigateur du système (section WHK Racing) : adresse https seulement, jamais d'erreur ; vrai si
-- elle est partie.
function M.openURL(url)
 if type(url)~='string' or url:sub(1,8)~='https://' or not os or not callable(os.openURL) then return false end
 return pcall(os.openURL,url)==true
end
-- Fichier de l'app (chemin complet) s'il existe, ou nil (logo de l'en-tête).
function M.appFile(name)
 local dir=M.appDir():gsub('\\','/')
 local ok,present=pcall(io.fileExists,dir..'/'..name)
 return ok and present==true and dir..'/'..name or nil
end
-- Installation d'AdvancedIA : dossier, pont présent (src/bridge.lua), version du manifeste. Nouveau nom d'abord
-- (apps/lua/AdvancedIA, Beta 1.49 et suivantes), puis l'ancien (apps/lua/ACAdvancedIA, installations pas encore
-- migrées). Seul le manifeste compte : un ancien dossier resté sans manifeste n'est pas une installation. Le script
-- principal porte le nom du dossier (règle de CSP). Les clés du pont gardent l'ancien préfixe « ACAdvancedIA.Bridge »
-- exprès (protocole figé, src/bridge_layout.lua) : ne pas les renommer.
-- Dossiers possibles d'AdvancedIA (nouveau nom d'abord) : une seule liste, celle de la mise à jour (src/update.lua).
-- Module de la mise à jour illisible (remplaçant posé par SpotterEngineer.lua, sans cette liste) : les deux noms connus.
local imports
do
 local ok,up=pcall(require,'src/update')
 if ok and type(up)=='table' and type(rawget(up,'imports'))=='function' then imports=up.imports end
 local list=ok and type(up)=='table' and type(up.companion)=='table' and up.companion.folders
 M.aaiFolders=type(list)=='table' and list or {'AdvancedIA','ACAdvancedIA'}
end
-- Les imports de commentaires et d'exemples ne signalent pas un pont actif.
local function usesBridge(text)
 if type(text)~='string' then return false end
 if imports then
  for _,name in ipairs(imports(text)) do if name=='src/bridge' then return true end end
  return false
 end
 return text:find("require%s*%(?%s*['\"]src/bridge['\"]")~=nil
end
function M.detect()
 local root=M.luaAppsDir()
 local installed=false; local hasBridge=false; local release=''; local folder=nil
 pcall(function()
  for _,name in ipairs(M.aaiFolders) do
   local dir=root..'/'..name
   if io.fileExists(dir..'/manifest.ini') then
    installed=true; folder=name
    -- Pont présent seulement s'il est chargé par le script principal (fichiers seuls : version sans raccordement).
    local main=io.load(dir..'/'..name..'.lua','')
    hasBridge=io.fileExists(dir..'/src/bridge.lua') and io.fileExists(dir..'/src/bridge_layout.lua')
     and usesBridge(main)
    local text=io.load(dir..'/manifest.ini','')
    release=type(text)=='string' and (text:match('\nVERSION%s*=%s*([^\r\n]+)') or text:match('^VERSION%s*=%s*([^\r\n]+)')) or ''
    return
   end
  end
 end)
 return installed,hasBridge,release,folder
end
-- Manifeste d'une app compagne facultative (apps/lua/<dossier>/manifest.ini), ou nil : SuperHUD, SetupLab.
local function manifestText(folder)
 local path=M.luaAppsDir()..'/'..folder..'/manifest.ini'
 return io.fileExists(path) and io.load(path,'') or nil
end
-- Ancien dossier de l'app (SpotterEnginer, jusqu'à Beta 2.0.0) encore installé : deux radios tourneraient.
function M.oldFolderInstalled() return M.companionManifest('SpotterEnginer')~=nil end
function M.companionManifest(folder)
 local ok,text=pcall(manifestText,folder)
 return ok and type(text)=='string' and text or nil
end
function M.superhudManifest() return M.companionManifest('SuperHUD') end
function M.setupLabManifest() return M.companionManifest('SetupLab') end
-- AILineStudio : dossier WHK_AILineStudio depuis sa 2.0 (« WHK AI LineStudio »), sinon l'ancien dossier AILineStudio.
function M.aiLineStudioManifest() return M.companionManifest('WHK_AILineStudio') or M.companionManifest('AILineStudio') end
-- Clé du circuit chargé, règle de TrackFile.key d'AdvancedIA (src/trackfile.lua, reprise par AILineStudio, contrat
-- confirmé le 30/11/2026) : « track », ou « track__layout » ; lettres, chiffres, « _ » et « - » seulement, 96
-- caractères au plus ; sinon nil. Un tracé de Content Manager avec des espaces (« AE NordTouristBTGB ») devient
-- « -sp-AE_sNordTouristBTGB » (« _ » doublé, espace en « _s ») ; un tracé qui commence par « -sp- » est préfixé de même.
local function plainId(v,allowEmpty)
 if type(v)~='string' or #v>96 then return false end
 if v=='' then return allowEmpty end
 return v:match('^[%w_%-]+$')~=nil
end
function M.trackKeyOf(track,layout)
 if not plainId(track,false) then return nil end
 if layout==nil then layout='' end
 if not plainId(layout,true) then
  if type(layout)~='string' or #layout>96 or not layout:match('^[%w_%-][%w_ %-]*[%w_%-]$') then return nil end
  layout='-sp-'..layout:gsub('_','__'):gsub(' ','_s')
 elseif layout:sub(1,4):lower()=='-sp-' then
  layout='-sp-'..layout:gsub('_','__')
 end
 local key=layout=='' and track or track..'__'..layout
 return #key<=96 and key or nil
end
function M.trackKey()
 if not callable(ac.getTrackID) then return nil end
 local okT,track=pcall(ac.getTrackID)
 local layout=''
 if callable(ac.getTrackLayout) then local okL,l=pcall(ac.getTrackLayout); if okL and type(l)=='string' then layout=l end end
 if not okT then return nil end
 return M.trackKeyOf(track,layout)
end
-- Dossier Documents/Assetto Corsa (ac.FolderID.ACDocuments, comme AILineStudio ; sinon le parent de cfg/extension/state).
local function acDocuments()
 if not callable(ac.getFolder) or type(ac.FolderID)~='table' then return nil end
 if ac.FolderID.ACDocuments~=nil then
  local ok,p=pcall(ac.getFolder,ac.FolderID.ACDocuments)
  if ok and type(p)=='string' and p~='' then return (p:gsub('\\','/')) end
 end
 if ac.FolderID.ExtCfgState~=nil then
  local ok,p=pcall(ac.getFolder,ac.FolderID.ExtCfgState)
  if ok and type(p)=='string' then local base=p:gsub('\\','/'):match('^(.*)/cfg/extension/state/?$'); if base then return base end end
 end
 return nil
end
-- Liste complète des marqueurs d'AILineStudio pour un circuit (Documents/Assetto Corsa/AILineStudio/markers/<clé>.ini),
-- 64 Ko au plus ; texte ou nil.
function M.markersFile(key)
 if type(key)~='string' or not key:match('^[%w_%-]+$') then return nil end
 local docs=acDocuments()
 if not docs then return nil end
 local path=docs..'/AILineStudio/markers/'..key..'.ini'
 if not io.fileExists(path) then return nil end
 local ok,text=pcall(io.load,path,'')
 if not ok or type(text)~='string' or #text>65536 then return nil end
 return text
end
-- Canal de la suite VC (ac.onSharedEvent / ac.broadcastSharedEvent, contrat d'AILineStudio §2) : écoute (une fois),
-- envoi. Inertes sans ces fonctions de CSP. Écoute posée une fois par canal ; le dernier fn donné reçoit les messages.
local suiteHandlers={}
function M.suiteListen(channel,fn)
 local first=suiteHandlers[channel]==nil
 suiteHandlers[channel]=fn
 if not first or not callable(ac.onSharedEvent) then return not first end
 local ok=pcall(ac.onSharedEvent,channel,function(data) local h=suiteHandlers[channel]; if h then pcall(h,data) end end)
 if not ok then suiteHandlers[channel]=nil end
 return ok
end
function M.suiteSend(channel,text)
 if not callable(ac.broadcastSharedEvent) then return false end
 return (pcall(ac.broadcastSharedEvent,channel,text))
end
-- Structures du pont : constructeur identique à Applier.bridgeOpen d'AdvancedIA (même format, mêmes clés).
local function item(f)
 local S=ac.StructItem; local kind=f[2]
 if kind=='bool' then return S.boolean() elseif kind=='int' then return S.int32() elseif kind=='uint' then return S.uint32()
 elseif kind=='float' then return S.float() elseif kind=='double' then return S.double() elseif kind=='string' then return S.string(f[3]) end
 error('pont: type inconnu '..tostring(kind),0)
end
local function struct(key,list)
 local t={}
 if key then t.key=ac.StructItem.key(key) end
 for k=1,#list do t[list[k][1]]=item(list[k]) end
 return t
end
function M.bridgeOpen()
 if not callable(ac.connect) or type(ac.StructItem)~='table' then return nil,nil,'ac.connect absent' end
 local ok,a,b=pcall(function()
  local hello=ac.connect(struct(Layout.helloKey,Layout.hello))
  local data=struct(Layout.dataKey,Layout.fields)
  data.cars=ac.StructItem.array(ac.StructItem.struct(struct(nil,Layout.car)),Layout.maxCars)
  return hello,ac.connect(data)
 end)
 if ok then return a,b,nil end
 return nil,nil,tostring(a)
end
-- Stratégie des IA (src/plan_layout.lua) : structure facultative, ouverte à part (un échec ne touche pas le pont).
function M.planOpen()
 if not callable(ac.connect) or type(ac.StructItem)~='table' then return nil end
 local ok,a=pcall(function()
  local P=require('src/plan_layout')
  local data=struct(P.key,P.fields)
  data.cars=ac.StructItem.array(ac.StructItem.struct(struct(nil,P.car)),P.maxCars)
  return ac.connect(data)
 end)
 return ok and a or nil
end
-- Clips présents : ensemble des chemins relatifs « FR/01_vert.wav », « FR/num/07.wav », « FR/pos/07.wav » (langues et
-- sous-dossiers du catalogue), et nombre de clips du catalogue trouvés. langs : langues lues (toutes sans elle).
function M.voiceFiles(root,langs)
 local set,count={},0
 for _,lang in ipairs(langs or Catalog.languages) do
  for _,sub in ipairs(Catalog.subfolders) do
   pcall(io.scanDir,root..'/'..lang..'/'..sub,'*',function(name,attr)
    if name and not (attr and attr.isDirectory) and (name:lower():match('%.wav$') or name:lower():match('%.mp3$') or name:lower():match('%.ogg$')) then
     set[lang..'/'..sub..name]=true
    end
   end)
  end
 end
 -- Présents : seuls les clips du catalogue comptent (un fichier en trop ne masque pas un clip manquant).
 Catalog.eachFile(function(rel) if set[rel] then count=count+1 end end)
 return set,count
end
-- Lecture d'un clip : événement audio créé pour un passage (il devient invalide après), à niveau constant quelle que
-- soit la caméra, sur le canal principal du jeu. CSP réutilise le fichier déjà chargé pour un même chemin.
-- Radio instantanée (1.3.1) :
-- - préparer (prepare) charge l'événement sans le démarrer : le clip suivant d'une phrase est préparé pendant le clip en
--   cours et ne coûte plus qu'un start() à la jointure ;
-- - préchargement (warm, warmStep) : les clips de sécurité de la langue (côte à côte, drapeaux, dangers…) sont chargés à
--   l'avance, WARM_PER_FRAME par image, et gardés prêts (non démarrés) ; un clip préchargé servi est rechargé ensuite ;
-- - fin du clip vue TAIL s avant sa fin réelle (blanc de fin des clips) par sa position dans sa durée (getDuration,
--   getTimelinePosition), et dès que l'événement n'est plus valide (lu jusqu'au bout).
-- TAIL sous le plus court blanc de fin des clips (20 ms mesurés) : jamais une fin de mot coupée.
-- Les prises optionnelles ont un identifiant stable, indépendant du nom localisé.
-- Le pack reste la source de repli, y compris pour les variantes féminines partagées.
local fallback={}
function M.raceFiles(dir,lang,files)
 local bank={lang=lang,spotter={},engineer={}}
 for _,role in ipairs({'spotter','engineer'}) do
  local root=dir..'/sounds/race/'..lang..'/'..role
  local map=bank[role]
  pcall(io.scanDir,root,'*',function(name,attr)
   if type(name)~='string' or attr and attr.isDirectory then return end
   local id,rank=name:match('^([%w_]+)%-(%d)%.mp3$')
   id=id or name:match('^([%w_]+)%.mp3$')
   local clip=id and Catalog.clips[id]
   if not clip or not clip[lang] then return end
   local base=clip.of or id
   local spotter=Catalog.isSpotterOnly[base]
   if not Catalog.isShared[base] and (role=='spotter')~=(spotter==true) then return end
   local rel=lang..'/'..clip[lang]
   if not files[rel] then return end
   local female=lang..'/'..Catalog.femaleDir..clip[lang]
   if role=='spotter' and files[female] then rel=female end
   local variants=map[id]
   if not variants then variants={}; map[id]=variants end
   local path=root..'/'..name
   variants[tonumber(rank) or 1]=path
   fallback[path]=dir..'/vox/'..rel
  end)
 end
 return bank
end
-- Au moins une prise expressive installée (sounds/race/<langue>/<rôle>/*.mp3) : sinon le réglage n'est pas montré.
function M.hasRaceVoices(dir)
 local root,found=dir..'/sounds/race',false
 pcall(io.scanDir,root,'*',function(lang)
  if found or type(lang)~='string' then return end
  for _,role in ipairs({'spotter','engineer'}) do
   pcall(io.scanDir,root..'/'..lang..'/'..role,'*',function(name)
    if type(name)=='string' and name:match('%.mp3$') then found=true end
   end)
  end
 end)
 return found
end
M.TAIL=0.012
local WARM_PER_FRAME=2
local warmed,warmQueue,warmQueued,warmHead,warmTail={},{},{},1,0
local function newEvent(path)
 if not ac.AudioEvent or not callable(ac.AudioEvent.fromFile) then return nil end
 local ok,ev=pcall(ac.AudioEvent.fromFile,{filename=path,use3D=false,loop=false},false)
 if not ok or not ev then return nil end
 return ev
end
local function configure(ev,volume)
 ev.cameraInteriorMultiplier=1; ev.cameraExteriorMultiplier=1; ev.cameraTrackMultiplier=1; ev.volume=volume or 1
 if ev.setVolumeChannel and ac.AudioChannel then ev:setVolumeChannel(ac.AudioChannel.Main) end
end
-- Clips à précharger (chemins absolus) ; déjà prêts ou en file : rien de plus.
-- File bornée : un chemin n'y est qu'une fois (warmQueued), lue par un index (jamais table.remove en tête).
local function enqueue(p)
 if warmed[p] or warmQueued[p] then return end
 -- Les cases déjà lues sont vides, donc #warmQueue n'est pas une borne fiable.
 warmQueued[p]=true; warmTail=warmTail+1; warmQueue[warmTail]=p
end
function M.warm(paths) for _,p in ipairs(paths) do enqueue(p) end end
-- Garder toutes les prises d'une alerte courte. La voix du pack reste à
-- précharger pour les appels partagés, notamment les ordres suivis du pneu.
function M.warmRadio(dir,lang,files,bank,chirp)
 local hot={}
 local function add(takes)
  if not takes or not takes[1] then return false end
  for _,path in ipairs(takes) do hot[#hot+1]=path end
  return true
 end
 for _,id in ipairs(Catalog.hot) do
  local c=Catalog.clips[id]
  local rel=lang..'/'..c[lang]
  local spotter=bank and add(bank.spotter[id])
  local engineer=bank and add(bank.engineer[id])
  local shared=Catalog.isShared[c.of or id]
  if files[rel] and (shared or not spotter and not engineer) then hot[#hot+1]=dir..'/vox/'..rel end
  if shared then
   local female=lang..'/'..Catalog.femaleDir..c[lang]
   if files[female] then hot[#hot+1]=dir..'/vox/'..female end
  end
 end
 if chirp then hot[#hot+1]=chirp end
 M.warm(hot)
end
function M.warmStep()
 for _=1,WARM_PER_FRAME do
  if warmHead>warmTail then return end
  local p=warmQueue[warmHead]
  warmQueue[warmHead]=nil; warmHead=warmHead+1; warmQueued[p]=nil
  if warmHead>warmTail then warmHead=1; warmTail=0 end
  if not warmed[p] then
   warmed[p]=newEvent(p) or false
   if not warmed[p] and fallback[p] then enqueue(fallback[p]) end
  end
 end
end
-- Clips préchargés libérés (avant la copie des fichiers d'une mise à jour : aucun clip tenu par FMOD), file de
-- préchargement vidée ; les clips sont rechargés à la demande ensuite.
function M.release()
 for path,ev in pairs(warmed) do
  if ev then pcall(function() ev:dispose() end) end
  warmed[path]=nil
 end
 for k=warmHead,warmTail do warmQueue[k]=nil end
 for path in pairs(warmQueued) do warmQueued[path]=nil end
 warmHead=1; warmTail=0
end
local function prepareOne(path,volume)
 local ev=warmed[path]
 if ev then warmed[path]=nil; enqueue(path) else ev=newEvent(path) end
 if not ev then return nil end
 if not pcall(configure,ev,volume) then pcall(function() ev:dispose() end); return nil end
 return ev
end
function M.prepare(path,volume)
 local ev=prepareOne(path,volume)
 local backup=fallback[path]
 if not ev and backup then ev=prepareOne(backup,volume); backup=nil end
 if not ev then return nil end
 return {ev=ev,path=path,at=M.clock(),backup=backup,volume=volume}
end
local function launch(ev) return ev:start() end
local function tryOriginal(h)
 if not h.backup then return false end
 local path=h.backup
 h.backup=nil
 M.stop(h)
 h.ev=prepareOne(path,h.volume)
 if not h.ev then return false end
 local ok,started=pcall(launch,h.ev)
 if not ok or started==false then M.stop(h); return false end
 h.at=M.clock()
 return true
end
function M.start(h)
 local ok,started=pcall(launch,h.ev)
 if not ok or started==false then return tryOriginal(h) end
 h.at=M.clock()
 return true
end
function M.play(path,volume)
 local h=M.prepare(path,volume)
 if not h then return nil end
 if not M.start(h) then M.stop(h); return nil end
 return h
end
local function state(ev)
 local p=ev:isPlaying()
 local d=ev.getDuration and ev:getDuration() or -1
 local t=ev.getTimelinePosition and ev:getTimelinePosition() or -1
 local valid=not ev.isValid or ev:isValid()
 return p,d,t,valid
end
function M.playing(h)
 if not h or not h.ev then return false end
 local ok,p,d,t,valid=pcall(state,h.ev)
 if ok and p then
  h.seen=true
  if type(d)=='number' and type(t)=='number' and d>M.TAIL*2 and t>=0 and t>=d-M.TAIL then return false end
  return true
 end
 -- Juste après start(), FMOD peut ne pas encore dire « en lecture » : 0,3 s de grâce, seulement tant que la lecture
 -- n'a pas été vue et que l'événement reste valide (un clip lu jusqu'au bout ne l'est plus).
 if h.seen then return false end
 if ok and valid~=false and M.clock()-h.at<0.3 then return true end
 return tryOriginal(h)
end
function M.stop(h) if h and h.ev then pcall(function() h.ev:stop() end); pcall(function() h.ev:dispose() end); h.ev=nil end end
-- Son de la voiture du joueur baissé pendant la radio : multiplicateur propre à la voiture (ac.setAudioVolume avec un
-- indice de voiture, jamais sauvegardé par CSP : tout revient à la normale au lancement suivant). Les niveaux d'origine
-- sont relus au début de l'atténuation et rendus à la fin (une autre app peut les avoir réglés).
local DUCK={'engine','transmission','tyres','wind','surfaces','dirt'}
local ducked={car=-1,orig={}}
function M.duckCar(index,level)
 if not callable(ac.setAudioVolume) then return false end
 if ducked.car>=0 and (ducked.car~=index or level>=0.999) then
  for _,ch in ipairs(DUCK) do pcall(ac.setAudioVolume,ch,ducked.orig[ch] or 1,ducked.car) end
  ducked.car=-1
 end
 if level>=0.999 then return true end
 if not index or index<0 then return false end
 if ducked.car<0 then
  ducked.car=index
  for _,ch in ipairs(DUCK) do
   local ok,v=pcall(ac.getAudioVolume,ch,index,1)
   ducked.orig[ch]=ok and type(v)=='number' and v>=0 and v or 1
  end
 end
 for _,ch in ipairs(DUCK) do pcall(ac.setAudioVolume,ch,(ducked.orig[ch] or 1)*level,index) end
 return true
end
-- Journal de session sur disque (Documents/Assetto Corsa/logs/SpotterEngineer.log), comme celui d'AdvancedIA : un
-- fichier par lancement du jeu, trois précédents gardés (SpotterEngineer.1.log à .3.log) ; un rechargement de l'app
-- dans le même lancement (repère ac.store) poursuit le même fichier. Une ligne = ouverture, ajout, fermeture ; 2 Mo
-- au plus par lancement ; après trois échecs d'écriture, le journal se coupe sans gêner l'app.
local journal={path=nil,bytes=0,failures=0,max=2*1024*1024,keep=3,marker='SpotterEngineer.journal'}
-- Mémoire de la partie (ac.store : gardée au rechargement de l'app, vidée à la relance du jeu), lue par d'autres apps.
function M.store(key,text) if callable(ac.store) then pcall(ac.store,key,text) end end
-- Valeur de cette mémoire (chaîne ou nombre, SDK de CSP), ou nil.
function M.recall(key)
 if not callable(ac.load) then return nil end
 local ok,v=pcall(ac.load,key)
 return ok and v or nil
end
-- Heure du système (s), pour ce qui doit survivre au rechargement de l'app.
function M.wallClock() return os.time() end
-- Mémoire gardée au rechargement à chaud de l'app (ctx.keep : annonces déjà dites) : keep.load(name) rend une chaîne
-- ou nil, keep.store(name,text) l'écrit. ac.load rend une chaîne, un nombre ou nil (SDK de CSP) ; inerte hors du jeu.
-- Portée : un numéro par séance suivie (keep.resume) ; ce qui a été gardé pendant une autre séance, ou avant un
-- redémarrage de la séance, n'est plus lu (rien à effacer). Chaîne vide : nil.
local KEEP='SpotterEngineer.keep.'
local scope='0.'
local function keepLoad(key)
 local host=rawget(_G,'ac')
 if type(host)~='table' or not callable(host.load) then return nil end
 local ok,v=pcall(host.load,KEEP..key)
 if not ok then return nil end
 if type(v)=='number' then v=tostring(v) end
 return type(v)=='string' and v~='' and v or nil
end
local function keepStore(key,text)
 local host=rawget(_G,'ac')
 if type(host)~='table' or not callable(host.store) then return false end
 return (pcall(host.store,KEEP..key,text==nil and '' or tostring(text)))
end
M.keep={load=function(name) return keepLoad(scope..tostring(name)) end,
 store=function(name,text) return keepStore(scope..tostring(name),text) end}
-- Séance suivie par l'app (à chaque remise à zéro, SpotterEngineer.lua). again : première remise à zéro depuis le
-- chargement de l'app ; vrai si c'est la séance déjà suivie avant un rechargement à chaud (même portée : ce qui a été
-- gardé se relit), sinon une portée neuve.
function M.keep.resume(session,again)
 local epoch=tonumber(keepLoad('epoch')) or 0
 local same=again==true and epoch>0 and keepLoad('session')==tostring(session)
 if not same then epoch=epoch+1 end
 keepStore('epoch',epoch); keepStore('session',tostring(session)); scope=epoch..'.'
 return same
end
local pending,pendingBytes={},0
function M.journalOpen()
 journal.path=nil; journal.bytes=0; journal.failures=0; journal.full=false
 pending={}; pendingBytes=0
 local continued=false
 local ok=pcall(function()
  if not io or type(io.open)~='function' or not ac.getFolder or not ac.FolderID or not ac.FolderID.Logs then return end
  local root=ac.getFolder(ac.FolderID.Logs)
  if type(root)~='string' or root=='' then return end
  local base=root:gsub('\\','/')..'/SpotterEngineer'
  local mark=callable(ac.load) and ac.load(journal.marker) or nil
  continued=mark=='1' and type(io.fileExists)=='function' and io.fileExists(base..'.log')==true
  if not continued and type(io.fileExists)=='function' and type(io.move)=='function' then
   for n=journal.keep-1,1,-1 do local from=base..'.'..n..'.log'; if io.fileExists(from) then io.move(from,base..'.'..(n+1)..'.log',true) end end
   if io.fileExists(base..'.log') then io.move(base..'.log',base..'.1.log',true) end
  end
  local f=io.open(base..'.log',continued and 'a' or 'w'); if not f then return end
  if continued and f.seek then journal.bytes=tonumber(f:seek('end')) or 0 end
  f:close(); journal.path=base..'.log'
  if callable(ac.store) then ac.store(journal.marker,'1') end
 end)
 return ok and journal.path~=nil,continued
end
-- Journal tamponné (1.3.1) : les lignes sont gardées en mémoire et écrites une fois par seconde (journalFlush, appelé
-- par l'app), jamais sur le chemin d'une annonce de sécurité.
function M.journalWrite(text)
 if not journal.path or journal.full or type(text)~='string' or text=='' then return false end
 if journal.bytes+pendingBytes+#text>journal.max then
  pending[#pending+1]='=== journal limité à '..journal.max..' octets pour ce lancement ===\n'
  journal.full=true; M.journalFlush()
  return false
 end
 pending[#pending+1]=text; pendingBytes=pendingBytes+#text
 return true
end
-- Un descripteur CSP peut ne rien retourner lors d'une écriture réussie.
-- Les erreurs Lua classiques renvoient nil suivi d'un message, ou lèvent une exception.
local function appendJournal(text)
 local f=io.open(journal.path,'a')
 if not f then return false end
 local ok,res,err=pcall(f.write,f,text)
 local closed,closeErr=f:close()
 return ok and res~=false and not (res==nil and err~=nil) and closed~=false and not (closed==nil and closeErr~=nil)
end
function M.journalFlush()
 if #pending==0 then return true end
 if not journal.path then return false end
 local text=table.concat(pending)
 local ok,written=pcall(appendJournal,text)
 if not ok or not written then
  journal.failures=journal.failures+1
  if journal.failures<3 then return false end
  journal.path=nil
 else
  journal.bytes=journal.bytes+#text; journal.failures=0
  if journal.full then journal.path=nil end
 end
 for k=#pending,1,-1 do pending[k]=nil end
 pendingBytes=0
 return ok and written or false
end
function M.clockText()
 if not os or type(os.date)~='function' then return '----------' end
 local ok,text=pcall(os.date,'%Y-%m-%d %H:%M:%S')
 return ok and type(text)=='string' and text or '----------'
end
-- Version de l'app (manifeste), ou « ? ».
function M.ownVersion()
 local ok,text=pcall(io.load,M.appDir():gsub('\\','/')..'/manifest.ini','')
 local v=ok and type(text)=='string' and (text:match('\nVERSION%s*=%s*([^\r\n]+)') or text:match('^VERSION%s*=%s*([^\r\n]+)')) or nil
 return v or '?'
end
function M.onRelease(fn) if callable(ac.onRelease) then pcall(ac.onRelease,fn) end end
-- Réglages persistants (une chaîne JSON).
local storage=nil
-- Réglages illisibles (texte enregistré qui ne se lit plus, stockage indisponible) : M.settingsFailed, et l'app
-- n'enregistre rien avant un vrai changement du pilote (relecture du 15/11/2026 : une lecture ratée écrasait tout par
-- les valeurs par défaut une seconde plus tard). Premier lancement (texte vide) : pas un échec.
M.settingsFailed=false
-- Réglages de l'app sous son ancien nom (SpotterEnginer, jusqu'à Beta 2.0.0) : fichier d'état de CSP de l'ancien
-- dossier, repris une fois au premier lancement de SpotterEngineer (rien d'enregistré encore). Texte JSON, ou nil.
M.oldStateFiles={'/lua/app/SpotterEnginer.ini'}
local function oldStateText(path)
 if not io.fileExists(path) then return nil end
 local raw=io.load(path,'')
 if type(raw)~='string' then return nil end
 for line in raw:gmatch('[^'..string.char(13,10)..']+') do
  local v=line:match("^%-?%d+='(.*)'$")
  if v and v~='' then return v end
 end
 return nil
end
function M.oldSettings()
 local roots={}
 if ac.FolderID and callable(ac.getFolder) then
  local okS,st=pcall(ac.getFolder,ac.FolderID.ExtCfgState); if okS and type(st)=='string' then roots[#roots+1]=st end
  local okD,doc=pcall(ac.getFolder,ac.FolderID.Documents); if okD and type(doc)=='string' then roots[#roots+1]=doc..'/cfg/extension/state' end
 end
 for _,root in ipairs(roots) do
  for _,f in ipairs(M.oldStateFiles) do
   local ok,text=pcall(oldStateText,root..f)
   if ok and text then
    local okp,data=pcall(JSON.parse,text)
    if okp and type(data)=='table' and data.schema then return data end
   end
  end
 end
 return nil
end
M.importedOld=false
function M.loadSettings()
 M.settingsFailed=false
 local ok,s=pcall(ac.storage,{settings=''},'spe:')
 if not ok or not s then M.settingsFailed=true; return {} end
 storage=s
 local text=s.settings
 if type(text)~='string' or text=='' then
  local old=M.oldSettings()
  if old then M.importedOld=true; return old end
  return {}
 end
 local okp,data=pcall(JSON.parse,text)
 if okp and type(data)=='table' then return data end
 M.settingsFailed=true
 return {}
end
-- Enregistrement : true, ou false et l'erreur.
function M.saveSettings(t)
 if not storage then return false,'stockage indisponible' end
 local ok,err=pcall(function() storage.settings=JSON.stringify(t) end)
 return ok,not ok and tostring(err) or nil
end
-- Simulation et voitures, dans F (réutilisée).
local names={}
local dims={}
local wetTypes={[0]=true,true,true,true,true,true,true,true,true,true,true,true,true,true,true}
function M.newFrame()
 local F={cars={},me={tyres={{},{},{},{}},brakes={0,0,0,0},damage={0,0,0,0,0},susp={0,0,0,0},hit=-1},count=0,player=-1,valid=false,clock=0,lap0=0,
  -- Voiture suivie par la caméra (Beta 2.0.0, overlays seulement : src/focus.lua) : indice (-1 : aucune autre) et données.
  focus=-1,view={ok=false,index=-1,fuel=0,maxFuel=100,compound=0,tyres={{core=0},{core=0},{core=0},{core=0}},brakes={0,0,0,0},damage={0,0,0,0,0}}}
 for i=0,Layout.maxCars-1 do F.cars[i]={index=i,valid=false,name='',x=0,z=0,lookX=0,lookZ=1,kmh=0,spline=0,laps=0} end
 return F
end
function M.forgetNames() names={}; dims={} end
-- Roues et dégâts de la voiture du joueur : fonctions de module appelées par pcall (aucune fermeture par image).
local function readDamage(me,car) for k=0,4 do me.damage[k+1]=num(car.damage[k]) end end
-- Suspensions (0 à 1, 1.3.0 : bilan des dégâts après un contact, src/emergency.lua).
local function readSuspension(me,car) for k=0,3 do me.susp[k+1]=num(car.suspensionDamage[k]) end end
local function readWheels(me,car)
 for k=0,3 do
  local w=car.wheels[k]; local t=me.tyres[k+1]
  t.core=num(w.tyreCoreTemperature); t.inner=num(w.tyreInsideTemperature); t.mid=num(w.tyreMiddleTemperature)
  t.outer=num(w.tyreOutsideTemperature); t.opt=num(w.tyreOptimumTemperature,80)
  t.wear=num(w.tyreWear); t.vkm=num(w.tyreVirtualKM); t.grain=num(w.tyreGrain); t.blister=num(w.tyreBlister)
  t.flat=num(w.tyreFlatSpot); t.blown=w.isBlown==true; t.dirty=num(w.tyreDirty)
  local disc=num(w.discTemperature); me.brakes[k+1]=disc>0 and disc or num(w.brakeTemperature)
 end
end
local function wheels(me,car)
 me.wheelsValid=car~=nil and pcall(readWheels,me,car) or false
 if me.wheelsValid then return end
 -- Une exception à la quatrième roue annule aussi les trois premières.
 for k=1,4 do
  local t=me.tyres[k]
  t.core=0; t.inner=0; t.mid=0; t.outer=0; t.opt=80
  t.wear=0; t.vkm=0; t.grain=0; t.blister=0; t.flat=0; t.blown=false; t.dirty=0
  me.brakes[k]=0
 end
end
-- Lectures protégées sans fermeture créée à chaque image (relecture du 15/11/2026).
local function yawOf(car) return car.localAngularVelocity.y end
local function forwardOf(car) return car.localVelocity.z end
function M.read(F,dt)
 local okSim,sim=pcall(ac.getSim)
 if not okSim or not sim then F.valid=false; return false end
 F.valid=true
 F.paused=sim.isPaused==true; F.replay=sim.isReplayActive==true; F.online=sim.isOnlineRace==true
 if not F.paused and not F.replay and dt>0 and dt<1 then F.clock=F.clock+dt end
 F.dt=dt
 F.session=num(sim.currentSessionIndex,-1); F.sessionType=num(sim.raceSessionType,-1)
 F.timed=sim.isTimedRace==true; F.timeLeft=num(sim.sessionTimeLeft)/1000
 F.fuelRate=num(sim.fuelConsumptionRate,1)
 F.trackLength=num(sim.trackLengthM,5000); F.pitSpeed=num(sim.pitsSpeedLimit,80)
 F.ambient=num(sim.ambientTemperature,20); F.road=num(sim.roadTemperature,25); F.grip=num(sim.roadGrip,1)
 F.rain=num(sim.rainIntensity); F.wetness=num(sim.rainWetness)
 F.windKmh=num(sim.windSpeedKmh)
 -- Vent dans le repère du jeu (x, z) : composante dans l'axe de la voiture = vent arrière (> 0) ou de face (< 0).
 local wv=sim.windVelocityKmh
 if wv then F.windX=num(wv.x); F.windZ=num(wv.y) else F.windX=0; F.windZ=0 end
 F.started=sim.isSessionStarted~=false; F.finishedSession=sim.isSessionFinished==true
 -- Temps de séance (s ; repart de zéro au redémarrage de la séance) et pilotage à la souris (bouton d'édition en jeu).
 F.sessionTime=num(sim.currentSessionTime)/1000; F.mouseSteer=sim.isMouseSteeringActive==true
 -- Circuit ouvert (de A à B, sim.isTrackOpen) : vrai, sinon nil (boucle fermée, ou CSP sans ce champ).
 F.open=sim.isTrackOpen==true or nil
 local wc=sim.weatherConditions
 if wc then F.weatherNow=num(wc.currentType,-1); F.weatherNext=num(wc.upcomingType,-1); F.transition=num(wc.transition) else F.weatherNow=-1; F.weatherNext=-1; F.transition=0 end
 F.rainComing=F.weatherNext>=0 and wetTypes[F.weatherNext]==true and not (F.weatherNow>=0 and wetTypes[F.weatherNow]==true)
 local okS,session=pcall(ac.getSession,F.session)
 if okS and session then F.laps=num(session.laps); F.additional=session.hasAdditionalLap==true; F.timed=F.timed or session.isTimedRace==true; F.isRace=num(session.type)==3
 else F.laps=0; F.additional=false; F.isRace=F.sessionType==3 end
 local count=math.max(0,math.min(math.floor(num(sim.carsCount)),Layout.maxCars))
 local playerCar,firstCar
 F.count=count; F.player=-1
 for i=0,Layout.maxCars-1 do
  local c=F.cars[i]
  local ok,car=false,nil
  if i<count then ok,car=pcall(ac.getCar,i) end
  if ok and car then
   c.valid=car.isConnected~=false and car.isActive~=false
   local p=car.position; c.x=p.x; c.y=p.y; c.z=p.z
   local l=car.look; c.lookX=l.x; c.lookZ=l.z
   c.kmh=num(car.speedKmh); c.spline=num(car.splinePosition); c.laps=num(car.lapCount)
   c.position=num(car.racePosition); c.pitlane=car.isInPitlane==true; c.inPit=car.isInPit==true
   c.lastMs=num(car.previousLapTimeMs); c.bestMs=num(car.bestLapTimeMs)
   c.ai=car.isAIControlled==true; c.retired=car.isRetired==true; c.finished=car.isRaceFinished==true
   c.user=car.isUserControlled==true
   -- Collision en cours (1.3.0, accrochages devant, src/hazards.lua) : 0 mur, indice + 1 d'une voiture, -1 rien.
   c.hit=num(car.collidedWith,-1)
   -- Dimensions et nom lus une fois par voiture et par session.
   local dim=dims[i]; if not dim then local a=car.aabbSize; dim={a and num(a.z,4.6) or 4.6}; dims[i]=dim end
   c.len=dim[1]
   if not names[i] then local okn,n=pcall(ac.getDriverName,i); names[i]=okn and type(n)=='string' and n or ('#'..(i+1)) end
   c.name=names[i]
   if i==0 then firstCar=car end
   if c.user and F.player<0 then F.player=i; playerCar=car end
  else c.valid=false end
 end
 if F.player<0 and count>0 then F.player=0; playerCar=firstCar end
 -- Voiture suivie par la caméra (comme SuperHUD : sim.focusedCar entier, voiture valide) : carburant, pneus, freins,
 -- dégâts, lus seulement quand ce n'est pas le joueur. Jamais utilisée par la radio (overlays seulement).
 local fc=num(sim.focusedCar,-1)
 F.focus=(fc==math.floor(fc) and fc>=0 and fc<count and F.cars[fc].valid) and fc or -1
 local v=F.view; v.ok=false; v.index=-1; v.wheelsValid=false
 if F.focus>=0 and F.focus~=F.player then
  local okV,vc=pcall(ac.getCar,F.focus)
  if okV and vc then
   v.ok=true; v.index=F.focus
   v.fuel=num(vc.fuel); v.maxFuel=num(vc.maxFuel,100); v.compound=num(vc.compoundIndex)
   if not pcall(readDamage,v,vc) then for k=1,5 do v.damage[k]=0 end end
    wheels(v,vc)
  end
 end
 -- Voiture du joueur : pneus, freins, carburant, dégâts, aides.
 local car=playerCar
 local me=F.me
 if car then
  me.fuel=num(car.fuel); me.maxFuel=num(car.maxFuel,me.maxFuel or 100); me.fuelPerLapAC=num(car.fuelPerLap)
  me.fuelMaps=num(car.fuelMaps)
  me.hasBias=car.hasUserBrakeBias==true; me.compound=num(car.compoundIndex)
  me.kmh=num(car.speedKmh); me.brake=num(car.brake)
  me.drsPresent=car.drsPresent==true
  me.kers=car.kersPresent==true; me.p2p=num(car.p2pStatus)
  me.wheelsOut=num(car.wheelsOutside); me.lapValid=car.isLapValid~=false; me.cuts=num(car.lapCutsCount)
  me.sector=num(car.currentSector)
  local l=car.look; me.lookX=l.x; me.lookZ=l.z
  local okd=pcall(readDamage,me,car)
  if not okd then for k=1,5 do me.damage[k]=0 end end
  if not pcall(readSuspension,me,car) then for k=1,4 do me.susp[k]=0 end end
  me.hit=num(car.collidedWith,-1)
  -- Vitesse de lacet (rad/s, 1.3.1 : tête-à-queue du joueur, src/emergency.lua).
  local okY,yaw=pcall(yawOf,car); me.yaw=okY and num(yaw) or 0
  -- Vitesse le long de la voiture (m/s, négative : elle recule ; 1.3.3 : marche arrière, jamais « à contresens »).
  local okZ,vz=pcall(forwardOf,car); me.vz=okZ and num(vz) or 0
 end
 wheels(me,car)
 return true
end
-- Données de la voiture (lues une fois par voiture et composé) : courbes d'usure avant/arrière du composé monté,
-- réservoir, temps de changement des pneus et de ravitaillement (car.ini [PIT_STOP]).
local function lutFrom(index,value)
 if type(value)~='string' or value=='' then return nil end
 local inline=Strategy.parseLut(value)
 if inline then return inline end
 local name=value:match('^[ \t\r\n]*(.-)[ \t\r\n]*$') -- espaces ASCII seulement (UTF-8 intact)
 local okL,handle=pcall(ac.DataLUT11.carData,index,name)
 if okL and handle then
  local xs,ys={},{}
  for i=0,255 do
   local okx,x=pcall(function() return handle:getPointInput(i) end)
   local oky,y=pcall(function() return handle:getPointOutput(i) end)
   if not okx or not oky or type(x)~='number' or type(y)~='number' or x~=x or y~=y then break end
   if i>0 and x<=xs[#xs] then break end
   xs[#xs+1]=x; ys[#ys+1]=y
  end
  if #xs>=2 then return Strategy.lut(xs,ys) end
 end
 local id=callable(ac.getCarID) and ac.getCarID(index) or nil
 if type(id)~='string' then return nil end
 local okR,text=pcall(ac.readDataFile,'content/cars/'..id..'/data/'..name)
 if okR and type(text)=='string' then return Strategy.parseLut(text) end
 return nil
end
local function iniGet(cfg,section,key)
 if not cfg then return nil end
 local ok,v=pcall(function() return cfg:get(section,key,'') end)
 if ok and type(v)=='string' and v~='' then return v end
 return nil
end
function M.carData(index,compound)
 local out={curves={},tank=nil,tyreChange=nil,fuelRate=nil,source=''}
 local okT,tyres=pcall(ac.INIConfig.carData,index,'tyres.ini')
 if okT and tyres then
  local suffix=compound and compound>0 and ('_'..math.floor(compound)) or ''
  out.curves.F=lutFrom(index,iniGet(tyres,'FRONT'..suffix,'WEAR_CURVE'))
  out.curves.R=lutFrom(index,iniGet(tyres,'REAR'..suffix,'WEAR_CURVE'))
  out.compoundName=iniGet(tyres,'FRONT'..suffix,'SHORT_NAME') or iniGet(tyres,'FRONT'..suffix,'NAME')
 end
 -- Tous les composés (Beta 2.2.0, stratégie par composé : src/compounds.lua) : noms d'AC comme AdvancedIA
 -- (ac.getTyresName, ac.getTyresLongName, ac.areTyresLegal ; arrêt au premier nom vide), sinon ceux de tyres.ini ;
 -- courbes d'usure et adhérence de référence (moyenne de DX_REF et DY_REF des deux essieux) de chaque section.
 out.compounds={}; out.compoundCount=0
 for k=0,31 do
  local sfx=k>0 and ('_'..k) or ''
  local short
  if ac.getTyresName then local ok,v=pcall(ac.getTyresName,index,k); if ok and type(v)=='string' and v~='' then short=v end
  elseif okT and tyres then short=iniGet(tyres,'FRONT'..sfx,'SHORT_NAME') end
  if not short then break end
  local long
  if ac.getTyresLongName then local ok,v=pcall(ac.getTyresLongName,index,k,false); if ok and type(v)=='string' then long=v end end
  long=long or (okT and tyres and iniGet(tyres,'FRONT'..sfx,'NAME')) or nil
  local legal=true
  if ac.areTyresLegal then local ok,v=pcall(ac.areTyresLegal,short); if ok and v==false then legal=false end end
  local c={index=k,short=short,long=long,kind=Compounds.kind(short,long),legal=legal,curves={},mu=nil}
  if okT and tyres then
   c.curves.F=lutFrom(index,iniGet(tyres,'FRONT'..sfx,'WEAR_CURVE'))
   c.curves.R=lutFrom(index,iniGet(tyres,'REAR'..sfx,'WEAR_CURVE'))
   local sum,n=0,0
   for _,axle in ipairs({'FRONT','REAR'}) do
    for _,key in ipairs({'DX_REF','DY_REF'}) do
     local v=tonumber(iniGet(tyres,axle..sfx,key) or '')
     if v and v>0 then sum=sum+v; n=n+1 end
    end
   end
   if n>0 then c.mu=sum/n end
  end
  out.compounds[k]=c; out.compoundCount=k+1
 end
 local okC,car=pcall(ac.INIConfig.carData,index,'car.ini')
 if okC and car then
  out.tank=tonumber(iniGet(car,'FUEL','MAX_FUEL') or '')
  out.tyreChange=tonumber(iniGet(car,'PIT_STOP','TYRE_CHANGE_TIME_SEC') or '')
  out.fuelRate=tonumber(iniGet(car,'PIT_STOP','FUEL_LITER_TIME_SEC') or '')
 end
 out.source=(out.curves.F or out.curves.R) and 'wear' or 'linear'
 return out
end
-- Position latérale sur la piste (-1 à gauche, +1 à droite) d'un point du monde, ou nil.
local probe=nil
function M.trackLateral(x,y,z)
 if not callable(ac.worldCoordinateToTrack) then return nil end
 if not probe then probe=vec3(x,y,z) else probe.x=x; probe.y=y; probe.z=z end
 local ok,v=pcall(ac.worldCoordinateToTrack,probe)
 if ok and v and type(v.x)=='number' then return v.x end
 return nil
end
-- Nom du secteur (sections.ini du circuit) à une position du tour, ou ''.
function M.sectorName(progress)
 if not callable(ac.getTrackSectorName) then return '' end
 local ok,n=pcall(ac.getTrackSectorName,progress)
 return ok and type(n)=='string' and n or ''
end
return M

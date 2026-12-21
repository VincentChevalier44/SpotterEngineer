-- Liaison avec AdvancedIA (pont src/bridge_layout.lua) : état de la connexion, décisions pures. Les deux structures
-- partagées (hello, data) sont ouvertes par le port (src/port.lua) et lues ici ; dans les tests, ce sont des tables.
--
-- États (link.state) :
--   absent     AdvancedIA n'est pas installé (aucun manifeste dans apps/lua/AdvancedIA ni dans l'ancien apps/lua/ACAdvancedIA) ;
--   nobridge   installé, mais sans le pont (version d'avant le pont : src/bridge.lua absent) ;
--   waiting    installé avec le pont, aucun battement : app non lancée (désactivée dans CSP) ou pas encore démarrée ;
--   closed     AdvancedIA vient d'être déchargé ;
--   version    AdvancedIA publie une autre version du pont que celle de cette app ;
--   suspended  connecté, mais son moteur ne tourne pas (app coupée, pause, replay, en ligne, erreur…) : link.reason ;
--   connected  connecté, moteur en marche : le spotter et l'ingénieur travaillent.
-- Sans AdvancedIA connecté, SpotterEngineer ne dit rien et n'affiche que l'état de la liaison.
local Layout=require('src/bridge_layout')
local Plan=require('src/plan_layout')
local M={}
-- Battement attendu au moins toutes les M.stale secondes (temps réel) ; au-delà : arrêté.
M.stale=2.5
-- Plan.v1 est republié au moins une fois par seconde de simulation, même sans changement.
M.planStale=4
function M.new(installed,hasBridge,release)
 return {state='waiting',reason='',installed=installed==true,hasBridge=hasBridge==true,release=release or '',
  lastBeat=nil,beatAt=-1,remoteVersion=0,remoteRelease='',d=nil,cars=nil,plan=nil}
end
-- hello, data : structures partagées (ou nil si ac.connect a échoué) ; now : horloge réelle (s).
local function readRelease(h) return h.release end
-- plan : stratégie des IA (src/plan_layout.lua), facultative ; gardée seulement si AdvancedIA la publie (sa version).
local function planInfo(p) return p.planVersion,tonumber(p.serial) end
function M.step(k,hello,data,now,plan,simNow)
 local before,why=k.state,k.reason
 local state,reason='waiting',''
 if not k.installed then state='absent'
 elseif not hello then state=k.hasBridge and 'waiting' or 'nobridge'
 else
  local beat=tonumber(hello.heartbeat) or 0
  -- Premier battement vu : seulement une référence (un battement figé, AdvancedIA arrêté sans fermer le pont, n'est
  -- jamais pris pour vivant) ; il faut un changement réel, une image plus tard.
  if k.lastBeat==nil then k.lastBeat=beat
  elseif beat~=k.lastBeat then k.lastBeat=beat; k.beatAt=now end
  local alive=beat~=0 and k.beatAt>=0 and now-k.beatAt<=M.stale
  k.remoteVersion=tonumber(hello.bridgeVersion) or 0
  if hello.closed==true then state='closed'
  elseif not alive then state=k.hasBridge and 'waiting' or 'nobridge'
  elseif k.remoteVersion~=Layout.version then state='version'
  -- Données du pont non ouvertes (ac.connect a échoué) avec un hello vivant de la même version : raison « data » au
  -- journal (l'état reste « version » : textes des états figés).
  elseif not data then state='version'; reason='data'
  else
   local okRelease,rel=pcall(readRelease,hello)
   if okRelease and type(rel)=='string' then k.remoteRelease=rel end
   if data.enabled~=true then state='suspended'; reason='disabled'
   elseif data.panic==true then state='suspended'; reason='panic'
   elseif data.online==true then state='suspended'; reason='online'
   elseif data.replay==true then state='suspended'; reason='replay'
   elseif data.paused==true then state='suspended'; reason='paused'
   elseif data.ready~=true then state='suspended'; reason=data.guard or ''
   else state='connected' end
  end
 end
 k.state=state; k.reason=reason
 k.d=(state=='connected' or state=='suspended') and data or nil
 k.cars=k.d and data.cars or nil
 k.plan=nil
 if k.d and plan then
  local ok,pv,serial=pcall(planInfo,plan)
  if ok and pv==Plan.version then
   local t=simNow or now
   if serial~=k.planSerial or not k.planAt or t<k.planAt then k.planSerial=serial; k.planAt=t end
   if not serial or t-k.planAt<=M.planStale then k.plan=plan end
  end
 end
 return state~=before or reason~=why
end
function M.connected(k) return k.state=='connected' end
-- Version d'AdvancedIA publiée dans le hello (« Beta 1.63 ») au moins major.minor.
local function releaseAtLeast(rel,major,minor)
 local a,b=tostring(rel or ''):match('(%d+)%.(%d+)')
 a=tonumber(a); b=tonumber(b)
 return a~=nil and b~=nil and (a>major or a==major and b>=minor)
end
-- AdvancedIA Beta 1.63 (règle F1 : un arrêt sous VSC, FCY ou voiture de sécurité compte avant l'ouverture de la
-- fenêtre) : en fenêtre « pending », pitDue dit si l'arrêt obligatoire est encore dû (1) ou déjà compté (0). Avant la
-- 1.63, pitDue vaut toujours 0 en « pending » : l'arrêt reste dû.
function M.pendingDue(k) return k~=nil and releaseAtLeast(k.remoteRelease,1,63) end
-- Arrêt obligatoire encore dû avant l'ouverture de la fenêtre (d : données du pont, ou leur copie).
function M.owedBeforeWindow(k,d) return not M.pendingDue(k) or (tonumber(d and d.pitDue) or 0)>0 end
-- Course neutralisée ou arrêtée (VSC, FCY, SC, drapeau rouge) d'après les données du pont (d : nil sans pont).
function M.neutralised(d) return d~=nil and (d.neutral or d.red) or false end
-- Données d'une voiture (indice d'AC), ou nil.
function M.car(k,index)
 if not k.cars or not index or index<0 or index>=Layout.maxCars then return nil end
 local c=k.cars[index]
 if c and c.valid then return c end
 return nil
end
-- Stratégie publiée pour la voiture index (src/plan_layout.lua), ou nil (AdvancedIA ne la publie pas).
function M.plan(k,index)
 local p=k and k.plan
 if not p or not p.cars or not index or index<0 or index>=Plan.maxCars then return nil end
 local c=p.cars[index]
 if c and c.valid then return c end
 return nil
end
return M

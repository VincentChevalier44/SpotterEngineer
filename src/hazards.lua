-- Dangers devant (spotter, 1.3.0, demande du pilote : « appeler un danger plus tôt ») : voiture arrêtée, en tête-à-queue
-- ou à contresens devant (une voiture lente l'est par AdvancedIA : drapeau blanc, déjà dit ; une vitesse faible jugée
-- ici se tromperait dans chaque épingle), annoncée au plus tard à NEAR m (règle de la 1.2.0) et plus tôt à grande vitesse,
-- selon le temps pour l'atteindre (LEAD s à la vitesse de rapprochement, jusqu'à RANGE m), avec son côté sur la piste et
-- le côté où passer ; accrochage entre deux voitures devant. Module pur.
-- Sources : état de chaque voiture vu par AdvancedIA (pont : incident, spin, halt, wrong, still, onTrack, calculés pour
-- toutes les voitures), vitesse et collisions d'AC (collidedWith, lu par src/port.lua : c.hit), position latérale sur la
-- piste de CSP (ctx.trackLateral : -1 à gauche, +1 à droite). Jamais « débris » : AC n'en simule pas.
local U=require('src/util')
local Link=require('src/link')
local Say=require('src/say')
local Voice=require('src/voice')
local M={}
local say=Say.as('spotter')
-- LEAD : temps d'arrivée sur le danger auquel il est annoncé (s) ; NEAR : distance où il l'est de toute façon (m, celle de
-- la 1.2.0 : jamais plus tard qu'avant) ; FROM : distance minimale (m) ; RANGE : portée (m) ; AGAIN : délai avant de
-- redire la même voiture (s). SIDE : écart latéral (piste de -1 à 1) au-delà
-- duquel la voiture est d'un côté ; OFF : au-delà, hors de la piste. OTHER : délai avant d'annoncer la même voiture
-- pour un autre danger (tête-à-queue puis arrêtée).
M.LEAD=11
M.NEAR=600
M.FROM=40
M.RANGE=900
M.AGAIN=45
M.OTHER=10
M.SIDE=0.3
M.OFF=1.05
-- Un ordre bref passe avant la description lorsque la phrase complète pourrait
-- encore être en cours à l'arrivée sur l'obstacle.
M.BRIEF=6
-- Accrochage : contact entre deux voitures devant (à moins de TANGLE.range m), dont l'une a perdu TANGLE.loss km/h au
-- moins TANGLE.wait s plus tard (frottement sans conséquence : rien) ; une annonce au plus toutes les TANGLE.again s.
-- Perte jugée EN PLUS de la décélération d'avant le contact (1.3.1, comme le contact du joueur : un frottement au
-- freinage perdait 120 km/h en 1,2 s par le seul freinage) ; vitesses relevées toutes les TANGLE.sample s.
M.TANGLE={range=700,loss=25,wait=1.2,again=30,sample=0.2}
-- Même voiture : ni accrochage ni erreur dits dans les QUIET s qui suivent son danger (une seule transmission par
-- incident), ni pour la voiture de la zone jaune d'AdvancedIA tant qu'elle dure.
M.QUIET=10
local MIN_TRACK=U.MIN_TRACK
function M.new() return {said={},hits={},pending={},tangleAt=-1e9,kA={},tA={},kB={},tB={}} end
-- Nature du danger d'une voiture (clé du clip, priorité) ou nil.
function M.kind(c,lc,d)
 local grid=d and (d.red or d.standing=='grid' or d.standing=='lights' or d.standing=='form' or d.standing=='roll')
 if lc and lc.wrong then return 'wrongWay',1 end
 if lc and lc.incident and lc.spin then return 'spinAhead',1 end
 if lc and lc.incident and lc.onTrack and (lc.still or 0)>1 or not grid and c.kmh<12 then return 'stoppedAhead',1 end
 return nil
end
-- Côté de la voiture et conseil (parties), vu du joueur : hors piste, à gauche (passe à droite), à droite (passe à
-- gauche), en pleine trajectoire ; inconnu (pas de piste de CSP) : rien.
-- onTrack d'AdvancedIA n'est écrit que pendant un incident (faux hors incident, 1.3.1 : une voiture arrêtée en pleine
-- piste était dite « hors de la piste » avant qu'AdvancedIA voie l'incident) : lu seulement avec incident.
local OFF={'offTrack'}
local LEFT,RIGHT,MIDDLE,UNKNOWN={'onLeft','passRight'},{'onRight','passLeft'},{'onMiddle'},{}
function M.where(ctx,c,lc)
 if lc and lc.incident and lc.onTrack==false then return OFF,true end
 local lat=ctx.trackLateral and ctx.trackLateral(c.x,c.y or 0,c.z)
 if not U.finite(lat) then return UNKNOWN,false end
 if math.abs(lat)>M.OFF then return OFF,true end
 if lat<-M.SIDE then return LEFT,false end
 if lat>M.SIDE then return RIGHT,false end
 return MIDDLE,false
end
-- Décélération d'une voiture avant un contact (km/h par s), sur son relevé d'avant.
local function rate(h,j,kmh,now)
 local t0=h.tB[j]
 return t0 and now>t0 and math.max(0,((h.kB[j] or kmh)-kmh)/(now-t0)) or 0
end
-- Voiture déjà annoncée comme danger il y a moins de QUIET s, ou voiture de la zone jaune en cours.
local function quiet(h,i,now,d)
 local s=h.said[i]
 return h.target and h.target.i==i or s and now-s.at<M.QUIET and now>=s.at or d and d.zone and d.zoneCar==i
end
-- Accrochages : collisions entre deux voitures (c.hit : indice + 1 de l'autre voiture), jugées TANGLE.wait s plus tard.
local function tangles(h,ctx,me,length)
 local F=ctx.F; local now=ctx.now; local G=M.TANGLE
 for i=0,F.count-1 do
  local c=F.cars[i]
  local other=c.valid and (c.hit or -1)>0 and c.hit-1 or -1
  local tA=h.tA[i]
  if c.valid and (not tA or now-tA>=G.sample or now<tA) then h.tB[i]=tA; h.kB[i]=h.kA[i]; h.tA[i]=now; h.kA[i]=c.kmh end
  if other>=0 and other~=F.player and i~=F.player and h.hits[i]~=other then
   local ahead=U.ahead(me,c,length,F.open)
   if ahead>30 and ahead<G.range then
    local o=F.cars[other]
    h.pending[#h.pending+1]={a=i,b=other,ka=c.kmh,kb=o and o.kmh or 0,ra=rate(h,i,c.kmh,now),rb=o and rate(h,other,o.kmh,now) or 0,at=now}
   end
  end
  h.hits[i]=other
 end
 for k=#h.pending,1,-1 do
  local p=h.pending[k]
  if now<p.at or now-p.at>G.wait*3 then table.remove(h.pending,k)
  elseif now-p.at>=G.wait then
   table.remove(h.pending,k)
   local a,b=F.cars[p.a],F.cars[p.b]
   local dt=now-p.at
   local lost=math.max(p.ka-(a and a.kmh or p.ka)-p.ra*dt,p.kb-(b and b.kmh or p.kb)-p.rb*dt)
   local d=ctx.link.d
   if quiet(h,p.a,now,d) or quiet(h,p.b,now,d) then lost=0 end
   local ahead=a and a.valid and not a.pitlane and U.ahead(me,a,length,F.open) or -1
   if lost>=G.loss and ahead>20 and ahead<G.range and now-h.tangleAt>G.again
    and say(ctx,'tangle',2,{'tangleAhead'},{ttl=4,tone='urgent'}) then
    h.tangleAt=now; h.tangleCar=p.a
    if ctx.journal then ctx.journal(string.format('accrochage devant : %s et %s (perte %.0f km/h, à %.0f m)',a.name or '?',b and b.name or '?',lost,ahead)) end
   end
  end
 end
end
local HAZARD={hazard=true}
local TANGLE={tangle=true}
function M.stop(h,ctx)
 if h.target then Voice.cancel(ctx.voice,HAZARD); h.target=nil end
 if h.tangleCar then Voice.cancel(ctx.voice,TANGLE); h.tangleCar=nil end
 if #h.pending>0 then U.wipe(h.pending) end
end
local function confirm(h,target,now)
 if target.call.delivered and not target.counted then
  target.counted=true
  h.said[target.i]={kind=target.kind,at=now}
 end
end
-- Chaque image (spotter actif, réglage Dangers devant). Anticipation coupée : danger annoncé au dernier moment
-- (règle de la 1.2.0 : de FROM à NEAR m), et sans les accrochages.
function M.step(h,ctx,prox)
 local F=ctx.F; local me=F.cars[F.player]; local d=ctx.link.d
 local early=ctx.cfg.anticipation
 local lead=early and M.LEAD or 0; local near=M.NEAR
 if not me or not me.valid or me.pitlane or me.finished or me.kmh<40 or not F.started then M.stop(h,ctx); return end
 local length=math.max(MIN_TRACK,F.trackLength or 0)
 local target=h.target
 if target then
  confirm(h,target,ctx.now)
  if target.call.dropped or Voice.find(ctx.voice,'hazard')~=target.call then h.target=nil; target=nil end
 end
 if h.tangleCar then
  local c=F.cars[h.tangleCar]
  local dist=c and c.valid and not c.pitlane and U.ahead(me,c,length,F.open) or -1
  if not early or dist<=0 or dist>M.TANGLE.range then Voice.cancel(ctx.voice,TANGLE); h.tangleCar=nil
  elseif not Voice.find(ctx.voice,'tangle') then h.tangleCar=nil end
 end
 -- Une seule cible à la fois, choisie avant de parler. La clé partagée ne doit
 -- jamais laisser le dernier indice écraser un danger plus proche sur la piste.
 local index,kind,prio,eta,ahead,where
 local other=math.huge
 for i=0,F.count-1 do
  local c=F.cars[i]
  if i~=F.player and c and c.valid and not c.pitlane then
   -- Piste point à point (F.open) : jamais repliée (une voiture au départ n'est pas « devant » celle qui arrive).
   local dist=U.ahead(me,c,length,F.open)
   local active=target and target.i==i
   if dist>(active and 0 or M.FROM) and dist<M.RANGE then
    local lc=Link.car(ctx.link,i)
    -- Voiture de sécurité d'AdvancedIA : jamais un danger (elle roule lentement devant la file par nature).
    local k,p
    if not (lc and lc.safety) then k,p=M.kind(c,lc,d) end
    if k then
     local closing=(k=='wrongWay' and me.kmh+c.kmh or me.kmh-c.kmh)/3.6
     local delay=dist/math.max(3,closing)
     local last=h.said[i]
     local recent=last and ctx.now>=last.at and ctx.now-last.at<(last.kind==k and M.AGAIN or M.OTHER)
     if (delay<=lead or dist<=near) and (active or not recent) then
      local w,off=M.where(ctx,c,lc)
      if off then p=2 end
      if not index or p<prio or p==prio and (delay<eta or delay==eta and dist<ahead) then
       if prio==1 then other=math.min(other,ahead) end
       index,kind,prio,eta,ahead,where=i,k,p,delay,dist,w
      elseif p==1 then other=math.min(other,dist) end
     elseif recent and not (lc and lc.incident and lc.onTrack==false) then
      other=math.min(other,dist)
     end
    end
   end
  end
 end
 -- Pas d'ordre vers une portière occupée, un second obstacle ou une voiture
 -- à contresens dont la trajectoire reste imprévisible.
 local order=where and where[2]
 if order and (other<=ahead+30 or kind=='wrongWay' or prox and
    (where==LEFT and (prox.rawRight or prox.right) or where==RIGHT and (prox.rawLeft or prox.left))) then order=nil end
 local brief=order and eta<=M.BRIEF
 if target and (target.i~=index or target.kind~=kind or target.where~=where or target.order and not order
   or not target.brief and brief and not target.call.voiced) then
  Voice.cancel(ctx.voice,HAZARD)
  confirm(h,target,ctx.now)
  h.target=nil
 end
 if index and not h.target then
  local parts={kind}
  if brief then parts={order,kind,where[1]}
  elseif where[1] then parts[2]=where[1]; parts[3]=order end
  if say(ctx,'hazard',prio,parts,{ttl=math.min(3,eta),tone='urgent',once=brief or false}) then
   h.target={i=index,kind=kind,where=where,order=order,brief=brief,call=Voice.find(ctx.voice,'hazard')}
   if ctx.journal then
    local c=F.cars[index]
    ctx.journal(string.format('danger devant : %s %s, à %.0f m (%.1f s), %.0f km/h',c.name or '?',kind,ahead,eta,c.kmh))
   end
  end
 end
 if early then tangles(h,ctx,me,length) end
end
return M

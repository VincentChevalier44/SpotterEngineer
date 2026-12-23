-- Urgences du joueur (1.3.0, demande du pilote : « gestion des situations d'urgence plus réaliste ») : contact avec une
-- voiture ou un mur, bilan des dégâts quelques secondes après, crevaison, tête-à-queue ou arrêt sur la piste avec la
-- reprise guidée (« voiture qui arrive, attends », puis « c'est libre, vas-y »), retour sur la piste après une sortie,
-- contresens. Le spotter dit ce qui se passe autour, l'ingénieur ce qui touche la voiture. Module pur.
-- Sources : collidedWith d'AC (0 : mur, indice + 1 : voiture, -1 : rien ; src/port.lua : F.me.hit), dégâts de la
-- carrosserie (km/h d'impact par zone) et des suspensions (0 à 1), pneus crevés ; état du joueur vu par AdvancedIA
-- (pont : spin, wrong, onTrack, calculés pour le joueur aussi).
local U=require('src/util')
local Say=require('src/say')
local Link=require('src/link')
local Voice=require('src/voice')
local M={}
-- CONTACT : délai de la mesure de l'impact (s), perte de vitesse d'un contact annoncé (km/h), d'un gros choc contre un
-- mur, hausse des dégâts qui suffit à l'annoncer, délai du bilan (s) ; bilan : seuils de dégâts (km/h cumulés) et de
-- suspension ; again : délai entre deux « contact » (mêlée du départ : une annonce, pas une toutes les 4 s) ; noneAgain :
-- délai entre deux « pas de dégâts » après un contact avec une voiture (toujours dit après un gros choc). TRAFFIC : voitures qui arrivent derrière (s avant d'être sur le joueur), libre après clear s sans voiture,
-- portée (m). STOP : arrêt sur la piste (km/h, tenu hold s), épisode fini au-dessus de done km/h pendant doneFor s.
M.CONTACT={measure=0.4,loss=6,wall=30,rise=3,report=3.5,light=6,medium=25,heavy=60,suspension=0.1,keep=6,again=15,noneAgain=60,
 sample=0.2,braking=0.3}
-- Perte de vitesse d'un contact (1.3.1, en jeu le 10/11/2026 : cinq « gros choc » en 90 s sans aucun choc) : AC signale un
-- contact avec la piste (collidedWith 0) sur un vibreur ou quand la voiture frotte le sol, souvent au freinage ; la
-- vitesse perdue pendant la mesure était celle du freinage (43 à 47 km/h en 0,4 s). Seule compte la perte EN PLUS du
-- rythme de décélération d'avant le contact (relevé toutes les CONTACT.sample s) ; contre un mur, une perte de vitesse
-- sans dégâts ne compte que pédale de frein sous CONTACT.braking pendant la mesure (un choc réel fait des dégâts, ou
-- arrête la voiture sans qu'elle freine).
-- rejoinFaster : au retour en piste, seule compte une voiture plus rapide que le joueur d'au moins autant (km/h ; revue
-- 1.3.2 : le suiveur du peloton, à la même vitesse, déclenchait l'alerte à chaque écart de trajectoire).
M.TRAFFIC={eta=4,rejoinEta=3,rejoinFaster=30,clear=1,range=400,minKmh=40,every=0.25}
-- waits : « attends » au plus autant de fois par épisode (annonce du début comprise), et plus aucun après guide s (revue
-- 1.3.2 : joueur en panne au bord de la piste, « attends » puis « vas-y » à chaque voiture, sans fin).
M.STOP={kmh=8,hold=2,done=50,doneFor=2,moved=50,waits=2,guide=30}
-- Sortie de piste : roues hors des limites (AC) ou hors piste vu par AdvancedIA pendant un incident (son onTrack n'est
-- écrit que pendant un incident : faux sinon ; 1.3.1, « attention en reprenant la piste » à chaque sortie des stands),
-- tenue OFF_HOLD s.
M.OFF_HOLD=0.3
-- Tête-à-queue du joueur (1.3.1) : spin d'AdvancedIA (publié faux en 1.58, ses compteurs sont des durées), ou vitesse de
-- lacet au-delà de SPIN.yaw rad/s tenue SPIN.hold s (une épingle serrée reste sous 1 rad/s, un tête-à-queue dépasse 2),
-- et que la trajectoire ne peut pas expliquer (revue 1.3.2 : kart ou voiture de drift, 2,1 rad/s dans une épingle) :
-- vitesse × lacet (accélération latérale qu'il faudrait pour tourner ainsi) au-delà de SPIN.lat m/s² (3,5 g : la voiture
-- pivote, elle ne tourne pas). Un tête-à-queue lent, sous ce seuil, est vu par l'arrêt sur la piste.
M.SPIN={yaw=2.0,hold=0.3,lat=35}
-- Marche arrière du joueur : vitesse le long de la voiture (m/s) sous laquelle il recule (F.me.vz ; inconnue : 0).
M.REVERSE=-1
local MIN_TRACK=U.MIN_TRACK
function M.new()
 return {contactAt=-1e9,noneAt=-1e9,aT=nil,aK=0,bT=nil,bK=0,prevAt=nil,hit=-1,kmhPrev=0,dmgBase=nil,suspBase=nil,contact=nil,reportUntil=-1e9,blown={},spinWas=false,wrongWas=false,
  stranded=false,stopFor=0,doneFor=0,waiting=false,waits=0,guideFor=0,freeFor=0,checkAt=-1e9,traffic=false,off=false,onFor=0,
  rejoinSaid=false,offFor=0,moved=false,yawFor=0,told=false}
end
function M.reset(em) U.refill(em,M.new()) end
-- Impossible de mesurer une perte de vitesse ou de confirmer une voie libre
-- au travers d'une coupure. Conserver les crevaisons, les délais de répétition
-- et la référence des dégâts d'un choc dont le bilan n'a pas encore été donné.
function M.interrupt(em)
 if not em or em.interrupted then return end
 em.interrupted=true
 local c=em.contact
 if c then em.pendingDamage={dmg0=c.dmg0,susp0=c.susp0} end
 em.contact=nil; em.aT=nil; em.bT=nil; em.prevAt=nil
 em.spinWas=false; em.wrongWas=false; em.yawFor=0
 -- L'immobilisation bloque aussi les installations à l'arrêt. Une coupure de
 -- liaison n'est pas une preuve de reprise, seuls les prochains relevés la lèvent.
 em.stopFor=0; em.doneFor=0; em.waiting=false; em.freeFor=0; em.waits=0; em.guideFor=0
 em.off=false; em.offFor=0; em.onFor=0; em.rejoinSaid=false
 em.checkAt=-1e9; em.traffic=false
end
local sum=U.sum
local spotter=Say.as('spotter')
local engineer=Say.as('engineer')
-- Voiture qui arrive derrière le joueur sur la piste en moins de eta s ; faster : plus rapide que lui d'au moins
-- autant (km/h), sinon toute voiture. Piste point à point (F.open) : jamais repliée.
function M.arriving(ctx,eta,faster)
 local F=ctx.F; local me=F.cars[F.player]
 local length=math.max(MIN_TRACK,F.trackLength or 0)
 local T=M.TRAFFIC
 local floor=math.max(T.minKmh,faster and me.kmh+faster or 0)
 for i=0,F.count-1 do
  local c=F.cars[i]
  if i~=F.player and c.valid and not c.pitlane and c.kmh>floor then
   local dist=U.ahead(c,me,length,F.open)
   if dist>0 and dist<T.range and dist/(c.kmh/3.6)<eta then return true end
  end
 end
 return false
end
-- Bilan des dégâts (ingénieur) après un contact : clip selon la hausse des dégâts et de la suspension depuis le contact.
function M.verdict(rise,susp,announced)
 local C=M.CONTACT
 if susp>=C.suspension then return 'damageSuspension',2 end
 if rise>=C.heavy then return 'damageHeavy',2 end
 if rise>=C.medium then return 'damageMedium',3 end
 if rise>=C.light then return 'damageLight',3 end
 if announced then return 'damageNone',3 end
 return nil
end
local NONE={}
local PUNCTURE={puncture=true}
local GUIDE={stranded=true}
local REJOIN={rejoin=true}
local EMERGENCY={stranded=true,rejoin=true,contact=true,puncture=true}
local function report(em,ctx,ref,rise,susp,announced)
 local id,prio=M.verdict(rise,susp,announced)
 -- « Pas de dégâts » : toujours après un gros choc, au plus toutes les noneAgain s après un contact avec une voiture.
 if id=='damageNone' and ref.car>=0 then
  if ctx.now-em.noneAt<M.CONTACT.noneAgain and ctx.now>=em.noneAt then return end
  em.noneAt=ctx.now
 end
 if id and ctx.cfg.damage and engineer(ctx,'damage',prio,{id},{ttl=8,tone=Say.toneOf(id)}) then
  em.reportUntil=ctx.real+10
  em.report={call=Voice.find(ctx.voice,'damage'),dmg0=ref.dmg0,susp0=ref.susp0}
  if ctx.journal then ctx.journal(string.format('bilan des dégâts : %s (carrosserie +%.0f, suspension +%.2f)',id,rise,susp)) end
 end
end
local function contacts(em,ctx,me)
 local F=ctx.F; local C=M.CONTACT
 local dmg=sum(F.me.damage,1,5); local susp=sum(F.me.susp or NONE,1,4)
 local hit=F.me.hit or -1
 if em.interrupted then
  em.interrupted=false; em.hit=hit
  local r=em.report
  local ref=em.pendingDamage or r and r.call.dropped and not r.call.delivered and r
  em.pendingDamage=nil; em.report=nil
  if ref and not me.pitlane and dmg>=ref.dmg0 then
   -- Jamais « pas de dégâts » déduit d'un intervalle sans télémétrie.
   report(em,ctx,ref,dmg-ref.dmg0,susp-ref.susp0,false)
  end
 end
 -- Vitesse relevée toutes les CONTACT.sample s hors contact : (bT, bK) a entre une et deux périodes d'âge.
 if not em.aT or ctx.now-em.aT>=C.sample or ctx.now<em.aT then em.bT=em.aT; em.bK=em.aK; em.aT=ctx.now; em.aK=me.kmh end
 -- Un vibreur ou un frottement sans conséquence ne doit pas masquer un vrai choc
 -- pendant les 3,5 s d'attente du bilan. Le choc annoncé, lui, garde son bilan.
 local old=em.contact
 if old and not old.announced and hit~=em.hit and hit>=0 and (old.measured or old.car<0 and hit>0)
  and (em.dmgBase or dmg)-old.dmg0<C.light and (em.suspBase or susp)-old.susp0<C.suspension then em.contact=nil end
 if not em.contact and not me.pitlane and (hit>=0 and em.hit<0 or hit>0 and hit~=em.hit) then
  -- Vitesse de référence : celle de l'image d'avant le contact (t0) ; décélération d'avant le contact (km/h par s,
  -- freinage), prolongée de t0 jusqu'à la mesure : perte attendue sans aucun choc.
  local t0=em.prevAt or ctx.now
  local kmh0=em.prevAt and em.kmhPrev or me.kmh
  local rate=em.bT and t0>em.bT and math.max(0,(em.bK-kmh0)/(t0-em.bT)) or 0
  em.contact={at=ctx.now,t0=t0,rate=rate,kmh0=kmh0,dmg0=em.dmgBase or dmg,susp0=em.suspBase or susp,car=hit>0 and hit-1 or -1,
   measured=false,announced=false,expected=0,brake=0}
 end
 em.hit=hit; em.kmhPrev=me.kmh; em.prevAt=ctx.now; em.dmgBase=dmg; em.suspBase=susp
 local c=em.contact
 if not c then return end
 if ctx.now<c.at or ctx.now-c.at>C.keep+C.report then em.contact=nil; return end
 local rise=dmg-c.dmg0
 if not c.measured then c.brake=math.max(c.brake,tonumber(F.me.brake) or 0) end
 if not c.measured and ctx.now-c.at>=C.measure then
  c.measured=true
  c.expected=c.rate*math.max(0,ctx.now-c.t0)
  local loss=c.kmh0-me.kmh-c.expected
  if c.car>=0 and (loss>=C.loss or rise>=C.rise) and (ctx.now-em.contactAt>=C.again or ctx.now<em.contactAt) then
   em.contactAt=ctx.now
   local other=F.cars[c.car]
   c.announced=true
   spotter(ctx,'contact',2,{'contact',{text='('..(other and other.name or '?')..')'}},{ttl=2,once=true,tone='urgent'})
  elseif c.car<0 and (loss>=C.wall and c.brake<C.braking or rise>=C.light) then
   c.announced=true
   engineer(ctx,'damage',2,{'wallHit'},{ttl=4,tone='urgent'})
  end
  -- Journal : contacts annoncés, avec dégâts, ou perte notable en plus du freinage (diagnostic en jeu, jamais chaque vibreur).
  if ctx.journal and (c.announced or rise>0 or loss>=C.loss) then
   ctx.journal(string.format('contact %s : perte %.0f km/h en plus du freinage (%.0f attendus), frein %.0f %%, dégâts +%.0f%s',
    c.car>=0 and ('avec '..((F.cars[c.car] or {}).name or '?')) or 'mur',loss,c.expected,c.brake*100,rise,c.announced and '' or ', non annoncé'))
  end
 end
 if c.measured and ctx.now-c.at>=C.report then
  em.contact=nil; em.dmgBase=dmg; em.suspBase=susp
  -- Retour aux stands avant le bilan (dégâts réparés : hausse négative) : aucun bilan (revue 1.3.2 : « pas de dégâts »
  -- dit dans les stands après un gros choc).
  if not me.pitlane and rise>=0 then report(em,ctx,c,rise,susp-c.susp0,c.announced) end
 end
end
local function puncture(em,ctx)
 if ctx.F.me.wheelsValid==false then return end
 local t=ctx.F.me.tyres
 local any,new=false,false
 for k=1,4 do
  local b=t[k]~=nil and t[k].blown==true
  if b then any=true; if not em.blown[k] then new=true end end
  em.blown[k]=b
 end
 -- Un seul appel pour plusieurs roues crevées ensemble. Une nouvelle crevaison
 -- après réparation est une urgence distincte, même au tour de sortie.
 if not any then
  if em.puncture then Voice.cancel(ctx.voice,PUNCTURE); em.puncture=nil end
 elseif new or not em.puncture or em.puncture.dropped and not em.puncture.completed then
  if engineer(ctx,'puncture',1,{'puncture'},{ttl=8,tone='urgent'}) then em.puncture=Voice.find(ctx.voice,'puncture') end
 end
end
-- Tête-à-queue, arrêt sur la piste, contresens : épisode guidé jusqu'à la reprise. Voiture du joueur conduite par
-- l'IA (pilote automatique de CSP, essais du 22/12/2026) : ni guidage ni reprise, personne au volant à guider.
local function stranded(em,ctx,me,dt)
 local F=ctx.F; local d=ctx.link.d
 local lc=Link.car(ctx.link,F.player)
 local held=d and (d.red or d.standing=='grid' or d.standing=='lights' or d.standing=='form' or d.standing=='roll')
 -- Arrêt sur la piste jugé seulement après avoir roulé au-dessus de STOP.moved km/h depuis le départ ou la sortie des
 -- stands (jamais au départ arrêté ni à une sortie lente de la voie).
 if me.pitlane or not F.started then em.moved=false elseif me.kmh>M.STOP.moved then em.moved=true end
 local running=F.started and not held and not me.pitlane and not me.finished and em.moved and not me.ai
 local yaw=math.abs(tonumber(F.me.yaw) or 0)
 em.yawFor=running and yaw>M.SPIN.yaw and yaw*me.kmh/3.6>=M.SPIN.lat and em.yawFor+dt or 0
 local spin=running and (lc and lc.spin and lc.incident or em.yawFor>=M.SPIN.hold) or false
 -- « wrong » d'AdvancedIA (1.59) : la voiture recule sur le tour, marche arrière comprise. Le joueur qui recule nez
 -- dans le bon sens (sortie d'un mur) n'est pas à contresens (1.3.3) : jugé seulement s'il ne recule pas le long de sa voiture.
 local wrong=running and lc and lc.wrong and (tonumber(F.me.vz) or 0)>M.REVERSE or false
 em.stopFor=running and me.kmh<M.STOP.kmh and em.stopFor+dt or 0
 local instruction=Voice.find(ctx.voice,'stranded')
 local go=instruction and (instruction.sense=='goNow' or instruction.sense=='spunClear')
 if go or spin and not em.spinWas or ctx.now-em.checkAt>=M.TRAFFIC.every or ctx.now<em.checkAt then
  em.checkAt=ctx.now; em.traffic=M.arriving(ctx,M.TRAFFIC.eta)
 end
 if instruction and (not running or go and (em.traffic or wrong) or instruction.sense=='youWrongWay' and not wrong) then Voice.cancel(ctx.voice,GUIDE) end
 if not em.stranded and running and (spin and not em.spinWas or wrong and not em.wrongWas or em.stopFor>=M.STOP.hold) then
  em.stranded=true; em.doneFor=0; em.freeFor=0; em.waiting=em.traffic; em.waits=em.traffic and 1 or 0; em.guideFor=0
  em.told=wrong or spin or em.traffic
  if wrong then spotter(ctx,'stranded',1,{'youWrongWay'},{ttl=4,tone='urgent'})
  elseif spin then
   if em.traffic then spotter(ctx,'stranded',1,{'spunYou'},{ttl=4,tone='urgent'}) else spotter(ctx,'stranded',2,{'spunClear'},{ttl=4,tone='calm'}) end
  elseif em.traffic then spotter(ctx,'stranded',1,{'stoppedYou'},{ttl=4,tone='urgent'}) end
  if ctx.journal then ctx.journal(string.format('joueur %s sur la piste%s',wrong and 'à contresens' or spin and 'en tête-à-queue' or 'arrêté',em.traffic and ', voitures en approche' or '')) end
 elseif em.stranded then
  if not running then em.stranded=false
  else
   em.doneFor=(me.kmh>M.STOP.done and not wrong) and em.doneFor+dt or 0
   em.guideFor=em.guideFor+dt
   if em.doneFor>=M.STOP.doneFor then em.stranded=false; Voice.cancel(ctx.voice,GUIDE)
   elseif wrong then
    em.freeFor=0
    if not em.wrongWas then
     Voice.cancel(ctx.voice,GUIDE)
     spotter(ctx,'stranded',1,{'youWrongWay'},{ttl=4,tone='urgent'}); em.told=true
    end
   elseif em.traffic then
    em.freeFor=0
    -- Guidage borné : au-delà, l'épisode continue en silence (un « attends » en cours garde son « vas-y »).
    if not em.waiting and em.waits<M.STOP.waits and em.guideFor<M.STOP.guide then
     -- Audit du 14/12/2026 : sans délai de clé (celui-ci comptait depuis le « vas-y », même clé : une 2e voiture arrivée
     -- moins de 4 s après était passée sous silence) ; « attends » compté seulement s'il est entré dans la file.
     -- Arrêt resté sans annonce faute de trafic (essais du 22/12/2026 : « attends » entendu seul, sans sa raison) :
     -- la première attente dit d'abord que le joueur est arrêté sur la piste.
     local parts={em.told and 'waitTraffic' or 'stoppedYou'}
     if spotter(ctx,'stranded',1,parts,{ttl=3,tone='urgent'}) then
      em.waiting=true; em.waits=em.waits+1; em.told=true
     end
    end
   elseif em.waiting then
    em.freeFor=em.freeFor+dt
    if em.freeFor>=M.TRAFFIC.clear then
     em.waiting=false; Voice.cancel(ctx.voice,GUIDE)
     spotter(ctx,'stranded',2,{'goNow'},{ttl=3,once=true})
    end
   end
  end
 end
 em.spinWas=spin; em.wrongWas=wrong
 -- Retour sur la piste après une sortie (hors épisode) : voiture qui arrive, une fois par sortie.
 local wide=lc and lc.incident and lc.onTrack==false or (F.me.wheelsOut or 0)>=4
 em.offFor=running and not em.stranded and wide and em.offFor+dt or 0
 local off=em.offFor>=M.OFF_HOLD
 if off then
  em.off=true; em.onFor=0
  if not em.rejoinSaid and me.kmh<120 and M.arriving(ctx,M.TRAFFIC.rejoinEta,M.TRAFFIC.rejoinFaster) then
   em.rejoinSaid=true; spotter(ctx,'rejoin',1,{'rejoinCareful'},{ttl=3,tone='urgent'})
  end
 elseif em.off then
  if em.rejoinSaid then Voice.cancel(ctx.voice,REJOIN) end
  em.onFor=em.onFor+dt
  if em.onFor>3 then em.off=false; em.rejoinSaid=false end
 end
end
-- Chaque image (app active) ; dt : pas de l'image (s). Réglage « Urgences » coupé : mesures tenues à jour, rien de dit.
function M.step(em,ctx,dt)
 local F=ctx.F; local me=F.cars[F.player]
 if not me or not me.valid or F.isRace and me.finished or not ctx.cfg.emergencies then
  if not em.idle then
   Voice.cancel(ctx.voice,EMERGENCY)
   M.reset(em); em.idle=true
  end
  if not me or not me.valid then return end
  em.hit=F.me.hit or -1; em.contact=nil; em.kmhPrev=me.kmh; em.dmgBase=sum(F.me.damage,1,5); em.suspBase=sum(F.me.susp or NONE,1,4)
  em.stranded=false; em.stopFor=0
  return
 end
 em.idle=false
 contacts(em,ctx,me)
 puncture(em,ctx)
 stranded(em,ctx,me,dt or 0)
end
-- L'ingénieur ne redit pas « dégâts aéro » pendant un contact suivi ici, ni juste après son bilan.
function M.busy(em,ctx) return em and (em.contact~=nil or ctx.real<em.reportUntil) or false end
return M

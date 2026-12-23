-- Radio : une seule file pour les deux rôles (spotter et ingénieur), une seule voix à la fois. Module pur : la lecture
-- passe par un port injecté (port.play(path, volume) -> poignée ; port.playing(poignée) ; port.stop(poignée)), ce qui
-- permet de le tester hors du jeu.
--
-- Règles :
-- - priorité 1 (sécurité immédiate : drapeau rouge, voiture arrêtée devant, côte à côte) à 5 (information) ;
-- - réactivité : une annonce de priorité 1 coupe une annonce de priorité 2 ou plus en cours, une de priorité 2 coupe
--   une de priorité 3 ou plus ; jamais l'inverse. L'annonce coupée (priorité 3 au plus, encore valable) est redite une
--   fois (coupée de nouveau : abandonnée ; au départ, des « voiture à gauche » en rafale la feraient redire sans fin)
--   ensuite, depuis le début ; une annonce devenue fausse (état terminé) est annulée (M.cancel), même en cours ;
-- - calme de la piste (essai du 23/12/2026 : écarts, position, « dans la seconde » coupés quatre fois en 25 s par le
--   côte à côte et la voiture qui arrive) : une annonce de priorité 3 et plus, reprise comprise, ne commence qu'après
--   calm s sans alerte (fin de la dernière annonce de priorité 1 ou 2) et hors circulation proche (M.hold) ; voir calm ;
-- - une annonce périmée (ttl dépassé dans la file) est abandonnée sans être dite ;
-- - une même annonce (même clé) remplace celle qui attend déjà dans la file ;
-- - délai minimal entre deux annonces d'une même clé (cooldown) ;
-- - rythme (contre le harcèlement) : une information (priorité 4 ou 5) attend infoGap s après la précédente et quiet s
--   de silence ; un même texte de l'ingénieur (priorité 3 et plus) n'est pas redit avant repeatGap s, sauf un état
--   nouveau (item.fresh : position) ; le spotter (voiture lente, piste glissante, retardataire…) n'est jamais
--   concerné ; la sécurité (1 et 2) n'attend jamais ; une information de l'ingénieur retenue par ce rythme reste
--   valable le temps d'attendre son tour (voir life) : elle est retardée, pas perdue ;
-- - une annonce est une suite de clips (phrase composée : « écart devant », « un », « virgule », « deux ») ; s'il
--   manque un clip, elle est seulement écrite sur la radio (précédée du signal radio s'il est réglé) ;
-- - signal d'ouverture de la radio (item.chirp, réglage « Signal radio ») : brève tonalité au début de chaque
--   transmission, jamais entre les clips d'une phrase ; une annonce reprise après une coupure est une nouvelle
--   transmission (signal de nouveau) ; un signal qui ne démarre pas ne fait pas perdre la phrase. item.clips n'est
--   jamais modifié ; un mot ou un nombre qui ne démarre pas (21/12/2026) : premier clip, la phrase est écrite
--   seulement ; en cours de phrase, elle s'arrête là, écrite et marquée incomplète (item.incomplete), jamais comptée
--   comme entendue ;
-- - instantané (1.3.1) : une annonce de sécurité (priorité 1 et 2) n'attend jamais le petit blanc entre deux annonces
--   (gap) ; la priorité 1 part sans signal radio, et une transmission qui suit la précédente de moins de chainGap s non
--   plus (« à gauche… toujours là… dégagé » d'une traite) ; le clip suivant d'une phrase est préparé pendant le clip en
--   cours (port.prepare / port.start, s'ils existent) et part dès la fin de celui-ci ; une annonce d'un instant (once)
--   de priorité 1 (côte à côte) peut couper une autre annonce de priorité 1. Le départ et la reprise d'un rouge
--   interrompu sont protégés. Un obstacle ou un côte à côte passe devant le delta ;
-- - entendu (1.3.1) : une annonce compte comme entendue (v.done, redite jugée par v.heard) seulement dite jusqu'au bout,
--   ou coupée après heardAfter s de voix ; une annonce écrite seulement (clip absent) ne compte pas comme information
--   pour le rythme.
local M={}
-- Délai de validité par défaut d'une annonce dans la file (s).
M.TTL=6
local MAX_QUEUE=12
-- Ces clés n'ont ce rang qu'en priorité 1 : « start » désigne aussi les feux
-- (priorité 2) et « restart » le vert complet (priorité 2).
local SIGNAL={red=1,start=2,restart=2}
local SIDE={['side:left']=true,['side:right']=true,['side:three']=true}
local function danger(q) return q.key=='hazard' or SIDE[q.key] end
function M.new(port)
 return {port=port,queue={},current=nil,handle=nil,clipAt=0,parts=nil,part=0,last={},log={},logMax=40,serial=0,
  volume=1,spotterOn=true,engineerOn=true,spotterVolume=1,engineerVolume=1,gap=0.15,nextAt=0,muted=false,
  infoGap=12,quiet=2,repeatGap=180,infoAt=-1e9,endAt=-1e9,calm=2,alertEnd=-1e9,holdUntil=-1e9,clock=0,started={},heard={},done={},chainGap=1.0,heardAfter=0.5,
  nextH=nil,voiceAt=nil,logStartSerial=0}
end
-- Journal de la radio (messages écrits, dits ou non) : le plus récent en dernier.
local function note(v,item,now,spoken)
 v.serial=v.serial+1
 local entry={serial=v.serial,at=now,role=item.role,text=item.text,prio=item.prio,spoken=spoken,kind=item.kind,key=item.key,queued=item.at}
 local log=v.log
 log[#log+1]=entry
 if #log>v.logMax then table.remove(log,1) end
 -- Journal de session (SpotterEngineer.lua) : jamais d'erreur remontée à la radio.
 if v.onEvent then pcall(v.onEvent,'radio',entry) end
 return entry
end
M.note=note
-- item : {key, role='spotter'|'engineer', prio=1..5, clips={chemin,...} ou nil, text, ttl (s), cooldown (s), kind}
-- Refusée d'avance (radio coupée, rôle coupé, délai de la clé) : Say.say s'arrête là, sans rien préparer.
function M.refused(v,role,key,cooldown,now)
 if v.muted then return true end
 if role=='spotter' and not v.spotterOn or role=='engineer' and not v.engineerOn then return true end
 if M.pending(v,key) then return false end
 local last=v.last[key]
 return last~=nil and now-last<(cooldown or 0) and now>=last
end
-- L'appelant peut conserver l'objet de l'annonce pour suivre CETTE occurrence.
-- Une autre occurrence de même clé ne vaut pas confirmation de la précédente.
-- q.valid, si fourni, vérifie la situation au moment de la diffusion, reprise comprise.
function M.find(v,key)
 for i=1,#v.queue do if v.queue[i].key==key then return v.queue[i] end end
 if v.current and v.current.key==key then return v.current end
end
local function dropped(v,q)
 q.dropped=true
 if not q.replay and not q.delivered and v.last[q.key]==q.at then v.last[q.key]=nil end
end
local function remove(v,i)
 local q=table.remove(v.queue,i)
 dropped(v,q)
 return q
end
function M.say(v,item,now)
 if v.muted then return false end
 if item.role=='spotter' and not v.spotterOn or item.role=='engineer' and not v.engineerOn then return false end
 local key=item.key or item.text
 item.key=key; item.at=now; item.prio=item.prio or 3
 -- Même clé déjà en attente : remplacée (valeur plus fraîche, même pendant le délai de la clé), à sa place dans la file.
 for i=1,#v.queue do if v.queue[i].key==key then dropped(v,v.queue[i]); v.queue[i]=item; v.last[key]=now; return true end end
 local last=v.last[key]
 if last and now-last<(item.cooldown or 0) and now>=last then return false end
 if #v.queue>=MAX_QUEUE then
  -- File pleine : la moins urgente (la première de la file à égalité) cède sa place, si elle n'est pas plus urgente que
  -- la nouvelle (à égalité aussi).
  local worst,at=0,nil
  for i=1,#v.queue do
   local q=v.queue[i]
   if q.prio>worst and not (q.prio==1 and SIGNAL[q.key]) then worst=q.prio; at=i end
  end
  if not at or worst<item.prio then return false end
  -- Chassée sans avoir été dite : le délai de sa clé ne compte pas, comme une annonce périmée (une reprise, déjà en
  -- partie dite, garde le sien).
  local q=remove(v,at)
  if v.onEvent then pcall(v.onEvent,'evicted',q) end
 end
 -- Délai de la clé compté seulement pour une annonce entrée en file (jamais pour un refus).
 v.last[key]=now
 v.queue[#v.queue+1]=item
 return true
end
-- Oublie la date de la dernière annonce d'une clé (un état qui revient doit pouvoir être redit).
function M.rearm(v,key) v.last[key]=nil end
-- Retire de la file les annonces d'un préfixe de clé (ex. « side: » quand la voie se libère).
function M.drop(v,prefix,cut)
 for i=#v.queue,1,-1 do if v.queue[i].key:sub(1,#prefix)==prefix then remove(v,i) end end
 if cut and v.current and v.current.key:sub(1,#prefix)==prefix then M.cancel(v,{[v.current.key]=true}) end
end
-- Annonce entendue : dite jusqu'au bout, ou coupée après heardAfter s de voix.
local function markDone(v,item,now)
 item.delivered=true
 if item.kind=='test' then return end
 v.done[item.key]=now
 if item.sense or item.text then
  v.heard[item.sense or item.text]=now
  -- Mémoire des annonces entendues gardée au rechargement de l'app (SpotterEngineer.lua) : jamais d'erreur remontée.
  if v.onHeard then pcall(v.onHeard,item) end
 end
end
-- Annonces entendues depuis moins de repeatGap s, en texte (« sens<TAB>âge en secondes », une par ligne, les max plus
-- récentes) ; relues par M.heardLoad après un rechargement de l'app : l'ingénieur ne redit pas ce qu'il vient de dire.
function M.heardText(v,now,max)
 local list={}
 for sense,at in pairs(v.heard) do
  if now-at<v.repeatGap and now>=at and not sense:find('[\t\n]') then list[#list+1]={sense,now-at} end
 end
 table.sort(list,function(a,b) return a[2]<b[2] end)
 local out={}
 for k=1,math.min(#list,max or 40) do out[k]=string.format('%s\t%.0f',list[k][1],list[k][2]) end
 return table.concat(out,'\n')
end
function M.heardLoad(v,text,now)
 if type(text)~='string' then return 0 end
 local n=0
 for sense,age in text:gmatch('([^\t\n]+)\t(%d+)') do v.heard[sense]=now-tonumber(age); n=n+1 end
 return n
end
-- Durée de validité d'une annonce en file. Une information de l'ingénieur (priorité 4 ou 5) attend son tour derrière
-- infoGap : elle reste valable le temps de laisser passer HOLD_TURNS informations (infoGap + quiet chacune) plus HOLD s
-- (trois informations à la ligne sont dites toutes les trois), HOLD_MAX s au plus (jamais une information dite une
-- minute trop tard), sauf une information d'un instant (ttl sous HOLD_MIN s), qui périme comme elle le demande. Une
-- reprise après une coupure (priorité 3 au plus, M.step) n'est jamais concernée.
local HOLD,HOLD_TURNS,HOLD_MIN,HOLD_MAX=5,3,10,45
local function life(v,q)
 local ttl=q.ttl or M.TTL
 if q.prio>=4 and q.role=='engineer' and ttl>=HOLD_MIN then
  local wait=math.min(HOLD_MAX,HOLD_TURNS*(v.infoGap+v.quiet)+HOLD)
  if wait>ttl then return wait end
 end
 return ttl
end
local MAX_RECUT=2
local stopNow
local function stopCurrent(v,cancel)
 if cancel and v.current then
  if v.voiceAt and v.clock-v.voiceAt>=v.heardAfter then v.current.delivered=true end
  dropped(v,v.current)
 end
 if v.handle then pcall(v.port.stop,v.handle) end
 if v.nextH then pcall(v.port.stop,v.nextH) end
 if v.current then
  v.endAt=v.clock
  if v.current.prio<=2 then v.alertEnd=v.clock end
 end
 v.handle=nil; v.nextH=nil; v.current=nil; v.parts=nil; v.part=0; v.voiceAt=nil
end
-- Phrase arrêtée en cours parce qu'elle est devenue fausse (why : 'obsolete' ou 'cancel'), notée au journal de session.
function stopNow(v,why)
 local q=v.current
 stopCurrent(v,true)
 if q and v.onEvent then pcall(v.onEvent,'stopped',q,why) end
end
function M.stop(v)
 stopCurrent(v,true)
 for i=#v.queue,1,-1 do remove(v,i) end
end
-- Changement de séance : file vidée et mémoire de la radio oubliée (délais par clé, textes entendus, débuts), le
-- journal et les réglages gardés.
function M.reset(v) M.stop(v); v.logStartSerial=v.serial or 0; v.last={}; v.heard={}; v.started={}; v.done={}; v.infoAt=-1e9; v.endAt=-1e9; v.alertEnd=-1e9; v.holdUntil=-1e9; v.nextAt=0 end
-- Une information (priorité 4 ou 5) attend son tour : infoGap s après la précédente, quiet s de silence. Une
-- information du spotter (DRS, appel de phares… : vraies pendant quelques secondes seulement) n'attend que le silence
-- (1.3.1 : elle périmait toujours derrière infoGap) ; une reprise après une coupure (priorité 3 au plus) n'attend pas
-- infoGap (seulement le calme de la piste, ci-dessous).
-- Calme de la piste. Une annonce de priorité 3 et plus attend, dans son délai de validité (jamais refusée : le délai de sa
-- clé reste compté), calm s après la fin de la dernière alerte (priorité 1 ou 2), puis la fin de la circulation proche
-- (M.hold, src/spotter.lua : voiture à côté, sur le point de l'être, ou qui arrive). Une annonce qui peut attendre
-- (priorité 3, ttl de LAST_TTL s au moins : carburant, usure, pénalité…) part malgré la circulation à LAST s de sa fin,
-- plutôt que d'être perdue ; jamais une reprise, déjà en partie entendue (elle ne serait que coupée une deuxième fois).
-- La reprise d'un ordre de l'ingénieur coupé (priorité 2 : box, dégâts) attend seulement calm s après l'alerte ; une
-- alerte du spotter (jaune, danger) est redite aussitôt ; l'essai de la voix n'attend jamais.
-- Les annonces sur la voiture proche elle-même (drapeau bleu à venir, place rendue, retardataire, voiture plus rapide
-- derrière) ne sont vraies que pendant la circulation : elles attendent seulement la fin de l'alerte. La position
-- (redite à la ligne suivante si elle n'a pas été entendue, src/engineer.lua) n'a pas de dernière chance.
local ABOUT_TRAFFIC={blueAdvise=true,giveBack=true,backmarker=true,fasterBehind=true,fastCar=true}
local NO_LAST={position=true}
local LAST_TTL,LAST,HOLD_LIMIT=10,2,5
-- Circulation proche jusqu'à untilAt (horloge de la radio) ; une échéance à plus de HOLD_LIMIT s (horloge revenue en
-- arrière) est ignorée.
function M.hold(v,untilAt) if untilAt>v.holdUntil then v.holdUntil=untilAt end end
local function traffic(v,now) return now<v.holdUntil and v.holdUntil-now<=HOLD_LIMIT end
local function afterAlert(v,now) return now-v.alertEnd<v.calm and now>=v.alertEnd end
local function calm(v,q,now)
 if q.kind=='test' or q.prio<2 then return true end
 if q.prio==2 then return not (q.replay and q.role=='engineer' and afterAlert(v,now)) end
 if afterAlert(v,now) then return false end
 if not traffic(v,now) or ABOUT_TRAFFIC[q.key] then return true end
 return q.prio==3 and not q.replay and not NO_LAST[q.key] and (q.ttl or M.TTL)>=LAST_TTL and now-q.at>=life(v,q)-LAST
end
local function ready(v,q,now)
 if not calm(v,q,now) then return false end
 if q.prio<4 then return true end
 if now-v.endAt<v.quiet and now>=v.endAt then return false end
 if q.role=='spotter' then return true end
 return not (now-v.infoAt<v.infoGap and now>=v.infoAt)
end
-- Ordre de la file : la plus urgente ; à égalité, une annonce nouvelle avant une reprise après une coupure (sinon la
-- reprise, plus ancienne, repartait dans l'image même devant le côte à côte qui venait de la couper, coupée de nouveau
-- puis abandonnée : « Box, box, ce tour-ci » jamais entendu) ; puis la plus ancienne.
-- Audit du 14/12/2026 : en priorité 2, le spotter (jaune, voiture qui arrive, dégagé, contact) passe avant l'ingénieur
-- (box, dégâts) et le coupe : une sécurité n'attend jamais la fin d'un « box » (redit ensuite).
local function spotterFirst(q,other) return q.prio==2 and other.prio==2 and q.role=='spotter' and other.role=='engineer' end
-- À rang égal, une direction à suivre avant le passage de la voiture ne peut
-- pas attendre un delta de plusieurs secondes. Le rouge et le départ passent
-- en tête, même si d'autres appels ont patienté plus longtemps.
local function rankOne(q)
 if SIGNAL[q.key] then return SIGNAL[q.key] end
 if not q.replay then
  if SIDE[q.key] then return 3 end
  if q.key=='hazard' then return 4 end
 end
 return 5
end
local function cutsOne(q,cur,v)
 if q.replay then return false end
 if SIGNAL[cur.key] then
  -- Un nouveau côte à côte peut interrompre le rouge une fois. La reprise
  -- ira jusqu'au bout, même si un autre côté arrive entre-temps.
  if cur.key=='red' then
   -- Une alerte que le rouge vient lui-même de couper peut être réarmée à
   -- l'image suivante. Elle ne doit pas recouper le rouge en retour.
   return not cur.replay and not cur.cutSide and q.once and SIDE[q.key]
    and v.voiceAt and q.at>v.voiceAt and v.clock-v.voiceAt<v.heardAfter
  end
  return q.key=='red'
 end
 if SIGNAL[q.key] then return true end
 if cur.key=='delta' and danger(q) then return true end
 if q.key=='delta' and danger(cur) then return false end
 return q.once and not cur.once
end
local function before(q,best)
 if q.prio~=best.prio then return q.prio<best.prio end
 if q.prio==1 then
  local a,b=rankOne(q),rankOne(best)
  if a~=b then return a<b end
 end
 if spotterFirst(q,best) then return true elseif spotterFirst(best,q) then return false end
 if (not q.replay)~=(not best.replay) then return not q.replay end
 if q.at~=best.at then return q.at<best.at end
 -- Même image : le danger annoncé par le spotter précède l'ordre de stands,
 -- puis l'annonce d'un instant précède celle qui peut attendre. Parcours inversé, donc FIFO à égalité.
 if q.prio==1 and q.role~=best.role then return q.role=='spotter' end
 if q.prio<=2 and (not q.once)~=(not best.once) then return not not q.once end
 return true
end
local function expire(v,i)
 local q=remove(v,i)
 if v.onEvent then pcall(v.onEvent,'expired',q) end
end
local function obsolete(q)
 if not q.valid then return false end
 local ok,valid=pcall(q.valid)
 return not ok or not valid
end
local function pick(v,now,justCut)
 local best=nil
 for i=#v.queue,1,-1 do
  local q=v.queue[i]
  -- Redite jugée sur le sens (q.sense : clips de base et valeurs, src/say.lua) : une même annonce dite avec une autre
  -- formulation (1.3.0) reste une redite.
  local heard=not q.replay and not q.fresh and q.role=='engineer' and q.prio>=3 and v.repeatGap>0 and (q.sense or q.text) and v.heard[q.sense or q.text]
  local expired=now-q.at>life(v,q) or obsolete(q)
  if expired or heard and now-heard<v.repeatGap then
   if expired then expire(v,i)
   else
    table.remove(v.queue,i)
    if v.onEvent then pcall(v.onEvent,'repeat',q) end
   end
  elseif q~=justCut and ready(v,q,now) and (not best or before(q,best)) then best=q end
 end
 if best then for i=1,#v.queue do if v.queue[i]==best then table.remove(v.queue,i); break end end end
 return best
end
-- Volume d'un clip : général × rôle, plafonné à 200 % (au-delà, le son sature).
local function volumeOf(v,item) return math.min(2,v.volume*(item.role=='engineer' and v.engineerVolume or v.spotterVolume)) end
local startPart
-- Partie suivante de la phrase en cours (true si elle a démarré). Seul le signal d'ouverture est facultatif (relecture
-- du 21/12/2026, REV-07 : « écart devant … en approche » sans le nombre était comptée comme dite) : un mot ou un nombre
-- qui ne démarre pas arrête la phrase (false, true).
local function nextPart(v,now)
 while v.parts and v.part<#v.parts do
  v.part=v.part+1
  if startPart(v,now) then return true end
  if v.parts[v.part]~=v.current.chirp then return false,true end
 end
 return false
end
-- Clip préparé à l'avance (port.prepare : chargé, pas démarré) : la partie suivante part sans chargement à la jointure.
local function prepareNext(v)
 if v.nextH then pcall(v.port.stop,v.nextH); v.nextH=nil end
 local path=v.parts and v.parts[v.part+1]
 if path and v.port.prepare then
  local ok,h=pcall(v.port.prepare,path,volumeOf(v,v.current))
  if ok and h then v.nextH=h end
 end
end
function startPart(v,now)
 local path=v.parts[v.part]
 local ok,handle=false,nil
 if v.nextH and v.nextH.path==path and v.port.start then
  local h=v.nextH; v.nextH=nil
  local started
  ok,started=pcall(v.port.start,h); handle=ok and started~=false and h or nil
  if not handle then pcall(v.port.stop,h) end
 end
 if not handle then ok,handle=pcall(v.port.play,path,volumeOf(v,v.current)) end
 if ok and handle then
  v.handle=handle; v.clipAt=now
  -- Début de la voix (le signal radio n'en est pas) : base de « entendu ».
  if not v.voiceAt and path~=v.current.chirp then v.voiceAt=now; v.current.voiced=true end
  prepareNext(v)
  return true
 end
 return false
end
-- À chaque image : fin du clip en cours, clip suivant de la phrase, annonce suivante de la file.
-- v.steady : temps de radio où chaque image compte au plus 0,25 s (une image longue, un à-coup du jeu, n'est jamais
-- prise pour une absence : Spotter.step).
function M.step(v,now)
 local dt=now-(v.clock or now)
 if dt>0 then v.steady=(v.steady or 0)+math.min(dt,0.25) end
 v.clock=now
 local justCut
 if v.current and obsolete(v.current) then stopNow(v,'obsolete') end
 if v.current then
  -- Coupure par une annonce plus urgente : priorité 1 sur 2 et plus, priorité 2 sur 3 et plus (et spotter sur ingénieur).
  local urgent=false
  local cur=v.current.prio
  local bySpotter=false
  for i=#v.queue,1,-1 do
   local q=v.queue[i]
   -- Périmée pendant la phrase : ni parole ni coupure de la phrase en cours.
   if now-q.at>life(v,q) or obsolete(q) then expire(v,i)
   elseif q.prio<=2 and q.prio<cur or cur==1 and q.prio==1 and cutsOne(q,v.current,v) then urgent=true
   elseif spotterFirst(q,v.current) then urgent=true; bySpotter=true end
  end
  local ok,busy=pcall(v.port.playing,v.handle)
  if not ok or not v.handle then busy=false end
  -- Garde-fou : un clip ne dure jamais plus de 8 s (poignée qui ne dit jamais avoir fini).
  if busy and now-v.clipAt>8 then busy=false end
  -- Une phrase déjà terminée à cette image n'a pas été interrompue.
  if urgent and (busy or v.part<#v.parts) then
   -- L'annonce coupée est redite après, si elle compte encore (priorité 3 au plus, dans son délai, avec sa voix).
   local cut=v.current
   justCut=cut
   if v.voiceAt and now-v.voiceAt>=v.heardAfter then markDone(v,cut,now) end
   stopCurrent(v)
   -- Jamais pour une annonce d'un instant (item.once : côte à côte, feux, delta…), qui serait fausse après coup.
   -- Ni si une annonce de même clé l'a remplacée (simple jaune devenu double : le double seulement).
   local replaced=false; for i=1,#v.queue do if v.queue[i].key==cut.key then replaced=true end end
   -- Coupée par le spotter en priorité 2 (« box » de l'ingénieur) : redite même si c'était déjà une reprise, dans son délai,
   -- MAX_RECUT fois au plus (essai du 23/12/2026 : jamais un échange qui se coupe sans fin).
   local again=not replaced and not cut.once and (not cut.replay or bySpotter and (cut.cuts or 0)<MAX_RECUT) and cut.prio<=3 and cut.clips and #cut.clips>0 and now-cut.at<=(cut.ttl or M.TTL)
   cut.cuts=(cut.cuts or 0)+1
   if again then cut.replay=true; v.queue[#v.queue+1]=cut else dropped(v,cut) end
   if v.onEvent then pcall(v.onEvent,'cut',cut,again) end
  elseif not busy then
   if v.handle then pcall(v.port.stop,v.handle); v.handle=nil end
   -- Clip suivant de la phrase ; fin de la phrase : annonce terminée, entendue.
   local more,broken=nextPart(v,now)
   if broken then
    -- Mot ou nombre qui ne démarre pas en cours de phrase : phrase arrêtée, jamais comptée comme entendue ; le texte
    -- reste sur la radio (ligne écrite, marquée incomplète). Le délai de la clé est gardé (pas de redite en rafale).
    local cut=v.current
    stopCurrent(v); v.nextAt=now+v.gap
    cut.dropped=true; cut.incomplete=true
    if cut.entry then cut.entry.spoken=false; cut.entry.incomplete=true end
    if v.onEvent then pcall(v.onEvent,'incomplete',cut) end
   elseif not more then
    v.current.completed=true
    if v.voiceAt then markDone(v,v.current,now) else v.current.delivered=true end
    stopCurrent(v); v.nextAt=now+v.gap
   end
  end
  if v.current then return end
 end
 if #v.queue==0 then return end
 -- Petit blanc entre deux annonces : jamais pour la sécurité (priorités 1 et 2).
 if now<v.nextAt then
  local urgent=false
  for i=1,#v.queue do if v.queue[i].prio<=2 then urgent=true; break end end
  if not urgent then return end
 end
 -- La reprise du rouge redevient prioritaire dès l'image suivante. Dans cette
 -- image, il faut d'abord laisser partir le côté qui vient de l'interrompre.
 local item=pick(v,now,justCut)
 if not item then return end
 if item.key=='red' and justCut and SIDE[justCut.key] then item.cutSide=true end
 local spoken=item.clips~=nil and #item.clips>0
 if spoken then
  v.current=item; v.part=1; v.voiceAt=nil
  -- Signal d'ouverture : jamais pour la priorité 1 (« voiture à gauche » sans attendre), ni pour une transmission qui
  -- suit la précédente de moins de chainGap s (même échange radio).
  local tone=item.chirp and item.prio>1 and not (now-v.endAt<v.chainGap and now>=v.endAt) and item.chirp or nil
  if tone then
   -- Tonalité d'ouverture puis la phrase (table neuve : la reprise après une coupure repart de item.clips).
   local parts={tone}; for k=1,#item.clips do parts[k+1]=item.clips[k] end
   v.parts=parts
  else v.parts=item.clips end
  -- Signal qui ne démarre pas : la phrase est dite sans lui ; premier mot qui ne démarre pas : écrite seulement.
  local started=startPart(v,now)
  if not started and tone then started=nextPart(v,now) end
  if not started then stopCurrent(v); v.nextAt=now+v.gap; spoken=false end
 end
 -- Journal après le départ du son (jamais une écriture avant une annonce de sécurité) ; reprise après une coupure :
 -- déjà au journal (une seule ligne sur la radio de l'overlay). La ligne est gardée sur l'annonce : une phrase arrêtée
 -- en route la repasse en écrite.
 if not item.replay then item.entry=note(v,item,now,spoken)
 elseif v.onEvent then pcall(v.onEvent,'replay',item) end
 -- Commencée (côte à côte : « dégagé » seulement après l'annonce du côté), même écrite seulement ; information pour le
 -- rythme seulement si elle est dite.
 v.started[item.key]=now
 if not spoken then item.delivered=true; item.completed=true end
 if spoken then
  if item.prio>=4 then v.infoAt=now end
 elseif item.chirp and not v.current then
  -- Message écrit seulement : bip de radio s'il existe.
  local ok,handle=pcall(v.port.play,item.chirp,volumeOf(v,item))
  if ok and handle then v.current=item; v.parts={item.chirp}; v.part=1; v.handle=handle; v.clipAt=now end
 end
end
function M.busy(v) return v.current~=nil end
-- Annonces écartées de la file (drop(q) vrai) ; cut : celle en cours aussi, si elle l'est. Liaison suspendue ou perdue
-- (tout sauf l'essai de la voix), rôle coupé, langue changée (SpotterEngineer.lua).
function M.purge(v,drop,cut)
 for i=#v.queue,1,-1 do if drop(v.queue[i]) then remove(v,i) end end
 if cut and v.current and drop(v.current) then stopCurrent(v,true) end
end
-- Annonce de cette clé en attente dans la file.
function M.pending(v,key)
 for i=1,#v.queue do local q=v.queue[i]; if q.key==key and v.clock-q.at<=life(v,q) then return true end end
 return false
end
-- Une annonce de sécurité attend (priorité 1 ou 2) : le son de la voiture est déjà baissé.
function M.urgentWaiting(v) for i=1,#v.queue do if v.queue[i].prio<=2 then return true end end return false end
-- Annonces devenues fausses (un état qui vient de finir : neutralisation, zone jaune…) : retirées de la file, et coupées
-- si l'une d'elles est en cours (keys : ensemble de clés).
function M.cancel(v,keys)
 for i=#v.queue,1,-1 do if keys[v.queue[i].key] then remove(v,i) end end
 if v.current and keys[v.current.key] then stopNow(v,'cancel') end
end
return M

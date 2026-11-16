-- Règle F1 des deux composés secs (Beta 2.2.0) : clé ac.store « AdvancedIA.tyres » écrite par AdvancedIA Beta 2.0.3 et
-- plus (contrat v1 avec sa session, 16/11/2026), relue ici ; sinon (AdvancedIA plus ancien), ce que l'app voit
-- elle-même. Module pur.
--   v=1;rule=0|1;used=<court>,<court>|-;stamp=<s>
-- rule=1 : la règle s'applique au joueur dans cette course (arrêt obligatoire sur un autre composé sec, ni levée par
-- la pluie ni par une course courte) ; 0 sinon, et hors course. used : composés secs roulés par le joueur pendant la
-- course (noms courts d'ac.getTyresName, 8 caractères au plus), « - » si aucun. stamp : temps de séance (s), réécrit à
-- chaque changement et au moins toutes les 5 s. 160 octets au plus ; champs inconnus ignorés.
-- Vivante seulement après un changement vu sous nos yeux, et tant qu'elle change (STALE s de temps réel).
-- Sans clé vivante : règle connue par les avis d'AdvancedIA (rappels et décisions du changement de composé, src/
-- spotter.lua) et composés secs suivis par l'app (monté hors de la voie, course lancée).
local Compounds=require('src/compounds')
local M={}
M.key='AdvancedIA.tyres'
M.EVERY=1
M.STALE=30
M.MAX=160
-- Avis d'AdvancedIA qui ne viennent qu'avec la règle (messageKind du pont).
M.NOTICES={pitCompound=true,pitPlanSame=true,pitNotCounted=true,pitValidated=true,pitPlanOk=true}
function M.parse(text)
 if type(text)~='string' or #text>M.MAX then return nil end
 local raw={}
 for k,v in text:gmatch('([%w]+)=([^;]*)') do raw[k]=v end
 if raw.v~='1' or (raw.rule~='0' and raw.rule~='1') then return nil end
 local used={}
 if raw.used and raw.used~='-' then for name in raw.used:gmatch('[^,]+') do used[name]=true end end
 return {rule=raw.rule=='1',used=used,stamp=tonumber(raw.stamp)}
end
function M.new() return {readAt=-1e9,seen=nil,value=nil,changedAt=nil,notice=false,used={},message=nil} end
-- Nouvelle séance : tout est oublié (la clé du départ ne compte qu'après un changement).
function M.reset(s) s.seen=nil; s.value=nil; s.changedAt=nil; s.notice=false; s.used={}; s.message=nil end
function M.feed(s,text,now)
 if type(text)~='string' then text=nil end
 local first=s.seen==nil
 if not first and text==(s.seen or nil) then return end
 s.seen=text or false
 s.value=M.parse(text)
 if not first and s.value then s.changedAt=now end
end
-- Chaque image : clé relue (read(key) -> texte), avis d'AdvancedIA (d : pont), composé monté suivi.
-- F : image du jeu (isRace, started, player) ; me : voiture du joueur ; short : nom court du composé monté ; dry : sec.
function M.step(s,read,now,d,F,me,short,dry)
 if now-s.readAt>=M.EVERY or now<s.readAt then s.readAt=now; M.feed(s,read(M.key),now) end
 if d and d.messageId~=s.message then
  s.message=d.messageId
  if M.NOTICES[d.messageKind] then s.notice=true end
 end
 if F and F.isRace and F.started and me and me.valid and not me.pitlane and short and dry then s.used[short]=true end
 -- Gardé pour le stratège (src/strategist.lua), qui n'a pas l'horloge de la radio.
 s.ruleNow,s.usedNow,s.source=M.get(s,now)
end
function M.live(s,now)
 return s.value~=nil and s.changedAt~=nil and now-s.changedAt<=M.STALE and now>=s.changedAt
end
-- Règle et composés secs déjà roulés : ceux d'AdvancedIA (clé vivante), sinon ceux vus par l'app.
-- Renvoie rule (booléen), used ({court=true}), source ('key' ou 'app').
function M.get(s,now)
 if M.live(s,now) then return s.value.rule,s.value.used,'key' end
 return s.notice,s.used,'app'
end
-- Règle satisfaite (deux composés secs roulés, le monté compris).
function M.mixed(s,now,fittedShort)
 local _,used=M.get(s,now)
 return Compounds.mixed(used,fittedShort)
end
return M

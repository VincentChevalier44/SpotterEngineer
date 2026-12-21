-- Phrases de la radio : suite de clips du catalogue et de nombres, rendue en chemins de fichiers (si tous existent) et
-- en texte (toujours, pour la radio de l'overlay). Module pur : la liste des fichiers présents est donnée par le port.
--   parts : { 'gapAhead', {n=1.24,dec=1,unit='s'} }  ->  « Écart devant : 1,2 seconde » (deux clips)
--           { {pos=7}, 'posReach' }                      ->  « Tu es P7. Il est à portée… » (deux clips)
-- La phrase est d'abord développée en atomes (clips, nombres entiers, virgule, durées groupées, positions, textes
-- écrits seulement) ; les chemins et le texte viennent des mêmes atomes : ce qui est écrit est ce qui est dit.
local Catalog=require('src/catalog')
local Voice=require('src/voice')
local M={}
-- voice : file de la radio ; files : ensemble des chemins relatifs présents (« FR/01_vert.wav ») ; root : dossier vox.
-- Le signal d'ouverture (s.chirp) est réglé par l'app (réglage « Signal radio »).
-- vary : formulations variées (réglage « Formulations variées », 1.3.0) ; random(n) : tirage de 1 à n (remplacé dans les
-- tests) ; lastPick : dernière variante dite de chaque groupe.
function M.new(voice,files,root,lang)
 return {voice=voice,files=files or {},root=root or '',lang=Catalog.has(lang) and lang or 'EN',chirp=nil,vary=M.varyDefault~=false,lastPick={},
  random=math.random,pickList={}}
end
-- Variante d'un clip (1.3.0, src/catalog.lua : groupes et tons) : une du ton demandé (sans ton : neutre ou calme ; aucune
-- du ton demandé : les neutres), dont le fichier existe, jamais la dernière dite du groupe s'il y en a une autre.
-- Formulations variées coupées, ou clip sans variante : le clip lui-même.
function M.pick(s,id,tone)
 local g=Catalog.groups[id]
 if not g or s.vary==false then return id end
 local want=tone or 'neutral'
 local list=s.pickList
 local function fill(match)
  for k=#list,1,-1 do list[k]=nil end
  for _,v in ipairs(g) do
   local c=Catalog.clips[v]
   if match(c.tone) and (s.files[s.lang..'/'..c[s.lang]] or not next(s.files)) then list[#list+1]=v end
  end
 end
 -- Un ton demandé garde aussi les variantes neutres (relecture du 15/11/2026 : sinon la formulation neutre de base ne
 -- jouait plus jamais dès qu'un ton était passé, « position gagnée » par exemple) ; sans ton : neutres et calmes. Aucune
-- variante présente : le clip lui-même.
 fill(function(x) return x==want or x=='neutral' or want=='neutral' and x=='calm' end)
 if #list==0 then return id end
 local last=s.lastPick[id]
 if #list>1 and last then for k=1,#list do if list[k]==last then table.remove(list,k); break end end end
 local pick=list[#list>1 and math.max(1,math.min(#list,s.random(#list))) or 1]
 s.lastPick[id]=pick
 return pick
end
-- Sens d'une annonce (clips de base et valeurs, avant le choix des variantes) : une même annonce dite autrement reste une
-- redite (src/voice.lua, repeatGap). Valeur arrondie comme elle est dite : « moins 0,4 tour » calculé 0,43 puis 0,41
-- est la même annonce.
local FORMATS={[0]='%.0f','%.1f','%.2f','%.3f'}
local function shown(p)
 local n=tonumber(p.n)
 if not n or n~=n then return tostring(p.n) end
 return string.format(FORMATS[p.dec or 0] or '%.3f',n)
end
local function meaning(parts)
 local out={}
 for k=1,#parts do
  local p=parts[k]
  if type(p)=='string' then out[#out+1]=p
  elseif type(p)=='table' then out[#out+1]=p.pos and ('P'..p.pos) or p.n and shown(p) or p.text or '' end
 end
 return table.concat(out,' ')
end
-- Ton d'un clip du catalogue (neutral sans précision).
function M.toneOf(id) local c=Catalog.clips[id]; return c and c.tone or 'neutral' end
-- Annonce d'un rôle à partir du contexte d'une image (ctx.say, ctx.real) : une seule définition pour tous les modules.
function M.as(role) return function(ctx,key,prio,parts,opts) return M.say(ctx.say,role,key,prio,parts,ctx.real,opts) end end
-- Langue sans pack installé (pack retiré, réglage d'une autre installation) : l'anglais.
function M.setLanguage(s,lang) s.lang=Catalog.has(lang) and lang or 'EN' end
function M.mark(s) return Catalog.rule(s.lang,'decimal') end
-- Précision écrite seulement (Catalog.notes), dans la langue de la radio.
function M.note(s,id,...) local n=Catalog.notes[id]; return string.format(n[s.lang] or n.EN,...) end
-- Accord de l'unité avec la valeur dite (règle singular de la langue) : sous 2 (lt2, français : « 1,5 tour »), pour 1
-- seulement (one, anglais).
local function singular(lang,v) if Catalog.rule(lang,'singular')=='lt2' then return v<2 end return v==1 end
-- Unités accordées (clip au pluriel -> clip au singulier) quand elles suivent un nombre.
local SINGULAR={laps='lapOne',seconds='secondOne',placesGained='placeGained',placesLost='placeLost',overtakes='overtakeOne'}
local UNIT={minutes=true}
for plural,one in pairs(SINGULAR) do UNIT[plural]=true; UNIT[one]=true end
-- Même accord pour les durées lues chiffre par chiffre et les autres quantités.
local function appendUnit(out,lang,value,plural)
 local unit=singular(lang,value) and SINGULAR[plural] or plural
 local prev=out[#out]
 if value==1 and type(prev)=='table' and prev.int==1 and not prev.digit and Catalog.oneWord(lang,unit) then
  prev.one=unit
 end
 out[#out+1]=unit
end
-- Nombre en atomes : signe, entier (0 à Catalog.maxSpoken ; au-delà de Catalog.maxNumber, dit avec le clip « cent »,
-- voir hundreds ; plus grand : écrit seulement), virgule et chiffres des décimales (zéros de fin retirés : « 1 », jamais
-- « 1,0 »). Renvoie la valeur dite.
local function numberParts(out,value,dec)
 local negative=value<0; value=math.abs(value)
 dec=dec or 0
 local scale=10^dec
 local rounded=math.floor(value*scale+0.5)
 local whole=math.floor(rounded/scale)
 local frac=rounded-whole*scale
 if negative and rounded>0 then out[#out+1]='minus' end
 out[#out+1]={int=whole}
 if dec>0 and frac>0 then
  out[#out+1]='point'
  local digits=string.format('%0'..dec..'d',frac):gsub('0+$','')
  for ch in digits:gmatch('%d') do out[#out+1]={int=tonumber(ch),digit=true} end
 end
 return rounded/scale
end
-- Durée en secondes ({n, dec, unit='s'}) : jusqu'à Catalog.maxTenths dixièmes, nombre et unité en un seul clip
-- (« 9,3 secondes », dixièmes arrondis ; « 1,5 seconde » au singulier en français) ; au-delà, arrondie à la seconde
-- (« 12 secondes »). Renvoie la valeur dite et les dixièmes (nil : pas de clip groupé).
local function secondsValue(value,dec)
 value=math.abs(value); dec=dec or 0
 if dec<=1 then
  local tenths=dec>=1 and math.floor(value*10+0.5) or math.floor(value+0.5)*10
  if tenths<=Catalog.maxTenths then return tenths/10,tenths end
 end
 return math.floor(value+0.5),nil
end
-- Atomes d'une phrase ; joined=false : durées lues chiffre par chiffre (clips groupés absents). Avec 2 décimales
-- demandées sous 10 s, la durée est toujours lue chiffre par chiffre.
function M.expand(s,parts,joined)
 local out={}
 local last=nil -- valeur du dernier nombre dit (accord de l'unité qui le suit)
 for k=1,#parts do
  local p=parts[k]
  if type(p)=='table' and p.n~=nil and p.unit=='s' then
   local v,tenths=secondsValue(p.n,p.dec)
   if tenths and joined~=false then out[#out+1]={sec=tenths}
   else
    if (p.dec or 0)>=2 and math.abs(p.n)<(Catalog.maxTenths+1)/10 then v=numberParts(out,math.abs(p.n),p.dec)
    else v=numberParts(out,v,tenths and 1 or 0) end
    appendUnit(out,s.lang,v,'seconds')
   end
   last=nil
  elseif type(p)=='table' and p.n~=nil then last=numberParts(out,p.n,p.dec)
  elseif type(p)=='string' and last and SINGULAR[p] then
   appendUnit(out,s.lang,last,p); last=nil
  else out[#out+1]=p; last=nil end
 end
 return out
end
local function relative(s,p)
 if type(p)=='table' then
  if p.one and s.files[s.lang..'/'..Catalog.oneFile(p.one)] then return s.lang..'/'..Catalog.oneFile(p.one) end
  if p.sec then return s.lang..'/'..Catalog.secondsFile(p.sec) end
  if p.pos then return p.pos>=1 and p.pos<=Catalog.maxPosition and s.lang..'/'..Catalog.positionFile(p.pos) or nil end
  if p.int then return p.int<=Catalog.maxNumber and s.lang..'/'..Catalog.numberFile(p.int) or nil end
  return nil
 end
 local c=Catalog.clips[p]
 return c and s.lang..'/'..c[s.lang] or nil
end
-- Voix féminine du spotter (src/catalog.lua) : pour une annonce qui n'est pas de l'ingénieur, la version de F/ quand
-- elle existe (clips communs, nombres, durées, positions) ; sinon le clip lui-même.
local function voiced(s,rel)
 if s.female then
  local f=rel:sub(1,3)..Catalog.femaleDir..rel:sub(4)
  if s.files[f] then return f end
 end
 return rel
end
-- Clips d'un entier de 100 à Catalog.maxSpoken, ajoutés à list, selon la règle hundred de la langue : count (anglais :
-- chiffre + « hundred » + reste), plain (français : « cent » seul de 100 à 199, sinon chiffre + « cent ») ou words
-- (clips propres : « cien », « ciento » + reste, « doscientos » + reste, voir Catalog.hundredFile) ; reste nul : rien de
-- plus. false s'il manque un clip. Le texte écrit reste le nombre en chiffres.
local function hundreds(s,n,list)
 if n>Catalog.maxSpoken or n~=math.floor(n) then return false end
 local h,rest=math.floor(n/100),n%100
 local mode=Catalog.rule(s.lang,'hundred')
 local word,count
 if mode=='words' then word=s.lang..'/'..Catalog.hundredFile(h,rest==0)
 else
  word=s.lang..'/'..Catalog.clips.hundred[s.lang]
  count=(h>1 or mode~='plain') and s.lang..'/'..Catalog.numberFile(h) or nil
 end
 local tail=rest>0 and s.lang..'/'..Catalog.numberFile(rest) or nil
 if not s.files[word] or count and not s.files[count] or tail and not s.files[tail] then return false end
 if count then list[#list+1]=s.root..'/'..voiced(s,count) end
 list[#list+1]=s.root..'/'..voiced(s,word)
 if tail then list[#list+1]=s.root..'/'..voiced(s,tail) end
 return true
end
-- Chemins des clips des atomes (textes écrits seulement ignorés), ou nil si l'un manque.
-- Un nombre peut occuper plusieurs clips. Repérer les mots du catalogue pendant l'expansion
-- pour ne jamais remplacer un chiffre par la prise du commentaire qui suit.
function M.paths(s,atoms,slots)
 local list={}
 for k=1,#atoms do
  local a=atoms[k]
  if type(a)=='table' and a.int and a.int>Catalog.maxNumber then
   if not hundreds(s,a.int,list) then return nil end
  elseif not (type(a)=='table' and a.text) then
   local rel=relative(s,a)
   if not rel or not s.files[rel] then return nil end
   if slots and type(a)=='string' then slots[k]=#list+1 end
   list[#list+1]=s.root..'/'..voiced(s,rel)
  end
 end
 return list
end
-- Majuscule en tête (ASCII ou lettre latine accentuée en UTF-8 : À à Þ).
local function capital(text)
 local a,b=text:byte(1,2)
 return a and (a>=65 and a<=90 or a==195 and b and b>=128 and b<=158) or false
end
-- Texte des atomes : nombres en chiffres (séparateur décimal de la langue), durées et positions comme leurs clips.
-- Une phrase du catalogue qui commence par une majuscule après un clip, un nombre ou une position sans ponctuation de
-- fin reçoit un point (« 1,2 seconde. Tu reviens. ») ; jamais après un texte écrit seulement (nom d'un pilote).
local function textOf(s,atoms)
 local words={}
 local open=false   -- dernier mot : nombre en cours (virgule et chiffres collés)
 local spoken=false -- dernier mot : clip, nombre ou position (pas un texte écrit seulement)
 local function add(word,isSpoken,unit)
  -- Les noms allemands prennent une majuscule, y compris les unités après un nombre.
  if spoken and not (open and unit) and capital(word) and #words>0 and not words[#words]:find('[%.!?:;]$') then words[#words]=words[#words]..'.' end
  words[#words+1]=word; spoken=isSpoken; open=false
 end
 for k=1,#atoms do
  local a=atoms[k]
  if a=='point' then words[#words]=(words[#words] or '0')..M.mark(s); open=true
  elseif type(a)=='table' and a.int then
   if open and a.digit then words[#words]=words[#words]..a.int else add(tostring(a.int),true); open=true end
  elseif type(a)=='table' and a.sec then add(M.secondsText(s.lang,a.sec/10,a.sec%10~=0 and 1 or 0),true)
  elseif type(a)=='table' and a.pos then add(Catalog.positionText(s.lang,a.pos),true)
  elseif type(a)=='table' and a.text then add(a.text,false)
  else
   local c=Catalog.clips[a]
   if c then add(c['text'..s.lang] or c.textEN,true,UNIT[a]) end
  end
 end
 -- Espace retirée devant un point ou une virgule seulement (« : » garde l'espace de la typographie française).
 return (table.concat(words,' '):gsub(' ([%.,])','%1'))
end
function M.text(s,parts) return textOf(s,M.expand(s,parts)) end
-- Durée écrite, comme le clip (« 1,5 seconde », « 9,3 secondes », « 1 second », « 0.8 seconds »).
function M.secondsText(lang,v,dec)
 local num=string.format('%.'..dec..'f',v)
 local mark=Catalog.rule(lang,'decimal')
 if mark~='.' then num=num:gsub('%.',function() return mark end) end
 return num..' '..Catalog.rule(lang,singular(lang,v) and 'second' or 'seconds')
end
local function raceTake(s,takes)
 local n=s.vary~=false and (takes.last or 0)+1 or 1
 if not takes[n] then n=1 end
 takes.last=n
 return takes[n]
end
-- L'écart et son unité restent ensemble. Chaque commentaire suivant une mesure
-- constitue une phrase autonome, y compris entre l'écart devant et celui derrière.
local GAP_COMMENTS={closing=true,escaping=true,gapStable=true,hesClosing=true,pullingAway=true}
local function raceClips(s,role,atoms,clips,slots)
 local bank=s.race
 local byID=bank and bank.lang==s.lang and bank[role]
 if not byID or not next(byID) then return end
 local first,last=1,#atoms
 local verdict=atoms[last]
 if atoms[1]=='gapAhead' or atoms[1]=='gapBehind' then
  for i=2,last do
   local part=atoms[i]
   local takes=byID[part]
   if takes and takes[1] and GAP_COMMENTS[Catalog.clips[part].of or part] then
    clips[slots[i]]=raceTake(s,takes)
   end
  end
  return
 elseif type(verdict)=='string' and verdict:match('^debrief') then
  first=last
 elseif atoms[1]=='liftCoast' and atoms[2]=='fuelTarget' then
  last=1 -- Consigne autonome avant la cible chiffrée.
 end
 -- Une position est un clip autonome du pack, même au milieu de « dernier tour, P3, défends ».
 -- Pour le reste, toute la consigne doit être disponible avant de choisir la moindre prise.
 for i=first,last do
  local part=atoms[i]
  if type(part)=='table' then
   if not part.text and not part.pos then return end
  else
   local takes=byID[part]
   if not takes or not takes[1] then return end
  end
 end
 for i=first,last do
  local part=atoms[i]
  if type(part)=='string' then clips[slots[i]]=raceTake(s,byID[part]) end
 end
end
-- Annonce : role 'spotter' ou 'engineer', key (dédoublonnage), prio 1..5, parts, opts {ttl, cooldown, text, kind, once,
-- fresh, tone}. once : annonce d'un instant, jamais redite si une annonce plus urgente la coupe ; fresh : un état nouveau,
-- jamais écarté comme une redite (position). Une partie {text='…'} est écrite seulement (nom d'un pilote) : l'annonce
-- reste dite sans elle. tone : ton de la situation (calm, urgent, motivating, frustrated), qui choisit les variantes.
function M.say(s,role,key,prio,parts,now,opts)
 opts=opts or {}
 if M.strict then for k=1,#parts do local p=parts[k]; if type(p)=='string' and not Catalog.clips[p] then error('clip inconnu : '..p,2) end end end
 if M.strict and opts.tone and not Catalog.tones[opts.tone] then error('ton inconnu : '..tostring(opts.tone),2) end
 -- Tests : la voix de chaque clip suit son rôle (un clip du spotter seul jamais dit par l'ingénieur, un clip de
 -- l'ingénieur seul jamais dit par le spotter) ; sinon il faut le déclarer commun dans src/catalog.lua.
 if M.strict and (role=='engineer' or role=='spotter') then
  for k=1,#parts do
   local p=parts[k]
   if type(p)=='string' and Catalog.clips[p] then
    local base=Catalog.clips[p].of or p
    local own=Catalog.isSpotterOnly[p] or Catalog.isSpotterOnly[base]
    local shared=Catalog.isShared[p] or Catalog.isShared[base]
    if role=='engineer' and own and not shared then error('clip du spotter dit par l\'ingénieur : '..p,2) end
    if role=='spotter' and not own and not shared then error('clip de l\'ingénieur dit par le spotter : '..p,2) end
   end
  end
 end
 -- Refusée d'avance (radio ou rôle coupés, délai de la clé) : rien n'est préparé, la rotation des variantes n'avance pas.
 if s.voice and Voice.refused(s.voice,role,key,opts.cooldown,now) then return false end
 local sense=meaning(parts)
 local chosen=nil
 for k=1,#parts do
  local p=parts[k]
  if type(p)=='string' and Catalog.groups[p] then
   chosen=chosen or {}
   for j=1,#parts do chosen[j]=parts[j] end
   break
  end
 end
 if chosen then for k=1,#chosen do if type(chosen[k])=='string' then chosen[k]=M.pick(s,chosen[k],opts.tone) end end; parts=chosen end
 -- Clips groupés (« 9,3 secondes ») d'abord ; s'il en manque, la durée est lue chiffre par chiffre.
 local atoms=M.expand(s,parts)
 s.female=role~='engineer'
 local slots=s.race and {} or nil
 local clips=M.paths(s,atoms,slots)
 if not clips then
  local digits=M.expand(s,parts,false)
  clips=M.paths(s,digits,slots)
  if clips then atoms=digits end
 end
 -- s.prefix (Beta 2.0.0, radio de la voiture regardée, src/spectator.lua) : nom de la voiture et CAMÉRA devant le texte.
 if clips and slots then raceClips(s,role,atoms,clips,slots) end
 local text=opts.text or textOf(s,atoms)
 if s.prefix then text=s.prefix..text end
 return Voice.say(s.voice,{key=key,role=role,prio=prio,clips=clips,text=text,ttl=opts.ttl or Voice.TTL,
  cooldown=opts.cooldown or 0,kind=opts.kind,chirp=s.chirp,once=opts.once,fresh=opts.fresh,sense=sense,tone=opts.tone,
  -- Annonce de la voiture regardée (src/spectator.lua) : jamais gardée dans la mémoire du joueur au rechargement.
  cam=s.prefix~=nil,attack=opts.attack},now)
end
return M

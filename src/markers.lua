-- Marqueurs de vigilance d'AILineStudio (Beta 2.2.0, app facultative de la suite, choix du pilote du 30/11/2026) :
-- points posés par le pilote le long de la piste (sortie des stands, virage aveugle, rejoint, passage étroit, autre),
-- dits par le spotter à l'approche. Chaque marqueur une fois par séance, au premier passage où la radio est calme
-- (M.SPACING, M.BUSY : sinon au tour suivant ; compté dit une fois entendu) ; ensuite seulement quand
-- c'est utile : voiture qui sort des stands au même moment (sortie des stands), voiture arrêtée, en tête-à-queue ou à
-- contresens juste après (virage aveugle, passage étroit). Jamais pendant le départ ni le premier tour de course
-- (demande du pilote du 17/11/2026 : rien d'autre que le départ pendant le tour de formation), jamais pour la voiture
-- regardée. Module pur (lecture de la clé, du fichier et du circuit passées par ctx).
-- Contrat d'AILineStudio (docs/CONTRACTS.md §2 et §5, confirmé par sa session le 30/11/2026) :
--   clé ac.store « AILineStudio.markers » = v=1;key=<circuit>;serial=<n>;count=<n>;m=<pos>:<genre>,… (240 octets au
--   plus, 16 marqueurs au plus, triés par pos) ; pos : fraction de tour d'AC à 4 décimales, même grandeur que
--   car.splinePosition ; genre : pitexit, blind, merge, narrow, other ;
--   liste complète : Documents/Assetto Corsa/AILineStudio/markers/<circuit>.ini (UTF-8 sans BOM, CRLF, sections
--   [MARKER_n] avec POS, KIND, NOTE) ;
--   circuit : TrackFile.key d'AdvancedIA (track, ou track__layout ; [%w_-], 96 caractères au plus ; sinon rien publié) ;
--   canal ac.broadcastSharedEvent « VC_SUITE_SYNC_V1 » : type=hello (réponse type=ack), type=markers à chaque
--   publication.
local U=require('src/util')
local Position=require('src/position')
local Hazards=require('src/hazards')
local Link=require('src/link')
local Say=require('src/say')
local M={}
local say=Say.as('spotter')
M.KEY='AILineStudio.markers'
M.EVENT='VC_SUITE_SYNC_V1'
-- Clip de chaque genre ; un genre inconnu (version à venir d'AILineStudio) est dit comme « other ».
M.CLIPS={pitexit='markPitExit',blind='markBlind',merge='markMerge',narrow='markNarrow',other='markOther'}
-- READ : délai entre deux lectures de la clé (s) ; MAX : marqueurs gardés ; NOTE : longueur de la note écrite.
M.READ=1
M.MAX=64
M.NOTE=40
-- Approche : marqueur dit quand il est à moins de LEAD s (à la vitesse du joueur), au moins à NEAR m, jamais plus loin
-- que RANGE m ni plus près que FROM m ; TTL : au plus ce délai pour le dire, et toujours 1,5 s avant d'y arriver (dit
-- après le passage, il ne sert plus à rien). SPEED : vitesse minimale du joueur (km/h). SAME : écart (m) sous lequel
-- deux marqueurs du même genre sont le même (la clé a 4 décimales, le fichier 5).
M.LEAD=6
M.NEAR=120
M.RANGE=450
M.FROM=40
M.TTL=4
M.SPEED=40
M.SAME=40
-- SPACING : délai minimal (s) entre deux premiers passages (un circuit chargé de marqueurs est réparti sur plusieurs
-- tours, jamais une rafale au premier ; au plus 3 par minute, sous le plafond de 4 annonces du spotter par minute) ; HEARD : délai (s) pour qu'un premier passage soit entendu (dit jusqu'au bout,
-- v.done de src/voice.lua), sinon il est redit au passage suivant (coupé ou périmé derrière une annonce plus urgente).
M.SPACING=20
M.HEARD=30
-- BUSY : annonces du spotter (priorité 3 et plus, dites ou en file) dans la dernière minute à partir desquelles un premier
-- passage attend le tour suivant (plafond de 4 par minute du test radio_budget, jamais dépassé à cause des marqueurs).
M.BUSY=1
-- Sortie des stands utile : voiture dans la voie des stands, à moins de PIT_BACK m avant le marqueur, qui l'atteint à
-- PIT_ETA s près du joueur (au-dessus de PIT_SPEED km/h). Après un virage aveugle ou un passage étroit : danger à
-- moins de AFTER m après le marqueur.
M.PIT_BACK=400
M.PIT_ETA=3
M.PIT_SPEED=15
M.AFTER=300
local KNOWN={pitexit=true,blind=true,merge=true,narrow=true,other=true}
local function kindOf(k) return KNOWN[k] and k or 'other' end
local function pos01(v)
 local p=tonumber(v)
 if not p or p~=p or p<0 or p>1 then return nil end
 return p>=1 and 0 or p
end
-- Clé ac.store : {key, serial, count, list={{pos,kind}}} ou nil (version inconnue, texte illisible).
function M.parse(text)
 if type(text)~='string' or text=='' then return nil end
 local f={}
 for part in text:gmatch('[^;]+') do
  local k,v=part:match('^%s*([%w_]+)%s*=(.*)$')
  if k then f[k]=v end
 end
 if f.v~='1' or type(f.key)~='string' or f.key=='' then return nil end
 local out={key=f.key,serial=tonumber(f.serial) or 0,count=math.max(0,math.floor(tonumber(f.count) or 0)),list={}}
 for item in (f.m or ''):gmatch('[^,]+') do
  local p,k=item:match('^%s*([%d%.]+)%s*:%s*([%w_]+)%s*$')
  p=pos01(p)
  if p and #out.list<M.MAX then out.list[#out.list+1]={pos=p,kind=kindOf(k)} end
 end
 return out
end
-- Fichier de la liste complète : liste {{pos,kind,note}} triée par pos (sections sans POS lisible écartées).
function M.parseFile(text)
 if type(text)~='string' then return nil end
 if text:sub(1,3)=='\239\187\191' then text=text:sub(4) end
 local list,cur={},nil
 local function close()
  if cur and cur.pos and #list<M.MAX then list[#list+1]={pos=cur.pos,kind=kindOf(cur.kind),note=cur.note} end
  cur=nil
 end
 for raw in text:gmatch('[^\r\n]+') do
  local line=raw:match('^%s*(.-)%s*$')
  if line:sub(1,1)=='[' then
   close()
   if line:match('^%[MARKER_%d+%]$') then cur={} end
  elseif cur and line~='' and line:sub(1,1)~=';' then
   local k,v=line:match('^([%w_]+)%s*=%s*(.-)$')
   if k=='POS' then cur.pos=pos01(v)
   elseif k=='KIND' then cur.kind=v
   elseif k=='NOTE' then
    v=v:gsub('[%c]',' '):match('^%s*(.-)%s*$')
    if v~='' then
     -- Coupée à M.NOTE caractères, jamais au milieu d'un caractère UTF-8.
     if #v>M.NOTE then v=v:sub(1,M.NOTE); while #v>0 and v:byte(#v)>=128 and v:byte(#v)<192 do v=v:sub(1,-2) end; if #v>0 and v:byte(#v)>=192 then v=v:sub(1,-2) end; v=v..'…' end
     cur.note=v
    end
   end
  end
 end
 close()
 table.sort(list,function(a,b) return a.pos<b.pos end)
 return list
end
-- Manifeste d'AILineStudio installé : NAME=AILineStudio, ou NAME=WHK AI LineStudio depuis sa 2.0 (WHK_AILineStudio).
M.NAMES={['AILineStudio']=true,['WHK AI LineStudio']=true}
function M.installed(text)
 if type(text)~='string' then return false end
 for line in text:gmatch('[^\r\n]+') do
  local name=line:match('^%s*NAME%s*=%s*(.-)%s*$')
  if name and M.NAMES[name] then return true end
 end
 return false
end
-- Message du canal de la suite : champs (v, type, from…) ou nil.
function M.message(data)
 if type(data)~='string' then return nil end
 local f={}
 for part in data:gmatch('[^;]+') do
  local k,v=part:match('^%s*([%w_]+)%s*=(.*)$')
  if k then f[k]=v end
 end
 if f.v~='1' or not f.type then return nil end
 return f
end
-- Réponse au hello (contrat §2) : version du manifeste telle qu'écrite (« Beta 2.2.0 », comme AILineStudio et
-- SuperHUD), sans « ; », « = » ni caractère de contrôle.
function M.ack(version)
 local v=tostring(version or '?'):gsub('[;=%c]',''):match('^%s*(.-)%s*$')
 return 'v=1;type=ack;from=SpotterEngineer;release='..(v~='' and v or '?')
end
function M.new() return {readAt=-1e9,text=nil,key=nil,serial=nil,fileSerial=nil,list={},said={},pending={},st={},dirty=false,ackAt=-1e9,lastAt=-1e9} end
-- Nouvelle séance : chaque marqueur redevient « jamais dit » ; la clé est relue tout de suite.
function M.reset(m)
 m.said={}; m.pending={}; m.st={}; m.text=nil; m.readAt=-1e9; m.lastAt=-1e9
 m.key=nil; m.serial=nil; m.list={}; m.dirty=false
 m.fileSerial=nil; m.fileKey=nil; m.fileList=nil
end
-- Message reçu sur le canal de la suite. Renvoie le texte de l'ack à envoyer, ou nil.
function M.onMessage(m,data,now,version)
 local f=M.message(data)
 if not f or f.from=='SpotterEngineer' then return nil end
 if f.type=='markers' then m.dirty=true; return nil end
 if f.type=='hello' and now-m.ackAt>=2 then m.ackAt=now; return M.ack(version) end
 return nil
end
-- Lecture de la clé (toutes les M.READ s, ou tout de suite après un message « markers ») ; ctx.recall(clé),
-- ctx.trackKey (clé du circuit chargé ou nil), ctx.markersFile(clé) : texte du fichier ou nil.
function M.read(m,ctx,now)
 if not m.dirty and now>=m.readAt and now-m.readAt<M.READ then return end
 m.dirty=false; m.readAt=now
 local text=ctx.recall and ctx.recall(M.KEY) or nil
 if type(text)~='string' then text=nil end
 if text==m.text then return end
 m.text=text
 local p=M.parse(text)
 local list={}
 if p and ctx.trackKey and p.key==ctx.trackKey then
  list=p.list
  -- Fichier de la liste complète, lu une fois par publication (serial) : notes, et marqueurs au-delà de ceux de la
  -- clé. Pris seulement s'il a au moins autant de marqueurs que la clé (fichier en retard d'une publication : la clé).
  if m.fileSerial~=p.serial or m.fileKey~=p.key then
   m.fileSerial=p.serial; m.fileKey=p.key
   local okF,ftext=pcall(function() return ctx.markersFile and ctx.markersFile(p.key) end)
   m.fileList=okF and M.parseFile(ftext) or nil
  end
  if m.fileList and #m.fileList>0 and #m.fileList>=#p.list then list=m.fileList end
 end
 if #list~=#m.list then m.st={} else
  for k=1,#list do if list[k].pos~=m.list[k].pos or list[k].kind~=m.list[k].kind then m.st={}; break end end
 end
 m.list=list; m.key=p and p.key or nil; m.serial=p and p.serial or nil
 if ctx.journal and p and p.key==ctx.trackKey then ctx.journal(string.format('AILineStudio : %d marqueurs (série %s)',#list,tostring(p.serial))) end
end
-- Déjà dit dans cette séance, ou en attente d'être entendu (même genre, à moins de M.SAME m).
local function near(list,mk,length)
 for k=1,#list do
  local s=list[k]
  if s.kind==mk.kind and math.abs(U.wrap(s.pos-mk.pos))*length<M.SAME then return true end
 end
 return false
end
local function saidBefore(m,mk,length) return near(m.said,mk,length) or near(m.pending,mk,length) end
-- Spotter déjà chargé : annonces de priorité 3 et plus dites dans la dernière minute (journal de la radio) ou en file.
local function busy(ctx)
 local v=ctx.voice
 if not v then return false end
 local n=0
 for _,e in ipairs(v.log or {}) do if e.spoken and e.role=='spotter' and (e.prio or 5)>=3 and ctx.real-(e.at or -1e9)<60 and ctx.real>=(e.at or 0) then n=n+1 end end
 for _,q in ipairs(v.queue or {}) do if q.role=='spotter' and (q.prio or 5)>=3 then n=n+1 end end
 return n>=M.BUSY
end
-- Premiers passages en attente : entendus (v.done de leur clé depuis l'envoi) : dits pour la séance ; pas entendus
-- dans les M.HEARD s : oubliés (redits au passage suivant).
local function settle(m,ctx)
 local done=ctx.voice and ctx.voice.done
 for k=#m.pending,1,-1 do
  local p=m.pending[k]
  local at=done and done[p.key]
  if not done or at and at>=p.at then m.said[#m.said+1]={kind=p.kind,pos=p.pos}; table.remove(m.pending,k)
  elseif ctx.real-p.at>M.HEARD or ctx.real<p.at then table.remove(m.pending,k) end
 end
end
-- Distance (m) d'un point de la piste devant une position (pos et spline : fractions de tour).
local function dist(from,to,length,open)
 if open then return (to-from)*length end
 return U.wrap(to-from)*length
end
-- Voiture qui sort des stands et atteint le marqueur avec le joueur.
local function pitCar(ctx,mk,eta,length)
 local F=ctx.F
 for i=0,F.count-1 do
  local c=F.cars[i]
  if i~=F.player and c and c.valid and c.pitlane and (c.kmh or 0)>M.PIT_SPEED then
   local back=dist(c.spline,mk.pos,length,F.open)
   if back>=0 and back<=M.PIT_BACK and math.abs(back/(c.kmh/3.6)-eta)<=M.PIT_ETA then return i end
  end
 end
 return nil
end
-- Danger juste après le marqueur (voiture arrêtée, en tête-à-queue, à contresens : règle de src/hazards.lua).
local function hazardAfter(ctx,mk,length)
 local F=ctx.F; local d=ctx.link and ctx.link.d
 for i=0,F.count-1 do
  local c=F.cars[i]
  if i~=F.player and c and c.valid and not c.pitlane then
   local after=dist(mk.pos,c.spline,length,F.open)
   if after>=0 and after<=M.AFTER then
    local lc=Link.car(ctx.link,i)
    if not (lc and lc.safety) and Hazards.kind(c,lc,d) then return i end
   end
  end
 end
 return nil
end
-- Une image : chaque marqueur entré dans sa fenêtre d'approche est dit (premier passage) ou, s'il l'a déjà été, dit
-- seulement quand c'est utile.
function M.step(m,ctx)
 local F=ctx.F; local me=F.cars and F.cars[F.player]
 settle(m,ctx)
 if #m.list==0 then return end
 local length=math.max(U.MIN_TRACK,F.trackLength or 0)
 local d=ctx.link and ctx.link.d
 local quiet=not me or not me.valid or me.pitlane or (me.kmh or 0)<M.SPEED or not F.started
  or ctx.emergency and ctx.emergency.stranded
 -- Joueur qui recule sur le tour (tête-à-queue, demi-tour) : rien.
 local tc=ctx.timing and ctx.timing.cars and ctx.timing.cars[F.player]
 if tc and (tc.ds or 0)<0 then quiet=true end
 if not quiet and F.isRace and (d and (d.red or Position.START_PHASE[d.standing]) or Position.raceLaps(F,me)<1) then quiet=true end
 local speed=me and math.max(1,(me.kmh or 0)/3.6) or 1
 local window=math.min(M.RANGE,math.max(M.NEAR,speed*M.LEAD))
 for k=1,#m.list do
  local mk=m.list[k]
  local st=m.st[k]; if not st then st={inside=false}; m.st[k]=st end
  local ahead=me and me.valid and dist(me.spline or 0,mk.pos,length,F.open) or -1
  local inside=ahead>=M.FROM and ahead<=window
  if inside and not st.inside and not quiet then
   local eta=ahead/speed
   local ttl=math.min(M.TTL,eta-1.5)
   if ttl>0.5 then
    local clip=M.CLIPS[mk.kind] or M.CLIPS.other
    local first=not saidBefore(m,mk,length)
    local parts,prio,why=nil,3,nil
    -- Premier passage trop près du précédent, ou spotter déjà chargé : gardé pour le tour suivant.
    if first then if (ctx.real-m.lastAt>=M.SPACING or ctx.real<m.lastAt) and not busy(ctx) then parts={clip}; why='premier passage' end
    elseif mk.kind=='pitexit' then
     local i=pitCar(ctx,mk,eta,length)
     if i then parts={'markPitExitCar'}; prio=2; why='voiture '..tostring(F.cars[i].name or i)..' dans les stands' end
    elseif mk.kind=='blind' or mk.kind=='narrow' then
     local i=hazardAfter(ctx,mk,length)
     if i then parts={clip}; prio=2; why='danger après : '..tostring(F.cars[i].name or i) end
    end
    if parts then
     if mk.note then parts[#parts+1]={text='('..mk.note..')'} end
     -- Une clé par marqueur : deux marqueurs proches ne se remplacent jamais dans la file de la radio.
     local key=string.format('marker:%s:%.4f',mk.kind,mk.pos)
     if say(ctx,key,prio,parts,{ttl=ttl,cooldown=2}) then
      if first then m.lastAt=ctx.real; m.pending[#m.pending+1]={kind=mk.kind,pos=mk.pos,key=key,at=ctx.real} end
      if ctx.journal then ctx.journal(string.format('marqueur AILineStudio : %s à %.0f m (%.1f s), %s',mk.kind,ahead,eta,why)) end
     end
    end
   end
  end
  st.inside=inside
 end
end
return M

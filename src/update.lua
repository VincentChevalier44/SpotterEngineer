-- Mise à jour de SpotterEngineer depuis GitHub : module repris d'AdvancedIA (les mentions « Beta 1.xx » ci-dessous sont
-- son historique). Vérification au lancement, empreinte SHA-256, sauvegarde, installation à l'arrêt, retour arrière.
-- En plus (SpotterEngineer dépend d'AdvancedIA) : le paquet n'est installé, et la version précédente n'est rétablie,
-- que si son pont (src/bridge_layout.lua, version) est celui d'AdvancedIA installé (M.compatible).
-- L'empreinte vient de la même publication que le paquet : elle garantit le transport, pas l'éditeur (aucune signature) ;
-- d'où l'adresse exacte exigée (M.release), l'installation sur clic seulement et jamais vers une version plus ancienne.
-- Logique pure, sans réseau ni fichiers. Le port
-- (src/remote.lua en jeu, une imitation dans les tests) fait les requêtes, l'empreinte, les copies et le redémarrage.
-- Tout le travail se fait hors du dossier de l'app (cfg/extension/state de CSP, jamais rechargé en direct) : paquet
-- extrait dans « next », copie des fichiers que la copie va remplacer dans « current », version précédente dans « backup ».
-- Chaque source garde la liste de ses fichiers : une source n'est utilisée que complète.
-- Ordre d'une installation : dernière version publiée -> empreinte puis paquet (taille et SHA-256) -> contenu du paquet
-- (chemins, fichiers indispensables, modules requis, version du manifeste) -> extraction dans « next », comparée au paquet
-- -> à l'arrêt seulement (le pilote reparti : copie reportée, nouveau clic) : copie des fichiers remplacés dans « current »
-- -> repère « installation en cours » relu -> copie dans le dossier de l'app, fichier par fichier remplacé d'un seul coup
-- (manifeste en dernier) -> « current » devient « backup » -> repère levé -> compte rendu -> démarrage surveillé -> IA
-- rendues à AC -> redémarrage de l'app. Une copie en échec remet aussitôt « current » en place.
-- Interrompue (plantage, coupure), la copie est reprise au lancement suivant, avant tout autre module (M.recover) :
-- décidée par le manifeste installé, deux essais au plus, jamais en boucle (redémarrage seulement repère levé). Une
-- version installée qui ne démarre pas deux fois de suite est défaite automatiquement (démarrage surveillé).
-- Contrat figé du haut de SpotterEngineer.lua (lu avant tout autre module, par toutes les versions à venir) : M.recover(port)
-- et son résultat {outcome, kind, from, to, file, failed, restart}, Remote.new(onRelease), port.ready, port.work,
-- port.restart, port.log, port.bootOk. Ne jamais changer ces noms ni leur sens.
-- Une copie interrompue peut laisser ce module et src/remote.lua de deux versions le temps d'un lancement : M.recover
-- n'appelle que les fonctions du port de la 1.1.0, et toute fonction du port ajoutée depuis est facultative ici
-- (has(port,…)) : sourceOver, sourceSetOver, sourceListed, step, et le rappel beforeCopy posé par le script principal.
-- Événements du journal (u.events) : textes prêts, versés au journal de session par le script principal.
-- Beta 1.37 : dossier de travail nettoyé (M.tidy) au lancement sans repère ni démarrage surveillé, et dès qu'une version
-- tout juste installée a démarré (port.bootOk, puis M.tidy) : aucun reste après une mise à jour réussie.
local M={}
M.repo='VincentChevalier44/SpotterEngineer'
M.api='https://api.github.com/repos/'..M.repo..'/releases/latest'
M.page='https://github.com/'..M.repo..'/releases'
M.download='https://github.com/'..M.repo..'/releases/download/'
M.prefix='apps/lua/SpotterEngineer/'
-- Paquets publiés : SpotterEngineer-<version>.zip et son empreinte (.sha256 ou .zip.sha256) ; versions écrites sans
-- préfixe (« 1.1.0 »).
M.assetPrefix='SpotterEngineer-'
M.required={'manifest.ini','SpotterEngineer.lua','src/update.lua','src/remote.lua','src/bridge_layout.lua'}
M.headers={['User-Agent']='SpotterEngineer',['Accept']='application/vnd.github+json'}
-- AdvancedIA, dont SpotterEngineer dépend : dossiers possibles (nouveau nom d'abord) et fichier du pont partagé.
M.companion={folders={'AdvancedIA','ACAdvancedIA'},layout='src/bridge_layout.lua',name='AdvancedIA'}
M.notesMax=40
M.lineMax=200
-- Borne lue par les versions déjà installées : un paquet plus gros ne s'installerait plus seul chez elles
-- (tools/package.py garde une marge).
M.sizeMax=16*1024*1024
M.eventsMax=32
M.checkGap=60
M.restartWait=10
M.recoverTries=2
M.bootTries=2
M.checkTimeout=45
M.downloadTimeout=180
-- Numéro de version : '1.1.0', 'v1.1.0', 'SpotterEngineer-1.1.0.zip', 'Beta 1.33' -> {1,1,0} / {1,33} ; nil sans numéro.
function M.version(text)
 if type(text)~='string' then return nil end
 local s=text:match('(%d+%.%d+[%.%d]*)') or text:match('(%d+)')
 if not s then return nil end
 local out={}; for n in s:gmatch('%d+') do out[#out+1]=tonumber(n) end
 return out
end
function M.label(text) local v=M.version(text); return v and table.concat(v,'.') or nil end
-- a plus récente que b (versions illisibles : jamais).
function M.newer(a,b)
 local x,y=M.version(a),M.version(b)
 if not x or not y then return false end
 for i=1,math.max(#x,#y) do local p,q=x[i] or 0,y[i] or 0; if p~=q then return p>q end end
 return false
end
local function str(v) return type(v)=='string' and v or nil end
local function starts(s,p) return type(s)=='string' and s:sub(1,#p)==p end
local function has(port,name) return type(port[name])=='function' end
-- Coupure d'un texte UTF-8 à n octets au plus, jamais au milieu d'un caractère.
function M.cut(text,n)
 if #text<=n then return text end
 local i=n
 while i>0 do local b=text:byte(i+1); if not b or b<0x80 or b>=0xC0 then break end; i=i-1 end
 return text:sub(1,i)
end
-- Notes de version : texte du changelog publié, balises Markdown simples retirées, lignes et longueur bornées.
function M.notes(body)
 local out={}
 if type(body)~='string' then return out end
 for raw in (body:gsub('\r','')..'\n'):gmatch('([^\n]*)\n') do
  local line=raw:gsub('^%s*#+%s*',''):gsub('%*%*',''):gsub('`',''):gsub('%s+$','')
  if #line>M.lineMax then line=M.cut(line,M.lineMax-3)..'...' end
  if line~='' or (#out>0 and out[#out]~='') then out[#out+1]=line end
  if #out>=M.notesMax then break end
 end
 while #out>0 and out[#out]=='' do out[#out]=nil end
 return out
end
-- Dernière version publiée (réponse de l'API GitHub décodée). Le paquet et son empreinte doivent porter le numéro de la
-- version et avoir exactement l'adresse de téléchargement de ce tag dans ce dépôt (ni autre dépôt, ni « /../ ») : aucune
-- autre adresse n'est suivie. Tag « v1.4.0 » : un numéro à point (« 2026 » ou « release-12 » battraient toute version),
-- écrit avec les seuls caractères qu'une adresse garde tels quels.
function M.release(data)
 if type(data)~='table' or data.draft==true or data.prerelease==true then return nil,'format' end
 local tag=str(data.tag_name)
 if not tag or not tag:find('^[%w%._%-]+$') or not tag:find('%d+%.%d+') then return nil,'format' end
 local version=M.label(tag)
 local zipName=M.assetPrefix..version..'.zip'
 local base=M.download..tag..'/'
 local r={version=version,tag=tag,notes=M.notes(data.body),published=str(data.published_at) and data.published_at:sub(1,10) or '',
  page=starts(data.html_url,M.page) and data.html_url or M.page}
 if type(data.assets)=='table' then
  for _,asset in ipairs(data.assets) do
   local name=type(asset)=='table' and str(asset.name); local url=type(asset)=='table' and str(asset.browser_download_url)
   if name and url==base..name then
    if name==zipName then r.zip={name=name,url=url,size=tonumber(asset.size) or 0}
    elseif name==zipName..'.sha256' or name==M.assetPrefix..version..'.sha256' then r.sha={name=name,url=url} end
   end
  end
 end
 if not r.zip or not r.sha then return nil,'format' end
 if r.zip.size<=0 or r.zip.size>M.sizeMax then return nil,'format' end
 return r
end
-- Fichier d'empreinte « <64 hexadécimaux>  <nom du paquet> » (sha256sum).
function M.digest(text,zipName)
 if type(text)~='string' then return nil end
 local hash,name=text:match('^%s*(%x+)%s+%*?([^%s]+)')
 if not hash or #hash~=64 or name~=zipName then return nil end
 return hash:lower()
end
-- Chemin relatif sûr sous Windows : sans « \ » ni « : », segments non vides, ni « . » ni « .. », jamais finis par un
-- point ou une espace (Windows les retire : « manifest.ini. » écraserait le manifeste), sans caractère de contrôle ni
-- interdit, jamais un nom réservé (CON, NUL, COM1…, CONIN$, CONOUT$, COM¹…, avec ou sans extension).
local reserved={con=true,prn=true,aux=true,nul=true,['conin$']=true,['conout$']=true}
for i=1,9 do reserved['com'..i]=true; reserved['lpt'..i]=true end
for _,digit in ipairs({'\194\185','\194\178','\194\179'}) do reserved['com'..digit]=true; reserved['lpt'..digit]=true end
-- Minuscules des seules lettres ASCII (string.lower suit la langue du système : octets UTF-8 changés sous cp1252).
local function lowerAscii(s) return (s:gsub('[A-Z]',function(c) return string.char(c:byte()+32) end)) end
function M.safeRel(rel)
 if type(rel)~='string' or rel=='' or rel:find('[\\:%c<>"|%?%*]') then return false end
 for segment in (rel..'/'):gmatch('([^/]*)/') do
  local last=segment:sub(-1)
  if segment=='' or last=='.' or last==' ' or reserved[lowerAscii((segment:match('^[^%.]*'):gsub(' +$','')))] then return false end
 end
 return true
end
-- Chemin d'une entrée du paquet, sous apps/lua/SpotterEngineer/ (une entrée de dossier finit par « / »).
-- Les langues installées séparément ont leur propre cycle de mise à jour.
function M.appFile(rel)
 if not M.safeRel(rel) then return false end
 local low=lowerAscii(rel)
 if low=='.files' or low=='.over' or low=='.checksums' or low=='lang' or starts(low,'lang/') then return false end
 return not starts(low,'vox/') or low=='vox/en' or starts(low,'vox/en/') or low=='vox/voice_clips.md'
end
local function safe(name,appOnly)
 if not starts(name,M.prefix) then return false end
 local rest=name:sub(#M.prefix+1)
 if rest:sub(-1)=='/' then rest=rest:sub(1,-2) end
 if rest=='' then return true end
 if appOnly then return M.appFile(rest) end
 return M.safeRel(rest)
end
-- Contenu du paquet : chemins sûrs, jamais deux entrées de même nom à la casse près (un seul fichier sous Windows), avec
-- les fichiers indispensables (dont le module de mise à jour lui-même : une version sans lui ne pourrait plus se mettre
-- à jour).
function M.content(entries,appOnly)
 if type(entries)~='table' or #entries==0 then return false end
 local seen,folded={},{}
 for _,name in ipairs(entries) do
  if not safe(name,appOnly) then return false end
  local key=name:lower()
  if folded[key] then return false end
  folded[key]=true; seen[name]=true
 end
 for _,file in ipairs(M.required) do if not seen[M.prefix..file] then return false end end
 return true
end
-- Fichiers du paquet (sans les entrées de dossier), chemins relatifs au dossier de l'app.
function M.files(entries)
 local out={}
 for _,name in ipairs(entries) do if name:sub(-1)~='/' and #name>#M.prefix then out[#out+1]=name:sub(#M.prefix+1) end end
 return out
end
-- Repérer les imports littéraux sans exécuter le paquet. Les exemples dans les
-- commentaires, les chaînes et les chaînes longues ne sont pas des dépendances.
function M.imports(text)
 local out={}
 if type(text)~='string' then return out end
 local candidate=text:find('require',1,true)
 local from,at,tail=1,1,''
 while candidate do
  local p=text:find("[\"'%[%-]",at)
  if not p then break end
  local ch=text:sub(p,p)
  local comment=ch=='-' and text:sub(p,p+1)=='--'
  local q=comment and p+2 or p
  local level=text:match('^%[(=*)%[',q)
  if not comment and not level and (ch=='-' or ch=='[') then at=p+1
  else
   local before=(tail..text:sub(math.max(from,p-100),p-1)):sub(-100)
   local literal
   if level then
    local start=q+2+#level
    local a,b=text:find(']'..level..']',start,true)
    if not a then break end
    if not comment then literal=text:sub(start,a-1) end
    at=b+1
   elseif comment then at=text:find('[\r\n]',q) or #text+1
   else
    at=p+1
    while at<=#text do
     local endAt=text:find('['..ch..'\\]',at)
     if not endAt then at=#text+1; break end
     if text:sub(endAt,endAt)==ch then literal=text:sub(p+1,endAt-1); at=endAt+1; break end
     at=endAt+2
    end
   end
   if literal and literal:match('^src[/.][%w%._/%-]+$') and
     (before:match('%f[%w_]require%s*%(?%s*$') or before:match('%f[%w_]pcall%s*%(%s*require%s*,%s*$')) then
    out[#out+1]=literal:gsub('%.','/')
   end
   tail=comment and before..' ' or ' '
   from=at
   -- La majorité des modules regroupent leurs imports en tête. Après une
   -- chaîne, on peut ignorer le reste du code dès qu'il ne reste aucun require.
   if not comment and at>candidate then candidate=text:find('require',at,true) end
  end
 end
 return out
end
-- Chaque dépendance interne doit être présente dans le paquet. Les scripts
-- sont ouverts par petits groupes pour ne pas bloquer une image de course.
local function importCheck(entries,read)
 local seen,scripts,at={},{},1
 for _,name in ipairs(entries) do
  seen[name]=true
  if name:sub(-4)=='.lua' then scripts[#scripts+1]=name end
 end
 return function(limit)
  local last=limit and math.min(#scripts,at+limit-1) or #scripts
  while at<=last do
   local name=scripts[at]
   local text=read(name)
   if type(text)~='string' then return false,name end
   for _,target in ipairs(M.imports(text)) do
    if not seen[M.prefix..target..'.lua'] then return false,target end
   end
   at=at+1
  end
  if at>#scripts then return true end
 end
end
function M.requires(entries,read) return importCheck(entries,read)() end

local function unmarked(text) return (text:gsub('^\239\187\191','')) end
function M.manifestVersion(text)
 if type(text)~='string' then return nil end
 return M.label(('\n'..unmarked(text)):match('\n[ \t]*VERSION[ \t]*=[ \t]*([^\r\n]+)'))
end
-- Moment de la copie finale (Beta 2.3.0, demande du pilote du 10/12/2026 : la mise à jour se lance de partout, la
-- copie fige le jeu plusieurs secondes et attend donc l'arrêt). true : tout de suite (pause, rediffusion, joueur qui ne
-- pilote pas : abandon ou IA au volant) ; 'still' : voiture du joueur arrêtée n'importe où (grille, stand, bord de
-- piste), copie après M.stopHold s d'arrêt continu (jamais au milieu d'un tête-à-queue) ; false : en roulant. frame :
-- image lue par src/port.lua (valid, paused, replay) ; player : sa voiture (valid, kmh, ai, retired). Une image ou une
-- voiture que CSP n'a pas pu lire (valid à false : valeurs de l'image d'avant) ne vaut jamais arrêt.
M.stopHold=2
function M.stopped(frame,player)
 if frame==nil or frame.valid==false then return false end
 if frame.paused==true or frame.replay==true then return true end
 if player==nil or player.valid==false then return false end
 if player.ai==true or player.retired==true then return true end
 return (tonumber(player.kmh) or 99)<1 and 'still' or false
end
-- Copie permise à cette image : arrêt immédiat, ou arrêt continu depuis M.stopHold s (u.stillSince, tenu par M.tick).
local function settled(u,stopped,now)
 if stopped==true then return true end
 return stopped=='still' and u.stillSince~=nil and now-u.stillSince>=M.stopHold
end
-- Version du pont écrite dans un src/bridge_layout.lua (L.version=N), ou nil.
function M.bridgeVersion(text)
 if type(text)~='string' then return nil end
 return tonumber(text:match('\nL%.version%s*=%s*(%d+)') or text:match('^L%.version%s*=%s*(%d+)'))
end
-- Clé d'un manifeste (en début de ligne), ou nil : REQUIRES_ADVANCEDIA, version d'AdvancedIA requise par un paquet.
function M.manifestKey(text,key)
 if type(text)~='string' then return nil end
 local v=('\n'..unmarked(text)):match('\n[ \t]*'..key..'[ \t]*=[ \t]*([^\r\n]+)')
 return v and v:gsub('%s+$','') or nil
end
-- Compatibilité d'une version de SpotterEngineer (texte de son src/bridge_layout.lua) avec AdvancedIA installé (texte du
-- sien, nil s'il est absent, '' s'il est installé sans pont) : true, ou false et la raison : 'aaiMissing' (AdvancedIA
-- absent), 'aaiOld' (pont d'AdvancedIA plus ancien, ou absent d'un AdvancedIA installé : « Mettez d'abord AdvancedIA à
-- jour »), 'aaiNewer' (pont d'AdvancedIA plus récent, inconnu de cette version), 'layout' (fichier du pont illisible).
function M.compatible(mine,theirs)
 local a=M.bridgeVersion(mine)
 if not a then return false,'layout' end
 if theirs==nil then return false,'aaiMissing' end
 if theirs=='' then return false,'aaiOld' end
 local b=M.bridgeVersion(theirs)
 if not b then return false,'layout' end
 if a>b then return false,'aaiOld' end
 if a<b then return false,'aaiNewer' end
 return true
end
-- Relecture du 21/12/2026 (REV-25) : version minimale d'AdvancedIA demandée par un manifeste (REQUIRES_ADVANCEDIA)
-- comparée à AdvancedIA installé (port.companionVersion, facultatif : port d'une version d'avant). Un AdvancedIA 2.0.0
-- passait pour un paquet qui demande la 2.0.2 dès que le pont était le même. Version requise ou installée illisible :
-- pas de refus (le pont seul décide, comme avant). Renvoie true, ou false et le détail.
local function minimumOk(port,manifest)
 if not has(port,'companionVersion') then return true end
 local need=M.manifestKey(manifest,'REQUIRES_ADVANCEDIA')
 local okRead,have=pcall(port.companionVersion)
 if not need or not okRead or type(have)~='string' then return true end
 if M.newer(need,have) then
  return false,'AdvancedIA '..tostring(M.label(need) or need)..' requis, '..have..' installe'
 end
 return true
end
-- Source gardée (next : paquet extrait ; backup ou current : version précédente) comparée à AdvancedIA installé, juste
-- avant de la copier, reprise au lancement comprise (AdvancedIA a pu changer de pont pendant l'attente ou avant la
-- relance) : pont, puis version minimale. Une sauvegarde ne garde que les fichiers qu'une copie a remplacés : sans pont
-- gardé, c'est celui de l'app ; un pont gardé mais illisible est refusé. Port sans ces fonctions : accepté, comme
-- avant. Renvoie true, ou false, la raison (M.compatible) et le détail.
local function sourceFits(port,source)
 if not has(port,'sourceText') or not has(port,'companionLayout') then return true end
 local layout=port.sourceText(source,M.companion.layout)
 if layout==nil and source~='next' then
  if has(port,'sourceListed') and port.sourceListed(source,M.companion.layout) then return false,'layout' end
  if not has(port,'appText') then return true end
  layout=port.appText(M.companion.layout)
 end
 local ok,why=M.compatible(layout,port.companionLayout())
 if not ok then return false,why end
 local fine,detail=minimumOk(port,port.sourceText(source,'manifest.ini'))
 if not fine then return false,'aaiOld',detail end
 return true
end

function M.new(installed)
 return {phase='idle',installed=installed,error='',status=0,detail='',release=nil,previous=nil,updated=nil,serial=0,
  after='',events={},gen=0,askedAt=-math.huge,startedAt=0,now=0,restartAt=nil,restartLate=false,brokenFile=nil,warning=nil,
  target=nil,refused=nil,published={}}
end
-- Événement du journal : niveau et texte ; les plus anciens sont oubliés au-delà de M.eventsMax non versés.
local function event(u,level,text)
 local list=u.events
 if #list>=M.eventsMax then table.remove(list,1) end
 list[#list+1]={level,text}
end
-- Événements à verser au journal, dans l'ordre ; la liste est vidée.
function M.take(u,out)
 local list=u.events
 for i=1,#list do out[#out+1]=list[i]; list[i]=nil end
 return out
end
-- « ready » (paquet prêt, copie à la prochaine image à l'arrêt) et « rollbackReady » occupent aussi la mise à jour.
local busy={checking=true,downloading=true,verifying=true,staging=true,saving=true,ready=true,rollbackReady=true,placing=true,restoring=true,restarting=true,broken=true}
function M.busy(u) return busy[u.phase]==true end
-- Annulation possible tant que rien n'est copié dans le dossier de l'app (partagé avec la fenêtre).
M.cancelable={downloading=true,verifying=true,staging=true,ready=true}
local failures={network='echec reseau',rate='GitHub refuse temporairement (limite de requetes)',format='version publiee illisible ou incomplete',
 integrity='paquet different de celui publie',content='contenu du paquet refuse',write='ecriture impossible',
 driving='refusee en conduite (disponible a l arret : voiture arretee ou pause)',
 aaiOld='refusee : mettez d abord AdvancedIA a jour (pont plus ancien que celui de cette version)',
 aaiNewer='refusee : AdvancedIA installe publie un pont plus recent, inconnu de cette version',
 aaiMissing='refusee : AdvancedIA introuvable (SpotterEngineer ne fonctionne qu avec lui)',
 layout='refusee : fichier du pont illisible'}
-- kept : la version installée n'a pas changé (dit au journal) ; detail : erreur de CSP ou fichier en cause.
local function fail(u,code,status,detail,kept)
 if u.discard then pcall(u.discard); u.discard=nil end
 u.phase='failed'; u.error=code; u.status=status or 0; u.detail=detail or ''; u.serial=u.serial+1; u.refused=nil
 local text='mise a jour: '..failures[code]..((status or 0)>0 and ' (statut '..status..')' or '')..((detail or '')~='' and ' : '..detail or '')
 event(u,code=='driving' and 'INFO' or 'WARN',text..(kept and ', version actuelle conservee' or ''))
end
-- Repère d'une copie en cours : « update A -> B » ou « rollback A -> B », puis « tries N » (essais de reprise).
local function parse(text)
 if type(text)~='string' then return nil end
 local kind,from,to=text:match('^(%a+) ([^\n]-) %-> ([^\n]+)')
 if kind~='update' and kind~='rollback' then return nil end
 return kind,from,to,tonumber(text:match('\ntries (%d+)')) or 0
end
M.parse=parse
-- Compte rendu de la dernière opération : « update A -> B », « rollback A -> B » ou « recovered A -> B » (version de départ
-- remise en place au lancement, version visée à refaire) ; « auto » à la fin d'un retour arrière automatique.
function M.parseReport(text)
 if type(text)~='string' then return nil end
 local kind,from,to=text:match('^(%a+) ([^\n]-) %-> ([^\n]+)')
 if kind~='update' and kind~='rollback' and kind~='recovered' then return nil end
 local auto=to:match('^(.-) auto$')
 return kind,from,auto or to,auto~=nil
end
-- Source de la version visée par une copie : paquet extrait (mise à jour) ou version précédente (retour arrière).
local targets={update='next',rollback='backup'}

-- Promotion refusée à l'installation (renommage et copie vérifiée en échec, src/remote.lua p.promote) : current/ garde,
-- complet, les fichiers que la mise à jour a remplacés (version de départ, .over = version installée) et backup/ n'est
-- pas à jour. Vrai pour un tel current/ par-dessus installed (want : sa version attendue ; nil : toute version plus
-- ancienne qu'installed ; jamais la copie d'un retour arrière, d'une version plus récente). Lu seulement avec
-- sourceOver (port d'avant ce repère : jamais).
-- backup/ posé par-dessus la version voulue (.over) : un ancien backup/ d'un retour arrière (posé par-dessus une autre
-- version) ne remet que les fichiers que celle-ci avait remplacés : jamais pris pour la version installée (relecture du
-- 16/11/2026, deuxième tour : version mêlée après un retour arrière automatique). Sans .over (copie d'avant ce repère,
-- ou port qui ne le lit pas) : accepté comme avant.
local function overOk(port,src,want)
 if not has(port,'sourceOver') then return true end
 local o=port.sourceOver(src)
 return o==nil or o==want
end
local function unpromoted(port,installed,want)
 if installed==nil or not has(port,'sourceOver') then return false end
 local v=port.sourceVersion('current')
 if v==nil or not M.newer(installed,v) or want~=nil and v~=want then return false end
 return port.sourceComplete('current') and port.sourceOver('current')==installed
end
-- Démarrage surveillé : une version installée par mise à jour qui n'a pas atteint sa première image deux lancements de
-- suite est défaite : les fichiers qu'elle a remplacés (version précédente gardée dans backup/) sont remis en place.
-- Promotion refusée à l'installation : current/ est promu d'abord (port.promote, de la 1.1.0), sinon copié tel quel
-- (reprise d'une copie coupée : voir M.recover). Renvoie le compte rendu, ou nil.
local function bootCheck(port,installed)
 local version,count,from=port.boot()
 if not version then return nil end
 if version~=installed then port.bootClear(); return nil end
 if count<M.bootTries then port.bootSet(version,from,count+1); return nil end
 port.bootClear()
 local result={kind='rollback',from=installed,to=from,file=port.markerFile(),auto=true}
 local function kept() return from~=nil and port.sourceVersion('backup')==from and port.sourceComplete('backup') and overOk(port,'backup',installed) end
 local source=kept() and 'backup' or nil
 if not source and from~=nil and unpromoted(port,installed,from) then
  port.promote('update')
  source=kept() and 'backup' or unpromoted(port,installed,from) and 'current' or nil
 end
 if not source then result.outcome='bootfailed'; return result end
 if not port.mark('rollback '..installed..' -> '..from) then result.outcome='failed'; result.failed='repere'; return result end
 local ok,failed=port.place(source)
 if not ok then result.outcome='failed'; result.failed=failed; return result end
 port.report('rollback '..installed..' -> '..from..' auto')
 if port.clearMarker() then result.outcome='autorollback'; result.restart=true else result.outcome='failed'; result.failed='repere' end
 return result
end
-- Au chargement, avant tout autre module (synchrone, sans moteur) : copie interrompue au lancement précédent reprise.
-- Manifeste installé à la version visée : terminée ; à la version de départ ou mêlée : la copie vers la version visée est
-- refaite si sa source est complète, sinon la version de départ est remise en place ; autre version (installée à la
-- main) : repère levé. Deux essais au plus : ensuite le repère est levé, l'abandon noté (failed.txt) et dit. Redémarrage
-- seulement quand le repère est bien effacé (jamais en boucle). Sans repère : démarrage surveillé. Renvoie le compte
-- rendu, ou nil.
function M.recover(port)
 local marker=port.marker()
 if not marker then return bootCheck(port,port.installedVersion()) end
 local kind,from,to,tries=parse(marker)
 if not kind then local gone=port.clearMarker(); return {outcome=gone and 'cleared' or 'failed',failed=not gone and 'repere' or nil,text=marker,file=port.markerFile()} end
 local installed=port.installedVersion()
 local result={kind=kind,from=from,to=to,file=port.markerFile()}
 if installed==to then
  port.promote(kind)
  if port.clearMarker() then
   port.report(kind..' '..from..' -> '..to); result.outcome='finished'
   -- Beta 1.36 : version installée par une copie finie ici, surveillée dès ce lancement (compté comme le premier).
   if kind=='update' then port.bootSet(to,from,1) else port.bootClear() end
  else result.outcome='failed'; result.failed='repere' end
  return result
 end
 if installed~=from and installed~=nil then
  local gone=port.clearMarker(); result.outcome=gone and 'cleared' or 'failed'; result.failed=not gone and 'repere' or nil; result.installed=installed; return result
 end
 if tries>=M.recoverTries then
  port.clearMarker(); port.failedNote(kind..' '..from..' -> '..to..'\ninstalled '..tostring(installed)); result.outcome='gaveup'; return result
 end
 -- Essai compté d'abord : un repère qui ne se réécrit pas (lecture seule) arrête là, sans copie ni redémarrage.
 if not port.mark(kind..' '..from..' -> '..to..'\ntries '..(tries+1)) then result.outcome='failed'; result.failed='repere'; return result end
 local source=targets[kind]
 -- Retour arrière automatique copié depuis current/ (promotion refusée, voir bootCheck) : repris de même.
 if kind=='rollback' and not (port.sourceVersion(source)==to and port.sourceComplete(source) and overOk(port,source,from)) and unpromoted(port,from,to) then source='current' end
 -- Relecture du 21/12/2026 (REV-25) : version visée refusée par AdvancedIA installé (pont passé de v2 à v3 avant la
 -- relance, ou AdvancedIA plus ancien que la version requise) : la version de départ est remise en place, si elle est
 -- complète ; sinon la copie est finie quand même (une version entière qui dit son incompatibilité vaut mieux que deux
 -- versions mêlées). Contrôle sans conclusion (pont illisible, AdvancedIA absent) : copie finie, comme avant.
 local usable=port.sourceVersion(source)==to and port.sourceComplete(source)
  and (kind~='rollback' or overOk(port,source,from))
 if usable and source~='current' then
  local fit,why,detail=sourceFits(port,source)
  local back=port.sourceVersion('current')==from and port.sourceComplete('current')
  if not fit and (why=='aaiOld' or why=='aaiNewer') and back then
   usable=false; result.refused=why; result.detail=detail
  end
 end
 if usable then
  local ok,failed=port.place(source)
  if ok then
   port.promote(kind)
   if port.clearMarker() then
    port.report(kind..' '..from..' -> '..to); result.outcome='completed'; result.restart=true
    -- Beta 1.36 : copie refaite au lancement, version surveillée à son premier démarrage (comme après un clic).
    if kind=='update' then port.bootSet(to,from,0) else port.bootClear() end
    return result
   end
   result.outcome='failed'; result.failed='repere'; return result
  end
  result.failed=failed
 end
 if port.sourceVersion('current')==from and port.sourceComplete('current') then
  local ok,failed=port.place('current')
  if ok then
   if port.clearMarker() then port.report('recovered '..from..' -> '..to); result.outcome='restored'; result.restart=true; return result end
   result.outcome='failed'; result.failed='repere'; return result
  end
  result.failed=failed or result.failed
 end
 result.outcome='failed'; return result
end
-- Texte du journal (de session et de CSP) d'une reprise faite au chargement.
local recoverTexts={
 finished=function(r) return 'INFO','mise a jour: copie reprise au lancement, '..(r.kind=='update' and 'installation' or 'retour arriere')..' termine ('..r.from..' -> '..r.to..')' end,
 restored=function(r) return 'WARN','mise a jour: copie interrompue ('..r.from..' -> '..r.to..'), '..r.from..' remise en place au lancement'
  ..(r.refused and ' (AdvancedIA installe incompatible avec la '..r.to..' : '..(failures[r.refused] or r.refused)..(r.detail and ', '..r.detail or '')..')' or '') end,
 autorollback=function(r) return 'WARN','mise a jour: la '..r.from..' n a pas demarre deux fois de suite, '..r.to..' remise en place automatiquement' end,
 bootfailed=function(r) return 'ERROR','mise a jour: la '..r.from..' n a pas demarre deux fois de suite et la version precedente est incomplete : reinstallez l app' end,
 cleared=function(r) return 'WARN','mise a jour: repere d une copie interrompue leve sans rien copier ('..(r.installed and 'version installee '..r.installed or 'repere illisible')..')' end,
 gaveup=function(r) return 'ERROR','mise a jour: reprise abandonnee apres '..M.recoverTries..' essais ('..(r.from or '?')..' -> '..(r.to or '?')..') : reinstallez l app ('..(r.file or '?')..')' end,
 failed=function(r) return 'ERROR','mise a jour: reprise impossible ('..(r.from or '?')..' -> '..(r.to or '?')..(r.failed and ', '..r.failed or '')..') : relancez le jeu ; si le probleme reste, reinstallez l app ('..(r.file or '?')..')' end}
recoverTexts.completed=recoverTexts.finished
function M.recoverText(r)
 local f=r and recoverTexts[r.outcome]
 if not f then return nil end
 return f(r)
end
-- Version précédente proposée au retour arrière : sauvegarde complète d'une autre version, et prise par-dessus la version
-- installée. La sauvegarde ne garde que les fichiers qu'une mise à jour a remplacés : posée sur une autre version
-- (installée à la main depuis), elle mêlerait deux versions. Le port le dit (sourceOver : version par-dessus laquelle
-- elle vaut, écrite avec elle). Sauvegarde d'avant ce repère (1.3.1 et plus anciennes) : gardée seulement quand le
-- compte rendu de ce lancement prouve que la mise à jour vient d'installer cette version depuis elle (proven : sa
-- version de départ) ; le repère est alors écrit. Sans preuve, rien n'est proposé.
-- Promotion refusée à l'installation (voir unpromoted) : current/ est promu (port.promote), puis backup/ relu ; jamais
-- avec un repère (copie à reprendre : M.recover seul y touche).
local function kept(u,port,proven)
 local backup=port.sourceVersion('backup')
 if not backup or backup==u.installed or not port.sourceComplete('backup') or not has(port,'sourceOver') then return nil end
 local over=port.sourceOver('backup')
 if over==nil and proven==backup then
  if has(port,'sourceSetOver') then port.sourceSetOver('backup',u.installed) end
  over=u.installed
 end
 return over==u.installed and backup or nil
end
local function previous(u,port,proven)
 local v=kept(u,port,proven)
 if v==nil and has(port,'promote') and port.marker()==nil and unpromoted(port,u.installed) then
  port.promote('update'); v=kept(u,port,proven)
 end
 return v
end
-- Au lancement : compte rendu de la reprise (M.recover) et de la dernière opération, version précédente proposée (voir
-- previous), abandon d'une reprise précédente rappelé tant que la même version reste installée.
function M.start(u,port,recovered)
 local note=port.failed()
 if note then
  local version=note:match('\ninstalled ([^\n]+)')
  if version==u.installed then u.warning=note:match('^[^\n]*'); event(u,'WARN','mise a jour: une reprise a echoue ('..u.warning..'), l app peut melanger deux versions : reinstallez-la')
  else port.clearFailed() end
 end
 if recovered then
  local level,text=M.recoverText(recovered)
  if text then event(u,level,text) end
  if recovered.outcome=='failed' or recovered.outcome=='gaveup' or recovered.outcome=='bootfailed' then u.phase='broken'; u.brokenFile=recovered.file; u.serial=u.serial+1 end
 end
 -- Fichiers copiés au chargement : redémarrage à la première image ; le compte rendu est lu au lancement suivant.
 if recovered and recovered.restart then
  u.phase='restarting'; u.after=recovered.kind=='rollback' and 'rollback' or 'update'; u.restartPending=true; u.serial=u.serial+1
  u.target=recovered.outcome=='restored' and recovered.from or recovered.to
  event(u,'INFO','mise a jour: redemarrage de l app pour charger une version complete')
  return
 end
 local kind,from,to,auto=port.takeReport()
 if kind then
  u.updated={kind=kind,from=from,to=to,auto=auto}; u.serial=u.serial+1
  event(u,'INFO',kind=='update' and 'mise a jour reussie: '..from..' -> '..to or kind=='rollback' and 'retour arriere termine'..(auto and ' (automatique)' or '')..': '..from..' -> '..to
   or 'installation interrompue rattrapee: '..from..' remise en place, '..to..' a refaire')
 end
 u.previous=previous(u,port,kind=='update' and to==u.installed and from or nil)
 M.tidy(u,port)
end
-- Nettoyage du dossier de travail (Beta 1.37) : seulement sans repère (aucune copie à reprendre) ni démarrage surveillé
-- (version précédente encore utile au retour automatique), jamais pendant une opération ni avec un paquet extrait gardé
-- pour un nouveau clic ; noté au journal s'il a effacé quelque chose.
-- Beta 2.3.0 : nil tant que le paquet extrait (next/, tout le paquet) s'efface encore par tranches (port.tidyStep) :
-- rappelé à l'image suivante (jamais 1768 fichiers effacés d'un bloc au redémarrage : 516 ms mesurés le 10/12/2026).
function M.tidy(u,port)
 if M.busy(u) or u.release and u.release.staged then return 0 end
 if not port.ready or type(port.tidy)~='function' or port.marker() or port.boot() then return 0 end
 if has(port,'tidyStep') and port.tidyStep() then return nil end
 local n=port.tidy() or 0
 if n>0 then event(u,'INFO',string.format('mise a jour: nettoyage (%d fichiers)',n)) end
 return n
end
-- Réponse encore attendue : aucune annulation ni nouvelle opération depuis la demande (jeton u.gen).
local function live(u,gen) return u.gen==gen end
-- Étape suivante à l'image suivante (port.defer, Beta 2.3.0 : la vérification se fait en roulant, jamais d'un bloc ;
-- 171 ms mesurés d'un bloc le 10/12/2026) ; sans port.defer (tests), tout de suite.
local function later(port,fn) if has(port,'defer') then port.defer(fn) else fn() end end
-- Vérification (une fois par lancement, ou au bouton : au plus une fois par M.checkGap s).
function M.check(u,port,now)
 if M.busy(u) or now-u.askedAt<M.checkGap then return false end
 u.askedAt=now; u.gen=u.gen+1; local gen=u.gen
 u.phase='checking'; u.error=''; u.status=0; u.detail=''
 port.get(M.api,M.headers,function(err,status,body)
  if not live(u,gen) or u.phase~='checking' then return end
  if err or not status then fail(u,'network',0,err); return end
  if status==404 then u.release=nil; u.phase='none'; u.serial=u.serial+1; event(u,'INFO','mise a jour: aucune version publiee sur GitHub'); return end
  if status==403 or status==429 then fail(u,'rate',status); return end
  if status~=200 then fail(u,'network',status); return end
  local r=M.release(port.json(body))
  if not r then fail(u,'format'); return end
  u.release=r; u.phase=M.fresh(u) and 'available' or 'current'; u.serial=u.serial+1
  event(u,'INFO',u.phase=='available' and 'mise a jour disponible: '..r.version..' (publiee le '..r.published..', '..r.zip.size..' octets)' or 'mise a jour: '..u.installed..' est la derniere version')
 end)
 return true
end
-- Annulation tant que rien n'est copié dans le dossier de l'app : les réponses suivantes sont ignorées (jeton u.gen).
function M.cancel(u)
 if not M.cancelable[u.phase] then return false end
 if u.discard then pcall(u.discard); u.discard=nil end
 u.gen=u.gen+1; u.phase='available'; u.serial=u.serial+1; event(u,'INFO','mise a jour: annulee avant toute copie')
 return true
end
-- Copie finale (à l'arrêt) : copie des fichiers remplacés, repère relu, copie, promotion de la sauvegarde, repère levé,
-- compte rendu, démarrage surveillé, redémarrage. Une copie en échec remet la version de départ en place aussitôt ; si cela
-- échoue aussi, état terminal (repère gardé : reprise au prochain lancement).
local function place(u,port,kind,to,now)
 u.phase='saving'
 -- Fichiers de l'app tenus ouverts (clips de voix préchargés) rendus avant la copie, si le script principal le propose.
 if has(port,'beforeCopy') then pcall(port.beforeCopy) end
 -- Version de départ lue dans le manifeste installé (celle que la reprise retrouvera).
 local from=port.installedVersion() or u.installed
 local saved,missing,kept=port.snapshot(targets[kind])
 if not saved then fail(u,'write',0,'sauvegarde : '..tostring(missing),true); return end
 u.phase='placing'
 local mark=kind..' '..from..' -> '..to
 local marked,armed=port.mark(mark,kind=='update' and to or nil,from)
 if not marked then fail(u,'write',0,'repere',true); return end
 -- Beta 2.3.1 : fichiers à écrire relevés par la copie des fichiers remplacés (même image) ; port d'avant : tous relus.
 local ok,failed,stats=port.place(targets[kind],type(kept)=='table' and type(kept.changed)=='table' and kept.changed or nil)
 if not ok then
  u.phase='restoring'
  local back,failed2=port.place('current')
  if back and port.clearMarker() then
   if armed==true then port.bootClear() end
   fail(u,'write',0,failed,true)
   return
  end
  u.phase='broken'; u.brokenFile=port.markerFile(); u.serial=u.serial+1
  event(u,'ERROR','mise a jour: copie de '..tostring(failed)..' impossible, puis remise en place impossible ('..tostring(failed2 or 'repere')..') : relancez le jeu')
  return
 end
 local promoted,why=port.promote(kind)
 if not promoted then event(u,'WARN','mise a jour: version precedente non gardee ('..tostring(why)..'), retour arriere indisponible pour l instant (reessaye au lancement suivant)') end
 if not port.clearMarker() then event(u,'WARN','mise a jour: repere non efface ('..tostring(port.markerFile())..'), termine au lancement suivant') end
 -- Beta 1.47 : compte rendu avec la version qui tournait (le repère et le démarrage surveillé gardent celle du
 -- disque, seule juge de la reprise) : après un cache de CSP périmé, « Beta 1.44 -> Beta 1.45 » et non
 -- « Beta 1.45 -> Beta 1.45 ».
 if not port.report(kind..' '..(kind=='update' and u.installed or from)..' -> '..to) then event(u,'WARN','mise a jour: compte rendu non ecrit') end
 if kind=='update' then
  -- Un ancien port ne renvoie pas le deuxième résultat de mark.
  if armed~=true and not port.bootSet(to,from,0) then event(u,'WARN','mise a jour: surveillance du redemarrage non enregistree') end
 else port.bootClear() end
 u.phase='restarting'; u.after=kind; u.target=to; u.restartAt=now; u.serial=u.serial+1
 event(u,'INFO',string.format('mise a jour: %s%s (%d fichiers compares, %d copies en %.0f ms ; %d fichiers gardes en %.0f ms), radio arretee, son de la voiture rendu et redemarrage de l app',
  to,kind=='update' and ' installee' or ' retablie',stats and stats.compared or 0,stats and stats.copied or 0,stats and stats.ms or 0,kept and kept.saved or 0,kept and kept.ms or 0))
 port.restart()
end
-- Pont d'un paquet (texte de son src/bridge_layout.lua, manifeste lu par manifest()) comparé à celui d'AdvancedIA
-- installé : jamais un spotter muet après une mise à jour. Refus : version d'AdvancedIA requise gardée (r.needs).
-- Relecture du 21/12/2026 (REV-25) : version minimale d'AdvancedIA du manifeste contrôlée aussi (refus « aaiOld »,
-- détail au journal).
local function fits(r,port,layout,manifest)
 local ok,why=M.compatible(layout,port.companionLayout())
 local detail
 if ok then
  local fine,text=minimumOk(port,manifest())
  if not fine then ok,why,detail=false,'aaiOld',text end
 end
 if not ok then r.needs=M.manifestKey(manifest(),'REQUIRES_ADVANCEDIA') end
 return ok,why,detail
end
-- Paquet extrait (next) contrôlé de même à l'image de la copie : AdvancedIA a pu se mettre à jour depuis l'extraction
-- (paquet gardé pour un nouveau clic).
local function stagedFits(u,port)
 if not has(port,'sourceText') or not has(port,'companionLayout') then return true end
 return fits(u.release,port,port.sourceText('next',M.companion.layout),function() return port.sourceText('next','manifest.ini') end)
end
-- Installation (un clic, de partout depuis la Beta 2.3.0) : paquet déjà extrait et intact repris tel quel ; sinon
-- téléchargement, contrôles et extraction, en roulant comme à l'arrêt ; la copie finale attend l'arrêt (M.tick).
function M.install(u,port,stopped)
 local r=u.release
 if M.busy(u) or not r or not M.fresh(u) then return false end
 u.gen=u.gen+1; local gen=u.gen
 u.error=''; u.detail=''; u.serial=u.serial+1; u.startedAt=u.now
 if r.staged and port.sourceVersion('next')==r.version and port.sourceComplete('next') then
  u.phase='ready'; event(u,'INFO','mise a jour: '..r.version..' deja telechargee et verifiee ; copie a l arret'); return true
 end
 r.staged=false
 u.phase='downloading'
 event(u,'INFO','mise a jour: telechargement de la '..r.version)
 local zipAsked=false
 port.get(r.sha.url,nil,function(err,status,text)
  if not live(u,gen) or u.phase~='downloading' or zipAsked then return end
  if err or status~=200 then fail(u,'network',status~=200 and status or 0,err,true); return end
  local expected=M.digest(text,r.zip.name)
  if not expected then fail(u,'format',0,'fichier d empreinte illisible',true); return end
  zipAsked=true
  port.get(r.zip.url,nil,function(err2,status2,data)
   if not live(u,gen) or u.phase~='downloading' then return end
   if err2 or status2~=200 or type(data)~='string' then fail(u,'network',status2~=200 and status2 or 0,err2,true); return end
   u.phase='verifying'
   if #data~=r.zip.size then fail(u,'integrity',0,'taille '..#data..' octets au lieu de '..r.zip.size,true); return end
   -- Une étape par image : empreinte, contenu, modules requis, pont, puis extraction (asynchrone).
   later(port,function()
    if not live(u,gen) then return end
    if port.sha256(data)~=expected then fail(u,'integrity',0,'empreinte SHA-256 differente',true); return end
    later(port,function()
     if not live(u,gen) or u.phase~='verifying' then return end
     local entries=port.entries(data)
     if not M.content(entries,true) or M.manifestVersion(port.entry(data,M.prefix..'manifest.ini'))~=r.version then fail(u,'content',0,nil,true); return end
     local check=importCheck(entries,function(name) return port.entry(data,name) end)
     local function verifyScripts()
      if not live(u,gen) or u.phase~='verifying' then return end
      local loads,module=check(has(port,'defer') and 2 or nil)
      if loads==nil then later(port,verifyScripts); return end
      if not loads then fail(u,'content',0,'module absent : '..module,true); return end
      later(port,function()
       if not live(u,gen) or u.phase~='verifying' then return end
       local ok,why,detail=fits(r,port,port.entry(data,M.prefix..M.companion.layout),function() return port.entry(data,M.prefix..'manifest.ini') end)
       if not ok then fail(u,why,0,detail,true); return end
       u.phase='staging'; u.discard=port.discard
       port.stage(data,M.files(entries),function(err3,verified)
        if not live(u,gen) or u.phase~='staging' then return end
        if err3 then fail(u,'write',0,'extraction : '..tostring(err3),true); return end
        if port.sourceVersion('next')~=r.version or (verified~=true and not port.sourceComplete('next')) or not port.sourceHas('next',M.required) then fail(u,'content',0,'paquet extrait incomplet',true); return end
        u.discard=nil; u.phase='ready'; r.staged=true; u.serial=u.serial+1
        event(u,'INFO','mise a jour: '..r.version..' prete, empreinte et contenu verifies ; copie a l arret')
       end)
      end)
     end
     later(port,verifyScripts)
    end)
   end)
  end)
 end)
 return true
end
-- Retour à la version précédente (« backup », seulement complète) : copie à l'image suivante si le pilote est toujours
-- à l'arrêt (hors du dessin de la fenêtre).
-- Même contrôle que la reprise (sourceFits) : pont, puis version minimale du manifeste gardé.
local function rollbackFits(port) return sourceFits(port,'backup') end
function M.rollback(u,port,stopped)
 if M.busy(u) or not u.previous then return false end
 if not stopped then fail(u,'driving'); u.refused='rollback'; return false end
 if previous(u,port)~=u.previous then fail(u,'write',0,'version precedente incomplete',true); return false end
 -- La version précédente peut attendre un autre pont qu'AdvancedIA installé : même contrôle qu'à l'installation. La
 -- sauvegarde ne garde que les fichiers que la mise à jour a remplacés : sans pont gardé, c'est celui de l'app ; un pont
 -- gardé mais illisible est refusé (jamais jugé sur celui de l'app).
 local ok,why,detail=rollbackFits(port)
 -- Refus d'un retour arrière : jamais publié comme une mise à jour incompatible (M.status).
 if not ok then fail(u,why,0,detail,true); u.refused='rollback'; return false end
 u.phase='rollbackReady'; u.serial=u.serial+1
 event(u,'INFO','mise a jour: retour a la '..u.previous..' demande')
 return true
end
-- À chaque image : copie finale dès l'arrêt (paquet prêt : il attend l'arrêt aussi longtemps qu'il le faut ; retour
-- arrière demandé : annulé si le pilote repart) ; vérification et téléchargement bornés dans le temps ; signalé si l'app
-- n'a pas redémarré.
function M.tick(u,port,stopped,now)
 u.now=now
 if stopped=='still' then u.stillSince=u.stillSince or now else u.stillSince=nil end
 if u.restartPending then u.restartPending=false; u.restartAt=now; port.restart(); return end
 -- Paquet extrait comparé au paquet par petites tranches (port.step) : jamais une longue image en piste.
 if (u.phase=='downloading' or u.phase=='verifying' or u.phase=='staging') and now-u.startedAt>M.downloadTimeout then
  u.gen=u.gen+1; fail(u,'network',0,'telechargement non termine en '..M.downloadTimeout..' s',true)
 end
 if u.phase=='staging' and has(port,'step') then port.step() end
 -- Vérification du paquet téléchargé : une étape par image (port.defer).
 if has(port,'runDeferred') then port.runDeferred() end
 local phase=u.phase
 if phase=='ready' then
  if settled(u,stopped,now) and u.release then
   if port.sourceVersion('next')~=u.release.version then
    u.release.staged=false; fail(u,'content',0,'version extraite differente',true); return
   end
   local ok,why,detail=stagedFits(u,port)
   if ok then place(u,port,'update',u.release.version,now) else fail(u,why,0,detail,true) end
  end
 elseif phase=='rollbackReady' then
  if settled(u,stopped,now) and u.previous then
   if previous(u,port)~=u.previous then fail(u,'write',0,'version precedente incomplete',true); return end
   local ok,why,detail=rollbackFits(port)
   if ok then place(u,port,'rollback',u.previous,now) else fail(u,why,0,detail,true); u.refused='rollback' end
  elseif not stopped then u.phase='idle'; u.serial=u.serial+1; event(u,'INFO','mise a jour: retour arriere annule (pilote reparti)') end
 elseif phase=='checking' and now-u.askedAt>M.checkTimeout then
  u.gen=u.gen+1; fail(u,'network',0,'pas de reponse de GitHub en '..M.checkTimeout..' s')
 elseif phase=='restarting' and not u.restartLate and u.restartAt and now-u.restartAt>M.restartWait then
  u.restartLate=true; u.serial=u.serial+1; event(u,'WARN','mise a jour: l app n a pas redemarre, relancez la session pour finir')
 end
end
-- État affiché : noms de la maquette (uptodate, checking, available, driving, downloading, verifying, installing, done,
-- rolledback, none, interrupted, success, errNet, errHash, errWrite), plus unchecked, errFormat, errRate, ready (paquet
-- prêt, copie à l'arrêt) et broken (reprise impossible).
local errorViews={network='errNet',rate='errRate',format='errFormat',integrity='errHash',content='errHash',write='errWrite',
 aaiOld='aaiOld',aaiNewer='aaiNewer',aaiMissing='aaiMissing',layout='errHash'}
local reportViews={update='success',rollback='rolledback',recovered='interrupted'}
local busyViews={staging='installing',saving='installing',placing='installing',restoring='installing',rollbackReady='installing'}
-- Compte rendu d'une opération faite au lancement précédent (mise à jour, retour arrière, reprise) : affiché à la place de
-- l'état tant que rien d'autre n'est en cours.
local reportPhases={idle=true,current=true,checking=true,none=true}
function M.reported(u) return u.updated~=nil and reportPhases[u.phase]==true end
function M.view(u,stopped)
 local phase=u.phase
 if phase=='broken' then return 'broken' end
 if M.reported(u) then return reportViews[u.updated.kind] end
 if phase=='failed' then
  if u.error=='driving' then
   if not M.fresh(u) then return u.previous and 'driving' or 'unchecked' end
   return stopped and 'available' or 'driving'
  end
  return errorViews[u.error] or 'errNet'
 end
 -- Beta 2.3.0 : l'installation se lance de partout (la copie attend l'arrêt).
 if phase=='available' then return 'available' end
 if phase=='restarting' then return u.after=='rollback' and 'rolledback' or 'done' end
 if busyViews[phase] then return busyViews[phase] end
 if phase=='current' then return 'uptodate' end
 if phase=='idle' then return 'unchecked' end
 return phase
end
-- Version publiée plus récente que l'installée : comparée une seule fois par version publiée.
function M.fresh(u)
 local r=u.release
 if not r then return false end
 if r.newer==nil then r.newer=M.newer(r.version,u.installed) end
 return r.newer
end
-- Une version plus récente est proposée (bouton de l'en-tête, alerte de l'accueil, information de l'overlay).
function M.offered(u) return M.fresh(u) and (u.phase=='available' or u.phase=='failed' and u.error~='format' and u.error~='rate') end
-- État publié pour AdvancedIA (contrat v1 avec sa session, ac.store('SpotterEngineer.update')) : 200 octets au plus,
-- « v=1;installed=…;latest=…;state=available|uptodate|checking|error|incompatible[;needs=…] ».
M.statusKey='SpotterEngineer.update'
-- Appelé à chaque image : le texte n'est refait que si l'état a changé (vue, phase, u.serial, version publiée).
-- Les vues sans état propre publient ce qui est vrai, jamais le texte d'avant resté dans ac.store : redémarrage en
-- cours et compte rendu d'une mise à jour (la version en place est la dernière connue : « uptodate », ou « available »
-- si une plus récente est connue : celle qu'un retour arrière vient de quitter, celle à refaire), aucune version
-- publiée (« uptodate »). Avant toute vérification, et pour un retour arrière demandé ou refusé (en conduite, pont) :
-- nil, rien n'est écrit (l'état d'avant reste vrai).
M.statusMax=200
M.needsMax=60
local statusStates={available='available',driving='available',ready='available',downloading='available',verifying='available',
 installing='available',uptodate='uptodate',checking='checking',aaiOld='incompatible',aaiNewer='incompatible',aaiMissing='incompatible',
 errNet='error',errRate='error',errFormat='error',errHash='error',errWrite='error',broken='error'}
local function statusText(u,view)
 if u.phase=='rollbackReady' or u.phase=='failed' and u.refused=='rollback' then return nil end
 local state=statusStates[view]
 local installed,latest,needs=u.installed,u.release and u.release.version,nil
 if state=='incompatible' then
  -- Valeur venue du manifeste du paquet : jamais un séparateur du contrat, longueur bornée.
  needs=M.cut((tostring(u.release and u.release.needs or '?'):gsub('[;=%c]',' ')),M.needsMax)
 elseif not state then
  local done=u.updated
  if u.phase=='restarting' then
   installed=u.target or installed
   if u.after=='rollback' then latest=latest or u.installed end
  elseif u.phase=='checking' then state='checking'
  elseif done then latest=latest or done.kind=='rollback' and done.from or done.kind=='recovered' and done.to or nil
  elseif u.phase~='none' then return nil end
  if not state then
   if latest and M.newer(latest,installed) then state='available' else state='uptodate'; latest=installed end
  end
 end
 local text='v=1;installed='..tostring(installed or '?')..';latest='..tostring(latest or installed or '?')..';state='..state
 if needs then text=text..';needs='..needs end
 return M.cut(text,M.statusMax)
end
function M.status(u,stopped)
 local view=M.view(u,stopped)
 local c=u.published
 if not c then c={}; u.published=c end
 if c.view~=view or c.phase~=u.phase or c.serial~=u.serial or c.release~=u.release then
  c.view=view; c.phase=u.phase; c.serial=u.serial; c.release=u.release; c.text=statusText(u,view)
 end
 return c.text
end
return M

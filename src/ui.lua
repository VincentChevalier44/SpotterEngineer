-- Fenêtre de réglages (thème Racing 26, kit src/kit.lua), organisée comme AdvancedIA : en-tête (titre, bureau,
-- liaison avec AdvancedIA, langue, interrupteur général), onglets inclinés en haut ; dans chaque onglet, à gauche
-- la colonne des sections groupées, chacune avec son interrupteur, à droite la section choisie et ses réglages.
-- Sections et réglages viennent d'une seule table (src/config.lua, M.sections) ; chaque réglage est dessiné depuis le
-- schéma : interrupteur, curseur ou segment selon le type.
local W=require('src/kit')
local Config=require('src/config')
local L=require('src/lang')
local Packs=require('src/packs')
local Layout=require('src/bridge_layout')
local U=require('src/util')
local Engineer=require('src/engineer')
local Overlays=require('src/overlays')
local Editor=require('src/editor')
local M={}
-- Textes refaits seulement quand une valeur change (aucune chaîne neuve par image) : une case par identifiant, format
-- et jusqu'à sept valeurs (comme les overlays). Un texte de la langue passe par son format ou ses valeurs. str : une
-- valeur quelconque écrite par tostring.
local texts={}
local function fmt(id,f,a,b,c,d,e,g,h)
 local m=texts[id]; if not m then m={}; texts[id]=m end
 if m.f~=f or m.a~=a or m.b~=b or m.c~=c or m.d~=d or m.e~=e or m.g~=g or m.h~=h then
  m.f,m.a,m.b,m.c,m.d,m.e,m.g,m.h=f,a,b,c,d,e,g,h; m.s=string.format(f,a,b,c,d,e,g,h)
 end
 return m.s
end
local function str(id,v)
 local m=texts[id]; if not m then m={}; texts[id]=m end
 if m.s==nil or m.a~=v then m.a=v; m.s=tostring(v) end
 return m.s
end
-- Identifiants préfixés (« tab_home », « sec_fuel »…), faits une fois par préfixe et par nom.
local ids={}
local function idOf(prefix,name)
 local t=ids[prefix]; if not t then t={}; ids[prefix]=t end
 local s=t[name]; if not s then s=prefix..name; t[name]=s end
 return s
end
-- « Bureau n » dans la langue affichée (format de la langue : refait quand elle change).
local function desktopName(n) return fmt(idOf('desk_',n),L.t.ovui.desktopN,n) end
local EMPTY={}
function M.new() return {tab='home',section={},scroll={},heights={},fonts=false,confirmReset=-1e9} end
local function modifiedIn(app,keys) local n=0; for _,k in ipairs(keys) do local s=Config.index[k]; if s and app.cfg[k]~=s[2] then n=n+1 end end; return n end
local function resetKeys(app,keys) for _,k in ipairs(keys) do local s=Config.index[k]; if s then app.set(k,s[2]) end end end
-- Section affichée d'un onglet : la dernière choisie, sinon la première ; jamais une section cachée (app facultative
-- absente : Config.shown, has = app.has).
local function current(v,tab,has)
 local id=v.section[tab]
 local sec=id and Config.sectionById[id]
 if not sec or sec.tab~=tab or not Config.shown(sec,has) then sec=Config.sectionsOf[tab][1]; v.section[tab]=sec.id end
 return sec
end
-- Titre et description d'une section (overlays : nom de l'overlay).
local function secText(sec)
 local t=L.t.sec[sec.id]
 if sec.overlay then return L.t.ovui.names[sec.overlay],L.t.sec.overlay[2] end
 return t and t[1] or sec.id,t and t[2] or ''
end
local function txt(group,key) local t=L.t[group]; return t and t[key] or key end
-- État de la liaison : texte et couleur de puce.
function M.linkChip(link)
 local kind=link.state=='connected' and 'g' or (link.state=='absent' or link.state=='version' or link.state=='nobridge') and 'r' or 'a'
 local text=txt('link',link.state)
 if link.state=='suspended' and link.reason~='' then text=fmt('linkChip','%s · %s',text,L.t.reason[link.reason] or link.reason) end
 return text,kind
end
-- Libellé d'un réglage : table des clés, sinon réglage d'un overlay (suffixe : Show, Scale, Background…).
local function labelOf(key)
 local l=L.t.keys[key]
 if l then return l end
 local suffix=key:match('^%l+(%u%a*)$')
 return suffix and L.t.okeys[suffix] or {key,''}
end
-- Position d'un overlay ou du bouton d'édition en jeu (X ou Y) : bornes de l'écran, -1 = automatique.
-- Réponse gardée par clé (false : pas une position) ; o : overlay ou « editor ».
local axes,axisOwner={},{}
local function positionAxis(key)
 local a=axes[key]
 if a==nil then
  local o,axis=key:match('^(%l+)([XY])$')
  a=o and (Config.index[o..'Show'] or o=='editor') and axis or false
  axes[key]=a; axisOwner[key]=a and o or false
 end
 return a or nil,axisOwner[key] or nil
end
-- Texte de la valeur, refait seulement quand la valeur ou la langue changent (une case par réglage).
local values={}
local function valueText(key,v)
 local m=values[key]; if not m then m={}; values[key]=m end
 if m.v==v and m.lang==L.stamp then return m.s end
 m.v=v; m.lang=L.stamp
 local s=Config.index[key]
 if positionAxis(key) and v<0 then m.s=L.t.ovui.auto
 elseif type(v)=='number' and (key:match('Volume$') or key=='volume' or key=='duckLevel' or key:match('Opacity$') or key:match('Content$')) then
  m.s=string.format('%d %%',math.floor(v*100+0.5))
 elseif type(v)=='number' and key:match('Scale$') then m.s=U.fixed(v,2,L.mark())..'×'
 elseif type(v)=='number' then
  local step=s[5] or 1
  local dec=step>=1 and 0 or step*10==math.floor(step*10) and 1 or step*100==math.floor(step*100) and 2 or 3
  m.s=U.fixed(v,dec,L.mark())
 else m.s=tostring(v) end
 return m.s
end
-- Tables et identifiants de chaque ligne faits une fois (par libellé, par langue) : rien n'est alloué à chaque image.
local rowOpts=setmetatable({},{__mode='k'})
local rowLabels={}
local rowIds={}
local function rowId(key) local id=rowIds[key]; if not id then id='cfg_'..key; rowIds[key]=id end; return id end
-- Une ligne de réglage ; renvoie sa hauteur.
local function row(app,key,x,y,w)
 local s=Config.index[key]; local c=W.colors(); local cfg=app.cfg
 local label=labelOf(key)
 local v=cfg[key]
 local modified=v~=s[2]
 if type(s[2])=='boolean' then
  local opts=nil
  if label[2]~='' then opts=rowOpts[label]; if not opts then opts={note=label[2]}; rowOpts[label]=opts end end
  local h=W.toggleHeight(opts)
  if W.visible(y,h) then
   -- Description en deuxième ligne : en infobulle seulement si elle y est coupée (jamais deux fois le même texte).
   local tip=opts and W.width(label[2],11)>w-62 and label[2] or nil
   local clicked,right=W.toggle(rowId(key),label[1],x,y,w,v,tip,false,modified,opts)
   if clicked then app.set(key,not v) elseif right then app.set(key,s[2]) end
  end
  return h
 elseif type(s[3])=='table' then
  local labels=rowLabels[key]
  if not labels or labels.lang~=L.stamp then
   labels={lang=L.stamp,widest=0}
   local names=L.t.choices[key:match('(%u%a*)$') or key] or L.t.choices[key]
   for i,choice in ipairs(s[3]) do labels[i]=names and names[choice] or choice; labels.widest=math.max(labels.widest,W.width(W.upper(labels[i]),11,'cond')) end
   rowLabels[key]=labels
  end
  -- Beta 2.3.2 : choix à droite du libellé quand chaque case garde son texte entier, sinon sous le libellé, sur toute
  -- la largeur (volet étroit).
  local side=(w*0.5-2)/#s[3]-6>=labels.widest
  local h=side and 32 or 58
  if W.visible(y,h) then
   W.cell(label[1],x+2,y+8,side and w*0.45 or w-4,12,c.body)
   local sel=1
   for i,choice in ipairs(s[3]) do if choice==v then sel=i end end
   local picked,right
   if side then picked,right=W.segment(rowId(key),labels,x+w*0.5,y+5,w*0.5-2,22,sel,label[2])
   else picked,right=W.segment(rowId(key),labels,x+2,y+29,w-4,22,sel,label[2]) end
   if right then app.set(key,s[2]) elseif picked and s[3][picked]~=v then app.set(key,s[3][picked]) end
   W.rect(x,y+h-1,w,1,c.ruleSoft)
  end
  return h
 end
 local h=44
 if W.visible(y,h) then
  if modified then W.marker(x+2,y+9) end
  W.cell(label[1],x+(modified and 14 or 2),y+5,w*0.6,12,c.body)
  W.right(valueText(key,v),x+w-2,y+5,12,modified and c.cyanText or c.text,'mono')
  local lo,hi=s[3],s[4]
  local axis,owner=positionAxis(key)
  if axis then
   -- Borne : l'écran moins la taille de l'overlay (ou du bouton d'édition), comme le placement en jeu.
   local sc=app.screen and app.screen()
   local full=sc and math.floor(axis=='X' and sc.x or sc.y) or Config.screenDefault[axis=='X' and 'x' or 'y']
   local ow,oh
   if owner=='editor' then ow,oh=Editor.LW,Editor.LH else ow,oh=Overlays.size(owner,cfg,app.desktop) end
   hi=math.max(0,math.floor(full-(axis=='X' and ow or oh)))
  end
  local nv,right=W.slider(rowId(key),x+2,y+24,w-4,math.min(v,hi),lo,hi,s[5],label[2]~='' and label[2] or nil,s[2])
  if nv then app.set(key,nv) elseif right then app.set(key,s[2]) end
  W.rect(x,y+h-1,w,1,c.ruleSoft)
 end
 return h
end
-- Panneau d'état de la liaison (accueil).
local function linkPanel(app,x,y,w)
 local c=W.colors(); local link=app.link
 local text,kind=M.linkChip(link)
 W.panel(x,y,w,96,c.block,10)
 local bar=kind=='g' and c.ok or kind=='r' and c.danger or c.warn
 W.rect(x,y,4,96,bar)
 W.titleFit(text,x+16,y+10,w-32,18,12,c.text)
 local why=L.t.linkWhy[link.state] or L.t.reason[link.reason] or (link.reason~='' and link.reason) or L.t.linkWhy.other
 W.paragraph(why,x+16,y+36,w-32,12,c.muted)
 local rel=link.remoteRelease~='' and link.remoteRelease or link.release
 W.text(rel~='' and fmt('homeRelease',L.t.home.release,rel,link.remoteVersion>0 and link.remoteVersion or Layout.version) or L.t.home.noRelease,x+16,y+74,11,c.label,'mono')
 return 96
end
local function tile(app,id,key,title,desc,x,y,w)
 local on=app.cfg[key]
 local clicked,right=W.tile(idOf('tile_',id),title,on and 'ON' or 'OFF',on and 'g' or 'n',desc,x,y,w,70,on)
 if right then app.set(key,Config.index[key][2]) elseif clicked then app.set(key,not on) end
end
-- Clips manquants (avertissement) et essai de la voix : page Accueil et page Radio et voix.
local function missingClips(app,x,y,w)
 local missing=(app.voiceTotal or 0)-(app.voicePresent or 0)
 -- Langue d'un pack (Beta 2.3.0) : clips du pack, à réinstaller depuis la section Langues.
 if missing>0 then
  local pack=L.lang~='EN'
  y=y+W.message(fmt(pack and 'missingPack' or 'missing',pack and L.t.home.missingPack or L.t.home.missing,missing),x,y,w,'wn')+6
 end
 return y
end
local function testTip(app,role)
 local cfg=app.cfg
 if not cfg.enabled then return L.t.keys.enabled[2] end
 if app.radioMuted then return L.t.ui.mutedChip end
 if not cfg[role..'On'] then return fmt(idOf('testOff_',role),L.t.ui.roleOff,L.t.nav[role]) end
 if cfg.volume==0 then return L.t.keys.volume[1]..' · 0 %' end
 if cfg[role..'Volume']==0 then return L.t.keys[role..'Volume'][1]..' · 0 %' end
end
local function voiceTest(app,x,y,prefix)
 if W.visible(y,26) then
  W.label(L.t.home.test,x,y+6)
  local lw=W.labelWidth(L.t.home.test)+14
  -- Beta 2.3.2 : boutons à la largeur de leur libellé (jamais coupé ni réduit).
  local w1=math.max(120,W.buttonWidth(L.t.home.testSpotter,26)); local w2=math.max(120,W.buttonWidth(L.t.home.testEngineer,26))
  local sp,en=testTip(app,'spotter'),testTip(app,'engineer')
  if W.button(idOf(prefix,'test_spotter'),L.t.home.testSpotter,x+lw,y,w1,26,false,sp,sp and 'disabled') then app.test('spotter') end
  if W.button(idOf(prefix,'test_engineer'),L.t.home.testEngineer,x+lw+w1+10,y,w2,26,false,en,en and 'disabled') then app.test('engineer') end
 end
end
-- Mise à jour depuis GitHub (src/update.lua), en tête de l'onglet Diagnostic (comme AdvancedIA ; l'en-tête porte le
-- bouton d'un clic) : état, notes de la version publiée, actions ; refus expliqué quand AdvancedIA installé ne publie
-- pas le pont attendu.
local UPDATE_KINDS={uptodate='ok',success='ok',done='ok',rolledback='ok',interrupted='wn',checking='mut',downloading='mut',verifying='mut',
 installing='mut',ready='mut',available='ok',driving='wn',none='mut',unchecked='mut',broken='er',aaiOld='wn',aaiNewer='wn',aaiMissing='er'}
local UPDATE_NOTES=6
local function updateText(app,u,view)
 local U2=L.t.upd; local s=U2.states; local r=u.release
 if (view=='success' or view=='rolledback' or view=='interrupted') and u.updated and u.phase~='restarting' then
  return string.format(U2.done[u.updated.kind],u.updated.from,u.updated.to)
 end
 local text
 if view=='uptodate' then text=string.format(s.uptodate,app.updateClock or '')
 elseif view=='downloading' then text=string.format(s.downloading,r and r.version or '',r and r.zip and U.fixed(r.zip.size/1048576,1,L.mark()) or '?')
 elseif view=='done' then text=string.format(s.done,r and r.version or '')..(u.restartLate and ' '..U2.restartLate or '')
 elseif view=='rolledback' then text=string.format(s.rolledback,u.previous or '')..(u.restartLate and ' '..U2.restartLate or '')
 elseif view=='ready' then text=string.format(s.ready,r and r.version or '')
 elseif view=='broken' then text=string.format(s.broken,u.brokenFile or '?')
 elseif view=='aaiOld' then text=string.format(s.aaiOld,r and r.version or '',r and r.needs or '?')
 elseif view=='aaiNewer' then text=string.format(s.aaiNewer,r and r.version or u.previous or '')
 elseif view=='unchecked' and app.cfg.updateCheck then text=s.soon
 else text=s[view] or view end
 if (view=='errNet' or view=='errRate') and (u.status or 0)>0 then text=text..string.format(U2.status,u.status) end
 if (u.detail or '')~='' and (view=='errWrite' or view=='errHash' or view=='errNet') then text=text..string.format(U2.detail,u.detail) end
 return text
end
-- Bouton d'action de la mise à jour, à la suite des précédents (fonction de module : aucune fermeture par image) ;
-- renvoie l'abscisse du suivant.
local function updButton(app,id,label,action,style,bx,y)
 local bw=math.max(120,W.width(label,12,'cond')+28)
 if W.button(id,label,bx,y,bw,26,false,nil,style) then app.updateAct(action) end
 return bx+bw+10
end
local function updateBlock(app,x,y,w)
 local U2=L.t.upd; local u,port=app.updater,app.updatePort
 if not u or not port then return y end
 local c=W.colors()
 W.heading(U2.heading,x,y,w,fmt('updInstalled',U2.installed,app.version or '?')); y=y+30
 if not port.ready then return y+W.message(U2.unavailable,x,y,w,'mut')+8 end
 local Update=require('src/update')
 local view=Update.view(u,app.updateStopped)
 -- Heure de la dernière vérification, refaite à chaque nouvelle vérification (relecture du 15/11/2026).
 if view=='uptodate' and (not app.updateClock or app.updateClockSerial~=u.serial or app.updateCheckedWall~=u.checkedWall) then
  app.updateClock=u.checkedWall and os.date('%H:%M',u.checkedWall) or L.t.ov.none
  app.updateClockSerial=u.serial; app.updateCheckedWall=u.checkedWall
 end
 local kind=UPDATE_KINDS[view] or (view:sub(1,3)=='err' and 'er') or 'mut'
 y=y+W.message(updateText(app,u,view),x,y,w,kind)+6
 local r=u.release
 if r and Update.offered(u) then
  W.text(fmt('updAvailable',U2.availableFull,r.version,r.published or ''),x,y,12,c.cyanText,'cond'); y=y+18
  for k=1,math.min(UPDATE_NOTES,#(r.notes or {})) do if r.notes[k]~='' then y=y+W.paragraph(r.notes[k],x+8,y,w-8,11,c.muted)+2 end end
  y=y+4
 end
 -- Actions : une seule ligne de boutons.
 local bx=x
 if Update.offered(u) and view~='aaiOld' and view~='aaiNewer' and view~='aaiMissing' then bx=updButton(app,'upd_install',U2.button,'install',nil,bx,y) end
 if Update.cancelable[u.phase] and u.phase~='available' then bx=updButton(app,'upd_cancel',U2.cancel,'cancel',nil,bx,y) end
 if not Update.busy(u) then
  bx=updButton(app,'upd_check',(view:sub(1,3)=='err' or view:sub(1,3)=='aai') and U2.retry or U2.check,'check',nil,bx,y)
  if r then bx=updButton(app,'upd_notes',U2.notes,'notes',nil,bx,y) end
  if u.previous then updButton(app,'upd_rollback',fmt('updRollback',U2.rollback,u.previous),'rollback',not app.updateStopped and 'disabled' or nil,bx,y) end
 end
 y=y+36
 y=y+row(app,'updateCheck',x,y,w)
 return y+W.message(U2.kept,x,y+4,w,'mut')+10
end
-- Section WHK Racing (standard commun aux apps WHK Racing, demande du pilote du 06/12/2026) : soutien Patreon et
-- autres apps, aux couleurs de l'app. Un seul endroit, l'Accueil (Beta 2.2.3 : carte compacte dans la colonne de droite,
-- à la place de la grande section du bas de la 2.2.2 et de l'onglet de la 2.2.1) : jamais ouverte seule, aucun rappel,
-- rien en conduite ni en surimpression. Liens ouverts par app.openURL (Port.openURL : https seulement).
M.whkPatreon='https://www.patreon.com/cw/WHKRacing'
-- Page Overtake de chaque app publiée (trois tuiles, décision du pilote : seules les apps publiées sont nommées) ;
-- 'self' : cette app (sans lien) ; false : adresse pas encore confirmée (tuile sans lien).
M.whkApps={{'AdvancedIA','https://www.overtake.gg/downloads/88581/'},{'SetupLab','https://www.overtake.gg/downloads/87820/'},
 {'SpotterEngineer','self'}}
local function open(app,url) if app.openURL then app.openURL(url) end end
-- Rangée de n boutons (Beta 2.3.2, fenêtres responsive) : côte à côte si chaque libellé tient en entier (a, b, c : les plus
-- longs libellés possibles de chaque bouton), sinon empilés sur toute la largeur. Positions dans BX, BY, BW (tables
-- gardées) ; renvoie la hauteur de la rangée.
local BX,BY,BW={},{},{}
local function buttonRow(x,y,w,n,a,b,c)
 local bw=(w-10*(n-1))/n
 local side=W.buttonFits(a,bw) and W.buttonFits(b,bw) and (n<3 or W.buttonFits(c,bw))
 for i=1,n do
  if side then BX[i]=x+(i-1)*(bw+10); BY[i]=y; BW[i]=bw else BX[i]=x; BY[i]=y+(i-1)*36; BW[i]=w end
 end
 return side and 28 or n*36-8
end
local function longer(a,b) return W.width(W.upper(a),13,'display')>=W.width(W.upper(b),13,'display') and a or b end
-- Petit drapeau d'une tuile (mât et toile) à la couleur d'accent.
local function flag(x,y,col)
 W.line(x+1,y,x+1,y+14,col,1.6)
 W.quad(x+1,y,x+11,y+1.5,x+11,y+7.5,x+1,y+6.5,col)
end
-- Carte WHK Racing compacte (Beta 2.2.3, demande du pilote : la section du bas de l'Accueil était bien trop grande) :
-- logo, titre et devise ; question et texte ; Patreon (deux boutons) ; les apps WHK Racing en lignes, la page Overtake
-- d'un clic (adresse en infobulle), cette app marquée. Rend le bas de la carte.
local function whk(app,x,y,w)
 local c=W.colors(); local K=L.t.whk
 local pad,logo,rowH,rowGap=14,44,26,4
 local iw=w-2*pad
 local hasLogo=app.whkLogo and (type(ui.drawImage)=='function' or type(ui.drawImage)=='cdata')
 local tx=hasLogo and x+pad+logo+10 or x+pad
 local tag=W.lines(K.tagline,x+w-pad-tx,11,'body')
 local question=W.lines(K.question,iw,13,'sb')
 local body=W.lines(K.body,iw,11,'body')
 local headH=math.max(hasLogo and logo or 0,26+#tag*14)
 -- Beta 2.3.2 : boutons sur deux lignes quand leur libellé ne tient pas (carte étroite, langue longue).
 local supH=W.buttonFits(K.support,iw,30,true) and 30 or 44
 local folH=W.buttonFits(K.follow,iw,24) and 24 or 40
 local h=pad+headH+10+1+10+#question*17+4+#body*14+12+supH+6+folH+14+14+#M.whkApps*(rowH+rowGap)-rowGap+pad
 W.panel(x,y,w,h,c.panel,12)
 local ty=y+pad
 if hasLogo then pcall(ui.drawImage,app.whkLogo,W.point(x+pad,ty),W.point(x+pad+logo,ty+logo)) end
 W.text('WHK RACING',tx,ty+1,20,c.cyan,'display')
 for i,line in ipairs(tag) do W.text(line,tx,ty+26+(i-1)*14,11,c.soft,'body') end
 ty=ty+headH+10
 W.rect(x+pad,ty,iw,1,c.rule); ty=ty+1+10
 for i,line in ipairs(question) do W.text(line,x+pad,ty+(i-1)*17,13,c.text,'sb') end
 ty=ty+#question*17+4
 for i,line in ipairs(body) do W.text(line,x+pad,ty+(i-1)*14,11,c.body,'body') end
 ty=ty+#body*14+12
 if W.button('whk_patreon',K.support,x+pad,ty,iw,supH,true,M.whkPatreon,'primary','heart') then open(app,M.whkPatreon) end
 ty=ty+supH+6
 if W.button('whk_follow',K.follow,x+pad,ty,iw,folH,false,M.whkPatreon,'outline') then open(app,M.whkPatreon) end
 ty=ty+folH+14
 W.text(W.upper(K.others),x+pad,ty,10,c.label,'label'); ty=ty+14
 for i,a in ipairs(M.whkApps) do
  local ry=ty+(i-1)*(rowH+rowGap)
  local url=a[2]
  local link=type(url)=='string' and url~='self'
  local hover,pressed=false,false
  if link then
   local clicked; clicked,hover,pressed=W.hit(idOf('whk_app_',a[1]),x+pad,ry,iw,rowH)
   if clicked then open(app,url) end
  end
  W.rect(x+pad,ry,iw,rowH,pressed and c.blockActive or hover and c.blockHover or c.block)
  if hover then W.rect(x+pad,ry+rowH-2,iw,2,c.cyan) end
  flag(x+pad+10,ry+6,link and c.cyan or url=='self' and c.cyanText or c.off)
  local caption=W.upper(url=='self' and K.thisApp or link and 'Overtake' or K.soon)
  local capW=W.width(caption,10,'label')
  W.text(caption,x+pad+iw-10-capW,ry+7,10,url=='self' and c.cyanText or c.label,'label')
  W.cell(a[1],x+pad+28,ry+5,iw-28-capW-20,13,c.text,'cond')
  if link then W.help(url,x+pad,ry,iw,rowH,3) end
 end
 return y+h
end
-- Accueil sur deux colonnes (Beta 2.2.3, demande du pilote) : réglages à gauche, carte WHK Racing à droite en haut de
-- la page (visible sans faire défiler). Beta 2.3.2 (paliers) : deux colonnes à partir de 760 px virtuels ; en dessous,
-- une seule colonne, la carte sous les réglages. Tuiles des rôles par quatre quand la colonne est large, deux par deux
-- sinon.
local function home(app,x,y,w)
 local full=w
 local two=W.frame().tier>=2
 local top,rw=y,two and math.max(260,math.min(300,math.floor(w*0.34))) or 0
 if two then w=w-rw-16 end
 -- Renommage (Beta 2.1.1) : l'ancien dossier SpotterEnginer encore installé ferait parler deux radios.
 if app.oldFolder then y=y+W.message(L.t.home.oldFolder,x,y,w,'er')+10 end
 y=y+linkPanel(app,x,y,w)+14
 local four=w>=600
 local tw=four and (w-30)/4 or (w-10)/2
 local dy=four and 0 or 80
 tile(app,'spotter','spotterOn',L.t.home.spotter,L.t.keys.spotterOn[2],x,y,tw)
 tile(app,'engineer','engineerOn',L.t.home.engineer,L.t.keys.engineerOn[2],x+tw+10,y,tw)
 tile(app,'strategy','strategyOn',L.t.home.strategy,L.t.keys.strategyOn[2],four and x+2*(tw+10) or x,y+dy,tw)
 tile(app,'overlays','overlaysOn',L.t.home.overlaysTile,L.t.keys.overlaysOn[2],four and x+3*(tw+10) or x+tw+10,y+dy,tw)
 y=y+dy+84
 -- Tous les overlays verrouillés ou déverrouillés d'un clic (comme « Déverrouiller tous les blocs » de SuperHUD), sur
 -- ce bureau ; l'état à côté.
 do
  local all=app.allLocked()
  local label=longer(L.t.home.unlockAll,L.t.home.lockAll)
  local chip=all and L.t.home.lockedState or L.t.home.editState
  local bw=math.min(w,math.max(math.min(300,(w-10)/2),W.buttonWidth(label,34)))
  if W.button('home_lockall',all and L.t.home.unlockAll or L.t.home.lockAll,x,y,bw,34,not all) then app.lockAll(not all) end
  -- Puce d'état à droite du bouton, ou dessous quand elle n'y tient pas.
  if x+bw+12+W.dotChipWidth(chip)<=x+w then W.dotChip(chip,x+bw+12,y+8,all and 'n' or 'a'); y=y+46
  else W.dotChip(chip,x,y+42,all and 'n' or 'a'); y=y+70 end
 end
 W.heading(L.t.home.voices,x,y,w,fmt('voicesOf',L.t.home.voicesOf,app.voicePresent or 0,app.voiceTotal or 0)); y=y+30
 -- Volumes et son de la voiture pendant la radio : seulement dans l'onglet Radio (demande du pilote, 15/11/2026).
 y=missingClips(app,x,y+8,w)
 y=y+W.message(L.t.home.silent,x,y,w,'mut')+10
 voiceTest(app,x,y,'')
 y=y+40
 y=y+W.message(L.t.home.overlays,x,y,w,'ok')+14
 if two then return math.max(y,whk(app,x+w+16,top,rw)+14) end
 return whk(app,x,y+6,full)+14
end
-- Bureaux d'applications AC (comme SuperHUD) : bureau courant, overlays affichés sur chacun, copie, vidage.
local function desktopPanel(app,x,y,w)
 local c=W.colors(); local O=L.t.ovui
 local unavailable=app.desktopAvailable==false
 local d=unavailable and 0 or app.desktop or 1
 if unavailable then y=y+W.message(O.desktopNone,x,y,w,'wn')+6 end
 local counts=app.desktopCounts and app.desktopCounts() or {}
 -- Beta 2.3.2 : quatre tuiles sur une ligne quand chacune garde 130 px, sinon deux par deux.
 local per=(w-10*(Config.desktopCount-1))/Config.desktopCount>=130 and Config.desktopCount or 2
 local tw=(w-10*(per-1))/per
 for n=1,Config.desktopCount do
  local col=(n-1)%per; local line=math.floor((n-1)/per)
  local bx=x+col*(tw+10); local by=y+line*56; local on=n==d
  W.rect(bx,by,tw,46,on and c.select or c.block)
  if on then W.frameRect(bx,by,tw,46,c.cyan) end
  W.cell(W.upper(desktopName(n)),bx+10,by+6,tw-20,13,on and c.cyanText or c.soft,'cond')
  local k=counts[n] or -1
  W.cell(k<0 and O.desktopEmpty or fmt(idOf('deskShown_',n),O.desktopShown,k),bx+10,by+25,tw-20,11,c.label,'body')
 end
 y=y+math.ceil(Config.desktopCount/per)*56
 local rh=buttonRow(x,y,w,2,O.copyAll,O.clearDesk)
 local style=unavailable and 'disabled' or nil
 if W.button('desk_copy',O.copyAll,BX[1],BY[1],BW[1],28,false,nil,style) then app.copyDesktopToAll() end
 if W.button('desk_clear',O.clearDesk,BX[2],BY[2],BW[2],28,false,nil,style) then app.clearDesktop() end
 return y+rh+10
end
-- Résumé du plan (page Stratégie), avec les valeurs et les mots de l'overlay Stratégie : perte au tour sur des pneus
-- neufs maintenant et au tour d'arrêt ; perte aux stands et carburant en tours (Engineer.fuelStatus : marge déduite, à
-- l'arrêt prévu ou à l'arrivée), sur la ligne suivante (les deux ensemble dépassent le volet en français). Lignes
-- refaites seulement quand une valeur montrée (arrondie) ou la langue change.
local summary={}
local function round(v,dec) return v and math.floor(v*10^dec+0.5) or false end
local SEP='   ·   '
local function summaryLines(app,t,plan,o,mark)
 local m=summary
 local fs=Engineer.fuelStatus(app.engineer,app.F,app.cfg)
 local w1,w2=plan.window and plan.window[1] or false,plan.window and plan.window[2] or false
 -- Arrêt engagé : tour du « box » dit à la radio, comme l'overlay Stratégie (jamais l'optimum recalculé à côté).
 local opt=t.boxLap or plan.optimal or false
 local stops=math.max(t.boxLap and 1 or 0,plan.stops or 0)
 local a,b,l,d=round(plan.degNow or 0,2),round(plan.degAtStop or 0,2),round(t.loss or 0,1),fs and round(fs.delta,1) or false
 if m.lang~=L.stamp or m.opt~=opt or m.w1~=w1 or m.w2~=w2 or m.stops~=stops then
  m.lang=L.stamp; m.opt=opt; m.w1=w1; m.w2=w2; m.stops=stops; m.a=nil
  if opt and w1 then
   m.line1=string.format('%s %s'..SEP..'%s T%d'..SEP..'%s %d',o.window,U.lapRange(w1,w2),o.optimal,opt,o.stops,stops)
  elseif opt then m.line1=string.format('%s T%d'..SEP..'%s %d',o.nextStop,opt,o.stops,stops)
  else m.line1=o.noStop end
 end
 if m.a~=a or m.b~=b or m.l~=l or m.d~=d or m.lang2~=L.stamp then
  m.a,m.b,m.l,m.d,m.lang2=a,b,l,d,L.stamp
  m.line2=string.format('%s +%s → +%s s %s',o.deg,U.fixed(a/100,2,mark),U.fixed(b/100,2,mark),o.vsNew)
  local line=string.format('%s %s s',o.pitLoss,U.fixed(l/10,1,mark))
  if d then line=line..SEP..string.format('%s %s %s',o.fuel,U.gap(d/10,1,mark),o.laps) end
  m.lineLoss=line
 end
 -- Ressortie prévue et duels (comme l'overlay Stratégie).
 local r=t.rejoin; local du=t.duel
 local pos=r and r.position or false
 local uc,oc,th=du and (du.undercut and 1 or 0) or false,du and (du.overcut and 1 or 0) or false,du and du.threat and true or false
 if m.lang3~=L.stamp or m.pos~=pos or m.uc~=uc or m.oc~=oc or m.th~=th then
  m.lang3=L.stamp; m.pos=pos; m.uc=uc; m.oc=oc; m.th=th
  local line=pos and string.format('%s %s',o.rejoin,string.format(o.position,pos)) or ''
  if du then
   local duels=string.format('%s %s'..SEP..'%s %s',o.undercut,du.undercut and o.possible or o.no,o.overcut,du.overcut and o.possible or o.no)
   if th then duels=duels..SEP..o.threat end
   line=line~='' and line..SEP..duels or duels
  end
  m.line3=line
 end
 return m.line1,m.line2,m.lineLoss,m.line3
end
-- Lignes du résumé (tests : mêmes valeurs que l'overlay Stratégie).
function M.planLines(app)
 local t=app.engineer.strategist
 local off=Overlays.planUnavailable(app,t)
 if off or not t.plan or not t.plan.ok then return off or L.t.ov.none,'','','' end
 return summaryLines(app,t,t.plan,L.t.ov,L.mark())
end
-- Beta 2.3.2 (responsive) : ligne du résumé trop longue pour la colonne (allemand, fenêtre étroite) : passe à la ligne
-- aux séparateurs « · », puis aux mots ; jamais de police réduite ni de texte hors du cadre. Découpes mémorisées par
-- taille et largeur en pixels (oubliées au-delà de 200 entrées).
local sepCache,sepCount={},0
local function sepLines(str,w,size,r)
 local key=str..'\0'..W.px(size)..'\0'..math.floor(w*W.frame().s+0.5)..'\0'..tostring(r)
 local hit=sepCache[key]
 if hit then return hit end
 local out={}
 if W.width(str,size,r)<=w then out[1]=str else
  local cur
  for seg in (str..SEP):gmatch('(.-)'..SEP:gsub('%p','%%%0')) do
   local cand=cur and cur..SEP..seg or seg
   if W.width(cand,size,r)<=w then cur=cand else
    if cur then out[#out+1]=cur end
    cur=nil
    local parts=W.lines(seg,w,size,r)
    for i=1,#parts-1 do out[#out+1]=parts[i] end
    cur=parts[#parts]
   end
  end
  if cur then out[#out+1]=cur end
 end
 sepCount=sepCount+1; if sepCount>200 then sepCache={}; sepCount=1 end
 sepCache[key]=out
 return out
end
-- Lignes dessinées, pas de la première ligne puis 1,35 fois la taille par ligne ajoutée.
local function planLine(str,x,y,w,size,col,r,pitch)
 local list=sepLines(str,w,size,r)
 for i,line in ipairs(list) do W.text(line,x,y+(i-1)*size*1.35,size,col,r) end
 return y+pitch+(#list-1)*size*1.35
end
local function planSummary(app,x,y,w)
 local c=W.colors(); local t=app.engineer and app.engineer.strategist; local plan=t and t.plan
 local o=L.t.ov
 local off=Overlays.planUnavailable(app,t)
 if off then return y+W.message(off,x,y,w,'mut')+10 end
 if t then W.label(plan and plan.mandatoryLost and o.reasons.mandatory or t.status=='measured' and o.measured or o.estimated,x,y+2); y=y+22 end
 if not plan or not plan.ok then
  y=y+W.message(plan and (o.reasons[plan.reason] or plan.reason) or o.waitingLink,x,y,w,'mut')+10
  return y
 end
 local line1,line2,lineLoss,line3=summaryLines(app,t,plan,o,L.mark())
 y=planLine(line1,x,y,w,14,c.text,'cond',24)
 y=planLine(line2,x,y,w,12,c.muted,'mono',20)
 y=planLine(lineLoss,x,y,w,12,c.muted,'mono',20)
 if line3~='' then y=planLine(line3,x,y,w,12,c.muted,'mono',20) end
 return y+10
end
local function radioLog(app,x,y,w)
 local c=W.colors()
 local log=app.voice.log
 if #log==0 then return y+W.message(L.t.ui.logEmpty,x,y,w,'mut')+6 end
 for k=#log,math.max(1,#log-11),-1 do
  local e=log[k]
  local role=L.t.roles[e.role] or ''
  local col=e.role=='engineer' and c.warn or e.role=='race' and c.label or c.cyanText
  local lines=W.lines(e.text,w-110,12)
  for i,line in ipairs(lines) do
   if W.visible(y,18) then
    if i==1 then
     W.text(role,x,y,11,col,'label')
     if e.spoken then W.circle(x+w-6,y+7,3,c.ok) end
    end
    W.cell(line,x+92,y,w-110,12,e.spoken and c.text or c.muted)
   end
   y=y+18
  end
 end
 return y+10
end
-- Lignes du diagnostic : tables gardées d'une image à l'autre (libellé, valeur), textes refaits quand ils changent.
local diagRows={}
local function diagRow(n,label,value)
 n=n+1
 local r=diagRows[n]; if not r then r={}; diagRows[n]=r end
 r[1]=label; r[2]=value
 return n
end
local function diag(app,x,y,w)
 local c=W.colors(); local link=app.link; local d=link.d; local D=L.t.diag
 local n=0
 n=diagRow(n,D.state,link.reason~='' and fmt('dState','%s · %s',link.state,link.reason) or link.state)
 n=diagRow(n,D.beat,str('dBeat',link.lastBeat))
 n=diagRow(n,D.release,fmt('dRelease','%s · v%s',link.remoteRelease~='' and link.remoteRelease or link.release,str('dRemoteV',link.remoteVersion)))
 if d then
  n=diagRow(n,D.session,fmt('dSession',D.sessionFmt,d.session,d.sessionType,d.profile))
  n=diagRow(n,D.player,fmt('dPlayer',D.playerFmt,d.player,d.carCount))
  n=diagRow(n,D.panel,fmt('dPanel','%s / %s · %s',d.panelDecided,d.panelKind,d.panelTitle))
 end
 local t=app.engineer and app.engineer.strategist
 if t and t.model then
  local m=t.model
  n=diagRow(n,D.model,fmt('dModel',D.modelFmt,m.base,m.fuelPerLap,m.kmF,m.kmR,m.gripK,m.degLinear,m.pitLane))
  n=diagRow(n,D.cost,fmt('dCost','%.2f ms · %s',t.costMs or 0,t.status or ''))
 end
 n=diagRow(n,D.radio,fmt('dRadio',D.radioFmt,#app.voice.queue,app.voicePresent or 0,app.radioMuted and L.t.ui.mutedChip or 'OK'))
 n=diagRow(n,D.bridge,app.bridgeWhy and str('dBridge',app.bridgeWhy) or 'ac.connect OK')
 local last=app.errors and app.errors.last or ''
 n=diagRow(n,D.errors,last~='' and fmt('dErrors','%d · %s',app.errors.count or 0,last) or fmt('dErrors0','%d',app.errors and app.errors.count or 0))
 n=diagRow(n,D.duck,fmt('dDuck','%.0f %%',(app.duckLevel and app.duckLevel() or 1)*100))
 n=diagRow(n,D.fonts,app.fontDir and 'Barlow / JetBrains Mono' or 'Segoe UI / Consolas')
 n=diagRow(n,D.desktop,app.desktopAvailable and fmt('dDesktop',D.desktopFmt,app.desktop or 1,Config.desktopCount) or D.desktopUnread)
 n=diagRow(n,D.settings,fmt('dSettings',D.settingsFmt,Config.version,#Config.schema))
 y=updateBlock(app,x,y,w)+6
 W.heading(D.title,x,y,w); y=y+30
 for i=1,n do
  local l=diagRows[i]
  if W.visible(y,18) then W.text(W.upper(l[1]),x,y+1,11,c.label,'label'); W.cell(l[2],x+130,y,w-130,12,c.text,'mono') end
  y=y+20
 end
 -- Réinitialiser tous les réglages : deux clics (le second dans les 4 s), la langue est gardée.
 y=y+14
 if W.visible(y,28) then
  local armed=app.real-(app.view and app.view.confirmReset or -1e9)<4
  local bw=math.min(w,math.max(320,W.buttonWidth(longer(L.t.ui.confirm,L.t.ui.resetAll),28)))
  if W.button('reset_all',armed and L.t.ui.confirm or L.t.ui.resetAll,x,y,bw,28,armed,nil,armed and 'danger' or nil) then
   if armed then app.resetAll(); app.view.confirmReset=-1e9 else app.view.confirmReset=app.real end
  end
 end
 return y+40
end
-- Contenu propre à certaines sections, dessiné avant ou après leurs réglages ; renvoie le bas.
local CUSTOM={}
local BEFORE={plan=true,log=true,desktops=true,overlay=true,hotkeys=true,editor=true}
function CUSTOM.plan(app,x,y,w) return planSummary(app,x,y,w) end
function CUSTOM.log(app,x,y,w) return radioLog(app,x,y,w) end
function CUSTOM.desktops(app,x,y,w) return desktopPanel(app,x,y,w) end
function CUSTOM.hotkeys(app,x,y,w) return y+W.message(L.t.ovui.keys,x,y,w,'ok')+6 end
function CUSTOM.test(app,x,y,w)
 y=missingClips(app,x,y+10,w)
 voiceTest(app,x,y,'sec_')
 return y+36
end
function CUSTOM.mute(app,x,y,w)
 y=y+10
 if W.visible(y,28) then
  local bw=math.min(w,math.max(220,W.buttonWidth(longer(L.t.ui.unmute,L.t.ui.mute),28)))
  if W.button('radio_mute',app.radioMuted and L.t.ui.unmute or L.t.ui.mute,x,y,bw,28,app.radioMuted) then app.toggleMute() end
 end
 y=y+38
 return y+W.message(L.t.home.silent,x,y,w,'mut')+6
end
-- Langues (Beta 2.3.0, src/packs.lua) : l'anglais (porté par l'app), puis chaque langue installée ou publiée : état,
-- version, actions (choisir, installer, mettre à jour, retirer, annuler) ; liste demandée à GitHub, lien vers le dépôt.
-- Bouton d'une ligne de langue, placé à gauche de right : abscisse et largeur (aucune fermeture par image).
local function packButton(label,right) local bw=math.max(90,W.buttonWidth(label,26)); return right-bw,bw end
local function packBusy(app) return app.packs.recoveryError~=nil or Packs.busy(app.packs) or not app.packPort or not app.packPort.ready end
local function languageLocked(m,code)
 local job=m and m.job
 return job and job.code==code and (job.phase=='placing' or job.phase=='removing' or job.phase=='removeReady')
end
local function packRow(app,x,y,w,code)
 local m=app.packs; local P=L.t.packs; local c=W.colors()
 local inst=m.installed[code]; local r=m.remote and m.remote[code]
 local view=code~='EN' and Packs.view(m,code) or nil
 -- Lors d'une reprise incomplète le choix enregistré est conservé pour le
 -- prochain démarrage. La puce indique la langue réellement chargée.
 local using=(m.recoveryError and L.lang or app.cfg.language)==code
 local name=Packs.name(m,code)
 local sx=x+math.min(w*0.3,110)
 W.cell(name,x+2,y+4,sx-x-10,13,using and c.cyanText or c.text,'body')
 if W.width(name,13,'body')>sx-x-10 then W.help(name,x,y,sx-x,35,3) end
 W.text(code,x+2,y+20,10,c.label,'mono')
 local state
 if code=='EN' then state=P.builtIn
 elseif view=='downloading' or view=='verifying' or view=='ready' or view=='removeReady' then state=P[view]
  -- Copie ou retrait en cours, par tranches (Beta 2.3.1) : avancement en pour cent.
  local done=Packs.progress(m,code)
  if done then state=string.format('%s · %d %%',state,math.floor(done*100)) end
 elseif view=='failed' then state=P.failed[m.job.error] or P.failed.net
 elseif view=='update' then state=string.format(P.updateTo,inst.version,r.version)
 elseif inst then state=string.format(P.installed,inst.version)
 elseif r then state=string.format(P.available,r.version)
 else state=P.notInstalled end
 if m.orphans[code] and not inst and (view==nil or view=='install') then state=L.t.packs.orphan end
 local stateCol=view=='failed' and c.dangerText or view=='update' and c.cyanText or c.muted
 -- Beta 2.3.2 : boutons à la largeur de leur libellé (au moins 90), de droite à gauche ; état jusqu'aux boutons, sur deux
 -- lignes s'il le faut (jamais réduit).
 local busy=packBusy(app)
 local right=x+w
 local left=x+w
 local phase=m.job and m.job.code==code and m.job.phase
 if phase=='downloading' or phase=='verifying' or phase=='staging' or phase=='ready' or phase=='removeReady' then
  local bx,bw=packButton(P.cancel,right); right=bx-10; left=bx
  if W.button('pack_cancel_'..code,P.cancel,bx,y+4,bw,26) then app.packAct('cancel',code) end
 elseif view=='install' or view=='update' or view=='failed' and r then
  local label=(view=='update' or view=='failed' and inst) and P.update or P.install
  local bx,bw=packButton(label,right); right=bx-10; left=bx
  if W.button('pack_get_'..code,label,bx,y+4,bw,26,not busy,nil,busy and 'disabled' or 'primary') then app.packAct('install',code) end
 end
 if (inst or m.orphans[code] and not using) and not (view=='downloading' or view=='verifying' or view=='ready' or view=='removeReady') then
  local v=app.view; local key='remove_'..code
  local armed=v and app.real-(v[key] or -1e9)<4
  local bx,bw=packButton(longer(P.confirm,P.remove),right); right=bx-10; left=bx
  if W.button('pack_remove_'..code,armed and P.confirm or P.remove,bx,y+4,bw,26,armed,nil,busy and 'disabled' or armed and 'danger' or nil) and not busy then
   if armed then app.packAct('remove',code); v[key]=-1e9 elseif v then v[key]=app.real end
  end
 end
 if (code=='EN' or inst) and not using then
  local bx,bw=packButton(P.use,right); right=bx-10; left=bx
  if W.button('pack_use_'..code,P.use,bx,y+4,bw,26,false,nil,languageLocked(m,code) and 'disabled') then app.set('language',code) end
 elseif using then local cw=W.chipWidth(P.inUse); W.chip(P.inUse,right+10-cw,y+9,'c'); left=math.min(left,right+10-cw) end
 local sw=math.max(40,left-8-sx)
 local lines=W.lines(state,sw,11,'body')
 if #lines<=1 then W.cell(state,sx,y+11,sw,11,stateCol,'body')
 else W.cell(lines[1],sx,y+4,sw,11,stateCol,'body'); W.cell(#lines>2 and lines[2]..' '..lines[3] or lines[2],sx,y+19,sw,11,stateCol,'body') end
 W.rect(x,y+35,w,1,c.ruleSoft)
 return y+36
end
-- Garder l'explication en haut du volet, avant le curseur de taille de texte,
-- pour qu'elle reste visible dès le clic sur l'alerte dans une fenêtre basse.
local function packRecovery(app,x,y,w)
 local err=L.packRecovery()
 y=y+W.message(err.message,x,y,w,'er')+6
 if app.cfg.language~=L.lang and L.lang=='EN' then
  y=y+W.message(string.format(err.fallback,Packs.name(app.packs,app.cfg.language)),x,y,w,'wn')+6
 end
 return y
end
function CUSTOM.languages(app,x,y,w)
 local m=app.packs; local P=L.t.packs
 if not m then return y end
 y=y+6
 if not m.recoveryError and app.cfg.language~='EN' and not m.installed[app.cfg.language] then
  y=y+W.message(string.format(P.missing,Packs.name(m,app.cfg.language)),x,y,w,'wn')+6
 end
 local codes={'EN'}
 local seen={EN=true}
 local function add(code) if not seen[code] then seen[code]=true; codes[#codes+1]=code end end
 for code in pairs(m.installed) do add(code) end
 for code in pairs(m.orphans) do add(code) end
 if m.remote then for code in pairs(m.remote) do add(code) end end
 add(app.cfg.language)
 table.sort(codes,function(a,b) if a=='EN' or b=='EN' then return a=='EN' and b~='EN' end return a<b end)
 for _,code in ipairs(codes) do
  if W.visible(y,36) then y=packRow(app,x,y,w,code) else y=y+36 end
 end
 y=y+8
 if m.phase=='checking' then y=y+W.message(P.checking,x,y,w,'mut')+6
 elseif m.phase=='failed' then y=y+W.message(P.failed[m.error] or P.failed.net,x,y,w,'wn')+6
 elseif not m.remote then y=y+W.message(P.none,x,y,w,'mut')+6 end
 if W.visible(y,28) then
  buttonRow(x,y,w,2,P.check,P.page)
  if W.button('pack_check',P.check,BX[1],BY[1],BW[1],28,false,nil,(m.phase=='checking' or not app.packPort or not app.packPort.ready) and 'disabled' or nil) then app.packAct('check') end
  if W.button('pack_page',P.page,BX[2],BY[2],BW[2],28) then app.packAct('page') end
 end
 y=y+buttonRow(x,y,w,2,P.check,P.page)+10
 return y+W.message(P.help,x,y,w,'mut')+6
end
-- Édition en jeu : ouvrir ou fermer depuis ici aussi, position du bouton, retour en haut au centre.
function CUSTOM.editor(app,x,y,w)
 local O=L.t.ovui; local cfg=app.cfg
 y=y+10
 if W.visible(y,28) then
  buttonRow(x,y,w,2,longer(O.closeEditor,O.openEditor),O.editorHome)
  if W.button('ed_toggle',app.editing and O.closeEditor or O.openEditor,BX[1],BY[1],BW[1],28,app.editing,nil,app.desktopAvailable==false and 'disabled') then app.toggleEditor() end
  if W.button('ed_home',O.editorHome,BX[2],BY[2],BW[2],28,false,nil,(cfg.editorX<0 and cfg.editorY<0) and 'disabled' or nil) then app.set('editorX',-1); app.set('editorY',-1) end
 end
 y=y+buttonRow(x,y,w,2,longer(O.closeEditor,O.openEditor),O.editorHome)+10
 local where=(cfg.editorX<0 and cfg.editorY<0) and O.editorAt or fmt('editorMoved',O.editorMoved,math.max(0,cfg.editorX),math.max(0,cfg.editorY))
 return y+W.message(where,x,y,w,'mut')+6
end
function CUSTOM.overlayActions(app,x,y,w)
 local O=L.t.ovui
 y=y+10
 local all=app.allLocked()
 local rh=buttonRow(x,y,w,3,longer(O.unlockAll,O.lockAll),O.transparent,O.solid)
 if W.visible(y,rh) then
  if W.button('ov_lockall',all and O.unlockAll or O.lockAll,BX[1],BY[1],BW[1],28,not all) then app.lockAll(not all) end
  if W.button('ov_transp',O.transparent,BX[2],BY[2],BW[2],28) then app.backgrounds('transparent') end
  if W.button('ov_solid',O.solid,BX[3],BY[3],BW[3],28) then app.backgrounds('solid') end
 end
 y=y+rh+10
 return y+W.message(O.howto,x,y,w,'mut')+6
end
function CUSTOM.overlay(app,x,y,w,sec)
 local O=L.t.ovui; local o=sec.overlay
 local key=idOf(o,'Locked')
 local locked=app.cfg[key]
 local rh=buttonRow(x,y,w,2,O.recenter,longer(O.unlock,O.lock))
 if W.visible(y,rh) then
  if W.button(idOf('ov_center_',o),O.recenter,BX[1],BY[1],BW[1],28) then app.recenter(o) end
  if W.button(idOf('ov_lock_',o),locked and O.unlock or O.lock,BX[2],BY[2],BW[2],28,not locked) then app.set(key,not locked) end
 end
 y=y+rh+10
 if not locked then y=y+W.message(O.howto,x,y,w,'ok')+6 end
 return y+4
end
-- Onglets inclinés (comme AdvancedIA) sous l'en-tête ; point orange : rôle de l'onglet coupé.
local function tabs(app,v,fw)
 local c=W.colors()
 local tx=12
 for _,tab in ipairs(Config.tabs) do
  local label=W.upper(L.t.nav[tab])
  local w=W.width(label,14,'display')+24
  local clicked,hover,pressed=W.hit(idOf('tab_',tab),tx,48,w,34)
  local cur=v.tab==tab
  local fill=cur and c.cyan or pressed and c.control or hover and c.block or nil
  if fill then W.quad(tx+8,48,tx+w+8,48,tx+w,82,tx,82,fill) end
  W.text(label,tx+12,56,14,cur and c.ink or hover and c.text or c.muted,'display')
  local role=Config.roles[tab]
  if role and not app.cfg[role] then W.circle(tx+w,57,3,c.warn) end
  if clicked then v.tab=tab end
  tx=tx+w+4
 end
 W.rect(0,82,fw,2,c.cyan)
end
-- Colonne de gauche : en tête l'onglet (ou le bureau) et l'interrupteur de son rôle, le nombre de sections actives ;
-- puis les sections groupées, chacune avec son interrupteur et le nombre de ses réglages modifiés.
local function column(app,v,tab,x,top,w,bottom)
 local c=W.colors()
 W.panel(x,top,w,bottom-top)
 local on,total=0,0
 -- Sections montrées comptées sur place (Config.shown, comme Config.shownOf, sans liste neuve à chaque image).
 for _,sec in ipairs(Config.sectionsOf[tab] or EMPTY) do
  if sec.master and Config.shown(sec,app.has) then total=total+1; if app.cfg[sec.master] then on=on+1 end end
 end
 local role=Config.roles[tab]
 local roleOn=not role or app.cfg[role]==true
 local count=fmt('sectionsOn',L.t.ui.sectionsOn,on,total)
 -- Beta 2.3.2 : titre de la colonne avant le nombre de sections ; barre réduite où les deux ne tiennent pas : nombre
 -- court (« 10/11 »).
 local countRight=role and x+w-48 or x+w-10
 local title=W.upper(tab=='overlays' and desktopName(app.desktop or 1) or L.t.nav[tab])
 if W.width(title,11,'label')+8+W.width(count,11,'mono')>countRight-(x+10) then count=fmt('sectionsShort','%d/%d',on,total) end
 W.cell(title,x+10,top+10,countRight-W.width(count,11,'mono')-8-(x+10),11,c.soft,'label')
 if role then
  W.right(count,x+w-48,top+10,11,c.label,'mono')
  local t=L.t.keys[role]
  W.settingSwitch(idOf('role_',tab),x+w-38,top+8,app,role,t and fmt(idOf('roleTip_',tab),'%s · %s',t[1],t[2]))
 else W.right(count,x+w-10,top+10,11,c.label,'mono') end
 W.rect(x,top+29,w,1,c.ruleHead)
 local listTop=top+30; local height=bottom-listTop-4
 local key=idOf('nav_',tab)
 local offset=W.scroll(v.scroll,key,x,listTop,w,height,v.heights[key] or 0)
 W.clip(x,listTop,w,height)
 local y=listTop+2-offset
 local cur=current(v,tab,app.has)
 for _,g in ipairs(Config.sections[tab]) do
  -- Groupe dont toutes les sections sont cachées (app facultative absente) : rien, pas même son titre.
  local any=false
  for _,sec in ipairs(g[2]) do if Config.shown(sec,app.has) then any=true end end
  if any then
   if W.visible(y,22) then W.text(W.upper(L.t.groups[g[1]] or g[1]),x+10,y+8,11,c.group,'label') end
   y=y+26
   for _,sec in ipairs(g[2]) do
    local shown=Config.shown(sec,app.has)
    if shown and W.visible(y,28) then
     local secOn=Config.sectionOn(app.cfg,sec)
     local n=modifiedIn(app,Config.sectionKeys(sec))
     -- Nom court dans la colonne quand le titre complet n'y tient pas.
     local short=L.t.sec[sec.id] and L.t.sec[sec.id][3]
     local name=short or secText(sec)
     -- Beta 2.3.2 : nom coupé par « … » (barre réduite) : le titre complet en infobulle.
     local count=n>0 and str(idOf('secN_',sec.id),n) or ''
     local room=w-56-(n>0 and W.width(count,11,'mono')+8 or 0)
     local tip=W.width(name,12,'sb')>room and (secText(sec)) or nil
     if W.nav(idOf('sec_',sec.id),name,x,y,w,cur==sec,not secOn or not roleOn,count,tip,28) then v.section[tab]=sec.id end
     if sec.master then W.settingSwitch(idOf('sec_sw_',sec.id),x+w-38,y+6,app,sec.master) end
    end
    if shown then y=y+28 end
   end
   y=y+4
  end
 end
 W.clip()
 v.heights[key]=y+offset-listTop+8
end
-- Volet de droite : titre, puces (bureau, état), interrupteur de la section, réinitialiser ; description, réglages
-- modifiés, message si la section (ou le rôle) est coupée ; puis ses réglages, grisés mais réglables si coupée.
local function pane(app,v,tab,sec,x,top,w,bottom)
 local c=W.colors()
 W.panel(x,top,w,bottom-top)
 local ix,iw=x+14,w-28
 local on=Config.sectionOn(app.cfg,sec)
 local role=Config.roles[tab]
 local roleOn=not role or app.cfg[role]==true
 local title,desc=secText(sec)
 local keys=Config.sectionKeys(sec)
 local n=modifiedIn(app,keys)
 local rw=0
 if n>0 then
  rw=math.max(130,W.width(W.upper(L.t.ui.reset),13,'display')+34)
  if W.button(idOf('reset_',sec.id),L.t.ui.reset,x+w-14-rw,top+9,rw,28,false,L.t.ui.resetTip,'outline') then resetKeys(app,keys) end
 end
 local limit=x+w-14-(rw>0 and rw+10 or 0)
 local state=sec.master and (on and L.t.ui.active or L.t.ui.inactive) or L.t.ui.always
 local stateKind=sec.master and (on and 'g' or 'a') or 'n'
 -- Étiquette « BUREAU n » : seulement sur les sections propres au bureau (bouton d'édition et évitement de SuperHUD :
 -- communs à tous les bureaux ; relecture du 15/11/2026).
 local scope=tab=='overlays' and sec.id~='hotkeys' and sec.id~='desktops' and sec.id~='editor' and sec.id~='superhudAvoid'
  and desktopName(app.desktop or 1) or nil
 local chipsW=W.chipWidth(state)+10+(scope and W.chipWidth(scope)+6 or 0)+(sec.master and 40 or 0)
 local upper=W.upper(title)
 local room=math.max(40,limit-ix-10-chipsW)
 local size=W.shrink(upper,room,22,15,'display')
 W.cell(upper,ix,top+10+(22-size)*0.5,room,size,c.text,'display')
 local cx=ix+math.min(W.width(upper,size,'display'),room)+10
 if scope then cx=cx+W.chip(scope,cx,top+14,'c')+6 end
 cx=cx+W.chip(state,cx,top+14,stateKind)+10
 if sec.master then
  local t=labelOf(sec.master)
  W.settingSwitch(idOf('pane_sw_',sec.id),cx,top+15,app,sec.master,t[2]~='' and t[2] or t[1])
 end
 -- Le titre reste fixe. La description et les avertissements défilent avec les contrôles,
 -- même dans une fenêtre basse au zoom maximal.
 local y=top+44
 local height=bottom-8-y
 local key=idOf('pane_',sec.id)
 local offset=W.scroll(v.scroll,key,ix,y,iw+8,height,v.heights[key] or 0)
 W.clip(ix,y,iw+8,height)
 y=y-offset
 local from=y
 if sec.custom=='languages' and app.packs and app.packs.recoveryError then y=packRecovery(app,ix,y,iw-6) end
 local dh=W.paragraph(desc,ix,y,iw,12,c.label)
 if n>0 then dh=dh+W.paragraph(fmt('modified',n==1 and L.t.ui.modifiedOne or L.t.ui.modifiedMany,n),ix,y+dh,iw,12,c.cyanText) end
 y=y+dh+8
 if not roleOn then y=y+W.message(fmt('roleOff',L.t.ui.roleOff,L.t.nav[tab]),ix,y,iw,'wn')+6
 elseif not on then y=y+W.message(sec.overlay and L.t.ui.overlayOff or tab=='overlays' and L.t.ui.overlaysOff or L.t.ui.sectionOff,ix,y,iw,'wn')+6 end
 W.rect(ix,y,iw,1,c.ruleHead); y=y+8
 local cy=y
 local custom=sec.custom and CUSTOM[sec.custom]
 if custom and BEFORE[sec.custom] then cy=custom(app,ix,cy,iw-6,sec) end
 local listFrom=cy
 for _,k in ipairs(sec.keys) do if Config.keyShown(k,app.has) then cy=cy+row(app,k,ix,cy,iw-6) end end
 local listEnd=cy
 if custom and not BEFORE[sec.custom] then cy=custom(app,ix,cy,iw-6,sec) end
 if #sec.keys==0 and not custom then cy=cy+W.message(L.t.ui.noOther,ix,cy,iw-6,'mut')+6 end
 -- Voile (comme AdvancedIA) : réglages d'une section ou d'un rôle coupés, toujours modifiables.
 if (not on or not roleOn) and listEnd>listFrom then W.rect(ix-2,listFrom,iw,listEnd-listFrom,c.veil) end
 W.clip()
 v.heights[key]=cy-from+12
end
-- En-tête : version (pastille), en bleu avec un petit bouton « Mettre à jour · x » quand une version plus récente est
-- publiée (comme AdvancedIA) : téléchargement partout, installation à l'arrêt. Version refusée :
-- bouton d'alerte, un clic ouvre l'onglet Diagnostic (de même après un échec : réseau, empreinte, écriture) ; pendant
-- l'installation, l'étape en cours. limit : bord gauche de la partie droite (le bouton s'y arrête, son texte réduit).
-- Renvoie la suite.
local AAI_VIEWS={aaiOld=true,aaiNewer=true,aaiMissing=true}
local function statusChip(str,x,limit)
 if W.chipWidth(str)<=limit-x then return x+W.chip(str,x,15,'c')+12 end
 if limit>x then
  W.cell(W.upper(str),x,17,limit-x,11,W.colors().cyanText,'cond')
  W.help(str,x,15,limit-x,18,4)
 end
 return limit+12
end
local function updateHeader(app,v,x,limit)
 local c=W.colors(); local U2=L.t.upd
 local u,port=app.updater,app.updatePort
 local Update=require('src/update')
 local view=u and port and port.ready and Update.view(u,app.updateStopped) or nil
 local offered=view and Update.offered(u) and u.release
 -- « v1.3.8 », mais « Beta 2.0.0 » tel quel (jamais « vBeta 2.0.0 ») ; refait seulement quand la version change.
 if v.versionOf~=app.version or not v.versionText then
  v.versionOf=app.version
  local version=tostring(app.version or '?'); if version:match('^%d') then version='v'..version end
  v.versionText=version
 end
 local version=v.versionText
 local vw=W.width(version,11,'mono')+10
 W.frameRect(x,15,vw,18,offered and c.cyan or c.rule); W.text(version,x+5,17,11,offered and c.cyanText or c.label,'mono')
 x=x+vw+8
 local failed=view and view:sub(1,3)=='err'
 if offered and (view=='available' or view=='driving' or AAI_VIEWS[view] or failed) then
  local r=u.release
  if v.updFor~=r.version or v.updLang~=L.stamp then v.updFor=r.version; v.updLang=L.stamp; v.updLabel=string.format(U2.header,r.version); v.updTip=string.format(U2.headerTip,r.version) end
  if AAI_VIEWS[view] or failed then
   local label=failed and U2.headerErr or U2.headerAai
   local bw=math.max(60,math.min(limit-x,W.width(W.upper(label),12,'display')+26+16)) -- icône d'alerte comprise
   if W.button('upd_header',label,x,12,bw,24,false,updateText(app,u,view),'danger','warn') then v.tab='diag' end
   return x+bw+12
  end
  -- Beta 2.3.0 : actif de partout (téléchargement en roulant, copie à l'arrêt).
  local bw=math.max(60,math.min(limit-x,200,W.width(W.upper(v.updLabel),12,'display')+26))
  if W.button('upd_header',v.updLabel,x,12,bw,24,true,v.updTip,'primary') then app.updateAct('install') end
  return x+bw+12
 end
 local busy=view and U2.busy[view]
 if busy and not Update.reported(u) then return statusChip(busy,x,limit) end
 return x+4
end
-- Beta 2.3.0 : pack de la langue choisie à installer ou à mettre à jour (src/packs.lua) : bouton « Installer Italiano » /
-- « Mettre à jour Italiano » à côté de celui de l'app, actif de partout (téléchargement en roulant, copie à l'arrêt) ;
-- pendant le travail, son étape ; en échec, bouton d'alerte qui ouvre l'onglet Radio et voix.
local function packHeader(app,v,x,limit)
 local m=app.packs
 local lang=app.cfg.language
 if not m or limit-x<60 then return x end
 if m.recoveryError then
  local err=L.packRecovery()
  local bw=math.min(limit-x,W.buttonWidth(err.title,24,'warn'))
  if W.button('pack_header',err.title,x,12,bw,24,false,err.message,'danger','warn') then
   v.tab='radio'; v.section.radio='languages'; v.scroll.pane_languages=0
  end
  return x+bw+12
 end
 if lang=='EN' then return x end
 local P=L.t.packs
 local view,r=Packs.view(m,lang)
 local name=Packs.name(m,lang)
 if view=='install' or view=='update' then
  local label=string.format(view=='install' and P.headerInstall or P.headerUpdate,name)
  local bw=math.max(60,math.min(limit-x,220,W.width(W.upper(label),12,'display')+26))
  if W.button('pack_header',label,x,12,bw,24,true,string.format(P.headerTip,name,r.version),packBusy(app) and 'disabled' or 'primary') then app.packAct('install',lang) end
  return x+bw+12
 end
 if view=='failed' then
  local job=m.job
  local label=string.format(P.headerUpdate,name)
  local bw=math.max(60,math.min(limit-x,220,W.width(W.upper(label),12,'display')+26+16))
  if W.button('pack_header',label,x,12,bw,24,false,P.failed[job.error] or P.failed.net,'danger','warn') then v.tab='radio'; v.section.radio='languages' end
  return x+bw+12
 end
 local busy=view and P[view]
 if busy then return statusChip(name..' · '..busy,x,limit) end
 return x
end
function M.draw(v,app)
 if not v.fonts then v.fonts=true; if W.fontDir~=app.fontDir then W.setFonts(app.fontDir) end end
 app.view=v
 L.set(app.cfg.language)
 -- Beta 2.3.2 : taille du texte choisie (seule échelle de la fenêtre ; la mise en page suit la largeur, src/kit.lua),
 -- appliquée au relâcher du bouton : pendant le glisser de son curseur, la fenêtre garde son échelle (sinon le curseur
 -- bougerait sous la souris).
 if not (v.textScale and ui.mouseDown(0)) then v.textScale=app.cfg.windowScale or W.defaultScale end
 W.textScale=v.textScale
 local f=W.begin('spe')
 local c=W.colors()
 local w,h=f.w,f.h
 -- En-tête (comme AdvancedIA) : logo de l'app en haut à gauche, nom en deux tons (« ENGINEER » couleur du casque),
 -- version, bureau, rôle si la place le permet ; à droite : liaison, radio coupée, langue, interrupteur général.
 W.rect(0,0,w,82,c.panel)
 local x=14
 if app.logo and (type(ui.drawImage)=='function' or type(ui.drawImage)=='cdata') then
  if pcall(ui.drawImage,app.logo,W.point(10,2),W.point(54,46)) then x=58 end
 end
 W.text('SPOTTER',x,10,23,c.text,'display')
 local bw=W.width('SPOTTER',23,'display')
 W.text('ENGINEER',x+bw,10,23,c.brand,'display')
 x=x+bw+W.width('ENGINEER',23,'display')+9
 -- Bord gauche de la partie droite (interrupteur, langue, liaison, radio coupée), dessinée ensuite.
 local chip,kind=M.linkChip(app.link)
 -- Fenêtre de réglages en jeu (comme SuperHUD) : petite croix à droite de l'interrupteur général.
 local cross=app.gameWindow and 34 or 0
 local langs=app.languages and app.languages() or {'EN'}
 -- Beta 2.3.2 : 38 px par langue, 152 au plus (place de 4 langues) : avec 5 langues ou plus, les cases rétrécissent
 -- (codes de 2 lettres, toujours lisibles) et l'en-tête garde la même place pour les boutons de mise à jour.
 local lw=math.min(38*#langs,152)
 -- Beta 2.3.2 (en-tête compacté, fenêtre étroite) : puces de la liaison et de la radio coupée réduites à leur point (texte
 -- en infobulle) quand la version ne tiendrait plus entre le nom et elles.
 local versionW=W.width(tostring(app.version or '?'),11,'mono')+28
 -- Réserver aussi le bouton d'action avant de décider s'il faut compacter la partie droite.
 if app.updater and app.updatePort and app.updatePort.ready and app.updater.release then versionW=versionW+72 end
 local recoveryW=app.packs and app.packs.recoveryError and W.buttonWidth(L.packRecovery().title,24,'warn')+12 or 0
 versionW=versionW+recoveryW
 local compact=x+versionW>w-12-cross-44-lw-14-W.dotChipWidth(chip)-(app.radioMuted and W.dotChipWidth(L.t.ui.mutedChip)+8 or 0)-12
 local chipW=compact and 22 or W.dotChipWidth(chip)
 local muteW=app.radioMuted and (compact and 22 or W.dotChipWidth(L.t.ui.mutedChip))+8 or 0
 local edge=w-12-cross-44-lw-14-chipW-muteW
 x=updateHeader(app,v,x,edge-12-recoveryW)
 x=packHeader(app,v,x,edge-12)
 local right=w-12
 if app.gameWindow then
  -- Ferme seulement cette fenêtre (la barre des applications de CSP la rouvre) ; les overlays restent.
  local clicked,hover=W.hit('close_window',right-28,12,28,28)
  if hover then W.rect(right-28,12,28,28,c.dangerBack,4) end
  local col=hover and c.dangerText or c.label
  W.line(right-19,21,right-9,31,col,1.6); W.line(right-9,21,right-19,31,col,1.6)
  W.help(L.t.ui.closeWindow,right-28,12,28,28,5)
  if clicked and app.closeGameWindow then app.closeGameWindow() end
  right=right-cross
 end
 W.settingSwitch('master',right-30,16,app,'enabled',L.t.keys.enabled[2])
 right=right-44
 local sel=1
 for i,code in ipairs(langs) do if code==app.cfg.language then sel=i end end
 local picked,reset=W.segment('lang',langs,right-lw,12,lw,24,sel)
 if reset then app.set('language',Config.index.language[2])
 elseif picked and langs[picked]~=app.cfg.language and not languageLocked(app.packs,langs[picked]) then app.set('language',langs[picked]) end
 right=right-lw-14
 local left=right-chipW
 if compact then W.dotChip('',left,15,kind); W.help(chip,left,15,chipW,18,4) else W.dotChip(chip,left,15,kind) end
 if app.radioMuted then
  left=left-muteW
  if compact then W.dotChip('',left,15,'r'); W.help(L.t.ui.mutedChip,left,15,22,18,4) else W.dotChip(L.t.ui.mutedChip,left,15,'r') end
 end
 -- Bureau, puis le rôle de l'app : chacun seulement s'il tient avant la partie droite (fenêtre étroite).
 if app.desktopAvailable~=false then
  local label=W.upper(desktopName(app.desktop or 1))
  local lw=W.width(label,12,'cond')+6
  if x+lw+Config.desktopCount*11<left-16 then
   W.text(label,x,16,12,c.cyanText,'cond')
   for n=1,Config.desktopCount do W.para(x+lw+(n-1)*11,19,8,8,n==(app.desktop or 1) and c.cyan or c.rule,2) end
   x=x+lw+Config.desktopCount*11+14
  end
 end
 if x+W.width(W.upper(L.t.appTitle),11,'label')<left-16 then W.label(L.t.appTitle,x,18) end
 tabs(app,v,w)
 local top=94
 if v.tab=='home' or v.tab=='diag' then
  -- Accueil et Diagnostic : pleine largeur, contenu qui défile.
  local x0,cw2=16,w-32-10
  local ch=h-top-10
  local key=idOf('page_',v.tab)
  local offset=v.scroll[key] or 0
  W.clip(x0,top,cw2+8,ch)
  local t0=top-offset
  local bottom=v.tab=='home' and home(app,x0,t0,cw2) or diag(app,x0,t0,cw2)
  W.clip()
  W.scroll(v.scroll,key,x0,top,cw2+10,ch,bottom-t0+10)
 else
  -- Beta 2.3.2 (paliers) : barre latérale pleine à partir de 900 px virtuels, réduite en dessous (200 : les noms des
  -- sections y gardent au moins la place de la 2.3.1 à 860 px, taille de la fenêtre par défaut).
  local navW=f.tier==3 and 228 or 200
  column(app,v,v.tab,12,top,navW,h-12)
  pane(app,v,v.tab,current(v,v.tab,app.has),12+navW+10,top,w-12-navW-10-12,h-12)
 end
 W.finish()
end
return M

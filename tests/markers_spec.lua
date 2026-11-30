-- Marqueurs de vigilance d'AILineStudio (Beta 2.2.0, src/markers.lua) : clé et fichier du contrat (exemple réel de sa
-- session, 30/11/2026), circuit vérifié, premier passage une fois par séance, puis seulement utile (voiture qui sort des
-- stands, danger après un virage aveugle) ; muet en pause, dans les stands, au ralenti, au départ, au premier tour de
-- course, trop tard, et pour la voiture regardée ; réponse au hello.
local Voice=require('src/voice')
local Say=require('src/say')
local Config=require('src/config')
local Timing=require('src/timing')
local Markers=require('src/markers')
local Spotter=require('src/spotter')
local check=require('tests/helpers').check
local T={}
local KEY='v=1;key=monza__monza_f1_2026;serial=1;count=5;m=0.0123:pitexit,0.1800:blind,0.4567:merge,0.6000:narrow,0.9500:other'
local FILE=table.concat({'; AILineStudio — marqueurs de vigilance (monza__monza_f1_2026)','','[MARKER_0]','POS=0.01235','KIND=pitexit',
 'NOTE=Sortie des stands','','[MARKER_1]','POS=0.18','KIND=blind','NOTE=Variante della Roggia','','[MARKER_2]','POS=0.4567',
 'KIND=merge','NOTE=','','[MARKER_3]','POS=0.6','KIND=narrow','NOTE=Ascari  étroit','','[MARKER_4]','POS=0.95','KIND=other',
 'NOTE=Parabolica',''},'\r\n')
local function radio()
 local port={play=function(p) return {p=p} end,playing=function() return false end,stop=function() end}
 local v=Voice.new(port)
 -- Clips présents (une annonce écrite seulement ne compte jamais comme entendue).
 local files={}
 for _,c in pairs(require('src/catalog').clips) do files['FR/'..c.FR]=true end
 return v,Say.new(v,files,'vox','FR',nil)
end
-- Annonce en file : clé exacte, ou toute annonce de marqueur (« marker:<genre>:<pos> ») pour « marker ».
local function queued(v,key) for _,q in ipairs(v.queue) do if q.key==key or key=='marker' and tostring(q.key):sub(1,7)=='marker:' then return q end end return nil end
-- Radio jouée jusqu'au bout (le faux port ne joue rien : chaque annonce finit à l'image suivante).
local function play(v,t) Voice.step(v,t); Voice.step(v,t+0.05) end
-- Joueur (indice 0) à 200 km/h sur une piste de 5000 m, en course (5 tours faits) ; autres voitures données.
local function scene(cars,opts)
 opts=opts or {}
 local v,s=radio()
 local F={cars={},count=#cars+1,player=0,isRace=opts.race~=false,trackLength=5000,started=true,laps=20,lap0=0,pitSpeed=80,
  me={damage={0,0,0,0,0},susp={0,0,0,0},hit=-1,tyres={{blown=false},{blown=false},{blown=false},{blown=false}},wheelsOut=0,cuts=0,lapValid=true}}
 F.cars[0]={valid=true,x=0,y=0,z=0,kmh=opts.kmh or 200,spline=opts.spline or 0.1,laps=opts.laps or 5,position=3,pitlane=opts.pitlane or false,name='Moi',lookX=0,lookZ=1,len=4.7,hit=-1}
 for k,c in ipairs(cars) do
  F.cars[k]={valid=true,x=0,y=0,z=0,kmh=c.kmh or 200,spline=c.spline,laps=5,position=k+3,pitlane=c.pitlane or false,name='Voiture '..k,retired=false,lookX=0,lookZ=1,len=4.7,hit=-1}
 end
 local link={state='connected',d=opts.d or {neutral=false,red=false,standing='none'},cars={}}
 for k,c in ipairs(cars) do if c.lc then local t={valid=true,incident=false,onTrack=true,still=0,spin=false,wrong=false}; for a,b in pairs(c.lc) do t[a]=b end; link.cars[k]=t end end
 local cfg=Config.defaults()
 local files={}
 local ctx={F=F,link=link,say=s,voice=v,cfg=cfg,timing=Timing.new(),now=0,real=0,trackKey=opts.track or 'monza__monza_f1_2026',
  recall=function(k) return k==Markers.KEY and (opts.key or KEY) or nil end,markersFile=function(key) files[#files+1]=key; return opts.file end}
 local m=Markers.new()
 Markers.read(m,ctx,0)
 return ctx,v,m,files
end
local function at(ctx,t) ctx.now=t; ctx.real=t end
function T.markers_key_and_file_follow_the_contract()
 local p=Markers.parse(KEY)
 check(p and p.key=='monza__monza_f1_2026' and p.serial==1 and p.count==5 and #p.list==5,'key read')
 check(p.list[1].pos==0.0123 and p.list[1].kind=='pitexit' and p.list[5].kind=='other','markers read in order')
 check(Markers.parse(KEY:gsub('^v=1','v=2'))==nil and Markers.parse('')==nil and Markers.parse(nil)==nil,'other version or nothing: ignored')
 local q=Markers.parse('v=1;key=x;serial=2;count=3;m=0.5:hairpin,1.7:blind,abc,0.2:narrow')
 check(#q.list==2 and q.list[1].kind=='other' and q.list[2].kind=='narrow','unknown kind said as other, unreadable position skipped')
 local f=Markers.parseFile('\239\187\191'..FILE)
 check(f and #f==5 and f[1].pos==0.01235 and f[1].note=='Sortie des stands' and f[3].note==nil and f[4].note=='Ascari  étroit','file read (BOM, CRLF, empty note)')
 local long=Markers.parseFile('[MARKER_0]\r\nPOS=0.3\r\nKIND=blind\r\nNOTE='..string.rep('é',30)..'\r\n[MARKER_1]\r\nPOS=0.1\r\nKIND=merge\r\n[OTHER]\r\nPOS=0.2\r\n')
 check(#long==2 and long[1].pos==0.1 and long[2].pos==0.3,'sorted by position, other sections ignored')
 check(#long[2].note<=Markers.NOTE+3 and long[2].note:sub(-3)=='…' and long[2].note:sub(1,2)=='é','long note cut on a character boundary')
 check(Markers.installed('[ABOUT]\r\nNAME=AILineStudio\r\n') and not Markers.installed('NAME=SetupLab') and not Markers.installed(nil),'manifest')
end
function T.markers_read_only_for_this_track()
 local ctx,_,m,files=scene({},{track='imola'})
 check(#m.list==0 and #files==0,'other track: nothing kept, file not read')
 local ctx2,_,m2,files2=scene({},{file=FILE})
 check(#m2.list==5 and m2.list[2].note=='Variante della Roggia' and #files2==1,'file used for the notes')
 Markers.read(m2,ctx2,0.5); Markers.read(m2,ctx2,3)
 check(#files2==1,'same publication: file read once')
 local ctx3,_,m3=scene({},{file='[MARKER_0]\r\nPOS=0.5\r\nKIND=blind\r\n'})
 check(#m3.list==5 and m3.list[1].kind=='pitexit','file behind the key (fewer markers): the key')
 local ctx4,_,m4=scene({})
 check(#m4.list==5,'no file: the key alone')
 -- Message « markers » : relu tout de suite, sans attendre la seconde.
 local key='v=1;key=monza__monza_f1_2026;serial=2;count=1;m=0.3000:blind'
 ctx4.recall=function() return key end
 Markers.onMessage(m4,'v=1;type=markers;key=monza__monza_f1_2026;serial=2;count=1;from=AILineStudio',0.1,'Beta 2.2.0')
 Markers.read(m4,ctx4,0.1)
 check(#m4.list==1 and m4.list[1].pos==0.3,'new publication read at once')
end
function T.markers_first_pass_once_per_session()
 -- Virage aveugle (0,18) à 400 m du joueur (0,10) à 200 km/h (7,2 s) : pas encore ; à 300 m (5,4 s) : dit.
 local ctx,v,m=scene({},{spline=0.10})
 at(ctx,1); Markers.step(m,ctx)
 check(not queued(v,'marker'),'400 m at 200 km/h: not yet')
 ctx.F.cars[0].spline=0.12; at(ctx,2); Markers.step(m,ctx)
 local q=queued(v,'marker')
 check(q and q.prio==3 and q.text:find('virage aveugle',1,true),'first pass: blind corner said ('..tostring(q and q.text)..')')
 check(q and q.ttl<=Markers.TTL and q.ttl<=300/(200/3.6)-1.5,'never said after the marker')
 play(v,2)
 check(#v.queue==0 and q and v.done[q.key],'heard')
 -- Dans la fenêtre : rien de plus ; au tour suivant, rien (déjà dit, rien d'utile).
 ctx.F.cars[0].spline=0.14; at(ctx,3); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.17; at(ctx,4); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.50; at(ctx,30); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.12; at(ctx,90); Markers.step(m,ctx)
 local blind=0; for _,x in ipairs(v.queue) do if tostring(x.key):sub(1,7)=='marker:' and x.text:find('aveugle',1,true) then blind=blind+1 end end
 check(blind==0,'next lap: not said again')
 -- Nouvelle séance : redit.
 Markers.reset(m); Markers.read(m,ctx,100)
 ctx.F.cars[0].spline=0.10; at(ctx,100); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.12; at(ctx,101); Markers.step(m,ctx)
 check(queued(v,'marker'),'new session: said again')
end
-- Premier passage pas entendu (périmé derrière une annonce plus urgente) : redit au passage suivant ; entendu : jamais.
-- Deux marqueurs du même genre : chacun le sien. Deux premiers passages à moins de M.SPACING s : le second attend.
function T.markers_first_pass_counted_once_heard()
 local key='v=1;key=monza__monza_f1_2026;serial=1;count=2;m=0.1800:blind,0.3000:blind'
 local ctx,v,m=scene({},{spline=0.12,key=key})
 at(ctx,1); Markers.step(m,ctx)
 check(queued(v,'marker'),'first blind corner queued')
 v.queue={}
 -- Jamais joué : M.HEARD s plus tard, oublié ; redit au tour suivant.
 ctx.F.cars[0].spline=0.5; at(ctx,40); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.12; at(ctx,100); Markers.step(m,ctx)
 local q=queued(v,'marker')
 check(q and q.key:find('0.1800',1,true),'not heard: said again next lap')
 play(v,100)
 -- Deuxième virage aveugle 25 s plus tard : le spotter vient de parler (M.BUSY), il attend ; 70 s plus tard, le sien
 -- (autre clé), dit.
 ctx.F.cars[0].spline=0.24; at(ctx,125); Markers.step(m,ctx)
 check(not queued(v,'marker'),'spotter spoke 25 s ago: second blind corner waits')
 ctx.F.cars[0].spline=0.5; at(ctx,140); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.24; at(ctx,170); Markers.step(m,ctx)
 local q2=queued(v,'marker')
 check(q2 and q2.key:find('0.3000',1,true),'second blind corner: its own call')
 play(v,170)
 ctx.F.cars[0].spline=0.5; at(ctx,190); Markers.step(m,ctx)
 ctx.F.cars[0].spline=0.12; at(ctx,260); Markers.step(m,ctx); ctx.F.cars[0].spline=0.24; at(ctx,290); Markers.step(m,ctx)
 check(not queued(v,'marker'),'both heard: never again this session')
 -- Espacement : deux marqueurs à 5 s l'un de l'autre au premier tour.
 local key2='v=1;key=monza__monza_f1_2026;serial=1;count=2;m=0.1800:blind,0.2000:narrow'
 local c2,v2,m2=scene({},{spline=0.12,key=key2})
 at(c2,1); Markers.step(m2,c2); play(v2,1)
 c2.F.cars[0].spline=0.14; at(c2,6); Markers.step(m2,c2)
 check(not queued(v2,'marker'),'second first pass 5 s later: kept for the next lap')
 c2.F.cars[0].spline=0.5; at(c2,30); Markers.step(m2,c2)
 c2.F.cars[0].spline=0.14; at(c2,95); Markers.step(m2,c2)
 local q3=queued(v2,'marker')
 check(q3 and q3.text:find('étroit',1,true),'said on the next lap')
end
function T.markers_said_again_only_when_useful()
 -- Deuxième passage à la sortie des stands (0,0123 ; le joueur à 300 m, 5,4 s) avec une voiture dans la voie à 80 km/h,
 -- 120 m avant le point (5,4 s) : « voiture qui sort des stands » ; sans elle, rien.
 local ctx,v,m=scene({{spline=0.9963,kmh=80,pitlane=true}},{spline=0.9523})
 m.said={{kind='pitexit',pos=0.0123}}
 at(ctx,1); Markers.step(m,ctx)
 local q=queued(v,'marker')
 check(q and q.prio==2 and q.text:find('sort des stands',1,true),'car leaving the pits as you pass: said ('..tostring(q and q.text)..')')
 local ctx2,v2,m2=scene({{spline=0.9963,kmh=80,pitlane=false}},{spline=0.9523})
 m2.said={{kind='pitexit',pos=0.0123}}
 at(ctx2,1); Markers.step(m2,ctx2)
 check(not queued(v2,'marker'),'no car in the pit lane: silent')
 local ctx3,v3,m3=scene({{spline=0.97,kmh=80,pitlane=true}},{spline=0.9523})
 m3.said={{kind='pitexit',pos=0.0123}}
 at(ctx3,1); Markers.step(m3,ctx3)
 check(not queued(v3,'marker'),'car in the pit lane far from you in time: silent')
 -- Virage aveugle déjà dit, voiture arrêtée 100 m après : redit, priorité 2.
 local ctx4,v4,m4=scene({{spline=0.20,kmh=0,lc={incident=true,still=3}}},{spline=0.12})
 m4.said={{kind='blind',pos=0.18}}
 at(ctx4,1); Markers.step(m4,ctx4)
 local q4=queued(v4,'marker')
 check(q4 and q4.prio==2 and q4.text:find('aveugle',1,true),'stopped car just after a blind corner: said again')
 local ctx5,v5,m5=scene({{spline=0.30,kmh=0,lc={incident=true,still=3}}},{spline=0.12})
 m5.said={{kind='blind',pos=0.18}}
 at(ctx5,1); Markers.step(m5,ctx5)
 check(not queued(v5,'marker'),'stopped car far after it: silent (the hazard call says it)')
end
function T.markers_silent_when_they_must_be()
 local function said(opts,prep)
  local ctx,v,m=scene({},opts)
  if prep then prep(ctx) end
  at(ctx,1); Markers.step(m,ctx)
  ctx.F.cars[0].spline=(opts.spline or 0.10)+0.02; at(ctx,2); Markers.step(m,ctx)
  return queued(v,'marker')~=nil
 end
 check(said({}),'reference: said')
 check(not said({pitlane=true}),'in the pit lane: silent')
 check(not said({kmh=30}),'slow: silent')
 check(not said({laps=0}),'first racing lap: silent')
 check(not said({},function(ctx) ctx.F.lap0=1; ctx.F.cars[0].laps=1 end),'formation lap counted by AC: still the first racing lap')
 check(not said({d={standing='form',neutral=true,red=false}}),'formation lap: silent')
 check(not said({d={standing='grid',neutral=false,red=false}}),'grid: silent')
 check(not said({d={standing='none',neutral=false,red=true}}),'red flag: silent')
 check(said({race=false,laps=0}),'practice: said from the first lap')
 check(not said({},function(ctx) ctx.F.started=false end),'session not started: silent')
 check(not said({},function(ctx) ctx.timing.cars[0]={ds=-1} end),'reversing: silent')
 check(not said({key='v=1;key=imola;serial=1;count=1;m=0.1800:blind'}),'markers of another track: silent')
 -- Trop tard : marqueur à 50 m à 250 km/h (0,7 s) au premier coup d'œil.
 local ctx,v,m=scene({},{spline=0.18-50/5000,kmh=250})
 at(ctx,1); Markers.step(m,ctx)
 check(not queued(v,'marker'),'too late to say it: silent')
end
-- Radio de la voiture regardée (réglages de src/spectator.lua) : jamais de marqueur ; réglage coupé : rien.
function T.markers_player_only_and_setting()
 for _,case in ipairs({{playerOnly=nil,markers=true,want=true},{playerOnly=false,markers=true,want=false},{playerOnly=nil,markers=false,want=false}}) do
  local ctx,v,m=scene({},{spline=0.12})
  ctx.markers=m; ctx.cfg.playerOnly=case.playerOnly; ctx.cfg.markers=case.markers
  local s=Spotter.new()
  at(ctx,1); local okS,errS=pcall(Spotter.step,s,ctx); check(okS,'spotter step: '..tostring(errS))
  check((queued(v,'marker')~=nil)==case.want,string.format('playerOnly=%s markers=%s',tostring(case.playerOnly),tostring(case.markers)))
 end
 check(require('src/spectator').OFF.markers==false,'watched car: markers off')
end
function T.markers_hello_answered()
 local m=Markers.new()
 local ack=Markers.onMessage(m,'v=1;type=hello;from=AILineStudio;release=Beta 1.0.0;caps=zones,geometry,markers,telemetry',10,'Beta 2.2.0')
 check(ack=='v=1;type=ack;from=SpotterEngineer;release=Beta 2.2.0','ack with the manifest version: '..tostring(ack))
 check(Markers.onMessage(m,'v=1;type=hello;from=AILineStudio',11,'Beta 2.2.0')==nil,'second hello within 2 s: no flood')
 check(Markers.onMessage(m,'v=1;type=hello;from=SpotterEngineer',20,'Beta 2.2.0')==nil,'own message: ignored')
 check(Markers.onMessage(m,'type=hello',20,'x')==nil and Markers.onMessage(m,nil,20,'x')==nil,'unreadable: ignored')
 check(Markers.ack('Beta 2.2;0=x')=='v=1;type=ack;from=SpotterEngineer;release=Beta 2.20x','separators removed')
end
return T

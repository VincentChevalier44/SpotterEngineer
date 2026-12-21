-- Composés de pneus (Beta 2.2.0) : genre (sec, intermédiaire, pluie), dureté, nom dit à la radio, choix des relais pour
-- la stratégie (src/strategy.lua). Module pur. Classement repris d'AdvancedIA (règle commune documentée avec sa session, 16/11/2026 : snapshot.lua tyres(),
-- startvar.lua M.hardness, runs.lua M.rank ; elle prévient de tout changement de ses tables) :
--   intermédiaire : nom court I ou INT, ou nom (court et long, minuscules) contenant « intermedia » ;
--   pluie : nom court W, ou nom avec un mot qui commence par « wet », « rain » ou « pluie », ou finit par « wet »
--   (21/12/2026 : « All Terrain » reste sec ; AdvancedIA cherche encore ces motifs n'importe où dans le nom) ;
--   tout le reste : sec ;
--   dureté (0 le plus tendre) : nom long en minuscules sans espaces, « - » ni « _ », premier motif trouvé dans l'ordre
--   de LONG ; sinon nom court (SHORT) ; sinon Cn (Pirelli) : 8 - n ; sinon inconnue.
local M={}
local LONG={{'hyper',0},{'ultra',1},{'extrasoft',2},{'supersoft',2},{'soft',3},{'medium',4},{'extrahard',6},{'superhard',6},{'hard',5}}
local SHORT={HYS=0,HS=0,US=1,ES=2,SS=2,S=3,M=4,H=5,EH=6,SH=6}
local function low(s) return type(s)=='string' and s:lower() or '' end
-- Noms découpés en mots pour le genre (relecture du 21/12/2026, REV-20 : « All Terrain » contient « rain » et passait
-- pour une gomme pluie) : « FullWet » devient « full wet », les séparateurs (espace, « - », « _ », chiffres)
-- restent des limites de mots.
local function words(s)
 if type(s)~='string' then return '' end
 return (s:gsub('(%l)(%u)','%1 %2'):lower())
end
-- « wet » au début ou à la fin d'un mot (« Wet », « wet_tyres », « fullwet ») ; « rain » et « pluie » au début d'un mot
-- seulement (« Rain », « rainy », jamais « terrain », « train » ni « drain »).
local function wetName(names)
 return names:find('%f[%a]wet') or names:find('wet%f[%A]') or names:find('%f[%a]rain') or names:find('%f[%a]pluie')
end
function M.kind(short,long)
 local s=type(short)=='string' and short:upper() or ''
 local names=' '..words(short)..' '..words(long)..' '
 if s=='I' or s=='INT' or names:find('intermedia',1,true) then return 'inter' end
 if s=='W' or wetName(names) then return 'wet' end
 return 'dry'
end
function M.hardness(short,long)
 local l=low(long):gsub('[%s%-_]','')
 if l~='' then for _,p in ipairs(LONG) do if l:find(p[1],1,true) then return p[2] end end end
 local s=type(short)=='string' and short:upper() or ''
 if SHORT[s] then return SHORT[s] end
 local n=tonumber(s:match('^C(%d)$') or '')
 if n then return 8-n end
 return nil
end
-- Nom dit à la radio (clip du catalogue) d'un composé : dureté ou genre ; 'tyreOther' (« l'autre composé ») sinon.
-- Le nom court d'AC est toujours écrit à côté.
local SPOKEN_LONG={{'hyper','tyreHyper'},{'ultra','tyreUltra'},{'extrasoft','tyreExtraSoft'},{'supersoft','tyreSuperSoft'},
 {'soft','tyreSoft'},{'medium','tyreMedium'},{'extrahard','tyreExtraHard'},{'superhard','tyreSuperHard'},{'hard','tyreHard'}}
local SPOKEN_SHORT={HYS='tyreHyper',HS='tyreHyper',US='tyreUltra',ES='tyreExtraSoft',SS='tyreSuperSoft',S='tyreSoft',
 M='tyreMedium',H='tyreHard',EH='tyreExtraHard',SH='tyreSuperHard'}
function M.spoken(short,long)
 local k=M.kind(short,long)
 if k=='inter' then return 'tyreInter' end
 if k=='wet' then return 'tyreWet' end
 local l=low(long):gsub('[%s%-_]','')
 if l~='' then for _,p in ipairs(SPOKEN_LONG) do if l:find(p[1],1,true) then return p[2] end end end
 local s=type(short)=='string' and short:upper() or ''
 if SPOKEN_SHORT[s] then return SPOKEN_SHORT[s] end
 local n=tonumber(s:match('^C(%d)$') or '')
 if n and n>=1 and n<=6 then return 'tyreC'..n end
 return 'tyreOther'
end
-- Nom court publié (pitplan, comme ac.getTyresName) : 8 caractères au plus, « ; », « = » et « , » remplacés par « _ »,
-- jamais vide ni caractère de contrôle.
function M.publishName(short)
 if type(short)~='string' then return '-' end
 local s=short:gsub('[;=,]','_'):gsub('%c','')
 -- Les noms du pont sont bornés en octets. Une coupure UTF-8 rendrait illisible tout le plan.
 if #s>8 then
  local n=8
  while n>0 and s:byte(n+1)>=128 and s:byte(n+1)<192 do n=n-1 end
  s=s:sub(1,n)
 end
 if s=='' then return '-' end
 return s
end
-- Écart de rythme (s/tour) d'un composé sur le composé monté, d'après l'adhérence de référence (DX_REF, DY_REF) :
-- même unité que les courbes d'usure (% d'adhérence), convertie par gripK (s par % d'adhérence perdu). Borné à
-- MAX_OFF du tour de base.
M.MAX_OFF=0.05
function M.gripOffset(mu,muRef,gripK,base)
 if not (mu and muRef and mu>0 and muRef>0 and gripK) then return nil end
 local off=-gripK*(mu/muRef-1)*100
 local cap=(base or 100)*M.MAX_OFF
 return math.max(-cap,math.min(cap,off))
end
-- Choix des relais neufs pour la stratégie : composés secs autorisés, avec une courbe d'usure et une adhérence connue,
-- le composé monté compris (lui aussi sec). car.compounds[index] = {index, short, long, kind, legal, curves={F,R}, mu}.
-- learned[index] : écart de rythme mesuré en course (s/tour sur le monté), prioritaire sur l'estimation.
-- Renvoie la liste {id, short, wearF, wearR, off} triée par indice et l'indice du monté, ou nil (moins de deux composés,
-- monté inconnu ou non sec, piste humide) : la stratégie garde alors le seul composé monté.
function M.choices(car,fitted,gripK,base,learned,wet)
 if wet or not car or not car.compounds or fitted==nil then return nil end
 local cur=car.compounds[fitted]
 if not cur or cur.kind~='dry' or cur.legal==false then return nil end
 local list={}
 for index=0,(car.compoundCount or 0)-1 do
  local c=car.compounds[index]
  if c and c.kind=='dry' and c.legal~=false and c.curves and (c.curves.F or c.curves.R) then
   local off
   if index==fitted then off=0
   else off=learned and learned[index] or M.gripOffset(c.mu,cur.mu,gripK,base) end
   if off then list[#list+1]={id=index,short=c.short,long=c.long,wearF=c.curves.F,wearR=c.curves.R,off=off} end
  end
 end
 -- Le monté doit être dans la liste (sans sa courbe, le plan ne pourrait plus jamais le remonter).
 local mine=false
 for _,c in ipairs(list) do if c.id==fitted then mine=true end end
 if #list<2 or not mine then return nil end
 return list,fitted
end
return M

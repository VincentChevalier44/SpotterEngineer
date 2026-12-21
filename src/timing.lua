-- Chronométrage par points de passage : chaque voiture garde l'instant où elle a franchi chacun des N points du tour
-- (interpolé entre deux images). Écart réel entre deux voitures = temps écoulé depuis que celle de devant est passée à
-- l'endroit où se trouve celle de derrière. Progression continue (tours + position sur le tour) suivie image par
-- image, robuste au décalage entre le passage de la ligne et le compteur de tours d'AC. Module pur.
local U=require('src/util')
local M={}
M.points=400
-- Un trou de plusieurs secondes n'est pas une trajectoire mesurée. Ne jamais interpoler
-- le passage de la ligne ou une portion manquante entre les deux extrémités.
M.maxGap=2
-- Zone de la ligne (part du tour de chaque côté de la spline 0) où la progression n'est jamais recalée d'un tour sur le
-- compteur d'AC : la ligne de chronométrage n'est pas exactement à la spline 0, et entre les deux le compteur a un tour
-- d'avance ou de retard (revue 1.3.2 : deux voitures de part et d'autre de la ligne avaient un tour d'écart, aucun écart
-- n'était connu à la ligne). Le recalage attend la sortie de la zone.
M.lineZone=0.1
function M.new() return {cars={},n=M.points} end
local function car(t,i)
 local c=t.cars[i]
 if not c then c={progress=nil,spline=0,time=0,cross={},seen=false,laps=U.ring(8),lastLap=-1,dirty=false}; t.cars[i]=c end
 return c
end
M.car=car
-- Remise à zéro (changement de session) : tout est oublié.
function M.reset(t) t.cars={}; t.interrupted=false end
-- Rupture locale (replacement, voiture perdue) ou générale (liaison interrompue).
-- Les anciens passages appartiennent souvent au tour précédent. Le rythme acquis reste valide.
local function interrupt(c)
 if not c.seen then return end
 U.wipe(c.cross)
 c.seen=false; c.progress=nil; c.ds=0; c.dirty=true; c.dirtyAt=nil
end
function M.interrupt(t)
 if t.interrupted then return end
 t.interrupted=true
 for _,c in pairs(t.cars) do interrupt(c) end
end
-- Une voiture : spline (0..1), laps (tours terminés), now (temps de simulation, s), valid (voiture lue), dirty (dans la
-- voie des stands ou sous neutralisation : le tour en cours ne compte pas dans le rythme ; dernier instant gardé,
-- c.dirtyAt, pour les écarts propres de M.gap). c.ds : dernier déplacement sur le tour (négatif : la voiture recule).
function M.update(t,i,spline,laps,now,valid,dirty)
 local c=car(t,i)
 t.interrupted=false
 if not valid or not U.finite(spline) or not U.finite(laps) or not U.finite(now) then interrupt(c); return c end
 local ds=U.wrap(spline-c.spline)
 if c.seen and (math.abs(ds)>0.05 or now<c.time or now==c.time and math.abs(ds)>1e-6 or now-c.time>M.maxGap or
   math.abs(laps+spline-c.progress-ds)>=1.5) then interrupt(c) end
 if dirty then c.dirty=true; c.dirtyAt=now end
 local fresh=laps+spline
 if not c.seen or c.progress==nil then
  c.progress=fresh; c.spline=spline; c.time=now; c.seen=true; c.ds=0
  return c
 end
 c.ds=ds
 local p0,p1=c.progress,c.progress+ds
 -- Dérive lente corrigée vers la valeur d'AC quand elles divergent de plus d'un demi-tour (compteur rattrapé), hors de
 -- la zone de la ligne.
 local off=math.abs(p1-fresh)
 if off>0.5 and off<1.5 and spline>M.lineZone and spline<1-M.lineZone then
  p1=p1+(fresh>p1 and 1 or -1); p0=p1-ds
  U.wipe(c.cross)
 end
 if ds>0 and now>c.time then
  local n=t.n
  local k0,k1=math.floor(p0*n),math.floor(p1*n)
  if k1-k0<=n then
   for k=k0+1,k1 do
    local f=(k/n-p0)/(p1-p0)
    c.cross[k%n]=c.time+(now-c.time)*f
   end
  end
 end
 c.progress=p1; c.spline=spline; c.time=now
 return c
end
-- Instant où la voiture a franchi en dernier la position (sur le tour) spline ; nil si inconnu.
function M.passedAt(t,i,spline)
 local c=t.cars[i]
 if not c or not c.seen then return nil end
 local n=t.n
 local x=(spline%1)*n
 local k=math.floor(x); local f=x-k
 local a=c.cross[k%n]; local b=c.cross[(k+1)%n]
 if not a then return nil end
 if b and b>=a and b-a<60 then return a+(b-a)*f end
 return a
end
-- Écart en temps de la voiture behind sur la voiture ahead (positif) ; laps : tours d'écart entiers (0 si même tour).
-- Renvoie gap (s) ou nil, laps. clean : écart propre seulement (nil si la voiture de devant a été dans la voie des
-- stands ou sous neutralisation depuis son passage à cet endroit : passage fait dans la voie avant son arrêt, écart
-- gonflé de tout l'arrêt).
function M.gap(t,ahead,behind,now,clean)
 local a,b=t.cars[ahead],t.cars[behind]
 if not a or not b or not a.seen or not b.seen then return nil,0 end
 local d=a.progress-b.progress
 if d>=1 then return nil,math.floor(d) end
 if d<0 then return nil,0 end
 local at=M.passedAt(t,ahead,b.spline)
 if not at then return nil,0 end
 local g=now-at
 if g<0 or g>600 then return nil,0 end
 if clean and a.dirtyAt and a.dirtyAt>=at and a.dirtyAt<=now then return nil,0 end
 return g,0
end
-- Écart sur la piste (quel que soit le tour) : voiture physiquement devant à moins d'un demi-tour.
function M.trackGap(t,ahead,behind,now)
 local a,b=t.cars[ahead],t.cars[behind]
 if not a or not b or not a.seen or not b.seen then return nil end
 local d=U.wrap(a.spline-b.spline)
 if d<=0 then return nil end
 local at=M.passedAt(t,ahead,b.spline)
 if not at then return nil end
 local g=now-at
 if g<0 or g>120 then return nil end
 return g
end
-- Tour terminé : temps du tour (s) gardé (8 derniers) s'il est propre (ni voie des stands ni neutralisation pendant
-- le tour) ; renvoie vrai s'il est gardé.
function M.lap(t,i,lapTime,laps)
 local c=car(t,i)
 if laps==c.lastLap then return false end
 c.lastLap=laps
 local dirty=c.dirty; c.dirty=false
 if not dirty and U.finite(lapTime) and lapTime>10 and lapTime<1800 then U.push(c.laps,lapTime); return true end
 return false
end
-- Rythme : médiane des k derniers tours propres (robuste à un tour lent isolé).
function M.pace(t,i,k)
 local c=t.cars[i]
 if not c or c.laps.n==0 then return nil end
 k=math.min(k or 3,c.laps.n)
 local list={}
 for j=1,k do list[j]=U.recent(c.laps,j) end
 return U.median(list,k)
end
return M

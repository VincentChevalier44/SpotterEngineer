-- Outils purs (aucune fonction de CSP) : bornes, nombres finis, moyennes glissantes, formats de temps, remise à neuf.
local U={}
function U.finite(x) return type(x)=='number' and x==x and x~=math.huge and x~=-math.huge end
function U.clamp(x,lo,hi) if x<lo then return lo elseif x>hi then return hi end return x end
-- Écart sur un tour fermé : différence de positions (0..1) ramenée dans ]-0,5 ; 0,5].
function U.wrap(d) d=d%1; if d>0.5 then d=d-1 end; return d end
-- Moyenne glissante exponentielle : v nil -> première valeur.
function U.ewma(v,x,k) if v==nil then return x end return v+(x-v)*k end
-- Médiane d'une liste (copie triée, la liste n'est pas modifiée).
function U.median(list,n)
 n=n or #list
 if n==0 then return nil end
 local t={}; for i=1,n do t[i]=list[i] end
 table.sort(t)
 if n%2==1 then return t[(n+1)/2] end
 return (t[n/2]+t[n/2+1])*0.5
end
-- Régression linéaire y=a+b*x sur des couples ; renvoie a, b, n (b=0 si un seul point ou x constant).
function U.linear(xs,ys,n)
 n=n or #xs
 if n==0 then return nil,0,0 end
 local sx,sy,sxx,sxy=0,0,0,0
 for i=1,n do local x,y=xs[i],ys[i]; sx=sx+x; sy=sy+y; sxx=sxx+x*x; sxy=sxy+x*y end
 local d=n*sxx-sx*sx
 if n<2 or math.abs(d)<1e-12 then return sy/n,0,n end
 local b=(n*sxy-sx*sy)/d
 return (sy-b*sx)/n,b,n
end
-- Tampon circulaire de taille fixe (aucune table créée après le premier tour).
function U.ring(size) return {size=size,n=0,at=0,v={}} end
function U.push(r,x) r.at=r.at%r.size+1; r.v[r.at]=x; if r.n<r.size then r.n=r.n+1 end end
-- k-ième valeur la plus récente (1 = la dernière).
function U.recent(r,k) if k>r.n then return nil end local i=(r.at-k)%r.size+1; return r.v[i] end
-- Temps au tour « 1:42.356 » (séparateur décimal donné). Arrondi au millième d'abord (minutes et secondes tirées du
-- même nombre entier de millièmes) : 119,9996 s donne « 2:00.000 », jamais « 1:60.000 ».
function U.lapTime(s,mark)
 if not U.finite(s) or s<=0 then return '-:--.---' end
 local ms=math.floor(s*1000+0.5)
 local m=math.floor(ms/60000)
 local out=string.format('%d:%06.3f',m,(ms-m*60000)/1000)
 if mark and mark~='.' then out=out:gsub('%.',mark) end
 return out
end
-- Formats prêts (pas de concaténation à chaque nombre affiché).
local FIXED={[0]='%.0f','%.1f','%.2f','%.3f'}
local SIGNED={[0]='%+.0f','%+.1f','%+.2f','%+.3f'}
-- Zéro négatif après arrondi (« -0.0 » pour -0,04) : écrit sans le signe moins (le format garde l'arrondi habituel).
local function unsigned0(out,plus)
 if out:find('^%-[0%.]+$') then return (plus and '+' or '')..out:sub(2) end
 return out
end
-- Écart signé « +1.2 » / « -0.45 » (décimales données).
function U.gap(s,decimals,mark)
 if not U.finite(s) then return '--' end
 local d=decimals or 1
 local out=unsigned0(string.format(SIGNED[d] or ('%+.'..d..'f'),s),true)
 if mark and mark~='.' then out=out:gsub('%.',mark) end
 return out
end
function U.fixed(s,decimals,mark)
 if not U.finite(s) then return '--' end
 local d=decimals or 1
 local out=unsigned0(string.format(FIXED[d] or ('%.'..d..'f'),s),false)
 if mark and mark~='.' then out=out:gsub('%.',mark) end
 return out
end
-- Tours « T12 », ou plage « T12 – T18 ».
function U.lapRange(a,b) if a==b then return string.format('T%d',a) end return string.format('T%d – T%d',a,b) end
-- État remis à neuf (changement de séance) : toutes les clés effacées, y compris celles qu'un état neuf n'a pas
-- (valeurs nil, clés ajoutées en cours de route), puis l'état neuf recopié ; keep : clés gardées (appris par circuit).
function U.refill(t,fresh,keep)
 local kept={}
 if keep then for _,k in ipairs(keep) do kept[k]=t[k] end end
 for k in pairs(t) do t[k]=nil end
 for k,v in pairs(fresh) do t[k]=v end
 if keep then for _,k in ipairs(keep) do t[k]=kept[k] end end
 return t
end
-- Longueur de piste minimale pour les distances (m) : jamais une division par une piste inconnue.
U.MIN_TRACK=500
-- Distance sur la piste (m) de b devant a (négative : derrière), par la position sur le tour. open : piste point à
-- point (jamais repliée : l'arrivée n'est pas juste derrière le départ).
function U.ahead(a,b,length,open)
 if open then return (b.spline-a.spline)*length end
 return U.wrap(b.spline-a.spline)*length
end
-- Table vidée sur place (table réutilisée d'une image à l'autre).
function U.wipe(t) for k in pairs(t) do t[k]=nil end return t end
-- Somme des valeurs t[a..b] (absentes : 0).
function U.sum(t,a,b) local s=0; for k=a,b do s=s+(tonumber(t[k]) or 0) end; return s end
return U

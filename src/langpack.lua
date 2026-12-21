-- Packs de langue (Beta 2.3.0, décision du pilote du 10/12/2026) : l'app porte l'anglais ; chaque autre langue arrive
-- par un pack téléchargé (dépôt SpotterEngineer-Languages) : textes de l'interface, phrases de la radio, règles des
-- nombres, voix (vox/<CODE>/). Un pack est une DONNÉE, jamais du code : un fichier texte « clé=valeur » lu ici, jamais
-- chargé comme du Lua.
-- Format (UTF-8) : une entrée par ligne « clé=valeur » ; lignes vides et lignes commençant par # ignorées ; dans la
-- valeur, \n vaut un retour à la ligne et \\ une barre oblique inverse ; la clé : lettres, chiffres, _ et points.
-- Familles de clés :
--   meta.code, meta.name, meta.version, meta.catalog, meta.voice, meta.femaleVoice : identité du pack ;
--   rule.decimal, rule.singular (one | lt2), rule.second, rule.seconds, rule.position, rule.positionSpoken,
--   rule.hundred (count | plain | words), num.1xx… num.9xx, num.1.<unité> : règles des nombres dits et écrits (src/say.lua, src/catalog.lua) ;
--   ui.<chemin> : textes de l'interface (chemin de la table de src/lang.lua, indices numériques compris) ;
--   note.<id> : précisions écrites de la radio (Catalog.notes) ; clip.<id> : texte d'une annonce ; file.<id> : nom de
--   son fichier dans vox/<CODE>/ (sans .wav ; par défaut celui de l'anglais) ; num.<n> : nombre en lettres (génération
--   des voix seulement).
local M={}
-- Bornes : un pack trop gros ou une clé hors format est refusé en entier (jamais à moitié lu).
M.maxBytes=1024*1024
M.maxLines=20000
M.families={meta=true,rule=true,ui=true,note=true,clip=true,file=true,num=true}
-- Code de langue : deux lettres majuscules (« FR », « IT »), seul nom de dossier accepté (vox/<CODE>, lang/<CODE>).
function M.validCode(code) return type(code)=='string' and code:match('^[A-Z][A-Z]$')~=nil end
local function unescape(v)
 return (v:gsub('\\(.)',function(c) if c=='n' then return '\n' elseif c=='\\' then return '\\' end return '\\'..c end))
end
function M.escape(v) return (tostring(v):gsub('\\','\\\\'):gsub('\n','\\n')) end
-- Chaque % d'un format doit être consommé, y compris les %% et le dernier caractère.
-- Les libellés statiques contenant un pourcentage brut (« 170 % ») ne sont pas des formats.
local function formatMarks(text)
 local marks,at={},1
 while true do
  local i=text:find('%',at,true)
  if not i then return table.concat(marks,' ') end
  local mark=text:match('^%%[-0-9.]*[sdf%%]',i)
  if not mark then return nil end
  marks[#marks+1]=mark
  at=i+#mark
 end
end
function M.sameFormat(text,base,static)
 if type(text)~='string' or type(base)~='string' then return false end
 if not base:find('%',1,true) and not text:find('%',1,true) then return true end
 local expected=formatMarks(base)
 if static and expected==nil then return not text:find('%%[-0-9.]*[a-zA-Z%%]') end
 return expected~=nil and formatMarks(text)==expected
end
-- Lecture : {meta={…},rule={…},ui={…},note={…},clip={…},file={…},num={…}} (ui à plat : chemin -> texte), ou nil et la
-- raison (ligne en cause).
function M.parse(text)
 if type(text)~='string' then return nil,'pack illisible' end
 if #text>M.maxBytes then return nil,'pack trop gros' end
 text=text:gsub('^\239\187\191','')
 local out={}; for f in pairs(M.families) do out[f]={} end
 local n=0
 for raw in (text..'\n'):gmatch('([^\n]*)\n') do
  n=n+1
  if n>M.maxLines then return nil,'pack trop long' end
  local line=raw:gsub('\r$','')
  if line~='' and not line:match('^%s*#') then
   local key,value=line:match('^([%w_%.]+)=(.*)$')
   if not key then return nil,'ligne '..n..' hors format' end
   local family,rest=key:match('^(%a+)%.(.+)$')
   if not family or not M.families[family] then return nil,'ligne '..n..' : famille inconnue' end
   out[family][rest]=unescape(value)
  end
 end
 if not M.validCode(out.meta.code) then return nil,'code de langue absent ou hors format' end
 return out
end
-- Textes de l'interface remis en tables imbriquées (« set.hazards.1 » -> t.set.hazards[1]).
function M.tree(flat)
 local root={}
 for path,value in pairs(flat or {}) do
  local t,parts=root,{}
  for part in path:gmatch('[^%.]+') do parts[#parts+1]=tonumber(part) or part end
  for k=1,#parts-1 do
   local p=parts[k]
   if type(t[p])~='table' then t[p]={} end
   t=t[p]
  end
  t[parts[#parts]]=value
 end
 return root
end
-- Table imbriquée mise à plat (export, comparaison) : chemin -> texte.
function M.flatten(t,prefix,out)
 out=out or {}
 for k,v in pairs(t) do
  local key=prefix and prefix..'.'..tostring(k) or tostring(k)
  if type(v)=='table' then M.flatten(v,key,out) else out[key]=v end
 end
 return out
end
-- Repli : chaque niveau d'une table de textes lit le niveau correspondant de base (l'anglais) pour une clé absente.
function M.fallback(t,base)
 if type(t)~='table' then return base end
 for k,v in pairs(base) do
  if type(v)=='table' then t[k]=M.fallback(t[k],v) end
 end
 return setmetatable(t,{__index=base})
end
-- Version « 1.2.3 » en nombres comparables, ou nil.
function M.version(text)
 if type(text)~='string' then return nil end
 local out={}
 for part in text:gmatch('[^%.]+') do local v=tonumber(part); if not v or v<0 or v~=math.floor(v) then return nil end; out[#out+1]=v end
 return #out>0 and out or nil
end
function M.newer(a,b)
 local x,y=M.version(a),M.version(b)
 if not x then return false end
 if not y then return true end
 for k=1,math.max(#x,#y) do local p,q=x[k] or 0,y[k] or 0; if p~=q then return p>q end end
 return false
end
return M

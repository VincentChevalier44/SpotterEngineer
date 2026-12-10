-- Packs de langue (Beta 2.3.0) : lecture du format texte (src/langpack.lua), refus d'un pack hors format, textes de
-- l'interface d'un pack avec l'anglais en repli (src/lang.lua, L.install), versions.
local Pack=require('src/langpack')
local L=require('src/lang')
local check=require('tests/helpers').check
local T={}
local PACK=table.concat({
 '# commentaire',
 'meta.code=IT','meta.name=Italiano','meta.version=1.0.2','meta.catalog=1',
 'rule.decimal=,','rule.second=secondo',
 'ui.appTitle=Spotter · Ingegnere',
 'ui.nav.home=Home IT',
 'ui.multi=riga 1\\nriga 2 \\\\ fine',
 'ui.upd.installed=Installato %d',
 'clip.green=Bandiera verde.',
 '',
},'\r\n')
function T.LANGPACK_PARSE()
 local p,why=Pack.parse('\239\187\191'..PACK)
 check(p~=nil,'pack read: '..tostring(why))
 check(p.meta.code=='IT' and p.meta.version=='1.0.2' and p.rule.decimal==',','meta and rules')
 check(p.ui['nav.home']=='Home IT' and p.clip.green=='Bandiera verde.','ui and clip entries (CRLF and BOM tolerated)')
 check(p.ui.multi=='riga 1\nriga 2 \\ fine','escapes: \\n and \\\\')
 check(Pack.escape('a\nb\\c')=='a\\nb\\\\c','escape is the inverse')
end
function T.LANGPACK_REFUSED()
 check(Pack.parse('meta.code=IT\nnot a line')==nil,'line without = refused')
 check(Pack.parse('meta.code=IT\nlua.x=os.exit()')==nil,'unknown family refused')
 check(Pack.parse('meta.code=it\n')==nil and Pack.parse('meta.code=../X\n')==nil and Pack.parse('ui.a=b\n')==nil,'code absent or out of format refused')
 check(Pack.parse(string.rep('#',Pack.maxBytes+1))==nil,'oversized pack refused')
 check(Pack.validCode('ES') and not Pack.validCode('ESP') and not Pack.validCode('E/') and not Pack.validCode(nil),'code: two capital letters')
end
function T.LANGPACK_UI_FALLBACK()
 local p=Pack.parse(PACK)
 check(L.install('IT',p),'pack installed')
 check(not L.install('EN',p) and not L.install('x',p),'English never replaced, bad code refused')
 L.set('IT')
 check(L.lang=='IT' and L.t.appTitle=='Spotter · Ingegnere' and L.t.nav.home=='Home IT','pack texts used')
 check(L.t.nav.spotter==L.base.nav.spotter and L.t.link.connected==L.base.link.connected,'missing keys fall back to English')
 check(L.has('IT') and not L.has('DE'),'installed languages known')
 check(L.t.upd.installed==L.base.upd.installed,'text with other format marks: English instead')
 L.set('EN')
end
function T.LANGPACK_VERSIONS()
 check(Pack.newer('1.0.10','1.0.9') and not Pack.newer('1.0.9','1.0.10') and not Pack.newer('1.0','1.0.0'),'numeric comparison')
 check(Pack.newer('1.0.0',nil) and not Pack.newer('x','1.0.0'),'nothing installed: any valid version is newer')
end
return T

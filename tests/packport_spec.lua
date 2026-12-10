-- Port des packs (src/packport.lua) sur l'imitation de CSP (tests/updatefake.lua) : extraction dans le dossier d'état,
-- comparaison, copie à l'arrêt dans l'app sans rechargement, retrait. L'imitation écrit le fichier « crucial » en
-- dernier sans créer son dossier, comme CSP (vu en jeu le 10/12/2026 : pack.txt seul dans lang/FR, jamais écrit).
if rawget(_G,'ac')==nil then rawset(_G,'ac',{}) end
local PackPort=require('src/packport')
local Update=require('src/update')
local Fake=require('tests/updatefake')
local check=require('tests/helpers').check
local T={}
local PREFIX=Update.prefix
local NAMES={'lang/FR/pack.txt','vox/FR/01_vert.wav','vox/FR/F/num/01_secondOne.wav','vox/FR/VOICE_CLIPS.md'}
local function packZip(f)
 return f.zip({[PREFIX..'lang/FR/pack.txt']='meta.code=FR\n',[PREFIX..'vox/FR/01_vert.wav']='vert',
  [PREFIX..'vox/FR/F/num/01_secondOne.wav']='une',[PREFIX..'vox/FR/VOICE_CLIPS.md']='liste'})
end
local function onFake(body)
 local f=Fake.install({})
 local steps=PackPort.stepFrames
 local ok,err=pcall(function()
  PackPort.stepFrames=false
  f.app('2.3.0')
  body(f,PackPort.new())
 end)
 PackPort.stepFrames=steps
 f.restore(); assert(ok,err)
end
function T.PACKPORT_CRUCIAL_ALONE_IN_ITS_FOLDER()
 onFake(function(f,p)
  check(p.ready,'port ready on the CSP imitation')
  local zip=packZip(f)
  -- L'imitation reproduit le piège : sans dossier créé d'avance, le fichier crucial seul dans son dossier échoue.
  local raw
  io.extractFromZipAsync(zip,f.state..'/raw',{crucial=PREFIX..'lang/FR/pack.txt'},function(e) raw=e end)
  check(raw=='Failed to open file','imitation: crucial file alone in its folder fails like CSP')
  local done,err=false,nil
  p.stage(zip,'FR',NAMES,function(e) done=true; err=e end)
  f.flush()
  check(done and err==nil,'pack staged, pack.txt included: '..tostring(err))
  local reloads=f.reloads
  local ok,why=p.place('FR',NAMES)
  check(ok,'pack copied into the app: '..tostring(why))
  check(f.files[f.root..'/lang/FR/pack.txt']=='meta.code=FR\n' and f.files[f.root..'/vox/FR/F/num/01_secondOne.wav']=='une','files in place')
  check(f.reloads==reloads,'no live reload during the copy')
  check(p.codes()[1]=='FR','installed language found')
  check(p.removePack('FR'),'pack removed')
  check(f.files[f.root..'/lang/FR/pack.txt']==nil and f.files[f.root..'/vox/FR/01_vert.wav']==nil and f.files[f.root..'/vox/FR/VOICE_CLIPS.md']==nil,'pack files deleted, clip list too')
 end)
end
function T.PACKPORT_KEEPS_OTHER_FILES_ON_REMOVE()
 onFake(function(f,p)
  f.files[f.root..'/vox/FR/mes_notes.txt']='perso'
  f.files[f.root..'/lang/FR/pack.txt']='meta.code=FR\n'; f.files[f.root..'/vox/FR/01_vert.wav']='vert'
  check(p.removePack('FR'),'pack removed')
  check(f.files[f.root..'/vox/FR/mes_notes.txt']=='perso','a file of the player that is not a clip is kept')
 end)
end
return T

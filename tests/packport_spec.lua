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
-- Beta 2.3.1 : copie par tranches (905 clips d'un coup figeaient l'image 5 s en jeu, 10/12/2026). Budget nul : un
-- fichier par tranche ; pack.txt en dernier ; surveillance de CSP tenue suspendue d'une tranche à l'autre (CSP la reprend
-- seule après quelques écritures : f.autoResume), rendue à la fin.
local function bigZip(f,n,text)
 local files={[PREFIX..'lang/FR/pack.txt']=text or 'meta.code=FR\n'}
 local names={'lang/FR/pack.txt'}
 for i=1,n do local rel=string.format('vox/FR/%02d_clip.wav',i); files[PREFIX..rel]='clip'..i; names[#names+1]=rel end
 return f.zip(files),names
end
local function staged(f,p,zip,names)
 local err=false
 p.stage(zip,'FR',names,function(e) err=e end)
 f.flush()
 return err
end
function T.PACKPORT_PLACE_IN_SLICES()
 onFake(function(f,p)
  local zip,names=bigZip(f,12)
  check(staged(f,p,zip,names)==nil,'pack staged')
  f.autoResume=2
  local reloads=f.reloads
  local w=p.placer('FR',names)
  local steps,last,early=0,-1,true
  local ok,why,info
  repeat
   ok,why,info=w.step(0)
   steps=steps+1
   if ok==nil then
    if f.files[f.root..'/lang/FR/pack.txt']~=nil then early=false end
    check(w.progress>last and w.progress<1,'progress moves on: '..tostring(w.progress))
    last=w.progress
    check(not f.watching,'CSP file watching still paused between two slices')
   end
  until ok~=nil or steps>100
  check(ok==true,'sliced copy done: '..tostring(why))
  check(steps==#names,'one file per slice with a zero budget: '..steps..' slices for '..#names..' files')
  check(early,'pack.txt only written by the last slice')
  check(f.files[f.root..'/lang/FR/pack.txt']=='meta.code=FR\n' and f.files[f.root..'/vox/FR/12_clip.wav']=='clip12','all files in place')
  check(f.reloads==reloads,'no live reload during a copy spread over frames')
  check(f.watching,'file watching given back at the end')
  check(info.copied==#names and info.slices==steps,'info: copied '..tostring(info.copied)..', slices '..tostring(info.slices))
  check(w.step(0)==nil,'a finished copy does nothing more')
 end)
end
function T.PACKPORT_PLACE_HELD_CLIP_FAILS_CLEANLY()
 onFake(function(f,p)
  -- Mise à jour du pack en usage : un clip ouvert par la radio ne peut pas être remplacé ; l'ancien pack.txt reste.
  f.files[f.root..'/lang/FR/pack.txt']='meta.code=FR\nold\n'
  f.files[f.root..'/vox/FR/03_clip.wav']='ancien'
  f.locked[f.root..'/vox/FR/03_clip.wav']=true
  local zip,names=bigZip(f,6)
  check(staged(f,p,zip,names)==nil,'pack staged')
  local w=p.placer('FR',names)
  local ok,why
  for _=1,50 do ok,why=w.step(0); if ok~=nil then break end end
  check(ok==false and why=='vox/FR/03_clip.wav','held clip: copy stopped on it ('..tostring(why)..')')
  check(f.files[f.root..'/lang/FR/pack.txt']=='meta.code=FR\nold\n','old pack.txt kept: the pack stays the old one')
  check(f.watching,'file watching given back after the failure')
 end)
end
function T.PACKPORT_PLACE_FAILS_HALFWAY()
 onFake(function(f,p)
  local zip,names=bigZip(f,6)
  check(staged(f,p,zip,names)==nil,'pack staged')
  f.failCopy='04_clip'
  local w=p.placer('FR',names)
  local ok,why
  for _=1,50 do ok,why=w.step(0); if ok~=nil then break end end
  check(ok==false and why=='vox/FR/04_clip.wav','copy refused halfway: '..tostring(why))
  check(f.files[f.root..'/lang/FR/pack.txt']==nil,'no pack.txt: the language is not installed')
  check(f.files[f.root..'/vox/FR/04_clip.wav']==nil and f.files[f.root..'/vox/FR/03_clip.wav']=='clip3','nothing half written, earlier clips in place')
  check(f.watching,'file watching given back after the failure')
 end)
end
function T.PACKPORT_REMOVE_IN_SLICES()
 onFake(function(f,p)
  f.files[f.root..'/lang/FR/pack.txt']='meta.code=FR\n'
  f.files[f.root..'/vox/FR/VOICE_CLIPS.md']='liste'
  f.files[f.root..'/vox/FR/mes_notes.txt']='perso'
  for i=1,8 do f.files[string.format('%s/vox/FR/F/%02d_clip.wav',f.root,i)]='c' end
  f.autoResume=2
  local reloads=f.reloads
  local w=p.remover('FR')
  local ok,why,info=w.step(0)
  check(ok==nil and f.files[f.root..'/lang/FR/pack.txt']==nil,'first slice: pack.txt deleted first')
  local steps=1
  while ok==nil and steps<50 do ok,why,info=w.step(0); steps=steps+1; if ok==nil then check(not f.watching,'watching paused between slices') end end
  check(ok==true and steps>2,'removal spread over '..steps..' slices: '..tostring(why))
  local left=0
  for path in pairs(f.files) do if path:find('/vox/FR/F/',1,true) then left=left+1 end end
  check(left==0 and f.files[f.root..'/vox/FR/VOICE_CLIPS.md']==nil,'clips and clip list deleted')
  check(f.files[f.root..'/vox/FR/mes_notes.txt']=='perso','a file of the player that is not a clip is kept')
  check(info.removed==8 and f.reloads==reloads and f.watching,'8 clips removed, no live reload, watching given back')
 end)
end
return T

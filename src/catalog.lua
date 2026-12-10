-- Catalogue des clips de voix : fichier par langue (vox/EN, vox/<CODE> des packs) et texte dit, pour chaque clip.
-- Beta 2.3.0 : l'app ne porte que l'anglais ; chaque autre langue vient d'un pack (src/langpack.lua, C.install) qui
-- donne ses textes, ses noms de fichiers (sinon ceux de l'anglais), ses précisions écrites et ses règles des nombres. Les annonces sont des
-- suites de clips (phrases composées) ; un clip absent du disque rend l'annonce écrite seulement (radio de l'overlay).
-- Les textes sont ceux réellement dits. Tous les clips sont générés par tools/generer_voix.py (ingénieur : même voix que
-- les clips d'origine 01 à 34, edge-tts fr-FR-HenriNeural et en-US-GuyNeural ; spotter : voix féminine, voir C.femaleVoices) ; liste : vox/VOICE_CLIPS.md, refaite par
-- tests/run.py à partir de ce fichier. Sous-dossiers : nombres (num/), durées (sec/), positions (pos/) ; bornes et
-- nombre de fichiers attendus définis ici seulement (C.maxNumber, C.maxTenths, C.maxPosition, C.fileCount).
local C={}
-- Langues disponibles : l'anglais, puis chaque pack installé (C.install), dans l'ordre d'installation.
C.languages={'EN'}
-- Sous-dossiers des clips dans vox/<LANGUE> (lus par src/port.lua, générés par tools/generer_voix.py).
C.subfolders={'','num/','sec/','pos/','F/','F/num/','F/sec/','F/pos/'}
-- Voix du spotter (Beta 2.0.0, choix du pilote : voix féminine, Denise en français, Jenny en anglais ; l'ingénieur garde
-- la voix masculine). C.spotterOnly : clips dits seulement par le spotter, en voix féminine à leur place. C.shared :
-- clips dits par les deux rôles (et mots des nombres), en voix masculine à leur place et féminine dans F/ ; nombres,
-- durées et positions aussi (F/num, F/sec, F/pos). Le spotter prend la version de F/ quand elle existe (src/say.lua).
C.femaleDir='F/'
-- Denise et non Vivienne (multilingue) : Vivienne lisait en anglais les nombres et les mots courts (« 7 » : « seven »,
-- constaté en jeu par le pilote le 14/11/2026, même avec la langue française déclarée).
C.femaleVoices={EN='en-US-JennyNeural'}
-- Voix de l'ingénieur (voix masculine), par langue (packs : meta.voice).
C.voices={EN='en-US-GuyNeural'}
-- Nombres dits de 0 à C.maxNumber (num/ ; jusqu'à C.maxSpoken avec le clip « cent »), durées de 0 à C.maxTenths
-- dixièmes de seconde (sec/).
C.maxNumber=99
C.maxSpoken=999
C.maxTenths=99
-- Signal d'ouverture de la radio (dossier de l'app).
C.toneFile='sounds/radio.wav'
-- id = {numéro, fichier EN, texte EN} (textes des autres langues : leur pack) ; numéros 114 et 193 libres (clips retirés, jamais réutilisés).
local list={
 {'green',1,'01_green',"Green flag, track is clear, push."},
 {'yellow',2,'02_yellow_single',"Yellow flag, slow down, no overtaking."},
 {'yellow2',3,'03_yellow_double',"Double yellow, major hazard ahead, be prepared to stop."},
 {'red',4,'04_red',"Red flag, session suspended. Box immediately."},
 {'white',5,'05_white',"White flag, slow vehicle ahead. Caution."},
 {'slippery',6,'06_yellow_red_stripes',"Slippery surface, watch your grip."},
 {'sc',7,'07_SC',"Safety car deployed. Catch the pack, no overtaking."},
 {'vsc',8,'08_VSC',"Virtual safety car. Watch your delta, keep it positive."},
 {'rs',9,'09_RS',"Rolling start, hold your position until the line."},
 {'ss',10,'10_SS',"Standing start, get on your grid spot."},
 {'blue',11,'11_blue',"Blue flag, let the faster car through."},
 -- Réservé (texte d'origine sur les limites de piste) : le noir et blanc d'AdvancedIA est le dernier avertissement
 -- avant disqualification (clip 125).
 {'blackWhite',12,'12_black_white',"Black and white flag, track limits warning. Keep it clean."},
 {'blackOrange',13,'13_black_orange',"Meatball flag, you have damage. Box for repairs."},
 {'black',14,'14_black',"Black flag. You are disqualified, box and switch off."},
 {'chequered',15,'15_chequered',"Chequered flag, session is over. Bring it home."},
 {'deltaNeg',16,'16_delta_negative',"Warning, your delta is negative. Slow down to avoid a penalty."},
 {'deltaPos',17,'17_delta_positive',"Delta is positive, keep this pace."},
 {'giveBack',18,'18_give_place_back',"You overtook under a yellow flag. Give the position back immediately to cancel the penalty."},
 {'penaltyThrottle',19,'19_penalty_throttle',"Penalty received, throttle cut."},
 -- Réservé (texte d'origine) : ni AC ni AdvancedIA ne donnent le compte d'infractions de limites de piste du joueur ;
 -- « encore une infraction et c'est la disqualification » ne peut donc pas être affirmé. Les coupes ont le clip 93.
 {'trackLimits',20,'20_track_limits_warning',"Warning, you exceeded track limits. One more strike and you're disqualified."},
 {'flash',21,'21_flash_received',"Flash received, the car ahead will move over."},
 {'fasterBehind',22,'22_faster_traffic_behind',"Faster traffic approaching from behind, hold your line."},
 {'stoppedAhead',23,'23_stopped_car_ahead',"Stopped car on track ahead, be careful."},
 {'aiMistake',24,'24_ai_mistake_ahead',"AI driver mistake ahead of you."},
 {'vscEnding',25,'25_vsc_ending_10s',"VSC ending in 10 seconds, get ready for the restart."},
 {'scIn',26,'26_sc_in_this_lap',"Safety car is in at the end of this lap."},
 {'pitOpen',27,'27_pit_window_open',"The pit window is now open."},
 {'pitClosing',28,'28_pit_window_closing',"The pit window is closing soon, time to box."},
 {'pitLaneClosed',29,'29_pit_lane_closed',"The pit lane is closed due to the neutralization."},
 {'stintLimit',30,'30_stint_limit',"Maximum stint time reached, you need to box."},
 {'drsOn',31,'31_drs_available',"DRS is available."},
 {'drsOff',32,'32_drs_disabled',"DRS disabled by race control."},
 {'rain',33,'33_rain_intensifying',"Rain is intensifying, we're getting wet tires ready for the next stop."},
 {'overtake',34,'34_overtake_mode',"Overtake mode is available."},
 -- Spotter
 {'fcy',35,'35_fcy','Full course yellow, slow down and keep your delta.'},
 {'carLeft',36,'36_car_left','Car left.'},
 {'carRight',37,'37_car_right','Car right.'},
 {'threeWide',38,'38_three_wide','Three wide, you\'re in the middle.'},
 {'clearLeft',39,'39_clear_left','Clear left.'},
 {'clearRight',40,'40_clear_right','Clear right.'},
 {'clear',41,'41_clear','Clear.'},
 {'stillThere',42,'42_still_there','Still there.'},
 {'pitExitClear',43,'43_pit_exit_clear','Pit exit is clear.'},
 {'pitExitTraffic',44,'44_pit_exit_traffic','Traffic at pit exit, careful.'},
 {'backmarker',45,'45_backmarker_ahead','Backmarker ahead.'},
 {'gapAhead',46,'46_gap_ahead','Gap ahead:'},
 {'gapBehind',47,'47_gap_behind','Gap behind:'},
 {'closing',48,'48_closing','You\'re closing.'},
 {'hesClosing',49,'49_hes_closing','He\'s closing on you.'},
 {'rivalPenalty',50,'50_rival_penalty','Penalty for the car'},
 {'wordAhead',51,'51_ahead','ahead.'},
 {'wordBehind',52,'52_behind','behind.'},
 -- Ingénieur
 {'push',53,'53_push_now','Push now, this is the moment.'},
 {'hold',54,'54_hold_station','Hold station, manage the gap.'},
 {'liftCoast',55,'55_lift_and_coast','Save fuel, lift and coast.'},
 {'fuelOk',56,'56_fuel_ok','Fuel is good to the end.'},
 {'fuelTarget',57,'57_fuel_target','Fuel target:'},
 {'boxThisLap',58,'58_box_this_lap','Box, box, this lap.'},
 {'boxNextLap',59,'59_box_next_lap','Box next lap.'},
 {'undercut',60,'60_undercut','Undercut is on.'},
 {'overcut',61,'61_overcut','Stay out, overcut.'},
 {'tyresCold',62,'62_tyres_cold','Tyres are cold, get some heat in.'},
 {'tyresHot',63,'63_tyres_overheating','Tyres overheating, look after them.'},
 {'tyresOk',64,'64_tyres_in_window','Tyres are in the window.'},
 {'brakesHot',65,'65_brakes_hot','Brakes are very hot.'},
 {'biasRear',66,'66_bias_rearward','Move brake bias rearward.'},
 {'biasFront',67,'67_bias_forward','Move brake bias forward.'},
 {'aeroDamage',68,'68_aero_damage','We see aero damage.'},
 {'abnormalWear',69,'69_abnormal_wear','Abnormal tyre wear.'},
 {'gripDown',70,'70_grip_dropping','Grip is dropping.'},
 {'gripUp',71,'71_track_improving','Track is improving.'},
 {'rainIn',72,'72_rain_expected','Rain expected in'},
 {'minutes',73,'73_minutes','minutes.'},
 {'tailwind',74,'74_tailwind_braking','Tailwind into braking, brake earlier.'},
 {'headwind',75,'75_headwind_braking','Headwind into braking, you can brake later.'},
 {'goodPace',76,'76_good_pace','Good pace, keep it up.'},
 {'losingTime',77,'77_losing_time','You\'re losing time'},
 {'brakeLater',78,'78_braking_early','You\'re braking too early.'},
 {'carrySpeed',79,'79_carry_more_speed','Carry more speed through the corner.'},
 {'mapSave',80,'80_map_save','Engine map to save.'},
 {'mapPush',81,'81_map_push','Engine map to push.'},
 {'seconds',82,'82_seconds','seconds.'},
 {'point',83,'83_point','point'},
 {'laps',84,'84_laps','laps.'},
 {'pitWindow',85,'85_pit_window','Pit window from lap'},
 {'toLap',86,'86_to_lap','to lap'},
 {'optimalLap',87,'87_optimal_lap','Optimal lap:'},
 {'plus',88,'88_plus','plus'},
 {'minus',89,'89_minus','minus'},
 {'targetDelta',90,'90_target_delta','Delta to target lap:'},
 {'atSector',91,'91_at_sector','in sector'},
 {'rivalPitted',92,'92_rival_pitted','Car ahead is pitting.'},
 {'trackCut',93,'93_track_cut','Track limits, watch your lines.'},
 -- Évènements d'AdvancedIA (annonces et panneau du pilote) qui n'avaient pas de voix.
 {'sessionResume',94,'94_session_resume',"Green flag, the session resumes. Leave the pits one after another."},
 {'redRestartSc',95,'95_restart_behind_sc',"Race resumes behind the safety car, no overtaking."},
 {'redRestartVsc',96,'96_restart_under_vsc',"Race resumes under VSC, keep your delta."},
 {'redRestartFcy',97,'97_restart_under_fcy',"Race resumes under full course yellow, keep your delta."},
 {'penaltyDelta',98,'98_penalty_delta',"Penalty, negative delta under the flag. Throttle cut."},
 {'penaltyPass',99,'99_penalty_overtake',"Penalty, overtaking under the flag. Throttle cut."},
 {'penaltyRed',100,'100_penalty_red_flag',"Penalty, you rejoined outside the pits after the red flag."},
 {'penaltyStop',101,'101_penalty_missed_stop',"Penalty, mandatory pit stop not served."},
 {'penaltyJump',102,'102_penalty_jump_start',"Penalty for a jump start, throttle cut."},
 {'drsIn',103,'103_drs_in',"DRS enabled in"},
 {'drsEnabled',104,'104_drs_enabled',"DRS enabled by race control."},
 {'trackWet',105,'105_track_wet',"The track is getting wet, rain tyres at the next stop."},
 {'trackDry',106,'106_track_dry',"The track is drying, back to slicks at the next stop."},
 {'pitWaived',107,'107_compound_rule_lifted',"Wet race, the compound change is no longer mandatory."},
 {'standingPit',108,'108_pit_lane_start',"You start from the pit lane."},
 {'formationLap',109,'109_formation_lap',"Formation lap, get back to your grid slot."},
 {'lightsOn',110,'110_lights_on',"Lights are coming on, get ready."},
 {'go',111,'111_go',"Go, go, go!"},
 {'jumpStart',112,'112_jump_start',"Jump start!"},
 {'scCall',113,'113_safety_car_called',"Safety car called, slow down and keep your delta."},
 {'driveThrough',115,'115_drive_through',"Penalty, drive-through."},
 {'penaltyPits',116,'116_back_to_pits',"Penalty, back to the pits."},
 {'lastLap',117,'117_last_lap',"This is the last lap!"},
 {'giveBackDone',118,'118_place_given_back',"Place given back, all good."},
 {'gridPlaced',119,'119_in_position',"You're in position."},
 {'gridPassed',120,'120_slot_passed',"You've passed your grid slot."},
 {'aiDq',121,'121_car_disqualified',"A car has been disqualified."},
 {'andBehind',122,'122_behind_gap',"Behind:"},
 {'defend',123,'123_defend',"Defend your position."},
 {'zoneGreen',124,'124_green_yellow_over',"Green, yellow is over."},
 {'lastWarning',125,'125_final_warning',"Final warning: the next offence disqualifies you."},
 -- Avis d'arrêt d'AdvancedIA (Beta 1.49, règles F1) : l'arrêt obligatoire ne compte qu'avec un autre composé sec.
 -- Textes vrais quel que soit le nombre d'arrêts obligatoires ; les composés sont écrits sur la radio (texte d'AdvancedIA).
 {'pitCompound',126,'126_change_compound',"Mandatory stop: change compound, or the stop won't count."},
 {'pitPlanSame',127,'127_plan_same_compound',"Your pit strategy has the same compound. Change it, or the stop won't count."},
 {'pitNotCounted',128,'128_stop_not_counted',"Stop not counted, same compound. The mandatory stop is still due."},
 {'pitValidated',129,'129_stop_validated',"Stop validated, compound change counted."},
 -- Reprise (AdvancedIA 1.50) : place figée du joueur (suivie du nombre), voiture à suivre (nom écrit, ou la voiture de
 -- sécurité), voiture à doubler pour reprendre sa place (nom écrit).
 {'restartPlace',130,'130_restart_position',"Restart position:"},
 {'behindSc',131,'131_behind_safety_car',"behind the safety car."},
 {'restartRetake',132,'132_retake_your_place',"Take your place back: pass the car ahead."},
 -- Position du joueur (ingénieur, à la ligne quand elle change ; « Tu es P7 » : vox/<LANGUE>/pos/07.wav), puis un
 -- conseil tiré de la course : voiture devant rattrapable, pneus à ménager, place gagnée dans le tour. Dernier tour
 -- (avec « Dernier tour ! » du spotter) : voiture devant à portée, voiture juste derrière, ou ramener la voiture.
 {'posReach',133,'133_within_reach',"He's within reach, push a little, you can do it."},
 {'posTyres',134,'134_mind_your_tyres',"Look after your tyres, take it a bit safer."},
 {'posGained',135,'135_nice_job',"Nice job."},
 {'lastReach',136,'136_last_lap_push',"He's within reach, give it everything!"},
 {'lastDefend',137,'137_last_lap_defend',"He's right behind you, close the door."},
 {'lastSafe',138,'138_last_lap_bring_home',"Bring it home, no risks."},
 -- Unités au singulier, choisies par src/say.lua selon la valeur dite (« 1,5 tour », « 1 lap ») ; une minute : nombre
 -- et unité dans le même clip (« une minute », féminin en français).
 {'secondOne',139,'139_second','second.'},
 {'lapOne',140,'140_lap','lap.'},
 {'oneMinute',141,'141_one_minute','one minute.'},
 -- Essais et qualifications (AdvancedIA 1.51, annonce 'fastCar') : une IA en tour lancé arrive derrière le joueur en
 -- tour de sortie ou de refroidissement.
 {'fastCar',142,'142_flying_lap_behind',"Car on a flying lap behind, let it through."},
 -- Bilan de fin de course (src/debrief.lua) : arrivée et place (spotter, puis « Tu es P2 »), places gagnées ou perdues
 -- et dépassements (après un nombre, accordés par src/say.lua), meilleur tour de la course, verdict de l'ingénieur.
 {'raceDone',143,'143_chequered_race_over',"Chequered flag, race over!"},
 {'raceOver',144,'144_race_over',"Race over."},
 {'placesGained',145,'145_places_gained',"places gained since the start."},
 {'placeGained',146,'146_place_gained',"place gained since the start."},
 {'placesLost',147,'147_places_lost',"places lost since the start."},
 {'placeLost',148,'148_place_lost',"place lost since the start."},
 {'placeKept',149,'149_same_place',"Same place as on the grid."},
 {'overtakes',150,'150_overtakes',"overtakes on track."},
 {'overtakeOne',151,'151_overtake',"overtake on track."},
 {'fastestLap',152,'152_fastest_lap',"And the fastest lap of the race!"},
 {'debriefWin',153,'153_debrief_win',"You won! A controlled race, well done, brilliant!"},
 {'debriefPodium',154,'154_debrief_podium',"On the podium, superb race, well done!"},
 {'debriefTop5',155,'155_debrief_top5',"Very nice race, well done."},
 {'debriefTop10',156,'156_debrief_top10',"Solid race, good job."},
 {'debriefComeback',157,'157_debrief_comeback',"Nice comeback, that's encouraging."},
 {'debriefTough',158,'158_debrief_tough',"Tough race, we'll go through it together."},
 {'debriefOther',159,'159_debrief_keep_going',"We keep improving, every race counts."},
 {'debriefDnf',160,'160_debrief_dnf',"Not classified this time, we go again."},
 {'debriefDq',161,'161_debrief_dq',"Disqualified. We'll talk about it at the debrief."},
 -- Radio vivante (1.3.0) : variantes d'une même annonce (of : clip de base du groupe, même sens, autre formulation) et
 -- ton de chaque clip (tone : neutral, calm, urgent, motivating, frustrated ; neutral sans précision). Une variante est
 -- un vrai clip (texte dit = texte écrit) ; src/say.lua choisit selon le ton demandé, jamais la même deux fois de suite.
 -- Le ton donne aussi la prosodie du clip (tools/generer_voix.py : débit et hauteur), jamais un style SSML.
 {'posGained_b',162,'162_great_move',"Great move, well done!",of='posGained',tone='motivating'},
 {'posGained_c',163,'163_nice_one',"Nice one, keep it going!",of='posGained',tone='motivating'},
 {'posGained_d',164,'164_clean_move',"Good job, clean move.",of='posGained'},
 {'goodPace_b',165,'165_good_pace_keep',"That's a good pace, keep it there.",of='goodPace'},
 {'goodPace_c',166,'166_great_lap',"Great lap, you're right on it!",of='goodPace',tone='motivating'},
 {'push_b',167,'167_push_come_on',"Come on, now's the time, push!",of='push',tone='motivating'},
 {'push_c',168,'168_need_to_push',"We need to push now.",of='push'},
 {'hold_b',169,'169_easy_manage',"Easy now, manage the gap, no risks.",of='hold',tone='calm'},
 {'hold_c',170,'170_under_control',"We're managing it, position is under control.",of='hold',tone='calm'},
 {'defend_b',171,'171_protect_position',"He's attacking, protect your position!",of='defend',tone='urgent'},
 {'defend_c',172,'172_cover_inside',"Cover the inside into the braking zones.",of='defend'},
 {'closing_b',173,'173_reeling_in',"You're reeling him in, keep going!",of='closing',tone='motivating'},
 {'closing_c',174,'174_gap_coming_down',"The gap is coming down.",of='closing'},
 {'hesClosing_b',175,'175_taking_time',"He's taking time out of you.",of='hesClosing'},
 {'hesClosing_c',176,'176_coming_back_hard',"He's coming back hard behind you!",of='hesClosing',tone='urgent'},
 {'clear_b',177,'177_all_clear',"All clear.",of='clear'},
 {'fasterBehind_b',178,'178_quicker_car_room',"Quicker car behind, give it room.",of='fasterBehind'},
 {'backmarker_b',179,'179_lapped_car_ahead',"Lapped car ahead, careful passing it.",of='backmarker'},
 -- Écarts et positions vivants : dans la seconde, écart stable, qui se creuse, place perdue en piste.
 {'inSecond',180,'180_within_a_second',"You're within a second, go for it!",tone='motivating'},
 {'inSecond_b',181,'181_under_a_second',"Under a second to the car ahead, you're in range.",of='inSecond'},
 {'heInSecond',182,'182_he_is_within_a_second',"He's within a second behind, watch your mirrors!",tone='urgent'},
 {'heInSecond_b',183,'183_under_a_second_behind',"He's under a second behind.",of='heInSecond'},
 {'gapStable',184,'184_gap_stable',"Gap is stable.",tone='calm'},
 {'pullingAway',185,'185_pulling_away',"You're pulling away, keep it up!",tone='motivating'},
 {'escaping',186,'186_he_is_pulling_away',"He's pulling away ahead."},
 {'posLost',187,'187_he_got_by',"He got by. Stay calm, we'll get him back.",tone='frustrated'},
 {'posLost_b',188,'188_shame_regroup',"Shame. Regroup, he's still within reach.",of='posLost',tone='frustrated'},
 {'posLost_c',189,'189_position_lost_focus',"Position lost. Stay focused.",of='posLost'},
 {'clearBehind',190,'190_nothing_behind',"Nothing behind, you can have a go."},
 -- Dangers devant, annoncés selon le temps pour les atteindre (src/hazards.lua) : nature, puis côté et conseil.
 {'spinAhead',191,'191_spin_ahead',"Car spinning ahead!",tone='urgent'},
 {'wrongWay',192,'192_wrong_way_ahead',"Car going the wrong way ahead!",tone='urgent'},
 {'stoppedAhead_b',194,'194_stopped_car_ahead',"Stopped car ahead!",of='stoppedAhead',tone='urgent'},
 {'onLeft',195,'195_on_the_left',"It's on the left.",tone='urgent'},
 {'onRight',196,'196_on_the_right',"It's on the right.",tone='urgent'},
 {'onMiddle',197,'197_on_the_racing_line',"Right on the racing line!",tone='urgent'},
 {'offTrack',198,'198_off_the_track',"Off the track."},
 {'passLeft',199,'199_go_left',"Go left.",tone='urgent'},
 {'passRight',200,'200_go_right',"Go right.",tone='urgent'},
 -- Accrochage entre deux voitures devant (contact suivi d'une forte perte de vitesse) : jamais « débris », qu'AC ne
 -- simule pas.
 {'tangleAhead',201,'201_contact_ahead',"Contact between cars ahead, careful!",tone='urgent'},
 -- Voiture qui arrive à côté depuis l'arrière, avant le côte à côte ; dépassement fini (la voiture est derrière).
 {'incomingLeft',202,'202_coming_up_left',"Coming up on your left!",tone='urgent'},
 {'incomingRight',203,'203_coming_up_right',"Coming up on your right!",tone='urgent'},
 {'clearPassed',204,'204_you_are_clear',"You're clear, you can move over."},
 -- Urgences du joueur (src/emergency.lua) : contact, choc, bilan des dégâts, crevaison, tête-à-queue et reprise.
 {'contact',205,'205_contact',"Contact!",tone='urgent'},
 {'wallHit',206,'206_big_hit',"Big hit! We're checking the damage.",tone='urgent'},
 {'damageNone',207,'207_no_damage',"No damage, you're fine, carry on.",tone='calm'},
 {'damageLight',208,'208_light_damage',"Light damage, you can carry on.",tone='calm'},
 {'damageMedium',209,'209_moderate_damage',"Moderate damage, the car's hurt. We'll keep an eye on it.",tone='frustrated'},
 {'damageHeavy',210,'210_heavy_damage',"Heavy damage. Box, box.",tone='urgent'},
 {'damageSuspension',211,'211_suspension_damage',"Suspension damage. Bring it back to the pits carefully.",tone='urgent'},
 {'puncture',212,'212_puncture',"Puncture! Bring it back to the pits slowly.",tone='urgent'},
 {'spunYou',213,'213_spun_brakes',"You've spun! Stay on the brakes, cars coming.",tone='urgent'},
 {'spunClear',214,'214_spun_clear',"You've spun. It's clear, go when you're ready.",tone='calm'},
 {'waitTraffic',215,'215_car_coming_wait',"Car coming, wait!",tone='urgent'},
 {'goNow',216,'216_clear_go',"It's clear, go now."},
 {'rejoinCareful',217,'217_careful_rejoining',"Careful rejoining, car coming!",tone='urgent'},
 {'youWrongWay',218,'218_you_are_wrong_way',"You're facing the wrong way! Turn around when it's clear.",tone='urgent'},
 {'stoppedYou',219,'219_you_are_stopped',"You're stopped on track, watch the traffic.",tone='urgent'},
 -- Stratégie argumentée (src/strategist.lua) : l'ingénieur décide seul et dit pourquoi.
 {'undercutGo',220,'220_going_for_undercut',"We're going for the undercut.",tone='motivating'},
 {'overcutStay',221,'221_stay_out_overcut',"Stay out, we'll do the overcut."},
 {'scBoxGain',222,'222_use_neutralisation',"Let's use the neutralisation.",tone='motivating'},
 {'stayOutNeutral',223,'223_stay_out_not_worth',"Stay out, a stop isn't worth it.",tone='calm'},
 {'coverThreat',224,'224_undercut_threat',"The car behind could try the undercut, push this lap!",tone='urgent'},
 {'coverStop',225,'225_he_pits_we_cover',"He's pitting, we cover."},
 {'noMoreStops',226,'226_no_more_stops',"No more stops, we go to the end.",tone='calm'},
 {'weGain',227,'227_gains_us_about',"That gains us about"},
 -- Centaines (nombres de 100 à 999, src/say.lua) : « cent » + reste, « deux » + « cent » + reste ; « one » + « hundred ».
 {'hundred',228,'228_hundred',"hundred"},
 -- Tour de formation avant un départ lancé (AdvancedIA 1.60, annonce « formation », extra 1) : la place se garde dans
 -- la file (le clip 109 parle de la grille : départ arrêté).
 {'formationRoll',229,'229_formation_rolling',"Formation lap, hold your place in the queue, it's a rolling start."},
 -- Drapeau bleu en deux temps et classe plus rapide (AdvancedIA 1.61, nuance des classes) ; bascule de pneus annoncée
 -- à l'avance (météo en direct d'AdvancedIA), suivie du nombre de minutes.
 {'blueAdvise',230,'230_blue_advise',"Faster car closing in, get ready to let it through."},
 {'blueClass',231,'231_faster_class',"Faster class behind, hold your line and let it through."},
 {'crossWet',232,'232_rain_tyres_in',"Rain tyres in"},
 {'crossDry',233,'233_slicks_in',"Back to slicks in"},
 -- SetupLab (Beta 2.0.0, app facultative, src/setuplab.lua) : verdict des tours d'essai, groupe de réglages changé, version prête.
 {'setupBetter',234,'234_setup_faster',"The new setup is faster, by"},
 {'setupWorse',235,'235_setup_slower',"The new setup is slower, by"},
 {'setupSame',236,'236_setup_same',"No clear difference with the new setup."},
 {'setupReady',237,'237_setup_ready',"New setup version ready, try it in the pits."},
 {'setupAero',238,'238_main_aero',"Main change: aero."},
 {'setupSprings',239,'239_main_springs',"Main change: springs."},
 {'setupDampers',240,'240_main_dampers',"Main change: dampers."},
 {'setupArb',241,'241_main_arb',"Main change: anti-roll bars."},
 {'setupHeight',242,'242_main_height',"Main change: ride height."},
 {'setupAlignment',243,'243_main_alignment',"Main change: alignment."},
 {'setupPressure',244,'244_main_pressures',"Main change: tyre pressures."},
 {'setupDiff',245,'245_main_diff',"Main change: differential."},
 {'setupBrakes',246,'246_main_brakes',"Main change: brakes."},
 {'setupGears',247,'247_main_gears',"Main change: gear ratios."},
 {'setupFuel',248,'248_main_fuel',"Main change: fuel load."},
 -- Arrêt obligatoire levé en course trop courte (AdvancedIA Beta 1.63).
 {'pitShort',249,'249_race_too_short',"Race too short, no mandatory stop."},
 -- Jaune d'avertissement (AdvancedIA Beta 1.63) : voiture lente au bord, dépassement permis.
 {'slowWarn',250,'250_warning_yellow',"Warning yellow, slow car on the edge of the track. Take care, overtaking allowed."},
 -- Course sprint (AdvancedIA 1.64, 100 km au plus) : arrêt obligatoire levé.
 {'pitSprint',251,'251_sprint_race',"Sprint race, no mandatory stop."},
 -- Départ interrompu (AdvancedIA 1.64) : un tour de plus, puis départ arrêté ou lancé.
 {'startDelayed',252,'252_start_aborted',"Start aborted, one more lap. Then a new standing start."},
 {'startDelayedRoll',253,'253_start_aborted_rolling',"Start aborted, one more lap. Then a rolling start."},
 -- Annonces ajoutées en Beta 2.1.1 (choix du pilote du 15/11/2026).
 {'limiter',254,'254_limiter',"Limiter, limiter!",tone='urgent'},
 {'pitReopened',255,'255_pit_lane_open',"Pit lane is open again."},
 {'giveBackNow',256,'256_give_back_now',"Give the place back now, or it's a penalty!",tone='urgent'},
 {'trackWarnOf',257,'257_track_limits_warning',"Track limits, warning"},
 {'outOf',258,'258_of','of'},
 {'trackLastWarn',259,'259_last_track_warning',"Last warning! Next cut is a penalty.",tone='urgent'},
 {'aheadRetired',260,'260_car_ahead_retired',"Car ahead has retired."},
 {'behindRetired',261,'261_car_behind_retired',"Car behind has retired."},
 {'onlyLeft',262,'262_only','Only'},
 {'timePenalty',263,'263_time_penalty',"Time penalty:",tone='calm'},
 {'penaltyMargin',264,'264_penalty_margin',"With the penalty, you need more of a gap to the car behind. Gap:",tone='motivating'},
 {'missedBox',265,'265_missed_box',"We missed the box, recalculating.",tone='calm'},
 {'behindPitting',266,'266_car_behind_pitting',"Car behind is pitting."},
 {'outBehind',267,'267_out_behind',"He's out behind you, at"},
 {'outAhead',268,'268_out_ahead',"He's out ahead of you, at"},
 {'raceFastestLap',269,'269_fastest_lap',"Fastest lap of the race, great job!",tone='motivating'},
 {'fitTyres',270,'270_we_fit',"We fit"},
 {'betterWith',271,'271_faster_on',"It would be faster on"},
 {'tyreHyper',272,'272_hypersofts',"the hypersofts."},
 {'tyreUltra',273,'273_ultrasofts',"the ultrasofts."},
 {'tyreExtraSoft',274,'274_extra_softs',"the extra softs."},
 {'tyreSuperSoft',275,'275_supersofts',"the supersofts."},
 {'tyreSoft',276,'276_softs',"the softs."},
 {'tyreMedium',277,'277_mediums',"the mediums."},
 {'tyreHard',278,'278_hards',"the hards."},
 {'tyreExtraHard',279,'279_extra_hards',"the extra hards."},
 {'tyreSuperHard',280,'280_superhards',"the superhards."},
 {'tyreC1',281,'281_c1',"the C1 tyres."},
 {'tyreC2',282,'282_c2',"the C2 tyres."},
 {'tyreC3',283,'283_c3',"the C3 tyres."},
 {'tyreC4',284,'284_c4',"the C4 tyres."},
 {'tyreC5',285,'285_c5',"the C5 tyres."},
 {'tyreC6',286,'286_c6',"the C6 tyres."},
 {'tyreInter',287,'287_intermediates',"the intermediates."},
 {'tyreWet',288,'288_wets',"the wets."},
 {'tyreOther',289,'289_other_compound',"the other compound."},
 -- Marqueurs de vigilance d'AILineStudio (Beta 2.2.0, src/markers.lua) : spotter, à l'approche du point posé par le
 -- pilote ; « rejoint de piste » : une voie qui rejoint la trajectoire hors sortie des stands (choix du pilote, 30/11/2026).
 {'markPitExit',290,'290_pit_exit_ahead',"Pit exit ahead."},
 {'markBlind',291,'291_blind_corner_ahead',"Blind corner ahead."},
 {'markMerge',292,'292_track_merge_ahead',"Track merge ahead."},
 {'markNarrow',293,'293_narrow_section_ahead',"Narrow section ahead."},
 {'markOther',294,'294_caution_point_ahead',"Caution point ahead."},
 {'markPitExitCar',295,'295_car_leaving_pits',"Car coming out of the pits ahead."},
}
-- Précisions écrites seulement sur la radio (jamais dites), par langue : format string.format (src/say.lua, Say.note).
C.notes={
 behind={EN='(behind %s)'},
 inMeters={EN='(in %d m)'},
 sidesFlipped={EN='Left / right swapped automatically (CSP track position).'},
 perLap={EN='/lap'},
 coverUndercut={EN='(cover the undercut)'},
 undercutMargin={EN='(ahead by %s s after the stops)'},
 neutralised={EN='(neutralised)'},
 debriefPlaces={EN='(start P%d → finish P%d)'},
 debriefBest={EN='(best lap %s)'},
 debriefPassed={EN='(passed %d times)'},
}
C.spotterOnly={
 'green','yellow','yellow2','slippery','sc','vsc','rs','ss','blue','blackWhite','blackOrange','black','chequered',
 'deltaNeg','deltaPos','giveBack','penaltyThrottle','flash','fasterBehind','stoppedAhead','aiMistake','vscEnding',
 'scIn','pitClosing','pitLaneClosed','stintLimit','drsOn','drsOff','fcy','carLeft','carRight','threeWide','clearLeft',
 'clearRight','clear','stillThere','pitExitClear','pitExitTraffic','backmarker','gapAhead','gapBehind','rivalPenalty',
 'wordAhead','wordBehind','trackCut','sessionResume','redRestartSc','redRestartVsc','redRestartFcy','penaltyDelta',
 'penaltyPass','penaltyRed','penaltyStop','penaltyJump','drsIn','drsEnabled','trackWet','trackDry','pitWaived',
 'standingPit','formationLap','lightsOn','go','jumpStart','scCall','driveThrough','penaltyPits','lastLap',
 'giveBackDone','gridPlaced','gridPassed','aiDq','andBehind','zoneGreen','lastWarning','pitCompound','pitPlanSame',
 'pitNotCounted','pitValidated','restartPlace','behindSc','restartRetake','fastCar','raceDone','clear_b',
 'fasterBehind_b','backmarker_b','gapStable','pullingAway','escaping','clearBehind','spinAhead','wrongWay',
 'stoppedAhead_b','onLeft','onRight','onMiddle','offTrack','passLeft','passRight','tangleAhead','incomingLeft',
 'incomingRight','clearPassed','formationRoll','blueAdvise','blueClass','pitShort','slowWarn','pitSprint',
 'startDelayed','startDelayedRoll','limiter','pitReopened','giveBackNow','trackWarnOf','outOf','trackLastWarn',
 'aheadRetired','behindRetired','markPitExit','markBlind','markMerge','markNarrow','markOther','markPitExitCar',}
-- lastReach commun (16/11/2026) : dit aussi par le spotter avec « Dernier tour ! » (src/position.lua, lastLapParts).
C.shared={
 'red','white','pitOpen','closing','hesClosing','boxThisLap','tyresCold','tyresHot','brakesHot','laps','lastDefend',
 'lastSafe','lastReach','closing_b','closing_c','hesClosing_b','hesClosing_c','inSecond','inSecond_b','heInSecond',
 'heInSecond_b','contact','wallHit','damageNone','damageLight','damageMedium','damageHeavy','damageSuspension','puncture','spunYou',
 'spunClear','waitTraffic','goNow','rejoinCareful','youWrongWay','stoppedYou','trackLimits','seconds','point',
 'secondOne','lapOne','hundred',}
C.clips={}
C.order={}
-- Groupes de variantes (1.3.0) : clip de base, puis ses variantes, dans l'ordre du catalogue. Tons connus.
C.groups={}
C.tones={neutral=true,calm=true,urgent=true,motivating=true,frustrated=true}
for k=1,#list do
 local r=list[k]
 local tone=r.tone or 'neutral'
 assert(C.tones[tone],'ton inconnu : '..tostring(tone))
 C.clips[r[1]]={id=r[1],number=r[2],EN=r[3]..'.wav',textEN=r[4],shipped=r[2]<=34,tone=tone,of=r.of}
 C.order[k]=r[1]
 if r.of then
  assert(C.clips[r.of] and not C.clips[r.of].of,'variante sans clip de base : '..r[1])
  local g=C.groups[r.of]; if not g then g={r.of}; C.groups[r.of]=g end
  g[#g+1]=r[1]
 end
end
C.isSpotterOnly={}; C.isShared={}
for _,id in ipairs(C.spotterOnly) do assert(C.clips[id],'clip du spotter inconnu : '..id); C.isSpotterOnly[id]=true end
for _,id in ipairs(C.shared) do assert(C.clips[id] and not C.isSpotterOnly[id],'clip commun inconnu ou en double : '..id); C.isShared[id]=true end
-- Nombres 0 à C.maxNumber (lus depuis les chiffres par la voix de la langue) : vox/<LANGUE>/num/NN.wav. Mots anglais :
-- textes de contrôle (tests).
local unitsEN={'zero','one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen'}
local tensEN={[2]='twenty',[3]='thirty',[4]='forty',[5]='fifty',[6]='sixty',[7]='seventy',[8]='eighty',[9]='ninety'}
function C.numberEN(n)
 if n<20 then return unitsEN[n+1] end
 local t,u=math.floor(n/10),n%10
 return u==0 and tensEN[t] or tensEN[t]..'-'..unitsEN[u+1]
end
function C.numberFile(n) return string.format('num/%02d.wav',n) end
-- Durée en dixièmes de seconde (0 à C.maxTenths : 0,0 à 9,9 s), nombre et unité dans un seul clip (lecture rapide des
-- écarts).
function C.secondsFile(tenths) return string.format('sec/%03d.wav',tenths) end
-- Position du joueur (1 à C.maxPosition, autant que de voitures dans le pont), « Tu es P7. » en un seul clip. Texte
-- écrit et dit par edge-tts : règles position et positionSpoken de la langue (« Pé 7 » en français, où « P7 » est
-- mal prononcé).
C.maxPosition=require('src/bridge_layout').maxCars
-- Centaines d'une langue aux mots propres (règle hundred = words : espagnol « cien », « ciento », « doscientos ») :
-- num/100.wav à num/900.wav (centaine exacte, lue depuis les chiffres) et num/1xx.wav à num/9xx.wav (mot dit avant le
-- reste, texte du pack num.1xx…).
-- « Un » accordé à l'unité qui suit (packs : num.1.<clip>, « una » avant « vuelta », « une » avant « seconde ») :
-- num/01_<clip>.wav ; sans lui, le nombre 1 (num/01.wav).
function C.oneFile(id) return 'num/01_'..id..'.wav' end
-- Unités au singulier qui peuvent recevoir un « un » accordé (src/say.lua, SINGULAR).
C.oneUnits={'lapOne','secondOne','placeGained','placeLost','overtakeOne'}
function C.oneWord(lang,id) local r=C.rules[lang]; return r and r.one and r.one[id] or nil end
function C.hundredFile(h,exact) return exact and string.format('num/%d00.wav',h) or string.format('num/%dxx.wav',h) end
function C.positionFile(n) return string.format('pos/%02d.wav',n) end
function C.positionText(lang,n) return string.format(C.rule(lang,'position'),n) end
function C.positionSpoken(lang,n) return string.format(C.rule(lang,'positionSpoken'),n) end
-- Clips de sécurité préchargés au lancement et au changement de langue (1.3.1, src/port.lua : radio instantanée) :
-- côte à côte, drapeaux et neutralisations, départ, box, dangers devant, urgences, virgule des écarts.
C.hot={'carLeft','carRight','threeWide','clearLeft','clearRight','clear','clear_b','stillThere','incomingLeft','incomingRight',
 'clearPassed','yellow','yellow2','red','sc','vsc','fcy','scCall','go','jumpStart','boxThisLap','stoppedAhead','stoppedAhead_b',
 'spinAhead','wrongWay','onLeft','onRight','onMiddle','offTrack','passLeft','passRight','tangleAhead','contact','waitTraffic',
 'goNow','spunYou','rejoinCareful','deltaNeg','blue','point'}
for _,id in ipairs(C.hot) do assert(C.clips[id],'clip préchargé inconnu : '..id) end
-- Nombre de fichiers attendus dans vox pour les langues données (défaut : toutes les langues disponibles) : annonces,
-- nombres, durées, positions, centaines d'une langue aux mots propres.
function C.fileCount(languages)
 local n=0
 for _,lang in ipairs(languages or C.languages) do
  n=n+#C.order+#C.shared+2*(C.maxNumber+1+C.maxTenths+1+C.maxPosition)
  if C.rule(lang,'hundred')=='words' then n=n+2*18 end
  for _,id in ipairs(C.oneUnits) do if C.oneWord(lang,id) then n=n+2 end end
 end
 return n
end
-- Chaque fichier attendu (« EN/01_green.wav », « EN/num/07.wav »…), donné à fn : clips présents (src/port.lua).
function C.eachFile(fn,languages)
 for _,lang in ipairs(languages or C.languages) do
  for k=1,#C.order do fn(lang..'/'..C.clips[C.order[k]][lang]) end
  for n=0,C.maxNumber do fn(lang..'/'..C.numberFile(n)) end
  for n=0,C.maxTenths do fn(lang..'/'..C.secondsFile(n)) end
  for n=1,C.maxPosition do fn(lang..'/'..C.positionFile(n)) end
  -- Voix féminine du spotter : clips communs, nombres, durées, positions.
  for k=1,#C.shared do fn(lang..'/'..C.femaleDir..C.clips[C.shared[k]][lang]) end
  for n=0,C.maxNumber do fn(lang..'/'..C.femaleDir..C.numberFile(n)) end
  for n=0,C.maxTenths do fn(lang..'/'..C.femaleDir..C.secondsFile(n)) end
  for n=1,C.maxPosition do fn(lang..'/'..C.femaleDir..C.positionFile(n)) end
  if C.rule(lang,'hundred')=='words' then
   for h=1,9 do for _,exact in ipairs({true,false}) do
    fn(lang..'/'..C.hundredFile(h,exact)); fn(lang..'/'..C.femaleDir..C.hundredFile(h,exact))
   end end
  end
  for _,id in ipairs(C.oneUnits) do
   if C.oneWord(lang,id) then fn(lang..'/'..C.oneFile(id)); fn(lang..'/'..C.femaleDir..C.oneFile(id)) end
  end
 end
end
-- Règles des nombres par langue (packs : rule.*) : séparateur décimal écrit, accord au singulier (one : pour 1 seulement ;
-- lt2 : sous 2), unité des durées, texte écrit et dit de la position, façon de dire les centaines (count : « one
-- hundred » ; plain : « cent » seul de 100 à 199 ; words : clips propres, voir C.hundredFile). Une règle absente ou
-- refusée d'un pack : celle de l'anglais.
C.rules={EN={decimal='.',singular='one',second='second',seconds='seconds',position="You're P%d.",positionSpoken="You're P%d.",
 hundred='count',num={},one={}}}
C.ruleNames={'decimal','singular','second','seconds','position','positionSpoken','hundred'}
-- Valeurs permises d'une règle à choix.
local RULE_CHOICES={singular={one=true,lt2=true},hundred={count=true,plain=true,words=true}}
-- Version du catalogue (ensemble des annonces) : un pack fait pour une version plus ancienne reste utilisable (anglais
-- pour les annonces qui lui manquent) ; l'app propose alors sa mise à jour (src/packs.lua).
C.catalogVersion=1
function C.rule(lang,name)
 local r=C.rules[lang]
 local v=r and r[name]
 if v==nil then v=C.rules.EN[name] end
 return v
end
function C.has(lang) return C.rules[lang]~=nil end
-- Marques de format d'un texte (%s, %d, %.1f…), dans l'ordre : une valeur d'un pack ne passe à string.format que si
-- elle a exactement celles de l'anglais.
local function marks(v) local out={} for m in tostring(v):gmatch('%%[-0-9.]*[sdf%%]') do out[#out+1]=m end return table.concat(out,' ') end
-- Pack lu (src/langpack.lua, M.parse) installé pour sa langue : fichiers (file.<id>, défaut : nom anglais), textes
-- (clip.<id>, défaut : anglais), précisions écrites (note.<id>), règles, voix. Remplace une installation précédente de
-- la même langue. L'anglais n'est jamais remplacé.
function C.install(code,pack)
 if type(code)~='string' or not code:match('^[A-Z][A-Z]$') or code=='EN' or type(pack)~='table' then return false end
 local clip,file,note,rule,num=pack.clip or {},pack.file or {},pack.note or {},pack.rule or {},pack.num or {}
 for _,id in ipairs(C.order) do
  local c=C.clips[id]
  local f=file[id]
  c[code]=(type(f)=='string' and f:match('^[%w_%-]+$') and f or c.EN:sub(1,-5))..'.wav'
  c['text'..code]=type(clip[id])=='string' and clip[id]~='' and clip[id] or c.textEN
 end
 for id,n in pairs(C.notes) do
  local v=note[id]
  n[code]=type(v)=='string' and marks(v)==marks(n.EN) and v or n.EN
 end
 local r={num={},one={}}
 for _,name in ipairs(C.ruleNames) do
  local v=rule[name]
  if type(v)=='string' and v~='' then
   if RULE_CHOICES[name] and not RULE_CHOICES[name][v] then v=nil end
   if (name=='position' or name=='positionSpoken') and marks(v)~='%d' then v=nil end
   r[name]=v
  end
 end
 for h=1,9 do local v=num[h..'xx']; if type(v)=='string' and v~='' then r.num[h]=v end end
 for _,id in ipairs(C.oneUnits) do local v=num['1.'..id]; if type(v)=='string' and v~='' then r.one[id]=v end end
 if r.hundred=='words' then for h=1,9 do if not r.num[h] then r.hundred=nil; break end end end
 C.rules[code]=r
 local meta=pack.meta or {}
 C.voices[code]=meta.voice; C.femaleVoices[code]=meta.femaleVoice
 local known=false
 for _,l in ipairs(C.languages) do if l==code then known=true end end
 if not known then C.languages[#C.languages+1]=code end
 return true
end
-- Langue retirée (pack supprimé) : plus proposée ; ses champs restent sans effet.
function C.uninstall(code)
 if code=='EN' then return end
 C.rules[code]=nil
 for k=#C.languages,1,-1 do if C.languages[k]==code then table.remove(C.languages,k) end end
end
return C

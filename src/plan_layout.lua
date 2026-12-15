-- Stratégie des IA publiée par AdvancedIA (clé facultative, à côté du pont v2 : src/bridge_layout.lua). Fichier commun
-- aux deux apps, identique de part et d'autre. Une version d'AdvancedIA qui ne la publie pas la laisse à zéro
-- (planVersion 0) : le lecteur garde alors l'affichage du pont seul.
local L={}
L.version=1
L.key='ACAdvancedIA.Bridge.Plan.v1'
L.maxCars=61
L.fields={
 {'planVersion','int'},{'serial','uint'},{'mandatoryStops','int'},
 -- Tours prévus pour le leader (-1 : course au temps, inconnu).
 {'totalLaps','int'},
}
-- Par voiture (même indice que le pont). -1 : inconnu ou sans objet.
L.car={
 {'valid','bool'},
 -- Arrêts comptés pour la règle, arrêts obligatoires encore dus (-1 : pas de règle), tour visé pour l'arrêt dû.
 {'windowStops','int'},{'mandatoryOwed','int'},{'mandatoryLap','int'},
 -- Fenêtre de la règle, en tours de cette voiture : premier et dernier tour où un arrêt compte (-1 : pas de règle).
 {'windowFromLap','int'},{'windowToLap','int'},
 -- Prochain arrêt attendu (toutes causes), arrêts prévus jusqu'à l'arrivée (faits et à venir, obligatoire compris).
 {'stopLap','int'},{'totalStops','int'},
 -- Gomme montée et gomme prévue au prochain arrêt (nom court : C3, M, I…).
 {'compound','string',8},{'nextCompound','string',8},
 -- Usure mesurée (%), usure par tour (%), seuil d'arrêt en vigueur (%), risque (%), tours prévus du relais.
 {'wear','float'},{'wearRate','float'},{'wearLimit','float'},{'risk','float'},{'stintLaps','int'},
}
return L

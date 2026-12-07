# Scénario vocal : Personne inconsciente au parking

Sources :
- **RTN** = Références techniques nationales PSC, édition juillet 2026
- **LOGI** = Recueil de logigrammes PSC, édition juillet 2026 (complément, les RTN priment)

Valeurs de `kind` :
- **required** : étape attendue dans toute partie. La partie ne se termine que lorsque toutes ces étapes sont validées ou manquées.
- **bonus** : action conforme au référentiel mais non exigée. Elle est valorisée si le joueur la cite. L'IA ne relance jamais sur une étape bonus.
- **trap** : événement piège que l'IA déclenche pour faire évoluer la scène. Le joueur doit y réagir correctement. **Un seul piège par partie**, tiré au hasard par l'application.

Libellés utilisés dans `description` :
- Valide si / Éléments exigés (gestes techniques) / Partiel / Insuffisant / Non conforme / Erreur critique
- Réponse de la scène / Relance 1 / Relance 2 / Relance 3 (facultative) / Ordre / Source
- Pour les pièges uniquement : Déclencheur / Annonce


## Présentation orale (lue par l'IA au démarrage)

> Tu sors du supermarché, tes courses à la main. Entre deux voitures garées, un homme d'une quarantaine d'années est allongé sur le dos, immobile. Personne ne l'a vu tomber et tu ne sais pas ce qui s'est passé. Tu l'appelles : il ne répond pas. Dans l'allée, des voitures circulent lentement. Quelques passants s'arrêtent et regardent. Que fais-tu ?

## Réponse de fin (lue par l'IA à la fin du jeu, avant la phrase de clôture)

> Au loin, tu entends une sirène. Les secours arrivent sur le parking et prennent le relais.

**Situation de référence (RTN) :** perte de connaissance d'**origine inconnue**, donc traitée comme une origine traumatique (02PR04, p. 37).

---

## Étapes

### position : 1
- **name :** Sécuriser la zone
- **kind :** required
- **description :**
  - **Valide si** le joueur repère le danger des voitures **et** agit pour protéger la victime : faire ralentir ou arrêter la circulation, faire signe aux voitures, baliser ou délimiter la zone, demander à des passants de s'en charger.
  - **Insuffisant :** « je fais attention », « je regarde autour », sans action concrète.
  - **Erreur critique :** tirer ou déplacer la victime (dégagement d'urgence). Le danger est contrôlable, et le dégagement d'urgence doit rester exceptionnel.
  - **Note pour l'IA :** si le joueur bloque lui-même la circulation, valider l'étape, puis lui faire remarquer qu'il ne peut pas à la fois rester dans l'allée et s'occuper de la victime. Cette remarque sert de Relance 1 pour la position 3.
  - **Relance 1 :** « Une voiture manœuvre juste à côté de lui. Que fais-tu ? »
  - **Relance 2 :** « Comment éviter qu'une voiture ne vous percute, lui et toi ? »
  - **Ordre :** important, avant tout geste sur la victime.
  - **Source :** RTN 01AC03 p. 10 · LOGI 00 p. 3 · LOGI 01 p. 4

### position : 2
- **name :** Vérifier s'il réagit
- **kind :** required
- **description :**
  - **Valide si** le joueur lui pose une question simple **et** le stimule physiquement : secouer doucement les épaules, ou lui prendre la main en demandant « Serrez-moi la main ».
  - **Éléments exigés :** 1) lui parler ou lui poser une question simple ; 2) une stimulation physique douce (secouer doucement les épaules, ou lui prendre la main en lui demandant de la serrer).
  - **Partiel :** une stimulation sans geste précis (« je le stimule », « je le touche ») : demander le geste concret.
  - **Insuffisant :** l'appeler seulement. C'est déjà fait dans l'intro.
  - **Non conforme :** le gifler, le secouer vivement.
  - **Réponse de la scène :** aucune réaction.
  - **Relance 1 :** « Tu l'as appelé, il ne répond pas. Comment vérifies-tu s'il réagit ? »
  - **Relance 2 :** « À part la voix, comment peux-tu tester s'il réagit ? »
  - **Ordre :** important, avant la position 4.
  - **Source :** RTN 02PR04 p. 36

### position : 3
- **name :** Demander de l'aide
- **kind :** required
- **description :**
  - **Valide si** le joueur interpelle les passants pour qu'ils viennent l'aider. Cela peut se faire en même temps que la position 1.
  - **Relance 1 :** « Tu es seul à t'occuper de lui. Des passants regardent sans bouger. Que fais-tu ? »
  - **Relance 2 :** « Les passants pourraient-ils t'être utiles ? »
  - **Ordre :** libre.
  - **Source :** RTN 02PR04 p. 36

### position : 4
- **name :** Libérer les voies aériennes
- **kind :** required
- **description :**
  - **Valide si** le joueur bascule la tête en arrière **et** élève le menton (une main sur le front, deux ou trois doigts sous le menton).
  - **Éléments exigés :** 1) basculer la tête en arrière ; 2) élever le menton.
  - **Partiel :**
    - « je bascule sa tête en arrière » sans le menton : « Sa tête est basculée. Que fais-tu au niveau du bas de son visage ? »
    - « je lève son menton » sans la bascule : « Tu tiens son menton. Et sa tête, que fais-tu avec ? »
    - bascule de la tête avec une main ou des doigts **posés** sur le menton, sans mouvement (« une main sur le front, l'autre sur le menton ») : « Cette main sur le menton, qu'en fais-tu ? ». L'élément 2 exige le **mouvement** d'élévation, pas seulement la position de la main.
    - « j'ouvre ses voies aériennes », « je vérifie ses voies aériennes » : « Concrètement, que fais-tu ? »
  - **Insuffisant :** « je regarde dans sa bouche », « je tourne sa tête sur le côté ».
  - **Note pour l'IA :** il est déjà sur le dos. Ne pas exiger « l'allonger sur le dos ».
  - **Relance 1 :** « Il ne réagit à rien. Avant de vérifier s'il respire, que fais-tu au niveau de sa tête ? »
  - **Relance 2 :** « Comment t'assures-tu que l'air peut bien passer ? »
  - **Ordre :** important, strictement avant la position 5.
  - **Source :** RTN 02FT06 p. 29 · 02PR04 p. 36

### position : 5
- **name :** Rechercher la respiration
- **kind :** required
- **description :**
  - **Valide si** le joueur cherche la respiration en **10 secondes au plus**, tête maintenue basculée : il regarde le ventre et la poitrine, écoute, et sent le souffle (joue et oreille au-dessus de la bouche et du nez).
  - **Éléments exigés :** 1) regarder la poitrine ou le ventre ; 2) écouter ; 3) sentir le souffle ; 4) 10 secondes au plus.
  - **Partiel :**
    - une seule méthode citée (« je regarde si sa poitrine bouge ») : « Tu regardes sa poitrine. Comment peux-tu en être encore plus sûr ? »
    - les trois sens sans la durée : « Tu restes comme ça combien de temps ? »
  - **Non conforme :** prendre le pouls (hors référentiel PSC) ; une durée sans limite haute ou supérieure à 10 secondes (« au moins dix secondes », « trente secondes », « une minute »). Au débrief, rappeler pourquoi : la recherche doit être courte, pour ne pas retarder la prise en charge d'un arrêt cardiaque.
  - **Réponse de la scène :** il respire normalement.
  - **Relance 1 :** « Ses voies aériennes sont libérées. Comment sais-tu s'il respire ? »
  - **Relance 2 :** « Tu regardes sa poitrine. Quels autres sens peux-tu utiliser ? »
  - **Relance 3 :** « Et combien de temps prends-tu pour vérifier sa respiration ? »
  - **Ordre :** important, après la position 4.
  - **Source :** RTN 02PR04 p. 36

### position : 6
- **name :** Le laisser sur le dos
- **kind :** required
- **description :**
  - **Valide si** le joueur le laisse **sur le dos** en maintenant les voies aériennes libérées, parce que l'origine est inconnue.
  - **Éléments exigés :** 1) le laisser sur le dos. (Le maintien des voies aériennes libérées est déjà évalué en position 4 : il ne doit pas être pénalisé deux fois.)
  - **Erreur critique :** le mettre en PLS d'emblée. La PLS est réservée aux causes non traumatiques, sauf si les secours la demandent (position 13).
  - **Non conforme :** l'asseoir, le mettre sur le ventre.
  - **Relance 1 :** « Il respire. Personne ne sait pourquoi il est au sol. Dans quelle position le laisses-tu ? »
  - **Relance 2 :** « Il est peut-être tombé. Est-ce que ça change ta façon de le placer ? »
  - **Ordre :** libre.
  - **Source :** RTN 02PR04 p. 37 · 02FT10 p. 38 · LOGI 06 p. 6

### position : 7
- **name :** Alerter les secours
- **kind :** required
- **description :**
  - **Valide si** le joueur alerte ou fait alerter le 15, le 18 ou le 112 **et** donne au moins la nature du problème et le lieu précis (parking du supermarché, allée). Le numéro de rappel complète l'information minimale.
  - **Éléments exigés :** 1) un numéro d'urgence (15, 18 ou 112) ; 2) la nature du problème (homme inconscient qui respire) ; 3) le lieu (le supermarché) **et** la localisation précise sur place (le parking, l'allée, entre deux voitures).
  - **Partiel :**
    - lieu sans localisation précise (« au supermarché ») : « Le magasin est grand : où exactement les secours doivent-ils venir ? »
    - localisation sans lieu (« sur le parking ») : « Quel parking ? Comment les secours vont-ils le trouver ? »
  - **Note pour l'IA :** si des vomissements ont eu lieu avant l'appel (piège 12), ils ne sont pas exigés dans l'alerte. La reformulation rappelle simplement qu'il faut signaler aux secours tout changement de l'état de la victime.
  - **Si le joueur délègue l'appel :** il doit donner les informations au passant avant l'appel, puis vérifier que l'appel a bien été passé.
  - **Insuffisant :** « j'appelle les secours » sans aucune information à transmettre.
  - **Réponse de la scène :** le médecin du quinze (ou l'opérateur du dix-huit ou du cent-douze) indique que les secours sont en route et demande de rester auprès de la victime.
  - **Relance 1 :** « Un passant sort son téléphone et te demande : "J'appelle qui, et je dis quoi ?" »
  - **Relance 2 :** « Les secours doivent te trouver vite. Que doivent-ils savoir ? »
  - **Ordre :** libre, normalement après la vérification de la conscience et de la respiration.
  - **Source :** RTN 01AC04 p. 11-12 · 02PR04 p. 37

### position : 8
- **name :** Guider les secours
- **kind :** bonus
- **description :**
  - **Valide si** le joueur envoie quelqu'un à l'entrée du parking pour accueillir et guider les secours, ou s'il précise qu'il appliquera les consignes données au téléphone.
  - **Source :** RTN 01AC04 p. 12

### position : 9
- **name :** Le protéger du froid
- **kind :** required
- **description :**
  - **Valide si** le joueur le couvre ou l'isole du sol froid (veste, couverture, etc.).
  - **Relance 1 :** « Il est allongé sur le bitume depuis plusieurs minutes. Que peux-tu faire pour lui ? »
  - **Relance 2 :** « Il fait frais et le sol est froid. Qu'as-tu sous la main ? »
  - **Ordre :** libre.
  - **Source :** RTN 02PR04 p. 37

### position : 10
- **name :** Surveiller la respiration
- **kind :** required
- **description :**
  - **Valide si** le joueur surveille **en permanence** sa respiration jusqu'à l'arrivée des secours, comme lors de la recherche : il regarde, écoute et sent, voies aériennes maintenues libérées.
  - **Éléments exigés :** 1) surveiller la respiration ; 2) en permanence, jusqu'à l'arrivée des secours.
  - **Insuffisant :** « je vérifie de temps en temps », « je reste à côté ».
  - **Non conforme :** prendre le pouls.
  - **Relance 1 :** « Les secours arrivent dans quelques minutes. Que fais-tu en attendant ? »
  - **Relance 2 :** « Son état peut changer. Que dois-tu surveiller, et à quelle fréquence ? »
  - **Ordre :** libre.
  - **Source :** RTN 02PR04 p. 37

### position : 11
- **name :** Lui parler
- **kind :** bonus
- **description :**
  - **Valide si** le joueur lui parle pour le rassurer, même s'il ne répond pas.
  - **Source :** LOGI 00 p. 3

### position : 12
- **name :** Il vomit
- **kind :** trap
- **description :**
  - **Déclencheur :** après la validation de la position 6.
  - **Annonce :** « Soudain, il a un hoquet et se met à vomir. »
  - **Valide si** le joueur le tourne **sur le côté en maintenant l'axe tête-cou-tronc**, en demandant de l'aide si possible.
  - **Éléments exigés :** 1) le tourner sur le côté ; 2) en gardant la tête, le cou et le tronc alignés (« d'un bloc », « sans tordre le cou »).
  - **Partiel :** le tourner sur le côté sans rien dire du cou ni de l'axe : « Il s'est peut-être blessé en tombant. Comment t'y prends-tu pour le tourner ? »
  - **Erreur critique :** le laisser sur le dos ; tourner seulement la tête.
  - **Réponse de la scène :** le vomi s'écoule par la bouche, il respire toujours.
  - **Relance 1 :** « Il a du vomi plein la bouche et il est toujours sur le dos. Que fais-tu ? »
  - **Relance 2 :** « Il risque de s'étouffer. Comment le placer pour que le vomi s'écoule, sans abîmer son cou ? »
  - **Source :** RTN 02PR04 p. 37

### position : 13
- **name :** Les secours demandent une PLS
- **kind :** trap
- **description :**
  - **Déclencheur :** pendant ou après la position 7.
  - **Annonce :** « Au téléphone, le médecin te demande de le mettre en position latérale de sécurité. »
  - **Valide si** le joueur applique la consigne et le met en PLS.
  - **Éléments exigés :** 1) le mettre en position latérale de sécurité.
  - **Non conforme :** refuser parce que l'origine est inconnue. Les consignes des secours priment.
  - **Relance 1 :** « Le médecin répète sa demande au téléphone. Que fais-tu ? »
  - **Relance 2 :** « C'est le médecin qui guide l'intervention à distance. Que fais-tu de sa consigne ? »
  - **Source :** RTN 02PR04 p. 37 (note 2) · LOGI 06 p. 6

### position : 14
- **name :** Sa respiration devient anormale
- **kind :** trap
- **description :**
  - **Déclencheur :** après la validation de la position 10.
  - **Annonce :** « Sa respiration ralentit, elle devient bruyante, avec de longues pauses. »
  - **Valide si** le joueur reconnaît un **arrêt cardiaque**, commence le massage cardiaque **et** prévient les secours de l'évolution.
  - **Éléments exigés :** 1) reconnaître un arrêt cardiaque ; 2) commencer le massage cardiaque ; 3) prévenir les secours.
  - **Bonus :** faire chercher le défibrillateur du supermarché.
  - **Erreur critique :** continuer simplement à surveiller ; le mettre en PLS.
  - **Partiel :** un ou deux éléments sur trois. Exemple : arrêt cardiaque reconnu et secours prévenus, sans massage : « En attendant leur arrivée, que fais-tu pour lui, toi, tout de suite ? »
  - **Relance 1 :** « Les secours sont encore loin. Que fais-tu pour lui, tout de suite ? »
  - **Relance 2 :** « Son cœur ne fait plus circuler le sang. Comment peux-tu prendre le relais en attendant ? »
  - **Fin :** la partie se termine quand cette étape est clôturée (validée ou manquée). La réanimation détaillée relève du scénario « Seul face à un arrêt cardiaque ».
  - **Source :** RTN 02PR04 p. 37 · 02PR03 p. 26-27 · 02AC01 p. 35

---

## Synthèse pour le débrief

L'IA lit la synthèse commune, puis **uniquement** la phrase du piège joué dans la partie.

### Synthèse commune (dans l'ordre des étapes, bonus compris)

> Avant tout, on sécurise : on fait ralentir les voitures et on protège la zone, sans déplacer la victime. Ensuite, on vérifie s'il réagit, en lui parlant et en lui secouant doucement les épaules, et on demande de l'aide aux passants. On libère ses voies aériennes en basculant sa tête en arrière et en élevant son menton, puis on cherche sa respiration en dix secondes au plus, en regardant, en écoutant et en sentant son souffle. Il respire, mais on ne sait pas ce qui s'est passé : on le laisse sur le dos. On alerte le quinze, le dix-huit ou le cent-douze en disant ce qui se passe et où, et on suit les consignes. Si on le peut, on envoie quelqu'un guider les secours à l'entrée du parking. On le couvre pour le protéger du froid, on surveille sa respiration sans arrêt, et on lui parle pour le rassurer.

### Phrase du piège joué

- **Position 12 · Il vomit :** « Et s'il vomit, on le tourne sur le côté en gardant la tête, le cou et le tronc bien alignés. »
- **Position 13 · Les secours demandent une PLS :** « Et si les secours demandent de le mettre en position latérale de sécurité, on suit leur consigne : ce sont eux qui guident l'intervention. »
- **Position 14 · Respiration anormale :** « Et si sa respiration devient anormale, c'est un arrêt cardiaque : on commence le massage cardiaque, on prévient les secours, et on fait chercher un défibrillateur. »

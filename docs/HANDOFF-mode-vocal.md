# Passation : refonte du mode vocal (8 décembre 2026)

Ce document résume le travail fait le 8 décembre sur la branche `database-modifications-and-prompt`, les décisions prises et ce qu'il reste à faire. Il est destiné à l'équipe et à leurs sessions Claude Code, pour que chacun puisse reprendre une partie du travail.

À lire avec : [`CLAUDE.md`](../CLAUDE.md), [`prompt master voice.md`](../prompt%20master%20voice.md), [`db/data/prompts/`](../db/data/prompts/).

---

## 1. Objectif

Le mode vocal fonctionne comme une conversation entre le joueur et un LLM « cerveau ». Le joueur répond à l'oral, le LLM évalue sa réponse d'après une fiche scénario officielle, puis le relance ou fait avancer la scène. À la fin, il rédige un débrief.

Le flow :

```
[J'interviens] → games#create
   ├─ Game (mode "vocal", status "playing", trap_position tiré au hasard)
   ├─ Message assistant n°1 = scenario.description (aucun appel LLM)  → lu par le TTS
   │
   └─ boucle :
        micro → STT (gpt-4o-mini-transcribe) → Message user {role, texte}
             → job : appel LLM avec
                   system = master prompt + fiche scénario (prompt_voice) + référentiel + ÉTAT
                   historique = TOUTE la conversation (messages user + assistant)
             → JSON reçu → Message assistant {role, texte_a_dire, analyse, bilan}
             → l'écran se met à jour (Turbo Stream), le TTS lit texte_a_dire
        jusqu'à bilan.fin_partie == true
   │
   └─ status "finished", finished_at → job débrief
             → prompt_debrief + fiche + référentiel + ÉTAT FINAL + historique
             → JSON {debrief: "markdown"} → games.debrief → affiché sur games#show
```

Il n'y a **pas de score** et **pas de chrono** pour l'instant (le chrono viendra en bonus).

---

## 2. Décisions prises (et pourquoi)

| Décision | Pourquoi |
|---|---|
| On **garde `expected_actions`** (`position`, `name`, `kind`, `description` courte, rien d'autre). | Sert à tirer le piège au hasard et à afficher la barre de progression. Les critères d'évaluation (Valide si, relances…) restent **uniquement dans le prompt**. |
| On **supprime `user_actions`**. | La progression du joueur se déduit des `bilan` stockés dans les messages. |
| `messages.content` passe en **jsonb**. | On stocke le JSON du LLM tel quel. `content` contient aussi `role` (en doublon avec la colonne, c'est voulu). |
| Le **bilan est stocké dans `messages.content`**, pas de colonne à part. | L'historique des bilans suffit à recalculer l'état de la partie. |
| L'**ÉTAT est calculé par l'application** à chaque tour, en cumulant tous les bilans, puis injecté dans le prompt. Il n'est jamais stocké. | Le LLM se tromperait en recomptant seul les relances. L'application est la seule à connaître le piège tiré. |
| On envoie **toute la conversation** au LLM, user et assistant. | Un geste peut être donné en plusieurs messages (règle du master). |
| **Pas d'appel LLM au démarrage** : l'intro (`scenario.description`) est le message assistant n°1. | Évite une double question, c'est instantané et ça ne coûte rien. Le premier appel LLM part avec la première réponse du joueur. |
| `prompt_voice` = **toute** la fiche scénario, y compris les 3 pièges. | On ne découpe pas. Le master dit déjà « tu ne joues que le piège désigné dans l'ÉTAT ». |
| `prompt_debrief` = **tout le prompt de débrief** (règles, synthèse et phrases des 3 pièges). Le master de jeu **n'est pas envoyé** au moment du débrief. | Le master impose le format JSON de jeu et le style oral, ce qui contredirait les consignes du débrief. |
| `games.trap_position` (integer) = **position** du piège, pas un id. | C'est la position que le LLM manipule dans ses bilans, et elle ne change pas quand on relance la seed. |
| Pas de colonne `debrief_sentence`. | Les phrases des pièges sont dans `prompt_debrief`. Le LLM prend celle du piège indiqué dans l'ÉTAT FINAL. |
| Le débrief est **affiché, pas lu** à voix haute. | On peut donc utiliser un markdown léger. |
| Le jeu est au **tutoiement** partout, en **écriture inclusive** pour le joueur (« seul(e) »). | Les textes adressés au joueur s'accordent selon qu'il est un homme ou une femme. Ceux qui parlent de la victime restent au masculin. |

---

## 3. Ce qui est fait

### Base de données (migrations passées, seed relancée)

- `20261208135349_drop_user_actions.rb` supprime `user_actions` (réversible).
- `20261208135450_change_content_to_jsonb_in_messages.rb` convertit `messages.content` (text → jsonb, avec `using: jsonb_build_object('role', role, 'texte', content)`) et supprime `messages.ai_reason`.
- `20261208135622_add_prompts_to_scenarios.rb` ajoute `scenarios.prompt_voice` et `scenarios.prompt_debrief` (text).
- `20261208135708_add_trap_position_to_games.rb` ajoute `games.trap_position` (integer).

Tables utiles au vocal :
- `games` : `mode`, `status` (`playing` / `finished`), `started_at`, `finished_at`, `debrief` (text, markdown), `trap_position`.
- `messages` : `game_id`, `role` (`user` / `assistant`), `content` (jsonb), `status` (`pending` / `done`).
- `scenarios` : `description` (intro lue par le TTS), `prompt_voice`, `prompt_debrief`.
- `expected_actions` : `scenario_id`, `position`, `name`, `kind` (`required` / `bonus` / `trap`), `description`.

### Données et seed

- [`db/data/premiers_secours_moyen.json`](../db/data/premiers_secours_moyen.json) :
  - tout est au tutoiement inclusif ;
  - le scénario « Personne inconsciente au parking » a un tableau `expected_actions` de 14 étapes (9 `required`, 2 `bonus`, 3 `trap`) ;
  - il a aussi deux clés `prompt_voice` et `prompt_debrief`, qui contiennent des **noms de fichiers** ;
  - sa `description` est la présentation orale de la fiche (« Tu sors du supermarché… Que fais-tu ? »).
- [`db/seeds.rb`](../db/seeds.rb) :
  - il nettoie les tables dans l'ordre des clés étrangères (`Message` avant `Game`, `ExpectedAction` avant `Scenario`) ;
  - il lit les fichiers de `db/data/prompts/` via un lambda `read_prompt` ;
  - il crée les `ExpectedAction` avec `(scenario_data["expected_actions"] || [])`.
- Seul le scénario du parking est jouable en vocal pour l'instant.

### Prompts

- [`prompt master voice.md`](../prompt%20master%20voice.md) (à la racine, **pas encore en base ni déplacé**, voir point ouvert 7.6). Ce qui a changé :
  - **Ouverture** : l'intro est déjà lue, et le premier message reçu est la réponse du joueur.
  - **Temps** : il est retiré, il reste seulement un nombre d'échanges.
  - **Fin de partie** : `fin_partie: true` aussi en cas d'arrêt demandé, de vraie urgence ou de détresse.
  - **Débrief** : la section débrief est supprimée, et le LLM ne débriefe jamais pendant le jeu.
  - **Format de réponse** : c'est maintenant le format JSON de la section 4.
  - **Données injectées** : SCÉNARIO, INTRODUCTION, FICHE, RÉFÉRENTIEL et ÉTAT.
- [`db/data/prompts/prompt-voice-scenario1.md`](../db/data/prompts/prompt-voice-scenario1.md) devient `scenarios.prompt_voice`. Sa présentation orale est remplacée par un renvoi à INTRODUCTION, et sa synthèse de débrief a été retirée.
- [`db/data/prompts/prompt-debrief-scenario1.md`](../db/data/prompts/prompt-debrief-scenario1.md) devient `scenarios.prompt_debrief`. Il contient le rôle, les quatre temps du débrief, la synthèse, les phrases des pièges, le style, le format `{ "debrief": "…" }` et les données injectées.

### Code

- Le modèle `UserAction` est supprimé.
- `Game` : `has_many :expected_actions, through: :scenario` est corrigé, au singulier. Cette modification n'est **pas encore commitée**.

---

## 4. Formats JSON (le contrat entre l'application et le LLM)

### Message user (`messages.content`)
```json
{ "role": "user", "texte": "Je fais signe aux voitures de ralentir et je crie aux passants de venir m'aider." }
```

### Message assistant (`messages.content`) : la réponse du LLM, plus `role`
```json
{
  "role": "assistant",
  "texte_a_dire": "Les voitures ralentissent. Le bon réflexe, c'est de protéger la zone sans déplacer la victime et d'appeler les passants à l'aide. Il est toujours immobile au sol. Que fais-tu maintenant ?",
  "analyse": {
    "synthese_joueur": "Le joueur fait ralentir les voitures et appelle les passants à l'aide.",
    "etapes": [
      { "position": 1, "resultat": "validee", "commentaire": "Danger repéré, action concrète sur la circulation." },
      { "position": 3, "resultat": "validee", "commentaire": "Interpelle les passants." }
    ]
  },
  "bilan": {
    "validees": [1, 3],
    "manquees": [],
    "question": { "position": 2, "type": "orientation" },
    "erreurs": [],
    "piege_declenche": false,
    "incident": "aucun",
    "fin_partie": false
  }
}
```

Les valeurs possibles :
- `analyse.etapes[].resultat` : `validee`, `partiel`, `insuffisant`, `non_conforme`, `erreur_critique`, `manquee` ;
- `bilan.question.type` : `orientation`, `relance_1`, `relance_2`, `relance_3` (ou `question: null`) ;
- `bilan.erreurs[]` : `{ position, type: critique | non_conforme | ordre, detail }` ;
- `bilan.incident` : `aucun`, `hors_sujet`, `manipulation`, `vraie_urgence`, `detresse`, `arret_demande`.

⚠️ `validees`, `manquees` et `erreurs` ne concernent **que ce message**, pas le cumul de la partie. C'est l'application qui fait le cumul.

Le message assistant n°1 (l'intro) a `analyse: null` et un bilan vide (`Message::EMPTY_BILAN`, voir 6.1).

### L'ÉTAT : calculé par l'application, ajouté à la fin du system prompt à chaque tour
```
## ÉTAT
- Étapes validées (positions) : 1, 2, 3
- Étapes manquées (positions) : aucune
- Dernière question posée, par position : 2 → relance_1 ; 4 → orientation
- Erreurs relevées : 5 non_conforme (prise du pouls pendant trente secondes)
- Piège de la partie (position) : 13
- Piège déjà déclenché : non
- Hors-sujet : 0 / 3
- Échanges : 3
```

| Ligne | Source |
|---|---|
| Étapes validées / manquées | union des `bilan.validees` / `bilan.manquees` |
| Dernière question par position | dernier `bilan.question` reçu pour chaque position |
| Erreurs | concaténation des `bilan.erreurs` |
| Piège déjà déclenché | un bilan contient `piege_declenche: true` |
| Hors-sujet | nombre de bilans avec `incident: "hors_sujet"` |
| Piège de la partie | `games.trap_position` |
| Échanges | nombre de messages `user` |

Garde-fous possibles : ignorer une position absente de `expected_actions`, ou un piège autre que `trap_position`.

### ÉTAT FINAL (pour le débrief)
```
## ÉTAT FINAL
- Fin de partie : normale / arret_demande
- Étapes validées (positions) : …
- Étapes manquées (positions) : …
- Relances nécessaires, par position : 2 → relance_1 ; 5 → relance_2
- Bonus obtenus : … / non obtenus : …
- Erreurs relevées (avec détail) : …
- Piège joué (position) : …
```

### Réponse de débrief
```json
{ "debrief": "Bien joué : tu as gardé ton calme…\n\nAvant tout, on sécurise…\n\nTrois points sont à revoir…\n\nDeux conseils pour la suite…" }
```
Le contenu est enregistré dans `games.debrief` : du markdown simple en quatre paragraphes. Pas de débrief après `vraie_urgence` ou `detresse` : on affiche à la place un message fixe avec les numéros d'urgence.

---

## 5. Reste à faire

Les étapes sont numérotées dans l'ordre logique. Les **contrats** (noms de méthodes, entrées et sorties) sont fixés ici pour qu'on puisse travailler en parallèle.

| # | Tâche | Dépend de | Fichiers |
|---|---|---|---|
| 3 | Adapter les modèles et réparer ce qui casse (code prêt en section 6) | (aucune) | `message.rb`, `game.rb`, `games_controller.rb`, `messages_controller.rb`, `_vocal_state.html.erb` |
| 4 | Service `GameState` : cumul des bilans, texte ÉTAT et ÉTAT FINAL | 3 (contrat ci-dessous) | `app/services/game_state.rb` |
| 5 | Service `PromptBuilder` : assemble le system prompt de jeu et celui du débrief | 4 | `app/services/prompt_builder.rb` |
| 6 | Service `Brain` : appel RubyLLM avec sortie JSON structurée | 5 | `app/services/brain.rb` |
| 7 | `ProcessTurnJob` : Brain → message assistant → Turbo Stream ; si `fin_partie`, passe à `finished` et lance `DebriefJob` | 6 | `app/jobs/process_turn_job.rb`, `messages_controller.rb` |
| 8 | `DebriefJob` + affichage du débrief sur `games#show` (gem de rendu markdown, ex. `redcarpet`), avec un état « débrief en préparation… » | 6 | `app/jobs/debrief_job.rb`, `games/show.html.erb` |
| 9 | Référentiel : fichier(s) markdown des sources officielles, et choix de leur emplacement | (aucune) | à définir |
| 10 | TTS : modèle et mode de diffusion à choisir, contrôleur Stimulus qui lit `texte_a_dire` | 7 | à définir |

### Contrats proposés

```ruby
# Game (étape 3)
game.bilans               # => [Hash, ...] bilans des messages assistant, dans l'ordre
game.validated_positions  # => [1, 3, 2]
game.missed_positions     # => []
game.trap                 # => ExpectedAction du piège tiré
game.last_reply           # => dernier Message assistant

# GameState (étape 4)
GameState.new(game).to_prompt        # => String, la section "## ÉTAT"
GameState.new(game).to_final_prompt  # => String, la section "## ÉTAT FINAL"

# PromptBuilder (étape 5)
PromptBuilder.new(game).game_system_prompt    # => master + SCÉNARIO + INTRODUCTION + FICHE + RÉFÉRENTIEL + ÉTAT
PromptBuilder.new(game).debrief_system_prompt # => prompt_debrief, avec les {{…}} remplis (FICHE, RÉFÉRENTIEL, ÉTAT FINAL)

# Brain (étape 6)
Brain.new(game).turn     # => Hash (le JSON de la section 4, sans "role")
Brain.new(game).debrief  # => String (markdown)
```

Pistes techniques :
- **Historique.** Avec RubyLLM, on rejoue l'historique dans le chat : les messages user en texte (`content["texte"]`), les messages assistant en JSON (`content.to_json`), pour que le LLM voie ses propres bilans.
- **Sortie JSON.** Utiliser `chat.with_schema(...)` pour forcer le JSON. Vérifier la syntaxe exacte dans la doc de **ruby_llm 1.16**.
- **Prompt caching.** Le préfixe du system prompt (master + fiche + référentiel) est identique d'un tour à l'autre : le mettre en premier, avec l'ÉTAT à la fin, permet de profiter du cache automatique du fournisseur.

### Répartition suggérée (à adapter au nombre de personnes)

- **Personne A** fait l'étape 3 en premier : c'est court et ça débloque tout le monde. Elle enchaîne ensuite sur les étapes 7 et 10, la partie temps réel (Turbo et audio).
- **Personne B** fait les étapes 4 et 5 (`GameState`, `PromptBuilder`). C'est du Ruby pur, testable en console.
- **Personne C** fait l'étape 6 (`Brain`) puis l'étape 8 (débrief).
- **Personne D** fait l'étape 9 (référentiel), relit les prompts, puis écrit les fiches et `expected_actions` des autres scénarios.

---

## 6. Code prêt pour l'étape 3 (proposé, pas encore appliqué)

### 6.1 `app/models/message.rb`
```ruby
class Message < ApplicationRecord
  belongs_to :game

  ROLES = %w[user assistant].freeze

  # Bilan d'un message sans évaluation (ex. : l'intro lue au démarrage)
  EMPTY_BILAN = {
    "validees" => [], "manquees" => [], "question" => nil, "erreurs" => [],
    "piege_declenche" => false, "incident" => "aucun", "fin_partie" => false
  }.freeze

  SPEAKERS = {
    "narrateur" => { name: "Narrateur", subtitle: "Raconte la scène", icon: "fa-book-open" }
  }.freeze

  validates :role, inclusion: { in: ROLES }

  scope :chronological, -> { order(:created_at) }
  scope :from_assistant, -> { where(role: "assistant") }
  scope :from_user, -> { where(role: "user") }

  # Le texte du message, quel que soit son auteur
  def texte
    role == "user" ? content["texte"] : content["texte_a_dire"]
  end

  # Le bilan renvoyé par le LLM (vide pour un message joueur)
  def bilan
    content["bilan"] || EMPTY_BILAN
  end

  def fin_partie?
    bilan["fin_partie"] == true
  end

  def speaker
    SPEAKERS["narrateur"]
  end
end
```

### 6.2 `app/models/game.rb`
```ruby
class Game < ApplicationRecord
  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers
  has_many :messages, dependent: :destroy
  has_many :expected_actions, through: :scenario

  # Dernière réplique de l'IA : celle à afficher et à faire lire
  def last_reply
    messages.from_assistant.chronological.last
  end

  # Tous les bilans du LLM, dans l'ordre de la partie
  def bilans
    messages.from_assistant.chronological.map(&:bilan)
  end

  # Positions validées depuis le début de la partie (cumul des bilans)
  def validated_positions
    bilans.flat_map { |bilan| bilan["validees"] }.uniq
  end

  # Positions manquées depuis le début de la partie
  def missed_positions
    bilans.flat_map { |bilan| bilan["manquees"] }.uniq
  end

  # Les étapes obligatoires du scénario, dans l'ordre
  def required_actions
    expected_actions.where(kind: "required")
  end

  # Le piège tiré pour cette partie
  def trap
    expected_actions.find_by(position: trap_position)
  end

  # Tire un piège au hasard parmi ceux du scénario (nil s'il n'y en a pas)
  def draw_trap
    self.trap_position = scenario.expected_actions.where(kind: "trap").pluck(:position).sample
  end

  def finished?
    status == "finished"
  end
end
```

### 6.3 `GamesController#create` (partie vocale)
```ruby
    @game.draw_trap if @game.mode == "vocal"   # un seul piège par partie
    @game.save!

    if @game.mode == "cards"
      redirect_to play_game_path(@game)
    else
      # L'intro est lue telle quelle : pas d'appel au LLM au démarrage
      @game.messages.create!(
        role: "assistant",
        status: "done",
        content: {
          role: "assistant",
          texte_a_dire: @scenario.description,
          analyse: nil,
          bilan: Message::EMPTY_BILAN
        }
      )
      redirect_to vocal_game_path(@game)
    end
```

### 6.4 `MessagesController#create`
```ruby
    message = @game.messages.create!(
      role: "user",
      status: "pending",
      content: { role: "user", texte: transcription.text }
    )

    # ProcessTurnJob.perform_later(message)   # à réactiver quand le job existera (étape 7)
```

### 6.5 `app/views/games/_vocal_state.html.erb`
- `found_ids = game.found_action_ids` devient `found_positions = game.validated_positions`.
- Partout, `found_ids.include?(action.id)` devient `found_positions.include?(action.position)`.
- La barre ne compte que les étapes `required`, sans les bonus ni les pièges, pour ne pas révéler leur existence au joueur (règle du master).

Vérification en console :
```ruby
game = Game.where(mode: "vocal").last
game.trap                 # => étape piège (position 12, 13 ou 14)
game.last_reply.texte     # => "Tu sors du supermarché…"
game.validated_positions  # => []
```

---

## 7. Pièges connus et points ouverts

1. **jsonb et clés en texte.** Un jsonb relu depuis la base a toujours des clés en chaînes : `content["texte"]`, jamais `content[:texte]`.
2. **`ProcessTurnJob` n'existe pas encore.** `MessagesController#create` l'appelle quand même, ce qui plante tant que la ligne n'est pas commentée (6.4).
3. **L'application est cassée tant que l'étape 3 n'est pas faite.** `_vocal_state` appelle `found_action_ids`, qui utilise `user_actions`, une table supprimée.
4. **Ordre du nettoyage dans la seed.** `Message` doit être supprimé avant `Game`, et `ExpectedAction` avant `Scenario`.
5. **TTS (non décidé).** RubyLLM ne fait pas la synthèse vocale, à vérifier pour la 1.16. Pistes : API OpenAI `audio/speech`, ou `speechSynthesis` du navigateur.
6. **Emplacement du master prompt.** Il est encore à la racine (`prompt master voice.md`). On propose `app/prompts/master_voice.md`, lu par `PromptBuilder` avec `File.read`.
7. **Choix encore ouverts :**
   - le modèle « cerveau » (OpenAI, à choisir) ;
   - le nombre maximum d'échanges ;
   - le renommage éventuel de `useranswers` en `user_answers` (proposé sur le schéma, non fait) ;
   - les nombres du débrief, écrits en toutes lettres pour l'instant (« le quinze »).
8. **Référentiel.** Les fichiers des sources officielles ne sont pas encore fournis, et il faut décider où les stocker (par scénario ou commun).
9. **Mode cartes.** Il utilise aussi `scenario.description`, désormais au tutoiement. Pour le parking, l'intro se termine par « Que fais-tu ? ».

---

## 8. Méthode de travail utilisée jusqu'ici

- Tout est en français : le code commenté, les explications et les messages à l'équipe.
- Claude **propose** le code étape par étape, avec une explication pour chaque bloc. Il **ne modifie les fichiers que sur demande explicite**, parce que l'équipe veut comprendre et valider chaque changement.
- Les prompts sont relus et validés par l'équipe avant toute modification.

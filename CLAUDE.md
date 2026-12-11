# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

"Sauve qui peut" is a Rails 8.1 first-aid training game. A user picks a `Scenario` and plays it in one of
two modes:

- **cards**: a multiple-choice quiz over the scenario's `Question`s.
- **vocal**: a spoken role-play with an AI "formateur" (trainer), which evaluates the player against the
  scenario's `ExpectedAction`s and produces a debrief at the end.

Stack: Ruby 3.3.5, PostgreSQL, Hotwire (Turbo + Stimulus) with importmaps (no Node/JS build step),
Bootstrap 5 + SCSS (`sassc-rails` on Sprockets), Devise, `simple_form`, and `ruby_llm` for every AI call.
User-facing copy, prompts and code comments are in French.

## Commands

```
bin/setup                                   # install gems, prepare db (creates dev + test databases)
bin/dev                                     # Rails server only (SCSS is compiled on request, no watcher)
bin/rails test                              # full test suite
bin/rails test test/models/game_test.rb     # single file
bin/rails test test/models/game_test.rb:12  # single test by line
bin/rubocop                                 # lint (rubocop-rails-omakase)
bin/brakeman; bin/bundler-audit; bin/importmap audit   # security scans
bin/ci                                      # full CI pipeline, steps defined in config/ci.rb
bin/rails db:seed:replant                   # wipe + reseed (CI also runs this in test env)
```

`test/fixtures/user_actions.yml` and `test/models/user_action_test.rb` describe a `UserAction` model
and a `user_actions` table, and neither exists. Because `fixtures :all` loads every fixture file, this
fixture may break the whole test run until it is deleted.

### Environment variables (`.env`, loaded by `dotenv-rails` in dev/test)

- `OPENAI_API_KEY`: speech-to-text (`gpt-4o-mini-transcribe`) and the "brain" LLM.
- `MISTRAL_API_KEY`, `MISTRAL_VOICE_ID`: text-to-speech (`voxtral-mini-tts-latest`, cloned voice).
- `BRAIN_MODEL` (optional, default `gpt-5.1`): the chat model used by `Game#ask_brain` / `#ask_advice`.

Only vocal mode needs these keys. Cards mode works without them.

## Architecture

### Domain model (`db/schema.rb`)

- `Scenario` has many `Question`s, `Game`s and `ExpectedAction`s (ordered by `position`). It also stores
  the vocal-mode prompt texts (`prompt_voice`, `prompt_debrief`, `prompt_referentiel`), which the seed
  loads from files.
- `Question` → `Answer`s. `Answer.kind == true` means correct. A question can have **several** correct
  answers.
- `ExpectedAction` (`position`, `name`, `kind`, `description`): one step the player must say in vocal
  mode. `kind` is `"required"`, `"bonus"` or `"trap"`. Steps are identified by `position` everywhere
  (in LLM output, bilans, the debrief), not by `id`.
- `Game` belongs to `User` + `Scenario`. Columns: `mode` (`cards`/`vocal`), `status`
  (`playing`/`finished`), `started_at`/`finished_at`, `trap_position` (the trap drawn for this game),
  `debrief` (jsonb). `games.score` is **not** written anywhere: scores are computed in `GamesController#show`.
- `Useranswer` (cards mode): one row per checked answer for a question in a game.
- `Message` (vocal mode): one conversation turn. `role` is `user`/`assistant` and `content` is jsonb.
  User content is `{ texte }`. Assistant content is the LLM's structured output
  `{ analyse, bilan, texte_a_dire }`.

### Routes and flow (`config/routes.rb`)

`root` → `scenarios#index` (the only route to `index`) → `scenarios#show?mode=cards|vocal` (the mode is
picked on the index by the `scenario_selector` Stimulus controller) → `POST games#create` with `mode`.

**Cards mode** (`games#play` ⇄ `POST games#answer` → `games#show`):
- `play` shows the scenario's lowest-`id` question with no `Useranswer` yet in this game, and redirects
  to `show` when none is left. Progress is derived entirely from `Useranswer` rows.
- `answer` reads `params[:game][:answer_ids]` (checkboxes) and creates one `Useranswer` per checked answer.
- The `answers` Stimulus controller keeps "Valider" disabled until a box is checked.

**Vocal mode** (`games#vocal`, `POST messages#create`, `GET messages#speech`):
1. `create` draws one trap (`Game#draw_trap`) and stores the scenario `description` as the first
   assistant message, without calling the LLM.
2. The `recorder` Stimulus controller posts audio to `messages#create`, which transcribes it, saves the
   user message, then calls `Game#ask_brain` and saves the reply.
3. When `bilan.fin_partie` is true, or `Game#all_steps_closed?` returns true (an app-side safety net),
   the game is finished and `debrief` is set to `Game#debrief_report`. The debrief is skipped when an
   incident `vraie_urgence`/`detresse` occurred (`debrief_allowed?`).
4. The response is a Turbo Stream that replaces `#vocal-state` (`games/_vocal_state`). The `speaker`
   Stimulus controller then fetches `messages#speech` (an MP3 from `Message#speech_audio`).
- API errors are deliberately not rescued in `MessagesController` (they surface as 500s). The exception
  is `ask_advice`, which logs the error and returns `[]`.

**Results** (`games#show`): the score is a **percentage** in both modes. In cards mode it is correct
`Useranswer`s × 100 / number of questions. In vocal mode `vocal_score` reads `game.debrief`: a required
step found on the first try is worth 1 point, one found after a prompt is worth 0.5, the total is scaled
to %, then +5 per bonus and −10 per critical error, clamped to 0–100.

All game lookups go through `current_user.games`, which scopes each game to its owner.

### LLM "brain" (`app/models/game.rb`, `app/models/brain_schema.rb`, `db/data/prompts/`)

- `Game#game_system_prompt` takes `prompt-master-voice.md` **up to** the marker
  `# DONNÉES INJECTÉES PAR L'APPLICATION`, then appends sections generated in Ruby: the scenario, the
  referentiel, and the current state (validated/missed steps, pending trap). The `{{…}}` placeholders after
  the marker in the `.md` files are documentation only: the app replaces that whole part. The debrief
  prompt is built the same way from `scenario.prompt_debrief`.
- Responses are forced into strict JSON schemas: `BrainSchema::TURN` (each turn) and
  `BrainSchema::DEBRIEF` (advice). **Keep each schema in sync with the "FORMAT DE RÉPONSE" section of
  its prompt.**
- Progress is cumulative over all assistant `bilan`s (`validees`, `manquees`, `erreurs`, `incident`,
  `piege_declenche`, `fin_partie`). Use `Message::EMPTY_BILAN` for messages that were not evaluated.
- The debrief separates computation from writing: `debrief_stats` is plain Ruby, and only the advice
  text (`ask_advice`) comes from the LLM. Step names and error types always come from the app, never
  from the LLM.

### Seed data

`db/seeds.rb` wipes all gameplay tables (users are kept) and reloads them from
`db/data/premiers_secours_moyen.json`: scenarios → questions → answers, plus optional `expected_actions`
and prompt **filenames** (`prompt_voice`, `prompt_debrief`, `prompt_referentiel`), which are read from
`db/data/prompts/`. To change quiz or vocal content, edit the JSON or the prompt files, then
`bin/rails db:seed:replant`. Only scenarios with `prompt_voice` can be played in vocal mode.

### Auth

Devise on `User`. `ApplicationController` runs `authenticate_user!` globally, so every page requires
login. `PagesController#home` opts out, but no route points to it.

### Styles

`app/assets/stylesheets/application.scss` imports `config/` partials (fonts, colors, Bootstrap
variables) → Bootstrap + Font Awesome → `components/index` → per-page partials (`scenarios/*`,
`games/*`), which are imported directly in `application.scss`. When deleting a partial, also remove its
`@import`: a missing import breaks `application.css`, and with it every page.

### Infrastructure

The Solid stack (`solid_queue`, `solid_cache`, `solid_cable`) replaces Redis. In production each part has
its own Postgres database, with migrations in `db/{cache,queue,cable}_migrate`. Deployment uses Kamal
(`config/deploy.yml`) + Docker, with Thruster in front of Puma. Vocal-mode LLM calls run synchronously in
the request, not in jobs.

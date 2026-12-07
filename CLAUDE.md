# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

"Sauve qui peut" is a Rails 8.1 app for a scenario-based first-aid quiz/training game. The UI text,
seed content, and code comments are in French. A user picks a `Scenario`, starts a `Game`, answers
its `Question`s one at a time (each with several `Answer`s), and gets a score.

Stack: Ruby 3.3.5, PostgreSQL, Hotwire (Turbo + Stimulus) with importmaps (no Node/JS build step),
Bootstrap 5 + Font Awesome via `sassc-rails` (SCSS is compiled by the asset pipeline, so there is no
CSS watcher process), `simple_form`, Devise.

## Commands

```
bin/setup                    # install gems, prepare db, start server (add --skip-server to not start it)
bin/dev                      # just runs `bin/rails server`
bin/rails test               # full test suite
bin/rails test test/models/game_test.rb      # single file
bin/rails test test/models/game_test.rb:12   # single test by line
bin/rails test:system        # system tests (not part of CI)
bin/rubocop                  # lint (rubocop-rails-omakase)
bin/brakeman                 # security scan; also bin/bundler-audit, bin/importmap audit
bin/ci                       # full CI pipeline, steps defined in config/ci.rb
bin/rails db:prepare
bin/rails db:seed:replant    # CI also runs this, in the test env
```

Most tests are still scaffold placeholders, so a passing suite says little about gameplay.

## Architecture

### Domain model (`db/schema.rb`)

- `Scenario`: `name`, `description`, `level`, `advice`, `image` (an asset path/URL used with
  `image_tag`). Has many `Question`s and `Game`s.
- `Question`: belongs to `Scenario`. `label`, `explanation` (shown as "Pourquoi ?" after answering).
- `Answer`: belongs to `Question`. `label`, `kind` (boolean, `true` = correct answer). A question can
  have several correct answers.
- `Game`: belongs to `User` and `Scenario`; one playthrough. The `score` column exists but is
  **never written**: the score is computed on the fly in `GamesController#show` (+2 per correct
  `Useranswer`; the results view assumes a maximum of 20).
- `Useranswer`: join of `game`/`question`/`answer`. One row per **checked** answer, so a question
  answered with multiple checkboxes yields multiple rows.

Models have no validations or business logic: the gameplay logic lives in `GamesController` and the
`games/play` view.

### Gameplay flow

Routes (`config/routes.rb`), root is `scenarios#index`:

1. `scenarios#index` / `scenarios#show`: pick a scenario.
2. `POST /scenarios/:id/games` → `games#create` → redirects to `play`.
3. `games#play`: shows the first question (by `id`) that has no `Useranswer` in this game; when none
   remain it redirects to `games#show`. "Progress" is therefore derived entirely from existing
   `Useranswer`s.
4. The answer form is checkboxes (`params[:game][:answer_ids]`). The `answers` Stimulus controller
   (`app/javascript/controllers/answers_controller.js`) intercepts "Valider", shows the correction
   client-side (correct ids are passed via `data-answers-correct-ids-value`) and reveals the
   `_feedback_success`/`_feedback_failure` partial; its "Continuer" button actually submits the form.
5. `games#answer` creates the `Useranswer`s and redirects back to `play`.
6. `games#show`: the results page (score ring, GIF chosen by score).

Games are scoped via `current_user.games.find`, so users can only reach their own games.

### Seed data

`db/seeds.rb` **destroys all gameplay data** (scenarios, questions, answers, games, useranswers) and
reloads it from `db/data/premiers_secours_moyen.json` (`scenarios[] → questions[] → answers[]`).
Add or edit quiz content in that JSON, not in the seeds script.

### Auth

Devise on `User` (database_authenticatable, registerable, recoverable, rememberable, validatable).
`ApplicationController` has a global `before_action :authenticate_user!`; opt out per action with
`skip_before_action` (as `PagesController#home` does). Devise views are generated under
`app/views/devise/`.

### Frontend

Importmap (`config/importmap.rb`), with Stimulus controllers auto-registered from
`app/javascript/controllers/`. SCSS entry point is `app/assets/stylesheets/application.scss`, which
imports `config/` (fonts, colors, Bootstrap variables) before Bootstrap, then `components/index`,
`pages/index`, and the page partials explicitly. A new SCSS partial must be imported there or from an
`_index.scss` to take effect. The quiz state classes (`selected`, `is-correct`, `is-wrong`,
`is-dimmed`, `is-validated`) toggled by the Stimulus controller are styled in
`pages/games/_play.scss`.

### Databases / deployment

- Dev/test: local PostgreSQL databases `sauve_qui_peut_development` / `sauve_qui_peut_test`.
- Production (`config/database.yml`) is set up for Heroku: `primary`, `cache`, `queue` and `cable`
  all point at the same `DATABASE_URL`. Production uses `solid_cache` and `solid_queue` (and
  `solid_cable`); their schemas are `db/cache_schema.rb`, `db/queue_schema.rb`, `db/cable_schema.rb`.
- Kamal config (`config/deploy.yml`, `.kamal/`, `Dockerfile`) is still present from the Rails
  generator.

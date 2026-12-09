# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

"Sauve qui peut" is a Rails 8.1 app for a scenario-based first-aid quiz/training game. A user picks a
`Scenario`, starts a `Game`, answers its `Question`s one at a time, and gets a score. Ruby 3.3.5,
PostgreSQL, Hotwire (Turbo + Stimulus) with importmaps (no Node/JS build step), Bootstrap 5 + SCSS
(`sassc-rails` on Sprockets), Devise for auth, `simple_form` for forms. User-facing copy and code comments are in French.

## Commands

```
bin/setup                                   # install gems, prepare db (creates dev + test databases)
bin/dev                                     # Rails server only (SCSS is compiled on request, no watcher)
bin/rails db:create                         # needed once before tests if bin/setup was not run
bin/rails test                              # full test suite
bin/rails test test/models/game_test.rb     # single file
bin/rails test test/models/game_test.rb:12  # single test by line
bin/rails test:system                       # system tests (not run in CI)
bin/rubocop                                 # lint (rubocop-rails-omakase)
bin/brakeman; bin/bundler-audit; bin/importmap audit   # security scans
bin/ci                                      # full CI pipeline, steps defined in config/ci.rb
bin/rails db:seed:replant                   # wipe + reseed (CI also runs this in test env)
```

## Architecture

### Domain model (`db/schema.rb`)

- `Scenario` (`name`, `description`, `level`, `advice`, `image`) has many `Question`s and `Game`s.
- `Question` (`label`, `explanation`) belongs to a `Scenario`, has many `Answer`s.
- `Answer` (`label`, `kind`) belongs to a `Question`. `kind == true` means the answer is correct.
  A question can have **several** correct answers.
- `Game` belongs to a `User` and a `Scenario`: one playthrough.
- `Useranswer` is the join row recording that, in a `Game`, a `Question` was answered with an `Answer`.
  A question answered with several checked boxes produces several `Useranswer` rows.

### Gameplay flow (`config/routes.rb`, `GamesController`, `ScenariosController`)

`root` → `scenarios#index` (the root route is the only route to `index`, because `resources :scenarios`
only declares `:show`) → `scenarios#show` → `POST games#create` (nested under the scenario) →
`games#play` → `POST games#answer` → back to `play` … → `games#show` (results).

- `play` computes the next question as the scenario's lowest-`id` question that has no `Useranswer` in
  this game yet. When none is left, it redirects to `show`. Progress is derived entirely from
  `Useranswer` rows; there is no position counter on `Game`.
- `answer` takes `params[:game][:answer_ids]` (multi-select checkboxes from `games/play.html.erb`) and
  creates one `Useranswer` per checked answer.
- `show` computes the score on the fly as the count of the game's `Useranswer`s whose answer is
  correct. The `games.score` column exists but is **not** written anywhere at the moment.
- Games are always looked up through `current_user.games`, which keeps each game scoped to its owner.

On the front end, the `answers` Stimulus controller (`app/javascript/controllers/answers_controller.js`)
highlights checked answers and keeps the "Valider" button disabled until at least one box is checked.

### Seed data

`db/seeds.rb` wipes all gameplay tables and reloads them from `db/data/premiers_secours_moyen.json`
(scenarios → questions → answers, nested). To add or change quiz content, edit the JSON, not Ruby.

### Auth

Devise on `User` (`database_authenticatable`, `registerable`, `recoverable`, `rememberable`,
`validatable`). `ApplicationController` runs `authenticate_user!` globally, so every page, including the
root scenarios index, requires login. Opt actions out with `skip_before_action :authenticate_user!`
(`PagesController#home` does this, but no route points to it right now).

### Styles

`app/assets/stylesheets/application.scss` imports the `config/` partials (fonts, colors, Bootstrap
variables) before Bootstrap, then `components/_index.scss` and `pages/_index.scss`. Register new
partials in the matching `_index.scss`, not directly in `application.scss`. When deleting a partial,
remove its `@import` too: a missing import breaks `application.css`, and with it every page.

### Infrastructure

The Solid stack (`solid_queue`, `solid_cache`, `solid_cable`) replaces Redis. In production each one has
its own Postgres database, with migrations in `db/{cache,queue,cable}_migrate` (`config/database.yml`).
Deployment uses Kamal (`config/deploy.yml`) with Docker, and Thruster runs in front of Puma.

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

"Sauve qui peut" is a Rails 8.1 app for a scenario-based quiz/training game. A user picks a
`Scenario`, starts a `Game`, answers a series of `Question`s (each with multiple `Answer`s), and
gets a score. Ruby 3.3.5, PostgreSQL, Hotwire (Turbo + Stimulus) with importmaps (no Node/webpack
build step), Bootstrap 5 for styling, Devise for authentication.

## Commands

Setup (installs gems, prepares db, etc.):
```
bin/setup
```

Run the dev server (Rails server + CSS watcher via `bin/dev`, uses Foreman/Procfile.dev):
```
bin/dev
```

Run the full test suite:
```
bin/rails test
```

Run a single test file or a single test by line number:
```
bin/rails test test/models/game_test.rb
bin/rails test test/models/game_test.rb:12
```

Run system tests (Capybara/Selenium), not run by default in CI:
```
bin/rails test:system
```

Lint (Omakase Rubocop style for Rails):
```
bin/rubocop
```

Security/dependency scans:
```
bin/brakeman
bin/bundler-audit
bin/importmap audit
```

Full CI pipeline as run in CI (setup, rubocop, security scans, tests, seed replant):
```
bin/ci
```
See `config/ci.rb` for the exact steps.

Database:
```
bin/rails db:prepare     # create + migrate + seed as needed
bin/rails db:migrate
bin/rails db:seed:replant
```
Note: there are three separate sqlite/postgres-backed Solid* databases in addition to the primary
one (cache, queue, cable — see `db/cache_schema.rb`, `db/queue_schema.rb`, `db/cable_schema.rb`),
backing `solid_cache`, `solid_queue`, and `solid_cable` respectively. Migrations for those live
under separate `db/*_migrate` paths (configured in `config/database.yml`), not `db/migrate`.

## Architecture

### Domain model

The core gameplay data model (see `db/schema.rb`):

- `Scenario` — has many `Question`s. Has `name`, `description`, `level`, `advice`, `image`.
- `Question` — belongs to a `Scenario`, has many `Answer`s.
- `Answer` — belongs to a `Question`. Has a `kind` boolean (presumably correct/incorrect) and a
  `label`.
- `Game` — belongs to a `User` and a `Scenario`; represents one playthrough. Has a `score`.
- `Useranswer` — the join model recording that, within a `Game`, a given `Question` was answered
  with a given `Answer`. `Game` exposes `answers` and `questions` through this join.

So the play flow is: a `User` starts a `Game` for a `Scenario` → is presented the `Scenario`'s
`Question`s one at a time → for each, picks an `Answer`, recorded as a `Useranswer` → `Game.score`
is derived from how many `Useranswer`s had a correct (`kind`) `Answer`.

### Routing vs. controllers (important, in-flux)

`config/routes.rb` already declares the gameplay routes:
```ruby
resources :scenarios, only: [:show] do
  resources :games, only: [:create]
end

resources :games, only: [:show] do
  member do
    get :play
    post :answer
  end
end
```
However, as of this writing **`ScenariosController` and `GamesController` do not exist yet** under
`app/controllers/` — only `ApplicationController` and `PagesController` are implemented. When
working on gameplay features, expect to create these controllers (and corresponding views under
`app/views/scenarios/` and `app/views/games/`) to match the routes above. The intended flow per the
routes is: `scenarios#show` (pick a scenario) → `games#create` (start a game for that scenario) →
`games#play` (answer questions) → `games#answer` (submit an answer, presumably looping back to
`play` until questions are exhausted) → `games#show` (final results/score).

### Auth

Devise handles authentication on `User` (`database_authenticatable`, `registerable`,
`recoverable`, `rememberable`, `validatable` — no `confirmable`/`lockable`/`trackable`/
`omniauthable`). `ApplicationController` calls `authenticate_user!` as a global `before_action`, so
new controllers are locked down by default; opt individual actions out with
`skip_before_action :authenticate_user!` (as `PagesController` does for `home`).

### Frontend

No JS bundler: JavaScript is managed via `importmap-rails` (`config/importmap.rb`,
`app/javascript/`), with Stimulus controllers registered through
`app/javascript/controllers/index.js`. Turbo is loaded for SPA-like navigation. Views use ERB with
`simple_form` (Bootstrap-styled, see `config/initializers/simple_form_bootstrap.rb`) for forms.

### Background jobs / cache / websockets

Uses the "Solid" stack instead of Redis: `solid_queue` (jobs), `solid_cache` (caching),
`solid_cable` (Action Cable), each backed by its own database as noted above.

### Deployment

Deployed via Kamal (`config/deploy.yml`, `.kamal/`) to a Docker container (see `Dockerfile`), with
Thruster in front of Puma for asset caching/compression.

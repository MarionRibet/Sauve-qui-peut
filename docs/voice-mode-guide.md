# Sauve-qui-peut — Voice mode: full build guide

This document explains, step by step, how the voice ("vocal") game mode was built on top of the
existing card quiz, so the project can be re-taught or extended. It describes the **current state**
of the codebase (verified working), including every API gotcha we hit with Mistral.

---

## 1. What the app is

"Sauve qui peut" is a first-aid training game. A user picks a `Scenario` (e.g. "Varice qui saigne"),
starts a `Game`, answers 10 `Question`s and gets a score out of 20. Three game modes exist:

| Mode | Value | Flow |
|---|---|---|
| Cards | `cards` | Click answer tiles, submit, next question (original flow) |
| Vocal (manual) | `voice` | Question is read aloud, user records an answer with a button, submits manually |
| Vocal auto (full audio) | `voice_auto` | One tap on "C'est parti", then everything is automatic: question autoplays, recording starts when it ends, silence detection stops it, the answer auto-submits |

Stack: **Rails 8.1 / Ruby 3.3.5, PostgreSQL, Hotwire (Turbo + Stimulus, importmap, no Node build),
Bootstrap 5 + SCSS (sprockets/sassc), Devise, ruby_llm 2.2.3 talking to Mistral.**

---

## 2. Prerequisites & setup

```bash
# Ruby 3.3.5 (via rbenv in this project)
rbenv install 3.3.5
# .ruby-version already says 3.3.5

# PostgreSQL must be running (Homebrew: brew services start postgresql@18)
pg_isready   # -> accepting connections

# Install gems (ruby_llm and dotenv-rails are in the Gemfile)
bundle install

# Create + migrate + seed the dev database (8 scenarios, 80 questions, 320 answers)
bin/rails db:prepare

# Mistral API key (https://console.mistral.ai) — copy the example and fill it in
cp .env.example .env   # then edit .env and set MISTRAL_API_KEY=...

# Run the dev server
bin/dev                # or: bin/rails server -p 3000
```

`.env` is git-ignored (`/.env*` with `!/.env.example`), and `dotenv-rails` (dev/test group) loads it.

Relevant env vars (all optional except the API key):

| Var | Default | Purpose |
|---|---|---|
| `MISTRAL_API_KEY` | — | **Required** for all voice features |
| `MISTRAL_CHAT_MODEL` | `mistral-small-latest` | Model that grades answers |
| `MISTRAL_TRANSCRIPTION_MODEL` | `voxtral-mini-latest` | Speech-to-text model |
| `MISTRAL_TTS_MODEL` | `voxtral-mini-tts-3-0` | Text-to-speech model (see gotcha §7.3) |
| `MISTRAL_TTS_VOICE` | `voice_592` | Mistral voice id ("Marie", French female) |

Tests: `bin/rails test` (32 tests, 114 assertions). Lint: `bin/rubocop`.

---

## 3. Data model

```
Scenario 1—n Question 1—n Answer (one Answer per question has kind=true = the correct one)
User 1—n Game n—1 Scenario          Game has a `mode` column
Game 1—n Useranswer n—1 Question    Useranswer = one answer attempt
```

Voice-specific columns (migrations `20261203172744_add_voice_mode_support.rb` and
`20261203180158_add_audio_storage.rb`):

```ruby
games:        mode:string, default: "cards", null: false   # cards | voice | voice_auto
questions:    tts_audio:binary                              # cached mp3 of the question read aloud
useranswers:  answer_id is now NULLABLE                     # nil in voice modes
              transcription:text, ai_score:integer, ai_feedback:text
              audio:binary, audio_content_type:string      # the user's recording, stored in DB
```

Model helpers:

- `Game::MODES` / `Game::VOICE_MODES`, `game.voice?`, `game.auto?`, `game.cards?`
- `Question#correct_answers` → `answers.where(kind: true)` (this is "the correct answer stored in DB"
  that the AI grades against)
- `Useranswer#points` → `2` for a correct card answer, `ai_score` (0–2) for a voice answer.
  This keeps the results screen on the same `/20` scale for all modes.

---

## 4. Routes

```
POST   /scenarios/:scenario_id/games?mode=...   games#create        # starts a game in the chosen mode
GET    /scenarios/:id                           scenarios#show
GET    /                                       scenarios#index        # mode switch stored in session[:game_mode]
GET    /games/:id/play                          games#play            # cards → play.html.erb, voice → play_voice, voice_auto → redirect play_auto
GET    /games/:id/play_auto                     games#play_auto       # single-page full-auto runner
GET    /games/:id/next_question(.json)          games#next_question   # next question payload (warms TTS cache)
POST   /games/:id/answer                        games#answer          # cards mode submit
POST   /games/:id/voice_answer                  games#voice_answer    # voice submit (HTML redirect OR JSON)
GET    /games/:id                               games#show            # results
GET    /questions/:id/audio                     questions#audio       # serves the question's TTS mp3
GET    /useranswers/:id/audio                   useranswers#audio     # serves the user's stored recording (scoped to current_user)
```

---

## 5. The three AI services (app/services, all via ruby_llm → Mistral)

ruby_llm is configured once in `config/initializers/ruby_llm.rb`:

```ruby
RubyLLM.configure do |config|
  config.mistral_api_key = ENV["MISTRAL_API_KEY"]
  config.default_model = ENV.fetch("MISTRAL_CHAT_MODEL", "mistral-small-latest")
  config.default_transcription_model = ENV.fetch("MISTRAL_TRANSCRIPTION_MODEL", "voxtral-mini-latest")
  config.logger = Rails.logger
end
```

### 5.1 `VoiceTranscriber` — speech-to-text

`VoiceTranscriber.call(audio_bytes, filename:)` writes the bytes to a tempfile and calls:

```ruby
RubyLLM.transcribe(tmp.path, model: "voxtral-mini-latest", language: "fr",
                   prompt: %w[secourisme secours urgence hémorragie pansement compressif français])
```

**Gotcha:** Mistral's `context_bias` (the `prompt:` param) only accepts **single words, no commas,
no whitespace** — a full sentence gets a 400 `BadRequestError`. That's why it's a `%w[...]` list.

### 5.2 `AnswerGrader` — grading the transcription against the DB answer

`AnswerGrader.call(question:, transcription:)` builds a prompt containing the scenario name, the
question, the correct answer(s) (`question.correct_answers.pluck(:label)`), the reference
`explanation`, and the user's transcription, then asks for a **structured JSON output**:

```ruby
chat = RubyLLM.chat(model: "mistral-small-latest").with_schema(SCHEMA)
chat.ask(prompt).parsed   # => { "score" => 0..2, "feedback" => "..." }
```

**Gotcha:** pass `with_schema` a plain `{ name:, strict:, schema: {...} }` hash — ruby_llm wraps it
into the provider's `response_format` itself. Double-wrapping (`{type: "json_schema", json_schema: ...}`)
gets a 422 from Mistral.

The rubric is deliberately **softened** (partial credit): `2` = correct action well described,
`1` = right action but missing a precision/detail (explicitly "do NOT give 0 in that case"),
`0` = only if wrong, dangerous or off-topic. The feedback must be a short, kind French sentence
saying what's correct and, at score 1, exactly what's missing. Verified live: "Il faut arrêter le
sang qui coule." → 1/2 with feedback explaining it's a hemorrhage needing immediate compression;
"Je nettoie la plaie avec de l'eau." → 0/2.

Blank transcription short-circuits to score 0 without calling the API. Missing API key raises
`MissingApiKey`, which the controller turns into a friendly flash message.

### 5.3 `QuestionNarrator` — text-to-speech (replaces browser speechSynthesis)

`QuestionNarrator.audio_for(question)` returns `question.tts_audio` if cached, otherwise generates
and caches it:

```ruby
speech = RubyLLM.speak(question.label, model: "voxtral-mini-tts-3-0", voice: "voice_592", format: "mp3")
question.update!(tts_audio: speech.data)   # => speech.mime_type is "audio/mpeg"
```

**Gotchas:**
- `voice_592` ("Marie", `fr`) is **rejected by `voxtral-mini-tts-latest`** ("voice is not supported by
  this speech v1 tokenizer") — it needs the v3 line, hence `voxtral-mini-tts-3-0`. We verified the
  generated mp3 by transcribing it back with voxtral: it comes back verbatim in French.
- The preset voice catalog is mostly `en_us`, but the voxtral model itself is multilingual, so a
  French voice id is what matters. List voices with `GET /v1/audio/voices` (Bearer key).
- Why not `speechSynthesis`: on iPhone Safari it stays silent (and the hardware silent switch mutes
  it). A server-generated mp3 in a plain `<audio>` element plays everywhere, as long as `play()`
  happens after a user gesture (see §7).

---

## 6. Controllers — the voice flow

### 6.1 `GamesController#voice_answer` (POST)

1. Reads the upload **once** (`audio.read`), keeps bytes + content type + original filename.
2. `VoiceTranscriber.call(bytes, filename:)` → transcription.
3. `AnswerGrader.call(question:, transcription:)` → `{score, feedback}`.
4. Creates the `Useranswer` with `transcription`, `ai_score`, `ai_feedback`, **`audio` bytes and
   `audio_content_type` stored in DB**, `answer_id = nil`.
5. Responds:
   - **HTML** (manual voice form): redirect to `play_game_path` (or `game_path` when done, or back
     with `alert:` on error — missing key → 503-ish message, `RubyLLM::Error` → "L'analyse de ta
     réponse a échoué, réessaie.")
   - **JSON** (full-auto fetch): `{done: false, question_id:, label:, audio_url:, answered:, total:}`
     for the next question (with TTS warmed), or `{done: true, url: game_path}` when finished.
     Errors come back as `{error: "..."}` with a 4xx/5xx status.

### 6.2 `play` / `play_auto` / `next_question`

- `play`: no question left → results; `voice_auto` → **redirect to `play_auto`**; `voice` →
  `render :play_voice`; `cards` → `play.html.erb`.
- `play_auto`: renders the single-page runner (see §7).
- `next_question` (JSON): returns the next question payload and warms its TTS cache via
  `QuestionNarrator.audio_for` (errors are logged, not fatal).

### 6.3 `QuestionsController#audio` and `UseranswersController#audio`

- `GET /questions/:id/audio` → `send_data QuestionNarrator.audio_for(question), type: "audio/mpeg"`
  (generates + caches on first call; 503 if no API key, 502 on Mistral error).
- `GET /useranswers/:id/audio` → `send_data` the stored recording, **scoped to
  `current_user`'s games** (`Useranswer.joins(game: :user).where(games: { user_id: current_user.id })`),
  404 if none. Used by the little `<audio>` player on the results page to replay each spoken answer.

### 6.4 Mode selection

Home page (`scenarios#index`) has three links `/?mode=cards|voice|voice_auto`; the choice is stored
in `session[:game_mode]` (validated against `Game::MODES`) and forwarded by the "J'interviens !"
button as `POST /scenarios/:id/games?mode=...`.

---

## 7. Frontend

### 7.1 Manual voice mode — `play_voice.html.erb` + `voice_controller.js`

- `<audio src="/questions/:id/audio" preload="auto">` + "Écouter la question" button → `audio.play()`
  inside the tap gesture (required by iOS), with pause/resume icon swap.
- Record button → `getUserMedia` + `MediaRecorder` (mimeType picked from
  `audio/mp4` (Safari/iOS), `audio/webm;codecs=opus`, `audio/webm` (Chrome)). On stop, the blob is
  injected into a hidden `<input type="file">` via `DataTransfer`, the user can replay it, then the
  normal multipart form submits to `voice_answer`.

### 7.2 Full-auto mode — `play_auto.html.erb` + `auto_quiz_controller.js` (the iPhone solution)

**Why a single page:** iOS Safari only allows `audio.play()` with sound after a user gesture, and a
Turbo navigation resets that. So `voice_auto` never navigates between questions: one page, one tap
on "C'est parti", then a JS loop drives everything:

```
tap "C'est parti" (gesture: create+resume AudioContext, getUserMedia, first question prefetched on connect)
  → for each question (JSON from next_question / voice_answer responses):
      render label + progress segments
    → audio.src = question.audio_url; await play() (onended resolves the promise)
    → start MediaRecorder on the mic stream + silence watch (Web Audio AnalyserNode RMS)
    → stop on silence or max duration (or manual "J'ai fini")
    → POST /games/:id/voice_answer as fetch/FormData with X-CSRF-Token, Accept: application/json
    → response contains the NEXT question payload → loop, no reload
  → {done: true, url} → window.location = results page
```

If `play()` is ever blocked anyway, a one-time `touchend` listener on the document retries it.

**Silence-detection tuning** (top of `startSilenceWatch()` in `auto_quiz_controller.js`) — adjusted
because the first version auto-submitted too early (iOS noise suppression makes word pauses very
quiet):

```js
const SILENCE_MS = 3500    // continuous silence required to stop
const MIN_MS = 3000        // minimum recording time before silence can trigger
const MAX_MS = 60000       // absolute cap
const RMS_THRESHOLD = 0.012 // below = silence (soft speech still counts)
```

### 7.3 Results page (`games/show.html.erb`)

Score ring uses `@useranswers.sum(&:points)` (works for all modes). "Tes points à revoir" lists
imperfect answers: for card answers the chosen label; for voice answers the **transcription**, the
**AI score/feedback**, and an `<audio controls>` player replaying the stored recording via
`/useranswers/:id/audio`.

---

## 8. Layout bug fixed along the way

The fixed bottom navbar (`position: fixed; height: 85px`) covered the mode switch on the home page.
Fix: `.home-page { padding-bottom: 110px }` and the navbar is centered with
`left: 0; right: 0; margin: 0 auto` over the 390px app frame
(`_scenario_card.scss`, `_bottom_nav.scss`).

---

## 9. Testing

```bash
bin/rails test                 # 32 tests, 114 assertions
bin/rails test test/controllers/games_controller_test.rb
bin/rubocop
```

What's covered: mode flow (session, create, play branching), `play_auto` page + redirects,
`next_question` JSON payload, `voice_answer` HTML + JSON (services stubbed via the
`with_stubbed_method` helper in `test/test_helper.rb` — minitest 6 no longer ships `minitest/mock`),
audio storage on the useranswer, both audio endpoints incl. the other-user 404, TTS cache behavior,
`Useranswer#points`, missing-API-key errors.

Manual end-to-end check used during development (needs `MISTRAL_API_KEY` in `.env`):

```bash
# real spoken French audio on macOS
say -v Amelie "Je compresse la plaie avec une serviette propre et j'appelle le 15" -o /tmp/r.aiff
afconvert -f WAVE -d LEI16@44100 /tmp/r.aiff /tmp/reponse.wav
# then sign in with curl, POST /scenarios/9/games?mode=voice_auto,
# GET /games/:id/next_question.json, POST /games/:id/voice_answer (wav) —
# observed: transcription "Je compresse la plaie avec un serviette propre et j'appelle les 15.",
# ai_score 2, audio bytes stored, TTS mp3 generated and cached.
```

On iPhone: serve over HTTPS (ngrok) — `getUserMedia` requires a secure context. Check the physical
silent switch too (it mutes media playback).

---

## 10. File map

```
Gemfile                                 ruby_llm, dotenv-rails (dev/test)
.env.example                            MISTRAL_API_KEY + model/voice overrides
config/initializers/ruby_llm.rb         Mistral provider config
config/routes.rb                        game member routes + audio endpoints
db/migrate/20261203172744_*.rb          mode + transcription/ai_score/ai_feedback, nullable answer_id
db/migrate/20261203180158_*.rb          tts_audio, audio, audio_content_type
app/models/game.rb                      MODES, voice?, auto?, cards?
app/models/question.rb                  correct_answers
app/models/useranswer.rb                optional answer, points
app/services/voice_transcriber.rb       STT (voxtral-mini-latest, context_bias word list)
app/services/answer_grader.rb           grading (mistral-small-latest, JSON schema, soft rubric)
app/services/question_narrator.rb       TTS (voxtral-mini-tts-3-0, voice_592) + cache
app/controllers/games_controller.rb     play/play_auto/next_question/voice_answer (HTML+JSON)
app/controllers/questions_controller.rb # GET question TTS audio
app/controllers/useranswers_controller.rb # GET stored recording (user-scoped)
app/controllers/scenarios_controller.rb # mode switch via session
app/views/games/play_voice.html.erb     manual voice page
app/views/games/play_auto.html.erb      full-auto single page
app/views/games/show.html.erb           results incl. replay player
app/javascript/controllers/voice_controller.js      manual record/play
app/javascript/controllers/auto_quiz_controller.js  full-auto loop + silence detection
app/assets/stylesheets/pages/games/_play_voice.scss  voice + auto styles
test/...                                32 tests (controllers, services, model)
```

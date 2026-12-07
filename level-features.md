# Level system: implementation plan

**Project:** Sauve qui peut
**Status:** proposal, nothing is coded yet
**Goal:** add player levels, unlocked by playing well, plus scenarios that require a level.

---

## 1. The 4 rules we want

1. **Progression:** a new user starts at **level 1**. Once they have finished all the scenarios of their level (8 today) with a good score, they move up to **level 2**. Their level is saved on their profile.
2. **Choosing a level:** the user can switch the level they are viewing at any time (for example tabs "Niveau 1 / Niveau 2 / Niveau 3").
3. **Locked scenarios:** a scenario that requires a higher level than the user's is **locked**: visible but not playable.
4. **Stars:** each scenario card shows a difficulty with **stars** (★★☆).

---

## 2. What exists today (and what blocks us)

| Element | Current state | Problem for levels |
|---|---|---|
| `scenarios.level` | `string`, value `"moyen"` for all 8 scenarios | It's a text, not a number, so we can't compare it to the user's level |
| Stars on cards | Hardcoded `☆ ☆ ☆` in `scenarios/index.html.erb` | The same for every scenario |
| `users` table | Only Devise columns | No `level` column |
| `games.score` | The column exists but is **never written** | We can't tell whether a scenario was "passed" without recalculating everything |
| Score | Computed in `GamesController#show` (+2 per correct answer, out of 20) | The logic lives in the controller, so it can't be reused for the level-up check |
| `ScenariosController#index` | `Scenario.all` | No filter by level |
| Profile page | The "Profil" link in the navbar points to `#` | Nowhere to show the level |
| Seeds | Load a single file, `premiers_secours_moyen.json`, and **delete all games** | New scenarios need to go in, and re-seeding wipes player progress |

---

## 3. Decisions to make together BEFORE coding

These choices change the code, so we need to agree on them first:

1. **Stars and level: one notion or two?**
   - *Proposal:* **two separate columns.**
     - `scenarios.level` (integer) = the level required to play it (1, 2, 3…).
     - `scenarios.stars` (integer, 1 to 3, **default 2**) = the difficulty shown on the card.
   - Why: a level 1 scenario can be hard (3 stars), and a level 2 scenario can be easy. Keeping both in one column would mix them up.
2. **What counts as a "good result"?**
   - *Proposal:* a scenario is **passed** if the player's **best score** on it is **≥ 14/20**. The threshold lives in a constant so it's easy to change.
3. **Which level do the 8 current scenarios get?**
   - They are the ones new players play, so they must become **level 1** (even though their JSON says `"moyen"`). New content will be level 2, 3…
4. **What does "choose a level at any time" mean?**
   - *Proposal:* the player can **view** any level with the tabs, but only **play** levels ≤ their own. Higher-level scenarios are shown with a padlock. This is consistent with rule 3.
   - Alternative: the player can manually unlock any level. That would contradict rule 3, so it needs to be clarified with the team.
5. **Are all higher-level scenarios locked, or only "some"?**
   - *Proposal:* all of them (a scenario is locked if `scenario.level > user.level`). If we only want to lock some, we add a boolean `requires_level` (default `true`).
6. **Can a player move back down a level?** *Proposal:* no. The level only goes up, and the tabs are enough to replay lower levels.

The rest of this document assumes the proposals above.

---

## 4. Steps, in detail

### Step 1: Migrations (database)

**1a. Add the level to users**

```bash
bin/rails g migration AddLevelToUsers level:integer
```

```ruby
class AddLevelToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :level, :integer, default: 1, null: false
  end
end
```

> 💬 `default: 1` covers rule 1: every new user (and every existing user) starts at level 1 automatically. Devise needs no change.
> ⚠️ Do **not** add `level` to the permitted Devise parameters (sign-up / account edit). Otherwise a user could set their own level from a form.

**1b. Change `scenarios.level` from text to number, and add `stars`**

```bash
bin/rails g migration ChangeLevelAndAddStarsToScenarios
```

```ruby
class ChangeLevelAndAddStarsToScenarios < ActiveRecord::Migration[8.1]
  def up
    # "moyen" and all the current text values become 1
    change_column :scenarios, :level, :integer,
                  using: "1", default: 1, null: false
    add_column :scenarios, :stars, :integer, default: 2, null: false
  end

  def down
    remove_column :scenarios, :stars
    change_column :scenarios, :level, :string
  end
end
```

> 💬 `using: "1"` is PostgreSQL syntax: it tells Postgres how to convert the existing values (here, everything becomes 1). In any case the seeds reload the scenarios right after.
> 💬 We write `up`/`down` by hand because Rails can't guess how to reverse a type change.

Then: `bin/rails db:migrate`, and check `db/schema.rb`.

---

### Step 2: Models (the business logic)

Idea: move the logic **out of the controllers** and into the models, so it can be reused and tested.

**`app/models/scenario.rb`**

```ruby
class Scenario < ApplicationRecord
  has_many :questions
  has_many :games

  MAX_STARS = 3

  validates :level, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :stars, inclusion: { in: 1..MAX_STARS }

  scope :for_level, ->(level) { where(level: level) }

  def locked_for?(user)
    level > user.level
  end
end
```

**`app/models/game.rb`**

```ruby
class Game < ApplicationRecord
  belongs_to :user
  belongs_to :scenario
  has_many :useranswers
  has_many :answers, through: :useranswers
  has_many :questions, through: :useranswers

  # Same rule as today: +2 per correct answer checked
  def compute_score
    useranswers.joins(:answer).where(answers: { kind: true }).count * 2
  end

  # Called once the last question is answered
  def finish!
    update!(score: compute_score)
    user.level_up_if_ready!
  end
end
```

**`app/models/user.rb`**

```ruby
class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable
  has_many :games

  PASSING_SCORE = 14 # out of 20

  # ids of the scenarios at this level the player has passed at least once
  def passed_scenario_ids(level)
    games.joins(:scenario)
         .where(scenarios: { level: level })
         .where("games.score >= ?", PASSING_SCORE)
         .distinct
         .pluck(:scenario_id)
  end

  def level_completed?(level)
    total = Scenario.for_level(level).count
    total.positive? && passed_scenario_ids(level).size >= total
  end

  # Returns true if the player just moved up a level
  def level_up_if_ready!
    return false unless level_completed?(level)
    return false unless Scenario.for_level(level + 1).exists? # no empty level

    update!(level: level + 1)
    true
  end
end
```

> 💬 We never hardcode "8": we count the scenarios of the level. If we add a 9th scenario at level 1, the rule adapts on its own.
> 💬 `distinct` handles replays: passing the same scenario twice only counts once.
> 💬 The check `Scenario.for_level(level + 1).exists?` stops a player from reaching a level that has no content yet.

---

### Step 3: Controllers

**`GamesController#play`**: save the score when the game ends

```ruby
def play
  @game = current_user.games.find(params[:id])
  # ... unchanged ...
  if @nextquestion.nil?
    leveled_up = @game.finish!
    flash[:notice] = "Bravo, tu passes au niveau #{current_user.level} !" if leveled_up
    redirect_to game_path(@game)
  end
end
```

> ⚠️ For this to work, `finish!` must return the result of `level_up_if_ready!` (it does in the code above, because it's the last line).
> 💬 Today the score is recalculated in `show`. We can now simply use `@game.score` there, or `@game.compute_score` for older games that have no score yet.

**`GamesController#create` and `ScenariosController#show`**: block locked scenarios **on the server side**

```ruby
# ScenariosController
before_action :set_scenario, only: :show
before_action :ensure_unlocked!, only: :show

private

def set_scenario
  @scenario = Scenario.find(params[:id])
end

def ensure_unlocked!
  return unless @scenario.locked_for?(current_user)
  redirect_to root_path(level: @scenario.level),
              alert: "Ce scénario se débloque au niveau #{@scenario.level}."
end
```

Do the same check in `GamesController#create`, or move it into `ApplicationController` to avoid duplicating it.

> ⚠️ **Very important:** the padlock in the view (step 5) is only cosmetic. Without this server-side check, anyone could type `/scenarios/12` in the address bar, or send a `POST /scenarios/12/games`, and play a locked scenario.

**`ScenariosController#index`**: filter by the chosen level (rule 2)

```ruby
def index
  @max_level      = Scenario.maximum(:level) || 1
  @selected_level = (params[:level] || current_user.level).to_i.clamp(1, @max_level)
  @scenarios      = Scenario.for_level(@selected_level).order(:id)
  @passed_ids     = current_user.passed_scenario_ids(@selected_level)
end
```

> 💬 The chosen level goes in the URL (`/?level=2`): simple, shareable, and it works with the browser's back button. By default we show the player's own level.
> 💬 `clamp` keeps the value within the existing levels, so `?level=99` doesn't break anything.

---

### Step 4: Profile page (rule 1: "saved on their profile")

The level is already **stored** on the user (step 1). What's left is to **show** it:

```ruby
# config/routes.rb
resource :profile, only: :show   # singular: one profile per user, no id in the URL
```

```ruby
# app/controllers/profiles_controller.rb
class ProfilesController < ApplicationController
  def show
    @user = current_user
    @level_total  = Scenario.for_level(@user.level).count
    @level_passed = @user.passed_scenario_ids(@user.level).size
  end
end
```

View `app/views/profiles/show.html.erb`: email, level, a progress bar "5 / 8 scénarios réussis au niveau 1". In the navbar of `scenarios/index`, the "Profil" link changes from `"#"` to `profile_path`.

---

### Step 5: Views

**`scenarios/index.html.erb`**

1. **Level tabs** (rule 2) above the carousel:

```erb
<nav class="level-tabs">
  <% (1..@max_level).each do |lvl| %>
    <%= link_to root_path(level: lvl),
          class: ["level-tab", ("active" if lvl == @selected_level)] do %>
      Niveau <%= lvl %>
      <% if lvl > current_user.level %><i class="fa-solid fa-lock"></i><% end %>
    <% end %>
  <% end %>
</nav>
```

2. **Real stars** (rule 4) instead of the hardcoded `☆ ☆ ☆`:

```erb
<div class="difficulty" aria-label="Difficulté : <%= scenario.stars %> sur 3">
  <%= "★" * scenario.stars %><%= "☆" * (Scenario::MAX_STARS - scenario.stars) %>
</div>
```

3. **Locked card** (rule 3): no link, a padlock instead.

```erb
<% if scenario.locked_for?(current_user) %>
  <div class="scenario-card is-locked" aria-disabled="true">
    ... same content + <i class="fa-solid fa-lock"></i> "Niveau <%= scenario.level %> requis"
  </div>
<% else %>
  <%= link_to scenario_path(scenario), class: "scenario-card" do %> ... <% end %>
<% end %>
```

> 💬 To avoid duplicating the card content, put it in a partial `scenarios/_card_content.html.erb` and render it in both branches.

4. **Badge on passed scenarios** (bonus): a ✓ if `@passed_ids.include?(scenario.id)`, plus a counter "3 / 8 réussis" for the level.

**`games/show.html.erb`**: the flash "Bravo, tu passes au niveau 2 !" shows up through `shared/_flashes`. Check that this partial is rendered in the layout.

---

### Step 6: CSS

In `app/assets/stylesheets/scenarios/_scenarios_index.scss` (it's already imported):

```scss
.scenario-card.is-locked {
  opacity: .5;
  filter: grayscale(1);   // the image turns grey
  cursor: not-allowed;
}

.level-tabs { display: flex; gap: 8px; justify-content: center; }
.level-tab { /* pill */ }
.level-tab.active { /* current level color, e.g. $bleu-petrole */ }
```

New partial (for example the profile page)? Remember to **import it** in `application.scss` or an `_index.scss`, otherwise it has no effect.

---

### Step 7: Content (JSON + seeds)

**7a. JSON format:** we add `stars` and change `level` to a number.

```json
{
  "level": 1,
  "stars": 2,
  "name": "Varice qui saigne",
  "image": "https://res.cloudinary.com/...",
  ...
}
```

**7b. One file per level** to keep things readable:

```
db/data/premiers_secours_niveau_1.json   ← the 8 current scenarios (renamed file, level: 1)
db/data/premiers_secours_niveau_2.json   ← new scenarios, level: 2
```

**7c. `db/seeds.rb`** loads all the files instead of just one:

```ruby
Dir[Rails.root.join("db/data/*.json")].sort.each do |path|
  data = JSON.parse(File.read(path))
  data["scenarios"].each do |scenario_data|
    scenario = Scenario.create!(
      name:        scenario_data["name"],
      description: scenario_data["description"],
      level:       scenario_data["level"],
      stars:       scenario_data.fetch("stars", 2),
      advice:      scenario_data["advice"],
      image:       scenario_data["image"]
    )
    # ... questions / answers unchanged ...
  end
end
```

> ⚠️ **Watch out with seeds in production:** `seeds.rb` runs `Game.destroy_all`. With levels, that deletes all **scores**, so all progress within a level. `users.level` survives, but a level 2 player would lose their "passed" scenarios. Options:
> - never re-run the seeds in prod once real players exist, or
> - (better, later) make the seeds **idempotent**: `Scenario.find_or_initialize_by(name: ...)` instead of delete + recreate.

**7d. Generating the new content with an LLM:** the prompt must require the exact format above (`level` as a number, `stars` from 1 to 3, the same structure `scenarios[] → questions[] → answers[]`, 10 questions per scenario so the score stays out of 20), and pass the Cloudinary URLs as numbered placeholders (`IMAGE_1`…) to replace by hand afterwards.

---

### Step 8: Tests

The current tests are mostly scaffold, and the `users.yml` / `scenarios.yml` fixtures are empty (`{}`). Plan:

- **Fixtures:** give them real values (an email per user, `level` and `stars` per scenario), otherwise the new tests will fail.
- **`test/models/user_test.rb`:**
  - a new user is at level 1
  - `level_up_if_ready!` does nothing if one scenario of the level isn't passed
  - it moves to level 2 once all scenarios are ≥ 14
  - it doesn't move up if level 2 has no scenarios
- **`test/models/scenario_test.rb`:** `locked_for?` is true when `scenario.level > user.level`
- **Controllers:** `GET /scenarios/:id` and `POST /scenarios/:id/games` on a locked scenario → redirect + alert
- `bin/rails test` and `bin/rubocop` before every PR.

---

## 5. Known risks / points of attention

1. **The score can go above 20:** it's +2 per **checked correct answer**, and a question can have several correct answers. With multi-answer questions, the threshold of 14 doesn't mean the same thing. Normalizing the score (per question rather than per answer) is worth considering.
2. **10 questions per scenario** are assumed (out of 20, "sur 10" in `games/show`). New scenarios must follow this, or the score should become a percentage.
3. **Old games** have `score: nil`: they count as "not passed". Acceptable (or run a small script that fills them in with `compute_score`).
4. **Security:** the lock must be checked in the controllers, not just hidden in the view (see step 3).

---

## 6. Suggested order of work (one PR per block)

| # | PR | Contents | Depends on |
|---|---|---|---|
| 1 | Data | Migrations (step 1) + JSON `level: 1` / `stars` + multi-file seeds (step 7) | — |
| 2 | Score | `Game#compute_score`, `finish!`, write `games.score` (steps 2-3) | 1 |
| 3 | Levels | `User#level_up_if_ready!`, `Scenario#locked_for?`, server-side lock, tests | 2 |
| 4 | Display | Tabs, stars, locked cards, CSS (steps 5-6) | 3 |
| 5 | Profile | Route + controller + profile page + navbar link (step 4) | 3 |
| 6 | Content | Level 2 JSON generated + reviewed | 1 |

PR 6 (content) can be done **in parallel** with the others.

### Final checklist
- [ ] Decisions in section 3 approved by the team
- [ ] Migrations run, `schema.rb` committed
- [ ] `games.score` saved at the end of each game
- [ ] Level-up works (tested by hand: pass the 8 scenarios ≥ 14)
- [ ] Locked scenario not reachable by URL
- [ ] Stars shown from the database
- [ ] Profile shows the level and progress
- [ ] Tests + rubocop green

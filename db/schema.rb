# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_07_160607) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "answers", force: :cascade do |t|
    t.text "label"
    t.boolean "kind"
    t.bigint "question_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id"], name: "index_answers_on_question_id"
  end

  create_table "expected_actions", force: :cascade do |t|
    t.bigint "scenario_id", null: false
    t.string "name"
    t.text "description"
    t.string "kind"
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["scenario_id"], name: "index_expected_actions_on_scenario_id"
  end

  create_table "games", force: :cascade do |t|
    t.integer "score"
    t.bigint "user_id", null: false
    t.bigint "scenario_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "mode"
    t.string "status"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.text "debrief"
    t.index ["scenario_id"], name: "index_games_on_scenario_id"
    t.index ["user_id"], name: "index_games_on_user_id"
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.string "role"
    t.text "content"
    t.jsonb "ai_reason"
    t.string "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_messages_on_game_id"
  end

  create_table "questions", force: :cascade do |t|
    t.text "label"
    t.bigint "scenario_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "explanation"
    t.index ["scenario_id"], name: "index_questions_on_scenario_id"
  end

  create_table "scenarios", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.string "level"
    t.text "advice"
    t.string "image"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "victim_sheet"
    t.integer "target_duration"
  end

  create_table "user_actions", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "expected_action_id", null: false
    t.bigint "message_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expected_action_id"], name: "index_user_actions_on_expected_action_id"
    t.index ["game_id"], name: "index_user_actions_on_game_id"
    t.index ["message_id"], name: "index_user_actions_on_message_id"
  end

  create_table "useranswers", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "question_id", null: false
    t.bigint "answer_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["answer_id"], name: "index_useranswers_on_answer_id"
    t.index ["game_id"], name: "index_useranswers_on_game_id"
    t.index ["question_id"], name: "index_useranswers_on_question_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "answers", "questions"
  add_foreign_key "expected_actions", "scenarios"
  add_foreign_key "games", "scenarios"
  add_foreign_key "games", "users"
  add_foreign_key "messages", "games"
  add_foreign_key "questions", "scenarios"
  add_foreign_key "user_actions", "expected_actions"
  add_foreign_key "user_actions", "games"
  add_foreign_key "user_actions", "messages"
  add_foreign_key "useranswers", "answers"
  add_foreign_key "useranswers", "games"
  add_foreign_key "useranswers", "questions"
end

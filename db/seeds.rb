# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

require "json"

puts " Cleaning database..."

Useranswer.destroy_all
Answer.destroy_all
Question.destroy_all
Message.destroy_all
Game.destroy_all
ExpectedAction.destroy_all
Scenario.destroy_all

puts "Database cleaned"

json_path = Rails.root.join(
  "db",
  "data",
  "premiers_secours_moyen.json"
)

json_file = File.read(json_path)
data = JSON.parse(json_file)

prompts_dir = Rails.root.join("db", "data", "prompts")

# Lit un fichier de prompt s'il est indiqué dans le JSON, sinon renvoie nil
read_prompt = ->(filename) { filename && File.read(prompts_dir.join(filename)) }

puts " Creating scenarios..."

data["scenarios"].each do |scenario_data|

  scenario = Scenario.create!(
  name: scenario_data["name"],
  description: scenario_data["description"],
  level: scenario_data["level"],
  advice: scenario_data["advice"],
  image: scenario_data["image"],
  prompt_voice: read_prompt.call(scenario_data["prompt_voice"]),
  prompt_debrief: read_prompt.call(scenario_data["prompt_debrief"]),
  prompt_referentiel: read_prompt.call(scenario_data["prompt_referentiel"])
)

  puts "Created #{scenario.name}"

  scenario_data["questions"].each do |question_data|

    question = Question.create!(
      label: question_data["label"],
      explanation: question_data["explanation"],
      scenario: scenario
    )

    question_data["answers"].each do |answer_data|

      Answer.create!(
        label: answer_data["label"],
        kind: answer_data["kind"],
        question: question
      )

    end
  end
  # Étapes du mode vocal (seulement pour les scénarios qui en ont)
  (scenario_data["expected_actions"] || []).each do |action_data|

    ExpectedAction.create!(
      position: action_data["position"],
      name: action_data["name"],
      kind: action_data["kind"],
      description: action_data["description"],
      scenario: scenario
    )

  end
end

puts "Seed terminé"
puts "#{Scenario.where.not(prompt_voice: nil).count} scénarios jouables en vocal"
puts "#{Question.count} questions"
puts "#{Answer.count} réponses"
puts "#{ExpectedAction.count} étapes vocales"

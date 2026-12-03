require "test_helper"

class UseranswerTest < ActiveSupport::TestCase
  test "points is 2 for a correct cards answer, 0 for a wrong one" do
    assert_equal 0, useranswers(:one).points # fixture answer has kind: false

    game = games(:one)
    question = questions(:one)
    good = Answer.create!(label: "Bonne réponse", kind: true, question: question)
    assert_equal 2, Useranswer.new(game: game, question: question, answer: good).points
  end

  test "points uses the AI score for voice answers without a picked answer" do
    game = games(:one)
    question = questions(:one)
    voice_answer = Useranswer.new(game: game, question: question, transcription: "je compresse", ai_score: 1)
    assert_nil voice_answer.answer
    assert_equal 1, voice_answer.points
  end
end

# Grades a transcribed spoken answer against the correct answer stored in the
# DB, using a Mistral chat model through ruby_llm with a JSON schema output.
#
# Returns an AnswerGrader::Result with:
#   score    - 0, 1 or 2 (2 = correct action, 1 = partial, 0 = wrong/dangerous)
#   feedback - short explanation in French shown back to the user
class AnswerGrader
  class MissingApiKey < StandardError; end

  MODEL = ENV.fetch("MISTRAL_CHAT_MODEL", "mistral-small-latest")

  Result = Struct.new(:score, :feedback, keyword_init: true)

  SCHEMA = {
    name: "voice_answer_evaluation",
    strict: true,
    # ruby_llm wraps this into the provider's response_format itself
    schema: {
      type: "object",
      properties: {
        score: {
          type: "integer",
          enum: [ 0, 1, 2 ],
          description: "2 = bonne action bien décrite, 1 = bonne action mais imprécise ou incomplète, 0 = incorrecte, dangereuse ou hors sujet"
        },
        feedback: {
          type: "string",
          description: "Une courte phrase en français expliquant le score à l'apprenant"
        }
      },
      required: %w[score feedback],
      additionalProperties: false
    }
  }.freeze

  def self.call(question:, transcription:)
    new(question: question, transcription: transcription).call
  end

  def initialize(question:, transcription:)
    @question = question
    @transcription = transcription.to_s.strip
  end

  def call
    raise MissingApiKey, "MISTRAL_API_KEY is not set" if ENV["MISTRAL_API_KEY"].blank?
    return Result.new(score: 0, feedback: "Aucune réponse orale détectée.") if @transcription.blank?

    chat = RubyLLM.chat(model: MODEL).with_schema(SCHEMA)
    parsed = chat.ask(prompt).parsed || {}
    Result.new(
      score: parsed["score"].to_i.clamp(0, 2),
      feedback: parsed["feedback"].to_s.presence || "Réponse évaluée."
    )
  end

  private

  def prompt
    correct = @question.correct_answers.pluck(:label).join("\n- ")
    <<~PROMPT
      Tu es un formateur en premiers secours. Tu évalues la réponse ORALE d'un apprenant
      (transcrite automatiquement, donc potentiellement avec de légères erreurs) à une
      question de secourisme.

      Scénario : #{@question.scenario.name}
      Question : #{@question.label}
      Bonne(s) réponse(s) attendue(s) :
      - #{correct}
      Explication de référence : #{@question.explanation}

      Transcription de la réponse de l'apprenant :
      "#{@transcription}"

      Donne un score :
      - 2 si la réponse décrit la bonne action avec ses points importants
      - 1 si c'est la bonne action mais qu'il manque une précision ou un détail
        (la manière de faire, une étape, un objet) — ne mets PAS 0 dans ce cas,
        même si la réponse paraît courte ou imprécise
      - 0 uniquement si la réponse est incorrecte, dangereuse ou hors sujet

      Le champ "feedback" doit être une courte phrase en français, au tutoiement et
      bienveillante : dis ce qui est correct, et si le score est 1, explique
      précisément ce qui manque pour que la réponse soit complète.
    PROMPT
  end
end

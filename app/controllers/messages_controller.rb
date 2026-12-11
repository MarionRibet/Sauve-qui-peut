# Gère les échanges du mode vocal : un « tour de jeu » = un message du joueur + une réponse du formateur IA.
#
# Deux actions :
#   - create : POST /games/:game_id/messages        → traite la réponse vocale du joueur (le cœur du jeu)
#   - speech : GET  /games/:game_id/messages/:id/speech → renvoie la voix (MP3) d'une réplique du formateur
class MessagesController < ApplicationController
  # POST /games/:game_id/messages
  #
  # Reçoit l'enregistrement audio du joueur (champ `audio`, envoyé par le contrôleur Stimulus `recorder`)
  # et déroule un tour complet en quatre étapes :
  #   1. transcrire l'audio en texte ;
  #   2. demander la réponse du formateur au LLM ;
  #   3. clôturer la partie et générer le débrief si c'est la fin ;
  #   4. renvoyer le nouvel écran en Turbo Stream.
  #
  # Les erreurs de l'API (transcription ou LLM) ne sont volontairement pas rattrapées ici : elles remontent
  # en 500 pour qu'on les voie pendant le développement.
  def create
    # Toujours passer par current_user.games : un joueur ne peut jouer que dans SES parties
    # (find lève une 404 si la partie appartient à quelqu'un d'autre).
    @game = current_user.games.find(params[:game_id])

    # 1. La voix du joueur devient du texte.
    #    `params[:audio].tempfile.path` = le fichier temporaire créé par Rails pour l'upload.
    #    RubyLLM.transcribe appelle le modèle de transcription d'OpenAI (en français).
    transcription = RubyLLM.transcribe(params[:audio].tempfile.path,
                                       model: "gpt-4o-mini-transcribe",
                                       language: "fr")

    # On enregistre la réponse du joueur AVANT d'appeler le LLM : `ask_brain` la relit dans l'historique
    # (c'est le dernier message de la partie). Le contenu est un jsonb : { role:, texte: }.
    @game.messages.create!(role: "user", status: "done",
                           content: { role: "user", texte: transcription.text })

    # 2. Le meneur de jeu répond (on attend sa réponse : quelques secondes).
    #    `ask_brain` (voir Game) renvoie un Hash conforme à VoiceSchema::TURN :
    #    { "reflexion", "etapes", "nouvelles_erreurs", "incident", "fin_partie", "texte_a_dire" }.
    #    On le stocke tel quel dans le message : `texte_a_dire` est ce qui sera affiché et lu.
    reply = @game.ask_brain

    #    Seule sécurité : une étape déjà validee, manquee ou erreur_critique au tour précédent garde son statut.
    #    Si le modèle l'a oubliée, on la remet telle qu'elle était (statut et relances).
    closed = Array(@game.turns.last&.dig("etapes")).select { |step| %w[validee manquee erreur_critique].include?(step["statut"]) }
    closed.each do |previous|
      step = reply["etapes"].find { |candidate| candidate["position"] == previous["position"] }
      if step
        step["statut"] = previous["statut"]
      else
        reply["etapes"] << previous
      end
    end

    @game.messages.create!(role: "assistant", status: "done",
                           content: reply.merge("role" => "assistant"))

    # 3. Fin de partie : le LLM a mis `fin_partie` à true → on clôture et on génère le débrief.
    if reply["fin_partie"]
      @game.update!(status: "finished", finished_at: Time.current)
      # `debrief_stats` = stats calculées en Ruby, sans LLM, stockées en jsonb.
      # Pas de débrief si la partie s'est arrêtée sur une vraie urgence ou une détresse.
      @game.update!(debrief: @game.debrief_stats) unless %w[vraie_urgence detresse].include?(reply["incident"])
    end

    respond_to do |format|
      # Turbo : on remplace seulement le bloc #vocal-state, sans recharger la page.
      # Le partial recalcule tout depuis la base : étapes trouvées/manquées, dernière réplique, bouton micro.
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("vocal-state",
                                                  partial: "games/vocal_state",
                                                  locals: { game: @game })
      end
      # Secours si JavaScript est désactivé : on recharge simplement la page de jeu.
      format.html { redirect_to vocal_game_path(@game), status: :see_other }
    end
  end

  # GET /games/:game_id/messages/:id/speech
  #
  # Renvoie la voix d'une réplique du formateur, au format MP3. Le navigateur l'appelle (contrôleur Stimulus
  # `speaker`) juste après l'affichage du texte. La synthèse vocale passe par Mistral (voir Message#speech_audio).
  def speech
    game = current_user.games.find(params[:game_id])
    # `from_assistant` : on ne synthétise que les répliques du formateur, jamais celles du joueur.
    message = game.messages.from_assistant.find(params[:id])

    # `send_data` envoie les octets directement ; `inline` = le navigateur le lit au lieu de le télécharger.
    send_data message.speech_audio, type: "audio/mpeg", disposition: "inline"
  end
end
